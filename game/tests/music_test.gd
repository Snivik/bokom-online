extends Check
## The stereo without any internet: a bad radio station on this computer, and what comes out of the
## speakers compared sample by sample with what should.
##   godot --headless --path game -s res://tests/music_test.gd -- text, radio, stereo or game

var folder := "user://music_test" # one for each part, because they run side by side
var ear := AudioEffectCapture.new()


func _init() -> void:
	var part := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else ""
	folder += "_" + part
	DirAccess.make_dir_recursive_absolute(folder)
	await process_frame
	match part:
		"text":
			_words()
			_addresses()
			_pieces()
		"radio":
			await _radio()
		"stereo":
			await _stereo()
			await _levels()
		"game":
			_volumes()
			await _game()
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + name)
	DirAccess.remove_absolute(folder)
	done()


## By the clock on the wall, because the sound card goes by it too.
func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


## Wait until something is so, but not for ever.
func until(so: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not so.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func listen_to(bus: StringName) -> void:
	for i in AudioServer.bus_count: # at one place at a time
		if AudioServer.get_bus_effect_count(i) and AudioServer.get_bus_effect(i, AudioServer.get_bus_effect_count(i) - 1) == ear:
			AudioServer.remove_bus_effect(i, AudioServer.get_bus_effect_count(i) - 1)
	if AudioServer.get_bus_index(bus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	ear.buffer_length = 30.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), ear)


func _put_away(stereo: Stereo) -> void:
	root.remove_child(stereo) # it waits for a file that is still being opened
	stereo.free()


func heard() -> PackedVector2Array:
	return ear.get_buffer(ear.get_frames_available())


# --- Words and bytes ------------------------------------------------------------------

func _words() -> void:
	var russian := "Кино - Группа крови"
	var windows := PackedByteArray([0xca, 0xe8, 0xed, 0xee, 0x20, 0x2d, 0x20, 0xc3, 0xf0, 0xf3, 0xef, 0xef, 0xe0, 0x20, 0xea, 0xf0, 0xee, 0xe2, 0xe8])
	var twice := "".join(Array(windows).map(func(one: int) -> String: return char(one))).to_utf8_buffer()
	check(OldText.read(russian.to_utf8_buffer()) == russian and OldText.read(windows) == russian and OldText.read(twice) == russian, "titles are read in UTF-8, in Windows-1251, and in Windows-1251 that somebody took for Latin")
	check(OldText.read("Beyoncé - Déjà Vu".to_utf8_buffer()) == "Beyoncé - Déjà Vu" and OldText.read(PackedByteArray([0xe9])).length() == 1, "French ones stay French")
	check(OldText.clean("a\u202eb\u200b\tc\nd\u0007 \uffff") == "ab c d \uffff".strip_edges() and OldText.clean("ж".repeat(5000)).length() == OldText.MOST, "signs that cannot be seen are taken out, and nothing is longer than %d letters" % OldText.MOST)
	var lot := RandomNumberGenerator.new()
	lot.seed = 5
	for i in 300: # must not print errors either
		var noise := PackedByteArray()
		for k in lot.randi_range(0, 60):
			noise.append(lot.randi() & 255)
		OldText.read(noise)
	var said := func(words: String) -> String: return IcyTitles.title_in(words.to_utf8_buffer() + PackedByteArray([0, 0]), "before")
	check(said.call("StreamTitle='Don't - I'm Blue';StreamUrl='x';") == "Don't - I'm Blue" and said.call("StreamTitle='';") == "" and said.call("StreamUrl='x';") == "before" and said.call("StreamTitle='Half a ti") == "Half a ti" and said.call("StreamTitle='") == "" and said.call("StreamTitle='A &amp; B'") == "A & B", "a title may hold apostrophes, be empty, cut off or not there")
	var block := "StreamTitle='One - Two';".to_utf8_buffer()
	block.resize(32)
	var bytes := PackedByteArray()
	var music := PackedByteArray()
	for i in 40:
		var part := PackedByteArray()
		for k in 50:
			part.append(lot.randi() & 255)
		music.append_array(part)
		bytes.append_array(part + (PackedByteArray([2]) + block if i % 3 == 0 else PackedByteArray([0])))
	var titles := IcyTitles.new()
	titles.start("50")
	var out := PackedByteArray()
	while bytes:
		var many := lot.randi_range(1, 70)
		out.append_array(titles.feed(bytes.slice(0, many)))
		bytes = bytes.slice(many)
	check(out == music and titles.title == "One - Two", "titles are taken out of the music, wherever the line cuts it")


func _addresses() -> void:
	check(HttpStream.parts("HTTPS://One.example/a/b?c=d#e") == ["https", "One.example", 443, "/a/b?c=d"] and HttpStream.parts("http://one.example:8000") == ["http", "one.example", 8000, "/"] and HttpStream.parts("http://[::1]:80/x") == ["http", "::1", 80, "/x"], "addresses are taken apart")
	var bad := ["", "file:///etc/hosts", "ftp://one.example/", "http://", "http://one.example:99999/", "http://user:word@one.example/", "http://one.example/a b", "http://one.example/a\r\nHost: two", "http://one.example/" + "a".repeat(3000)]
	check(bad.all(func(one: String) -> bool: return HttpStream.parts(one).is_empty()), "%d kinds of bad ones are refused" % bad.size())
	check(["127.0.0.1", "10.1.2.3", "192.168.1.1", "172.20.0.1", "169.254.1.1", "::1", "fd00::1", "::ffff:192.168.0.1"].all(HttpStream.at_home) and not ["8.8.8.8", "172.40.0.1", "2a00:1450::1"].any(HttpStream.at_home), "it knows the addresses of the home network")
	check(RadioLine.address_in("[playlist]\nFile1=http://one.example/x\n") == "http://one.example/x" and RadioLine.address_in("#EXTM3U\n#EXTINF:-1,http no\nhttps://two.example/y\r\n") == "https://two.example/y", "lists of the kinds M3U and PLS give their first address")


## Bytes in, sound out, compared with what Godot makes of the whole.
func _pieces() -> void:
	var mp3 := SmallMp3.make(700, 3)
	var whole := SmallMp3.whole(mp3)
	var worst := 0.0
	var ends := true
	for most in [150, 417, 3000, 40000]:
		var lot := RandomNumberGenerator.new()
		lot.seed = most
		var pieces := Mp3Pieces.new()
		var out := PackedVector2Array()
		var at := 0
		while at < mp3.size():
			var many := lot.randi_range(1, most)
			pieces.feed(mp3.slice(at, at + many))
			at += many
			while pieces.waiting() > 0.4:
				out.append_array(pieces.take(lot.randf_range(0.02, 0.4)))
		while pieces.waiting() > 0.0:
			out.append_array(pieces.take(0.3))
		ends = ends and out.size() == whole.size()
		for i in mini(out.size(), whole.size()):
			worst = maxf(worst, (out[i] - whole[i]).length())
	check(ends and worst == 0.0, "%.0f s of MP3, cut anywhere and decoded in pieces, are sample for sample the same as in one go (off by %f)" % [whole.size() / 44100.0, worst])

	var pieces := Mp3Pieces.new()
	var hurt := mp3.slice(1000, 90000)
	for i in range(40000, 41500):
		hurt[i] = (i * 7919) & 255
	pieces.feed(hurt)
	var breaks := 0
	var seconds := 0.0
	var peak := 0.0
	while pieces.waiting() > 0.0:
		var part := pieces.take(0.25)
		seconds += part.size() / 44100.0
		peak = maxf(peak, db_to_linear(Loudness.peak(part)))
		breaks += int(pieces.anew)
	check(breaks >= 2 and seconds > 5.0 and peak < 2.0, "a line that begins in the middle and has a damaged bit plays the rest, and says where it broke")

	pieces = Mp3Pieces.new()
	var noise := PackedByteArray()
	var dice := RandomNumberGenerator.new()
	for i in 60000:
		noise.append(dice.randi() & 255)
	pieces.feed(noise)
	check(pieces.waiting() < 0.5 and pieces.skipped > 20000, "rubbish is no music")


# --- The radio -------------------------------------------------------------------------------

func _radio() -> void:
	listen_to(&"Try")
	var mp3 := SmallMp3.make(1500, 7, 14, 196) # low notes, so that a click would stand out
	var whole := SmallMp3.whole(mp3)
	var step := _biggest_step(whole)
	var windows := PackedByteArray([0xca, 0xe8, 0xed, 0xee, 0x20, 0x2d, 0x20, 0xc3, 0xf0, 0xf3, 0xef, 0xef, 0xe0, 0x20, 0xea, 0xf0, 0xee, 0xe2, 0xe8])
	var bad := BadStation.new(mp3, ["Ёлка - Один".to_utf8_buffer(), windows])
	var radio := WebRadio.new()
	radio.bus = &"Try"
	root.add_child(radio)
	var titles := []
	radio.titled.connect(func(words: String) -> void: titles.append(words))
	var ways := {"/good": "a good station", "/moved": "one that has moved", "/old": "one that answers like twenty years ago", "/chunks": "one that sends chunks", "/list": "a list that leads to one"}
	for path: String in ways:
		heard()
		radio.play([bad.at(path)])
		await until(radio.is_heard, 5.0)
		await wait(2.5)
		var out := heard()
		var same := _same(out, whole)
		check(same > 2.0 and _biggest_step(out) <= step * 1.01, "%s plays without a gap or a click: %.1f s, the same as the whole to the last bit" % [ways[path], same])
		radio.stop()
		await wait(0.25)

	heard()
	titles.clear()
	radio.play([bad.at("/stops")])
	await until(radio.is_heard, 5.0)
	await wait(12.0)
	var out := heard()
	var silent := _longest_silence(out)
	check(silent > 0.3 and silent < 6.0 and _biggest_step(out) <= step * 1.01 and radio.is_heard(), "when the line falls silent, the music fades out, and comes back %.1f s later without a click" % silent)
	check(titles.slice(0, 2) == ["Ёлка - Один", "Кино - Группа крови"], "titles come in when their music does, whatever alphabet they are written in: %s" % str(titles.slice(0, 2)))
	heard()
	radio.play([bad.at("/drops")])
	await until(radio.is_heard, 5.0)
	await wait(7.0)
	out = heard()
	check(bad.asked["/drops"] > 1 and _longest_silence(out) < 0.2 and _biggest_step(out) <= step * 1.01, "a station that hangs up is called again (%d times) before the music runs out" % bad.asked["/drops"])

	var why := [""]
	radio.lost.connect(func(words: String) -> void: why[0] = words)
	var fail := func(address: String, words: String, seconds: float) -> bool:
		why[0] = ""
		radio.play([address])
		await until(func() -> bool: return why[0] != "", seconds)
		if not words in why[0]:
			print("  %s: %s" % [address, why[0]])
		return words in why[0] and not radio.is_on()
	check(await fail.call(bad.at("/circle"), "circles", 3.0) and bad.asked["/circle"] <= 4, "it does not go round in circles")
	check(await fail.call(bad.at("/elsewhere"), "not an address", 3.0), "nobody can send it to a file on this computer")
	check(await fail.call(bad.at("/gone"), "404", 3.0) and await fail.call(bad.at("/page"), "text/html", 3.0) and await fail.call(bad.at("/nonsense"), "HTTP", 3.0) and await fail.call(bad.at("/rubbish"), "no MP3", 6.0), "a station that is gone, a web page, another language and rubbish are given up")
	check(await fail.call(bad.at("/talks"), "too much", 4.0), "endless headers are cut off at %d kB" % (HttpStream.HEADERS_MOST / 1024))
	check(await fail.call("http://127.0.0.1:1/x", "does not answer", 4.0) and await fail.call("http://nobody.invalid/x", "cannot be found", 9.0) and await fail.call(bad.at("/silent"), "no answer", HttpStream.PATIENCE + 2.0), "nobody at home, no such name, and one who says nothing: it does not wait longer than %d s" % HttpStream.PATIENCE)
	heard()
	radio.play([bad.at("/gone"), bad.at("/good")])
	check(await until(radio.is_heard, 5.0), "when the first address of a station fails, the next one plays")
	check(bad.requests[0].contains("Icy-MetaData: 1") and bad.requests[0].contains("User-Agent: Godot\r\n") and not bad.requests[0].to_lower().contains("bokom"), "it says no more about itself than it must")

	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var paper := crypto.generate_self_signed_certificate(key, "CN=127.0.0.1,O=Test,C=RU")
	var safe := BadStation.new(mp3, [windows], TLSOptions.server(key, paper))
	check(await fail.call(safe.at("/good"), "secure", 9.0), "a certificate that nobody vouches for is refused")
	radio.security = TLSOptions.client_unsafe(paper)
	radio.play([safe.at("/good")])
	check(await until(radio.is_heard, 6.0), "a secure line plays")
	var began := Time.get_ticks_msec()
	root.remove_child(radio)
	radio.free()
	check(Time.get_ticks_msec() - began < 150, "it ends at once when the game does (%d ms)" % (Time.get_ticks_msec() - began))
	bad.close()
	safe.close()


## Seconds in which what was heard is exactly the music, from a little after its start.
func _same(out: PackedVector2Array, whole: PackedVector2Array) -> float:
	var at := 0
	while at < out.size() and out[at] == Vector2.ZERO:
		at += 1
	at += 4000 # past the fade
	if at + 200 > out.size():
		return 0.0
	for i in whole.size() - 200:
		if whole[i].distance_to(out[at]) < 0.00001 and whole[i + 9].distance_to(out[at + 9]) < 0.00001 and whole[i + 100].distance_to(out[at + 100]) < 0.00001:
			var many := 0
			while at + many < out.size() and i + many < whole.size() and out[at + many].distance_to(whole[i + many]) < 0.00001:
				many += 1
			return many / 44100.0
	return 0.0


func _biggest_step(sound: PackedVector2Array) -> float:
	var most := 0.0
	for i in range(1, sound.size()):
		most = maxf(most, (sound[i] - sound[i - 1]).length())
	return most


func _longest_silence(sound: PackedVector2Array) -> float:
	var most := 0
	var now := 0
	var begun := false
	for one in sound:
		begun = begun or one != Vector2.ZERO
		now = now + 1 if begun and one == Vector2.ZERO else 0
		most = maxi(most, now)
	return most / 44100.0


# --- The stereo ---------------------------------------------------------------------------------

func _stereo() -> void:
	var bad := BadStation.new(SmallMp3.make(1500, 9, 60, 196), ["Artist;Guest - Song".to_utf8_buffer()])
	var write := func(name: String, data: Variant) -> void:
		FileAccess.open(folder + "/" + name, FileAccess.WRITE).store_string(JSON.stringify(data))
	write.call("list.json", {"stations": [{"name": "Gone", "at": [bad.at("/gone")]}, {"name": "Good", "at": [bad.at("/good")], "plays": "Noise"}, {"name": "", "at": []}, "nonsense", {"name": "No address", "at": ["file:///x"]}]})
	Stereo.list = folder + "/list.json"
	Stereo.mine = folder
	Stereo.file = folder + "/stereo.cfg"
	var song := CabinSound._wav(PackedFloat32Array(range(44100 * 3).map(func(i: int) -> float: return sin(i * 0.05) * 0.3)), 44100, false)
	song.save_to_wav(folder + "/Кто-то_-_Песня.wav")
	FileAccess.open(folder + "/broken.mp3", FileAccess.WRITE).store_string("no music at all")
	var stereo := Stereo.of(self)
	check(stereo.stations.size() == 2 and Stereo.of(self) == stereo, "there is one stereo, and it only takes real stations from the list")
	await until(stereo.web.has_begun, 6.0)
	check(stereo.place() == "Good" and stereo.station == 1, "when a station does not answer, the next one plays")
	await until(func() -> bool: return stereo.title() != "Noise", 6.0)
	check(stereo.title() == "Artist, Guest - Song", "the display says artist and title")
	await wait(3.0)
	listen_to(Volumes.bus(Volumes.MUSIC))
	await wait(4.0)
	var loud := Loudness.of(heard())
	check(absf(loud - Stereo.LOUD) < 2.5, "it is levelled to %.1f LUFS, wanted %.1f" % [loud, Stereo.LOUD])
	check(stereo.level.bars()[2] > 0.1, "the bars follow the music")

	stereo.choose(Stereo.OWN)
	check(await until(func() -> bool: return stereo._player != null and stereo._player.playing, 4.0) and stereo.title() == "Кто-то - Песня" and not stereo.web.is_on(), "the player's own files play, named after the file; one that is broken is left out")
	var before := stereo._player.get_instance_id()
	check(await until(func() -> bool: return stereo._player != null and stereo._player.get_instance_id() != before, 6.0), "at the end comes the next one")
	stereo.skip()
	stereo.skip()
	check(await until(func() -> bool: return stereo._player != null and stereo._player.playing, 4.0), "skipping quickly ends in music")

	bad.close()
	stereo.tune_in(1)
	check(await until(func() -> bool: return stereo.has_no_signal() and stereo._player != null, 20.0) and stereo.place() == "МОЯ МУЗЫКА", "without any station the files play instead, the player's own first")
	bad = BadStation.new(SmallMp3.make(600, 9), ["Back - Again".to_utf8_buffer()])
	stereo.stations[1].at = PackedStringArray([bad.at("/good")])
	stereo._wait = 0.1
	check(await until(stereo.web.has_begun, 8.0) and stereo.place() == "Good" and stereo._player == null, "and the radio comes back when it can")

	Stereo.keeps = true
	stereo.tune_in(1)
	stereo.switch(false)
	await wait(0.4)
	heard()
	await wait(0.3)
	check(_biggest_step(heard()) == 0.0 and stereo.title() == "", "off is off")
	_put_away(stereo)
	stereo = Stereo.of(self)
	check(not stereo.on and stereo.station == 1 and stereo.source == Stereo.RADIO, "it remembers what was on")
	FileAccess.open(Stereo.file, FileAccess.WRITE).store_string("[stereo]\non=\"maybe\"\nsource=[1]\nstation=77\n")
	_put_away(stereo)
	stereo = Stereo.of(self)
	check(stereo.station == 0 and stereo.source == Stereo.RADIO, "nonsense in its file does no harm")
	Stereo.keeps = false
	_put_away(stereo)
	bad.close()


## What this is all about: the music has to be heard at full speed.
func _levels() -> void:
	Volumes.all_usual()
	listen_to(&"Master")
	for car: String in CarKit.DRIVEN:
		await _levels_in(car)


func _levels_in(car: String) -> void:
	var sound := CabinSound.new()
	sound.voice = EngineVoice.of(car)
	root.add_child(sound)
	var blades := Wipers.new()
	for state: Array in [["standing", 0.0, 850.0, 0.0, 0.0, 14.0], ["at 60 km/h", 16.7, 3000.0, 0.45, 0.0, 9.0], ["at 120 km/h", 33.3, 4400.0, 0.7, 0.0, 8.0], ["sideways at 60 km/h", 16.7, 4500.0, 0.9, 0.8, 6.0]]:
		for i in 60:
			sound.update(state[1], state[2], state[3], state[4])
			sound.windows(0.45, 0.0, blades)
		await wait(0.3)
		heard()
		await wait(2.5)
		var under := Stereo.LOUD - Loudness.of(heard())
		check(under > state[5], "%s: %s everything else together is %.1f LU below the music" % [car, state[0], under])
	sound.free()


# --- In the game -------------------------------------------------------------------------------------

func _volumes() -> void:
	Volumes.file = folder + "/sound.cfg"
	Volumes.keeps = true
	var at := func(id: String) -> float: return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Volumes.bus(id)))
	var usual: float = at.call("engine")
	Volumes.put("engine", 35)
	Volumes.put("music", 100)
	Volumes.put("inside", 0)
	check(is_equal_approx(at.call("engine"), usual + Volumes.decibels(35)) and at.call("music") > 6.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(Volumes.bus("inside"))), "a volume acts at once: half way is %.0f dB, the top is +%.0f dB, 0 is silence" % [Volumes.decibels(35), Volumes.decibels(100)])
	Volumes.save()
	Volumes.all_usual()
	Volumes.load_saved()
	var saved := ConfigFile.new()
	saved.load(Volumes.file)
	check(Volumes.now("engine") == 35 and Volumes.now("music") == 100 and Volumes.now("inside") == 0 and saved.get_section_keys("volume").size() == 3, "volumes are kept, and only those that are not the usual")
	FileAccess.open(Volumes.file, FileAccess.WRITE).store_string("[volume]\nmusic=\"loud\"\nengine=900\nroad=-5\nother=3\n")
	Volumes.load_saved()
	check(Volumes.now("music") == Volumes.USUAL and Volumes.now("engine") == 100 and Volumes.now("road") == 0, "nonsense in the file does no harm")
	Volumes.all_usual()


func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _button(which: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = which
		event.pressed = down
		Input.parse_input_event(event)
	await process_frame
	await process_frame


## Those that come with the game: all there, all music, and all with their authors in the credits.
func _songs() -> void:
	var listed := Stereo._list_in(Stereo.tracks + "tracks.json", "tracks")
	var songs := Stereo.read_tracks(Stereo.tracks)
	var credits := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../CREDITS.md"))
	var long := songs.all(func(one: Dictionary) -> bool: return (load(one.file) as AudioStream).get_length() > 60.0)
	var thanked := listed.all(func(one: Dictionary) -> bool: return credits.contains("| %s | %s | [%s]" % [one.artist, one.title, one.licence]) and credits.contains(one.source))
	check(songs.size() == listed.size() and songs.size() > 5 and long and thanked, "%d songs come with the game, and the credits name each" % songs.size())


func _game() -> void:
	_songs()
	Stereo.list = folder + "/none.json"
	Stereo.tracks = folder + "/"
	Stereo.mine = folder
	var game := await open_game()
	check(game.stereo == null and root.get_node_or_null("Stereo") == null, "no music starts by itself in tests")
	root.size = Vector2i(1280, 800)
	var stereo := Stereo.of(self)
	var bad := BadStation.new(PackedByteArray([0]), [])
	for name: String in ["One", "Two", "Three"]:
		stereo.stations.append({"name": name, "at": PackedStringArray([bad.at("/silent")]), "plays": ""})
	stereo.tune_in(0)
	game.stereo = stereo
	stereo.changed.connect(game._music_changed)
	game.play("roam")
	await process_frame
	var chosen := []
	for code: Key in [KEY_N, KEY_N, KEY_B]:
		await _press(code)
		chosen.append(stereo.number())
	await _button(JOY_BUTTON_X)
	chosen.append(stereo.number())
	check(chosen == ["2/3", "3/3", "2/3", "3/3"], "N and X on a gamepad go to the next station, B goes back")
	await _press(KEY_O)
	var off := not stereo.on
	await _button(JOY_BUTTON_B)
	check(off and stereo.on, "O, and B on a gamepad, switch it off and on")
	await _press(KEY_C)
	check(stereo.source == Stereo.TAPE, "C changes from the radio to the cassette")
	await _press(KEY_EQUAL)
	var louder := Volumes.now(Volumes.MUSIC)
	await _press(KEY_MINUS)
	await _press(KEY_MINUS)
	check(louder == Volumes.USUAL + Volumes.STEP and Volumes.now(Volumes.MUSIC) == Volumes.USUAL - Volumes.STEP, "= makes the music louder, - quieter")
	Volumes.all_usual()
	check(await until(func() -> bool: return stereo._player != null, 10.0) and game.hud._song[1] == "Ночной мотив" and game.hud._song_left > 0.0, "with no station and no files at all there is still a tune, and the screen names it for a moment")
	game._show_music()
	check(game.cabin.stereo.title == "Ночной мотив" and game.cabin.stereo.on, "so does the stereo in the car")
	var playing := stereo._player
	game.pause(true)
	game.menu.open("Sound")
	await wait(0.1)
	var page: SoundPage = game.menu._sheet
	check(page._sliders.size() == Volumes.LIST.size() and page._sliders[Volumes.MUSIC].has_focus(), "Settings, Sound has %d sliders and begins at the music" % page._sliders.size())
	await _press(KEY_RIGHT)
	await _press(KEY_RIGHT)
	check(Volumes.now(Volumes.MUSIC) == Volumes.USUAL + 2 * Volumes.STEP and page._numbers[Volumes.MUSIC].text == "80", "the arrow keys move a slider")
	await _press(KEY_DOWN)
	check(page._sliders["engine"].has_focus(), "and go from one to the next")
	page._picks[0][0].grab_focus()
	var source := stereo.source
	await _press(KEY_LEFT)
	check(stereo.source == source - 1 and stereo._player != null or stereo.source == Stereo.RADIO, "what the stereo plays can be chosen there")
	await _press(KEY_ESCAPE)
	var saved := ConfigFile.new()
	saved.load(Volumes.file)
	check(game.menu.page == "settings" and saved.get_value("volume", "music", 0) == 80, "leaving the page keeps the volumes")
	stereo.choose(Stereo.TAPE)
	await until(func() -> bool: return stereo._player != null, 5.0)
	playing = stereo._player
	await close_game(game)
	check(is_instance_valid(playing) and playing.playing and stereo.is_inside_tree(), "the music plays on when the scene goes, as it does for another map")
	_put_away(stereo)
	bad.close()
