class_name Dents
extends RefCounted
## The hollows that cars have dug into the snowbanks, and the snow heaped up around those still in one.
## Every computer works them out from the cars it sees, so all who play together find much the same
## ones. The ground shader draws those near the eye.

const SHOWN := 16 # the shader has the same number
const KEPT := 300
const AROUND := 100.0 # metres
const DEEP := 0.3 # metres a corner must be in the snow
const LONG := 3.0 # metres of one piece of a hollow
const MIDDLE := 1.5 # metres from the middle of a car to that of its nose or its tail


class Dent:
	var from: Vector2
	var to: Vector2
	var deepest := 0.0 # metres that whoever dug it was in the snow
	var open := 0.0 # below 0 as long as that car is in it and the snow heaped up around it, 1 when it has left

	func _init(at: Vector2) -> void:
		from = at
		to = at


var all: Array[Dent] = []
var _digging := {} # car -> [Dent of its nose, Dent of its tail], or null


## Every frame, with all cars that have a driver.
func follow(cars: Array, eye: Vector2, materials: Array[ShaderMaterial]) -> void:
	for car: FreeCar in cars:
		if not _digging.has(car):
			_digging[car] = [null, null]
		for end in 2:
			var depth := car.bank.nose if end == 0 else car.bank.tail
			var at := car.at() + car.forward() * (MIDDLE if end == 0 else -MIDDLE)
			_digging[car][end] = _dig(_digging[car][end], at, 0.0 if car.bank.roofed or car.level > 0 else depth)
	for car: FreeCar in _digging.keys():
		if not cars.has(car):
			for dent: Dent in _digging[car]:
				if dent:
					dent.open = 1.0
			_digging.erase(car)
	while all.size() > KEPT:
		all.remove_at(0)
	_show(eye, materials)


func _dig(dent: Dent, at: Vector2, depth: float) -> Dent:
	if depth < DEEP:
		if dent:
			dent.open = 1.0
		return null
	if dent and dent.to.distance_to(at) > LONG * 2.0: # it was put somewhere else
		dent.open = 1.0
		dent = null
	if not dent:
		dent = Dent.new(at)
		all.append(dent)
	elif Geometry2D.get_closest_point_to_segment(at, dent.from, dent.to).distance_to(at) > 0.3:
		if dent.from.distance_to(at) < LONG and Geometry2D.get_closest_point_to_segment(dent.to, dent.from, at).distance_to(dent.to) < 0.2:
			dent.to = at
		else:
			dent.open = 1.0
			var next := Dent.new(dent.to)
			next.to = at
			all.append(next)
			dent = next
	dent.deepest = maxf(dent.deepest, depth)
	dent.open = clampf((dent.deepest - depth) / 0.7 - depth / Snowbank.DEEPEST, -1.0, 1.0)
	return dent


func _show(eye: Vector2, materials: Array[ShaderMaterial]) -> void:
	var near := all.filter(func(dent: Dent) -> bool: return dent.open != 0.0 and dent.to.distance_squared_to(eye) < AROUND * AROUND)
	if near.size() > SHOWN:
		near.sort_custom(func(a: Dent, b: Dent) -> bool: return a.to.distance_squared_to(eye) < b.to.distance_squared_to(eye))
		near.resize(SHOWN)
	var at := PackedVector4Array()
	var open := PackedFloat32Array()
	for dent: Dent in near:
		at.append(Vector4(dent.from.x, dent.from.y, dent.to.x, dent.to.y))
		open.append(dent.open)
	at.resize(SHOWN)
	open.resize(SHOWN)
	for material in materials:
		material.set_shader_parameter("dents", near.size())
		material.set_shader_parameter("dent_at", at)
		material.set_shader_parameter("dent_open", open)
