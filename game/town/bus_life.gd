class_name BusLife
extends RefCounted
## A city bus of the traffic as one sees it: its passengers and its doors. Traffic has one for every car that is a bus and calls `show` once a picture.

const NEAR := 62.0 # metres from the eye up to which anybody stirs
const KNOCK := 1.3 # metres per second by which a bus must be pushed before they are startled

var car: Traffic.Car: # held loosely: it holds us, and two that hold each other would keep the whole town in memory
	get:
		return _car.get_ref()
var _car: WeakRef
var folk: BusFolk
var doors := 0.0 # 0 shut, 1 open
var signals := 0.0 # its indicators: 0, CarLook.LEFT or RIGHT
var _stops: BusStops
var _stood := 0.0 # seconds at a stop, as far as one has seen it
var _shown := -1.0
var _was := Vector2.INF # its velocity at the last look
var _meshes := {}


func _init(of: Traffic.Car, plan: TownPlan) -> void:
	_car = weakref(of)
	_stops = BusStops.of(plan)
	folk = BusFolk.new(car.number, CityBus.places())
	if not car.node:
		return
	var node := body()
	for who: String in ["child", "grown"]:
		var all: MultiMesh = (node.get_node(who) as MultiMeshInstance3D).multimesh
		all.instance_count = folk.many(who == "child")
		_meshes[who] = all


func body() -> Node3D:
	return car.node.get_node("bus")


func show(racers: Array, eye: Vector2, clock: float) -> void:
	if car.where.distance_squared_to(eye) > NEAR * NEAR:
		_was = Vector2.INF
		return
	var dt := minf(car.node.get_process_delta_time(), 0.1)
	if dt <= 0.0:
		return
	if _was == Vector2.INF:
		_was = car.velocity
	var change := car.velocity - _was
	_was = car.velocity
	var push := Vector2(change.dot(car.right()), change.dot(car.forward()))
	if push.length() > KNOCK:
		folk.startle(Vector3(-push.x, 0, push.y)) # they are thrown towards where it came from
		push = Vector2.ZERO
	else:
		push /= dt
	var place := Transform3D(Basis(Vector3.UP, -car.yaw), Vector3(car.where.x, car.high, car.where.y))
	folk.step(dt, place, car.velocity, push, racers, clock)
	_meshes.child.buffer = folk.pack(true)
	_meshes.grown.buffer = folk.pack(false)
	_attend(dt)
	if doors != _shown:
		_shown = doors
		CityBus.open_doors(body(), doors)


## Doors and indicators, from where it is: nobody tells us, and everybody sees the same.
func _attend(dt: float) -> void:
	var front := car.where + car.forward() * car.axle()
	var at_stop: BusStops.Stop = null
	signals = 0.0
	if not car.loose:
		for one in _stops.all:
			var to := one.spot - front
			if to.length_squared() > 2500.0 or one.ahead.dot(car.forward()) < 0.8:
				continue
			var left := to.dot(one.ahead)
			var aside := to.dot(Track.right_of(one.ahead))
			if absf(aside) > 4.5:
				continue
			if left > 1.5 and left < BusDriver.PULLS_IN and aside > -0.6:
				signals = CarLook.RIGHT
			elif absf(left) <= 1.5 and absf(aside) < 1.7:
				at_stop = one
				signals = CarLook.RIGHT
			elif left < -1.5 and left > -14.0:
				signals = CarLook.LEFT
	var stays := 0.0
	if at_stop and car.speed < 0.15:
		_stood += dt
		stays = BusDriver.dwell(car.number, at_stop.number)
		if _stood > stays - 1.0:
			signals = CarLook.LEFT
	else:
		_stood = 0.0
	var open := stays > 0.0 and _stood > 0.7 and _stood < stays - 2.4
	doors = move_toward(doors, float(open), dt / (1.3 if stays > 0.0 or open else 0.5))


func blinkers(clock: float) -> float:
	return signals if fposmod(clock, 0.8) < 0.4 else 0.0
