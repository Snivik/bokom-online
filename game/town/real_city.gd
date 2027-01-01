class_name RealCity
extends RefCounted
## Builds a real place: houses raised from their true outlines, the walls of its
## cuttings and tunnels, fences, rails, trees, and whatever the list of the
## Dresser puts along the streets. tools/import_osm.py writes where things are;
## town/kit/ knows how each of them looks.

const SIGNS := ["АПТЕКА", "ПРОДУКТЫ", "КОФЕ", "ЦВЕТЫ", "БАНК", "ПЕКАРНЯ", "РЕСТОРАН", "ВИНО", "ОПТИКА", "КНИГИ", "САЛОН", "СУШИ", "ТКАНИ", "БУЛОЧНАЯ", "СТОМАТОЛОГИЯ", "РЕМОНТ ЧАСОВ", "ЗООТОВАРЫ", "ХИНКАЛЬНАЯ"]
const SHOPS := {"main": 0.7, "one_way_3": 0.75, "one_way_4": 0.8, "one_way_5": 0.8, "street": 0.25, "one_way_2": 0.3} # share of the fronts on such a road

var town: Town
var plan: TownPlan
var scenery: Scenery
var dresser: Dresser
var data: Dictionary
var rules: Dictionary # what is added where nothing is written: "cars" and "shops" as shares, "lamps", "wires"; and in what style: "houses", "stops", "forest"
var flyovers: KitFlyovers
var rng: RandomNumberGenerator
var snow: StandardMaterial3D


func _init(on: Scenery) -> void:
	scenery = on
	town = on.town
	plan = on.plan
	rng = on.rng
	data = plan.map.data
	rules = data.get("rules", {})
	snow = on.snow
	dresser = Dresser.new(on)
	flyovers = KitFlyovers.new(town)


func steps() -> Array[Callable]:
	# Whatever stands on the ground notes it in town.taken and asks there first, so the order
	# says who gives way: houses and walls stand where they are, lamps move a little, cars may be left out.
	return [_houses, _slopes, _tunnels, _flyovers, _barriers, _islands, _rails, scenery._landmarks, dresser.dress.bind(Dresser.MARKS), dresser.dress.bind(Dresser.WALLS), _parapets, dresser.dress.bind(Dresser.BIG), _fences,
		dresser.dress.bind(Dresser.POSTS), _highways, scenery._crossings, scenery._lamps, _bus_stops, dresser.dress.bind(Dresser.CARS), _parked_cars, dresser.dress.bind(Dresser.SMALL), _trees, scenery._wires, _harden, dresser.finish, flyovers.finish]


func _highways() -> void:
	Highways.new(plan).put_boards(town, dresser.props)


# --- Houses -----------------------------------------------------------------------

func _houses() -> void:
	var kit := KitHouses.new(town)
	var beacons := []
	var rows: Array = data.get("buildings", [])
	var rings: Array[PackedVector2Array] = []
	for row: Dictionary in rows:
		var ring := GameMap.line(row.at)
		if ring.size() > 2 and Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		rings.append(ring)
	var told := dresser.looks_of(rings)
	for i in rows.size():
		await town.rest()
		var ring := rings[i]
		if ring.size() < 3:
			continue
		ring = _off_the_road(ring)
		if Taken.on_road(plan, ring) > 1.0: # drawn right across a street
			town.taken.unbuilt.append("%s at %s" % [rows[i].style, ring[0].round()])
			continue
		_take(ring)
		var base := INF
		for p in ring:
			base = minf(base, plan.height(p))
		var hint: Dictionary = told.get(i, {})
		if hint.has("mark_on"):
			dresser.marks.put(hint.mark_on, Transform3D.IDENTITY, {"ring": ring, "base": base, "front": hint.front})
			continue
		if rows[i].style == "canopy":
			_canopy(ring, base)
			continue
		if rules.get("houses", "") == "villas" and rows[i].style in ["plaster", "brick"] and rows[i].floors < 5 and absf(_area(ring)) < 900.0 and not hint.get("house", {}).has("kind"):
			dresser.kit("villas").raise(ring, {"seed": i, "floors": clampi(rows[i].floors, 1, 3)}.merged(hint.get("house", {}), true))
			continue
		var look := KitHouses.kind_for(rows[i], i)
		look.merge(hint.get("house", {}), true)
		_survey(ring, look)
		var roof := kit.raise(ring, base, look)
		if roof > 38.0:
			var middle := ring[0].lerp(ring[ring.size() / 2], 0.5)
			beacons.append(Transform3D(Basis.IDENTITY, Vector3(middle.x, base + roof + 2.0, middle.y)))
	kit.finish()
	town.halo(beacons, Color(1.0, 0.06, 0.03), 3.4, 1.4)


static func _area(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in ring.size():
		sum += ring[i].cross(ring[(i + 1) % ring.size()])
	return sum * 0.5


## To the right of a wall whose house lies on its left.
static func _outward(a: Vector2, b: Vector2) -> Vector2:
	var along := (b - a).normalized()
	return Vector2(along.y, -along.x)


## How far each wall is from the street, and whether it has shops.
func _survey(ring: PackedVector2Array, look: Dictionary) -> void:
	var roads := PackedFloat32Array()
	var fronts := PackedFloat32Array()
	look.near = INF
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var out := _outward(a, b)
		var middle := (a + b) * 0.5
		var away := plan.edge(middle + out)
		look.near = minf(look.near, away)
		roads.append(away)
		fronts.append(0.0)
		if look.kind in ["shed", "low", "school", "factory", "frame", "wrapped", "church", "yard_house"] or look.floors < 2 or a.distance_to(b) < 9.0:
			continue
		if away > 26.0 or away < 0.5 or plan.edge(middle + out * 5.0) > away - 2.5:
			continue
		var kind := plan.kind_at(middle + out * away)
		if rng.randf() < look.get("shops", rules.get("shops", SHOPS.get(kind.name if kind else "", 0.0))):
			fronts[i] = away
	look.roads = roads
	look.fronts = fronts


## The open data does not know how wide a road is: a house that stands a little on one moves back.
func _off_the_road(ring: PackedVector2Array) -> PackedVector2Array:
	var best := ring.duplicate()
	var least := Taken.on_road(plan, ring)
	for turn in 4:
		if least < 0.03 or least > 1.5:
			break
		var deepest := 0.0
		var spot := Vector2.INF
		for i in ring.size():
			var b := ring[(i + 1) % ring.size()]
			for k in ceili(ring[i].distance_to(b)):
				var p := ring[i].move_toward(b, k)
				if -plan.edge(p) > deepest:
					deepest = -plan.edge(p)
					spot = p
		if spot == Vector2.INF:
			break
		var by := plan.outward(spot) * (deepest + 0.15)
		for i in ring.size():
			ring[i] += by
		var now := Taken.on_road(plan, ring)
		if now < least:
			least = now
			best = ring.duplicate()
	return best


## A petrol station's roof on its posts, bright from below.
func _canopy(ring: PackedVector2Array, base: float) -> void:
	var middle := Vector2.ZERO
	for p in ring:
		middle += p / ring.size()
	var place := Transform3D(Basis.IDENTITY, Vector3(middle.x, base, middle.y))
	var parent := town.home(place.origin)
	MeshKit.add(parent, _slab(ring, middle, 0.3, 4.9, 5.7), Town.paint(Color(0.50, 0.03, 0.02), 0.4), place)
	MeshKit.add(parent, _slab(ring, middle, 0.0, 4.8, 4.92), Town.glowing(Color(0.92, 0.96, 1.0), 1.6), place, 1, false)
	MeshKit.add(parent, _slab(ring, middle, 0.1, 5.7, 5.95), snow, place)
	var posts := []
	var whole := town.taken.whole()
	town.taken.note("roof", "canopy", ring, 4.8, 6.0, whole)
	for p in ring:
		var at := p.lerp(middle, 0.25)
		if Taken.depth(plan, at) > -0.4: # it reaches over a road, but stands beside it
			continue
		posts.append(Transform3D(Basis.IDENTITY, Vector3(at.x, base + 2.4, at.y)))
		town.taken.note("post", "canopy post", Taken.patch(posts[-1], Rect2(-0.2, -0.2, 0.4, 0.4)), 0.0, 4.9, whole)
	town.scatter(MeshKit.rounded_box(Vector3(0.4, 4.9, 0.4), 0.05, 1), Town.paint(Color(0.55, 0.55, 0.56), 0.5), posts)
	town.omni(place.origin + Vector3(0, 4.2, 0), Color(0.92, 0.96, 1.0), 60.0, 26.0, 220.0)


## Take the ground of a house, so that nothing else is put there.
func _take(ring: PackedVector2Array) -> void:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	for z in range(floori(box.position.y / 32.0), floori(box.end.y / 32.0) + 1):
		for x in range(floori(box.position.x / 32.0), floori(box.end.x / 32.0) + 1):
			scenery.taken.get_or_add(Vector2i(x, z), []).append(ring)


## A flat plate over an outline, `reach` metres wider than it on all sides.
func _slab(ring: PackedVector2Array, middle: Vector2, reach: float, low: float, high: float) -> ArrayMesh:
	var wider: Array[PackedVector2Array] = [ring]
	if reach > 0.02:
		wider = Geometry2D.offset_polygon(ring, reach, Geometry2D.JOIN_MITER)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for outline: PackedVector2Array in wider:
		if Geometry2D.is_polygon_clockwise(outline):
			continue
		for i in outline.size():
			var a := outline[i] - middle
			var b := outline[(i + 1) % outline.size()] - middle
			var out := _outward(a, b)
			st.set_normal(Vector3(out.x, 0, out.y))
			for v: Array in [[a, low], [b, high], [a, high], [a, low], [b, low], [b, high]]:
				st.add_vertex(Vector3(v[0].x, v[1], v[0].y))
		var order := Geometry2D.triangulate_polygon(outline)
		for level: Array in [[high, Vector3.UP], [low, Vector3.DOWN]]:
			st.set_normal(level[1])
			for k in order:
				st.add_vertex(Vector3(outline[k].x - middle.x, level[0], outline[k].y - middle.y))
	return st.commit()


# --- Slopes and barriers --------------------------------------------------------------

## Points beside a line, `d` metres to its right.
static func _offset(line: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size():
		var f := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		out.append(line[i] + Vector2(-f.y, f.x) * d)
	return out


## Retaining walls where a road runs below its surroundings.
func _slopes() -> void:
	for one: Dictionary in data.get("ground", []):
		if not one.has("line"):
			continue
		var line := PackedVector2Array()
		for p: Array in one.line:
			line.append(Vector2(p[0], p[1]))
		line = Track.even(line).points
		var half: float = one.wide
		for side: float in [-1.0, 1.0]:
			var near := _offset(line, side * (half - 0.35))
			var far := _offset(line, side * (half + float(one.slope) + 1.5))
			var foot := PackedVector3Array()
			var head := PackedVector3Array()
			for i in line.size() + 1:
				if i < line.size() and plan.height(far[i]) - plan.height(near[i]) > 0.5 and plan.edge(near[i]) > -0.6:
					foot.append(Vector3(near[i].x, plan.height(near[i]) - 0.3, near[i].y))
					head.append(Vector3(near[i].x, plan.height(far[i]) + 0.9, near[i].y))
				else:
					if foot.size() > 2:
						if side < 0.0:
							foot.reverse()
							head.reverse()
						dresser.edges.run("trench_wall", foot, {"top": head})
					foot = PackedVector3Array()
					head = PackedVector3Array()


## Walls, columns, lamps and mouths of the roads that run under others.
func _tunnels() -> void:
	for i in plan.lower.size():
		var under := plan.lower[i]
		var tall: float = under.words.clear
		var together := under.roads.size() > 1
		var ends := Vector2(INF, 0) # metres along the last road between which it has walls
		for k in under.roads.size():
			var road := under.roads[k]
			var path := PackedVector3Array()
			var u := road.trim.x
			while u < road.track.length - road.trim.y:
				var p := road.track.at(u)
				if under.sheltered(p):
					ends = Vector2(minf(ends.x, u), u)
					path.append(Vector3(p.x, under.height(p), p.y))
					if fmod(u - road.trim.x, 16.0) < 4.0:
						town.add_lamp(path[-1] + Vector3(0, tall, 0), Town.SODIUM)
				u += 4.0
			flyovers.tunnel(path, road.half + 0.3, tall, {"level": i + 1, "columns": together, "open": k > 0, "lamps": [-0.42 * road.half, 0.42 * road.half] if together else [-road.half - 0.1, road.half + 0.1]})
		# Something dark above the girders, from one mouth to the other
		var ring := PackedVector2Array()
		for mouth: Array in under.mouths:
			for side: float in [-1.0, 1.0]:
				ring.append(mouth[0] - mouth[1] * 0.3 + Vector2(-mouth[1].y, mouth[1].x) * (mouth[2] + 1.0) * side)
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		var middle: Vector2 = (under.mouths[0][0] + under.mouths[1][0]) * 0.5
		var above := Vector3(middle.x, plan.height(middle), middle.y)
		MeshKit.add(town.home(above), _slab(ring, middle, 0.0, -0.22, -0.12), Town.paint(Color(0.05, 0.048, 0.045), 0.95), Transform3D(Basis.IDENTITY, above), 1, false)
		for k in 2:
			var mouth: Array = under.mouths[k]
			var out: Vector2 = mouth[1]
			var boards := []
			if together and under.words.has("boards"): # over the half that drives in
				var enters := under.roads.any(func(road: TownPlan.Road) -> bool: return road.track.heading(road.track.locate(mouth[0]).x).dot(out) < 0.0)
				boards = ["", ""] + under.words.boards if enters else []
			var place := Transform3D(Basis.looking_at(Vector3(-out.x, 0, -out.y)), Vector3(mouth[0].x, under.height(mouth[0]), mouth[0].y))
			# The walls beside the way in are straight: where the road bends away they end sooner.
			var wings := []
			for s: float in [-1.0, 1.0]:
				var long := 1.0
				while long < mouth[3] + 2.0:
					var foot := place * Vector3(s * (mouth[2] + 0.3), 0, long + 0.5)
					if under.edge(Vector2(foot.x, foot.z)) < 0.1:
						break
					long += 0.5
				wings.append(long)
			flyovers.portal(place, mouth[2] * 2.0, tall, {"boards": boards, "wings": wings})
			if not together:
				# From the ends of the walls inside to the sides of the opening
				var road := under.roads[0]
				var inside: float = ends[0] + 0.3
				if road.track.at(ends[1]).distance_to(mouth[0]) < road.track.at(ends[0]).distance_to(mouth[0]):
					inside = ends[1] - 0.3
				for s: float in [-1.0, 1.0]:
					var foot := road.track.beside(inside, s * (road.half + 0.6))
					var here := Vector3(foot.x, place.origin.y, foot.y)
					var side := signf((place.affine_inverse() * here).x)
					flyovers.cheek(here, place * Vector3(side * (mouth[2] + 0.1), 0, -0.6), tall, i + 1)


func _flyovers() -> void:
	for row: Dictionary in data.get("decks", []):
		var path := PackedVector3Array()
		for i in range(0, row.line.size(), 3):
			path.append(Vector3(row.line[i], row.line[i + 2] + plan.height(Vector2(row.line[i], row.line[i + 1])) * smoothstep(3.0, 0.0, row.line[i + 2]), row.line[i + 1]))
		flyovers.deck(path, row.wide, {"lanes": int(row.lanes), "ground": func(p: Vector2) -> float: return plan.height(p), "keep_clear": func(p: Vector2) -> bool: return plan.edge(p) < 0.9 or plan.lower.any(func(under: TownPlan) -> bool: return under.edge(p) < 1.6) or town.taken.in_the_way("deck", Taken.disc(p, 0.9)) != null})


## The steel rail between the halves of a wide road.
func _barriers() -> void:
	for line: PackedVector2Array in plan.ridges:
		var track := Track.through(line)
		var path := PackedVector3Array()
		var u := 0.0
		while u <= track.length:
			var p := track.at(u)
			if u + 2.0 > track.length or plan.dives(p, track.heading(u)):
				if path.size() > 2:
					dresser.edges.run("steel_rail", path)
				path = PackedVector3Array()
			else:
				path.append(Vector3(p.x, plan.height(p) + 0.05, p.y))
			u += 2.0


## Snowy islands with a kerb round them, where a road divides or pumps stand.
func _islands() -> void:
	for island: Dictionary in data.get("islands", []):
		if not island.has("to"):
			continue
		var from := GameMap.spot(island.at)
		var to := GameMap.spot(island.to)
		var f := (to - from).normalized()
		var path := PackedVector3Array()
		for k in 13: # the road lies to the left of the line
			var end := to if k < 7 else from
			var p: Vector2 = end + Track.right_of(f).rotated((-PI if k < 7 else 0.0) + PI * (k if k < 7 else k - 7) / 6.0) * (float(island.radius) - 0.05)
			path.append(Vector3(p.x, plan.height(p), p.y))
		path.append(path[0])
		if island.get("kerb", true):
			dresser.edges.run("kerb", path)
		if island.get("rail", false):
			var middle := from.lerp(to, 0.5)
			dresser.edges.run("steel_rail", PackedVector3Array([Vector3(from.x, plan.height(from) + 0.05, from.y), Vector3(middle.x, plan.height(middle) + 0.05, middle.y), Vector3(to.x, plan.height(to) + 0.05, to.y)]))
		_stand(plan, from - f * 0.6, to + f * 0.6, maxf(float(island.radius) - 0.9, 0.25))


## Metres from the edge of a road to where a railing belongs because the ground falls away
## behind it, or INF. `side` is -1 for the left edge and 1 for the right one. Fills `at` with
## the place on the edge and the way out of the road.
static func brink(plan: TownPlan, road: TownPlan.Road, u: float, side: float, at: Array) -> float:
	var out := Track.right_of(road.track.heading(u)) * side
	var p := road.track.at(u) + out * road.half
	var e := plan.edge(p)
	if road.is_low(u) or absf(e) > 1.6 or plan.outward(p).dot(out) < 0.6:
		return INF
	out = plan.outward(p)
	p -= out * e
	p -= out * plan.edge(p)
	at.assign([p, out])
	var here := plan.height(p)
	if plan.edge(p + out * 3.0) < 1.5 or here - minf(plan.height(p + out * 5.0), plan.height(p + out * 8.0)) < 1.3:
		return INF # another road lies there, or nothing to fall down from
	var off := 2.2
	while off > 0.7 and plan.height(p + out * off) < here - 0.25:
		off -= 0.1
	return off


## Railings with a kerb wherever a road runs high above what lies beside it: bridges, ramps,
## the brink of a cutting.
func _parapets() -> void:
	for road in scenery.streets:
		for side: float in [-1.0, 1.0]:
			var rail := PackedVector3Array()
			var kerb := PackedVector3Array()
			var level := false
			var u := 0.0
			while u <= road.track.length + 2.0:
				var at := [Vector2.ZERO, Vector2.ZERO]
				var off := brink(plan, road, u, side, at) if u <= road.track.length else INF
				var p := Vector2.ZERO
				for closer: float in [0.0, 0.6, 1.0, 1.4]:
					if off < INF:
						p = at[0] + at[1] * maxf(off - closer, 0.6)
						if _open_for_rail(rail, p):
							break
				if off == INF or has_wall(town.taken, p, 1.6) or not _open_for_rail(rail, p):
					if rail.size() > 1:
						for line: PackedVector3Array in [rail, kerb]:
							if side < 0.0:
								line.reverse()
						dresser.edges.run("bridge_rail", rail, {"tall": 1.15})
						dresser.edges.run("kerb", kerb)
					rail = PackedVector3Array()
					kerb = PackedVector3Array()
				else:
					var here := plan.height(at[0])
					rail.append(Vector3(p.x, here + RAIL_FOOT, p.y))
					var q: Vector2 = at[0] + at[1] * 0.2
					kerb.append(Vector3(q.x, here, q.y))
				u += 2.0


func _open_for_rail(rail: PackedVector3Array, p: Vector2) -> bool:
	var before := Vector2(rail[-1].x, rail[-1].z) if rail else p + Vector2(0.3, 0)
	return town.taken.in_the_way("wall", Taken.strip(before, p, 0.2), 0.0, 1.5) == null


const RAIL_FOOT := 0.32 # the pavement of a bridge lies this much above its road, snow and all


## Does a wall or railing run within so many metres?
static func has_wall(taken: Taken, p: Vector2, near: float) -> bool:
	var box := PackedVector2Array([p + Vector2(-near, -near), p + Vector2(near, -near), p + Vector2(near, near), p + Vector2(-near, near)])
	return taken.around(box).any(func(one: Taken.Thing) -> bool: return one.what == "wall" and one.level == 0)


## Whatever stands where a car can get, beside a road or in the snow along it, stops the car.
func _harden() -> void:
	for one in town.taken.things:
		if one.low > 0.5 or one.what in ["roof", "snow", "rail", "crown"]:
			continue
		var on := plan if one.level == 0 else plan.lower[one.level - 1]
		if one.ring.size() == 4:
			_harden_box(on, one.ring, one.what == "car")
			continue
		for i in one.ring.size():
			var a := one.ring[i]
			var b := one.ring[(i + 1) % one.ring.size()]
			var inner := (b - a).normalized().orthogonal() * 0.3 * (-1.0 if Taken.area(one.ring) > 0.0 else 1.0)
			_harden_box(on, PackedVector2Array([a, b, b + inner, a + inner]), false)


func _harden_box(on: TownPlan, ring: PackedVector2Array, always: bool) -> void:
	var a := (ring[0] + ring[3]) * 0.5
	var b := (ring[1] + ring[2]) * 0.5
	var thick := ring[0].distance_to(ring[3]) * 0.5
	if a.distance_to(b) < thick * 2.0: # along its longer side
		thick = a.distance_to(b) * 0.5
		a = (ring[0] + ring[1]) * 0.5
		b = (ring[2] + ring[3]) * 0.5
	var pieces := maxi(ceili(a.distance_to(b) / 6.0), 1)
	for k in pieces:
		var from := a.lerp(b, float(k) / pieces)
		var to := a.lerp(b, float(k + 1) / pieces)
		var near := INF
		for t: float in [0.0, 0.5, 1.0]:
			near = minf(near, on.edge(from.lerp(to, t)) - thick)
		var kind := on.kind_at((from + to) * 0.5)
		if always or near < Snowbank.DEEPEST * (kind.spread if kind else 1.0) + 0.3:
			_stand(on, from, to, thick)


static func _stand(on: TownPlan, from: Vector2, to: Vector2, thick: float) -> void:
	var middle := (from + to) * 0.5
	var along := (to - from).normalized() if from != to else Vector2(1, 0)
	on.standing.get_or_add(Vector2i((middle / Standing.CELL).floor()), []).append(Standing.new(middle, along, Vector2(maxf(from.distance_to(to) * 0.5, 0.1), maxf(thick, 0.1))))


# --- What the open data knows ------------------------------------------------------------

func _fences() -> void:
	for row: Dictionary in data.get("fences", []):
		var track := Track.through(GameMap.line(row.at))
		var path := PackedVector3Array()
		var u := 0.0
		while u <= track.length + 1.9:
			var p := track.at(u)
			var shut := u > track.length or plan.edge(p) < 2.2 or dresser.is_fenced(p)
			if not shut:
				var before := Vector2(path[-1].x, path[-1].z) if path else p - track.heading(u) * 0.2
				shut = town.taken.in_the_way("wall", Taken.strip(before, p, 0.14), 0.0, 2.0) != null
			if shut:
				if path.size() > 2:
					dresser.edges.run("slab_wall" if row.kind == "wall" else "bars_black", path, {"seed": hash(path[0])})
				path = PackedVector3Array()
			else:
				path.append(Vector3(p.x, plan.height(p) + Dresser.GROUND, p.y))
			u += 2.0


func _rails() -> void:
	var bed := Town.paint(Color(0.10, 0.09, 0.085), 0.95)
	var steel := Town.paint(Color(0.55, 0.55, 0.58), 0.22, 0.95)
	const STEP := 6.0
	for row: Array in data.get("rails", []):
		var track := Track.through(GameMap.line(row))
		var tall := _bed(track, STEP)
		var from := -1 # where the piece begins that is being laid
		for i in tall.size():
			var here := track.at(minf(i * STEP, track.length))
			var next := track.at(minf((i + 1) * STEP, track.length))
			# Where a road is carried over them they run on below it, out of sight; and into a shed.
			var laid := i + 1 < tall.size() and not (_is_buried(here, tall[i]) and _is_buried(next, tall[i + 1]))
			var strip := Taken.strip(here, next, 1.3)
			var low := tall[i] - plan.height(here) if laid else 0.0
			if laid and (town.taken.in_the_way("rail", strip, 0.0, 0.7) or low > -0.7 and Taken.on_road(plan, strip) > -0.5):
				laid = false
			if laid:
				town.taken.note("rail", "rails", strip, low, low + 0.7)
				if from < 0:
					from = i
			if from >= 0 and (not laid or i - from >= 15):
				var to := i + 1 if laid else i
				if to == from:
					from = -1
					continue
				var rows := {}
				for d: float in [-1.25, 1.25, -0.80, -0.72, 0.72, 0.80]:
					var path := PackedVector3Array()
					for k in range(from, to + 1):
						var at := track.beside(minf(k * STEP, track.length), d)
						path.append(Vector3(at.x, tall[k] + (0.52 if absf(d) > 1.0 else 0.66), at.y))
					rows[d] = path
				var parent := town.home(rows[1.25][0])
				_strip(parent, rows[1.25], rows[-1.25], bed)
				_strip(parent, rows[-0.72], rows[-0.80], steel)
				_strip(parent, rows[0.80], rows[0.72], steel)
				from = to if laid else -1


## Height of a railway's bed: that of the land without the banks that carry roads over it.
func _bed(track: Track, step: float) -> PackedFloat32Array:
	var land := PackedFloat32Array()
	var u := 0.0
	while u < track.length + step - 0.01:
		var p := track.at(minf(u, track.length))
		land.append(minf(plan.height(p), minf(plan.height(track.beside(minf(u, track.length), 2.0)), plan.height(track.beside(minf(u, track.length), -2.0)))))
		u += step
	const WIDE := 8 # steps to either side, more than half of the widest bank
	for turn in 2:
		var next := PackedFloat32Array()
		for i in land.size():
			var best := land[i]
			for k in range(maxi(i - WIDE, 0), mini(i + WIDE + 1, land.size())):
				best = maxf(best, land[k]) if turn else minf(best, land[k])
			next.append(best)
		land = next
	return land


func _is_buried(p: Vector2, bed: float) -> bool:
	return plan.height(p) > bed + 0.9


func _strip(parent: Node3D, one: PackedVector3Array, other: PackedVector3Array, material: Material) -> void:
	MeshKit.add(parent, MeshKit.skin([one, other]), material).visibility_range_end = 420.0


func _trees() -> void:
	var bark := town.shader("snowy", {"base": Color(0.12, 0.10, 0.09), "cover": 0.35, "noise": town.noise})
	var places := [[], [], [], []]
	var put := func(at: Vector2, size: float) -> bool:
		if plan.edge(at) > 1.6 and town.taken.in_the_way("tree", Taken.disc(at, 0.22 * size), 0.0, 2.2) == null and town.taken.in_the_way("crown", Taken.disc(at, 1.1 * size), 2.2, 5.5 * size) == null:
			var whole := town.taken.whole()
			town.taken.note("tree", "tree", Taken.disc(at, 0.16 * size), 0.0, 2.2, whole)
			town.taken.note("crown", "tree", Taken.disc(at, 1.1 * size), 2.2, 5.5 * size, whole)
			places[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), scenery._spot(at, Scenery.FLOOR_SNOW)))
			return true
		return false
	var asked := {} # row -> [trees, how many of them found no free ground]
	for tree: Array in dresser.trees:
		var row: Array = asked.get_or_add(tree[2], [0, 0])
		row[0] += 1
		row[1] += int(not put.call(tree[0], tree[1]))
	for row: String in asked:
		if asked[row][1] * 2 > asked[row][0]:
			town.taken.thin.append("%s (%d of %d found no free ground)" % [row, asked[row][1], asked[row][0]])
	for pair: Array in data.get("trees", []):
		put.call(GameMap.spot(pair), rng.randf_range(0.9, 1.7))
	if dresser.groves:
		await dresser.kit("forest").fill(dresser.groves)
	if rules.has("forest"):
		var areas: Array[PackedVector2Array] = []
		areas.assign(data.get("woods", []).map(func(row: Array) -> PackedVector2Array: return GameMap.line(row)))
		await dresser.kit("forest").woods(areas, rules.forest)
	for row: Array in [] if rules.has("forest") else data.get("woods", []):
		var ring := GameMap.line(row)
		var box := Rect2(ring[0], Vector2.ZERO)
		for p in ring:
			box = box.expand(p)
		for i in mini(int(box.get_area() / 55.0), 4000):
			var at := box.position + Vector2(rng.randf(), rng.randf()) * box.size
			# Only what can be seen from a road.
			if plan.edge(at) < 28.0 and Geometry2D.is_point_in_polygon(at, ring):
				put.call(at, rng.randf_range(1.0, 1.9))
	for kind in 4:
		scenery.bare_trees(rng.randf_range(4.6, 6.4), bark, places[kind])


func _bus_stops() -> void:
	var kind: String = rules.get("stops", "bus_stop") # of glass and light, or timber ones
	for pair: Array in data.get("stops", []):
		var at := GameMap.spot(pair)
		var away := plan.edge(at)
		if away > 12.0 or away < -12.0:
			continue
		var out := plan.outward(at)
		at += out * (2.6 - away)
		for along: float in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0, 13.0, -13.0]:
			var place := Transform3D(Basis.looking_at(Vector3(out.x, 0, out.y)), scenery._spot(at + Track.right_of(out) * along, Dresser.GROUND))
			var p := Vector2(place.origin.x, place.origin.z)
			if absf(plan.edge(p) - 2.6) < 0.6 and dresser.stands_free(kind, place):
				if dresser.claim("bus_stop", p, 60.0):
					dresser.put(kind, place)
				break


## To the right of whoever drives up to a junction, on the first free ground before it.
func traffic_light(road: TownPlan.Road, u: float, side: float) -> void:
	var look := {"arm": 4.5 if road.half > 6.0 else 0.0}
	for back in 9:
		var v := u - side * back * 1.5
		if v < 0.0 or v > road.track.length:
			break
		var f := road.track.heading(v) * side
		for off: float in [1.0, 1.4, 1.9, 2.5, 3.2]:
			var place := scenery._flat(road.track.beside(v, side * (road.half + off)), f)
			if plan.edge(Vector2(place.origin.x, place.origin.z)) < 4.0 and dresser.stands_free("traffic_light", place, look):
				dresser.props.put("traffic_light", place, look)
				return


## In the side streets that nobody has described.
func _parked_cars() -> void:
	var share: float = rules.get("cars", 0.42)
	if share == 0.0:
		return
	for road in scenery.streets:
		if not road.kind.name in ["street", "narrow", "yard"]:
			continue
		for side: float in [-1.0, 1.0]:
			dresser.park(road.track, side, {"from": 14.0, "to": road.track.length - 14.0, "cars": share, "seed": hash([road.name, road.track.points[0], side])}, true)
