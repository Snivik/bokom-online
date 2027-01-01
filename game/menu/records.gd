class_name Records
extends RefCounted
## Your best results, kept on this computer.

var path := "user://records.cfg"
var _file := ConfigFile.new()


func _init(at := "user://records.cfg") -> void:
	path = at
	_file.load(path)


## The first map's names are short, because its records are older than the others.
static func key(map: String, event: String) -> String:
	return event if map == GameMap.DEFAULT else "%s/%s" % [map, event]


func remember(what: String, value: Variant) -> void:
	_file.set_value("last", what, value)
	_file.save(path)


func remembered(what: String, otherwise: Variant) -> Variant:
	return _file.get_value("last", what, otherwise)


func best(what: String) -> float:
	return _file.get_value("best", what, NAN)


## A time that was kept under another name counts under this one as well. The old one stays where it is.
func adopt(was: String, now: String) -> void:
	if not is_nan(best(was)):
		beat(now, best(was), true)


## Remember a result if it beats the old one. Returns true if it does.
func beat(what: String, value: float, lower_wins: bool) -> bool:
	var old := best(what)
	if not is_nan(old) and (value >= old if lower_wins else value <= old):
		return false
	_file.set_value("best", what, value)
	_file.save(path)
	return true
