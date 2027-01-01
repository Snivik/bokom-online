class_name Meets
extends RefCounted
## All gatherings of a map and the races that come out of them, on the server. Several races may run at the same time and
## cross each other. The players hear who waits where, and those who race how they are doing.

const BOTS := 30 # numbers on the wire for cars of the computer that race: so many at once
const RACES := 4 # at once on one map, not counting what nobody but people drive
const WORK := [400, 2000, 6000] # of LineMaker in one tick, until the lines for all bots are there: nobody waits; somebody does; they want to start
const TELLS := 0.25 # seconds between two words about the places in a race
const HEARS := 34.0 # metres from which the lads hear a horn
const AWAY := 6.0 # seconds that one may be further away than GOES without losing one's place

var all: Array[Meet] = []
var races: Array[Race] = []
var _room: Room
var _honked := {} # player -> did they touch the horn a moment ago?
var _gone := {} # player -> seconds that they have been far away
var _due := 0.0
var _leaving := [] # bots that have finished and drive on until nobody looks: [Race.Entry, since when]


func _init(room: Room) -> void:
	_room = room
	for i in room.plan.map.meets.size():
		all.append(Meet.new(room.plan, i))


func tick(delta: float, now: float) -> void:
	var next: Meet = null # whose line is worked on: one where somebody waits comes first
	for meet in all:
		if meet.is_ready():
			if meet.goes:
				_start(meet, now)
		elif not next or meet.hurry() > next.hurry():
			next = meet
	if next:
		next.prepare(_room.plan, _room.sim.snow, WORK[next.hurry()])
	for player: Room.Player in _room.players.values():
		if player.friend.is_here():
			_look_at(player, delta)
	_due -= delta
	var tells := _due <= 0.0
	if tells:
		_due = TELLS
	for race in races.duplicate():
		race.tick(delta, now)
		if tells:
			_tell_places(race, now)
		if race.over:
			_end(race, now)
	if tells:
		_send_home(now)


# --- Gathering ------------------------------------------------------------------------

func _look_at(player: Room.Player, delta: float) -> void:
	var at := player.friend.car.at()
	var honks := player.friend.car.signals & FreeCar.HORN != 0
	var touched: bool = honks and not _honked.get(player, false)
	_honked[player] = honks
	var mine := of(player)
	if mine:
		_gone[player] = _gone.get(player, 0.0) + delta if at.distance_to(mine.at()) > Meet.GOES else 0.0
		if _gone[player] > AWAY:
			_out(player)
		return
	if race_of(player):
		return
	for meet in all:
		var far := at.distance_to(meet.at())
		if far < Meet.COMES and meet.people.is_empty() or far < HEARS and touched and player.friend.car.model.speed < 12.0:
			meet.people.append(player)
			_gone[player] = 0.0
			_tell(meet)
			return


## Is a horn there meant for the lads, and not for a street racer?
func hears(player: Room.Player) -> bool:
	return race_of(player) != null or all.any(func(meet: Meet) -> bool: return player.friend.car.at().distance_to(meet.at()) < HEARS)


func of(player: Room.Player) -> Meet:
	for meet in all:
		if meet.has(player):
			return meet
	return null


func race_of(player: Room.Player) -> Race:
	for race in races:
		if race.has(player):
			return race
	return null


func _out(player: Room.Player) -> void:
	for meet in all:
		if meet.has(player):
			meet.remove(player)
			_tell(meet)
	_gone.erase(player)


## What somebody wants: {do, n}.
func wish(player: Room.Player, said: Dictionary, now: float) -> void:
	player.wishes += 1
	if player.wishes > 20:
		return
	var n := Wire.whole(said, "n")
	match said.get("do"):
		"done":
			var race := race_of(player)
			if race is Trial:
				(race as Trial).hear(player, n)
			return
		"quit":
			for race in races:
				race.leave(player)
			_out(player)
			return
	var meet := of(player)
	if not meet or meet.people[0] != player:
		return
	match said.get("do"):
		"laps":
			meet.laps = clampi(n, 1, Meet.LAPS) if meet.route and meet.route.closed else 1
			_tell(meet)
		"cars":
			meet.cars = clampi(n, Meet.LEAST, Meet.MOST)
			_tell(meet)
		"go":
			meet.goes = true
			if not meet.is_ready():
				_tell(meet)


func _start(meet: Meet, now: float) -> void:
	meet.goes = false
	var is_race := Meet.kind_of(meet.about) == "race"
	if is_race and races.filter(func(race: Race) -> bool: return not race.over and not race is Trial).size() >= RACES:
		_tell(meet)
		return
	for player: Room.Player in meet.people.duplicate():
		if player.friend.car.at().distance_to(meet.at()) > Meet.GOES:
			meet.remove(player)
	if meet.people.is_empty():
		_tell(meet)
		return
	var race := Race.new(_room, meet, now, _free_ids()) if is_race else Trial.new(_room, meet, now, [])
	races.append(race)
	for one in race.drivers:
		if one.rival:
			_room.tell_all(Wire.talk(Wire.JOINED, _about(one)))
	for player: Room.Player in meet.people:
		_room.link.tell(player.line, Wire.talk(Wire.START, race.start_for(player)), true)
		if player.person:
			_room.sim.racers.busy(player.person, true)
		_gone.erase(player)
	meet.tidy()
	_tell(meet)


func _free_ids() -> Array:
	var taken := {}
	for race in races:
		for one in race.drivers:
			taken[one.id] = true
	for one: Array in _leaving:
		taken[one[0].id] = true
	return range(SharedRacers.BOTS, SharedRacers.BOTS + BOTS).filter(func(id: int) -> bool: return not taken.has(id))


## Somebody has left the map.
func gone(player: Room.Player) -> void:
	for race in races:
		race.leave(player)
	for race: Race in races + ([player.raced] if player.raced else []):
		for one: Race.Entry in race.drivers:
			if one.player == player:
				one.player = null # only the name stays
	player.raced = null
	_out(player)
	_honked.erase(player)


# --- Racing -----------------------------------------------------------------------------

## Somebody is in, or out.
func finished(race: Race, one: Race.Entry) -> void:
	if one.player:
		if one.player.person:
			_room.sim.racers.busy(one.player.person, false)
		one.player.raced = race
	if one.rival:
		one.rival.go_home(_room.sim.racers.roads)
	_tell_table(race, maxf(race.starts + (one.took if one.took < INF and not race is Trial else 0.0), _room.time))


## Everybody who has raced and is done gets the table, again whenever it changes.
func _tell_table(race: Race, now: float) -> void:
	for one in race.drivers:
		if one.player and _room.players.has(one.player.line) and one.player.raced == race and (one.took < INF or one.out):
			_room.link.tell(one.player.line, Wire.talk(Wire.RESULTS, race.told(one, now)), true)


func _tell_places(race: Race, now: float) -> void:
	if now < race.starts or race.over or race is Trial:
		return
	var order := race.order()
	for i in order.size():
		var one := order[i]
		if one.player and not one.out and one.took == INF:
			_room.link.tell(one.player.line, Wire.places(i + 1, order.size(), one.progress.off, race.meet.number))


func _end(race: Race, now: float) -> void:
	for one in race.drivers:
		if one.took == INF and not one.out and one.player and one.player.person:
			_room.sim.racers.busy(one.player.person, false)
			one.player.raced = race
			one.out = true
		if one.rival:
			if not one.rival.home:
				one.rival.go_home(_room.sim.racers.roads)
			_leaving.append([one, now])
	_tell_table(race, now)
	races.erase(race)
	_tell(race.meet)


## The cars of the computer leave when nobody sees them, or after a while when nobody is near.
func _send_home(now: float) -> void:
	for row: Array in _leaving.duplicate():
		var one: Race.Entry = row[0]
		var at := one.car.at()
		var near := _room.players.values().any(func(player: Room.Player) -> bool: return player.friend.is_here() and player.friend.car.at().distance_to(at) < 60.0)
		if not _room.sim.racers._is_seen(at) or (now - row[1] > 90.0 and not near):
			_leaving.erase(row)
			_room.sim.cars.erase(one.car)
			_room.sim.drivers.erase(one.rival)
			_room.tell_all(Wire.talk(Wire.LEFT, {"id": one.id}))


## Nobody is on this map any more.
func clear() -> void:
	for race in races:
		for one in race.drivers:
			if one.rival:
				_leaving.append([one, 0.0])
	races.clear()
	for row: Array in _leaving:
		_room.sim.cars.erase(row[0].car)
		_room.sim.drivers.erase(row[0].rival)
	_leaving.clear()
	for meet in all:
		meet.tidy()


## The numbers of the bots that race against somebody, whom they want to know about wherever those are.
func against(player: Room.Player) -> Array:
	for race in races:
		if race.drivers.any(func(one: Race.Entry) -> bool: return one.player == player):
			return race.drivers.map(func(one: Race.Entry) -> int: return one.id if one.rival else 0)
	return []


# --- For those who come, and for everybody ------------------------------------------------

func _tell(meet: Meet) -> void:
	_room.tell_all(Wire.talk(Wire.MEET, told(meet)))


func told(meet: Meet) -> Dictionary:
	return meet.told(races.any(func(race: Race) -> bool: return race.meet == meet))


## Cars of the computer that are about, as the clients know players.
func bots() -> Array[Race.Entry]:
	var found: Array[Race.Entry] = []
	for race in races:
		for one in race.drivers:
			if one.rival:
				found.append(one)
	for row: Array in _leaving:
		found.append(row[0])
	return found


func _about(one: Race.Entry) -> Dictionary:
	return {"id": one.id, "name": one.name, "paint": one.friend.paint, "car": one.friend.kind, "bot": true}


func abouts() -> Array:
	return bots().map(_about)
