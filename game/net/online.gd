class_name Online
extends Node
## Your side of a game with others: joins a server, tells it where you are, and puts the
## others and the shared traffic on your streets. If the line breaks, you drive on
## alone while it calls again. Whoever plays alone does the same with a server of their own,
## which is part of the game: see `join_own`.

const STATES := 30.0 # how often a second the others hear where I am
const KEEP_TRYING := 30.0 # seconds to call again after the line broke
const FIRST_CALL := 16.0 # seconds before giving up on a server that does not answer
const LOADING := 90.0 # and on one that has just been started: it loads all maps first
const SILENCE := 5.0 # seconds without a word: the line is dead, whatever it says
const WHY := {"full": "The server is full", "old": "Your game is older than this server. Ask for the new version", "new": "This server is older than your game",
	"chart": "Your version of this map is different. Ask for the new version", "gone": "The server does not answer", "map": "The server does not have this map"}

static var _key := "" # tells the server that it is me again

var game: Node3D
var link := Link.new()
var address := ""
var port := Wire.PORT
var title := "" # the server's name
var me := 0
var my_name := ""
var most := 0
var rooms := [] # every map of the server: {map, name, players}
var own: Host # the server, if it is part of this game
var friends := {} # id -> Friend
var racers: SharedRacers
var inside := false
var been_inside := false
var patience := FIRST_CALL
var time := NetClock.new()
var _shared: SharedTraffic
var _tried := 0.0
var _heard := 0.0 # seconds since the last word
var _last := NetClock.mine()
var _state_due := 0.0


static func paint_of(name: String) -> int:
	return absi(name.hash()) % CarKit.PAINTS.size()


func join(on: Node3D, to: String, at_port: int) -> void:
	address = to
	port = at_port
	_listen(on)
	link.call_up(address, port)


## Alone: the same game on a server that nobody else can reach. It is there at once.
func join_own(on: Node3D) -> void:
	NetClock.step_by(0.0)
	_last = NetClock.mine()
	own = Host.own(on.plan)
	add_child(own)
	_listen(on)
	link.call_here(own.link)
	while not inside and game.online == self:
		_pass(0.0)


## The server's turn, and then mine.
func _pass(delta: float) -> void:
	NetClock.step_by(delta)
	own.tick(delta)
	link.poll(delta)


func _listen(on: Node3D) -> void:
	game = on
	racers = SharedRacers.new(game.sim)
	if _key.is_empty():
		_key = Crypto.new().generate_random_bytes(12).hex_encode()
	link.opened.connect(_hello)
	link.closed.connect(func(_who: int) -> void: _lost())
	link.message.connect(_heard_from)


## The server's time.
func now() -> float:
	return time.now()


func _hello(_who: int) -> void:
	_heard = 0.0
	time.start_again()
	link.tell(1, Wire.talk(Wire.HELLO, {"protocol": Wire.PROTOCOL, "name": my_name, "paint": paint_of(my_name), "toy": game.cabin.things.toy, "map": game.plan.map.id, "chart": Wire.chart_of(game.plan.map), "key": _key, "beaten": Array(game.racers.beaten)}.merged(CarKit.told(game.car_id))), true)


## Before the cars move, every frame, by `moved` seconds. A slow computer moves them by less than has
## really passed, so this looks at the clock itself.
func tick(moved: float) -> void:
	if own:
		_pass(moved)
	var delta := NetClock.mine() - _last
	_last += delta
	link.poll(delta)
	if game.online != self: # that ended it
		return
	_heard += delta
	if not inside:
		_tried += delta
		if _tried > (KEEP_TRYING if been_inside else patience):
			give_up("gone")
			return
	elif _heard > SILENCE:
		link.hang_up()
		_lost()
	if link.way:
		var question := time.ask(delta)
		if question:
			link.tell(1, question)
	if inside:
		racers.sweep(now())
		for one: Friend in friends.values():
			if one.bot and one.is_here() and now() - one.guess.last.time > 1.5: # the server only tells about those nearby
				one.lose()
		game.sim.shared = now() - (game.sim._left + moved) # so that it is right after the last step


## After the cars have moved.
func tell(delta: float) -> void:
	_state_due -= delta
	if inside and _state_due <= 0.0:
		_state_due = maxf(_state_due + 1.0 / STATES, 0.0)
		link.tell(1, Wire.state(Friend.state_of(game.player, game.sim.shared)))
		for friend: Friend in friends.values() + racers.out.values():
			var dealt := friend.dealt()
			if dealt:
				link.tell(1, Wire.hit(friend.id, dealt[0], dealt[1]), true)


func _heard_from(_who: int, packet: PackedByteArray) -> void:
	_heard = 0.0
	Recorder.note("news")
	match packet[0]:
		Wire.WORLD:
			if inside:
				_world(packet)
		Wire.SNOW:
			if inside:
				SharedSnow.hear(game.sim.snow, packet)
		Wire.HIT:
			var hit := Wire.read_hit(packet)
			if inside and hit and SharedRacers.is_one(hit[0]):
				racers.hit(hit[0], hit[1], hit[2], game.player)
			elif inside and hit and friends.has(hit[0]):
				friends[hit[0]].hit_me(hit[1], hit[2], game.player)
		Wire.CHASE:
			var goes := Wire.read_chase(packet)
			if inside and goes:
				game.racers.tell(goes[0], goes[1], goes[2], goes[3])
		Wire.PONG:
			time.answer(packet)
		Wire.WELCOME:
			_welcome(Wire.heard(packet))
		Wire.REFUSED:
			give_up(str(Wire.heard(packet).get("why", "gone")))
		Wire.JOINED:
			var who := _add(Wire.heard(packet))
			if who and not who.bot:
				game.hud.say("", "%s is here" % who.name, 3.0)
		Wire.LEFT:
			var id := Wire.whole(Wire.heard(packet), "id")
			if friends.has(id):
				if not friends[id].bot:
					game.hud.say("", "%s has gone" % friends[id].name, 3.0)
				_remove(id)
		Wire.ROOMS:
			var said := Wire.heard(packet)
			rooms = read_rooms(said.get("rooms"))
			if said.get("who") and said.get("to"):
				game.hud.say("", "%s is on “%s” now" % [Wire.line(said.who), Wire.line(said.to, 60)], 3.0)
		Wire.MEET:
			if inside:
				game.meets.heard(Wire.heard(packet))
		Wire.START:
			if inside:
				game.meets.start(Wire.heard(packet))
		Wire.PLACES:
			if inside:
				game.meets.places(packet)
		Wire.RESULTS:
			if inside:
				game.meets.results(Wire.heard(packet))
		Wire.TOY:
			var said := Wire.heard(packet)
			var id := Wire.whole(said, "id")
			if inside and friends.has(id):
				_hang(friends[id], said.get("toy"))
		Wire.SEAT:
			var said := Wire.heard(packet)
			var id := Wire.whole(said, "id")
			if inside and friends.has(id):
				friends[id].kind = CarKit.driven(said.get("car"))
				game.looks[friends[id].car].node.queue_free()
				_dress(friends[id])
				_hang(friends[id], friends[id].toy)


## The maps of a server as it tells them, checked.
static func read_rooms(said: Variant) -> Array:
	var found := []
	for one: Variant in said.slice(0, 60) if said is Array else []:
		if one is Dictionary and Wire.line(one.get("map"), 40):
			found.append({"map": Wire.line(one.map, 40), "name": Wire.line(one.get("name"), 60), "chart": Wire.line(one.get("chart"), 64), "players": Wire.whole(one, "players")})
	return found


func _welcome(said: Dictionary) -> void:
	if inside or not said.get("players") is Array:
		return
	me = Wire.whole(said, "id")
	my_name = Wire.line(said.get("you"))
	title = Wire.line(said.get("name"), 40)
	most = Wire.whole(said, "max")
	rooms = read_rooms(said.get("rooms"))
	time.first(said.get("time"))
	inside = true
	_tried = 0.0
	if not been_inside:
		game.play("online")
	been_inside = true
	_shared = SharedTraffic.new(game.traffic, game.sim)
	game.sim.snow.reset()
	var taken: Array[Vector2] = []
	for one: Variant in said.players:
		if one is Dictionary:
			_add(one)
			var at: Variant = one.get("at")
			if at is Array and at.size() == 2 and at[0] is float and at[1] is float:
				taken.append(Vector2(at[0], at[1]))
	for one: Variant in said.get("meets").slice(0, 60) if said.get("meets") is Array else []:
		game.meets.heard(one)
	if not game.has_place:
		game.has_place = true
		_find_place(taken)
	game.hud.say(title if title else str(game.plan.map.data.get("name", "Free roam")), Actions.hint(["map", "controls", "menu"]) if people().is_empty() else "Here already: " + ", ".join(people().map(func(one: Friend) -> String: return one.name)), 6.0)


## The start of the map, or the nearest place to it where nobody stands.
func _find_place(taken: Array[Vector2]) -> void:
	var plan: TownPlan = game.plan
	var by: Highways.Way = game.highways.way_from(game.came_from)
	if by: # from another map: in by the road that leads from there
		for i in 8:
			var at: Vector2 = game.highways.inwards(by, i * 9.0)[0]
			if taken.all(func(other: Vector2) -> bool: return other.distance_to(at) > 8.0):
				game.came_from = ""
				game.come_in(by, i * 9.0)
				return
	var start := GameMap.spot(plan.map.data.start.at)
	var f := GameMap.spot(plan.map.data.start.facing).normalized()
	var r := Track.right_of(f)
	var places := []
	for i in range(-9, 10):
		for j in range(-3, 4):
			places.append(Vector2(i * 6.5, j * 3.0))
	places.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
	for place: Vector2 in places:
		var at := start + f * place.x + r * place.y
		var free: bool = taken.all(func(other: Vector2) -> bool: return absf((other - at).dot(f)) > 5.4 or absf((other - at).dot(r)) > 2.5)
		if free and place != Vector2.ZERO:
			for end: float in [-2.3, 0.0, 2.3]:
				free = free and plan.edge(at + f * end) < -1.2
			var cell := Vector2i((at / Standing.CELL).floor())
			for y in range(-1, 2):
				for x in range(-1, 2):
					for thing: Standing in plan.standing.get(cell + Vector2i(x, y), []):
						free = free and thing.at().distance_to(at) > 3.4 + thing.half.y
		if free:
			game.player.place(at, f)
			break
	game.last_position = game.player.pose(1.0).origin


func _add(said: Dictionary) -> Friend:
	var id := Wire.whole(said, "id")
	var is_bot: bool = said.get("bot") == true
	if id < 1 or id >= SharedRacers.FIRST and not is_bot or SharedRacers.is_one(id) or id == me or friends.has(id) or friends.size() > 64:
		return null
	var one := Friend.new(game.plan, id)
	one.name = Wire.line(said.get("name"))
	one.bot = is_bot
	one.car.races = is_bot # they drive like the street racers, and their snow is as thick
	one.paint = absi(Wire.whole(said, "paint")) % CarKit.PAINTS.size()
	one.kind = CarKit.heard(said)
	friends[id] = one
	game.sim.friends.append(one)
	game.sim.cars.append(one.car)
	_dress(one)
	_hang(one, said.get("toy"))
	return one


## Their car, as one sees it.
func _dress(one: Friend) -> void:
	# Ours stay red, as they came: whoever sits inside sees that too.
	var paint: Color = Color.BLACK if CarKit.facts(one.kind).has("ours") else CarKit.PAINTS[one.paint]
	game.looks[one.car] = CarLook.new(game.town, game, one.kind, paint, fmod(one.id * 0.137, 1.0), game._beam_pattern())


## Those who sit at a computer of their own.
func people() -> Array:
	return friends.values().filter(func(one: Friend) -> bool: return not one.bot)


func _hang(one: Friend, toy: Variant) -> void:
	one.toy = Trinkets.known(toy)
	game.looks[one.car].hang(one.toy)


## I have hung something else on my mirror.
func show_toy() -> void:
	if inside:
		link.tell(1, Wire.talk(Wire.TOY, {"toy": game.cabin.things.toy}), true)


## I sit in another car.
func show_car() -> void:
	if inside:
		link.tell(1, Wire.talk(Wire.SEAT, {"car": game.car_id}), true)


func _remove(id: int) -> void:
	var one: Friend = friends[id]
	friends.erase(id)
	game.sim.friends.erase(one)
	game.sim.cars.erase(one.car)
	game.looks[one.car].node.queue_free()
	game.looks.erase(one.car)


func _world(packet: PackedByteArray) -> void:
	var found := Wire.read_world(packet)
	if found.is_empty():
		return
	for s: Wire.State in found[1]:
		if friends.has(s.id):
			friends[s.id].news(s, now())
		elif SharedRacers.is_one(s.id):
			racers.news(s, now())
	if found[2] != null:
		_shared.news(found[2], now())


func _clear() -> void:
	for id: int in friends.keys():
		_remove(id)
	racers.leave()
	game.meets.clear()
	game.racers.chase = {}
	if _shared:
		_shared.leave()
		_shared = null
	game.hud.tags.clear()
	inside = false


## The line broke. Call again, the other way first: this one may be the trouble.
func _lost() -> void:
	var was := link.way
	if inside:
		_clear()
		_tried = 0.0
		game.hud.say("", "The line to the server broke. Trying again", 6.0)
	link.call_up(address, port, "web" if was != "web" else "UDP")


func give_up(why: String, what := "") -> void:
	var words: String = WHY.get(why, WHY.gone)
	leave()
	game.online = null
	queue_free()
	game.to_main_menu()
	game.menu.note = words % what if "%s" in words else words
	game.menu.open("online")


func leave() -> void:
	_clear()
	link.hang_up()
	if own:
		own.queue_free()
		own = null
		NetClock.run_by_itself()


## For the names above the cars.
func names() -> Array:
	return friends.values().filter(func(one: Friend) -> bool: return one.is_here()).map(func(one: Friend) -> Array:
		return [one.car, game.looks[one.car].node, one.name, CarKit.PAINTS[one.paint], ""])


func _exit_tree() -> void:
	link.hang_up()
