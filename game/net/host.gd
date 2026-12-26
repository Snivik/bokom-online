class_name Host
extends Node
## The game server. It needs no window: it holds the map, drives the traffic, and tells
## every player where the others are. Players' own computers drive their cars.
##
##   godot --headless --path game -- --serve --map=cats --name="Котаны" --lobby=http://address:24650
##
## Also: --port=24640  --players=8  --keep-map (players may not pick another map)

const WORLDS := 30.0 # messages a second to each player
const TRAFFIC_EVERY := 3 # only every so many of them has the traffic
const SILENCE := 8.0 # seconds without a word until somebody is gone
const CHASES := 6 # how often somebody who chases a racer hears how it goes: in every so many of them
const NEAR := 150.0 # metres: racers further away are told as rarely as the traffic
const FAR_OFF := 18.0 # metres further that they hear a horn from: who honks sees things a moment late
const GROUPS := 4 # streets can be full around this many places at once


class Player:
	var line := 0 # of Link
	var id := 0 # 1 to 255
	var name := ""
	var key := "" # tells that somebody has come back
	var friend: Friend
	var heard := 0.0
	var fresh := false # moved since the last message to the others
	var states := 0 # this second
	var hits := 0 # this second
	var snow := SharedSnow.new()
	var person: Racers.Person # for the street racers, once they are on a street
	var beaten: PackedInt32Array


var map_id := GameMap.DEFAULT
var title := "Bokom Online"
var port := Wire.PORT
var most := 8
var keep_map := false
var lobby := "" # address of the lobby; empty: do not appear there
var quiet := false # says nothing, for tests
var report_every := 60.0 # seconds

var plan: TownPlan
var chart := ""
var sim: Sim
var traffic: Traffic
var link := Link.new()
var players := {} # line -> Player
var time := 0.0
var ready_to_play := false
var _began := NetClock.mine()
var _strangers := {} # line -> when it opened
var _due := 0.0
var _worlds := 0
var _yaws := PackedFloat32Array() # of the traffic when it was last told
var _next_map := ""
var _next_at := 0.0
var _second := 0.0
var _busy := 0.0 # seconds of work since the last report
var _report := 0.0
var _call: HTTPRequest
var _call_due := 0.0
var _token := ""


static func from_arguments() -> Host:
	var made := Host.new()
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1) if "=" in arg else ""
		match arg.get_slice("=", 0):
			"--map": made.map_id = value
			"--name": made.title = Wire.line(value, 40)
			"--port": made.port = clampi(int(value), 1, 65535)
			"--players": made.most = clampi(int(value), 1, 64)
			"--keep-map": made.keep_map = true
			"--report": made.report_every = maxf(float(value), 1.0)
			"--lobby": made.lobby = arg.trim_prefix("--lobby=").trim_suffix("/")
	return made


func _ready() -> void:
	Engine.max_fps = 60
	link.opened.connect(func(who: int) -> void: _strangers[who] = time)
	link.closed.connect(_gone)
	link.message.connect(_heard)
	if not _open(map_id):
		_say("There is no map called %s" % map_id)
		get_tree().quit(1)
		return
	var failed := link.serve(port, most + 4) # some spare lines, to tell people that it is full
	if failed:
		_say("Port %d is taken" % port)
		get_tree().quit(1)
		return
	_say("%s is open on port %d for %d players, map %s" % [title, port, most, map_id])
	if lobby:
		_call = HTTPRequest.new()
		_call.timeout = 6.0
		_call.request_completed.connect(_lobby_answered)
		add_child(_call)


func _say(words: String) -> void:
	if not quiet:
		print("%s  %s" % [Time.get_datetime_string_from_system(true), words])


func _open(which: String) -> bool:
	var map := GameMap.open(which)
	if not map:
		return false
	if traffic:
		traffic.queue_free()
		sim = null
	TownPlan.forget()
	map_id = which
	chart = Wire.chart_of(map)
	plan = TownPlan.of(which)
	traffic = Traffic.new()
	add_child(traffic)
	var slots := maxi(9, plan.map.data.get("traffic", []).size()) # as many as a player's own game has
	traffic.setup(plan, slots, Vector2(1e6, 1e6), randi(), mini(most, GROUPS), true)
	traffic.clear()
	_yaws.resize(traffic.cars.size())
	sim = Sim.new(plan, traffic)
	sim.racers = Racers.new(sim, randi())
	sim.racers.on = true
	sim.racers.news.connect(_chase_news)
	ready_to_play = true
	return true


func _process(delta: float) -> void:
	if ready_to_play:
		tick(minf(delta, 0.25))


func tick(delta: float) -> void:
	var from := Time.get_ticks_usec()
	time = NetClock.mine() - _began # not the sum of the frames: a slow one must not hold the clock back
	link.poll(delta)
	_sweep(delta)
	if players:
		traffic.watchers.clear()
		for player: Player in players.values():
			if player.friend.is_here():
				traffic.watchers.append([player.friend.car.at(), player.friend.car.forward()])
		sim.shared = time - (sim._left + delta)
		if traffic.watchers:
			sim.advance(delta)
		_due += delta
		if _due >= 1.0 / WORLDS:
			_due = fmod(_due, 1.0 / WORLDS)
			_tell_world()
	_busy += (Time.get_ticks_usec() - from) / 1e6
	_report += delta
	if _report > report_every:
		if players:
			_say("%d players, %d cars in the traffic, %.1f%% of a processor, %.1f KB/s out, %.1f KB/s in" % [players.size(), traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.out).size(), _busy / _report * 100.0, link.sent / 1024.0 / _report, link.received / 1024.0 / _report])
		link.sent = 0
		link.received = 0
		_busy = 0.0
		_report = 0.0
	if _call:
		_call_due -= delta
		if _call_due <= 0.0 and _call.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
			_call_due = 10.0
			_tell_lobby()
	if _next_map and time > _next_at:
		var which := _next_map
		_next_map = ""
		for line: int in players.keys() + _strangers.keys():
			link.show_out(line)
		_open(which)
		_say("The map is now %s" % which)
		_call_due = 0.0


func _sweep(delta: float) -> void:
	for line: int in _strangers.keys():
		if time - _strangers[line] > 6.0:
			_strangers.erase(line)
			link.show_out(line)
	_second += delta
	if _second < 1.0:
		return
	_second = 0.0
	for player: Player in players.values():
		player.states = 0
		player.hits = 0
		if time - player.heard > SILENCE:
			link.show_out(player.line)
			_gone(player.line)


# --- What players say ---------------------------------------------------------------

func _heard(who: int, packet: PackedByteArray) -> void:
	var player: Player = players.get(who)
	match packet[0]:
		Wire.HELLO:
			if not player and _strangers.has(who):
				_hello(who, Wire.heard(packet))
		Wire.PING:
			if packet.size() == 5:
				link.tell(who, Wire.pong(packet.decode_u32(1), NetClock.mine() - _began))
		Wire.STATE:
			if player:
				_moved(player, packet)
		Wire.HIT:
			if player:
				_hit(player, packet)
		Wire.PICK_MAP:
			var which := str(Wire.heard(packet).get("map", ""))
			if player and player == _chooser() and not keep_map and not _next_map and which != map_id and which in GameMap.ids():
				_say("%s picks the map %s" % [player.name, which])
				_next_map = which
				_next_at = time + 0.6 # so that everybody hears of it first
				_tell_all(Wire.talk(Wire.MOVING, {"map": which}))


func _hello(who: int, said: Dictionary) -> void:
	_strangers.erase(who)
	var theirs := Wire.whole(said, "protocol")
	var why := ""
	if theirs != Wire.PROTOCOL:
		why = "old" if theirs < Wire.PROTOCOL else "new"
	elif said.get("map") != map_id or _next_map:
		why = "map"
	elif said.get("chart") != chart:
		why = "chart"
	var key := Wire.line(said.get("key"), 40)
	if why.is_empty() and key:
		for other: Player in players.values(): # the same game, back after its line broke
			if other.key == key:
				link.show_out(other.line)
				_gone(other.line)
	if why.is_empty() and players.size() >= most:
		why = "full"
	if why:
		link.tell(who, Wire.talk(Wire.REFUSED, {"why": why, "map": _next_map if _next_map else map_id}), true)
		_strangers[who] = time - 4.0 # shown out in a moment, once that has arrived
		return
	var player := Player.new()
	player.line = who
	player.key = key
	player.name = Wire.line(said.get("name"))
	if player.name.is_empty():
		player.name = "Водитель"
	var taken := players.values().map(func(one: Player) -> String: return one.name)
	var plain := player.name
	for k in range(2, 99):
		if not player.name in taken:
			break
		player.name = "%s %d" % [plain.left(17), k]
	var ids := players.values().map(func(one: Player) -> int: return one.id)
	player.id = 1
	while player.id in ids:
		player.id += 1
	player.friend = Friend.new(plan, player.id)
	player.friend.name = player.name
	player.friend.paint = clampi(Wire.whole(said, "paint"), 0, 255)
	player.heard = time
	link.tell(who, Wire.talk(Wire.WELCOME, {"id": player.id, "name": title, "you": player.name, "map": map_id, "max": most, "slots": traffic.slots, "time": time,
		"players": players.values().map(_about), "keep_map": keep_map}), true)
	player.beaten = Racers.tallies(said.get("beaten"))
	_tell_all(Wire.talk(Wire.JOINED, _about(player)))
	players[who] = player
	sim.friends.append(player.friend)
	sim.cars.append(player.friend.car)
	_tell_chooser()
	_call_due = minf(_call_due, 1.0)
	_say("%s joined by %s, %d of %d" % [player.name, link.way_of(who), players.size(), most])


func _about(player: Player) -> Dictionary:
	var it := {"id": player.id, "name": player.name, "paint": player.friend.paint}
	if player.friend.is_here():
		it["at"] = [player.friend.guess.last.at.x, player.friend.guess.last.at.y]
	return it


func _moved(player: Player, packet: PackedByteArray) -> void:
	player.states += 1
	var s := Wire.read_state(packet, time)
	if not s or player.states > 90 or s.time < time - 2.0:
		return
	s.id = player.id
	s.time = minf(s.time, time + 0.1)
	player.heard = time
	var first := not player.friend.is_here()
	player.friend.news(s, time)
	player.fresh = true
	if first:
		player.person = sim.racers.add(player.friend.car)
		player.person.beaten = player.beaten
		player.person.far_off = FAR_OFF
	if first or player.friend.guess.jumped:
		traffic.watchers = [[s.at, player.friend.car.forward()]] if traffic.watchers.is_empty() else traffic.watchers
		traffic.arrive(s.at)


func _gone(who: int) -> void:
	_strangers.erase(who)
	var player: Player = players.get(who)
	if not player:
		return
	players.erase(who)
	sim.friends.erase(player.friend)
	sim.cars.erase(player.friend.car)
	if player.person:
		sim.racers.remove(player.person)
	_tell_all(Wire.talk(Wire.LEFT, {"id": player.id}))
	_tell_chooser()
	if players.is_empty():
		traffic.clear()
	_call_due = minf(_call_due, 1.0)
	_say("%s left, %d of %d" % [player.name, players.size(), most])


## Whoever has been here longest may pick the map.
func _chooser() -> Player:
	return players.values()[0] if players else null


func _tell_chooser() -> void:
	if players:
		_tell_all(Wire.talk(Wire.CHOOSER, {"id": 0 if keep_map else _chooser().id}))


# --- What they are told -------------------------------------------------------------

## Passes on what one car gave another. Only cars that are near each other can hit.
func _hit(player: Player, packet: PackedByteArray) -> void:
	player.hits += 1
	var said := Wire.read_hit(packet)
	if not said or player.hits > 60 or not player.friend.is_here():
		return
	if SharedRacers.is_one(said[0]):
		var racer := sim.racers.cast[said[0] - SharedRacers.FIRST]
		if racer.out:
			player.friend.hit_me(said[1], said[2], racer.car)
		return
	for who: int in players:
		var other: Player = players[who]
		if other.id == said[0] and other != player and other.friend.is_here() and other.friend.car.at().distance_to(player.friend.car.at()) < Friend.NEAR * 1.5:
			link.tell(who, Wire.hit(player.id, said[1], said[2]), true)


func _tell_all(packet: PackedByteArray) -> void:
	for who: int in players:
		link.tell(who, packet, true)


## A chase began or ended.
func _chase_news(person: Racers.Person, chase: Pursuit) -> void:
	for player: Player in players.values():
		if player.person == person:
			link.tell(player.line, Wire.chase(chase.racer.who, chase.state, chase.gap, chase.progress()), true)


## The street racers, as cars like those of the players.
func _racing() -> Array[Wire.State]:
	var found: Array[Wire.State] = []
	for racer in sim.racers.cast:
		if racer.out:
			var s := Friend.state_of(racer.car, sim.shared)
			s.id = SharedRacers.FIRST + racer.who
			found.append(s)
	return found


## What the car of a player gave a racer, and the other way round, is worked out here as well as over there.
func _tell_hits(player: Player) -> void:
	var dealt := player.friend.dealt()
	if dealt.is_empty():
		return
	var nearest: Racer
	for racer in sim.racers.cast:
		if racer.out and (not nearest or racer.car.at().distance_to(player.friend.car.at()) < nearest.car.at().distance_to(player.friend.car.at())):
			nearest = racer
	if nearest:
		link.tell(player.line, Wire.hit(SharedRacers.FIRST + nearest.who, dealt[0], dealt[1]), true)


func _tell_world() -> void:
	_worlds += 1
	var racing := _racing()
	var with_traffic := _worlds % TRAFFIC_EVERY == 0
	var streets: Array[Wire.State] = []
	if with_traffic:
		streets = _streets()
	for player: Player in players.values():
		var others: Array[Wire.State] = []
		for other: Player in players.values():
			if other != player and other.fresh:
				others.append(other.friend.guess.last)
		for s in racing:
			var far := s.at.distance_to(player.friend.car.at())
			if far < NEAR or (with_traffic and far < traffic.reach + 80.0):
				others.append(s)
		_tell_hits(player)
		if _worlds % CHASES == 0 and player.person and player.person.chase:
			var chase := player.person.chase
			link.tell(player.line, Wire.chase(chase.racer.who, chase.state, chase.gap, chase.progress()))
		var around: Array[Wire.State] = []
		if with_traffic and player.friend.is_here():
			var here := player.friend.car.at()
			var nearest := {} # place among those that look alike -> car
			for s in streets:
				var far := s.at.distance_squared_to(here)
				var place := s.id % traffic.slots
				if far < pow(traffic.reach + 80.0, 2.0) and (not nearest.has(place) or far < nearest[place].at.distance_squared_to(here)):
					nearest[place] = s
			around.assign(nearest.values())
		link.tell(player.line, Wire.world(time, others, around, with_traffic))
		if player.friend.is_here():
			var fallen := player.snow.news(sim.snow, player.friend.car.at(), time)
			if fallen:
				link.tell(player.line, fallen)
	for player: Player in players.values():
		player.fresh = false


func _streets() -> Array[Wire.State]:
	var found: Array[Wire.State] = []
	for i in traffic.cars.size():
		var car := traffic.cars[i]
		if not car.out:
			continue
		var s := Wire.State.new()
		s.id = i
		s.time = time
		s.at = car.where
		s.velocity = car.velocity
		s.yaw = car.yaw
		var turn := wrapf(car.yaw - _yaws[i], -PI, PI) * WORLDS / TRAFFIC_EVERY
		s.turning = car.yaw_rate if car.loose else (turn if absf(turn) < 2.5 else 0.0)
		_yaws[i] = car.yaw
		s.level = car.level
		s.braking = car.braking
		s.loose = car.loose
		s.life = car.life
		s.signals = FreeCar.HORN if car.is_honking() else 0
		found.append(s)
	return found


# --- The lobby ----------------------------------------------------------------------

func _tell_lobby() -> void:
	var body := {"name": title, "map": map_id, "map_name": plan.map.data.get("name", map_id), "chart": chart, "port": port, "players": players.size(), "max": most, "protocol": Wire.PROTOCOL}
	if _token:
		body["token"] = _token
	_call.request(lobby + "/servers", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))


func _lobby_answered(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var said: Variant = JSON.parse_string(body.get_string_from_utf8()) if code == 200 else null
	if said is Dictionary and said.get("token") is String:
		if _token.is_empty():
			_say("Listed in the lobby")
		_token = said.token
	else:
		_say("The lobby did not take us (%s). Trying again" % (code if code else "no answer"))
		if code == 409:
			_token = ""
