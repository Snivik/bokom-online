class_name MapLists
## Reads dress.json and yard.json for words that mean nothing. The game leaves such a row out, or builds
## something else, without a word: only this finds a misspelt one.

## The word that says what a row is, and what may stand behind it. An empty list: anything.
static func words(yard: bool) -> Dictionary:
	var all := {"edge": KitEdges.KINDS.keys() + KitFences.KINDS.keys(), "lamp": KitProps.LAMPS, "cars": [], "put": things(), "house": []}
	return all.merged({"car": StreetCars.STREET.keys() + Trucks.KINDS.keys() + LightLorries.KINDS.keys() + KitVehicles.SIZES.keys() + KitEscort.CARS.keys(), "tree": [], "light": [], "trim": ["round_tower"]} if yard else {"trees": [], "mark": KitLandmarks.KINDS, "mark_on": KitLandmarks.KINDS, "forest": []})


static func things() -> Array:
	return KitProps.new(Town.new(null))._kinds.keys() + FenceThings.SIZES.keys() + Dresser.BUILDINGS + Dresser.WORKS + Dresser.HAUNTS


static func faults(map: GameMap) -> Array[String]:
	var found: Array[String] = []
	var known := _options()
	var on_street := words(false)
	var in_yard := words(true)
	var hills: Dictionary = map.data.get("hills", {})
	if hills:
		var land := Vector2i(int(hills.wide), int(hills.tall)) * int(hills.cell)
		if land != Vector2i(GameMap.spot(map.data.size)):
			found.append("map.json says the map measures %s m, heights.json %s: the hills would be stretched" % [Vector2i(GameMap.spot(map.data.size)), land])
	for street: Dictionary in map.data.get("dress", []):
		if street.has("way") == street.has("line"):
			found.append("%s: it needs `way` or `line`" % street.get("name", street))
		for i in street.rows.size():
			_row(found, "%s, row %d" % [street.name, i + 1], street.rows[i], on_street, known)
	for i in map.data.get("spots", []).size():
		_row(found, "yard, row %d" % (i + 1), map.data.spots[i], in_yard, known)
	return found


static func _row(found: Array[String], where: String, row: Dictionary, mains: Dictionary, known: Dictionary) -> void:
	var what: Array = mains.keys().filter(func(word: String) -> bool: return row.has(word))
	# A petrol station may be told its look and stand for a house.
	if what.size() != 1:
		found.append("%s: it needs one of %s: %s" % [where, ", ".join(PackedStringArray(mains.keys())), row])
		return
	var main: String = what[0]
	if mains[main] and not row[main] in mains[main]:
		found.append("%s: no %s is called %s" % [where, main, row[main]])
	for word: String in row:
		if not known.has(word):
			found.append("%s: nothing reads `%s`" % [where, word])
	if row.get("face", "road") is String and mains.has("trees") and not row.get("face", "road") in ["road", "driver", "along", "away"]:
		found.append("%s: `face` is road, driver, along or away; the picture on a sign goes into `with`" % where)
	if main == "cars":
		for kind: String in row.get("kinds", []):
			if Town.about_car(kind).is_empty():
				found.append("%s: no car is called %s" % [where, kind])
	if main == "house":
		if row.house.has("kind") and not row.house.kind in KitHouses.KINDS.keys() + ["frame"]:
			found.append("%s: no house is called %s" % [where, row.house.kind])
		for word: String in row.house:
			if not known.has(word):
				found.append("%s: nothing reads `%s` of a house" % [where, word])
	var told: Dictionary = row.get("with", row)
	if row.get("put", "") == "sign" and told.get("face", "") is String:
		for face: String in [told.get("face", "")] + told.get("more", []):
			if not face in KitSigns.FACES and not (face.begins_with("speed_") and face.trim_prefix("speed_").is_valid_int()):
				found.append("%s: no sign has the face \"%s\"" % [where, face])
	if mains.has("trees") and not row.has("at") and not (row.has("from") and row.has("to") and (row.has("every") or main in ["edge", "cars", "forest"])):
		found.append("%s: it needs `at`, or `from` and `to`%s" % [where, "" if main in ["edge", "cars", "forest"] else " and `every`"])


## Every word that the code asks a row for. Read from the code itself, so that a new option is known at once.
static func _options() -> Dictionary:
	var known := {"about": true, "note": true}
	known.merge(KitForest.USUAL) # a belt of forest
	var asks := RegEx.create_from_string("(?:get|has)\\(\"(\\w+)\"|\\b(?:row|o|told|look|how|options)\\.(\\w+)\\b(?!\\()")
	var files := ["dresser.gd", "spots.gd", "real_city.gd"].map(func(file: String) -> String: return "res://town/" + file)
	for file in DirAccess.get_files_at("res://town/kit"):
		if file.ends_with(".gd"):
			files.append("res://town/kit/" + file)
	for file: String in files:
		for one in asks.search_all(FileAccess.get_file_as_string(file)):
			known[one.get_string(1) + one.get_string(2)] = true
	return known
