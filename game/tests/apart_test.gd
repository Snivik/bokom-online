extends Check
## Nothing in a cabin may stick in anything else, and nothing that stands there may float: phone, cup holder, every drink,
## every toy, hanging still and swinging, in every car one can drive.
##   godot --headless --path game -s res://tests/apart_test.gd [-- ore9]

## All of this counts in millimetres: Godot takes a triangle for a line when twice its area times the length of what
## should go through it is below 0.00001, and in metres that is every small part.
const MM := 1000.0
const LIFT := 3.0 # what stands on a curved dashboard sinks in by less than this
const FAR := 0.9 # radians that a toy swings in a hard slide

var cabin: Cabin
var pairs := 0


## All triangles of some parts, as seen from the cabin. Flat pictures and steam are not things one can bump into.
func faces(nodes: Array) -> PackedVector3Array:
	var made := PackedVector3Array()
	for one: Node in nodes:
		var those := one.find_children("*", "MeshInstance3D", true, false)
		if one is MeshInstance3D:
			those.append(one)
		for node: MeshInstance3D in those:
			if node.mesh is QuadMesh or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			if node.name.begins_with("pad"): # soft and glued on
				continue
			var at := Transform3D.IDENTITY
			var up: Node = node
			while up != cabin:
				at = (up as Node3D).transform * at
				up = up.get_parent()
			at = Transform3D(Basis.from_scale(Vector3.ONE * MM)) * at
			made.append_array(at * node.mesh.get_faces())
	return made


static func box_of(those: PackedVector3Array) -> AABB:
	var box := AABB(those[0], Vector3.ZERO)
	for p in those:
		box = box.expand(p)
	return box


## Only the triangles that reach into a box.
static func within(those: PackedVector3Array, box: AABB) -> PackedVector3Array:
	var made := PackedVector3Array()
	for i in range(0, those.size(), 3):
		if box.intersects(AABB(those[i], Vector3.ZERO).expand(those[i + 1]).expand(those[i + 2]).grow(0.1)):
			made.append_array(those.slice(i, i + 3))
	return made


## Where the edges of one go through the skin of the other.
static func cuts(one: PackedVector3Array, other: PackedVector3Array) -> PackedVector3Array:
	var found := PackedVector3Array()
	if one.is_empty() or other.is_empty():
		return found
	var both := box_of(one).intersection(box_of(other)).grow(1.0)
	if not box_of(one).grow(1.0).intersects(box_of(other)):
		return found
	var a := within(one, both)
	var b := within(other, both)
	for pair: Array in [[a, b], [b, a]]:
		if pair[0].is_empty() or pair[1].is_empty():
			return found
		var skin := TriangleMesh.new()
		skin.create_from_faces(pair[1])
		for i in range(0, pair[0].size(), 3):
			for k in 3:
				var hit := skin.intersect_segment(pair[0][i + k], pair[0][i + (k + 1) % 3])
				if hit:
					found.append(hit.position)
	return found


func moved(those: PackedVector3Array, by: Vector3) -> PackedVector3Array:
	return Transform3D(Basis.IDENTITY, by) * those


func clear(which: String, one: PackedVector3Array, other: PackedVector3Array) -> void:
	var found := cuts(one, other)
	if not found.is_empty(): # only what is wrong gets a line of its own: there are hundreds of pairs
		check(false, "%s: %s cut into each other, %d times, near %s" % [cabin.name, which, found.size(), found[found.size() / 2] / MM])
	pairs += 1


## The triangles outside of a box.
static func _without(those: PackedVector3Array, box: AABB) -> PackedVector3Array:
	var made := PackedVector3Array()
	for i in range(0, those.size(), 3):
		if not box.intersects(AABB(those[i], Vector3.ZERO).expand(those[i + 1]).expand(those[i + 2]).grow(0.1)):
			made.append_array(those.slice(i, i + 3))
	return made


func _look(which: String, town: Town) -> void:
	cabin = Cabin.of(which)
	cabin.name = which
	root.add_child(cabin)
	cabin.build(town.noise, town.plates)
	cabin.mount_phone(Control.new())
	pairs = 0
	var before := failed
	var things := cabin.things
	var car: Array = []
	var glass := PackedVector3Array()
	if cabin is OreCabin:
		var own := cabin as OreCabin
		car = own.parts.values().filter(func(one: Node) -> bool: return cabin.is_ancestor_of(one))
		glass = Transform3D(Basis.from_scale(Vector3.ONE * MM)) * (own.meshes.glass_front as Mesh).get_faces()
	else:
		car = [cabin.get_node("inside"), cabin.wheel, cabin.find_child("mirror", true, false)]
		car.append_array(cabin.sliders)
		glass = Transform3D(Basis.from_scale(Vector3.ONE * MM)) * (cabin.kit.parts.glass_front as Mesh).get_faces()
	var body := faces(car)
	if cabin is OreCabin:
		body.append_array(Transform3D(Basis.from_scale(Vector3.ONE * MM)) * ((cabin as OreCabin).meshes.fixed as Mesh).get_faces())
	check(body.size() > 30000, "%s: there is a car to bump into (%d triangles)" % [which, body.size() / 3])

	# What stands on the dashboard. The second number says that it hangs from something instead.
	var on := {
		"card": faces([cabin.get_node("card")]),
		"foot of the phone": faces([cabin.get_node("phone_stands")]),
	}
	for name: String in cabin.standing:
		on[name] = faces([things.get_node(name)])
	if cabin.has_node("garland"): # it lies on the strap of the cup holder too
		on["garland"] = faces([cabin.get_node("garland")])
		clear("garland and strap of the cup holder", moved(on.garland, Vector3(0, LIFT, 0)), faces([things.holder.get_node("holder_strap")]))
	var cup := faces([things.holder.get_node("holder")])
	var free := {"phone": faces([cabin.get_node("phone"), cabin.get_node("phone_arm")]), "stereo": faces([cabin.get_node("stereo")])}
	if cabin.tray_at:
		on["cup holder"] = cup
		on["tray"] = faces([things.change])
	else:
		free["cup holder"] = cup
		clear("strap of the cup holder and cup holder", moved(faces([things.holder.get_node("holder_strap")]), Vector3(0, 0, -LIFT)), cup)
	var tilt := Basis.from_euler(Vector3(cabin.dash_slope, 0, 0)).y
	for name: String in on:
		var up: Vector3 = cabin.phone_foot.basis.y if name == "foot of the phone" else Basis(Vector3.RIGHT, cabin.standing[name][1]).y if cabin.standing.has(name) else tilt
		clear(name + " and the car", moved(on[name], up * LIFT), body)
		check(cuts(moved(on[name], -up * LIFT), body).size() > 0, "%s: %s touches what it stands on" % [which, name])
	if which == "2105": # its back goes into the console, as it would after an evening with a saw
		check(cuts(free.stereo, body).size() > 0, "2105: the stereo is held by the console")
		body = _without(body, box_of(free.stereo))
	for name: String in free:
		clear(name + " and the car", free[name], body)

	# Everything against everything else. The tray goes when there is a cup holder.
	var all := on.duplicate()
	all.merge(free)
	var names := all.keys()
	for i in names.size():
		for k in range(i + 1, names.size()):
			if not (names[i] in ["tray", "cup holder"] and names[k] in ["tray", "cup holder"]) and not (names[i] == "foot of the phone" and names[k] == "phone"):
				clear("%s and %s" % [names[i], names[k]], all[names[i]], all[names[k]])
	all["the car"] = body
	all["the windscreen"] = glass
	var drinks := {}
	for drink: String in Trinkets.DRINKS:
		things.pour(drink)
		var it := faces([things._inside])
		for name: String in all:
			if name == "tray" and drink != "change":
				continue
			clear("%s and %s" % [drink, name], moved(it, Vector3.UP) if name == "cup holder" else it, all[name])
		drinks[drink] = it
	all.merge(drinks)
	for toy: String in Trinkets.TOYS:
		things.hang(toy)
		for k in 9:
			var way := Vector2.from_angle(k * TAU / 8.0) * FAR if k else Vector2.ZERO
			things.swing(way, 0.0)
			for turn in 4:
				things._twist.rotation.y = turn * PI / 2.0
				var it := faces([things.hanging])
				for name: String in all:
					if name == "the car" and way == Vector2.ZERO:
						it = within(it, AABB((cabin.charm_at + Vector3(-1, -1.02, -1)) * MM, Vector3(2, 1, 2) * MM)) # its knot sits on the mirror
					clear("%s, swung by %s and turned by %d, and %s" % [toy, way, turn * 90, name], it, all[name])
	check(failed == before, "%s: nothing sticks in anything else, in %d pairs" % [which, pairs])
	cabin.free()


func _init() -> void:
	var game := await open_game()
	var asked := OS.get_cmdline_user_args()
	for which: String in CarKit.DRIVEN:
		if asked.is_empty() or which in asked:
			_look(which, game.town)
	await close_game(game)
	done()
