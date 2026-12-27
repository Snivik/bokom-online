class_name Stereo
extends Node
## The car's stereo. It plays internet radio, the music that comes with the game, or the player's
## own files. When no station answers it goes on with the music that is there, and comes back to the
## radio when that works again.
##
## It hangs on the root of the tree, not in the game's scene, so that the music goes on when
## another map is loaded. All of it stays on this computer: nothing about it goes to other players.

signal changed # something else plays, or it has another title

enum { RADIO, TAPE, OWN }

const WORDS := ["Internet radio", "Music that comes with the game", "My own music"]
const PLACES := ["РАДИО", "КАССЕТА", "МОЯ МУЗЫКА"]
const KINDS := ["mp3", "ogg", "wav"]
const FILES_MOST := 3000
const FILE_MOST := 200_000_000 # bytes
const LOUD := -14.0 # LUFS, before the player's own setting
const CAREFUL := -5.0 # dB for what has not been heard yet: most of it is loud

const PATIENCE := 9.0 # seconds to wait for a new station
const GAP := 5.0 # seconds of silence before a station that broke off is given up
const AGAIN := 40.0 # seconds between tries to reach the radio while something else plays
const FADE := 0.25

static var list := "res://music/stations.json"
static var tracks := "res://music/tracks/" # the music that comes with the game
static var mine := "user://music" # the player's own files, and a stations.json of their own if they like
static var file := "user://stereo.cfg"
static var keeps := false

var on := true
var source := RADIO
var station := 0 # that is tuned in, or tried
var stations: Array = [] # {name, at: [addresses], plays}

var web := WebRadio.new()
var level: EvenLevel

var _files := {TAPE: [], OWN: []} # {file, words}
var _order := [] # the files of what plays, shuffled
var _at := 0
var _instead := false # the radio is wanted but cannot be heard, so files play
var _player: AudioStreamPlayer
var _words := ""
var _tune: AudioStreamWAV
var _loading := -1 # task of the thread pool
var _wanted := "" # the file to play
var _opened := "" # the file that was loaded last, and what came of it
var _loaded: AudioStream
var _chosen := 0 # the station the player picked
var _gains := {} # what the level was for each station
var _silent := 0.0 # seconds without the radio that is wanted
var _wait := 0.0 # until the next try
var _failed := 0 # stations in a row


## The one stereo of this program.
static func of(tree: SceneTree) -> Stereo:
	var found := tree.root.get_node_or_null("Stereo") as Stereo
	if not found:
		found = Stereo.new()
		found.name = "Stereo"
		tree.root.add_child(found)
	return found


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	web.bus = Volumes.bus(Volumes.MUSIC)
	add_child(web)
	web.began.connect(_radio_began)
	web.titled.connect(func(_title: String) -> void: changed.emit())
	web.lost.connect(func(_problem: String) -> void: _next_station_after_failure())
	level = EvenLevel.new(web.bus, LOUD)
	stations = read_stations(list) + read_stations(mine + "/stations.json")
	_files[TAPE] = read_tracks(tracks)
	var saved := ConfigFile.new()
	if keeps and saved.load(file) == OK:
		var was: Variant = saved.get_value("stereo", "on", true)
		on = was if was is bool else true
		var what: Variant = saved.get_value("stereo", "source", RADIO)
		source = what if what is int and what >= RADIO and what <= OWN else RADIO
		var last := str(saved.get_value("stereo", "station", ""))
		_chosen = maxi(stations.find_custom(func(one: Dictionary) -> bool: return one.name == last), 0)
	_start()


# --- For the player --------------------------------------------------------------------

func switch(now_on: bool) -> void:
	on = now_on
	_save()
	_start()


func choose(what: int) -> void:
	source = posmod(what, WORDS.size())
	on = true
	_save()
	_start()


func tune_in(to: int) -> void:
	_chosen = posmod(to, maxi(stations.size(), 1))
	source = RADIO
	on = true
	_save()
	_start()


## The next station or track, or with -1 the one before.
func skip(by := 1) -> void:
	if not on:
		switch(true)
	elif source == RADIO and not _instead:
		tune_in(station + by)
	else:
		_play_file(_at + by)


# --- For the display ---------------------------------------------------------------------

## Where the music comes from, as short as a display wants it.
func place() -> String:
	if source == RADIO and not _instead:
		return stations[station].name if stations else PLACES[RADIO]
	return PLACES[_files_of()]


func number() -> String:
	if source == RADIO and not _instead:
		return "%d/%d" % [station + 1, stations.size()]
	return "" if _order.is_empty() else "%d/%d" % [_at + 1, _order.size()]


## Artist and title, or what else there is to say.
func title() -> String:
	if not on:
		return ""
	if source == RADIO and not _instead:
		if web.title():
			return web.title().replace(";", ", ")
		return str(stations[station].plays) if web.has_begun() else "Ищу волну…"
	return _words


func is_searching() -> bool:
	return on and source == RADIO and not _instead and not web.is_heard()


## Whether the radio is wanted, but there is none.
func has_no_signal() -> bool:
	return on and source == RADIO and _instead


# --- Every frame -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	level.tick()
	if _loading >= 0 and WorkerThreadPool.is_task_completed(_loading):
		WorkerThreadPool.wait_for_task_completion(_loading)
		_loading = -1
		_play_loaded()
	if not on or source != RADIO or stations.is_empty():
		return
	if web.is_heard():
		_silent = 0.0
		if level.is_sure():
			_gains[stations[station].name] = level.gain
		return
	if web.is_on():
		_silent += delta
		if _silent > (GAP if web.has_begun() else PATIENCE):
			web.stop()
			_next_station_after_failure()
	elif _instead:
		_wait -= delta
		if _wait <= 0.0:
			_wait = AGAIN
			_silent = 0.0
			web.play(stations[station].at)


func _exit_tree() -> void:
	level.leave()
	if _loading >= 0:
		WorkerThreadPool.wait_for_task_completion(_loading)


# --- Radio --------------------------------------------------------------------------------------

func _start() -> void:
	_failed = 0
	_silent = 0.0
	_instead = false
	station = _chosen
	web.stop()
	_stop_file()
	if on:
		if source == RADIO and stations:
			web.play(stations[station].at)
		else:
			_instead = source == RADIO
			_play_files()
	changed.emit()


func _radio_began() -> void:
	_failed = 0
	_instead = false
	_stop_file()
	level.start(_gains.get(stations[station].name, CAREFUL))
	changed.emit()


## Try the station after it. When each has failed, play what is here.
func _next_station_after_failure() -> void:
	_failed += 1
	_silent = 0.0
	station = (_chosen + _failed) % stations.size()
	if _instead: # one try at a time while something else plays
		return
	if _failed < stations.size():
		web.play(stations[station].at)
	else:
		_instead = true
		_wait = AGAIN
		_play_files()
	changed.emit()


# --- Files ---------------------------------------------------------------------------------------

## Which files play: the chosen ones, or if there are none, the others. When the radio is silent, the player's
## own come before those of the game.
func _files_of() -> int:
	if source == TAPE:
		return TAPE if _files[TAPE] or _files[OWN].is_empty() else OWN
	return OWN if _files[OWN] or (source == OWN and _files[TAPE].is_empty()) else TAPE


func _play_files() -> void:
	if source != TAPE or _files[TAPE].is_empty():
		_files[OWN] = read_folder(mine) # there may be new ones
	_order = _files[_files_of()].duplicate()
	_order.shuffle()
	_play_file(0)


func _play_file(which: int) -> void:
	_stop_file()
	_at = posmod(which, maxi(_order.size(), 1))
	_words = _order[_at].words if _order else "Ночной мотив" if source != OWN else "Папка пуста"
	_wanted = _order[_at].file if _order else ""
	if _loading < 0: # otherwise that comes when the one before is done
		_load()
	changed.emit()


func _load() -> void:
	_opened = _wanted
	_loading = WorkerThreadPool.add_task(func() -> void: _loaded = _open(_opened))


func _open(path: String) -> AudioStream:
	if path.is_empty():
		if not is_instance_valid(_tune):
			_tune = LastTune.make()
		return _tune
	return load(path) as AudioStream if path.begins_with("res://") else open_file(path)


func _play_loaded() -> void:
	if _opened != _wanted:
		_load()
		return
	if not on or web.is_heard() or (source == RADIO and not _instead):
		return
	if not _loaded or _loaded.get_length() <= 0.0: # not music after all
		if _order:
			_order.remove_at(_at)
			_play_file(_at)
		return
	level.start(_gains.get(_words, CAREFUL))
	_player = AudioStreamPlayer.new()
	_player.bus = web.bus
	_player.stream = _loaded
	_player.finished.connect(func() -> void: _play_file(_at + 1))
	add_child(_player)
	_player.play()


func _stop_file() -> void:
	if not _player:
		return
	if level.is_sure():
		_gains[_words] = level.gain
	var old := _player
	_player = null
	if not old.playing:
		old.queue_free()
		return
	var fade := create_tween()
	fade.tween_property(old, "volume_linear", 0.0, FADE)
	fade.tween_callback(old.queue_free)


static func open_file(path: String) -> AudioStream:
	var size := FileAccess.get_size(path)
	if size <= 0 or size > FILE_MOST:
		return null
	match path.get_extension().to_lower():
		"mp3":
			return AudioStreamMP3.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
	return null


# --- Lists -------------------------------------------------------------------------------------------

static func read_stations(path: String) -> Array:
	var found := []
	for one: Variant in _list_in(path, "stations"):
		var name := OldText.clean(str(one.get("name", "")), 40)
		var at: Variant = one.get("at", [])
		var addresses := PackedStringArray((at if at is Array else [at]).filter(func(address: Variant) -> bool: return address is String and not HttpStream.parts(address).is_empty()))
		if name and addresses:
			found.append({"name": name, "at": addresses, "plays": OldText.clean(str(one.get("plays", "")), 80)})
	return found


## The music that comes with the game: only what the list names, because the list also holds the credits.
static func read_tracks(folder: String) -> Array:
	var found := []
	for one: Variant in _list_in(folder + "tracks.json", "tracks"):
		var path := folder + str(one.get("file", "")).get_file()
		if ResourceLoader.exists(path):
			found.append({"file": path, "words": OldText.clean("%s - %s" % [one.get("artist", ""), one.get("title", "")])})
	return found


static func _list_in(path: String, what: String) -> Array:
	if not FileAccess.file_exists(path) or FileAccess.get_size(path) > 1_000_000:
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var list: Variant = data.get(what) if data is Dictionary else null
	return list.filter(func(one: Variant) -> bool: return one is Dictionary) if list is Array else []


## Every file of music in a folder and the folders in it. Their names say what they are.
static func read_folder(folder: String, deep := 3) -> Array:
	var found := []
	for name in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if name.get_extension().to_lower() in KINDS and not name.begins_with(".") and found.size() < FILES_MOST:
			found.append({"file": folder.path_join(name), "words": OldText.clean(name.get_basename().replace("_", " "))})
	if deep > 0 and DirAccess.dir_exists_absolute(folder):
		for name in DirAccess.get_directories_at(folder):
			found.append_array(read_folder(folder.path_join(name), deep - 1).slice(0, maxi(FILES_MOST - found.size(), 0)))
	return found


func _save() -> void:
	if not keeps:
		return
	var out := ConfigFile.new()
	out.set_value("stereo", "on", on)
	out.set_value("stereo", "source", source)
	out.set_value("stereo", "station", stations[station].name if stations else "")
	out.save(file)
