class_name NetClock
extends RefCounted
## The server's time, worked out from how long its answers take.

const KEPT := 15 # answers
const FAR := 0.2 # seconds: a bigger mistake is put right at once, a smaller one unnoticeably

var delay := 0.0 # seconds to the server and back
var offset := 0.0 # server's clock minus mine
var _samples := [] # [delay, offset]
var _due := 0.0


static var _steps := -1.0 # below 0: the real time


static func mine() -> float:
	return _steps if _steps >= 0.0 else Time.get_ticks_usec() / 1e6


## A game on its own server lets the time pass itself, frame by frame. So it can stop, and a slow picture costs nothing.
static func step_by(delta: float) -> void:
	_steps = mine() + delta


static func run_by_itself() -> void:
	_steps = -1.0


func now() -> float:
	return mine() + offset


func start_again() -> void:
	_samples.clear()
	_due = 0.0


## Until the first answer comes back, the time in the server's welcome will do.
func first(time: Variant) -> void:
	if _samples.is_empty() and (time is float or time is int):
		offset = time - mine()


## A question for the server, or nothing if it is too early for one.
func ask(delta: float) -> PackedByteArray:
	_due -= delta
	if _due > 0.0:
		return PackedByteArray()
	_due = 0.2 if _samples.size() < 6 else 1.0
	return Wire.ping(Time.get_ticks_msec() & 0xffffffff)


func answer(packet: PackedByteArray) -> void:
	if packet.size() != 9:
		return
	var there_and_back := ((Time.get_ticks_msec() & 0xffffffff) - packet.decode_u32(1)) / 1000.0
	if there_and_back < 0.0 or there_and_back > 5.0:
		return
	_samples.append([there_and_back, packet.decode_u32(5) / 1000.0 + there_and_back * 0.5 - mine()])
	if _samples.size() > KEPT:
		_samples.pop_front()
	# The quickest answers tell the time best: they waited nowhere on the way.
	var best: Array = _samples[0]
	var sum := 0.0
	for sample: Array in _samples:
		sum += sample[0]
		if sample[0] < best[0]:
			best = sample
	delay = sum / _samples.size()
	var apart: float = best[1] - offset
	var by: float = apart if absf(apart) > FAR or _samples.size() < 6 else clampf(apart, -0.004, 0.004)
	offset += by
	Recorder.note("clock", by * 1000.0)
