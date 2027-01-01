class_name GameMap
extends RefCounted
## A map as it is stored: maps/<id>/map.json, and one file per event beside it.
## docs/map-format.md explains the files. Maps in the player's own folder work
## too (user://maps), so friends can swap them. They are only data, never code.

const PLACES := ["res://maps", "user://maps"]
const DEFAULT := "estate"
const FORMAT := 1
const MORE := 0.4 # of the usual traffic comes on top on big roads

var id: String
var folder: String
var data: Dictionary
var events: Array[Dictionary] = [] # in the order of the menu; `id` is the file's name
var meets: Array[Dictionary] = [] # where lads gather races at the roadside, see Meet


## The ids of all maps there are.
static func ids() -> PackedStringArray:
	var found := PackedStringArray()
	for place: String in PLACES:
		for folder in DirAccess.get_directories_at(place) if DirAccess.dir_exists_absolute(place) else PackedStringArray():
			if not folder in found and FileAccess.file_exists("%s/%s/map.json" % [place, folder]):
				found.append(folder)
	return found


## Null if there is no such map, or it is broken.
static func open(which: String) -> GameMap:
	if which != which.get_file():
		return null
	for place: String in PLACES:
		var at := "%s/%s" % [place, which]
		var made := GameMap.new()
		made.data = read(at + "/map.json")
		if made.data and int(made.data.get("format", 0)) == FORMAT and (made.data.get("roads") is Array or made.data.get("streets") is String):
			made.id = which
			made.folder = at
			for part: String in ["streets", "scenery", "dressing", "paint", "places", "heights"]: # big ones have files of their own
				if made.data.get(part) is String:
					made.data.merge(read(at.path_join(str(made.data[part]).get_file())))
			made.read_events()
			for one: Variant in read(at + "/meets.json").get("meets", []):
				if one is Dictionary and one.get("stops") is Array and one.get("at") is Array:
					made.meets.append(one)
			return made
	return null


## What the world map has to know of a map: its map.json without the big files beside it, `meets`, and the small picture
## in overview.json. Quick to read. Empty if there is no such map.
static func about(which: String) -> Dictionary:
	for place: String in PLACES:
		var at := "%s/%s" % [place, which.get_file()]
		var found := read(at + "/map.json")
		if found.get("format", 0) == FORMAT and found.get("start") is Dictionary:
			found.meets = read(at + "/meets.json").get("meets", [])
			found.overview = read(at + "/overview.json")
			return found
	return {}


## Events that come with the map, then those the player has made for it.
func read_events() -> void:
	events.clear()
	for place: String in ([folder + "/events", "user://events/" + id]):
		if not DirAccess.dir_exists_absolute(place):
			continue
		for file in DirAccess.get_files_at(place):
			if file.get_extension() == "json":
				var event := read(place.path_join(file))
				if event.get("type") is String:
					event.id = file.get_basename()
					event.own = place.begins_with("user://")
					events.append(event)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("order", 99)) < float(b.get("order", 99)))


func event(which: String) -> Dictionary:
	for one in events:
		if str(one.id) == which:
			return one
	return {}


## How far one sees, in metres: there the haze has swallowed everything.
func view() -> float:
	return data.get("view", 380.0)


## How many cars of the traffic one has around. The owner wants it full: dodging them is what makes it hard.
func busy() -> int:
	return data.get("busy", maxi(9, data.get("traffic", []).size()))


## And how many more where one drives on a big road: there one has to weave.
func busy_highways() -> int:
	return data.get("busy_highways", roundi(busy() * MORE))


## Two lanes or more in a direction, or one of those the map calls so.
func is_highway(road: TownPlan.Road) -> bool:
	return road.kind.lanes.size() > (2 if road.kind.one_way else 1) or road.name in data.get("highways", [])


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var found: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return found if found is Dictionary else {}


static func spot(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


## [x, z, x, z, ...] as points.
static func line(flat: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		points.append(Vector2(flat[i], flat[i + 1]))
	return points
