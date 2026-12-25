class_name Sim
extends RefCounted
## Steps every car in the town at one fixed rate, so driving feels the same at
## any frame rate. Has no pictures or sound; a game server can run it as it is.

const TICK := 1.0 / 120.0

var plan: TownPlan
var cars: Array[FreeCar] = [] # everything with a driver
var drivers: Array[Rival] = [] # the computer's drivers among them
var traffic: Traffic
var autopilot: Traffic.Car # drives the first car, when you let it
var eye := Vector2.ZERO # traffic keeps around this spot
var clock := 0.0
var _left := 0.0
var _steps := 0


func _init(on: TownPlan, with: Traffic = null) -> void:
	plan = on
	traffic = with


func advance(delta: float) -> void:
	_left += delta
	while _left >= TICK:
		_left -= TICK
		step()


func step() -> void:
	clock += TICK
	if autopilot:
		_steps += 1
		if _steps % 12 == 0:
			traffic.think_for(autopilot, cars[0])
		traffic.move(autopilot, TICK)
		cars[0].tow(autopilot.where, autopilot.forward(), autopilot.speed, TICK)
	for driver in drivers:
		driver.think(TICK, cars)
	for car in cars:
		car.tick(TICK)
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			Bump.touch(cars[i], cars[j])
	if traffic:
		traffic.tick(TICK, cars, eye)


## How far drawing is between the last two steps, 0 to 1.
func between() -> float:
	return _left / TICK
