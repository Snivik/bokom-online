class_name WebRadio
extends Node
## Plays internet radio stations: MP3 over HTTP or HTTPS, with the titles they send. The music
## comes from a thread, so it plays on while the rest of the program is busy.
##
##   var radio := WebRadio.new()
##   add_child(radio)
##   radio.play(["https://one.example/stream.mp3", "http://two.example/the_same"])
##
## Several addresses are the same station on different servers; they are tried in turn.

signal began # the first sound of a station
signal titled(words: String)
signal lost(problem: String) # it gave up on the station

const ROOM := 2.0 # seconds the player can hold

var bus := &"Master"
var security: TLSOptions # for servers with a certificate of their own

var _line: RadioLine
var _leaving: Array[RadioLine] = []
var _player: AudioStreamPlayer
var _rate := 0
var _began := false
var _title := ""


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func play(addresses: PackedStringArray) -> void:
	stop()
	if addresses.is_empty():
		return
	_line = RadioLine.new()
	_line.call_station(addresses, security)


func stop() -> void:
	if _line:
		_line.hang_up()
		_leaving.append(_line)
		_line = null
	_put_away()
	_began = false
	_title = ""


## A station is wanted, whether it can be heard already or not.
func is_on() -> bool:
	return _line != null


## Music is coming out right now.
func is_heard() -> bool:
	return _line != null and _line.state == RadioLine.PLAYING


## Music has come out since play().
func has_begun() -> bool:
	return _began


func title() -> String:
	return _title


func _process(_delta: float) -> void:
	for line in _leaving.duplicate():
		if line.has_ended():
			line.close()
			_leaving.erase(line)
	if not _line:
		return
	if _line.wanted_rate != _rate:
		_get_player(_line.wanted_rate)
	if not _began and _line.state == RadioLine.PLAYING:
		_began = true
		began.emit()
	if _line and _line.title() != _title:
		_title = _line.title()
		titled.emit(_title)
	if _line and _line.state == RadioLine.LOST:
		var why := _line.problem()
		stop()
		lost.emit(why)


func _get_player(rate: int) -> void:
	_put_away()
	_rate = rate
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = rate
	stream.buffer_length = ROOM
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.bus = bus
	add_child(_player)
	_player.play()
	_line.give(_player.get_stream_playback(), rate)


## Quickly quieter instead of off, which would click.
func _put_away() -> void:
	_rate = 0
	if not _player:
		return
	var old := _player
	_player = null
	if not is_inside_tree():
		old.queue_free()
		return
	var fade := create_tween()
	fade.tween_property(old, "volume_linear", 0.0, 0.15)
	fade.tween_callback(old.queue_free)


func _exit_tree() -> void:
	stop()
	for line in _leaving:
		line.close()
	_leaving.clear()
