class_name Spots
extends RefCounted
## What stands at an exact place. A street is told in metres along it (Dresser), but a yard
## that somebody knows by heart is a list of spots: this car, that lamp, those doors.
## maps/<id>/<`places` of map.json> holds the list; docs/starting-in-a-yard.md explains its rows.

const GROUND := Dresser.GROUND

var dresser: Dresser
var plan: TownPlan


## The rows about houses, for Dresser.looks_of: `house` tells how the one at `at` looks.
static func houses(plan_: TownPlan) -> Array:
	return plan_.map.data.get("spots", []).filter(func(row: Dictionary) -> bool: return row.has("house"))


func _init(on: Dresser) -> void:
	dresser = on
	plan = on.plan


func dress() -> void:
	if not dresser.claim("spots", Vector2.ZERO, 1.0): # a town may be dressed in several turns, this once
		return
	var number := 0
	for row: Dictionary in plan.map.data.get("spots", []):
		number += 1
		if row.has("edge"):
			_edge(row)
		elif row.has("cars"):
			_cars(row, number)
		else:
			for at: Vector2 in _places(row):
				_one(row, at, number)
				number += 1


## `at` is one place, `all` several, and `from`, `to`, `every` a row of them.
func _places(row: Dictionary) -> Array:
	if row.has("all"):
		return row.all.map(GameMap.spot)
	if not row.has("from"):
		return [GameMap.spot(row.at)] if row.has("at") else []
	var from := GameMap.spot(row.from)
	var to := GameMap.spot(row.to)
	var count := maxi(1, roundi(from.distance_to(to) / float(row.every)))
	return range(count).map(func(k: int) -> Vector2: return from.lerp(to, (k + 0.5) / count))


## A place whose front (+Z) looks along `front`, [x, z] on the map.
func _stand(row: Dictionary, at: Vector2) -> Transform3D:
	var front := GameMap.spot(row.get("front", [0, 1])).normalized()
	return Transform3D(Basis.looking_at(Vector3(-front.x, 0, -front.y)), Vector3(at.x, plan.height(at) + float(row.get("up", GROUND)), at.y))


func _one(row: Dictionary, at: Vector2, number: int) -> void:
	if row.has("put"):
		var told := row.get("with", {}) as Dictionary
		if row.get("vary", false): # each of a row a little different
			told = told.merged({"pick": number % 4})
		elif told.has("pick"): # numbers in JSON are never whole
			told = told.merged({"pick": int(told.pick)}, true)
		dresser.props.put(row.put, _stand(row, at), told)
	elif row.has("lamp"): # its arm reaches along `front`
		dresser.claim("lamp", at, 0.0)
		dresser.stand_lamp(row.lamp, _stand(row, at) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), row.get("led", false), false, row.get("strength", 1.0))
	elif row.has("car"):
		_car(row.car, at, GameMap.spot(row.front).normalized(), row, number)
	elif row.has("tree"):
		dresser.trees.append([at, float(row.tree), "tree at %s in the yard" % at])
	elif row.has("light"):
		dresser.town.omni(Vector3(at.x, plan.height(at) + float(row.high), at.y), Color(row.light[0], row.light[1], row.light[2]), row.strength, row.reach)
	elif row.has("trim"):
		for ring: PackedVector2Array in dresser.scenery.taken.get(Vector2i((at / 32.0).floor()), []):
			if Geometry2D.is_point_in_polygon(at, ring):
				var base := INF
				for p in ring:
					base = minf(base, plan.height(p))
				{"round_tower": KitRoundTower.dress}[row.trim].call(dresser.town, ring, base)


## A row of parked cars between two places, all looking along `front`. `cars` is the share of places taken.
func _cars(row: Dictionary, number: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([number, row.from])
	for at: Vector2 in _places(row):
		var kinds: Array = row.get("kinds", Dresser.USUAL)
		var kind: String = kinds[dice.randi() % kinds.size()]
		var here := row.merged({"snow": clampf(dice.randf_range(-0.2, 1.1), 0.0, 1.0)})
		var turn := dice.randf_range(-0.035, 0.035)
		if dice.randf() < row.cars:
			_car(kind, at, GameMap.spot(row.front).normalized().rotated(turn), here, dice.randi())


func _car(kind: String, at: Vector2, f: Vector2, row: Dictionary, number: int) -> void:
	var size: Dictionary = Town.about_car(kind)
	# In a row they stand with their noses in line.
	if row.has("nose"):
		at = at - f * float(size.length) * 0.5
	dresser.claim("car", at, 0.0)
	plan.standing.get_or_add(Vector2i((at / Standing.CELL).floor()), []).append(Standing.new(at, f, Vector2(size.length, size.width) * 0.5))
	var how := {"seed": number, "snow": float(row.get("snow", 0.4))}
	if row.has("paint"):
		how.paint = Color(row.paint[0], row.paint[1], row.paint[2])
	dresser.town.fleet(kind).parked(kind, Transform3D(Basis.looking_at(Vector3(f.x, 0, f.y)), Vector3(at.x, plan.height(at) + 0.04, at.y)), how)


## `line` is the foot of a fence, [x, z, x, z, ...]; whoever looks at its front has the start on the right.
func _edge(row: Dictionary) -> void:
	var track := Track.even(GameMap.line(row.line), false, 1.0)
	var path := PackedVector3Array()
	for p in track.points:
		path.append(Vector3(p.x, plan.height(p) + float(row.get("up", GROUND)), p.y))
		dresser._fenced[Vector2i((p / 4.0).floor())] = true
	dresser.edges.run(row.edge, path, row)
