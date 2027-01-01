class_name OreCabin
extends Cabin
## The Öre from the driver's seat, a car we built ourselves from photos of a VAZ-2101 of 1974 (see tools/car
## and docs/cars/2101). Everything that moves in it is an object of its own in inside.gltf, with its
## origin where it turns, and turns about its own Y in Blender, which is -Z here.

const TURNS := Vector3.FORWARD
## Degrees of the needle at each printed number: the scale is uneven, as on the real one. The same as in prints.py.
const SPEEDS := [[0.0, -62.5], [20.0, -54.5], [40.0, -38.0], [60.0, -19.5], [80.0, -3.5], [100.0, 12.5], [120.0, 28.0], [140.0, 46.0], [160.0, 60.5], [175.0, 69.0]]
const FUEL := [-28.0, 28.0] # empty and full
const WATER := [-24.0, 24.0] # cold, and in the red
const DRUM := 36.0 # degrees for one number of the odometer
## Where the knob of the gear lever goes for each gear, to the right and ahead, in degrees of the lever: an H with the fifth on the right.
const GATES := [Vector2(-7, 9), Vector2(-7, -9), Vector2(0, 9), Vector2(0, -9), Vector2(7, 9), Vector2(7, -9)] # and backwards
const THROW := 190.0 # degrees per second that a hand moves the lever
const PARKED := 0.122 # radians: how the wipers lie in the model
## The windows under the dials: which of the gauges' lights each one is, and its colour when lit.
const LAMPS := {"lens_brake_warn": ["parking", Color(1.0, 0.05, 0.02)], "lens_oil": ["engine", Color(1.0, 0.05, 0.02)], "lens_battery": ["battery", Color(1.0, 0.05, 0.02)],
	"lens_lamps": ["lamps", Color(0.06, 1.0, 0.42)], "lens_turn_warn": ["turn", Color(0.10, 1.0, 0.22)], "lens_beam": ["high_beam", Color(0.10, 0.22, 1.0)]}
const STALK := Vector3(0.150, -0.003, 0.010) # seen from the root of the wiper stalk: just below its flat grip, where the finger lies that lifts it
const WHOLE := ["fixed", "cast", "glass_front", "glass_side", "glass_back"] # put in by name, not as moving parts

var kind: String # "ore", or a version of it
var parts := {} # name in the model -> MeshInstance3D
var places := {} # the same -> where it rests
var meshes := {} # those of WHOLE
var paints := {} # name of a material in the model -> ours
var _set := {} # part -> degrees it has turned
var _lever := Vector2.ZERO # where the hand has put the gear lever
var _gear := 0 # the last one asked for
var _dials: Array[ShaderMaterial] = []
var _light := 1.0 # of its bulbs, see Electrics
var _short := 0.0
var _parked: Array[Transform3D] = [] # wipers, seen from the frame they turn in
var _whip := Whip.new() # the aerial on the wing
var _body: MeshInstance3D # what it stands on
var _garland: Array[ShaderMaterial] = [] # the string of lights on the dashboard and what it throws on things, in a car that has one


func _init(which := "ore") -> void:
	kind = which
	lever = LooseLever.new()
	needle = CableNeedle.new()
	eye_at = Vector3(-0.330, 1.140, -0.070)
	screen = [[0.665, 0.9915, 0.0252, -1.0218, 0.1305], [0.600, 1.356, 0.024, -0.7444, 0.1036], Vector3.ZERO]
	panes = {"middles": [-0.422, 0.443], "split": 0.0, "foot": 0.950, "back": 0.985, "slope": 1.25}
	panes.merge(CarKit.facts(kind).get("panes", {}), true)
	weather = GlassWeather.new({"front": Vector2(0.665, 0.458), "beside": Vector2(0.410, 0.385), "hubs": [Vector2(-0.368, -0.036), Vector2(0.126, -0.040)], "blade": 0.485, "to": 1.88})
	card_at = Vector3(0.380, 0.9461, -0.920)
	tray_at = Vector3.ZERO
	cup_at = Transform3D(Basis.IDENTITY, Vector3(0.095, 0.7950, -0.7715))
	standing = {"duck": [Vector3(-0.590, 0.9437, -0.905), 0.35], "clock": [Vector3(0.035, 0.9561, -0.965), 0.384], "dog": [Vector3(0.175, 0.9416, -0.930), 0.432]}
	dash_slope = 0.46
	stereo_at = Transform3D(Basis.from_euler(Vector3(-0.30, -0.36, 0.0)), Vector3(0.118, 0.722, -0.800))
	phone_at = Transform3D(Basis.from_euler(Vector3(-0.16, -0.46, 0.0)).scaled(Vector3.ONE * 1.12), Vector3(0.190, 0.957, -0.760)) # in front of the pad, right of the cup holder
	phone_foot = Transform3D(Basis.from_euler(Vector3(0.459, 0, 0)), Vector3(0.245, 0.9352, -0.915))
	charm_at = CarKit.facts(kind).charm
	glows = [[Vector3(-0.380, 0.935, -0.815), Color(1.0, 0.52, 0.20), 0.0040, 0.45], [Vector3(-0.222, 0.935, -0.815), Color(1.0, 0.52, 0.20), 0.0040, 0.45], [Vector3(0.10, 0.78, -0.70), Color(0.25, 1.0, 0.7), 0.0050, 0.6], [Vector3(-0.045, 0.885, -0.600), Color(1.0, 0.56, 0.24), 0.0045, 0.34]]
	if CarKit.KINDS[kind].has("load"): # two weak lights stand for all bulbs of the garland
		glows.append_array([[Vector3(-0.320, 1.030, -0.860), Color(1.0, 0.50, 0.24), 0.0060, 0.42], [Vector3(0.290, 0.960, -0.810), Color(1.0, 0.50, 0.24), 0.0075, 0.46]])


func build(shared_noise: NoiseTexture2D, plates: Texture2D) -> void:
	var scene: Node = (load("res://car/models/%s/inside.gltf" % CarKit.model(kind)) as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if String(node.name) in WHOLE:
			meshes[String(node.name)] = node.mesh
		else:
			parts[String(node.name)] = node
			places[String(node.name)] = node.transform
	super(shared_noise, plates)
	Trinkets.thing("holder_strap", things.holder)
	scene.free()


func _outside(plates: Texture2D) -> void:
	kit = CarKit.of(kind, noise, plates)


func _pane_of(name: String) -> Mesh:
	return meshes[name]


func _car() -> void:
	for name: String in ["body", "bonnet", "doors"]:
		var one := kit.put(name, self)
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if name == "body":
			_body = one
	var carried := kit.put_load(self)
	if carried:
		load = RoofLoad.new(carried)
	if kit.parts.has("load_garland"):
		for name: String in CarKit.GARLAND:
			_garland.append(kit.dressed[name][0].duplicate()) # the other cars of this kind keep theirs
			part(kit.parts[name], _garland[-1]).name = name.trim_prefix("load_")
	for name: String in ["shade", "cast"]:
		var dark: MeshInstance3D
		if name == "shade":
			dark = kit.put(name, self)
			dark.layers = 1 | INSIDE
		else:
			dark = part(meshes[name], rubber)
		dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_dress(part(meshes["fixed"], null))
	if kit.parts.has("stickers"):
		var films := kit.put("stickers", self)
		films.layers = 1 | INSIDE # those on its windows are seen from behind
		films.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var column := Node3D.new()
	column.transform = places.steering
	add_child(column)
	column.add_child(wheel)
	for name: String in parts:
		if name.begins_with("wiper_") or name.begins_with("mirror_"):
			continue
		var node: MeshInstance3D = parts[name]
		node.get_parent().remove_child(node)
		node.owner = null
		if name in ["steering", "horn_ring"]:
			wheel.add_child(node)
			node.transform = column.transform.affine_inverse() * places[name]
			places[name] = node.transform
		else:
			add_child(node)
		_dress(node)


func _dress(node: MeshInstance3D) -> void:
	node.layers = INSIDE
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # "cast" does that for all of them
	for i in node.mesh.get_surface_count():
		var from: BaseMaterial3D = node.mesh.surface_get_material(i)
		if from.resource_name in ["prints", "needle"]:
			node.set_surface_override_material(i, _dial(from, places.get(String(node.name), Transform3D.IDENTITY)))
		else:
			node.set_surface_override_material(i, _paint(from))


func _dial(from: BaseMaterial3D, at: Transform3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dial.gdshader")
	m.set_shader_parameter("prints", from.albedo_texture)
	m.set_shader_parameter("tone", from.albedo_color)
	m.set_shader_parameter("printed", float(from.albedo_texture != null))
	if from.resource_name == "needle": # as thin and orange as in the photos it cannot be seen from the seat
		m.set_shader_parameter("tone", Color(0.86, 0.045, 0.012))
		m.set_shader_parameter("wide", 1.7)
	m.set_shader_parameter("in_car", Projection(at))
	_dials.append(m)
	return m


## What the model says about a material, and what is finer than its triangles: the grain of leatherette and rubber.
func _paint(from: BaseMaterial3D) -> StandardMaterial3D:
	var name := from.resource_name
	if paints.has(name):
		return paints[name]
	var m: StandardMaterial3D = from.duplicate()
	if name.begins_with("skin_"):
		grain(m, 0.0016, 0.45)
	elif name in ["lining_beige", "belt"]:
		grain(m, 0.0011, 0.35)
	elif name in ["rubber_mat", "pillar"]:
		grain(m, 0.0022, 0.40)
	elif name == "dial_glass":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0, 0, 0, 0.06)
		m.metallic_specular = 0.6
	elif name.begins_with("warn_"):
		m.emission_enabled = true
		m.emission_energy_multiplier = 0.0
	paints[name] = m
	return m


## No screen here: the dials are metal and paint. The gauges only keep the numbers.
func _instruments() -> void:
	gauges = preload("res://night_drive/gauges.gd").new()
	gauges.hide()
	add_child(gauges)
	_mount_stereo()


## The model has its own. It is turned about the middle of its glass from place to place, always lying on the glass.
func _wiper_arms() -> void:
	for i in 2:
		var node: MeshInstance3D = parts["wiper_l" if i == 0 else "wiper_r"]
		node.get_parent().remove_child(node)
		node.owner = null
		add_child(node)
		_dress(node)
		node.layers = 1 | INSIDE
		wipers.append(node)
		_parked.append(_lies(i, PARKED).affine_inverse() * (places[String(node.name)] as Transform3D))


## Where a blade lies at an angle: X along it, Z out of the glass towards the driver.
func _lies(which: int, angle: float) -> Transform3D:
	var hub: Vector2 = weather.shape.hubs[which]
	var from := _on_glass(hub)
	var along := (_on_glass(hub + Vector2.from_angle(angle) * weather.shape.blade * 0.65) - from).normalized()
	var over := (_on_glass(hub + Vector2.from_angle(angle + 0.05) * weather.shape.blade * 0.65) - from).normalized()
	var out := along.cross(over).normalized()
	return Transform3D(Basis(along, out.cross(along), out), from)


## A place on the windscreen from metres, as the shader counts them.
func _on_glass(p: Vector2) -> Vector3:
	var v: float = p.y / weather.shape.front.y
	return glass_at(p.x / lerpf(screen[0][0], screen[1][0], v), v)


func _sweep(angle: float) -> void:
	for i in wipers.size():
		wipers[i].transform = _lies(i, angle) * _parked[i]


func _mirror_faces(inside: Material, beside: Callable) -> void:
	var node: MeshInstance3D = parts.mirror_inside
	node.get_parent().remove_child(node)
	node.owner = null
	add_child(node)
	_dress(node)
	for i in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(i).resource_name == "mirror_in":
			part(_flat(node.mesh, i), inside, Vector3(0, 0, 0.0002), Vector3.ZERO, node)
	part(_flat((parts.mirror_face_l as MeshInstance3D).mesh, 0), beside.call(-1.0), (places.mirror_face_l as Transform3D).origin + Vector3(0, 0, 0.0006))


## One surface of a model with coordinates from 0 to 1 across it, as somebody sees it who looks ahead.
func _flat(mesh: Mesh, surface: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var where := PackedVector2Array()
	for p in points:
		where.append(Vector2((p.x - box.position.x) / box.size.x, (box.end.y - p.y) / box.size.y))
	arrays[Mesh.ARRAY_TEX_UV] = where
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## Turn a part by so many degrees from where it rests, a little on each call, as a hand would.
func _turn(name: String, degrees: float, quick := 1.0, axis := TURNS) -> void:
	var now := lerpf(_set.get(name, degrees), degrees, quick)
	_set[name] = now
	var rest: Transform3D = places[name]
	parts[name].transform = Transform3D(rest.basis * Basis(axis, deg_to_rad(now)), rest.origin)


static func needle_at(speed: float) -> float:
	for i in range(1, SPEEDS.size()):
		if speed <= SPEEDS[i][0]:
			return remap(maxf(speed, 0.0), SPEEDS[i - 1][0], SPEEDS[i][0], SPEEDS[i - 1][1], SPEEDS[i][1])
	return SPEEDS[-1][1]


func dim(power: Electrics) -> void:
	_light = power.light
	_short = power.short
	for m in _dials:
		m.set_shader_parameter("lit", _light)
	for m in _garland:
		m.set_shader_parameter("power", _light)
	for i in bulbs.size():
		if glows[i][1].r > glows[i][1].g: # the stereo has a regulator of its own
			bulbs[i].light_energy = glows[i][2] * _light


func _move_things(_time: float) -> void:
	_turn("needle_speed", maxf(needle_at(gauges.speed + needle.late) + needle.off, SPEEDS[0][1] - Quirks.PIN))
	_turn("needle_fuel", lerpf(FUEL[0], FUEL[1], 0.34))
	_turn("needle_water", lerpf(WATER[0], WATER[1], lerpf(0.02, 0.50, gauges.heat)), 0.05)
	_odometer(mileage)
	for name: String in LAMPS:
		var on: bool = gauges.is_lit(LAMPS[name][0])
		var m := _paint((parts[name] as MeshInstance3D).mesh.surface_get_material(0))
		m.emission = LAMPS[name][1]
		var much := 0.55 * _light if on else 0.0
		if name == "lens_battery":
			much = maxf(much, 0.40 * smoothstep(3.0, 16.0, _short)) # it hangs between dynamo and battery, and glows when they disagree
		m.emission_energy_multiplier = lerpf(m.emission_energy_multiplier, much, 0.25)
	var push := weather.heater / 2.0
	_turn("key_fan", lerpf(-7.0, 7.0, push), 0.3, Vector3.RIGHT)
	_turn("key_lamps", 7.0, 0.3, Vector3.RIGHT)
	_turn("key_dials", 7.0, 0.3, Vector3.RIGHT)
	for lever: Array in [["lever_heat", 0.040], ["lever_air", 0.0]]:
		var node: Node3D = parts[lever[0]]
		var rest: Transform3D = places[lever[0]]
		node.position.x = lerpf(node.position.x, rest.origin.x - lever[1] * push, 0.10)
	if not driver.will_flick(): # it waits for the finger, the wipers do not
		_turn("stalk_wiper", -6.0 * blades.mode - (4.0 if weather.squirting > 0.1 else 0.0), 0.3)


## Five drums. The last one runs all the time, the others are taken along when the one beside them passes from 9 to 0.
func _odometer(kilometres: float) -> void:
	var share := fmod(kilometres, 1.0)
	for k in 5:
		var whole := floorf(kilometres / pow(10.0, k))
		if k > 0:
			share = maxf(share, 0.0) if fmod(floorf(kilometres / pow(10.0, k - 1)), 10.0) == 9.0 else 0.0
		_turn("drum_%d" % (5 - k), DRUM * (fmod(whole, 10.0) + share))


## Below its flat grip: the finger lifts it.
func _wiper_stalk() -> Vector3:
	return parts.stalk_wiper.transform * STALK


func blow(delta: float, push: Vector2, speed: float, drop: float, knock := 0.0) -> void:
	_whip.tick(delta, push, speed, drop)
	_whip.bend(_body)
	if load:
		load.tick(delta, push, speed, drop, knock)
		load.show()
	if _garland:
		_garland[0].set_shader_parameter("shiver", minf(load.shiver, 1.0))


func _heater_button() -> Vector3:
	var lever: MeshInstance3D = parts.lever_heat
	var box := lever.mesh.get_aabb()
	return lever.transform * Vector3(box.get_center().x, box.get_center().y, box.end.z)


func _somebody() -> void:
	super()
	driver.things = {"knob": func() -> Transform3D: return parts.shifter.transform * (places.shifter as Transform3D).affine_inverse(),
		"brake": func() -> Transform3D: return parts.handbrake.transform * (places.handbrake as Transform3D).affine_inverse(),
		"seat": func() -> Transform3D: return Transform3D.IDENTITY}


## The lever and the handbrake move when the hand has got there, a moment after the car itself has done it. `gear` is below 0 backwards.
func work(use: Dictionary, gear: int, shifting: bool, delta: float) -> void:
	super(use, gear, shifting, delta)
	var quick := 1.0 - exp(-delta * 14.0)
	_turn("pedal_gas", -13.0 * float(use.gas), quick)
	_turn("pedal_brake", -14.0 * float(use.brake), quick)
	_turn("pedal_clutch", -22.0 * float(shifting), quick)
	_turn("handbrake", 24.0 if use.handbrake and driver.holds("brake") else 0.0, quick)
	var gate: Vector2 = GATES[clampi(gear, -1, GATES.size() - 2)]
	if gear > _gear and _gear >= 0:
		lever.change_up(randf())
	elif gear < _gear:
		lever.misses = false
	_gear = gear
	stirs = _lever.distance_to(gate) > 0.5
	driver.stirs = stirs or shifting
	if stirs and driver.holds("knob"):
		# Out of the gear, across, and into the next
		var next := gate if absf(_lever.x - gate.x) < 0.5 else Vector2(gate.x, 0.0) if absf(_lever.y) < 0.5 else Vector2(_lever.x, 0.0)
		var before := next == gate and absf(_lever.y) > 3.0 and _lever.y * gate.y > 0.0 and _lever.distance_to(gate) > 1.0 # a third of the way in the teeth meet
		if not (before and lever.kept_out(delta)):
			_lever = _lever.move_toward(next, THROW * delta)
	var rest: Transform3D = places.shifter
	var stands := _lever + lever.lean
	parts.shifter.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(-stands.x)) * Basis(Vector3.RIGHT, deg_to_rad(-stands.y)) * rest.basis, rest.origin)
	var ring: Transform3D = places.horn_ring
	parts.horn_ring.position = ring.origin - ring.basis.z.normalized() * (0.003 if use.get("horn", false) else 0.0)
