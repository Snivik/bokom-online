class_name Mp3Pieces
extends RefCounted
## Turns MP3 bytes that never end into sound, piece by piece and without a seam.
##
## Godot's AudioStreamMP3 wants a whole file. This cuts the bytes where a frame ends and has Godot
## decode a few frames at a time. An MP3 frame needs those before it: it borrows up to 511 bytes from
## them, and its sound overlaps with theirs. So every piece is decoded together with some frames that
## have been heard already, and their sound is thrown away. What is left is, sample for sample, what
## Godot makes of the whole.

const BORROWED := 511 # bytes at most
const MORE := 2 # frames before that, for the overlap
const SIDE := 36 # bytes at the start of a frame that nobody can borrow, at most
const FAST := [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320] # kbit/s in MPEG 1
const SLOW := [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160] # in MPEG 2 and 2.5

var rate := 0 # samples per second of what take() returns next
var anew := false # what take() has just returned does not go on from what it returned before
var skipped := 0 # bytes in a row that were no MP3
var fed := 0.0 # seconds of music since the start
var taken := 0.0

var _raw := PackedByteArray()
var _runs: Array[Run] = [] # unbroken music, the oldest first


## Frames that follow each other. The first `heard` of them are only kept for those that lean on them.
class Run:
	var kind := 0
	var rate := 0
	var long := 0 # samples in a frame
	var data := PackedByteArray()
	var ends := PackedInt32Array() # where each frame ends in `data`
	var heard := 0
	var begun := false

	func left() -> int:
		return ends.size() - heard

	## How many frames at the start may borrow from some that are gone, and so stay silent.
	func leaning() -> int:
		var count := 0
		while count < ends.size() and (count == 0 or ends[count - 1] - count * SIDE < BORROWED):
			count += 1
		return count


## Seconds of music that can be taken.
func waiting() -> float:
	var all := 0.0
	for run in _runs:
		if run.left() > 0:
			all += float(run.left() * run.long) / run.rate
	return all


## What comes next does not go on from what came before, for example on a new line.
func cut() -> void:
	_raw.clear()
	skipped = 0
	if _runs and _runs[-1].left() == 0 and not _runs[-1].begun:
		return
	_runs.append(Run.new())


func feed(bytes: PackedByteArray) -> void:
	_raw.append_array(bytes)
	var at := 0
	while at + 4 <= _raw.size():
		var run: Run = _runs[-1] if _runs else null
		var frame := _frame(_raw, at)
		if frame and run and run.kind == frame[0]:
			if at + frame[1] > _raw.size():
				break
			_keep(run, at, frame)
			at += frame[1]
			continue
		# Not the same music as before. Believe a new beginning only if another frame follows it.
		if frame:
			if at + frame[1] + 4 > _raw.size():
				break
			var next := _frame(_raw, at + frame[1])
			if next and next[0] == frame[0]:
				if not is_instance_valid(run) or run.kind:
					run = Run.new()
					_runs.append(run)
				run.kind = frame[0]
				run.rate = frame[2]
				run.long = frame[3]
				continue
		if run and run.kind:
			_runs.append(Run.new())
		var to := _raw.find(0xff, at + 1)
		to = _raw.size() if to < 0 else to
		skipped += to - at
		at = to
	_raw = _raw.slice(at)
	_look_ahead()


func _keep(run: Run, at: int, frame: PackedInt32Array) -> void:
	run.data.append_array(_raw.slice(at, at + frame[1]))
	run.ends.append(run.data.size())
	fed += float(run.long) / run.rate
	skipped = 0


## Leave behind what is over, so that `rate` tells of what comes next.
func _look_ahead() -> void:
	while _runs.size() > 1 and _runs[0].left() == 0:
		_runs.pop_front()
	if _runs and _runs[0].left() > 0:
		rate = _runs[0].rate


## Up to so many seconds of sound, all at the same `rate`.
func take(seconds: float) -> PackedVector2Array:
	anew = false
	if _runs.is_empty() or _runs[0].left() == 0:
		return PackedVector2Array()
	var run := _runs[0]
	anew = not run.begun
	run.begun = true
	var count := clampi(ceili(seconds * run.rate / run.long), 1, run.left())
	var to := run.heard + count
	var sound := _decode(run.data.slice(0, run.ends[to - 1]), run.rate, to * run.long)
	var wanted := count * run.long
	if sound.size() < (to - run.leaning()) * run.long: # a frame in the middle was damaged
		anew = true
	taken += float(wanted) / run.rate
	run.heard = to
	_forget(run)
	_look_ahead()
	return sound.slice(maxi(sound.size() - wanted, 0))


## Drop the frames nobody leans on any more.
func _forget(run: Run) -> void:
	var first := run.heard
	var bytes := 0
	while first > 0 and bytes < BORROWED:
		first -= 1
		bytes += run.ends[first] - (run.ends[first - 1] if first else 0) - SIDE
	first = maxi(first - MORE, 0)
	if first == 0:
		return
	var cut_at := run.ends[first - 1]
	run.data = run.data.slice(cut_at)
	run.ends = run.ends.slice(first)
	for i in run.ends.size():
		run.ends[i] -= cut_at
	run.heard -= first


static func _decode(bytes: PackedByteArray, per_second: int, samples: int) -> PackedVector2Array:
	var stream := AudioStreamMP3.load_from_buffer(bytes)
	if not is_instance_valid(stream):
		return PackedVector2Array()
	var playback := stream.instantiate_playback()
	playback.start()
	# One sample out for each sample in. A hair more than that, or rounding makes it a hair less.
	var scale := AudioServer.get_mix_rate() / per_second / AudioServer.playback_speed_scale * 1.000001
	return playback.mix_audio(scale, samples)


## What kind of music, bytes, samples per second and samples. Empty if there is no frame of MP3.
static func _frame(bytes: PackedByteArray, at: int) -> PackedInt32Array:
	if bytes[at] != 0xff or bytes[at + 1] & 0xe6 != 0xe2: # eleven bits set, then layer III
		return PackedInt32Array()
	var version := bytes[at + 1] >> 3 & 3 # 3 is MPEG 1, 2 is MPEG 2, 0 is "2.5"
	var speed := bytes[at + 2] >> 4
	var tone := bytes[at + 2] >> 2 & 3
	if version == 1 or speed == 0 or speed == 15 or tone == 3 or bytes[at + 3] & 3 == 2:
		return PackedInt32Array()
	var per_second := int([44100, 48000, 32000][tone]) >> (0 if version == 3 else 1 if version == 2 else 2)
	var kbit: int = (FAST if version == 3 else SLOW)[speed]
	var long := 1152 if version == 3 else 576
	var mono := int(bytes[at + 3] >> 6 == 3)
	return PackedInt32Array([1 + version * 8 + tone * 2 + mono, int((long >> 3) * kbit * 1000 / float(per_second)) + (bytes[at + 2] >> 1 & 1), per_second, long])
