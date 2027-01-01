class_name MeetsView
extends Node
## The gatherings as the player has them: lads around a fire at the roadside, who waits there, what one can say to
## them, and the race that comes out of it.

const SEES := 60.0 # metres from which their plans are on the display
const SLOW := 7.0 # metres per second; faster than this one is only driving by
const SHOWS := 16.0 # seconds that the results stay

var game: Node3D
var now: Array[Dictionary] = [] # for each gathering of the map: in (ids, the leader first), laps, cars, goes (the leader has said so), runs
var run: RaceRun # the race that you are in
var _lads: Lads
var _ways: Array[Track] = []
var _honked := false
var _left := 0.0 # seconds that the results are still there


func _init(of: Node3D) -> void:
	game = of


func build() -> void:
	for i: int in game.plan.map.meets.size():
		now.append({})
		_ways.append(null)
	forget()
	_lads = Lads.new(game.town, game.plan)
	add_child(_lads)
	for about: Dictionary in game.plan.map.meets:
		var mark := [GameMap.spot(about.at), about.get("name", ""), "", false]
		game.hud.map.meets.append(mark)
	game.navigator.meets = game.hud.map.meets


## Nobody is anywhere, as far as we know.
func forget() -> void:
	for i in now.size():
		var about: Dictionary = game.plan.map.meets[i]
		now[i] = {"in": [], "laps": clampi(int(about.get("laps", 1)), 1, Meet.LAPS), "cars": Meet.LEAST, "goes": false, "runs": false}


## The way of a race there. The first time it takes a moment.
func way(i: int) -> Track:
	if not _ways[i]:
		_ways[i] = Meet.way_of(game.plan, game.plan.map.meets[i])
	return _ways[i]


# --- What the server says -------------------------------------------------------------

func heard(said: Variant) -> void:
	if not said is Dictionary:
		return
	var i := Wire.whole(said, "i")
	if i < 0 or i >= now.size() or not said.get("in") is Array:
		return
	var waiting := []
	for id: Variant in said["in"]:
		if id is float or id is int:
			waiting.append(int(id))
	now[i] = {"in": waiting, "laps": clampi(Wire.whole(said, "laps"), 1, Meet.LAPS), "cars": clampi(Wire.whole(said, "cars"), Meet.LEAST, Meet.MOST), "goes": said.get("goes") == true, "runs": said.get("runs") == true}
	if game.menu.page == "meet":
		if leads() == i:
			game.menu.open("meet")
		else:
			game.menu.close()


func start(said: Dictionary) -> void:
	var one := RaceRun.new()
	if not one.setup(game, said):
		one.free()
		return
	stop()
	game.leave_menu()
	game._take_over()
	game.menu.cut()
	game.hud.table = {}
	run = one
	game.event = one
	add_child(one)
	one.begin()


func places(packet: PackedByteArray) -> void:
	var said := Wire.read_places(packet)
	if run and said and said[3] == run.number:
		run.place = said[0]
		run.of = said[1]


## The table: whoever is in it has finished, or is heading for that time.
func results(said: Dictionary) -> void:
	var rows := []
	var mine := []
	for row: Variant in said.get("rows").slice(0, 40) if said.get("rows") is Array else []:
		if row is Array and row.size() == 5 and row[2] is float:
			var is_me: bool = int(row[3]) == game.online.me
			rows.append([int(row[0]), Wire.line(row[1]), Look.time(row[2]) if row[2] >= 0.0 else "—", is_me, row[4] == true])
			if is_me:
				mine = [int(row[0]), row[2], row[4] == true]
	var i := Wire.whole(said, "i")
	if mine.is_empty() or i < 0 or i >= now.size():
		return
	var about: Dictionary = game.plan.map.meets[i]
	if run and run.number == i:
		stop()
		var line: String = about.get("name", "")
		var key := Records.key(game.plan.map.id, "meet_%s_%d" % [about.get("id", str(i)), Wire.whole(said, "laps")])
		if mine[2] and game.records.beat(key, mine[1], true):
			line += " · your best time so far"
		game.hud.table = {"title": TownEvent.title_for(mine[0], rows.size()) if mine[2] else "Not finished", "line": line, "rows": rows}
		_left = SHOWS
	elif _left > 0.0 and game.hud.table:
		game.hud.table.rows = rows
		if mine[2]:
			game.hud.table.title = TownEvent.title_for(mine[0], rows.size())
		_left = maxf(_left, SHOWS * 0.5)


# --- What the player does ---------------------------------------------------------------

## The one that waits for you to say go, or -1.
func leads() -> int:
	for i in now.size():
		if now[i]["in"] and now[i]["in"][0] == game.online.me:
			return i
	return -1


func waits() -> int:
	for i in now.size():
		if game.online.me in now[i]["in"]:
			return i
	return -1


func wish(what: String, n := 0) -> void:
	if game.online:
		game.online.link.tell(1, Wire.talk(Wire.WISH, {"do": what, "n": n}), true)


## Out of the race, back into the night.
func quit() -> void:
	wish("quit")
	stop()


func stop() -> void:
	if run:
		run.leave()
		run.queue_free()
		if game.event == run:
			game.event = null
		run = null


## The line broke, or you go somewhere else.
func clear() -> void:
	stop()
	forget()
	game.hud.meet = {}
	game.hud.table = {}
	if game.menu.page == "meet":
		game.menu.close()


func tick(delta: float) -> void:
	_lads.tick(delta, game.cabin.global_position + Vector3.UP)
	_left = maxf(_left - delta, 0.0)
	if _left <= 0.0 and game.hud.table:
		game.hud.table = {}
	var honks: bool = game.player.signals & FreeCar.HORN != 0
	var touched := honks and not _honked
	_honked = honks
	game.hud.meet = {}
	if not game.online or not game.online.inside or game.event or game.in_menu:
		return
	for i in now.size():
		var mark: Array = game.hud.map.meets[i]
		mark[2] = "racing" if now[i].runs else "" if now[i]["in"].is_empty() else "%d waiting" % now[i]["in"].size()
		mark[3] = now[i].runs or not now[i]["in"].is_empty()
	var at: Vector2 = game.player.at()
	for i in now.size():
		var about: Dictionary = game.plan.map.meets[i]
		if at.distance_to(GameMap.spot(about.at)) > SEES or game.menu.page == "meet":
			continue
		var slow: bool = game.player.model.speed < SLOW
		game.hud.meet = _words(i, slow)
		if touched and slow and leads() == i:
			game.hud.say("", "", 0.0)
			game.menu.open("meet")


func _words(i: int, slow: bool) -> Dictionary:
	var about: Dictionary = game.plan.map.meets[i]
	var waiting: Array = now[i]["in"]
	var horn: String = Actions.called("horn")
	var line := RaceRun.how_far(way(i), now[i].laps)
	var hint := "A race is on its way" if now[i].runs else ""
	if leads() == i:
		line += " · " + ("you lead" if waiting.size() == 1 else "with you: " + ", ".join(waiting.slice(1).map(_name)))
		hint = "%s: laps, cars, start" % horn
	elif game.online.me in waiting:
		line += " · %s leads" % _name(waiting[0])
		hint = "You are in. Drive away if you change your mind"
	elif waiting:
		line += " · %s waits" % _name(waiting[0])
		hint = "%s: join" % horn if slow else ""
	elif slow and not hint:
		hint = "Stop beside them" 
	return {"name": about.get("name", ""), "line": line, "hint": hint}


func _name(id: int) -> String:
	return "you" if id == game.online.me else game.online.friends[id].name if game.online.friends.has(id) else "somebody"
