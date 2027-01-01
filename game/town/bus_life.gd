class_name BusLife
extends RefCounted
## A city bus of the traffic as one sees it: its passengers and its doors. Traffic has one for every car that is a bus and calls `show` once a picture.

const NEAR := 62.0 # metres from the eye up to which anybody stirs
const KNOCK := 1.3 # metres per second by which a bus must be pushed before they are startled

var car: Traffic.Car
var folk: BusFolk
var doors := 0.0 # 0 shut, 1 open
var _shown := -1.0
var _was := Vector2.INF # its velocity at the last look
var _meshes := {}


func _init(of: Traffic.Car) -> void:
	car = of
	folk = BusFolk.new(car.number, CityBus.places())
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
	if doors != _shown:
		_shown = doors
		CityBus.open_doors(body(), doors)
