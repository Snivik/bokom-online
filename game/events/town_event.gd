class_name TownEvent
extends Node
## Something to do on a map, begun at a gathering: the countdown, maybe a way with its marks, and your part in it. Each kind is a
## subclass that fills in `prepare`, `update` and `rescue`. The server says when it starts, and the town around goes on as before,
## with everybody else in it. What happens where comes from the gathering (`data`, see docs/map-format.md).


## How far along the route a car is. Cutting across the town does not count.
class Progress:
	var route: Track
	var u := 0.0
	var laps := 0
	var off := false # too far from the route

	## `about`: metres along the route, where it passes the same place twice.
	func _init(on: Track, at: Vector2, behind_line := false, about := -1.0) -> void:
		route = on
		u = route.locate(at, about).x
		if behind_line and u > route.length * 0.5:
			laps = -1

	func distance() -> float:
		return laps * route.length + u

	func follow(at: Vector2) -> void:
		var spot := route.locate(at, u, 45.0)
		off = absf(spot.y) > 26.0 or route.at(spot.x).distance_to(at) > 26.0
		if off: # back on the course a bit further along? A longer cut than this does not count.
			spot = route.locate(at, u, 160.0)
			off = route.at(spot.x).distance_to(at) > 10.0
		if off:
			return
		if route.closed:
			if spot.x < route.length * 0.25 and u > route.length * 0.75:
				laps += 1
			elif spot.x > route.length * 0.75 and u < route.length * 0.25:
				laps -= 1
		u = spot.x


var game: Node3D
var data := {} # what the map says about it
var number := 0 # of the map's gatherings
var route: Track
var laps := 1
var starts := 0.0 # the server's time
var slot := 0 # where you stand on the grid
var of := 0 # how many take part
var clock := -99.0 # below 0 while counting down
var over := false # for you: the server makes the table
var title := "" # over that table, if it is not about the place
var line := "" # and below
var notes: Array[Dictionary] = [] # bends worth a warning: u, way, grade
var props := Node3D.new()
var _beeps := AudioStreamPlayer.new()
var _counted := 9
var _went := false


## The way an event goes, down the middle of the road.
static func route_of(plan: TownPlan, from: Dictionary) -> Track:
	var closed: bool = from.get("closed", false)
	var way := plan.route(from.stops.map(GameMap.spot), closed, from.get("shut", []), not closed and plan.network)
	return plan.trace(way.starting_at(from.get("start", 0.0))) if closed else way


## The event that a gathering is about. `said`: what the server told, see Race.start_for. Null if that makes no sense.
static func from(on: Node3D, said: Dictionary) -> TownEvent:
	var which := Wire.whole(said, "i", -1)
	var grid: Variant = said.get("grid")
	if which < 0 or which >= on.plan.map.meets.size() or not grid is Array:
		return null
	var place: int = grid.map(func(id: Variant) -> int: return int(id) if id is float or id is int else 0).find(on.online.me)
	if place < 0:
		return null
	var about: Dictionary = on.plan.map.meets[which]
	var made: TownEvent = {"rally": RallyStage, "drift": DriftContest, "errand": Errand}.get(Meet.kind_of(about), RaceRun).new()
	made.game = on
	made.data = about
	made.number = which
	made.laps = clampi(Wire.whole(said, "laps"), 1, Meet.LAPS)
	made.starts = said.get("at") if said.get("at") is float else on.online.now()
	made.slot = place
	made.of = grid.size()
	return made


func begin() -> void:
	add_child(props)
	_beeps.bus = Volumes.bus("inside")
	add_child(_beeps)
	route = Meet.way_of(game.plan, data)
	if route:
		notes = read_notes(route)
		game.navigator.route = route
		_mark_turns()
	var stand := Meet.stand(game.plan, data, route, slot)
	if stand:
		game.player.place(stand[0], stand[1], 0.0, stand[2])
	game.player.held = true
	game.last_position = game.player.pose(1.0).origin
	clock = game.online.now() - starts
	prepare()


func prepare() -> void:
	pass


func update(_delta: float) -> void:
	pass


func rescue() -> void:
	pass


func knocked(_speed: float) -> void:
	pass


## It is over for you, one way or another.
func leave() -> void:
	game.player.held = false
	game.navigator.route = null
	game.hud.rows = []
	game.hud.note = {}
	game.hud.big = ""


func tick(delta: float) -> void:
	clock = game.online.now() - starts
	if clock < 0.0:
		var count := ceili(-clock)
		if count != _counted and count <= 3:
			_beep(520.0, 0.16)
		_counted = count
		game.hud.big = str(count) if count <= 3 else ""
	elif not _went:
		_went = true
		_beep(1040.0, 0.45)
		game.hud.big = ""
		game.hud.say("ПОЕХАЛИ!", "", 1.4)
		game.player.held = false
	if not over:
		update(delta)


## How long the words at the start stay: until the countdown.
func until_go() -> float:
	return maxf(-clock - 3.0, 1.5)


static func title_for(place: int, of: int) -> String:
	if place == 1:
		return "Победа!"
	return "Last" if place == of else ["Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh"][mini(place, 7) - 2]


## It is done: tell the server, which answers with the table. `result`: seconds, or points.
func finish(result: float) -> void:
	over = true
	_beep(780.0, 0.6)
	game.meets.wish("done", roundi(result * (1.0 if Meet.kind_of(data) == "drift" else 1000.0)))


func _beep(pitch: float, seconds: float) -> void:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var data := PackedByteArray()
	var n := int(seconds * 22050)
	data.resize(n * 2)
	for i in n:
		var t := i / 22050.0
		data.encode_s16(i * 2, int(9000.0 * sin(TAU * pitch * t) * minf(1.0, t * 80.0) * exp(-t * 3.0 / seconds)))
	wave.data = data
	_beeps.stream = wave
	_beeps.volume_db = -9.0
	if is_inside_tree():
		_beeps.play()


# --- Bends --------------------------------------------------------------------------

## Every bend a co-driver would call. Grade 1 is a hairpin, 5 hardly slows you down.
static func read_notes(on: Track) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var u := 4.0
	while u < on.length - 4.0:
		var bend := on.bend(u, 8.0)
		if absf(bend) > 1.0 / 105.0:
			var way := -signf(bend)
			var from := u
			var sharpest := 0.0
			var turned := 0.0
			while u < on.length - 4.0 and on.bend(u, 8.0) * -way > 1.0 / 130.0:
				sharpest = maxf(sharpest, absf(on.bend(u, 8.0)))
				turned += absf(on.bend(u, 8.0)) * 3.0
				u += 3.0
			if turned > 0.30:
				var radius := 1.0 / sharpest
				var grade := 1 if radius < 11.0 else 2 if radius < 19.0 else 3 if radius < 38.0 else 4 if radius < 68.0 else 5
				found.append({"u": from, "to": u, "way": way, "grade": grade})
		u += 3.0
	return found


## Show the next bend early enough for the speed.
func call_bend(progress: Progress) -> void:
	game.hud.note = {}
	for note in notes:
		var far: float = note.u - progress.u
		if route.closed:
			far = wrapf(far, -route.length * 0.5, route.length * 0.5)
		if far > -6.0 and far < 45.0 + game.speed * 4.5:
			game.hud.note = {"way": note.way, "grade": note.grade, "far": maxf(far, 0.0)}
			return


# --- What is put up on the road ---------------------------------------------------------

## Lit arrows on the outside of every sharp turn.
func _mark_turns() -> void:
	var picture := Image.create(96, 64, true, Image.FORMAT_RGB8)
	for y in 64:
		for x in 96:
			picture.set_pixel(x, y, Color(1.0, 0.95, 0.85) if (x + absi(y - 32)) % 48 < 20 else Color(0.85, 0.05, 0.02))
	picture.generate_mipmaps()
	var material: ShaderMaterial = game.town.shader("reflective", {"face": ImageTexture.create_from_image(picture), "glow": 0.75, "beam": 4.0})
	var board := MeshKit.flat(Vector3(-0.9, 0.6, 0), Vector3(0.9, 0.6, 0), Vector3(0.9, -0.6, 0), Vector3(-0.9, -0.6, 0))
	var flares := []
	for note in notes:
		if note.grade > 3 or (game.plan.network and [note.u, note.to].all(func(u: float) -> bool: return game.plan.kind_at(route.at(u), route.level(u)).name == "court")): # everybody knows their own yard
			continue
		var middle: float = lerpf(note.u, note.to, 0.55)
		var on := route.level(middle)
		var incoming := route.heading(note.u - 6.0)
		for k in 3:
			var from := route.beside(middle, 0.0)
			var out: Vector2 = (incoming * 1.0 - Track.right_of(incoming) * note.way * (0.1 + 0.45 * k)).normalized()
			var spot := from
			for push in 60:
				spot = from + out * (push * 0.8)
				if game.plan.edge(spot, on) > 1.7:
					break
			var place := Transform3D(Basis.looking_at(Vector3(incoming.x, 0, incoming.y)) * Basis.from_scale(Vector3(note.way, 1, 1)), Vector3(spot.x, 1.75 + game.plan.height(spot, on), spot.y))
			MeshKit.add(props, board, material, place, 1, false)
			if k == 1:
				flares.append(Transform3D(Basis.IDENTITY, Vector3(spot.x, 2.6 + game.plan.height(spot, on), spot.y)))
	_flares(flares, Color(1.0, 0.12, 0.05))


func _flares(places: Array, colour: Color) -> void:
	if places.is_empty():
		return
	game.town.halo(places, colour, 3.0, 1.6, props)
	for place: Transform3D in places:
		var light := OmniLight3D.new()
		light.position = place.origin
		light.light_color = colour
		light.light_energy = 26.0
		light.omni_range = 20.0
		light.omni_attenuation = 2.0
		light.light_cull_mask = 1
		light.distance_fade_enabled = true
		light.distance_fade_begin = 130.0
		light.distance_fade_length = 40.0
		props.add_child(light)


## A banner across the road.
func gate(u: float, text: String, colour: Color) -> void:
	var on := route.level(u)
	var place := route.frame(u, 0.0, game.plan.height(route.at(u), on))
	var wide := 0.0
	while wide < 14.0 and game.plan.edge(route.beside(u, wide), on) < 1.2 and game.plan.edge(route.beside(u, -wide), on) < 14.0:
		wide += 0.5
	var dark := Town.paint(Color(0.05, 0.05, 0.06), 0.6)
	for side: float in [-1.0, 1.0]:
		MeshKit.add(props, MeshKit.rounded_box(Vector3(0.22, 5.9, 0.22), 0.04, 2), dark, place * Transform3D(Basis.IDENTITY, Vector3(side * wide, 2.95, 0)))
	MeshKit.add(props, MeshKit.rounded_box(Vector3(wide * 2.0 + 0.4, 1.15, 0.16), 0.04, 2), Town.glowing(colour, 0.55), place * Transform3D(Basis.IDENTITY, Vector3(0, 5.35, 0)), 1, false)
	for way in 2:
		var label: Label3D = game.town.sign_text(text, Transform3D.IDENTITY, Color(1, 1, 1), 0.95)
		label.reparent(props, false)
		label.transform = place * Transform3D(Basis(Vector3.UP, PI * way), Vector3(0, 5.35, 0.10 if way == 0 else -0.10))
	_flares([place * Transform3D(Basis.IDENTITY, Vector3(-wide, 4.6, 0.3)), place * Transform3D(Basis.IDENTITY, Vector3(wide, 4.6, 0.3))], colour)
