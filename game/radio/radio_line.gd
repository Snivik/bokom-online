class_name RadioLine
extends RefCounted
## One radio station on a thread of its own: fetches, takes the titles out, decodes, and keeps the
## sound card supplied, whatever the rest of the program is doing. When the line breaks it plays what
## it has, fades out, tries again and fades in. Used by WebRadio, which owns the players.
##
## While a station changes two of these run at once. That is why every value on the thread says what it is
## before anybody calculates with it: memory/godot-threads.md.

enum { CALLING, PLAYING, WAITING, LOST }

const AT_FIRST := 1.5 # seconds of music in hand before it starts
const AT_MOST := 12.0 # so many after a few breaks: a poor line gets more
const HOARD := 60.0 # and no more than this is ever fetched ahead
const AHEAD := 1.0 # seconds handed to the sound card early
const PIECE := 0.25 # seconds decoded at a time
const FADE := 0.04
const PAUSES := [0.3, 1.0, 2.0, 4.0, 8.0, 15.0] # before each new try, once it has played
const RUBBISH := 200_000 # bytes without any MP3 in them
const MUSIC := ["audio/mpeg", "audio/mp3", "audio/x-mpeg", "audio/mpeg3", "application/octet-stream", ""]
const LISTS := ["audio/x-mpegurl", "audio/mpegurl", "audio/x-scpls", "audio/scpls", "application/pls+xml"]
const LIST_MOST := 8192 # bytes

# Written by the thread, read by others.
var state := CALLING
var wanted_rate := 0 # give() it a player with this rate
var breaks := 0 # how often the music ran out

var _thread := Thread.new()
var _over := false
var _ways: PackedStringArray
var _http := HttpStream.new()
var _pieces := Mp3Pieces.new()
var _titles := [] # [second of the music, title]: they arrive long before they are heard
var _door := Mutex.new() # for the next five, which both sides use
var _title := ""
var _problem := ""
var _card: AudioStreamGeneratorPlayback
var _card_rate := 0
var _card_holds := 0 # samples it has room for
var _enough := AT_FIRST
var _playing := false
var _quiet_at := 0 # when a player with another rate has nothing left
var _held := PackedVector2Array() # the last bit is kept back, so that it can be faded out


func call_station(addresses: PackedStringArray, security: TLSOptions = null) -> void:
	_ways = addresses
	_http.security = security
	_http.ask["Icy-MetaData"] = "1"
	_thread.start(_run)


func hang_up() -> void:
	_over = true


func has_ended() -> bool:
	return not _thread.is_alive()


## Wait for the thread. It takes a few milliseconds after hang_up().
func close() -> void:
	_over = true
	if _thread.is_started():
		_thread.wait_to_finish()


func title() -> String:
	_door.lock()
	var now := _title
	_door.unlock()
	return now


## Why the last try failed.
func problem() -> String:
	_door.lock()
	var now := _problem
	_door.unlock()
	return now


## The way to the sound card, for the rate it wanted.
func give(card: AudioStreamGeneratorPlayback, rate: int) -> void:
	_door.lock()
	_card = card
	_card_rate = rate
	_card_holds = card.get_frames_available()
	_door.unlock()


# --- On the thread --------------------------------------------------------------------

func _say(new_title: String, new_problem: String) -> void:
	_door.lock()
	_title = new_title
	_problem = new_problem
	_door.unlock()


func _run() -> void:
	var failed := 0
	while not _over:
		var before := _pieces.taken
		_listen(_ways[posmod(failed, _ways.size())])
		if _pieces.taken > before + 20.0:
			failed = 0
		failed += 1
		if failed > PAUSES.size() or (_pieces.taken == 0.0 and failed >= _ways.size()):
			break
		_pieces.cut()
		_play_for(PAUSES[failed - 1] if _pieces.taken > 0.0 else 0.0)
	while not _over and _playing: # to the last note
		_play_for(0.05)
	_http.close()
	state = LOST


func _listen(address: String) -> void:
	var titles := IcyTitles.new()
	var begun := false
	var problem := ""
	var list_was_followed := false
	var list := PackedByteArray() # some addresses lead to a small file with the real one
	_http.open(address)
	while not _over:
		if _pieces.waiting() > HOARD:
			_play_for(0.1)
			continue
		var bytes := _http.poll()
		if not begun and (bytes or _http.state == HttpStream.READING):
			problem = _objection()
			if problem:
				break
			begun = true
			titles.start(_http.headers.get("icy-metaint", ""))
		if begun and _is_list():
			list.append_array(bytes)
			if _http.state != HttpStream.READING or list.size() > LIST_MOST:
				address = "" if list_was_followed else address_in(list.get_string_from_ascii())
				list_was_followed = true
				begun = false
				_http.open(address)
		elif bytes:
			for at in range(0, bytes.size(), 2048): # in small steps, to know when a title begins
				var title_before := titles.title
				_pieces.feed(titles.feed(bytes.slice(at, at + 2048)))
				if titles.title != title_before:
					_titles.append([_pieces.fed, titles.title])
					if _titles.size() > 50:
						_titles.pop_front()
			if _pieces.skipped > RUBBISH:
				problem = "that is no MP3"
				break
		elif _http.state == HttpStream.ENDED or _http.state == HttpStream.FAILED:
			problem = _http.problem if _http.problem else "the station hung up"
			break
		_play_on()
		if bytes.is_empty():
			OS.delay_msec(8)
	_http.close()
	_say(title(), problem)


func _kind() -> String:
	return str(_http.headers.get("content-type", "")).get_slice(";", 0).strip_edges().to_lower()


func _is_list() -> bool:
	return _kind() in LISTS


func _objection() -> String:
	if _http.code != 200:
		return "the station says %d" % _http.code
	return "" if _kind() in MUSIC or _is_list() else "%s instead of MP3" % OldText.clean(_kind(), 40)


## The first address in a list of the kinds M3U and PLS.
static func address_in(list: String) -> String:
	for line in list.split("\n"):
		var at := line.find("http")
		if at == 0 or (at > 0 and line.strip_edges().to_lower().begins_with("file")):
			return line.substr(at).strip_edges()
	return ""


func _play_for(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not _over:
		_play_on()
		if Time.get_ticks_msec() >= until:
			return
		OS.delay_msec(8)


## Keep the sound card supplied.
func _play_on() -> void:
	var rate := _pieces.rate
	_door.lock()
	var card := _card if _card_rate == rate else null
	_door.unlock()
	if not _playing:
		if _pieces.waiting() < _enough or Time.get_ticks_msec() < _quiet_at:
			return
		wanted_rate = rate
		if not is_instance_valid(card):
			return
		_playing = true
		state = PLAYING
	var ahead := float(_card_holds - card.get_frames_available()) / rate
	while ahead < AHEAD and _pieces.waiting() > 0.0 and _pieces.rate == rate:
		var sound := _pieces.take(PIECE)
		if _pieces.anew:
			_let_go(card, rate)
			_fade_in(sound, rate)
		_held.append_array(sound)
		var ready := maxi(_held.size() - int(FADE * rate), 0)
		card.push_buffer(_held.slice(0, ready))
		_held = _held.slice(ready)
		ahead += float(sound.size()) / rate
	if _pieces.rate != rate: # a player can do one rate only, so the next one waits for the end of this
		_let_go(card, rate)
		_playing = false
		_quiet_at = Time.get_ticks_msec() + int(ahead * 1000.0)
	elif ahead < 0.15:
		_let_go(card, rate)
		_playing = false
		state = WAITING
		breaks += 1
		_enough = minf(_enough * 2.0, AT_MOST)
	while _titles and float(_titles[0][0]) <= _pieces.taken - ahead:
		_say(_titles.pop_front()[1], "")


## Nothing follows on what was kept back, so it fades out.
func _let_go(card: AudioStreamGeneratorPlayback, rate: int) -> void:
	for i in _held.size():
		_held[i] *= 1.0 - float(i) / _held.size()
	card.push_buffer(_held)
	_held.clear()


func _fade_in(sound: PackedVector2Array, rate: int) -> void:
	var count := mini(int(FADE * rate), sound.size())
	for i in count:
		sound[i] *= float(i) / count
