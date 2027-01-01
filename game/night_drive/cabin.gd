class_name Cabin
extends Node3D
## A car from the driver's seat, and what all of them share: glass and its weather, wipers, mirrors,
## stereo, phone, loose things and light. As it stands here it is the VAZ-2105, a downloaded model
## (see CREDITS.md) with our own live dials. A car of our own changes the measures and puts its parts
## in instead: see cabin_ore.gd. Ask `of()` for the one you want.
## Origin is on the ground at the middle of the car, -Z forward, +X right.

const INSIDE := 2 # render layer for the interior
const GLASS := 4 # render layer for the glass
const PHONE_BALL := 0.028 # metres from the glass of the phone back to the ball of its holder, and from the dashboard up to the other one: see things.py
const CARD_WORDS := "res://night_drive/card.txt" # not in the repository; builds get it, where it is there, through export_presets.cfg

# Measures of the car.
var eye_at := Vector3(-0.336, 1.135, -0.02)
## The windscreen: half its width, height and depth below and above, how much the last two bend towards the sides, and how far it bulges.
var screen := [[0.625, 0.997, 0.012, -0.974, 0.070], [0.560, 1.340, 0.020, -0.655, 0.028], Vector3(0, 0.005, -0.012)]
## The other windows: middles of the front and rear side window, what separates them, their foot; foot of the rear one, and its slope.
var panes := {"middles": [-0.364, 0.40], "split": 0.04, "foot": 0.945, "back": 0.964, "slope": 1.33}
var card_at := Vector3(0.37, 0.9575, -0.850)
var tray_at := Vector3(0.165, 0.9505, -0.800) # for the change; a car without a tray has it in the cup holder
var cup_at := Transform3D(Basis.from_euler(Vector3(0.112, 0, 0)), Vector3(0.232, 0.9520, -0.805)) # the foot of the cup holder
var standing := {"duck": [Vector3(-0.60, 0.9503, -0.840), 0.109]} # on the dashboard: thing of Trinkets -> where it stands, and how steeply the dashboard rises there
var dash_slope := 0.112 # the top of the dashboard rises towards the windscreen: for the card and the tray
var stereo_at := Transform3D(Basis.from_euler(Vector3(-0.22, -0.34, 0.0)), Vector3(0.045, 0.822, -0.735))
var phone_at := Transform3D(Basis.from_euler(Vector3(-0.16, -0.46, 0.0)).scaled(Vector3.ONE * 1.22), Vector3(0.075, 1.000, -0.700)) # turned to the left, where the driver sits, and tilted up a little
var phone_foot := Transform3D(Basis.from_euler(Vector3(0.05, 0, 0)), Vector3(0.115, 0.9608, -0.905)) # where its holder stands on the dashboard, flat on it
var load: RoofLoad # what is tied to its roof, if anything
var charm_at: Vector3 = CarKit.facts("2105").charm
## Light of the dials and of the stereo in the cabin: where, colour, strength, reach.
var bulbs: Array[OmniLight3D] = [] # the lights those make
var glows := [[Vector3(-0.334, 0.93, -0.66), Color(1.0, 0.45, 0.16), 0.010, 0.8], [Vector3(0.02, 0.84, -0.65), Color(0.25, 1.0, 0.7), 0.0035, 0.6]]

var wheel := Node3D.new()
var wipers: Array[Node3D] = []
var things := Trinkets.new()
var driver: Driver # your own body
var stirs := false # the gear lever is being moved
var needle: CableNeedle # of a speedometer that trembles, in cars that have one
var lever: LooseLever # shakes and rattles, in cars whose gear lever is a part of its own
var windscreen: ShaderMaterial
var side_glass: ShaderMaterial
var right_glass: ShaderMaterial
var gauges: Control
var mileage := 84519.0 # kilometres on the clock
var weather := GlassWeather.new()
var stereo := StereoFace.new()
var mirror_view := SubViewport.new()
var mirror_camera := Camera3D.new()
var reflect_view := SubViewport.new()
var reflect_camera := Camera3D.new()
var glass_point := Vector3.ZERO
var glass_normal := Vector3.UP
var noise: NoiseTexture2D
var splash_at := -99.0
var blades := Wipers.new()
var slush := [ThrownSlush.new(), ThrownSlush.new(), ThrownSlush.new()] # windscreen, left and right windows
var wetting := Vector2(-99.0, 0.0)
var powder := GlassPowder.new()
var drag := 0.0 # ice and slush under the blades
var wiper_push := 0.0 # how hard the blades are fighting the ice
var show_tiles := 0.0 # paint the temperatures on the glass, for tuning
var ran := 0.0 # how far hot water has run up the windscreen
var kit: CarKit
var _tile_pictures := []
var sliders: Array[Node3D] = []

var plastic: StandardMaterial3D
var cloth: StandardMaterial3D
var chrome: StandardMaterial3D
var rubber: StandardMaterial3D


func part(mesh: Mesh, material: Material, at := Vector3.ZERO, turn := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	return MeshKit.add(parent, mesh, material, Transform3D(Basis.from_euler(turn), at), INSIDE)


## The cabin of one of CarKit.DRIVEN.
static func of(which: String) -> Cabin:
	return OreCabin.new(which) if CarKit.family(which) == "ore" else Cabin.new()


## A point on the windscreen. `u` runs from -1 left to 1 right, `v` from 0 at the
## base to 1 at the top. Follows the model's glass closely enough for the wipers.
func glass_at(u: float, v: float) -> Vector3:
	var ends: Array[Vector3] = []
	for end: Array in [screen[0], screen[1]]:
		ends.append(Vector3(end[0] * u, end[1] - end[2] * u * u, end[3] + end[4] * u * u))
	return ends[0].lerp(ends[1], v) + (screen[2] as Vector3) * sin(v * PI)


func build(shared_noise: NoiseTexture2D, plates: Texture2D) -> void:
	noise = shared_noise
	plastic = Town.paint(Color(0.024, 0.024, 0.026), 0.35)
	cloth = Town.paint(Color(0.075, 0.066, 0.060), 0.95)
	chrome = Town.paint(Color(0.75, 0.75, 0.78), 0.14, 1.0)
	rubber = Town.paint(Color(0.012, 0.012, 0.013), 0.55)
	_outside(plates)
	_car()
	_things()
	_instruments()
	_glass()
	_mirror()
	_lights()
	_somebody()


func _outside(plates: Texture2D) -> void:
	kit = CarKit.of("2105", noise, plates)


func _somebody() -> void:
	driver = Driver.new()
	add_child(driver)
	driver.build((wheel.get_parent() as Node3D).transform, noise)
	driver.past = kit.about.get("past_seat", Vector3.ZERO)


## The model itself. The outside is lit by the street like any other car; the
## inside only by the lights that shine in through the windows.
func _car() -> void:
	for name: String in ["body", "bonnet"]:
		kit.put(name, self)
	kit.put("doors", self).layers = 1 | INSIDE # their window frames are seen from both sides
	kit.put("inside", self).layers = INSIDE
	var column := Node3D.new()
	column.transform = kit.places.steering
	add_child(column)
	column.add_child(wheel)
	kit.put("steering", wheel).layers = INSIDE
	# The model has both heater knobs in one piece: warmth above, fan below.
	var pair := kit.parts["knobs"] as Mesh
	var from := pair.surface_get_arrays(0)
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	for above: bool in [true, false]:
		var mine := PackedInt32Array()
		for i in range(0, order.size(), 3):
			if (points[order[i]].y > 0.0) == above:
				mine.append_array(order.slice(i, i + 3))
		var arrays := from.duplicate()
		arrays[Mesh.ARRAY_INDEX] = mine
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		sliders.append(MeshKit.add(self, mesh, kit.dressed["knobs"][0], kit.places["knobs"], INSIDE))


## What the owner left lying about.
func _things() -> void:
	# A "back soon" card, as left in many a parked car. White paper is what
	# really shows up in a windscreen at night.
	var card := Town.paint(Color(0.62, 0.60, 0.55), 0.8)
	var lies := Basis(Vector3.RIGHT, dash_slope) * Basis(Vector3.UP, 0.16) # turned within the slope, or a corner sinks in
	MeshKit.add(self, MeshKit.rounded_box(Vector3(0.200, 0.003, 0.090), 0.001), card, Transform3D(lies, card_at), INSIDE).name = "card"
	var note := Label3D.new()
	note.text = FileAccess.get_file_as_string(CARD_WORDS).strip_edges() if FileAccess.file_exists(CARD_WORDS) else "Скоро вернусь"
	var pen := SystemFont.new()
	pen.font_names = PackedStringArray(["Helvetica Neue", "Arial", "Noto Sans", "DejaVu Sans"])
	pen.font_weight = 700
	note.font = pen
	note.font_size = 96
	note.line_spacing = -8.0
	note.pixel_size = 0.00025
	note.outline_size = 0
	note.shaded = true
	note.modulate = Color(0.03, 0.04, 0.12)
	note.layers = INSIDE
	note.transform = Transform3D(lies * Basis.from_euler(Vector3(-PI / 2, PI, 0)), card_at + lies.y * 0.0028) # reads from outside
	add_child(note)
	add_child(things)
	var stands := {}
	for name: String in standing: # each looks at the driver a little
		var at: Vector3 = standing[name][0]
		stands[name] = [at, standing[name][1], atan2(eye_at.x - at.x, eye_at.z - at.z) * 0.6]
	things.poured.connect(_steams)
	things.build(charm_at, cup_at, stands, noise, Transform3D(Basis.from_euler(Vector3(dash_slope, 0, 0)), tray_at) if tray_at else Transform3D.IDENTITY)


func _screen(control: Control, pixels: Vector2i) -> ViewportTexture:
	var view := SubViewport.new()
	view.size = pixels
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	control.size = pixels
	view.add_child(control)
	add_child(view)
	return view.get_texture()


func _display(texture: Texture2D, size: Vector2, energy: float, at: Vector3, tilt: float, parent: Node3D = self) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission_texture = texture
	m.emission = Color.BLACK
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.emission_energy_multiplier = energy
	m.albedo_texture = texture # so passing lamps light up the print as well
	m.albedo_color = Color(0.5, 0.5, 0.5)
	m.roughness = 0.9
	m.metallic_specular = 0.0
	part(quad, m, at, Vector3(tilt, 0, 0), parent)
	# Clear cover: only its highlights are visible.
	var cover := StandardMaterial3D.new()
	cover.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cover.albedo_color = Color(0, 0, 0, 0.10)
	cover.roughness = 0.07
	cover.metallic_specular = 0.7
	var lid := part(quad, cover, at + Vector3(0, 0.002, 0.012), Vector3(tilt + 0.05, 0, 0), parent)
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _instruments() -> void:
	gauges = preload("res://night_drive/gauges.gd").new()
	_display(_screen(gauges, gauges.SIZE), Vector2(0.322, 0.103), 1.5, Vector3(-0.334, 0.914, -0.7145), -0.112)
	_mount_stereo()


## The stereo hangs under the dashboard in a frame of its own, turned to the driver, as many owners
## had it: in the console of the model nobody would see it.
func _mount_stereo() -> void:
	var box := Node3D.new()
	box.name = "stereo"
	box.transform = stereo_at
	add_child(box)
	part(MeshKit.rounded_box(Vector3(0.186, 0.054, 0.090), 0.004), plastic, Vector3(0, 0, -0.047), Vector3.ZERO, box)
	part(MeshKit.rounded_box(Vector3(0.178, 0.048, 0.006), 0.002), rubber, Vector3.ZERO, Vector3.ZERO, box)
	var wide := Vector2(0.174, 0.174 * StereoFace.PIXELS.y / StereoFace.PIXELS.x)
	_display(_screen(stereo, StereoFace.PIXELS), wide, 1.6, Vector3(0, 0, 0.0036), 0.0, box)
	var knob := CylinderMesh.new()
	knob.top_radius = 0.0098
	knob.bottom_radius = 0.0108
	knob.height = 0.006
	knob.radial_segments = 24
	part(knob, chrome, Vector3((StereoFace.KNOB.x / StereoFace.PIXELS.x - 0.5) * wide.x, 0, 0.006), Vector3(PI / 2, 0, 0), box)


## A phone in a holder on the dashboard, showing `screen`: a cradle, a foot that sucks itself tight, and an arm between
## their two balls. So it fits any dashboard: a car only says where the phone and the foot are.
func mount_phone(screen: Control) -> void:
	var holder := Node3D.new()
	holder.name = "phone"
	holder.transform = phone_at
	add_child(holder)
	part(MeshKit.rounded_box(Vector3(0.072, 0.136, 0.009), 0.0044), plastic, Vector3(0, 0, -0.006), Vector3.ZERO, holder)
	Trinkets.thing("phone_cradle", holder)
	var foot := Node3D.new()
	foot.name = "phone_stands"
	foot.transform = phone_foot
	add_child(foot)
	Trinkets.thing("phone_foot", foot)
	var from := phone_foot * Vector3(0, PHONE_BALL, 0)
	var to := phone_at * Vector3(0, 0, -PHONE_BALL)
	var way := (to - from).normalized()
	var thick := phone_at.basis.get_scale().x
	var line := PackedVector3Array()
	var radii := PackedFloat32Array()
	for step: Array in [[-0.0015, 0.0086], [0.0, 0.0098], [0.012, 0.0098], [0.0135, 0.0088], [0.017, 0.0062], [0.022, 0.0052]]: # a socket round the ball, with its nut
		line.append(from + way * step[0])
		radii.append(step[1])
	for k in range(5, -1, -1):
		var near: float = [-0.0015, 0.0, 0.012, 0.0135, 0.017, 0.022][k]
		line.append(to - way * near * thick)
		radii.append(radii[k] * thick)
	part(MeshKit.tube(line, radii, 20), plastic).name = "phone_arm"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.066, 0.1283)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = Color.BLACK
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.emission_texture = _screen(screen, Navigator.PIXELS)
	m.emission_energy_multiplier = 0.9
	m.roughness = 0.12
	part(quad, m, Vector3(0, 0, -0.0008), Vector3.ZERO, holder)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0, 0.08)
	glow.light_color = Color(0.6, 0.75, 1.0)
	glow.light_energy = 0.004
	glow.omni_range = 0.6
	glow.light_cull_mask = INSIDE
	glow.layers = INSIDE
	glow.light_volumetric_fog_energy = 0.0
	glow.light_specular = 0.0
	holder.add_child(glow)


func _pane_of(name: String) -> Mesh:
	return kit.parts[name]


## Glass from the model, with coordinates in metres for the frost and the drops.
## `side` keeps only the left (-1) or right (1) half. `apart` tells panes in one mesh apart.
func _pane(name: String, material: ShaderMaterial, place: Callable, side := 0.0, apart := Callable()) -> void:
	var from: Array = _pane_of(name).surface_get_arrays(0)
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var order: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	for i in range(0, order.size(), 3):
		var middle := (points[order[i]] + points[order[i + 1]] + points[order[i + 2]]) / 3.0
		if middle.x * side < 0.0:
			continue
		for k in 3:
			var at := points[order[i + k]]
			st.set_normal(normals[order[i + k]])
			st.set_uv(place.call(at, middle))
			st.set_uv2(apart.call(middle) if apart else Vector2.ZERO)
			st.add_vertex(at)
	st.generate_tangents()
	MeshKit.add(self, st.commit(), material, Transform3D.IDENTITY, GLASS, false)


## Steam from the cup rises until it meets the windscreen. The cold that sinks along the glass keeps it in the lower half.
func _steams(drink: String) -> void:
	if drink != "coffee":
		weather.hot_cup()
		return
	var from := cup_at.origin
	var foot := glass_at(from.x / screen[0][0], 0.0)
	var up := glass_at(from.x / screen[0][0], 1.0) - foot
	var where := clampf((from.z - foot.z) / up.z, 0.12, 0.40)
	weather.hot_cup(Vector2(from.x, where * up.length()))


func _glass() -> void:
	windscreen = ShaderMaterial.new()
	windscreen.shader = load("res://shaders/windscreen.gdshader")
	windscreen.set_shader_parameter("noise", noise)
	windscreen.set_shader_parameter("reflect_strength", 1.0)
	windscreen.set_shader_parameter("pivot_a", weather.shape.hubs[0])
	windscreen.set_shader_parameter("pivot_b", weather.shape.hubs[1])
	windscreen.set_shader_parameter("blade", weather.shape.blade)
	windscreen.set_shader_parameter("sweep_to", weather.shape.to)
	blades.to = weather.shape.to
	var foot := glass_at(0, 0)
	var slope := glass_at(0, 1) - foot
	windscreen.set_shader_parameter("glass_half", Vector2(screen[0][0], slope.length()))
	windscreen.set_shader_parameter("glass_taper", screen[0][0] - screen[1][0])
	_pane("glass_front", windscreen, func(at: Vector3, _middle: Vector3) -> Vector2: return Vector2(at.x, (at - foot).dot(slope.normalized())))
	glass_point = glass_at(-0.3, 0.45)
	var right := (glass_at(0.0, 0.45) - glass_at(-0.6, 0.45)).normalized()
	var up := (glass_at(-0.3, 0.6) - glass_at(-0.3, 0.3)).normalized()
	glass_normal = right.cross(up).normalized() # points back towards the driver
	side_glass = windscreen.duplicate()
	side_glass.set_shader_parameter("side_pane", 1.0)
	side_glass.set_shader_parameter("wipers", 0.0)
	side_glass.set_shader_parameter("reflect_strength", 0.0)
	side_glass.set_shader_parameter("wetness", 0.6)
	side_glass.set_shader_parameter("glass_half", weather.shape.beside)
	side_glass.set_shader_parameter("glass_taper", 0.0)
	right_glass = side_glass.duplicate()
	for side: float in [-1.0, 1.0]:
		_pane("glass_side", side_glass if side < 0.0 else right_glass,
			func(at: Vector3, middle: Vector3) -> Vector2: return Vector2(at.z - panes.middles[int(middle.z > panes.split)], at.y - panes.foot),
			side, func(middle: Vector3) -> Vector2: return Vector2(float(middle.z > panes.split) * (panes.middles[1] - panes.middles[0]), 0.0))
	var back: ShaderMaterial = side_glass.duplicate()
	back.set_shader_parameter("glass_half", Vector2(0.62, 0.46))
	var frosted := GlassPane.new(Vector2i(1, 1), Vector2(0.62, 0.46), [], 1.0, true)
	frosted.fill(-8.0, 0.45, 0.1)
	_show_tiles(back, frosted, [])
	_pane("glass_back", back, func(at: Vector3, _middle: Vector3) -> Vector2: return Vector2(at.x, (at.y - panes.back) * panes.slope))
	for i in 3:
		_tile_pictures.append([])
	_give_tiles()
	_wiper_arms()


## They sit just outside the glass.
func _wiper_arms() -> void:
	for pivot: Vector2 in weather.shape.hubs:
		var u: float = pivot.x / screen[0][0]
		var origin := glass_at(u, 0.0)
		var x_axis := (glass_at(u + 0.35, 0.05) - glass_at(u, 0.05)).normalized()
		var y_axis := (glass_at(u, 0.6) - glass_at(u, 0.0)).normalized()
		var z_axis := x_axis.cross(y_axis).normalized()
		y_axis = z_axis.cross(x_axis).normalized()
		var mount := Node3D.new()
		mount.transform = Transform3D(Basis(x_axis, y_axis, z_axis), origin - z_axis * 0.016 - y_axis * 0.02)
		add_child(mount)
		var arm := Node3D.new()
		mount.add_child(arm)
		part(MeshKit.rounded_box(Vector3(0.27, 0.009, 0.006), 0.0028), rubber, Vector3(0.135, 0, -0.012), Vector3.ZERO, arm)
		part(MeshKit.rounded_box(Vector3(weather.shape.blade - 0.10, 0.007, 0.012), 0.003), rubber, Vector3(0.05 + weather.shape.blade * 0.5, 0.004, 0.002), Vector3.ZERO, arm)
		wipers.append(arm)


static func _rounded_outline(size: Vector2, radius: float, z: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for k in 33:
		var a := TAU * k / 32.0 + 0.0001
		var corner := Vector2(signf(cos(a)), signf(sin(a))) * (size * 0.5 - Vector2.ONE * radius)
		ring.append(Vector3(corner.x + cos(a) * radius, corner.y + sin(a) * radius, z))
	return ring


## Flat rounded panel facing +Z, with UVs running 0 to 1 across it.
static func _mirror_face(size: Vector2, radius: float) -> ArrayMesh:
	var ring := _rounded_outline(size, radius, 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in ring.size() - 1:
		for p: Vector3 in [Vector3.ZERO, ring[k + 1], ring[k]]:
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(p.x / size.x + 0.5, 0.5 - p.y / size.y))
			st.add_vertex(p)
	return st.commit()


func _mirror() -> void:
	mirror_view.size = Vector2i(640, 208)
	mirror_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror_view.use_hdr_2d = true
	mirror_view.positional_shadow_atlas_size = 1024
	mirror_view.positional_shadow_atlas_16_bits = false # as in project.godot
	add_child(mirror_view)
	mirror_camera.fov = 17.0
	mirror_camera.cull_mask = 1
	mirror_camera.near = 0.3
	mirror_camera.far = 260.0
	mirror_view.add_child(mirror_camera)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = mirror_view.get_texture()
	m.albedo_color = Color(0.82, 0.86, 0.92)
	m.uv1_scale = Vector3(-1, 1, 1)
	m.uv1_offset = Vector3(1, 0, 0)
	_mirror_faces(m, func(side: float) -> StandardMaterial3D:
		# The rear view is already drawn for the inside mirror; each door mirror shows its own side of it.
		var view: StandardMaterial3D = m.duplicate()
		view.uv1_scale = Vector3(-0.42, 0.86, 1)
		view.uv1_offset = Vector3(0.98 if side < 0 else 0.44, 0.10, 0)
		return view)
	_reflection()


## What shows the picture: `inside` is the paint for the mirror over the windscreen, `beside(side)` those of the doors.
func _mirror_faces(inside: Material, beside: Callable) -> void:
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis.from_euler(Vector3(0.06, -0.27, 0)), kit.places.mirror.origin)
	add_child(holder)
	kit.put("mirror", holder).layers = INSIDE
	var quad := QuadMesh.new()
	quad.size = Vector2(0.166, 0.054)
	part(quad, inside, Vector3(0, 0, 0.014), Vector3.ZERO, holder)
	for side: float in [-1.0, 1.0]:
		part(_mirror_face(Vector2(0.126, 0.078), 0.012), beside.call(side), Vector3(0.811 * side, 0.988, -0.7325))


static var _grains := {}


## Small bumps, `size` metres from one to the next, laid on from all sides.
static func grain(m: BaseMaterial3D, size: float, deep: float) -> void:
	if not _grains.has(size):
		var cells := FastNoiseLite.new()
		cells.noise_type = FastNoiseLite.TYPE_CELLULAR
		cells.frequency = 1.0 / 16.0
		cells.fractal_type = FastNoiseLite.FRACTAL_NONE
		cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		var picture := NoiseTexture2D.new()
		picture.noise = cells
		picture.width = 512
		picture.height = 512
		picture.seamless = true
		picture.as_normal_map = true
		picture.bump_strength = 3.0
		_grains[size] = picture
	m.normal_enabled = true
	m.normal_texture = _grains[size]
	m.normal_scale = deep
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / (32.0 * size)


## The dashboard as the windscreen sees it
func _reflection() -> void:
	reflect_view.size = Vector2i(1200, 675)
	reflect_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	reflect_view.use_hdr_2d = true
	reflect_view.positional_shadow_atlas_size = 2048
	reflect_view.positional_shadow_atlas_16_bits = false
	add_child(reflect_view)
	reflect_camera.cull_mask = INSIDE
	reflect_camera.near = 0.05
	reflect_camera.far = 6.0
	var dark := Environment.new()
	dark.background_mode = Environment.BG_COLOR
	dark.background_color = Color.BLACK
	dark.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	dark.ambient_light_color = Color(0.5, 0.35, 0.28)
	dark.ambient_light_energy = 0.05
	reflect_camera.environment = dark
	reflect_view.add_child(reflect_camera)
	windscreen.set_shader_parameter("reflection", reflect_view.get_texture())


## The same night in the mirror, without what nobody can see in so small a picture. That took 0.6 ms.
func share_air(env: Environment) -> void:
	mirror_camera.environment = env.duplicate()
	mirror_camera.environment.ssr_enabled = false
	mirror_camera.environment.ssao_enabled = false
	mirror_camera.environment.glow_enabled = false


## Everything that is drawn for one picture.
func views() -> Array[RID]:
	return [get_viewport().get_viewport_rid(), mirror_view.get_viewport_rid(), reflect_view.get_viewport_rid()]


func _lights() -> void:
	# Faint cool light from the snow outside, so shapes never drop to pure black.
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.1, 1.24, -0.50)
	fill.light_color = Color(0.52, 0.62, 1.0)
	fill.light_energy = 0.034
	fill.omni_range = 2.6
	fill.omni_attenuation = 0.8
	fill.light_cull_mask = INSIDE
	fill.layers = INSIDE # cameras skip lights outside their cull mask
	fill.light_specular = 0.0
	fill.light_volumetric_fog_energy = 0.0
	add_child(fill)
	for spec: Array in glows:
		var glow := OmniLight3D.new()
		glow.position = spec[0]
		glow.light_color = spec[1]
		glow.light_energy = spec[2]
		glow.omni_range = spec[3]
		glow.omni_attenuation = 1.6
		glow.light_cull_mask = INSIDE
		glow.layers = INSIDE
		glow.light_volumetric_fog_energy = 0.0
		glow.light_specular = 0.0
		add_child(glow)
		bulbs.append(glow)


## Slush over the windows. `size` runs from 0 to 1, `side` is -1 left, 1 right.
## Luck decides which window it hits. Returns how hard, for the sound.
func throw_slush(time: float, size: float, side: float) -> float:
	splash_at = time
	if weather.settings.always_clear: # heard, but it leaves nothing behind
		return clampf(size, 0.0, 1.0)
	var front := 1.0
	var beside := 0.0
	if side != 0.0:
		var luck := randf()
		front = randf_range(0.0, 0.35) if luck < 0.30 else 1.0
		beside = randf_range(0.0, 0.40) if luck > 0.30 and luck < 0.75 else 1.0
	var hit: float = slush[0].throw(time, size * front, side, Vector2(0.60, 0.46))
	if beside > 0.1:
		hit = maxf(hit, slush[1 if side < 0.0 else 2].throw(time, size * beside, 0.0, Vector2(0.34, 0.37)))
	wetting = Vector2(time, clampf(hit * 1.6, 0.0, 1.2))
	weather.splash(hit, side)
	blades.soil(hit * 0.03)
	return clampf(hit, 0.0, 1.0)


## The nose goes into a snowbank and the snow comes over the bonnet, `hard` from 0 to 1.
func bury(time: float, hard: float) -> void:
	throw_slush(time, 0.35 + 0.5 * hard, 0.0)
	if not weather.settings.always_clear:
		powder.bury(clampf(0.25 + hard, 0.0, 0.92))


## Wipers and thrown slush, every step of the game.
func tick(dt: float, time: float) -> void:
	drag = weather.ice_wiped
	blades.tick(dt, time, drag)
	weather.wipe(blades)
	for i in 3:
		slush[i].tick(dt, weather.heat_of(weather.pane(i)))


## Powder from the wheels of the car in front. It is too dry to freeze on where
## the blades reach, but a little stays at the edges.
func dust(dt: float, time: float, wake: Wake, speed: float) -> void:
	if weather.settings.always_clear:
		return
	powder.tick(dt, time, blades, wake.arriving, wake.side, speed, weather.glass_heat)
	weather.splash(minf(wake.arriving, 1.0) * dt * 0.03, 0.0)


## The washer: fluid on the glass while `on`, and a few sweeps to go with it.
func wash(on: bool, dt: float) -> void:
	weather.squirting = move_toward(weather.squirting, float(on), dt * 8.0)
	if on:
		blades.washing = 3
		flick()


## No ice, snow or fog on any window until it is switched off again.
func keep_clear(on: bool) -> void:
	weather.settings.always_clear = on
	if on:
		powder = GlassPowder.new()
		wetting = Vector2(-999.0, 0.0)
		for i in 3:
			slush[i] = ThrownSlush.new()


## Hand the tiles to the shader, as small pictures with four numbers a dot.
func _show_tiles(glass: ShaderMaterial, pane: GlassPane, pictures: Array) -> void:
	var names := ["tile_air", "tile_still"] if pane.side else ["tile_air", "tile_still", "tile_swept", "tile_before"]
	for k in names.size():
		var list: PackedFloat32Array = [pane.air, pane.still, pane.swept, pane.before][k]
		var image := Image.create_from_data(pane.across, pane.up, false, Image.FORMAT_RGBAF, list.to_byte_array())
		if pictures.size() <= k:
			pictures.append(ImageTexture.create_from_image(image))
			glass.set_shader_parameter(names[k], pictures[k])
			glass.set_shader_parameter("tile_half", pane.half)
		else:
			(pictures[k] as ImageTexture).update(image)


func _give_tiles() -> void:
	var s := weather.settings.value
	for i in 3:
		var glass: ShaderMaterial = [windscreen, side_glass, right_glass][i]
		_show_tiles(glass, weather.pane(i), _tile_pictures[i])
		glass.set_shader_parameter("states", [Vector4(s.ice_below, s.slush_from, s.warm_from, s.very_warm_from), Vector4(s.hot_from, 0, 0, 0)])
		glass.set_shader_parameter("show_tiles", show_tiles)
		glass.set_shader_parameter("wetness", 0.0 if weather.settings.always_clear else [1.0, 0.6, 0.6][i])
		glass.set_shader_parameter("run", ran if i == 0 else ran * 0.25)
	windscreen.set_shader_parameter("missing", blades.missing)
	windscreen.set_shader_parameter("missed", blades.missed)
	windscreen.set_shader_parameter("began", blades.began)


func _sweep(angle: float) -> void:
	for arm in wipers:
		arm.rotation.z = angle


## What the wind and the road do outside, where it is seen from the seat. `push` as in Trinkets.
func blow(_delta: float, _push: Vector2, _speed: float, _drop: float, _knock := 0.0) -> void:
	pass


## The driver's finger goes to the stereo or to the heater. What it does there has happened already: nobody likes to wait for a hand.
func press(what: String) -> void:
	driver.press(_stereo_button if what == "stereo" else _heater_button)


func flick() -> void:
	driver.flick(_wiper_stalk)


## Where a finger touches the stalk of the wipers. This car has none that one could see: it is behind the wheel.
func _wiper_stalk() -> Vector3:
	return Vector3(-0.128, 0.909, -0.620)


func _stereo_button() -> Vector3:
	return stereo_at * Vector3(-0.055, -0.012, 0.004)


func _heater_button() -> Vector3:
	return sliders[0].transform * (sliders[0] as MeshInstance3D).mesh.get_aabb().get_center()


## Whatever hands and dials move, besides the wheel.
func _move_things(_time: float) -> void:
	var push := weather.heater / 2.0
	# The driver pushes the knobs towards the plus on the left.
	sliders[0].position.x = lerpf(sliders[0].position.x, lerpf(0.049, -0.044, push), 0.12)
	sliders[1].position.x = lerpf(sliders[1].position.x, lerpf(0.026, -0.074, push), 0.10)


## What the driver is doing: `use` is what the hands and feet want, `gear` counts from 0. For cars whose levers move.
func work(use: Dictionary, _gear: int, shifting: bool, _delta: float) -> void:
	driver.gas = use.gas
	driver.brake = use.brake
	driver.clutch = shifting
	driver.handbrake = use.handbrake


## Whatever glows on the dashboard gets its power from the same wires as the headlamps.
func dim(_power: Electrics) -> void:
	pass


## Call every frame, after the main camera has moved.
func update(eye: Camera3D, time: float, sway: Vector2) -> void:
	# Blades chatter over ice.
	wiper_push = blades.moving * drag
	_sweep(blades.angle + sin(time * 71.0) * 0.012 * wiper_push)
	things.swing(sway, time)
	gauges.clock = time
	gauges.mileage = mileage
	stereo.clock = time
	windscreen.set_shader_parameter("crossed", blades.crossed)
	for i in 3:
		var glass: ShaderMaterial = [windscreen, side_glass, right_glass][i]
		glass.set_shader_parameter("clock", time)
		glass.set_shader_parameter("wetting", wetting)
		glass.set_shader_parameter("slush_count", slush[i].at.size())
		if not slush[i].at.is_empty():
			glass.set_shader_parameter("slush_at", slush[i].at)
			glass.set_shader_parameter("slush_how", slush[i].how)
	_give_tiles()
	windscreen.set_shader_parameter("powder", powder.wiped)
	windscreen.set_shader_parameter("powder_edge", powder.edge)
	side_glass.set_shader_parameter("powder_edge", powder.sides[0])
	right_glass.set_shader_parameter("powder_edge", powder.sides[1])
	gauges.heat = weather.engine_heat
	gauges.lit["fan"] = weather.heater > 0
	gauges.fan = weather.heater
	gauges.lit["wiper"] = blades.mode > 0
	gauges.wipers = blades.mode
	_move_things(time)
	mirror_camera.global_transform = global_transform * Transform3D(Basis.from_euler(Vector3(-0.02, PI, 0)), Vector3(0, 1.15, 2.3))
	# Reflect the eye in the glass. Mirroring flips left and right, which the
	# shader undoes when it samples the picture.
	var n := (global_basis * glass_normal).normalized()
	var p := global_transform * glass_point
	var o := eye.global_position
	var b := eye.global_basis
	var flip := func(v: Vector3) -> Vector3: return v - 2.0 * v.dot(n) * n
	reflect_camera.global_transform = Transform3D(Basis(-flip.call(b.x), flip.call(b.y), flip.call(b.z)), o - 2.0 * (o - p).dot(n) * n)
	reflect_camera.fov = eye.fov
