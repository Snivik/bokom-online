class_name Dresser
extends RefCounted
## Dresses real streets as somebody who drove along them wrote them down: which
## fence runs from where to where, what stands at the kerb, whose cars are parked.
## maps/<id>/dress.json has a list of ways; every row on a way counts its metres
## from the start of it, L and R as seen by whoever drives that way, and `off` in
## metres from the edge of the road. docs/map-format.md lists the rows.

const GROUND := 0.1 # the trodden snow of a pavement
const ORDINARY := ["saloon", "saloon", "saloon", "crossover", "crossover", "crossover", "minivan", "taxi", "van"]
const USUAL := ORDINARY + ORDINARY + ORDINARY + ORDINARY + ["saloon", "saloon", "saloon", "crossover", "crossover", "crossover", "minivan", "chereshnya", "kabluk"] + ["saiga_van", "saiga_tent", "saiga_box"] # one in sixteen is a light lorry
const REACH := 2.2 # wider than the road by more than this is a side street, not an edge
const GROVE := 8.0 # metres between the points of a line that a forest follows
## Single things that other kits than KitProps build. Those of KitFences are listed by FenceThings.
const BUILDINGS := ["fairy_gate", "castle_gate", "mall_red", "pale_office", "white_church", "police_post", "dps_cabin", "black_house", "long_restaurant", "white_cafe", "shop_row", "station_small", "portal_row", "guard_cabin"]
const WORKS := ["bridge_pillars", "substation", "radio_mast", "mast_lamps"]
const HAUNTS := ["marani", "polyus_arena", "privoz", "marani_sign", "privoz_sign", "rink_mast", "rink_board", "thuja"] # the first three are houses

var town: Town
var plan: TownPlan
var scenery: Scenery
var edges: KitEdges
var props: KitProps
var marks: KitLandmarks
var trees := [] # [place, size, row it comes from]
var groves := [] # rows for KitForest.fill, which plants them when everything else stands
var _kits := {} # name -> a kit that only some maps need
var _claimed := {} # what -> places, so that rules add nothing where the list has something
var _bays: Array[Vector2] = [] # where somebody asks you to stop: nobody may park there
var _fenced := {} # 4 m cells that have a fence
var _clear := [] # [place, radius] that stays free of parked cars, such as crossings
var _openings := [] # [place, radius] where a gate stands and no fence runs on
var _street := "" # the one being dressed, for messages


func _init(on: Scenery) -> void:
	for meet in on.plan.map.meets:
		var place: Dictionary = meet.get("place", {})
		if place:
			_bays.append(GameMap.spot(place.at))
	scenery = on
	town = on.town
	plan = on.plan
	edges = KitEdges.new(town)
	props = KitProps.new(town)
	marks = KitLandmarks.new(town)


## A kit that not every map needs is made when the first of its things is asked for.
func kit(name: String) -> RefCounted:
	if not _kits.has(name):
		_kits[name] = {"fences": KitFences, "villas": KitVillas, "village": KitVillage, "works": KitWorks, "forest": KitForest, "haunts": KitHaunts}[name].new(town)
	return _kits[name]


## The kit that puts a thing, or null where KitProps does.
func _kit_of(what: String) -> RefCounted:
	var name := "fences" if FenceThings.SIZES.has(what) else ("villas" if what in BUILDINGS else ("works" if what in WORKS else ("haunts" if what in HAUNTS else "")))
	return kit(name) if name else null


## The list is gone through once for each of these, so that what cannot move comes first.
enum {MARKS, WALLS, BIG, POSTS, CARS, SMALL}

## What these cover on the ground: the rest of them is up in the air.
const FEET := {"crossing_boom": Rect2(-0.35, -0.45, 1.0, 0.9), "mast_lamps": Rect2(-0.6, -0.6, 1.2, 1.2)}

var _blame := "" # what stood in the way of the thing that is looking for its place, at the first try


func dress(turn: int) -> void:
	for street: Dictionary in plan.map.data.get("dress", []):
		var way := way_of(plan, street)
		_street = street.name
		if way.length < 3.0:
			if turn == MARKS:
				town.taken.left_out.append("everything along %s: no road joins its stops" % street.name)
			continue
		var number := 0
		for row: Dictionary in street.rows:
			number += 1
			if _turn_of(row) != turn:
				continue
			row.seed = hash([street.name, number])
			if row.get("size") is Array:
				row.size = Vector2(row.size[0], row.size[1])
			for side: float in ([-1.0, 1.0] if row.get("side", "R") == "both" else [_side(row)]):
				if row.get("from", row.get("at", 0.0)) is Array or row.get("from", row.get("at", 0.0)) < way.length:
					_row(way, row, side)
				else:
					_miss("row %d" % number, row.get("from", row.get("at")), "%s is only %.0f m long" % [_street, way.length])
	Spots.new(self).dress()
	if turn == MARKS and "luxury_village" in plan.map.data.get("sets", []):
		for one: Dictionary in KitVillage.blocks():
			var place := Transform3D(Basis.looking_at(Vector3(-one.facing.x, 0, -one.facing.y)), Vector3(one.at.x, plan.height(one.at), one.at.y))
			if one.kind == "setts": # paving lies as the ground does
				place = plan.settle(Transform3D(place.basis, Vector3(one.at.x, 0, one.at.y)))
			kit("village").put(one.kind, place, one.options)
			if one.kind == "round_bed": # each has a pine of its own
				kit("forest").put("pine", place.translated(Vector3(0, 0.3, 0)), {"size": 0.85})
	for row: Dictionary in plan.map.data.get("far", []):
		if turn == (MARKS if row.has("mark") or row.get("put", "") in HAUNTS else BIG) and (row.has("mark") or row.has("put")):
			var at := GameMap.spot(row.at)
			var to := GameMap.spot(row.to) - at
			var place := Transform3D(Basis.looking_at(Vector3(-to.x, 0, -to.y)), Vector3(at.x, plan.height(at), at.y))
			if row.has("mark"):
				marks.put(row.mark, place, row)
			else:
				put(row.put, place, row)


static func _turn_of(row: Dictionary) -> int:
	if row.has("mark") or row.get("put", "") == "gate_leaves":
		return MARKS
	if row.has("edge"):
		return WALLS
	if row.has("put"):
		return MARKS if row.put in BUILDINGS or row.put in WORKS else BIG if row.put in ["petrol", "gantry", "zebra_pair", "bus_stop", "kiosk", "bin_shelter", "skip", "playground", "boom_gate", "crossing_hut", "crossing_plates", "crossing_boom", "wood_stop"] else (SMALL if row.put == "snow_heap" else POSTS)
	return POSTS if row.has("lamp") else (CARS if row.has("cars") else (SMALL if row.has("trees") or row.has("forest") else -1))


func finish() -> void:
	for made: RefCounted in [edges, props, town.vehicles, marks] + ([town.escort] if town.has_escort else []) + _kits.values():
		made.finish()


static func way_of(plan: TownPlan, street: Dictionary) -> Track:
	if street.has("line"): # drawn by hand, for a road without junctions that the network's routes pass by
		return Track.through(PackedVector2Array(street.line.map(GameMap.spot)))
	return plan.route(street.way.map(GameMap.spot), false)


## Tell the checks that something on the list is not there, or that little of a long row is.
func _miss(what: String, at: float, why: String, row := false) -> void:
	(town.taken.thin if row else town.taken.left_out).append("%s at %.0f m of %s (%s)" % [what, at, _street, why + (": " + _blame if _blame else "")])
	_blame = ""


static func _side(row: Dictionary) -> float:
	return -1.0 if row.get("side", "R") == "L" else 1.0


func _row(way: Track, row: Dictionary, side: float) -> void:
	if row.has("edge"):
		var long := 0.0
		_blame = ""
		for path in _paths(way, side, row.from, row.to, row.get("off", 3.4), row.edge != "kerb"):
			(kit("fences") if KitFences.KINDS.has(row.edge) else edges).run(row.edge, path, row)
			long += path.size() * 2.0
			for p in path if row.get("off", 3.4) > 1.0 else PackedVector3Array():
				_fenced[Vector2i((Vector2(p.x, p.z) / 4.0).floor())] = true
		if long < (row.to - row.from) * 0.4:
			_miss(row.edge, row.from, "%.0f m of %.0f found free ground" % [long, row.to - row.from], true)
	elif row.has("lamp"):
		var spots := spots_of(row)
		var none := 0
		for u in spots:
			var fits := func(place: Transform3D) -> bool:
				return lamp_fits(place) and not _has_lamp(place, row.get("every", 20.0) * 0.6)
			var place := _find(way, u, side, row, fits, 7.0)
			none += int(place == Transform3D.IDENTITY and not _has_lamp(_place(way, u, side, row.get("off", 1.6), 0.0), 25.0))
			_lamp(place, row)
		if none * 2 > spots.size():
			_miss(row.lamp, spots[0], "%d of %d found no free ground" % [none, spots.size()], row.has("every"))
	elif row.has("cars"):
		if row.cars == 0: # nobody parks here, whatever the rules think
			for u in range(int(row.from), int(row.to) + 1, 4):
				var d := _edge(way, u, side)
				if d < INF:
					_clear.append([way.beside(u, (d + 1.1) * side), 3.2])
		elif park(way, side, row) == 0 and row.cars > 0.2:
			_miss("parked cars", row.from, "none found free ground", true)
	elif row.has("trees"):
		for u in spots_of(row):
			var place := _place(way, u, side, row.get("off", 1.6), row.get("off", 1.6) + 0.5)
			if place != Transform3D.IDENTITY:
				var luck := absf(sin(u * 12.9898 + side * 4.1))
				trees.append([Vector2(place.origin.x, place.origin.z) + Vector2(sin(u), cos(u * 1.7)) * 0.9, float(row.trees) * lerpf(0.75, 1.25, luck), "trees at %.0f m of %s" % [spots_of(row)[0], _street]])
	elif row.has("forest"):
		_grove(way, side, row)
	elif row.has("put"):
		var told := row
		if row.has("with"): # options that have the name of something the row says itself: the `face` of a sign
			told = row.merged(row.with, true)
		if told.has("pick"): # numbers in JSON are never whole
			told = told.merged({"pick": int(told.pick)}, true)
		for u in spots_of(row):
			_blame = ""
			if row.put in ["zebra_pair", "gantry"]:
				_span(way, u, row)
				continue
			var fits := func(place: Transform3D) -> bool: return stands_free(row.put, _turned(place, side, row), told)
			var place := _find(way, u, side, row, fits, 40.0 if row.put == "billboard" else 14.0)
			if place == Transform3D.IDENTITY:
				_miss(row.put, u, "no free ground near %s" % way.at(u).round())
				continue
			if row.put in ["bus_stop", "wood_stop"]:
				claim("bus_stop", Vector2(place.origin.x, place.origin.z), 0.0)
			if row.put == "gate_leaves":
				_openings.append([Vector2(place.origin.x, place.origin.z), 3.0])
			put(row.put, _turned(place, side, row), told)
	elif row.has("mark"):
		for u in spots_of(row):
			var fits := func(place: Transform3D) -> bool:
				return KitLandmarks.FEET.get(row.mark, []).all(func(foot: Array) -> bool:
					var ring := Taken.patch(_turned(place, side, row), foot[0])
					return Taken.on_road(plan, ring) < -0.5 and town.taken.in_the_way("prop", ring, 0.0, foot[1]) == null)
			var place := _find(way, u, side, row, fits, 40.0)
			if place == Transform3D.IDENTITY:
				_miss(row.mark, u, "no free ground near %s" % way.at(u).round())
			else:
				marks.put(row.mark, _turned(place, side, row), row)


## A single thing, whichever kit has it.
func put(what: String, place: Transform3D, options := {}) -> void:
	var by := _kit_of(what)
	(by if by else props).put(what, place, options)


## A belt of forest along one side: `forest` is what grows in it, `off` where it begins, from the edge of the road.
func _grove(way: Track, side: float, row: Dictionary) -> void:
	var line := PackedVector2Array()
	var u: float = row.from
	while u < row.to + GROVE:
		var v := minf(u, row.to)
		line.append(way.beside(v, plan.kind_at(way.at(v), way.level(v)).half * side))
		u += GROVE
	groves.append(row.merged({"line": line, "side": side, "from": row.get("off", 3.5), "mix": row.forest}, true))


## What the list says about the houses: number of the outline -> row.
func looks_of(rings: Array[PackedVector2Array]) -> Dictionary:
	var found := {}
	_street = "the list `far`"
	for row: Dictionary in plan.map.data.get("far", []):
		if row.has("mark_on"):
			_tell(found, rings, GameMap.spot(row.at), row, GameMap.spot(row.get("front", [0, 0])))
	for street: Dictionary in plan.map.data.get("dress", []):
		var way := way_of(plan, street)
		_street = street.name
		for row: Dictionary in street.rows:
			if row.has("house") or row.has("mark_on"):
				var side := _side(row)
				var d := _edge(way, row.at, side)
				if d == INF:
					d = plan.kind_at(way.at(row.at)).half
				_tell(found, rings, way.beside(row.at, (d + row.off + 2.0) * side), row, Track.right_of(way.heading(row.at)) * -side)
	_street = "the yard"
	for row: Dictionary in Spots.houses(plan):
		_tell(found, rings, GameMap.spot(row.at), row, GameMap.spot(row.get("front", [0, 1])))
	return found


func _tell(found: Dictionary, rings: Array[PackedVector2Array], at: Vector2, row: Dictionary, front: Vector2) -> void:
	var best := 14.0
	var which := -1
	for i in rings.size():
		if rings[i].size() < 3 or rings[i][0].distance_to(at) > 220.0:
			continue
		var away := 0.0 if Geometry2D.is_point_in_polygon(at, rings[i]) else INF
		for k in rings[i].size():
			away = minf(away, at.distance_to(Geometry2D.get_closest_point_to_segment(at, rings[i][k], rings[i][(k + 1) % rings[i].size()])))
		if away < best:
			best = away
			which = i
	if which < 0:
		town.taken.left_out.append("%s at %s m of %s (no outline within 14 m of %s)" % [row.get("house", row.get("mark_on")), row.at, _street, at.round()])
		return
	var told: Variant = row.get("house", row.get("mark_on"))
	if found.has(which):
		var taken := "%s at %s m of %s (that house is told already at %s: %s)" % [told, row.at, _street, found[which].at, found[which].told]
		if found[which].has("mark_on") and not row.has("mark_on"): # a landmark is never painted over
			town.taken.thin.append(taken)
			return
		if not row.at is Array and str(found[which].told) != str(told): # the list of a yard is the exact one and may outrank a street's
			town.taken.left_out.append(taken)
	row = row.duplicate(true)
	row.front = front
	row.told = told
	for paint: String in ["paint", "paint2", "balconies"]:
		if row.get("house", {}).get(paint) is Array:
			row.house[paint] = Color(row.house[paint][0], row.house[paint][1], row.house[paint][2])
	if row.get("house", {}).get("finish") is String:
		row.house.finish = {"brick": KitHouses.BRICK, "plaster": KitHouses.PLASTER, "panel": KitHouses.PANEL}[row.house.finish]
	found[which] = row


# --- What is there already ----------------------------------------------------------

## Is the nearest thing of this sort farther away than `apart`? If so, this place is taken by a new one.
func claim(what: String, at: Vector2, apart: float) -> bool:
	for other: Vector2 in _claimed.get_or_add(what, []):
		if other.distance_squared_to(at) < apart * apart:
			return false
	_claimed[what].append(at)
	return true


func is_fenced(at: Vector2) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if _fenced.has(Vector2i((at / 4.0).floor()) + Vector2i(x, y)):
				return true
	return false


# --- Where ------------------------------------------------------------------------

## Metres from the line of the way to the edge of the road on one side, or INF at a side street.
## With `room` it is the first edge that has this much ground behind it: the strip between the
## halves of a wide road has not, so what needs more goes to the far side.
func _edge(way: Track, u: float, side: float, room := 0.0, most := 0.0) -> float:
	var level := way.level(u)
	var foot := way.at(u)
	var out := Track.right_of(way.heading(u)) * side
	var half := plan.kind_at(foot, level).half
	var d := 0.0
	most = maxf(most, half + REACH + 0.5)
	while d < most:
		if plan.edge(foot + out * d, level) > 0.0 and plan.edge(foot + out * (d + 0.8), level) > 0.4:
			var deep := 0.8
			while deep < room and plan.edge(foot + out * (d + deep), level) > 0.0:
				deep += 0.4
			if deep >= room:
				return d
			d += deep
			most = 46.0
		d += 0.25
	return INF


## Lines along one side of the way, cut wherever another road comes in or something stands. The road lies to their left.
func _paths(way: Track, side: float, from: float, to: float, off: float, solid := true) -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = [PackedVector3Array()]
	var before := INF
	var last := Vector2.ZERO
	var u := from
	while u <= to + 0.01:
		var d := _edge(way, u, side, off + 0.3 if off > 1.0 else 0.0)
		var p := way.beside(u, (d + off) * side) if d < INF else Vector2.ZERO
		# A jump means that the road has changed its width: go there at once.
		if d < INF and before < INF and absf(d - before) > 1.2:
			p = way.beside(u, (before + (d - before) * 0.5 + off) * side)
		var shut := d == INF or plan.edge(p, way.level(u)) < minf(off, 1.0) - 0.5 or absf(d - before) > 9.0 and before < INF
		shut = shut or _openings.any(func(gap: Array) -> bool: return p.distance_to(gap[0]) < gap[1])
		if not shut and solid:
			var from_here := last if before < INF else p - way.heading(u) * 0.2
			var strip := Taken.strip(from_here, p, 0.14)
			var other := town.taken.in_the_way("wall", strip, 0.0, 2.0, -1, way.level(u))
			shut = other or Taken.on_road(plan, strip, way.level(u)) > 0.1
			if other and not _blame:
				_blame = "%s (%s)" % [other.what, other.name]
		if shut:
			if found[-1].size() > 0:
				found.append(PackedVector3Array())
			before = INF
		else:
			found[-1].append(Vector3(p.x, plan.height(p, way.level(u)) + (GROUND if off > 2.4 else 0.0), p.y))
			before = d
			last = p
		u += 2.0
	for path in found:
		if side < 0.0:
			path.reverse()
	return found.filter(func(path: PackedVector3Array) -> bool: return path.size() > 1)


## Where along the way a row wants its things: at `at`, or every so many metres from `from` to `to`.
static func spots_of(row: Dictionary) -> Array[float]:
	var spots: Array[float] = []
	if row.has("at"):
		spots.assign(row.at if row.at is Array else [row.at])
	else:
		var u: float = row.from
		while u <= row.to:
			spots.append(u)
			u += row.every
	return spots


## `off` metres from the edge of the road. It looks along the way on the right side and against
## it on the left one. IDENTITY where there is no edge.
func _place(way: Track, u: float, side: float, off: float, room: float) -> Transform3D:
	var d := _edge(way, u, side, room)
	if d == INF or plan.sheltered(way.at(u), way.level(u)):
		return Transform3D.IDENTITY
	var p := way.beside(u, (d + off) * side)
	var f := way.heading(u) * side
	return Transform3D(Basis.looking_at(Vector3(f.x, 0, f.y)), Vector3(p.x, plan.height(p, way.level(u)) + (GROUND if off > 2.4 else 0.0), p.y))


## The free place nearest to where a row wants something, up to `most` metres along the way
## and a little farther from the road; IDENTITY if there is none.
func _find(way: Track, u: float, side: float, row: Dictionary, fits: Callable, most: float) -> Transform3D:
	var off: float = row.get("off", 1.6)
	var step := 0.0
	while step <= most:
		for v: float in ([u] if step == 0.0 else [u + step, u - step]):
			if v < 0.0 or v > way.length:
				continue
			for more: float in [0.0, 0.4, 0.9, 1.6]:
				var place := _place(way, v, side, off + more, minf(off + more + 0.4, 6.0))
				if place != Transform3D.IDENTITY and fits.call(place):
					return place
		step += 1.0 if step < 6.0 else 2.0
	return Transform3D.IDENTITY


## Is all the ground free that a thing would cover, and does it keep off the roads?
func stands_free(what: String, place: Transform3D, options := {}) -> bool:
	var kind := KitProps.kind_of(what)
	var parts: Array
	var by := _kit_of(what)
	if by:
		var size: Vector3 = by.ground(what, options)
		var house := what in BUILDINGS or what in HAUNTS.slice(0, 3)
		kind = "house" if house else "prop"
		parts = [[Rect2(-size.x * 0.5, -size.y if house else -size.y * 0.5, size.x, size.y), 0.0, size.z]]
		if FEET.has(what):
			parts = [[FEET[what], 0.0, 1.6]]
	else:
		parts = props.outlines(what, KitProps.picked(what, place, options))
	for part: Array in parts:
		var ring := Taken.patch(place, part[0])
		var deep := Taken.on_road(plan, ring) if part[1] < Taken.CLEAR else -INF
		var other := town.taken.in_the_way(kind, ring, part[1], part[2])
		if deep > (0.5 if kind == "snow" else -0.12) or other:
			if not _blame:
				_blame = "%s (%s)" % [other.what, other.name] if other else "%.1f m into a road" % deep
			return false
	return true


## Things that stand on both sides of the road at once: a pair of signs, a bridge with boards.
func _span(way: Track, u: float, row: Dictionary) -> void:
	for away: float in [0.0, 1.5, -1.5, 3.0, -3.0, 5.0, -5.0, 8.0, -8.0, 12.0, -12.0]:
		var v := u + away
		var left := _edge(way, v, -1.0)
		var right := _edge(way, v, 1.0)
		if row.put == "gantry" and row.get("width", 0.0) > (left + right if left < INF and right < INF else 0.0) + 6.0:
			left = _edge(way, v, -1.0, 3.5, 40.0) # over the other half too
			right = _edge(way, v, 1.0, 0.0, 40.0)
		if left == INF or right == INF:
			continue
		var options := row.duplicate()
		options.width = snappedf(left + right + (0.0 if row.put == "zebra_pair" else 2.0 * row.get("beyond", 1.2)), 0.2)
		var p := way.beside(v, (right - left) * 0.5)
		var f := way.heading(v)
		var place := Transform3D(Basis.looking_at(Vector3(f.x, 0, f.y)), Vector3(p.x, plan.height(p, way.level(v)), p.y))
		if stands_free(row.put, place, options):
			put(row.put, place, options)
			if row.put == "zebra_pair":
				_clear.append([p, options.width * 0.5 + 2.8])
			return
	_miss(row.put, u, "no free ground on both sides of %s" % way.at(u).round())


## `face`: road, driver (whoever comes along on this way), away or along.
func _turned(place: Transform3D, side: float, row: Dictionary) -> Transform3D:
	var turn: float = {"road": -PI * 0.5, "away": PI * 0.5, "along": PI if side > 0.0 else 0.0, "driver": 0.0 if side > 0.0 else PI}.get(row.get("face", "road"), -PI * 0.5)
	return place * Transform3D(Basis(Vector3.UP, turn + deg_to_rad(row.get("turn", 0.0))), Vector3.ZERO)


# --- What -------------------------------------------------------------------------

func lamp_fits(place: Transform3D) -> bool:
	var ring := KitProps.foot(place, 0.05)
	return Taken.on_road(plan, ring) < -0.2 and town.taken.in_the_way("lamp", ring, 0.0, 9.0) == null


## Is there one already on this side of the road?
func _has_lamp(place: Transform3D, apart: float) -> bool:
	return _claimed.get("lamp", []).any(func(other: Vector2) -> bool:
		var to := place.affine_inverse() * Vector3(other.x, place.origin.y, other.y)
		return absf(to.z) < apart and absf(to.x) < 4.0)


func _lamp(place: Transform3D, row: Dictionary) -> void:
	if place == Transform3D.IDENTITY:
		return
	var dead: bool = absi(hash(place.origin.round())) % 100 < 100.0 * row.get("dead", 0.05)
	var led: bool = row.get("led", true)
	claim("lamp", Vector2(place.origin.x, place.origin.z), 0.0)
	for way in (2 if row.get("twin", false) else 1):
		stand_lamp(row.lamp, place * Transform3D(Basis(Vector3.UP, PI * way), Vector3.ZERO), led, dead, row.get("strength", 1.0))


## A lamp post whose arm reaches to the left of where `place` looks.
func stand_lamp(kind: String, place: Transform3D, led: bool, dead: bool, strength := 1.0) -> void:
	var colour: Color = Town.WHITE_LED if led else Town.SODIUM
	var bulb := props.lamp(kind, place, colour, dead)
	if not dead:
		town.add_lamp(bulb, colour)
		scenery._lamp_light(bulb - Vector3(0, 0.08, 0), -place.basis.z, colour, strength)


## A lamp that a rule wants here: it may move a little to find free ground.
func rule_lamp(kind: String, foot: Transform3D, led: bool, dead: bool) -> void:
	for along: float in [0.0, 1.5, -1.5, 3.0, -3.0, 5.0, -5.0]:
		var place := foot.translated_local(Vector3(0, 0, along))
		var p := Vector2(place.origin.x, place.origin.z)
		place.origin.y = plan.height(p)
		if lamp_fits(place) and absf(plan.edge(p) - plan.edge(Vector2(foot.origin.x, foot.origin.z))) < 0.8:
			if claim("lamp", p, 21.0):
				stand_lamp(kind, place, led, dead)
			return


## A row of parked cars, `cars` is the share of the places taken. `nose`: they stand across.
## `shy`: not where the list has put some. One that finds something in its way stands a little
## farther on, or not at all.
func park(way: Track, side: float, row: Dictionary, shy := false) -> int:
	var count := 0
	var dice := RandomNumberGenerator.new()
	dice.seed = row.seed
	var across: bool = row.get("nose", false)
	var kinds: Array = row.get("kinds", USUAL)
	var u: float = row.from
	while u < row.to:
		var step := dice.randf_range(2.6, 3.0) if across else dice.randf_range(5.3, 6.4)
		if dice.randf() < row.cars:
			var kind := KitEscort.instead_of(kinds[dice.randi() % kinds.size()], hash(Vector2(row.seed, u)))
			var against := dice.randf() < 0.12 # somebody parked against the traffic
			var askew := dice.randf_range(-0.04, 0.04)
			var look := {"seed": dice.randi(), "snow": clampf(dice.randf_range(-0.3, 1.2), 0.0, 1.0)}
			for along in 12:
				var v := u + along * 0.6
				if v > row.to:
					break
				var place := _bay(way, v, side, row, kind, across, shy)
				if place == Transform3D.IDENTITY and across: # no room for its nose
					place = _bay(way, v, side, {"off": 1.1}, kind, false, shy)
				if place != Transform3D.IDENTITY:
					town.fleet(kind).parked(kind, place * Transform3D(Basis(Vector3.UP, askew + (PI if against and not across else 0.0)), Vector3.ZERO), look)
					u = v
					count += 1
					break
		u += step
	return count


## A free place for one car, or IDENTITY.
func _bay(way: Track, u: float, side: float, row: Dictionary, kind: String, across: bool, shy: bool) -> Transform3D:
	var off: float = row.get("off", 2.7 if across else 1.1)
	var room := 0.0 if across else off + 0.95
	var d := _edge(way, u, side, room)
	if d == INF or _edge(way, u + 3.0, side, room) == INF or _edge(way, u - 3.0, side, room) == INF:
		return Transform3D.IDENTITY
	var p := way.beside(u, (d + off) * side)
	var f := way.heading(u)
	if across:
		f = Track.right_of(f) * side
	if (shy and absf(plan.edge(p) - 1.1) > 0.3) or absf(plan.height(p) - plan.height(way.beside(u, d * side))) > 0.35:
		return Transform3D.IDENTITY
	if _bays.any(func(bay: Vector2) -> bool: return bay.distance_to(p) < 13.0) or _clear.any(func(spot: Array) -> bool: return spot[0].distance_to(p) < spot[1]):
		return Transform3D.IDENTITY
	var place := Transform3D(Basis.looking_at(Vector3(f.x, 0, f.y)), Vector3(p.x, plan.height(p) + 0.04, p.y))
	var size := Town.about_car(kind)
	var ring := Taken.patch(place, Rect2(-size.width * 0.5, -size.length * 0.5, size.width, size.length).grow_individual(0.12, 0.22, 0.12, 0.22))
	if Taken.on_road(plan, ring) > 0.4 or town.taken.in_the_way("car", ring, 0.0, size.height):
		return Transform3D.IDENTITY
	return place
