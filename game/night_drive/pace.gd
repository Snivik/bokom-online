class_name Pace
extends RefCounted
## How many pictures a second, and of how many lines. A screen can only show a picture for whole beats of its
## own. With 70 a second on a screen of 120, every other one stays for one beat and the next for two,
## and that stutters although no picture is late. So the game holds an even share of the screen's beats: 60 of 120, 72
## of 144, all 60 of 60. If the graphics card is too slow for that it draws fewer lines, and if that is not
## enough, or something else is slow, the share gets smaller.
##
## A change of the lines is seen for two pictures. So it waits until it is sure, takes one step of the
## right size instead of several, and stays there.

const LINES := 1080.0 # drawn at most, before upscaling
const FEWEST := 720.0
const USUAL := 75.0 # it starts with the largest share that is no more than this many a second
const LEAST := 40.0 # and goes no lower than this
const LOOKS := 1.5 # seconds before it judges
const SURE := 2 # so many times in a row
const LATE := 1.015 # times the time that a picture has: this much longer on average, and the screen misses beats
const FULL := 0.96 # so much of that time on the graphics card, and each picture that is a little heavier comes late
const ROOM := 0.93 # what is left of it after a cut
const EASY := 0.9 # a larger share is tried when the card needs less than this of the time in it
const BY_LINES := 0.45 # share of the card's time that goes with the number of dots; the rest stays

static var lines := LINES # static: what was found out holds for the next map too
static var share := 0 # beats that each picture stays, 0 before the first look at the screen
static var _beats := 0.0 # of the screen, per second

var _sum := 0.0 # ms, since it last judged
var _busy := 0.0
var _count := 0
var _slow := 0 # times in a row
var _easy := 0
var _patience := SURE # times before a larger share is tried. Twice as many after each that could not be held.


## The screen as if nobody had looked at it yet.
static func forget() -> void:
	lines = LINES
	share = 0
	_beats = 0.0


## Pictures a second it goes for; 0 if nobody knows how fast the screen is.
static func aim() -> float:
	return _beats / share if share else 0.0


## One picture took `ms`, `busy` of them on the graphics card. True if the number of lines has changed.
func tick(ms: float, busy: float, beats: float) -> bool:
	if beats != _beats:
		_beats = beats
		share = maxi(ceili(beats / USUAL), 1) if beats > 0.0 else 0
		rest()
	if not share:
		return false
	if ms > 200.0: # loading
		rest()
		return false
	var time := 1000.0 / aim()
	_sum += minf(ms, time * 1.5) # one hitch is not a slow computer
	_busy += busy
	_count += 1
	if _sum < LOOKS * 1000.0:
		return false
	var changed := _judge(_sum / _count, _busy / _count, time)
	_sum = 0.0
	_busy = 0.0
	_count = 0
	return changed


## Do not count what has been until now. In the background nobody knows how fast it could be.
func rest() -> void:
	_sum = 0.0
	_busy = 0.0
	_count = 0
	_slow = 0
	_easy = 0


func _judge(ms: float, busy: float, time: float) -> bool:
	if busy < time * FULL and ms < time * LATE:
		_slow = 0
		_easy = _easy + 1 if share > 1 and busy < EASY * 1000.0 * (share - 1) / _beats else 0
		if _easy > _patience:
			share -= 1
			_easy = 0
		return false
	_easy = 0
	_slow += 1
	if _slow < SURE:
		return false
	_slow = 0
	var smaller := _beats / (share + 1) >= LEAST
	if busy >= time * FULL and lines > FEWEST:
		var fewer := sqrt(maxf(1.0 - (1.0 - time * ROOM / busy) / BY_LINES, 0.0)) * lines
		if fewer > FEWEST * 0.9 or not smaller:
			lines = clampf(fewer, FEWEST, lines * 0.95)
			return true
	if smaller:
		share += 1
		_patience *= 2
	return false
