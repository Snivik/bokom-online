class_name CarLook
extends RefCounted
## Body, lamps and turning wheels of a car seen from outside.

## Which indicators flash, and how bright. See car_lamps.gdshader.
const BOTH := 9.0
const LEFT := -9.0
const RIGHT := 59.0
const LOCK := 0.62 # radians that front wheels turn at most. The driving model steers into a slide by more, where no wheel could follow
const BEHIND := 0.8
const JOLTS := 0.035 # times for each metre that a loose wire loses touch: about once in two seconds in town
const WARMS := 10.0 # by so much a second a bulb becomes brighter or darker: a brake lamp is there in 0.14 s, not in one picture

var node := Node3D.new()
var kind := "" # of car
var lamp := Vector3(0.5, 0.66, -2.0) # right-hand headlamp

var flashes := false # its high beams are on
var lit := 1.0 # 0 while its lamps are still off
var power: Electrics # if it is old enough for its lamps to follow the engine
var _driver: MeshInstance3D # who sits in it, if one can see them
var _turns := 0.0 # their head, to the left
var _tail: Light3D
var _behind: ShaderMaterial # and how they shine into the air
var _loose := false # see `contact`
var _off := 0.0 # seconds that they still have no current
var _through := 1.0
var _level := 1.0 # how bright the tail lamps are just now
var _lamps := Vector3.INF # what its lamps were last told: head, tail, blinkers
var dead := 0.0 # which headlamp gives no light: 1 right, -1 left
var _high: Node3D # what one sees of those, if it has any
var _front := [] # where its headlamps are
var _beam := SpotLight3D.new()
var _air: FogVolume
var _near := true
static var _no_air: FogMaterial
var _strong := 380.0
var _glare: ShaderMaterial
var _glares := 1.5
var _shines := 18.0 # its headlamp glasses
var _flash: Node3D # amber lamps on the roof of a plough, with the light they throw
var _beat := 0.0
var _glasses: Array # lamp glasses, brightened by `own_lamps`
var _wheels: Array[Node3D] = []
var _wheel_size := 0.3
var _between := 2.4 # metres between the axles
var _turned := 0.0 # its front wheels, to the right
var _was := [0.0, 0.0] # which way it looked, and how far it had rolled
var _low := 0.0 # see CarKit
var _whip: Whip # its aerial, if that is one that swings
var _whips: MeshInstance3D # and the part of the car that it is on
var load: RoofLoad # what is tied to its roof
var _charm: Charm # the toy on its mirror, if somebody hung one there
var _rolled := 0.0
var _was_at := 0.0
var _went := [0.0, Vector2.ZERO] # how fast it was, and what pulled at it


func _init(town: Town, parent: Node3D, what: String, paint: Color, plate: float, beam_pattern: Texture2D) -> void:
	kind = what
	parent.add_child(node)
	var about: Dictionary
	about = Town.about_car(kind)
	if about:
		var made := town.fleet(kind).moving(kind, {"seed": int(plate * 9000.0), "snow": 0.3})
		node.add_child(made)
		_glasses = [made.get_node("body"), made.get_node("far")]
		for part in made.get_children():
			if part.name.begins_with("wheel"):
				_wheels.append(part)
		_wheel_size = about.wheel
		_between = about.wheelbase
	else:
		var kit := CarKit.of(kind, town.noise, town.plates)
		var made := kit.assemble(node, paint, plate)
		_glasses = made.lamps
		_wheels = made.wheels
		_wheel_size = kit.radius
		_low = kit.low
		about = kit.about
		if made.load:
			load = RoofLoad.new(made.load)
		if about.has("whip"):
			_whip = Whip.new()
			_whips = node.get_node("body")
		if CarKit.family(kind) == "ore": # the seat that people were made for
			_driver = Figure.sit(node, plate)
	lamp = about.head
	var front := []
	var back := []
	dead = about.get("dead", {}).get("head", 0.0)
	for side: float in [-1.0, 1.0]:
		if dead != side:
			front.append(Transform3D(Basis.IDENTITY, (about.head as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, -0.06)))
		if about.get("dead", {}).get("tail", 0.0) == side:
			continue
		back.append(Transform3D(Basis.IDENTITY, (about.tail as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, 0.06)))
	_light_tail(about)
	_behind = town.halo(back, Color(1.0, 0.05, 0.02), 1.3, BEHIND, node)
	_behind.set_shader_parameter("faces", Vector3.BACK)
	_loose = about.get("loose", false)
	var working: bool = about.has("flash") # its blade and the snow before it are to be seen, not only lamps
	var bulbs: Dictionary = about.get("lamps", {"strength": 1.0, "colour": Color(1.0, 0.90, 0.74)})
	if about.has("lamps"):
		power = Electrics.new()
	_shines *= 0.5 * bulbs.strength if power else 1.0
	_glares = 0.8 if working else 1.5 * bulbs.strength
	_glare = town.halo(front, bulbs.colour * Color(1.0, 0.955, 0.89), 1.3 if working else 2.4, _glares, node)
	_glare.set_shader_parameter("faces", Vector3.FORWARD)
	_front = front
	if working:
		_flashing(town, about.flash)
	var beam := _beam
	_strong = (170.0 if working else 380.0) * bulbs.strength * (0.5 if dead else 1.0)
	beam.light_color = bulbs.colour
	beam.light_energy = _strong
	beam.spot_range = 70.0
	beam.spot_angle = 34.0
	beam.spot_attenuation = 1.55
	beam.light_cull_mask = 1
	beam.position = Vector3(-dead * lamp.x, lamp.y, lamp.z - 0.35)
	beam.rotation.x = deg_to_rad(-6.0 if working else -1.4)
	beam.light_projector = beam_pattern
	beam.light_volumetric_fog_energy = 0.16
	beam.shadow_enabled = true
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 150.0
	beam.distance_fade_length = 40.0
	beam.distance_fade_shadow = 38.0
	node.add_child(beam)
	_air = _clear_air(beam.position)
	node.add_child(_air)


## The snowy air right at a lamp would shine many times brighter than all of it further on, in one block
## with hard edges before the grille. So there is no such air there, and it comes back within an arm's length or two.
static func _clear_air(at: Vector3) -> FogVolume:
	if not _no_air:
		_no_air = FogMaterial.new()
		_no_air.density = -0.03
		_no_air.edge_fade = 0.6
	var air := FogVolume.new()
	air.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	air.size = Vector3(4.4, 3.2, 4.4)
	air.material = _no_air
	air.position = at
	return air


## The red light behind a car. One of ours shines back and down on to the road, or it would flood the paint it hangs on.
func _light_tail(about: Dictionary) -> void:
	if about.has("ours"):
		var back_light := SpotLight3D.new()
		back_light.spot_range = 9.0
		back_light.spot_attenuation = 2.0
		back_light.spot_angle = 82.0
		back_light.spot_angle_attenuation = 0.7
		back_light.rotation = Vector3(-0.42, PI, 0)
		back_light.light_volumetric_fog_energy = about.get("haze", 1.0)
		_tail = back_light
	else:
		var glow := OmniLight3D.new()
		glow.omni_range = 9.0
		glow.omni_attenuation = 2.0
		_tail = glow
	_tail.position = Vector3(-about.get("dead", {}).get("tail", 0.0) * about.tail.x * 0.6, about.tail.y, about.tail.z + (about.get("behind", 0.12) if about.has("ours") else 0.65))
	_tail.light_color = Color(1.0, 0.05, 0.02)
	_tail.light_cull_mask = 1
	node.add_child(_tail)


## `level` is how bright the tail lamps are (1 driving, 2.4 braking), `rolled` metres driven. `steer` is where the front wheels
## point, in radians to the right. Without it they follow the bend the car drives. From afar (not `near`) its wheels stand still.
func show_at(place: Transform3D, level: float, rolled: float, blinkers := 0.0, steer := NAN, near := true) -> void:
	if _whip or _charm or load:
		_swing(place, rolled)
	if is_nan(steer):
		var heading := atan2(-place.basis.z.x, place.basis.z.z)
		var far: float = rolled - _was[1]
		if absf(far) > 0.01 and absf(far) < 3.0:
			_turned = lerpf(_turned, atan(_between * angle_difference(_was[0], heading) / far), minf(absf(far) * 0.8, 1.0))
		_was = [heading, rolled]
	else:
		_turned = steer
	node.transform = place.translated_local(Vector3.DOWN * _low)
	if _high:
		_high.visible = flashes
	_level = move_toward(_level, level, WARMS * node.get_process_delta_time())
	var light := lit
	var red := contact(rolled - _was_at, node.get_process_delta_time()) if _loose else 1.0
	_was_at = rolled
	if power:
		light *= power.beam
		_beam.light_energy = _strong * (light + power.left * lit) * 0.5
		_glare.set_shader_parameter("strength", _glares * light)
	var lamps := Vector3(_shines * light, 5.0 * _level * light * red, blinkers)
	if lamps != _lamps: # telling the engine what it knows costs as much as telling it something new
		_lamps = lamps
		_tail.light_energy = (1.0 if _flash else 3.0) * _level * light * red # or a whole tank of orange paint turns red
		for glass: MeshInstance3D in _glasses:
			glass.set_instance_shader_parameter("own_lamps", lamps)
	if _flash:
		_flash.visible = fposmod(KitEscort.clock * 1.3 + _beat, 1.0) < 0.42
	if near != _near:
		_near = near
		if _air: # a motorcade has none
			_air.visible = near # no fog is worked out that far away
		for wheel in _wheels: # a few black pixels on a black road
			wheel.visible = near
	if not near:
		return
	for wheel in _wheels:
		wheel.rotation.x = fposmod(-rolled / _wheel_size, TAU)
		if wheel.position.z < 0.0:
			wheel.rotation.y = -clampf(_turned, -LOCK, LOCK)


## How much current gets through a loose wire after `far` metres of road: all, or for a moment hardly any. It is steady while the car stands.
func contact(far: float, delta: float) -> float:
	_off = maxf(_off - delta, 0.0)
	if _off == 0.0 and far > 0.0 and far < 3.0 and randf() < far * JOLTS:
		_off = randf_range(0.05, 0.22)
	var through := 0.06 if _off > 0.0 else 1.0
	if through != _through:
		_through = through
		_behind.set_shader_parameter("strength", BEHIND * through)
	return through


## Aerial and toy swing by what the car does. Seen from further away they are too small for that.
func _swing(place: Transform3D, rolled: float) -> void:
	var delta := node.get_process_delta_time()
	var far: float = rolled - _rolled
	_rolled = rolled
	var eye := node.get_viewport().get_camera_3d() if node.is_inside_tree() else null
	if delta <= 0.0 or not eye or absf(far) > 3.0 or eye.global_position.distance_squared_to(place.origin) > 45.0 * 45.0:
		return
	var speed: float = lerpf(_went[0], far / delta, 1.0 - exp(-delta * 12.0))
	var turn := place.basis.z.signed_angle_to(node.transform.basis.z, Vector3.UP) / delta # to the right
	var push := Vector2(-speed * turn, (speed - _went[0]) / delta)
	var knock := maxf(push.length() - 16.0, 0.0) * 0.1 # no tyre pulls like that: it ran into something
	push = push.limit_length(9.0)
	_went = [speed, (_went[1] as Vector2).lerp(push, 1.0 - exp(-delta * 8.0))]
	if _whip:
		_whip.tick(delta, _went[1], speed)
		_whip.bend(_whips)
	if _charm:
		_charm.tick(delta, _went[1])
	if load:
		load.tick(delta, _went[1], speed, 0.0, knock)
		load.show()


## Another toy on the mirror, for a car that has one: a friend's, who has told us.
func hang(toy: String) -> void:
	var about := CarKit.facts(kind) if CarKit.KINDS.has(kind) else {}
	if not _charm and toy and about.has("charm"):
		_charm = Charm.new()
		_charm.position = about.charm
		node.add_child(_charm)
	if _charm:
		_charm.hang(toy)


## Whoever drives this looks over to `there`, or at the road again if that is INF.
func watch(there: Vector3, delta: float) -> void:
	if not _driver:
		return
	var goal := 0.0
	if there.is_finite():
		var to := node.global_transform.affine_inverse() * there - Figure.EYES
		goal = atan2(-to.x, -to.z)
		if absf(goal) > Figure.NECK * 1.6: # it is behind them
			goal = 0.0
	if goal == 0.0 and absf(_turns) < 0.002:
		return
	_turns = lerpf(_turns, clampf(goal, -Figure.NECK, Figure.NECK), 1.0 - exp(-delta * 7.0))
	Figure.look(_driver, _turns)


func add_high_beams(town: Town) -> void:
	_high = Node3D.new()
	node.add_child(_high)
	town.halo(_front, Color(0.95, 0.93, 1.0), 6.0, 2.6, _high).set_shader_parameter("faces", Vector3.FORWARD)


func _flashing(town: Town, lamps: Array) -> void:
	_flash = Node3D.new()
	_beat = node.get_index() * 0.37 # each keeps its own time
	node.add_child(_flash)
	town.halo(lamps.map(func(at: Variant) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(at[0], at[1], at[2]))), Color(1.0, 0.45, 0.06), 3.0, 1.8, _flash)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 3.7, -2.0)
	light.light_color = Color(1.0, 0.50, 0.08)
	light.light_energy = 14.0
	light.light_specular = 0.4
	light.light_volumetric_fog_energy = 0.5
	light.omni_range = 20.0
	light.omni_attenuation = 1.3
	light.light_cull_mask = 1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 110.0
	light.distance_fade_length = 30.0
	_flash.add_child(light)
