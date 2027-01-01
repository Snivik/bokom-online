class_name Host
extends Node
## The game server. It needs no window: it has a Room for every map, drives the traffic there, and tells
## every player where the others are. Players' own computers drive their cars.
##
##   godot --headless --path game -- --serve --name="Котаны" --lobby=http://address:24650
##
## Also: --port=24640  --players=16 (on all maps together)  --maps=cats,estate (only these)
##       --map=cats (named in the lobby while nobody is there)
##
## Whoever plays alone has one too, inside the game itself and with only the map they are on: see `own`.

const SILENCE := 8.0 # seconds without a word until somebody is gone
const LOOKERS := 12 # so many may look at the world map without being in

var map_id := GameMap.DEFAULT
var only := PackedStringArray() # maps to have; empty: all there are
var title := "Bokom Online"
var port := Wire.PORT
var most := 16
var lobby := "" # address of the lobby; empty: do not appear there
var quiet := false # says nothing, for tests
var report_every := 60.0 # seconds
var alone: TownPlan # the only map of somebody's own server, which has no port

var link := Link.new()
var rooms := {} # map -> Room
var players := {} # line -> Room.Player
var where := {} # line -> Room
var time := 0.0
var ready_to_play := false
var _began := NetClock.mine()
var _strangers := {} # line -> when they are shown out
var _went := {} # key -> [room, when] of those who have just left: they may be on their way to another map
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
			"--maps": made.only = value.split(",", false)
			"--name": made.title = Wire.line(value, 40)
			"--port": made.port = clampi(int(value), 1, 65535)
			"--players": made.most = clampi(int(value), 1, 64)
			"--report": made.report_every = maxf(float(value), 1.0)
			"--lobby": made.lobby = arg.trim_prefix("--lobby=").trim_suffix("/")
	return made


## The server of somebody who plays alone: part of the game, which ticks it. It knows only the map one is on.
static func own(plan: TownPlan) -> Host:
	var made := Host.new()
	made.alone = plan
	made.most = 1
	made.quiet = true
	made.title = ""
	return made


func _ready() -> void:
	link.opened.connect(func(who: int) -> void: _strangers[who] = time + 6.0)
	link.closed.connect(_gone)
	link.message.connect(_heard)
	if alone:
		set_process(false)
		_open(alone)
		ready_to_play = true
		return
	Engine.max_fps = 60
	for id in only if only else GameMap.ids():
		var plan := TownPlan.of(id) if GameMap.open(id) else null
		if not plan:
			_say("There is no map called %s" % id)
			get_tree().quit(1)
			return
		_open(plan)
		_say("%s is ready" % id)
	if not rooms.has(map_id):
		map_id = rooms.keys()[0]
	TownPlan.forget() # the rooms have them now
	var failed := link.serve(port, most + LOOKERS) # the spare lines are for those who only look, and to tell people that it is full
	if failed:
		_say("Port %d is taken" % port)
		get_tree().quit(1)
		return
	ready_to_play = true
	_say("%s is open on port %d for %d players on %d maps" % [title, port, most, rooms.size()])
	if lobby:
		_call = HTTPRequest.new()
		_call.timeout = 6.0
		_call.request_completed.connect(_lobby_answered)
		add_child(_call)


func _say(words: String) -> void:
	if not quiet:
		print("%s  %s" % [Time.get_datetime_string_from_system(true), words])


func _open(plan: TownPlan) -> void:
	var room := Room.new(plan, link, most, randi())
	rooms[room.id] = room
	add_child(room)


func _process(delta: float) -> void:
	if ready_to_play:
		tick(minf(delta, 0.25))


func tick(delta: float) -> void:
	var from := Time.get_ticks_usec()
	time = NetClock.mine() - _began # not the sum of the frames: a slow one must not hold the clock back
	link.poll(delta)
	_sweep(delta)
	for room: Room in rooms.values():
		room.tick(delta, time)
	_busy += (Time.get_ticks_usec() - from) / 1e6
	_report += delta
	if _report > report_every:
		if players:
			_say("%d players (%s), %.1f%% of a processor, %.1f KB/s out, %.1f KB/s in" % [players.size(), ", ".join(rooms.values().filter(func(room: Room) -> bool: return not room.players.is_empty()).map(func(room: Room) -> String: return "%s %d" % [room.id, room.players.size()])),
				_busy / _report * 100.0, link.sent / 1024.0 / _report, link.received / 1024.0 / _report])
		link.sent = 0
		link.received = 0
		_busy = 0.0
		_report = 0.0
	if _call:
		_call_due -= delta
		if _call_due <= 0.0 and _call.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
			_call_due = 10.0
			_tell_lobby()


func _sweep(delta: float) -> void:
	for line: int in _strangers.keys():
		if time > _strangers[line]:
			_strangers.erase(line)
			link.show_out(line)
	_second += delta
	if _second < 1.0:
		return
	_second = 0.0
	for player: Room.Player in players.values():
		player.states = 0
		player.hits = 0
		player.toys = 0
		player.wishes = 0
		if time - player.heard > SILENCE:
			link.show_out(player.line)
			_gone(player.line)


# --- What players say ---------------------------------------------------------------

func _heard(who: int, packet: PackedByteArray) -> void:
	var player: Room.Player = players.get(who)
	match packet[0]:
		Wire.HELLO:
			if not player and _strangers.has(who):
				_hello(who, Wire.heard(packet))
		Wire.PING:
			if packet.size() == 5:
				link.tell(who, Wire.pong(packet.decode_u32(1), NetClock.mine() - _began))
		Wire.ASK_ROOMS: # somebody looks at the world map
			if not player and _strangers.has(who):
				_strangers[who] = maxf(_strangers[who], time + 12.0)
				link.tell(who, Wire.talk(Wire.ROOMS, {"name": title, "max": most, "protocol": Wire.PROTOCOL, "rooms": about_rooms()}), true)
		_:
			if player:
				where[who].heard(player, packet)


## Every map, and how many are there.
func about_rooms() -> Array:
	return rooms.values().map(func(room: Room) -> Dictionary: return {"map": room.id, "name": room.title, "chart": room.chart, "players": room.players.size()})


func _hello(who: int, said: Dictionary) -> void:
	_strangers.erase(who)
	var theirs := Wire.whole(said, "protocol")
	var room: Room = rooms.get(said.get("map"))
	var why := ""
	if theirs != Wire.PROTOCOL:
		why = "old" if theirs < Wire.PROTOCOL else "new"
	elif not room:
		why = "map"
	elif said.get("chart") != room.chart:
		why = "chart"
	var key := Wire.line(said.get("key"), 40)
	if why.is_empty() and key:
		for other: Room.Player in players.values(): # the same game, back after its line broke, or on another map
			if other.key == key:
				link.show_out(other.line)
				_gone(other.line)
	if why.is_empty() and players.size() >= most:
		why = "full"
	if why:
		link.tell(who, Wire.talk(Wire.REFUSED, {"why": why}), true)
		_strangers[who] = time + 2.0 # shown out in a moment, once that has arrived
		return
	var player := Room.Player.new()
	player.line = who
	player.key = key
	player.name = Wire.line(said.get("name"))
	if player.name.is_empty():
		player.name = "Водитель"
	var taken := players.values().map(func(one: Room.Player) -> String: return one.name)
	var plain := player.name
	for k in range(2, 99):
		if not player.name in taken:
			break
		player.name = "%s %d" % [plain.left(17), k]
	var ids := players.values().map(func(one: Room.Player) -> int: return one.id)
	player.id = 1
	while player.id in ids:
		player.id += 1
	player.friend = Friend.new(room.plan, player.id)
	player.friend.name = player.name
	player.friend.paint = clampi(Wire.whole(said, "paint"), 0, 255)
	player.friend.kind = CarKit.driven(said.get("car"))
	player.friend.toy = Trinkets.known(said.get("toy"))
	player.heard = time
	player.beaten = Racers.tallies(said.get("beaten"))
	players[who] = player
	where[who] = room
	if _went.has(key) and _went[key][0] != room:
		for other: int in (_went[key][0] as Room).players:
			link.tell(other, Wire.talk(Wire.ROOMS, {"rooms": about_rooms(), "who": player.name, "to": room.title}), true)
	_went.erase(key)
	room.enter(player, {"id": player.id, "name": title, "you": player.name, "max": most, "time": time, "rooms": about_rooms()})
	_count_again()
	_say("%s joined %s by %s, %d of %d" % [player.name, room.id, link.way_of(who), players.size(), most])


func _gone(who: int) -> void:
	_strangers.erase(who)
	var player: Room.Player = players.get(who)
	if not player:
		return
	players.erase(who)
	for key: String in _went.keys():
		if time - _went[key][1] > 120.0:
			_went.erase(key)
	if player.key:
		_went[player.key] = [where[who], time]
	where[who].leave(player)
	where.erase(who)
	_count_again()
	_say("%s left, %d of %d" % [player.name, players.size(), most])


## Everybody hears how many are on which map.
func _count_again() -> void:
	_call_due = minf(_call_due, 1.0)
	for who: int in players:
		link.tell(who, Wire.talk(Wire.ROOMS, {"rooms": about_rooms()}), true)


# --- The lobby ----------------------------------------------------------------------

func _tell_lobby() -> void:
	var busiest: Room = rooms[map_id] # the lobby knows one map for each server
	for room: Room in rooms.values():
		if room.players.size() > busiest.players.size():
			busiest = room
	var body := {"name": title, "map": busiest.id, "map_name": busiest.title, "chart": busiest.chart, "port": port, "players": players.size(), "max": most, "protocol": Wire.PROTOCOL}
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
