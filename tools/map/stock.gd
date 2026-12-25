extends SceneTree
## Names everything a map can be built from, so that a list of what is missing starts from what
## is there. Pictures of it: tools/pictures.sh kits
##   godot --headless --path game -s "$PWD/tools/map/stock.gd"


func _init() -> void:
	var town := Town.new(TownPlan.of(GameMap.DEFAULT))
	var props := KitProps.new(town)
	var sizes := PackedStringArray()
	var kinds: Array = props._kinds.keys()
	kinds.sort()
	for kind: String in kinds:
		var all := Rect2()
		var tall := 0.0
		for part: Array in props.outlines(kind):
			all = part[0] if all.size == Vector2.ZERO else all.merge(part[0])
			tall = maxf(tall, part[2])
		sizes.append("%s %.1fx%.1f, %.1f high" % [kind, all.size.x, all.size.y, tall])
	_tell("things (put)", sizes, "\n  ")
	_tell("faces of a sign (put: sign, with: {face: ...}, more plates below it: more)", KitSigns.FACES)
	_tell("lamps", KitProps.LAMPS)
	_tell("fences and walls (edge)", KitEdges.KINDS.keys())
	_tell("houses (house: kind)", KitHouses.KINDS.keys() + ["frame"])
	_tell("landmarks (mark)", KitLandmarks.KINDS)
	_tell("vehicles (cars: kinds, traffic)", KitVehicles.SIZES.keys())
	_tell("cars with a model of their own", CarKit.KINDS.keys())
	_tell("road kinds", RoadKind.STANDARD.keys().map(func(kind: String) -> String: return "%s %.1f m, %d lanes" % [kind, RoadKind.STANDARD[kind].half * 2.0, RoadKind.STANDARD[kind].lanes.size() * (1 if RoadKind.STANDARD[kind].get("one_way", false) else 2)]), "\n  ")
	town.free()
	quit()


func _tell(what: String, names: Array, between := ", ") -> void:
	print("\n%s: %d\n  %s" % [what, names.size(), between.join(PackedStringArray(names))])
