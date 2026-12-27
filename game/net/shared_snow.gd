class_name SharedSnow
extends RefCounted
## Keeps the snow alike for all who play together. Every computer works it out by the same rules from
## the same clock, and sees the same cars press it, so there is little to say: the server tells each
## player how the rows lie that he comes near, and then goes round those about him slowly, for whatever
## his own computer has missed.

const EVERY := 0.25 # seconds between two messages
const USUAL := 450 # bytes in one of them
const FIRST := 1150 # and while the snow close to him is still unknown to him
const CLOSE := 70.0 # metres
const NEAR := 160.0
const LOOK := 2.5 # seconds between two looks at which rows those are
const OLD := 60.0 # seconds after which he may have forgotten a row

var _told := {} # row -> when
var _rows := PackedInt64Array() # what to tell next, the most urgent one last
var _due := 0.0
var _look := 0.0


## On the server: the next message for a player at `at`, or nothing if there is none to send now.
func news(snow: Snow, at: Vector2, now: float) -> PackedByteArray:
	if now < _due:
		return PackedByteArray()
	_due = now + EVERY
	if now >= _look or _rows.is_empty():
		_look = now + LOOK
		_sort(snow, at, now)
	if _rows.is_empty():
		return PackedByteArray()
	var out := PackedByteArray([Wire.SNOW])
	var most := FIRST if -(_rows[-1] >> 24) < CLOSE else USUAL
	while _rows and out.size() < most:
		var row := _rows[-1] & 0xffffff
		_rows.remove_at(_rows.size() - 1)
		_told[row] = now
		Wire.add_snow(out, row, snow.told_as(row))
	return out


## First what he does not know yet, from near to far, then what he heard longest ago.
func _sort(snow: Snow, at: Vector2, now: float) -> void:
	_rows.clear()
	var near := snow.own_rows(at, NEAR)
	for row: int in near:
		var age: float = now - _told.get(row, -INF)
		var rank := int(near[row]) if age > OLD else 1000 + int((OLD - age) * 10.0)
		_rows.append((-rank << 24) | row)
	_rows.sort()
	for row: int in _told.keys():
		if now - _told[row] > OLD:
			_told.erase(row)


## With a player: a message has come.
static func hear(snow: Snow, packet: PackedByteArray) -> void:
	var rows := Wire.read_snow(packet)
	Recorder.note("rows", rows.size())
	for row: int in rows:
		snow.correct(row, rows[row])
