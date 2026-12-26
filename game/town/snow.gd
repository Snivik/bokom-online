class_name Snow
extends RefCounted
## The living snow on the roads of a map: how much lies loose, is pressed hard, or has turned
## to ice, for every place on them. What is left over is asphalt. Has no picture, so a server
## can run it.
##
## Roads are cut into rows, one for each point of their track (about 2 m), and each row into
## ACROSS cells from one snowbank to the other. Where nothing has happened a row lies as
## SnowUsual says. Only rows that somebody has driven over or ploughed have a line of their own.
## Those near a player change by the shared clock; the others drift back to what is usual.

const ACROSS := 64
const SHEET := 127 # rows that are handed over for drawing together
const SHOULDER := 0.8 # metres beyond the edge of the road that belong to it
const TRACK := 0.70 # from the middle of a car to its wheels
const PLAIN := Vector3(0.12, 0.70, 0.06) # what lies in yards and car parks
const CELL := 16.0
const STEP := 6.0 # seconds between two changes of a row by itself
const AWAKE := 170.0 # metres around a player where it snows and freezes
const ASLEEP := 12 # steps after which a row has been left alone
const FALL := 1.0 / 420.0 # share of the way to what is usual that comes back in a second, by falling snow
const PRESS := 1.0 / 260.0 # the same for what the usual traffic presses
const FORGET := 1.0 / 500.0 # the same for rows that nobody is near
const TOLD := [[0, 14, 32, 58, 95, 140, 190, 235], [0, 15, 42, 80, 118, 148, 172, 200], [0, 40, 110, 200]] # loose, packed and ice, as they are told over the network


## Where somebody is on the roads.
class Place:
	var road := -1 # -1: on none, but in a yard or a car park
	var u := 0.0 # metres along it
	var d := 0.0 # metres to the right of its middle
	var level := 0
	var ahead := Vector2.RIGHT # the way it runs there


var plan: TownPlan
var usual: SnowUsual
var lines := {} # row -> its cells: loose, packed, ice and 255, a byte each
var changed := {} # sheets of rows that are not as they were drawn last, for whoever draws them
var _when := {} # row -> the step up to which it is worked out
var _step := 0
var _sweep := 1000
var _queue := PackedInt32Array()
var _near := {} # cell -> {road: a row of it there}
var _crossed := {} # cells where a place may belong to more than one road
var _dice := RandomNumberGenerator.new() # its own, so that the same drive always ends the same


static var _nearest: Array[PackedByteArray] = [] # for loose, packed and ice: the place in TOLD of every value


func _init(on: TownPlan) -> void:
	plan = on
	usual = plan.usual_snow()
	_dice.seed = 1
	for r in plan.roads.size():
		var track := plan.roads[r].track
		var reach := plan.roads[r].half + SHOULDER + 3.0
		for i in range(0, usual.rows[r], 3):
			var p := track.points[i]
			for y in range(floori((p.y - reach) / CELL), floori((p.y + reach) / CELL) + 1):
				for x in range(floori((p.x - reach) / CELL), floori((p.x + reach) / CELL) + 1):
					var cell := Vector2i(x, y)
					if not _near.has(cell):
						_near[cell] = {r: i}
					elif not _near[cell].has(r):
						_near[cell][r] = i
						_crossed[cell] = true


## Everything as it was in the beginning, for the start of an event.
func reset() -> void:
	for row: int in lines:
		changed[row / SHEET] = true
	lines.clear()
	_when.clear()
	_queue.clear()
	_dice.seed = 1


# --- Finding the place ----------------------------------------------------------------

## Fills in where `p` is. Where roads cross, the wider one has it.
func find(p: Vector2, level: int, place: Place) -> void:
	var cell := Vector2i((p / CELL).floor())
	if place.road >= 0 and place.level == level and not _crossed.has(cell) and _is_on(p, place.road, place.u, 6.0, place):
		return
	place.level = level
	place.road = -1
	var there: Dictionary = _near.get(cell, {})
	var best := -1
	for r: int in there:
		if best >= 0 and not goes_over(r, best):
			continue
		var road := plan.roads[r]
		if _is_on(p, r, there[r] * road.track.step, 26.0, place) and (road.low.y < 0.0 or (level > 0) == road.is_low(place.u) or level == 0):
			best = r
	if best >= 0 and place.road != best:
		_is_on(p, best, there[best] * plan.roads[best].track.step, 26.0, place)


## Which of two crossing roads the ground belongs to.
func goes_over(one: int, other: int) -> bool:
	return plan.roads[one].half > plan.roads[other].half or (plan.roads[one].half == plan.roads[other].half and one < other)


func _is_on(p: Vector2, r: int, about: float, reach: float, place: Place) -> bool:
	var road := plan.roads[r]
	var spot := road.track.locate(p, about, reach)
	var most := road.half + SHOULDER
	if absf(spot.y) > most:
		return false
	var i := mini(int(spot.x / road.track.step), road.track.points.size() - 2)
	var along := road.track.points[i + 1] - road.track.points[i]
	var foot := road.track.points[i] + along * (spot.x / road.track.step - i)
	if foot.distance_squared_to(p) > most * most:
		return false
	place.road = r
	place.u = spot.x
	place.d = spot.y
	place.ahead = along.normalized()
	return true


## The row at `u` metres along a road.
func row_at(r: int, u: float) -> int:
	var i := roundi(u / plan.roads[r].track.step)
	return usual.first[r] + (posmod(i, usual.rows[r]) if plan.roads[r].track.closed else clampi(i, 0, usual.rows[r] - 1))


## The cell of a row that lies `d` metres to the right of the middle.
func cell_at(r: int, d: float) -> int:
	return clampi(int((d / usual.wide[r] + 0.5) * ACROSS), 0, ACROSS - 1)


## The cells of a row as they are now. Only to look at.
func line(row: int) -> PackedByteArray:
	return lines[row] if lines.has(row) else usual.line(row)


## What lies there: loose, packed and ice, each 0 to 1.
func under(r: int, row: int, d: float) -> Vector3:
	var cells := line(row)
	var c := cell_at(r, d) * 4
	return Vector3(cells[c], cells[c + 1], cells[c + 2]) / 255.0


func look(p: Vector2, level := 0) -> Vector3:
	var place := Place.new()
	find(p, level, place)
	return under(place.road, row_at(place.road, place.u), place.d) if place.road >= 0 else PLAIN


## How well a car holds the road there.
func grip(p: Vector2, level := 0) -> float:
	var place := Place.new()
	find(p, level, place)
	if place.road < 0:
		return Surfaces.GRIP.dot(Surfaces.mix_of(PLAIN))
	var sum := 0.0
	for side: float in [-TRACK, TRACK]:
		sum += Surfaces.GRIP.dot(Surfaces.mix_of(under(place.road, row_at(place.road, place.u), place.d + side)))
	return sum * 0.5


# --- What happens to it ---------------------------------------------------------------

func _show(row: int) -> void:
	changed[row / SHEET] = true
	if row % SHEET == 0 and row > 0: # the sheet before it ends with it
		changed[row / SHEET - 1] = true


func _touch(row: int) -> PackedByteArray:
	_show(row)
	if not lines.has(row):
		lines[row] = usual.line(row).duplicate()
		_when[row] = _step
	return lines[row]


## A tyre rolls along a row and presses `weight` (0 to 1) of what lies loose there. Some of it goes to
## either side. Where wheels cross from all sides, and under spinning ones, it turns to ice.
func press(r: int, row: int, d: float, weight: float, spinning := 0.0) -> void:
	var cells := _touch(row)
	var step := usual.wide[r] / ACROSS
	var from := cell_at(r, d - 0.13)
	var to := cell_at(r, d + 0.13)
	var crossed := usual.sorts[row] & SnowUsual.JOINED
	var aside := 0
	for c in range(from, to + 1):
		var loose := cells[c * 4]
		var gone := int(loose * weight)
		var packed := cells[c * 4 + 1]
		var ice := cells[c * 4 + 2]
		cells[c * 4] = loose - gone
		aside += gone / 4
		packed = mini(packed + gone / 2, 200)
		if packed < 60 and loose < 20: # a thin film wears off
			packed = maxi(packed - 3, 0)
		cells[c * 4 + 1] = packed
		var polish := int(crossed and packed > 60) * 2 + int(spinning * 26.0 * (packed + ice) / 255.0)
		if polish and ice < 40 + 26 * crossed + int(spinning * 120.0):
			cells[c * 4 + 2] = mini(ice + polish, 255)
	var beside := maxi(1, int(0.25 / step))
	aside /= 2 * beside
	if aside > 0:
		for k in range(1, beside + 1):
			if from - k >= 0:
				cells[(from - k) * 4] = mini(cells[(from - k) * 4] + aside, maxi(cells[(from - k) * 4], 215))
			if to + k < ACROSS:
				cells[(to + k) * 4] = mini(cells[(to + k) * 4] + aside, maxi(cells[(to + k) * 4], 215))


## A blade passes over a row, its left end at `left` metres from the middle and its right one at `right`,
## and hands what it takes to its right: there it lies as a ridge until the next blade takes it, or it goes
## over the kerb. Who drives against the road has its right end at the smaller number.
func plough(r: int, row: int, left: float, right: float) -> void:
	var cells := _touch(row)
	var step := usual.wide[r] / ACROSS
	var way := 1 if right > left else -1
	var from := cell_at(r, left)
	var to := cell_at(r, right)
	var load_ := 0.0
	for c in range(from, to + way, way):
		var i := c * 4
		load_ += cells[i] + cells[i + 1] * 0.3
		cells[i] = mini(cells[i], 5)
		cells[i + 1] = mini(cells[i + 1], 14)
		cells[i + 2] = mini(cells[i + 2], int(cells[i + 2] * 0.35) + 4)
	var kerb := plan.roads[r].half
	if kerb - absf(right) < 1.3 and signf(right) == way: # over the kerb with it, and with what lies there
		for c in range(to + way, cell_at(r, (kerb - 0.25) * way) + way, way):
			cells[c * 4] = mini(cells[c * 4], 150)
		return
	for k in range(1, 1 + ceili(0.8 / step)):
		var c := to + way * k
		if c < 0 or c >= ACROSS:
			return
		var more := minf(load_ * 0.5, 235.0 - cells[c * 4])
		if more > 0.0:
			cells[c * 4] += int(more)
			load_ -= more


## A car digs into a snowbank and throws some of it on the road: up to a metre from its edge at `p`,
## where the bank lies in the direction `out`. `much` is from 0 to 1.
func spill(p: Vector2, out: Vector2, level: int, much: float) -> void:
	var place := Place.new()
	find(p - out * _dice.randf_range(0.1, 0.9), level, place)
	if place.road < 0:
		return
	var step := usual.wide[place.road] / ACROSS
	var middle := cell_at(place.road, place.d)
	var reach := ceili(0.6 / step)
	for along in 2: # a row and the next one, thinner there
		var row := row_at(place.road, place.u + along * _dice.randf_range(-2.0, 2.0))
		if usual.sorts[row] & SnowUsual.ROOFED:
			continue
		var cells := _touch(row)
		for c in range(maxi(middle - reach, 0), mini(middle + reach + 1, ACROSS)):
			var more := much * 90.0 / (1 + along) * (1.0 - absf(c - middle) / (reach + 1.0)) * _dice.randf_range(0.4, 1.0)
			cells[c * 4] = maxi(cells[c * 4], mini(cells[c * 4] + int(more), 235))


## Snow falls and the usual traffic presses it, near those who could see it. `clock` is the one that
## all computers in a game share. Every step goes round once, a little in each tick.
func tick(clock: float, eyes: Array) -> void:
	var now := int(clock / STEP)
	if now != _step:
		_step = now
		_sweep = 0
		_queue.clear()
	var wide := ceili(AWAKE / CELL)
	if _sweep <= 2 * wide:
		for eye: Vector2 in eyes:
			_wake(Vector2i((eye / CELL).floor()) + Vector2i(0, _sweep - wide), wide)
		_sweep += 1
	for i in mini(2 + _queue.size() / 300, _queue.size()):
		_catch_up(_queue[-1])
		_queue.remove_at(_queue.size() - 1)


## Lists the rows in one line of cells that have something to do.
func _wake(middle: Vector2i, wide: int) -> void:
	for x in range(-wide, wide + 1):
		var there: Dictionary = _near.get(middle + Vector2i(x, 0), {})
		for r: int in there:
			var from := usual.first[r] + maxi(int(there[r]) - 5, 0)
			for row in range(from, mini(from + 15, usual.first[r] + usual.rows[r])):
				if lines.has(row):
					if _when[row] != _step:
						_queue.append(row)
				elif usual.sorts[row] & (SnowUsual.CLEAN | SnowUsual.ROOFED) == SnowUsual.CLEAN and not usual.patches.has(row):
					_touch(row)


## Bring a row up to the present.
func _catch_up(row: int) -> void:
	if not lines.has(row):
		return
	var missed: int = _step - _when[row]
	if missed <= 0:
		return
	_when[row] = _step
	_show(row)
	if missed > ASLEEP:
		var back := 1.0 - exp(-missed * STEP * FORGET)
		if back > 0.9:
			lines.erase(row)
			_when.erase(row)
		else:
			_turn_to(lines[row], usual.line(row), back, back)
	else:
		_turn_to(lines[row], usual.target(row), 1.0 - exp(-missed * STEP * FALL), 1.0 - exp(-missed * STEP * PRESS))


static func _turn_to(cells: PackedByteArray, want: PackedByteArray, falls: float, presses: float) -> void:
	for i in range(0, ACROSS * 4, 4):
		var loose := cells[i]
		var by := want[i] - loose
		if by:
			var share := by * falls
			cells[i] = loose + (int(share) if absf(share) >= 1.0 else signi(by))
		by = want[i + 1] - cells[i + 1]
		if by and (by < 0 or loose > 3): # there must be snow to press
			var share := by * presses * (minf(loose / 45.0, 1.0) if by > 0 else 1.0)
			cells[i + 1] += int(share) if absf(share) >= 1.0 else signi(by)
		by = want[i + 2] - cells[i + 2]
		if by:
			var share := by * presses
			cells[i + 2] += int(share) if absf(share) >= 1.0 else signi(by)


# --- Between computers ------------------------------------------------------------------

## Rows around a place that do not lie as usual -> metres from there.
func own_rows(p: Vector2, reach: float) -> Dictionary:
	var found := {}
	var middle := Vector2i((p / CELL).floor())
	var wide := ceili(reach / CELL)
	for y in range(-wide, wide + 1):
		for x in range(-wide, wide + 1):
			var there: Dictionary = _near.get(middle + Vector2i(x, y), {})
			for r: int in there:
				var track := plan.roads[r].track
				for i in range(maxi(int(there[r]) - 5, 0), mini(int(there[r]) + 10, usual.rows[r])):
					var row := usual.first[r] + i
					if lines.has(row) and not found.has(row):
						var far := track.points[i].distance_to(p)
						if far < reach:
							found[row] = far
	return found


## A row in one byte for each cell.
func told_as(row: int) -> PackedByteArray:
	if _nearest.is_empty():
		for levels: Array in TOLD:
			var table := PackedByteArray()
			for v in 256:
				var best := 0
				for k in levels.size():
					if absi(levels[k] - v) < absi(levels[best] - v):
						best = k
				table.append(best)
			_nearest.append(table)
	var cells := line(row)
	var out := PackedByteArray()
	out.resize(ACROSS)
	for c in ACROSS:
		out[c] = _nearest[0][cells[c * 4]] << 5 | _nearest[1][cells[c * 4 + 1]] << 2 | _nearest[2][cells[c * 4 + 2]]
	return out


## The server says how a row lies. What is about right already stays as it is, what is a little off
## goes half of the way, so that nobody sees it jump.
func correct(row: int, told: PackedByteArray) -> void:
	if row >= usual.sorts.size():
		return
	var mine := told_as(row)
	if mine == told:
		return
	var cells := _touch(row)
	_when[row] = _step
	for c in ACROSS:
		if mine[c] == told[c]:
			continue
		var want := [told[c] >> 5, (told[c] >> 2) & 7, told[c] & 3]
		var have := [mine[c] >> 5, (mine[c] >> 2) & 7, mine[c] & 3]
		for k in 3:
			var level: int = TOLD[k][want[k]]
			if absi(want[k] - have[k]) == 1:
				cells[c * 4 + k] = (cells[c * 4 + k] + level + int(want[k] > have[k])) / 2
			elif want[k] != have[k]:
				cells[c * 4 + k] = level
