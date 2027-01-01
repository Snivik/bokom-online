class_name Trial
extends Race
## What people do each for themselves, see `kind` in Meet: a rally stage, a drift contest or an errand. Everybody's own game knows
## how it went, and says so; this one keeps them together and makes the table. As many as like to can be at it at the same time,
## also from the same place.

const APART := 15.0 # seconds from one to the next on a rally stage
const GOES := 4.0 # seconds until it starts where nobody is put anywhere
const LATE := 3.0 # seconds that the news of somebody's result may take
const AWAY := 3600.0 # seconds, and whoever is not back by then is out
const MOST := 1e6 # points


func _line_up(people: Array, _ids: Array) -> void:
	for player: Room.Player in people:
		var one := Entry.new()
		one.player = player
		one.name = player.name
		one.id = player.id
		one.car = player.friend.car
		one.waits = APART * drivers.size() if _kind() == "rally" else 0.0
		drivers.append(one)
	if _kind() == "errand":
		starts += GOES - WAITS


func _kind() -> String:
	return Meet.kind_of(meet.about)


func start_for(player: Room.Player) -> Dictionary:
	var said := super(player)
	for one in drivers:
		if one.player == player:
			said.at += one.waits
	return said


func tick(_delta: float, now: float) -> void:
	if not _placed and now > starts - WAITS + DARK:
		_placed = true
		for i in drivers.size():
			var spot := Meet.stand(_room.plan, meet.about, meet.route, i)
			if spot:
				_clear(spot[0])
	if now - starts > AWAY:
		for one in drivers:
			if one.player:
				leave(one.player)
	over = not drivers.any(func(one: Entry) -> bool: return one.player and not one.out and one.took == INF)


## Somebody says how it went: thousandths of a second, or points. Believed as far as the clock allows.
func hear(player: Room.Player, n: int) -> void:
	for one in drivers:
		if one.player != player or one.out or one.took < INF:
			continue
		var clock := _room.time - starts - one.waits
		if _kind() == "drift":
			if clock < float(meet.about.get("seconds", 0.0)) - LATE:
				return
			one.took = clampf(n, 0.0, MOST)
		else:
			if clock <= 0.0:
				return
			one.took = clampf(n / 1000.0, maxf(clock - LATE, 0.0), clock)
		_room.meets.finished(self, one)


## With the locals, who have done it before. Their times are for a car like that of whoever looks.
func told(to: Entry, _now: float) -> Dictionary:
	var points := _kind() == "drift"
	var all := [] # name, result, number of whoever it is, is that it?
	for one in drivers:
		all.append([one.name, one.took if one.took < INF else -1.0, one.id, one.took < INF])
	if _kind() == "rally":
		var par := float(meet.about.par) * float(CarKit.facts(to.player.friend.kind).get("slower", 1.0))
		for who: Dictionary in meet.about.get("times", []):
			all.append([who.name, par * float(who.pace), 0, true])
	for who: Dictionary in meet.about.get("scores", []):
		all.append([who.name, float(who.score), 0, true])
	all.sort_custom(func(a: Array, b: Array) -> bool:
		if a[3] != b[3]:
			return a[3]
		return a[1] > b[1] if points else a[1] < b[1])
	var rows := []
	for i in all.size():
		rows.append([i + 1, all[i][0], snappedf(all[i][1], 0.01), all[i][2], all[i][3]])
	return {"i": meet.number, "rows": rows, "end": over, "laps": laps}
