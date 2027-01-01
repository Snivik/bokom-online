class_name LooseChange
extends Node3D
## A little tray on the dashboard, or a bowl in the cup holder, with coins that slide around as you drive.

const TRAY := Vector2(0.150, 0.085)
const STICK := 2.3 # sideways push, in metres per second squared, before a coin moves

var spots: PackedVector2Array = []
var speeds: PackedVector2Array = []
var sizes: PackedFloat32Array = []
var coins: Array[Node3D] = []
var bowl := 0.0 # radius, where it is round; then the bowl itself is somebody else's
var clink := 0.0 # loudest knock since last read, 0 to 1


func build(tray: Material, layer: int) -> void:
	if not bowl:
		_dish(tray, layer)
	_mint(layer)


func _dish(tray: Material, layer: int) -> void:
	# A shallow dish with a rolled rim.
	var rows := []
	for ring: Array in [[0.80, 0.0], [0.93, 0.0005], [0.985, 0.005], [1.0, 0.011], [1.03, 0.0125], [1.055, 0.010], [1.06, 0.0]]:
		var row := PackedVector3Array()
		for k in 41:
			var a := TAU * k / 40.0
			var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.45), signf(sin(a)) * pow(absf(sin(a)), 0.45))
			row.append(Vector3(c.x * TRAY.x * 0.5 * ring[0], ring[1], c.y * TRAY.y * 0.5 * ring[0]))
		rows.append(row)
	MeshKit.add(self, MeshKit.skin(rows), tray, Transform3D.IDENTITY, layer)
	MeshKit.add(self, MeshKit.rounded_box(Vector3(TRAY.x * 0.93, 0.001, TRAY.y * 0.93), 0.0004, 1), tray, Transform3D(Basis.IDENTITY, Vector3(0, 0.0004, 0)), layer)


func _mint(layer: int) -> void:
	var silver := Town.paint(Color(0.62, 0.61, 0.58), 0.28, 1.0)
	var brass := Town.paint(Color(0.66, 0.47, 0.20), 0.30, 1.0)
	for coin: Array in [[0.0125, silver], [0.0115, silver], [0.0102, brass], [0.0102, silver], [0.0098, brass], [0.0087, brass], [0.0115, silver]].slice(0, 5 if bowl else 7):
		var i := coins.size()
		sizes.append(coin[0])
		spots.append(Vector2.from_angle(i * TAU / 5.0) * bowl * 0.6 if bowl else Vector2(-0.05 + (i % 4) * 0.031, -0.018 + (i / 4) * 0.032))
		speeds.append(Vector2.ZERO)
		var holder := Node3D.new()
		add_child(holder)
		var body := CylinderMesh.new()
		body.top_radius = coin[0]
		body.bottom_radius = coin[0]
		body.height = 0.0017
		body.radial_segments = 28
		MeshKit.add(holder, body, coin[1], Transform3D(Basis.IDENTITY, Vector3(0, 0.0018, 0)), layer)
		var edge := TorusMesh.new()
		edge.inner_radius = coin[0] * 0.86
		edge.outer_radius = coin[0]
		edge.rings = 28
		edge.ring_segments = 6
		MeshKit.add(holder, edge, coin[1], Transform3D(Basis.from_scale(Vector3(1, 0.5, 1)), Vector3(0, 0.0026, 0)), layer, false)
		coins.append(holder)


## `push` is the pull felt inside the car: x to the right, y to the back.
func tick(dt: float, push: Vector2, jolt := 0.0) -> void:
	for i in spots.size():
		var v := speeds[i]
		if v.length() < 0.004 and push.length() < STICK - jolt * 2.0:
			speeds[i] = Vector2.ZERO
			continue
		v += push * dt
		v = v.move_toward(Vector2.ZERO, STICK * 0.72 * dt)
		spots[i] += v * dt
		speeds[i] = v
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			var apart := spots[i] - spots[j]
			var gap := apart.length() - sizes[i] - sizes[j]
			if gap < 0.0:
				var way := apart.normalized() if apart.length() > 0.0001 else Vector2.RIGHT
				spots[i] -= way * gap * 0.5
				spots[j] += way * gap * 0.5
				var closing := (speeds[i] - speeds[j]).dot(way)
				if closing < 0.0:
					speeds[i] -= way * closing * 0.6
					speeds[j] += way * closing * 0.6
					clink = maxf(clink, clampf(-closing * 3.0, 0.0, 1.0))
		if bowl:
			_keep_in(i)
		var room := TRAY * 0.5 * 0.96 - Vector2.ONE * sizes[i]
		for axis in (0 if bowl else 2):
			if absf(spots[i][axis]) > room[axis]:
				spots[i][axis] = signf(spots[i][axis]) * room[axis]
				if speeds[i][axis] * spots[i][axis] > 0.0:
					clink = maxf(clink, clampf(absf(speeds[i][axis]) * 2.5, 0.0, 1.0))
					speeds[i][axis] *= -0.28
		coins[i].position = Vector3(spots[i].x, 0.0, spots[i].y)
		coins[i].rotation.y = (spots[i].x + spots[i].y) / sizes[i] * 0.7 + i


## A round wall sends a coin back towards the middle.
func _keep_in(i: int) -> void:
	var far := spots[i].length()
	if far <= bowl - sizes[i]:
		return
	var out := spots[i] / far
	spots[i] = out * (bowl - sizes[i])
	var hits := speeds[i].dot(out)
	if hits > 0.0:
		clink = maxf(clink, clampf(hits * 2.5, 0.0, 1.0))
		speeds[i] -= out * hits * 1.28
