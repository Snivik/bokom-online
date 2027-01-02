class_name Race
extends RefCounted
## One race on a server: who is in it, how far they are, and who wins. People drive on their own computers, and the bots
## here, in the same streets and the same traffic as everybody else. Others may cross its way, also in another race.

const DARK := 0.5 # seconds until everybody has been put on the grid, while their windows are dark
const WAITS := 6.0 # seconds from the word of the leader until it starts
const CLOSES := 1.5 # so many times as long as the first one took, and it is over for the rest
const AT_LEAST := 60.0 # but that many seconds after the first one
const LATEST := 2.5 # and so many times as long as the first bot took, if nobody has come in by then
const GIVES_UP := 75.0 # seconds off the way, or without getting further, and one is out
const CAST := ["Димон", "Саня", "Колян", "Юрец", "Стас", "Жека", "Гоша", "Паша", "Вован", "Макс", "Рустам", "Тимур"]
const CARS := ["ore", "tvaa", "ore9", "tvaaled", "ore", "tvaa2", "tvaa"] # what one sees. Their engines are those of the people, see _line_up


class Entry:
	var player: Room.Player # null for a bot
	var name := ""
	var id := 0 # as others know them on the wire
	var friend: Friend # what the clients need to know of a bot: its car, its paint
	var rival: RaceBot
	var car: FreeCar
	var progress: TownEvent.Progress
	var took := INF # seconds, or points
	var waits := 0.0 # seconds that they start after the first one
	var out := false # gave up, or left the game
	var still := 0.0 # seconds without getting further
	var best := -INF


var meet: Meet
var laps := 1
var starts := 0.0 # the server's time
var drivers: Array[Entry] = [] # in the order of the grid
var over := false # everybody has finished, or is out
var _room: Room
var _placed := false
var _gone := false
var _first := INF # seconds that the first of the people took
var _bot := INF # and the first of the others


func _init(room: Room, of: Meet, now: float, ids: Array) -> void:
	_room = room
	meet = of
	laps = of.laps
	starts = now + WAITS
	_line_up(of.people.duplicate(), ids)


## Who takes part, in the order of the grid. `ids`: numbers for bots that are free.
func _line_up(people: Array, ids: Array) -> void:
	var bots := mini(maxi(meet.cars, Meet.LEAST) - people.size(), ids.size())
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	var from := dice.randi() % CAST.size()
	var sorts := range(RaceBot.SORTS.size())
	for i in sorts.size():
		sorts.append(sorts.pop_at(dice.randi() % (sorts.size() - i)))
	for i in maxi(bots, 0): # with the people behind them
		var one := Entry.new()
		one.name = CAST[(from + i) % CAST.size()]
		one.id = ids[i]
		one.friend = Friend.new(_room.plan, one.id)
		one.friend.name = one.name
		one.friend.kind = CARS[(from + i * 3) % CARS.size()]
		one.friend.paint = dice.randi() % CarKit.PAINTS.size()
		one.car = FreeCar.new(_room.plan)
		one.car.becomes(people[i % people.size()].friend.car.model.numbers) # a race among equals: somebody's engine for each of them
		one.car.held = true
		var like: int = sorts[i % sorts.size()] # of each sort one, so that they do not all drive alike
		one.rival = RaceBot.new(one.car, meet.line, RaceBot.SORTS[like].skill + dice.randf_range(-0.015, 0.015), dice.randi() % 100000, like)
		one.rival.name = one.name
		drivers.append(one)
	people.reverse() # whoever leads stands at the back
	for player: Room.Player in people:
		var one := Entry.new()
		one.player = player
		one.name = player.name
		one.id = player.id
		one.car = player.friend.car
		drivers.append(one)


## What one of those who take part has to know.
func start_for(_player: Room.Player) -> Dictionary:
	return {"i": meet.number, "at": starts, "laps": laps, "grid": drivers.map(func(one: Entry) -> int: return one.id)}


func has(player: Room.Player) -> bool:
	return drivers.any(func(one: Entry) -> bool: return one.player == player and not one.out and one.took == INF)


func tick(delta: float, now: float) -> void:
	if not _placed and now > starts - WAITS + DARK:
		_placed = true
		_put_up()
	var clock := now - starts
	if clock < 0.0 or not _placed:
		return
	if not _gone:
		_gone = true
		for one in drivers:
			if one.rival:
				one.car.held = false
	_follow(delta, clock)


## Everybody on the grid. Nobody who takes part can see it happen.
func _put_up() -> void:
	var file: bool = meet.about.get("file", false)
	var way := meet.route
	for i in drivers.size():
		var one := drivers[i]
		var spot := Meet.place(way, i, file)
		var there := way.beside(spot.x, spot.y)
		_clear(there)
		if one.rival:
			one.car.place(there, way.heading(spot.x), 0.0, way.level(spot.x))
			one.rival.u = one.rival.line.line.locate(there).x
			_room.sim.cars.append(one.car)
			_room.sim.drivers.append(one.rival)
		one.progress = TownEvent.Progress.new(way, there, way.closed, spot.x)


## Nobody who waits at the lights stands in the middle of the grid.
func _clear(there: Vector2) -> void:
	for car in _room.traffic.cars:
		if car.out and not car.convoy and car.where.distance_to(there) < 14.0:
			_room.traffic._send_away(car)


func _follow(delta: float, clock: float) -> void:
	var long := Meet.far(meet.route, laps)
	for one in drivers:
		if one.out:
			continue
		one.progress.follow(one.car.at())
		if one.took < INF:
			continue
		if driven(one) >= long:
			one.took = clock
			if one.rival:
				_bot = minf(_bot, clock)
			else:
				_first = minf(_first, clock)
			_room.meets.finished(self, one)
			continue
		if one.player:
			one.still = one.still + delta
			if one.progress.distance() > one.best + 15.0 and not one.progress.off:
				one.best = one.progress.distance()
				one.still = 0.0
			if one.still > GIVES_UP:
				leave(one.player)
	for one in drivers: # so that it stays a fight, see RaceBot
		if one.rival and one.took == INF:
			var mine := one.progress.distance()
			var gaps := PackedFloat32Array()
			var near := INF
			for other in drivers:
				if other.player and not other.out and other.took == INF:
					gaps.append(other.progress.distance() - mine)
				if other.player:
					near = minf(near, other.car.at().distance_to(one.car.at()))
			one.rival.left = long - driven(one)
			one.rival.unseen = near > RaceBot.SEES_ME
			one.rival.feel(gaps, delta)
			one.rival.misses(one.progress.off, meet.route.at(one.progress.u), delta)
	var still := drivers.any(func(one: Entry) -> bool: return one.player and not one.out and one.took == INF)
	if not over and (not still or clock > minf(maxf(_first * CLOSES, _first + AT_LEAST), _bot * LATEST)):
		over = true


## Metres since the line, and none before the cars stand on the grid.
func driven(one: Entry) -> float:
	return 0.0 if not one.progress else one.progress.distance() - (0.0 if meet.route.closed else Meet.RUN_UP)


func leave(player: Room.Player) -> void:
	for one in drivers:
		if one.player == player and one.took == INF and not one.out:
			one.out = true
			_room.meets.finished(self, one)


## From the first one to the last.
func order() -> Array[Entry]:
	var all: Array[Entry] = drivers.duplicate()
	all.sort_custom(func(a: Entry, b: Entry) -> bool:
		if a.took != b.took:
			return a.took < b.took
		if a.out != b.out:
			return b.out
		return a.progress and b.progress and a.progress.distance() > b.progress.distance())
	return all


## Place, name, seconds, number of everybody. Who still drives gets the time they are heading for; who is out gets none.
func table(now: float) -> Array:
	var rows := []
	var clock := maxf(now - starts, 1.0)
	var long := Meet.far(meet.route, laps)
	var all := order()
	for i in all.size():
		var one := all[i]
		var seconds: float = one.took if one.took < INF else -1.0 if one.out else clock + maxf(long - driven(one), 4.0) / maxf(driven(one) / clock, 10.0)
		rows.append([i + 1, one.name, snappedf(seconds, 0.01), one.id, one.took < INF])
	return rows


## The table as one of them gets it.
func told(_one: Entry, now: float) -> Dictionary:
	return {"i": meet.number, "rows": table(now), "end": over, "laps": laps}
