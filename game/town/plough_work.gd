class_name PloughWork
extends RefCounted
## Turning beacons for whoever has `flash` in its facts. On a snow plough also what moves, and the lamps it works by. The blade shudders along the road and is lifted while the truck stands,
## the brush and the disc for the salt turn, grit flies, and beacons sweep the street with their light. All of it follows from how far the
## truck has rolled, so it looks the same in everybody's game without a word over the network.

const TURNS := 1.35 # times a second a beacon goes round. Each has its own beat, or a pack would flash as one
const AMBER := Color(1.0, 0.74, 0.26) # looks yellow here, but the haze and orange paint both swallow green
const SWEEP := 32.0 # brighter burns out on snow, and on the truck it drowns the letters
const WORKS := 3.6
const WAITS := 2.5 # seconds it stands before the blade comes up
const LIFTED := 0.17 # radians: the blade is a quarter of a metre off the road then
const NOSE := -3.3 # the light before sweeps from here: nothing casts a shadow in it, so from over the cab it would light the seats
const SWEEPS := 3.5 # radians a second that the brush turns while the truck stands
const ROLLS := 1.1 # and for each metre it drives

const SWEEPING := &"beacons that light the street" # the group of those lights
const REACHES := 110.0 # metres from which nobody sees it on the street
const TURNED_ON := 2.5 # how much of a light comes or goes in a second

static var most := 3 # trucks whose beacons light the street: the nearest ones. Lights cost the graphics card far more than the trucks themselves
const LAMPS := 2 # and whose work lamps do
static var _grain: Mesh
static var _throw: ParticleProcessMaterial

var pushes := 0.0 # how much snow lies before the blade, 0 to 1
var _blade: Node3D
var _brush: Node3D
var _disc: Node3D
var _heap: Node3D
var _beacons: Array[Node3D] = [] # with a bulb and its glow
var _sweep: SpotLight3D # their light on the street
var _ends := Vector2.ZERO # where that light is when it shines ahead, and when it shines back
var _lamp: SpotLight3D # what it works by
var _lit := 0.0
var _works := 0.0 # the same for its work lamp
var _nearer := 99 # trucks with beacons that are nearer to whoever looks
var _asks := 0.0 # seconds until it counts them again
var _grit: GPUParticles3D
var _beat := 0.0
var _was := 0.0
var _stood := 0.0
var _speed := 0.0
var _lift := 0.0
var _full := 0.0


func _init(town: Town, node: Node3D, about: Dictionary) -> void:
	var made: Node3D = node.get_child(0)
	if made.has_node("blade"):
		_blade = made.get_node("blade")
		_brush = made.get_node("brush")
		_disc = made.get_node("disc")
		_heap = made.get_node("heap")
	_beat = node.get_index() * 0.37
	var parts: Dictionary = StreetCars.model("truck").parts
	var flash: Array = about.flash.map(func(at: Array) -> Vector3: return Vector3(at[0], at[1], at[2]))
	for i in flash.size():
		var beacon := Node3D.new()
		beacon.position = flash[i]
		node.add_child(beacon)
		var bulb := MeshInstance3D.new()
		bulb.mesh = parts.beam
		bulb.position.y = -0.10
		bulb.material_override = town.trucks._skin("body")
		bulb.visibility_range_end = StreetCars.DRIVES
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		town.trucks._dress(bulb, [Color.BLACK, Color(0, 0, 0, 1.0)])
		beacon.add_child(bulb)
		town.halo([Transform3D.IDENTITY], AMBER, 2.6, 1.5, beacon).set_shader_parameter("faces", Vector3.FORWARD)
		_beacons.append(beacon)
	# One light for all of them. It runs to that end of the truck where it shines away, and so never lights the seats or drowns the letters.
	_ends = Vector2(NOSE, flash[-1].z + 0.5) if _blade else Vector2(flash[0].z, flash[-1].z)
	_sweep = SpotLight3D.new()
	_sweep.position = Vector3(0, flash[0].y + 0.25, _ends.x)
	_sweep.light_color = AMBER
	_sweep.light_specular = 0.5
	_sweep.light_volumetric_fog_energy = 0.22
	_sweep.spot_range = 24.0
	_sweep.spot_angle = 48.0
	_sweep.spot_angle_attenuation = 0.6
	_sweep.spot_attenuation = 1.2
	_sweep.light_cull_mask = 1
	_sweep.rotation_order = EULER_ORDER_YXZ
	_sweep.visible = false
	_sweep.add_to_group(SWEEPING)
	node.add_child(_sweep)
	_asks = fposmod(_beat, 0.3)
	if about.has("work"):
		_light_work(node, about)
	if about.has("grit"):
		_throw_grit(node, about)


## Two lamps at the back shine on the spreader, and on the road where the salt falls. The light itself hangs a little behind them and
## looks back at the truck, so that its back can be read as well.
func _light_work(node: Node3D, about: Dictionary) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = (about.work as Vector3) + Vector3(0, 0.45, 1.9)
	lamp.rotation = Vector3(-0.90, 0, 0)
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.light_volumetric_fog_energy = 0.25
	lamp.spot_range = 9.0
	lamp.spot_angle = 56.0
	lamp.spot_angle_attenuation = 0.7
	lamp.light_cull_mask = 1
	lamp.visible = false
	node.add_child(lamp)
	_lamp = lamp


func _throw_grit(node: Node3D, about: Dictionary) -> void:
	if not _grain:
		var stone := BoxMesh.new()
		stone.size = Vector3.ONE * 0.022
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color(0.62, 0.58, 0.52)
		skin.roughness = 0.9
		stone.material = skin
		_grain = stone
		_throw = ParticleProcessMaterial.new()
		_throw.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		_throw.emission_ring_axis = Vector3.UP
		_throw.emission_ring_radius = 0.28
		_throw.emission_ring_inner_radius = 0.2
		_throw.emission_ring_height = 0.03
		_throw.direction = Vector3(0, 0.1, 1)
		_throw.spread = 78.0
		_throw.flatness = 0.9
		_throw.initial_velocity_min = 2.5
		_throw.initial_velocity_max = 5.5
		_throw.gravity = Vector3(0, -9.8, 0)
		_throw.scale_min = 0.5
		_throw.scale_max = 1.4
	_grit = GPUParticles3D.new()
	_grit.amount = 110
	_grit.lifetime = 0.34
	_grit.process_material = _throw
	_grit.draw_pass_1 = _grain
	_grit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grit.visibility_aabb = AABB(Vector3(-4, -1, -2), Vector3(8, 3, 8))
	_grit.visibility_range_end = 40.0
	_grit.position = Vector3(about.grit[0], about.grit[1], about.grit[2]) if about.grit is Array else about.grit
	_grit.emitting = false
	node.add_child(_grit)


## Once a picture. `rolled` are metres driven since it came into the world, `near` whether anybody can see such small things.
func tick(delta: float, rolled: float, near: bool) -> void:
	var far := absf(rolled - _was)
	_was = rolled
	for i in _beacons.size():
		_beacons[i].rotation.y = -TAU * fposmod(KitEscort.clock * (TURNS + 0.06 * i) + _beat + i * 0.5, 1.0)
	_light_street(delta)
	if not _blade:
		return
	if not near:
		_grit.emitting = false
		return
	if delta <= 0.0 or far > 5.0: # it has just been put here
		return
	_speed = lerpf(_speed, far / delta, 1.0 - exp(-delta * 6.0))
	_stood = _stood + delta if _speed < 0.3 else 0.0
	_lift = move_toward(_lift, 1.0 if _stood > WAITS else 0.0, delta * 0.8)
	var works := clampf(_speed / 3.0, 0.0, 1.0)
	_blade.rotation.x = LIFTED * smoothstep(0.0, 1.0, _lift) + works * 0.006 * (sin(rolled * 7.3) + sin(rolled * 17.9 + _beat))
	_blade.rotation.z = works * 0.004 * sin(rolled * 11.7 + _beat)
	_brush.rotation = Vector3(fposmod(_brush.rotation.x - SWEEPS * delta - far * ROLLS, TAU), -BRUSH_TURNED, 0)
	_disc.rotation.y = fposmod(_disc.rotation.y + delta * (4.0 + 14.0 * works), TAU)
	_full = lerpf(_full, pushes * works, 1.0 - exp(-delta * 1.5))
	_heap.visible = _full > 0.04 and _lift == 0.0
	_heap.scale = Vector3(1.0, 0.25 + 0.75 * _full, 0.55 + 0.45 * _full)
	_grit.emitting = works > 0.5


## Only the nearest light the street. Their light comes and goes softly, so nobody sees them take turns.
func _light_street(delta: float) -> void:
	_asks -= delta
	if _asks <= 0.0:
		_asks = 0.3
		_nearer = count_nearer()
	_lit = move_toward(_lit, 1.0 if _nearer < most else 0.0, delta * TURNED_ON)
	_works = move_toward(_works, 1.0 if _nearer < mini(most, LAMPS) else 0.0, delta * TURNED_ON)
	_sweep.visible = _lit > 0.0
	if _lamp:
		_lamp.visible = _works > 0.0
		_lamp.light_energy = WORKS * _works
	if _lit == 0.0:
		return
	var turned := _beacons[0].rotation.y
	_sweep.light_energy = SWEEP * _lit
	_sweep.position.z = lerpf(_ends.y, _ends.x, smoothstep(-0.5, 0.5, cos(turned)))
	_sweep.rotation = Vector3(-0.30, turned, 0)


## All its lights at once, for a picture of it standing still.
func light_up() -> void:
	_lit = 1.0
	_works = 1.0
	_light_street(0.0)


## How many trucks with beacons are nearer to the eye, or 99 if nobody sees this one light the street.
func count_nearer() -> int:
	var eye := _sweep.get_viewport().get_camera_3d() if _sweep.is_inside_tree() else null
	if not eye:
		return 99
	var at := eye.global_position
	var own := (_sweep.get_parent() as Node3D).global_position.distance_squared_to(at)
	if own > REACHES * REACHES:
		return 99
	var nearer := 0
	for other: Node3D in _sweep.get_tree().get_nodes_in_group(SWEEPING):
		var truck := other.get_parent() as Node3D
		if other != _sweep and truck.is_visible_in_tree() and truck.global_position.distance_squared_to(at) < own:
			nearer += 1
	return nearer


const BRUSH_TURNED := 0.36 # as in tools/car/street/truck.py
