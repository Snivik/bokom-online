class_name RoadHelp
extends Node3D
## One of our cars broke down at the roadside, and a pickup of the road patrol covers it: hazard lights, amber beacons, an arrow, a few cones.
## Both stand still and are solid for everybody, like a parked car. Where they stand follows from the map alone, so all players have them at the same places.
## They stand in a lay-by cleared of snow (TownPlan.clear_away), with all wheels on the ground.
## They keep off the lanes: ordinary traffic looks at other cars only and would drive into whatever stands there.

const EVERY := 900.0 # metres at least between two of them
const USUAL := 3 # of them on a map, unless it says otherwise under `help`
const AHEAD := 8.6 # metres from the middle of the pickup to that of the car it covers
const CONES := [[-4.6, 0.55], [-7.6, 0.15], [-11.0, -0.25], [-15.0, -0.60]] # behind the middle of the pickup, and how far to the left of its flank
const TAIL := 2.6 # the lay-by: metres behind and ahead of the middle of the pickup, as a line with round ends
const NOSE := 11.2
const HALF := 1.75 # half its width
const OUT := 0.55 # its middle, farther from the lane than that of the pickup
const FREE := 45.0 # metres from any junction
const BLINKS := 0.8 # seconds
const SHOWS := 260.0 # metres up to which anybody sees the lamps
const PICKUP := "tsap"
const NAME := "road help" # in the list of taken ground
const HUBS := ["wheel_fl", "wheel_fr", "wheel_bl", "wheel_br"]
const CARS := ["saloon", "crossover", "minivan", "van", "saloon"]

static var _cone: Mesh

var cars: Array[Node3D] = [] # the one that broke down, and the pickup
var cones: Array[Node3D] = []
var _lamps: Array[GeometryInstance3D] = []
var _light: OmniLight3D
var _on := -1


## Puts them along the big roads of a town.
static func dress(town: Town) -> void:
	var plan := town.plan
	var many: int = plan.map.data.get("help", USUAL)
	var first := plan.helped.is_empty() # the plan outlives the town: it is cleared only once
	if first:
		plan.helped = find(town, many)
		for place in plan.helped:
			var ends := [place * Vector3(OUT, 0, TAIL), place * Vector3(OUT, 0, -NOSE)]
			plan.clear_away(Vector2(ends[0].x, ends[0].z), Vector2(ends[1].x, ends[1].z), HALF)
		town.show_ground()
	var places := plan.helped
	for i in places.size():
		var one := RoadHelp.new()
		one._build(town, places[i], i, first)
		town.home(places[i].origin).add_child(one)


## The middle of each pickup. -Z is the way the traffic beside it drives.
static func find(town: Town, many: int) -> Array[Transform3D]:
	var plan := town.plan
	var all := []
	for road in plan.roads:
		if road.paving or road.kind.ways[0].is_empty() or road.track.length < 2.0 * FREE or (plan.network and road.kind.name in ["street", "narrow", "yard"]):
			continue
		var u := FREE
		while u < road.track.length - FREE:
			all.append([road, u])
			u += 30.0
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(["help", plan.map.id])
	var found: Array[Transform3D] = []
	for attempt in 600:
		if found.size() >= many or not all:
			break
		var pick: Array = all.pop_at(dice.randi() % all.size())
		var place := _bay(town, pick[0], pick[1])
		if place != Transform3D.IDENTITY and not found.any(func(other: Transform3D) -> bool: return other.origin.distance_to(place.origin) < EVERY):
			found.append(place)
	return found


## A free place for all of it beside the right-hand lane, or IDENTITY.
static func _bay(town: Town, road: TownPlan.Road, u: float) -> Transform3D:
	var plan := town.plan
	var track := road.track
	if road.is_low(u) or road.stops.any(func(stop: Array) -> bool: return absf(stop[0] - u) < FREE) or absf(track.heading(u - 16.0).angle_to(track.heading(u + 14.0))) > 0.05:
		return Transform3D.IDENTITY
	var f := track.heading(u)
	var right := Track.right_of(f)
	var foot := track.at(u)
	var d := road.half - 1.0
	while d < road.half + 2.5 and plan.edge(foot + right * d) <= 0.0:
		d += 0.1
	var p := foot + right * (d + 1.15)
	if plan.edge(p) < 0.9 or plan.edge(p) > 1.5: # a lane of another road, or none at all
		return Transform3D.IDENTITY
	var basis := Basis.looking_at(Vector3(f.x, 0, f.y))
	var place := Transform3D(basis, Vector3(p.x, plan.height(p), p.y))
	var ring := Taken.patch(place, Rect2(-1.1, -NOSE - HALF, OUT + HALF + 1.2, NOSE + TAIL + 2.0 * HALF))
	if Taken.on_road(plan, ring) > 0.5 or town.taken.in_the_way("car", ring, 0.0, 2.0):
		return Transform3D.IDENTITY
	for along: float in [0.0, AHEAD]:
		var at := p + f * along
		if absf(plan.height(at) - plan.height(at - right * 2.0)) > 0.25:
			return Transform3D.IDENTITY
	return place


## Sets a car down with its wheels on the ground, whichever way that slopes. Returns where its middle is, seen from above.
func _set_down(plan: TownPlan, car: Node3D) -> Vector2:
	var hubs := {}
	for hub: String in HUBS:
		var at := transform * (car.transform * ((car.get_node(hub) as Node3D).position * Vector3(1, 0, 1)))
		hubs[hub] = Vector3(at.x, plan.height(Vector2(at.x, at.z)), at.z)
	var front: Vector3 = (hubs.wheel_fl + hubs.wheel_fr) * 0.5
	var back: Vector3 = (hubs.wheel_bl + hubs.wheel_br) * 0.5
	var across: Vector3 = hubs.wheel_fr + hubs.wheel_br - hubs.wheel_fl - hubs.wheel_bl
	var z := (back - front).normalized()
	var x := (across - z * across.dot(z)).normalized()
	var share := -(car.get_node("wheel_fl") as Node3D).position.z / back.distance_to(front) # of the way from the front axle to the back one
	var middle := front.lerp(back, share)
	car.transform = transform.affine_inverse() * Transform3D(Basis(x, z.cross(x), z), middle)
	return Vector2(middle.x, middle.z)


func _build(town: Town, place: Transform3D, number: int, first: bool) -> void:
	transform = place
	var plan := town.plan
	var dice := hash([plan.map.id, number])
	var kind: String = CARS[absi(dice) % CARS.size()]
	var broken := town.fleet(kind).moving(kind, {"seed": dice, "snow": 0.25, "people": false})
	broken.position = Vector3(0.1, 0, -AHEAD)
	broken.rotation.y = -0.05
	var pickup := town.fleet(PICKUP).moving(PICKUP, {"seed": dice, "snow": 0.15})
	pickup.rotation.y = 0.10 # its tail stands out a little towards whoever comes
	for one: Array in [[broken, kind, 0.0], [pickup, PICKUP, 6.0]]:
		add_child(one[0])
		var size := Town.about_car(one[1])
		var spot := _set_down(plan, one[0])
		cars.append(one[0])
		var turned := (place.basis * (one[0] as Node3D).basis) * Vector3.FORWARD
		if first:
			plan.standing.get_or_add(Vector2i((spot / Standing.CELL).floor()), []).append(Standing.new(spot, Vector2(turned.x, turned.z).normalized(), Vector2(size.length, size.width) * 0.5))
		town.taken.note("car", NAME, Taken.patch(place * (one[0] as Node3D).transform, Rect2(-size.width * 0.5, -size.length * 0.5, size.width, size.length)), 0.0, size.height)
		for part: String in ["body", "far"]:
			var lamps: GeometryInstance3D = one[0].get_node(part)
			lamps.set_meta("head", one[2])
			_lamps.append(lamps)
	var half: float = Town.about_car(PICKUP).width * 0.5
	for cone: Array in CONES:
		var at := Vector3(-half - 0.15 + cone[1], 0, -cone[0])
		var spot := place * at
		while plan.edge(Vector2(spot.x, spot.z)) > -0.15 and at.x > -half - 2.0: # out of the snow, to the edge of the road
			at.x -= 0.1
			spot = place * at
		at.y = plan.height(Vector2(spot.x, spot.z)) - place.origin.y
		var one := MeshInstance3D.new()
		one.mesh = cone_mesh()
		one.position = at
		one.material_override = town.lorries._skin("body")
		one.visibility_range_end = 120.0
		town.lorries._dress(one, [Color(1, 1, 1, 0.3), Color(0, 0, number * 0.1, 0)])
		add_child(one)
		cones.append(one)
	var beacons: Array = Town.about_car(PICKUP).flash
	_light = town.omni(Vector3.ZERO, Color(1.0, 0.50, 0.08), 12.0, 18.0, 110.0)
	_light.get_parent().remove_child(_light)
	_light.position = Vector3(0, 2.7, 0.4)
	_light.shadow_enabled = true # or it shines through the pickup, which then seems to hang in the air
	_light.distance_fade_shadow = 45.0
	add_child(_light)
	town.halo(beacons.map(func(at: Array) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(at[0], at[1], at[2]))), Color(1.0, 0.45, 0.06), 2.2, 1.3, _light).set_shader_parameter("faces", Vector3.FORWARD)
	for halo in _light.get_children(): # the light carries them only so that both go on and off together
		(halo as Node3D).position -= _light.position


static func cone_mesh() -> Mesh:
	if not _cone:
		var scene: Node = (load(StreetCars.FOLDER + PICKUP + "/cone.gltf") as PackedScene).instantiate()
		_cone = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
	return _cone


func _process(_delta: float) -> void:
	var on := int(fmod(KitEscort.clock, BLINKS) < BLINKS * 0.5)
	if on == _on:
		return
	_on = on
	var eye := get_viewport().get_camera_3d()
	if eye and eye.global_position.distance_squared_to(global_position) > SHOWS * SHOWS:
		return
	for one in _lamps:
		one.set_instance_shader_parameter("own_lamps", Vector3(one.get_meta("head"), 2.0, CarLook.BOTH * on))
	_light.visible = on == 0
