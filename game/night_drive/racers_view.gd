class_name RacersView
extends Node
## What the player has of the street racers: their cars with all that is stuck to them, and in words and
## numbers how a chase goes. Alone they are those of Sim; with others the server says where they are.

## In the order of Racer.CAST. `glow`: light under the car; `fogs`: yellow lamps below the bumper;
## `bar`: metres above the road of the lamps on the roof; `says`: on the back, at this height and this far back, so many
## metres wide, and leaning forward by so many degrees if it sticks to the rear window.
const TRIMS := [
	{"bar": 1.98, "says": ["ТАНКИ ГРЯЗИ НЕ БОЯТСЯ", 1.44, 1.90, 1.00]},
	{"fogs": true, "says": ["БЕЗ ТОРМОЗОВ", 1.245, 1.068, 0.56, 42.0]},
	{"glow": Color(0.10, 0.30, 1.0), "says": ["УСПЕЮ", 0.80, 2.07, 0.42]},
	{"fogs": true, "says": ["НЕ УВЕРЕН — НЕ ОБГОНЯЙ", 0.81, 2.08, 0.80]},
	{"glow": Color(0.62, 0.10, 1.0), "says": ["КОТЛЕТА", 0.84, 2.08, 0.50]},
]
const HINTS := 40.0 # metres from which a horn is heard

var game: Node3D
var beaten := PackedInt32Array() # how often the player has beaten everybody in the cast
var chase := {} # who, state, gap, progress; empty if there is none
var _person: Racers.Person
var _looks: Array[CarLook] = []
var _out := {} # number in the cast -> FreeCar, of those one can see
var _asked := false # the player has found out about the horn


func _init(of: Node3D) -> void:
	game = of
	beaten = Racers.tallies(game.records.remembered("beaten", []))


func build(pattern: Texture2D) -> void:
	for who in Racer.CAST.size():
		var about: Dictionary = Racer.CAST[who]
		var look := CarLook.new(game.town, game, about.car, about.paint, about.get("plate", 0.13 + 0.17 * who), pattern)
		look.add_high_beams(game.town)
		_trim(look, TRIMS[who])
		# Drawn once behind the menu, or the first one to come by would make the picture stop for a moment.
		look.node.transform = game.camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(who * 3.0 - 6.0, -1.0, -14.0))
		_looks.append(look)
	var racers: Racers = game.sim.racers
	_person = racers.add(game.player)
	_person.beaten = beaten.duplicate()
	racers.news.connect(func(_who: Racers.Person, of: Pursuit) -> void: tell(of.racer.who, of.state, of.gap, of.progress()))


func _trim(look: CarLook, about: Dictionary) -> void:
	var town: Town = game.town
	var words := town.sign_text(about.says[0], Transform3D(Basis(Vector3.LEFT, deg_to_rad(about.says[4] if about.says.size() > 4 else 0.0)), Vector3(0.0, about.says[1], about.says[2])), Color(0.85, 0.85, 0.82), 0.09, false)
	words.reparent(look.node, false)
	words.pixel_size = about.says[3] / words.font.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, words.font_size).x
	if about.has("glow"):
		var light := Decal.new() # on the snow, and not through the floor of the car as a lamp would
		var spot := GradientTexture2D.new()
		spot.gradient = Gradient.new()
		spot.gradient.colors = PackedColorArray([Color.WHITE, Color(0.55, 0.55, 0.55), Color.BLACK])
		spot.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(1.0, 0.5)
		light.texture_emission = spot
		light.modulate = about.glow
		light.emission_energy = 2.2
		light.size = Vector3(3.6, 0.7, 6.0)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 120.0
		light.distance_fade_length = 30.0
		look.node.add_child(light)
	if about.has("fogs"):
		town.halo([-0.42, 0.42].map(func(x: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, 0.36, look.lamp.z - 0.05))), Color(1.0, 0.72, 0.12), 1.3, 1.2, look.node)
	if about.has("bar"):
		var rail := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.16, 0.05, 0.05)
		rail.mesh = box
		rail.position = Vector3(0.0, about.bar - 0.10, -0.35)
		look.node.add_child(rail)
		var places := [-0.48, -0.16, 0.16, 0.48].map(func(x: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, about.bar, -0.40)))
		town.halo(places, Color(1.0, 0.92, 0.74), 1.0, 1.1, look.node)


## Before the cars are drawn.
func tick(delta: float) -> void:
	_person.facing = game.traffic.facing
	var now := {}
	if game.online:
		for who: int in game.online.racers.out:
			now[who] = game.online.racers.out[who].car
	else:
		for racer: Racer in game.sim.racers.cast:
			if racer.out:
				now[racer.who] = racer.car
		if chase and _person.chase:
			chase.gap = _person.chase.gap
			chase.progress = _person.chase.progress()
	for who in _looks.size():
		var car: FreeCar = now.get(who)
		if _out.get(who) != car:
			game.looks.erase(_out.get(who))
			_out.erase(who)
			if car:
				_out[who] = car
				game.looks[car] = _looks[who]
		_looks[who].node.visible = car != null
	game.hud.chase = {} if chase.is_empty() else {"name": Racer.CAST[chase.who].name, "state": chase.state, "progress": chase.progress,
		"gap": lerpf(game.hud.chase.get("gap", chase.gap), chase.gap, 1.0 - exp(-delta * 8.0))}


## Their cars are not for `leave_event` to throw away.
func put_away() -> void:
	game.sim.racers.on = false
	chase = {}
	for who: int in _out:
		game.looks.erase(_out[who])
		_looks[who].node.visible = false
	_out.clear()


func horn_of(car: FreeCar) -> float:
	var who: Variant = _out.find_key(car)
	return Racer.CAST[who].horn if who != null else 1.0


## For the names above the cars.
func names() -> Array:
	var found := []
	for who: int in _out:
		var car: FreeCar = _out[who]
		var hint := ""
		if not _asked and not chase and car.at().distance_to(game.player.at()) < HINTS:
			hint = "%s: honk for a race" % Actions.called("horn")
		found.append([car, _looks[who].node, Racer.CAST[who].name, Look.LAMP, hint])
	return found


## News of the player's own chase.
func tell(who: int, state: int, gap: float, progress: float) -> void:
	var before: int = chase.state if chase and chase.who == who else Pursuit.OFF
	chase = {"who": who, "state": state, "gap": gap, "progress": progress} if state <= Pursuit.SHAKES else {}
	if state == before:
		return
	_asked = true
	var name: String = Racer.CAST[who].name
	match state:
		Pursuit.ON:
			game.hud.say("", "%s is past you again. Catch up" % name if before == Pursuit.SHAKES else "%s is in. Catch up and pass" % name, 3.0)
		Pursuit.SHAKES:
			game.hud.say("", "Now shake %s off" % name if before == Pursuit.ON else "%s is in, and right behind you. Get away" % name, 3.0)
		Pursuit.PASSED:
			beaten[who] = mini(beaten[who] + 1, Racers.MOST)
			_person.beaten = beaten.duplicate()
			game.records.remember("beaten", Array(beaten))
			var times := "" if beaten[who] == 1 else ". That makes %d times" % beaten[who]
			game.hud.say("Respect", "You shook %s off" % name + times, 4.5)
		Pursuit.LOST:
			game.hud.say("", "%s got away. Another time" % name, 3.5)
		Pursuit.TAKEN:
			game.hud.say("", "Somebody passed %s before you" % name, 3.5)
		Pursuit.OFF:
			game.hud.say("", "%s has had enough for tonight" % name, 3.0)


## Everybody who has been beaten, in a line. Empty if that is nobody.
func respect() -> String:
	var found := []
	for who in beaten.size():
		if beaten[who]:
			found.append("%s %d" % [Racer.CAST[who].name, beaten[who]])
	return ", ".join(found)
