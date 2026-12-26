class_name SmallMp3
## Makes MP3 for the tests, because nothing on this computer can. Not from any music: the numbers in
## the frames are drawn by lot, which sounds like a soft organ gone mad. As in real files, frames
## differ in length and borrow room from those before them, which is what makes cutting hard.
## MPEG 1, layer III, 44100 samples a second in stereo, 128 kbit/s: 417 bytes and 26 ms a frame.

const LONG := 417
const SIDE := 36 # header and side information
const ROOM := LONG - SIDE
const SAMPLES := 1152
const SECOND := 44100.0 / SAMPLES # frames


## `lines` is how high it goes, in steps of 77 Hz.
static func make(frames: int, by_lot := 1, lines := 90, loud := 190) -> PackedByteArray:
	var lot := RandomNumberGenerator.new()
	lot.seed = by_lot
	var sound := PackedByteArray()
	sound.resize(frames * ROOM)
	var mp3 := PackedByteArray()
	mp3.resize(frames * LONG)
	var at := 0 # where the next frame's sound begins
	for f in frames:
		at = maxi(at, f * ROOM - 511)
		var borrowed := f * ROOM - at
		var room := ((f + 1) * ROOM - at) * 8
		var bits := PackedByteArray()
		var parts := []
		for part in 4: # two halves of a frame, left and right
			var from := bits.size()
			var pairs := 0
			for p in lot.randi_range(lines / 4, lines):
				if bits.size() + 5 > room:
					break
				pairs += 1
				var x := lot.randi_range(0, 1)
				var y := lot.randi_range(0, 1)
				bits.append_array([[1], [0, 0, 1], [0, 1], [0, 0, 0]][x * 2 + y]) # the standard's table 1
				for one in x + y:
					bits.append(lot.randi_range(0, 1)) # plus or minus
			parts.append([bits.size() - from, pairs])
		_write(sound, at * 8, bits)
		at += ceili(bits.size() / 8.0)
		var head := PackedByteArray()
		for pair: Array in [[0xfffb9000, 32], [borrowed, 9], [0, 11]]:
			_number(head, pair[0], pair[1])
		for part: Array in parts:
			for pair: Array in [[part[0], 12], [part[1], 9], [loud, 8], [0, 5], [0x0421, 15], [0x3f, 7], [0, 3]]:
				_number(head, pair[0], pair[1])
		_write(mp3, f * LONG * 8, head)
	for f in frames:
		for i in ROOM:
			mp3[f * LONG + SIDE + i] = sound[f * ROOM + i]
	return mp3


## All of it decoded at once by Godot: what every other way has to sound like.
static func whole(mp3: PackedByteArray) -> PackedVector2Array:
	var playback := AudioStreamMP3.load_from_buffer(mp3).instantiate_playback()
	playback.start()
	return playback.mix_audio(AudioServer.get_mix_rate() / 44100.0 * 1.000001, mp3.size() / LONG * SAMPLES)


static func _number(bits: PackedByteArray, value: int, count: int) -> void:
	for i in count:
		bits.append(value >> (count - 1 - i) & 1)


static func _write(to: PackedByteArray, bit: int, bits: PackedByteArray) -> void:
	for one in bits:
		if one:
			to[bit >> 3] |= 128 >> (bit & 7)
		bit += 1
