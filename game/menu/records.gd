class_name Records
extends RefCounted
## Your best results, kept on this computer.

var path := "user://records.cfg"
var _file := ConfigFile.new()


func _init(at := "user://records.cfg") -> void:
	path = at
	_file.load(path)


func best(what: String) -> float:
	return _file.get_value("best", what, NAN)


## Remember a result if it beats the old one. Returns true if it does.
func beat(what: String, value: float, lower_wins: bool) -> bool:
	var old := best(what)
	if not is_nan(old) and (value >= old if lower_wins else value <= old):
		return false
	_file.set_value("best", what, value)
	_file.save(path)
	return true
