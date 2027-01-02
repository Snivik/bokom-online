class_name Room
extends Node
## One map on a server: its streets, traffic, snow and street racers, and the players who are there. A server has
## one for each map. It works out nothing as long as nobody is in it.

const WORLDS := 30.0 # messages a second to each player
const TRAFFIC_EVERY := 3 # only every so many of them has the traffic
const CHASES := 6 # how often somebody who chases a racer hears how it goes: in every so many of them
const NEAR := 150.0 # metres: racers further away are told as rarely as the traffic
const FAR_OFF := 18.0 # metres further that they hear a horn from: who honks sees things a moment late
const GROUPS := 4 # streets can be full around this many places at once


class Player:
	var line := 0 # of Link
	var id := 0 # 1 to SharedRacers.FIRST - 1, and nobody else on the whole server has it
	var name := ""
	var key := "" # tells that somebody has come back
	var friend: Friend
	var heard := 0.0
	var fresh := false # moved since the last message to the others
	var states := 0 # this second
	var hits := 0 # this second
	var toys := 0 # and cars, this second
	var wishes := 0 # about races, this second
	var snow := SharedSnow.new()
	var person: Racers.Person # for the street racers, once they are on a street
	var beaten: PackedInt32Array
	var raced: Race # the last one, for its table


var id := ""
var plan: TownPlan
var chart := ""
var title := "" # the map's name, for people
var sim: Sim
var traffic: Traffic
var meets: Meets # the lads at the roadside, and their races
var link: Link
var players := {} # line -> Player
var time := 0.0
var _due := 0.0
var _worlds := 0
var _yaws := PackedFloat32Array() # of the traffic when it was last told


## For so many players at most. `dice` decides who comes along in the streets.
func _init(on: TownPlan, by: Link, most: int, dice: int) -> void:
	plan = on
	link = by
	id = plan.map.id
	title = plan.map.data.get("name", id)
	chart = Wire.chart_of(plan.map)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(plan, plan.map.busy(), Vector2(1e6, 1e6), dice, mini(most, GROUPS), true, plan.map.busy_highways())
	traffic.clear()
	_yaws.resize(traffic.cars.size())
	sim = Sim.new(plan, traffic)
	sim.racers = Racers.new(sim, dice + 1)
	sim.racers.on = true
	sim.racers.news.connect(_chase_news)
	meets = Meets.new(self)


## Players, gatherings and races hold each other, and with them the whole map.
func _exit_tree() -> void:
	for player: Player in players.values():
		player.raced = null
	meets.clear()


## `now`: the server's time.
func tick(delta: float, now: float) -> void:
	time = now
	if players.is_empty():
		return
	traffic.watchers.clear()
	for player: Player in players.values():
		if player.friend.is_here():
			traffic.watchers.append([player.friend.car.at(), player.friend.car.forward()])
	sim.shared = time - (sim._left + delta)
	if traffic.watchers:
		meets.tick(delta, time)
		sim.advance(delta)
	_due += delta
	if _due >= 1.0 / WORLDS:
		_due = fmod(_due, 1.0 / WORLDS)
		_tell_world()


# --- Who is here --------------------------------------------------------------------

## Somebody has come. `welcome`: what the server has to say besides.
func enter(player: Player, welcome: Dictionary) -> void:
	link.tell(player.line, Wire.talk(Wire.WELCOME, welcome.merged({"map": id, "slots": traffic.slots, "players": players.values().map(_about) + meets.abouts(), "meets": meets.all.map(meets.told)})), true)
	tell_all(Wire.talk(Wire.JOINED, _about(player)))
	players[player.line] = player
	sim.friends.append(player.friend)
	sim.cars.append(player.friend.car)


func leave(player: Player) -> void:
	players.erase(player.line)
	meets.gone(player)
	sim.friends.erase(player.friend)
	sim.cars.erase(player.friend.car)
	if player.person:
		sim.racers.remove(player.person)
	tell_all(Wire.talk(Wire.LEFT, {"id": player.id}))
	if players.is_empty():
		traffic.clear()
		meets.clear()


func _about(player: Player) -> Dictionary:
	var it: Dictionary = {"id": player.id, "name": player.name, "paint": player.friend.paint, "toy": player.friend.toy}.merged(CarKit.told(player.friend.kind))
	if player.friend.is_here():
		it["at"] = [player.friend.guess.last.at.x, player.friend.guess.last.at.y]
	return it


# --- What players say ---------------------------------------------------------------

func heard(player: Player, packet: PackedByteArray) -> void:
	match packet[0]:
		Wire.STATE:
			_moved(player, packet)
		Wire.HIT:
			_hit(player, packet)
		Wire.TOY:
			_toy(player, Wire.heard(packet).get("toy"))
		Wire.SEAT:
			_car(player, Wire.heard(packet))
		Wire.WISH:
			meets.wish(player, Wire.heard(packet), time)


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
		var line := player.line # and not the player: they hold this function, so they would hold themselves, and with them the whole map
		player.person.elsewhere = func() -> bool: return players.has(line) and meets.hears(players[line])
	if first or player.friend.guess.jumped:
		traffic.watchers = [[s.at, player.friend.car.forward()]] if traffic.watchers.is_empty() else traffic.watchers
		traffic.arrive(s.at)


## Somebody hung something else on their mirror.
func _toy(player: Player, which: Variant) -> void:
	player.toys += 1
	var toy := Trinkets.known(which)
	if player.toys > 8 or toy == player.friend.toy:
		return
	player.friend.toy = toy
	for who: int in players:
		if players[who] != player:
			link.tell(who, Wire.talk(Wire.TOY, {"id": player.id, "toy": toy}), true)


## Somebody sits in another car now. Not in the middle of a race, which would be one among equals no longer.
func _car(player: Player, said: Dictionary) -> void:
	player.toys += 1
	var car := CarKit.heard(said)
	if player.toys > 8 or car == player.friend.kind or meets.race_of(player):
		return
	player.friend.kind = car
	for who: int in players:
		if players[who] != player:
			link.tell(who, Wire.talk(Wire.SEAT, {"id": player.id}.merged(CarKit.told(car))), true)


## Passes on what one car gave another. Only cars that are near each other can hit.
func _hit(player: Player, packet: PackedByteArray) -> void:
	player.hits += 1
	var said := Wire.read_hit(packet)
	if not said or player.hits > 60 or not player.friend.is_here():
		return
	if said[0] >= SharedRacers.FIRST: # one of those that are driven here
		for s: Array in _driven():
			if s[0] == said[0]:
				player.friend.hit_me(said[1], said[2], s[1])
		return
	for who: int in players:
		var other: Player = players[who]
		if other.id == said[0] and other != player and other.friend.is_here() and other.friend.car.at().distance_to(player.friend.car.at()) < Friend.NEAR * 1.5:
			link.tell(who, Wire.hit(player.id, said[1], said[2]), true)


# --- What they are told -------------------------------------------------------------

func tell_all(packet: PackedByteArray) -> void:
	for who: int in players:
		link.tell(who, packet, true)


## A chase began or ended.
func _chase_news(person: Racers.Person, chase: Pursuit) -> void:
	for player: Player in players.values():
		if player.person == person:
			link.tell(player.line, Wire.chase(chase.racer.who, chase.state, chase.gap, chase.progress()), true)


## Every car with a driver of the computer that is out: [number on the wire, car].
func _driven() -> Array:
	var found := []
	for racer in sim.racers.cast:
		if racer.out:
			found.append([SharedRacers.FIRST + racer.who, racer.car])
	for one in meets.bots():
		if one.progress: # on the grid at last
			found.append([one.id, one.car])
	return found


## The same as the clients need to know them: like the cars of players.
func _racing() -> Array[Wire.State]:
	var found: Array[Wire.State] = []
	for one: Array in _driven():
		var s := Friend.state_of(one[1], sim.shared)
		s.id = one[0]
		found.append(s)
	return found


## What the car of a player gave one of those, and the other way round, is worked out here as well as over there.
func _tell_hits(player: Player) -> void:
	var dealt := player.friend.dealt()
	if dealt.is_empty():
		return
	var at := player.friend.car.at()
	var nearest := []
	for one: Array in _driven():
		if not nearest or one[1].at().distance_squared_to(at) < nearest[1].at().distance_squared_to(at):
			nearest = one
	if nearest:
		link.tell(player.line, Wire.hit(nearest[0], dealt[0], dealt[1]), true)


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
		var against := meets.against(player) if with_traffic and racing else []
		for s in racing:
			var far := s.at.distance_to(player.friend.car.at())
			if far < NEAR or (with_traffic and (far < traffic.reach + 80.0 or s.id in against)):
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
		s.signals = int(car.is_honking()) * FreeCar.HORN | car.mood << 1 # only the horn means the same as with everybody else
		found.append(s)
	return found
