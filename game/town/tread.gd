class_name Tread
extends RefCounted
## What lies under the four wheels of a car, what that does to the way it drives, and the
## tracks it presses into the snow. The numbers for it are in Surfaces.

const AHEAD: Array[float] = [CarModel.FRONT_AXLE, CarModel.FRONT_AXLE, -CarModel.REAR_AXLE, -CarModel.REAR_AXLE]
const ACROSS: Array[float] = [-Snow.TRACK, Snow.TRACK, -Snow.TRACK, Snow.TRACK]
const WEIGHT := 0.5 # share of the loose snow that one wheel presses

var place := Snow.Place.new()
var under: Array[Vector3] = [Snow.PLAIN, Snow.PLAIN, Snow.PLAIN, Snow.PLAIN] # loose, packed, ice: front left and right, rear left and right
var mix := Surfaces.mix_of(Snow.PLAIN) # of all four, for sound and spray
var front := Surfaces.GRIP.dot(mix) # grip of the front wheels
var rear := front
var kick := 0.0 # how hard a wheel climbed out of a track since last read, 0 to 1
var splash := 0.0 # snow thrown up by that, 0 to 1
var splash_side := 0.0 # -1 left, 1 right

var _last := Vector2.INF
var _row := [-1, -1, -1, -1]
var _d := [0.0, 0.0, 0.0, 0.0]
var _high := [0.0, 0.0, 0.0, 0.0] # of the snow under each wheel once it is pressed
var _slope := [0.0, 0.0] # across the road, under the front and the rear axle
var _side := Vector2.ZERO # to the right across the road


## The wheels have moved. Reads what they came upon, and leaves their tracks in it.
func roll(car: FreeCar, ground: Snow) -> void:
	var at := car.at()
	var gone := at.distance_squared_to(_last)
	if gone < 0.04:
		return
	_last = at
	ground.find(at, car.level, place)
	if gone > 25.0: # it was put there
		_row.fill(-1)
	if place.road < 0:
		under.fill(Snow.PLAIN)
		_row.fill(-1)
		_slope.fill(0.0)
		_weigh()
		return
	_side = Track.right_of(place.ahead)
	var f := car.forward()
	var r := car.right()
	var spinning := clampf(absf(car.model.wheel_speed - car.model.vx) / 6.0 - 0.15, 0.0, 1.0)
	var news := false
	for i in 4:
		var arm := f * AHEAD[i] + r * ACROSS[i]
		var row := ground.row_at(place.road, place.u + arm.dot(place.ahead))
		var d := place.d + arm.dot(_side)
		if row == _row[i] and absf(d - _d[i]) < 0.17:
			continue
		var here := ground.under(place.road, row, d)
		var high := Surfaces.height_of(here)
		if _row[i] >= 0:
			_climb(car, i, d - _d[i], high - _high[i], here.x)
		under[i] = here
		_row[i] = row
		_d[i] = d
		news = true
		ground.press(place.road, row, d, WEIGHT, spinning if i > 1 else 0.0)
		_high[i] = Surfaces.height_of(ground.under(place.road, row, d))
		if i % 2 == 0:
			var left := Surfaces.height_of(ground.under(place.road, row, d - 0.35)) + Surfaces.height_of(ground.under(place.road, row, d + ACROSS[1] * 2.0 - 0.35))
			var right := Surfaces.height_of(ground.under(place.road, row, d + 0.35)) + Surfaces.height_of(ground.under(place.road, row, d + ACROSS[1] * 2.0 + 0.35))
			_slope[i / 2] = clampf((right - left) / 1.4, -0.25, 0.25)
	if news:
		_weigh()


## A wheel that moves sideways up onto deeper snow gets a shove back, and throws some of it.
func _climb(car: FreeCar, i: int, moved: float, rise: float, loose: float) -> void:
	if absf(moved) < 0.12 or rise < 0.008:
		return
	var aside := absf(car.model.velocity_at(AHEAD[i], ACROSS[i]).dot(_side))
	var strength := clampf(aside / 2.5, 0.0, 1.3) * minf(rise * 100.0, 4.0)
	car.model.push(-_side * signf(moved) * strength * Surfaces.KICK, AHEAD[i], ACROSS[i])
	kick = maxf(kick, minf(strength * 0.3, 1.0))
	var thrown := clampf(strength * 0.25 + loose * aside * 0.25, 0.0, 1.0) * smoothstep(0.05, 0.3, loose)
	if thrown > splash:
		splash = thrown
		splash_side = signf(moved) * signf(_side.dot(car.right()))


func _weigh() -> void:
	var a := (Surfaces.mix_of(under[0]) + Surfaces.mix_of(under[1])) * 0.5
	var b := (Surfaces.mix_of(under[2]) + Surfaces.mix_of(under[3])) * 0.5
	mix = (a + b) * 0.5
	front = Surfaces.GRIP.dot(a) * Surfaces.STEERS.dot(a)
	rear = Surfaces.GRIP.dot(b)


## Tells the car what it stands on.
func carry(model: CarModel, bank: Snowbank) -> void:
	model.grip_front = front * bank.grip_front
	model.grip_rear = rear * bank.grip_rear
	model.digs = lerpf(Surfaces.DIGS.dot(mix), Snowbank.DIGS, minf(bank.nose * 4.0, 1.0))
	model.swings = Surfaces.SWINGS.dot(mix)
	model.carries = Surfaces.CARRIES.dot(mix)
	model.helped = 1.0 - smoothstep(0.0, 0.3, bank.nose)


## Loose snow drags on the wheels that run through it, and tracks hold them.
func pull(model: CarModel, dt: float) -> void:
	if model.speed < 0.4:
		return
	var back := -model.velocity() / model.speed * clampf(model.speed / 12.0, 0.0, 1.6) * dt
	for i in 2:
		var held := Surfaces.DRAG.dot(Surfaces.mix_of(under[i])) + Surfaces.DRAG.dot(Surfaces.mix_of(under[i + 2]))
		if held > 1.0:
			model.push(back * held, 0.6, ACROSS[i])
	if place.road < 0:
		return
	var share := clampf(model.speed / 8.0, 0.0, 1.0) * dt
	for axle in 2:
		if _slope[axle] != 0.0:
			model.push(-_side * _slope[axle] * Surfaces.RUT * 2.0 * share, AHEAD[axle * 2], 0.0)
	var floats := Surfaces.FLOAT.dot(mix)
	if floats > 0.05:
		model.push(_side * sin(place.u * 0.31) * sin(place.u * 0.113 + 1.0) * Surfaces.WANDER * floats * share, CarModel.FRONT_AXLE, 0.0)
