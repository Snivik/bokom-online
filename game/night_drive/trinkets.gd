class_name Trinkets
extends Node3D
## What people put into their car: a toy on the mirror, more of them on the dashboard, and something in the cup holder.
## The things are made by tools/car/things/things.py and fit any car: its Cabin says where they go.

const MODEL := "res://car/models/things/things.gltf"
## Name in the model, and what the player reads.
signal poured(which: String)

const TOYS := {"tree": "Fir tree", "dice": "Furry dice", "disc": "A disc on a string", "gloves": "Boxing gloves", "boots": "Felt boots", "devil": "A devil made of drip tubes"}
const DRINKS := {"change": "Change", "can": "Energy drink", "cola": "Something with ice", "coffee": "Coffee", "seeds": "Sunflower seeds"}
const RIM := 0.066 # metres from the foot of the holder to the coins

var toy := ""
var drink := ""
var hanging := Node3D.new() # swings under the mirror
var holder := Node3D.new() # its middle is that of the cup's foot
var change := LooseChange.new()
var rattle := 0.0 # loudest knock of ice since last read, 0 to 1
var _twist := Node3D.new() # the thread turns
var _spin := 0.0
var _drift := 0.0 # seconds
var _disc: DiscLight
var _inside := Node3D.new() # what is in the holder
var _tray := false # this car has a tray for its change, and the holder comes out for drinks only
var _nods: Array[Node3D] = [] # heads and rubber feet on springs
var _nod := Vector2.ZERO # radians, to the front and to the right
var _nod_speed := Vector2.ZERO
var _was := Vector2.ZERO # the push of the last frame
var _steam: ShaderMaterial
var _face: ClockFace
var _show: SubViewport

static var _models := {} # name -> mesh
static var _paints := {}


## `standing` says where on the dashboard things stand, by name: the place on it, how steeply it rises there, and how far
## the thing looks to the left. It leans less than the dashboard does, on a sticky pad that fills the gap. With a `tray` the coins lie there, unless there is a drink.
func build(hangs_at: Vector3, cup_at: Transform3D, standing: Dictionary, noise: Texture2D, tray := Transform3D.IDENTITY) -> void:
	_tray = tray != Transform3D.IDENTITY
	add_child(hanging)
	hanging.position = hangs_at
	hanging.add_child(_twist)
	add_child(holder)
	holder.transform = cup_at
	thing("holder", holder)
	holder.add_child(_inside)
	for name: String in standing:
		var foot := Node3D.new()
		foot.name = name
		var steep: float = standing[name][1]
		var lean := Basis.from_euler(Vector3(steep * 0.65, standing[name][2], 0))
		add_child(foot)
		if name == "clock":
			_write_clock()
		var it := thing("dash_" + name, foot)
		var sole := _sole(it.mesh)
		var down := tan(steep)
		var highest := 0.0 # how much of the dashboard would be inside of it
		for corner: Vector2 in sole:
			var p := lean * Vector3(corner.x, 0, corner.y)
			highest = maxf(highest, -p.z * down - p.y)
		foot.transform = Transform3D(lean, standing[name][0] + Vector3(0, highest + 0.0006, 0))
		var rows := [PackedVector3Array(), PackedVector3Array()]
		for k in sole.size() + 1:
			var corner := sole[k % sole.size()] * 0.94
			var p := lean * Vector3(corner.x, 0.0004, corner.y)
			rows[1].append(lean.inverse() * Vector3(p.x, -p.z * down - highest - 0.006, p.z)) # soft: it fills every hollow
			rows[0].append(Vector3(corner.x, 0.0004, corner.y))
		if highest > 0.001:
			MeshKit.add(foot, MeshKit.skin(rows), Town.paint(Color(0.012, 0.012, 0.013), 0.9), Transform3D.IDENTITY, Cabin.INSIDE).name = "pad"
		if name == "dog":
			_nods.append(thing("dash_dog_head", foot))
		elif name == "duck":
			_nods.append(it)
	_steam = ShaderMaterial.new()
	_steam.shader = load("res://shaders/steam.gdshader")
	_steam.set_shader_parameter("noise", noise)
	add_child(change)
	if _tray:
		change.transform = tray
	else:
		change.bowl = 0.0325
		change.transform = cup_at * Transform3D(Basis.IDENTITY, Vector3(0, RIM, 0))
	change.build(Town.paint(Color(0.012, 0.012, 0.013), 0.55), Cabin.INSIDE)
	hang("tree")
	pour("change")


## The outline of what a thing stands on.
static func _sole(mesh: Mesh) -> PackedVector2Array:
	var low := PackedVector2Array()
	for p: Vector3 in mesh.get_faces():
		if p.y < 0.0015:
			low.append(Vector2(p.x, p.z))
	var hull := Geometry2D.convex_hull(low)
	hull.remove_at(hull.size() - 1) # the first once more
	return hull


## Another toy. One that does not exist changes nothing.
func hang(which: String) -> void:
	if not TOYS.has(which) or which == toy:
		return
	toy = which
	empty(_twist)
	var it := thing("toy_" + which, _twist)
	_disc = null
	if which == "disc":
		_disc = DiscLight.new()
		_disc.position = it.mesh.get_aabb().get_center() * Vector3(1, 0, 1) + Vector3(0, -0.074, 0)
		it.add_child(_disc)


func pour(which: String) -> void:
	if not DRINKS.has(which) or which == drink:
		return
	drink = which
	change.visible = which == "change"
	holder.visible = which != "change" or not _tray
	empty(_inside)
	thing("cup_" + which, _inside)
	if which == "coffee":
		var quad := QuadMesh.new()
		quad.size = Vector2(0.085, 0.15)
		var cloud := MeshKit.add(_inside, quad, _steam, Transform3D(Basis.IDENTITY, Vector3(0, 0.195, 0)), Cabin.INSIDE, false)
		cloud.name = "steam"
	poured.emit(which)


## The name of a toy as somebody else says it: anything may come from another computer. Empty if we have no such toy.
static func known(which: Variant) -> String:
	return which if which is String and TOYS.has(which) else ""


## The one after this, round and round.
static func after(which: String, those: Dictionary) -> String:
	return those.keys()[(those.keys().find(which) + 1) % those.size()]


## `push` is the pull felt inside the car, x to the right and y to the back; `drop` a wheel falling into a hole.
func tick(delta: float, push: Vector2, drop: float) -> void:
	change.tick(delta, push if change.visible else Vector2.ZERO, drop)
	var jerk := (push - _was).limit_length(3.0)
	_was = push
	_nod_speed += (Vector2(-push.y, push.x) * 1.6 - _nod * 190.0 - _nod_speed * 2.6) * delta + Vector2(drop * 2.4, 0.0)
	_nod = (_nod + _nod_speed * delta).limit_length(0.34)
	for i in _nods.size():
		var much := 0.18 if _nods[i].name.begins_with("dash_duck") else 1.0
		_nods[i].rotation = Vector3(-_nod.x * much, 0.0, -_nod.y * much * 0.6)
	# A thread lets a toy turn slowly, one way and then back.
	_drift += delta
	var draught := 1.9 * sin(_drift * 0.31) + 0.8 * sin(_drift * 0.83 + 1.0) if _disc else 0.0 # warm air from below plays with something so thin
	_spin += (jerk.x * 2.2 - (_twist.rotation.y - draught) * 0.9 - _spin * 0.35) * delta + jerk.x * 0.10
	_twist.rotation.y = clampf(_twist.rotation.y + _spin * delta, -2.6, 2.6)
	if drink == "cola":
		rattle = maxf(rattle, clampf(jerk.length() * 0.22 + drop * 0.5 + maxf(push.length() - 3.5, 0.0) * 0.05, 0.0, 1.0))


## The lamps that shine into the car, for a toy that throws them on: see DiscLight.
func shine(lamps: Array) -> void:
	if _disc:
		_disc.throw(lamps)


func swing(sway: Vector2, time: float) -> void:
	hanging.rotation = Vector3(sway.y, 0, sway.x)
	_steam.set_shader_parameter("clock", time)
	if _face and _face.old():
		_face.queue_redraw()
		_show.render_target_update_mode = SubViewport.UPDATE_ONCE


## The clock is a screen of its own that is drawn once a minute.
func _write_clock() -> void:
	_show = SubViewport.new()
	_show.size = Vector2i(448, 168)
	_show.disable_3d = true
	_show.render_target_update_mode = SubViewport.UPDATE_ONCE
	_face = ClockFace.new()
	_face.size = _show.size
	_show.add_child(_face)
	add_child(_show)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _show.get_texture()
	m.albedo_color = Color(0.45, 0.5, 0.42)
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission_texture = _show.get_texture()
	m.emission = Color.BLACK
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.emission_energy_multiplier = 0.045
	_paints["lcd"] = m


static func empty(what: Node3D) -> void:
	for old in what.get_children():
		what.remove_child(old)
		old.queue_free()


static func thing(name: String, parent: Node3D) -> MeshInstance3D:
	if _models.is_empty():
		var scene: Node = (load(MODEL) as PackedScene).instantiate()
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_models[String(node.name)] = [node.mesh, node.transform]
		scene.free()
	var made := MeshInstance3D.new()
	made.name = name
	made.mesh = _models[name][0]
	made.transform = _models[name][1]
	made.layers = Cabin.INSIDE
	for i in made.mesh.get_surface_count():
		made.set_surface_override_material(i, _paint(made.mesh.surface_get_material(i)))
	parent.add_child(made)
	return made


static func _paint(from: BaseMaterial3D) -> Material:
	var name := from.resource_name
	if _paints.has(name):
		return _paints[name]
	var m: BaseMaterial3D = from.duplicate()
	_paints[name] = m
	if name == "disc":
		var rainbow := ShaderMaterial.new()
		rainbow.shader = load("res://shaders/disc.gdshader")
		_paints[name] = rainbow
		return rainbow
	if name.begins_with("felt_") or name.begins_with("flock_") or name.begins_with("fur"): # fine hairs catch the light at the edges
		m.rim_enabled = true
		m.rim = 0.45
		m.rim_tint = 0.7
		m.metallic_specular = 0.1
		Cabin.grain(m, 0.0007, 0.8)
	elif name.begins_with("leather_"):
		Cabin.grain(m, 0.0009, 0.25)
	elif name.begins_with("tube") or name in ["straw", "lid", "duck"]: # some light goes through
		m.backlight_enabled = true
		m.backlight = m.albedo_color * 0.45
	return m


## Four figures of seven strokes, and how cold it is outside. It shows the player's own time.
class ClockFace extends Control:
	const STROKES := [[0, 1, 2, 4, 5, 6], [2, 5], [0, 2, 3, 4, 6], [0, 2, 3, 5, 6], [1, 2, 3, 5], [0, 1, 3, 5, 6], [0, 1, 3, 4, 5, 6], [0, 2, 5], [0, 1, 2, 3, 4, 5, 6], [0, 1, 2, 3, 5, 6]]
	const INK := Color(0.03, 0.045, 0.035)
	static var outside := -14.0 # °C
	static var fixed := "" # for pictures: "03:47"
	var _shown := ""

	static func words() -> String:
		return fixed if fixed else Time.get_time_string_from_system().left(5)

	func old() -> bool:
		return _shown != words()

	func _number(at: Vector2, high: float, what: int) -> void:
		var w := high * 0.52
		var h := high * 0.5
		var lines := [[Vector2(0, 0), Vector2(w, 0)], [Vector2(0, 0), Vector2(0, h)], [Vector2(w, 0), Vector2(w, h)], [Vector2(0, h), Vector2(w, h)], [Vector2(0, h), Vector2(0, 2 * h)], [Vector2(w, h), Vector2(w, 2 * h)], [Vector2(0, 2 * h), Vector2(w, 2 * h)]]
		for k in 7:
			var from: Vector2 = lines[k][0]
			var to: Vector2 = lines[k][1]
			var gap := (to - from).normalized() * high * 0.045
			var lean := func(p: Vector2) -> Vector2: return at + p + Vector2((high - p.y) * 0.10, 0)
			draw_line(lean.call(from + gap), lean.call(to - gap), INK if k in STROKES[what] else Color(INK, 0.05), high * 0.105)

	func _draw() -> void:
		_shown = words()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.72, 0.55))
		var x := 28.0
		for letter in _shown:
			if letter == ":":
				for y: float in [66.0, 104.0]:
					draw_rect(Rect2(x + 2.0, y, 9, 9), INK)
				x += 26.0
			else:
				_number(Vector2(x, 34), 100, letter.to_int())
				x += 70.0
		var cold := absi(roundi(outside))
		if outside < -0.5:
			draw_rect(Rect2(x + 4.0, 100, 16, 5), INK)
		_number(Vector2(x + 26.0, 76), 54, cold / 10)
		_number(Vector2(x + 63.0, 76), 54, cold % 10)
		draw_arc(Vector2(x + 106.0, 78), 5.0, 0, TAU, 16, INK, 3.0)
