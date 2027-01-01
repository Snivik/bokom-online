class_name Driver
extends Node3D
## Your own body at the wheel: a tracksuit, two hands, and a watch that shows the real time. The hands hold the rim and take new
## grips as it turns. The right one goes to the gear lever and the handbrake, and lies on the passenger's backrest while you look back.
## The model rests in the driving pose with every bone's axes along the car's, so a bone's turn here is how far it is from
## that pose. Made by tools/car/people/driver.py, which also wrote DriverHolds.

const MODEL := "res://car/models/people/driver.gltf"
const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]
## How far a hand goes along with the rim before it takes a new grip: radians down and up the rim from its usual place.
const DOWN := 0.80
const UP := 0.95
const SHOULDER := 0.42 # radians that a shoulder comes forward when the arm alone is too short
const LOOKS_BACK := [1.35, 2.05] # looking so far to the right, the body begins to turn, and is turned
const ELBOW := Vector3(0.30, -0.60, -0.05) # where the right one points, from the shoulder
const ELBOW_BACK := Vector3(0.50, -0.35, -0.20)
const STAYS := {"knob": 0.45, "brake": 0.20, "seat": 0.0, "press": 0.22, "stalk": 0.14} # seconds that the hand stays when it is done
const LEAN := Vector3(-0.042, 0.105, 0.0) # each bone of the back turns so much for the right hand to get to a button
const EYE_LEAN := Vector3(0.012, -0.006, -0.026)
const FLICKS := deg_to_rad(-20.0) # how far down the rim the right hand slips to get a finger to the stalk behind it
const TIP := 0.021 # from the last joint of the first finger to its end
const NAVY := Color(0.024, 0.031, 0.066)
const WHITE := Color(0.60, 0.60, 0.58)

var gas := 0.0
var brake := 0.0
var clutch := false
var handbrake := false
var stirs := false # the gear lever has to go somewhere
var things := {} # what there is to hold in this car: "knob" and "brake" -> Callable that gives how far it has moved, a Transform3D of the car
var asks := "" # for pictures: the right hand does this
var back := 0.0 # how far the body is turned to look back, 0 to 1
var past := Vector3.ZERO # how much further the head goes when it looks back, past the sides of a bucket seat
var leans := 0.0 # how far it leans over to a button, 0 to 1
var hands := {}
var _button := Callable() # gives where the button is that the finger goes to, in the car
var _pressing := false
var _stalk := Callable() # gives where a finger touches the wiper stalk, in the car
var _flicking := false
var _pointing: Array[Quaternion] = []
var _wheel := Transform3D.IDENTITY # of this car, against that of the Öre
var _spun := 0.0
var _calm := 0.0
var _bones: Skeleton3D
var _index := {}
var _rest := {} # bone -> where it begins
var _turn := {} # bone -> its turn in the car
var _at := {} # bone -> where it begins now
var _feet := {"l": Vector3.ZERO, "r": Vector3.ZERO}
var _press := {"l": 0.0, "r": 0.0}
var _needles := {}
var _sway := Vector2.ZERO
var _time := 0.0
var _step := 1.0 # the first grip is right at once

static var _paints := {}


class Hand:
	var side := "r"
	var usual := 0.0 # radians on the rim
	var angle := 0.0
	var doing := "wheel"
	var since := 0.0 # seconds that nobody needs it there any more
	var way := 1.0 # from the last hold to this one
	var takes := 0.2
	var from := Transform3D.IDENTITY
	var from_fingers: Array[Quaternion] = []
	var now := Transform3D.IDENTITY # the wrist, and how far the hand is turned
	var fingers: Array[Quaternion] = []
	var elbow := Vector3.ZERO
	var roll := 0.0 # round the rim, so that the wrist stays straight
	var lifts := 1.0 # how far it comes off what it held, on its way

	func steady() -> bool:
		return way >= 1.0 and doing == "wheel"

	func goes(where: String, seconds: float) -> void:
		doing = where
		from = now
		from_fingers = fingers.duplicate()
		way = 0.0
		takes = seconds
		lifts = 1.0


## `steering` is where this car's wheel stands, seen from the car: X to the right, Y up along it, Z out to the driver.
func build(steering: Transform3D, noise: Texture2D) -> void:
	var usual := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-33.0)), DriverHolds.HUB)
	var moved := steering.origin - DriverHolds.HUB
	position = moved # the whole body goes along with the wheel, and its hands make up for how it leans
	_wheel = Transform3D(steering.basis.orthonormalized(), DriverHolds.HUB) * usual.affine_inverse()
	var scene: Node = (load(MODEL) as PackedScene).instantiate()
	_bones = scene.find_children("*", "Skeleton3D", true, false)[0]
	var body: MeshInstance3D = scene.find_child("body", true, false)
	for i in _bones.get_bone_count():
		var name := _bones.get_bone_name(i)
		_index[name] = i
		var on := _bones.get_bone_parent(i)
		_rest[name] = _bones.get_bone_rest(i).origin + (_rest[_bones.get_bone_name(on)] if on >= 0 else Vector3.ZERO)
		_turn[name] = Basis.IDENTITY
	_at = _rest.duplicate()
	_pointing = _pointed()
	for name: String in ["watch_hour", "watch_minute", "watch_second"]:
		var needle: MeshInstance3D = scene.find_child(name, true, false)
		needle.get_parent().remove_child(needle)
		needle.owner = null
		add_child(needle)
		_dress(needle, noise)
		_needles[name] = needle
	_bones.get_parent().remove_child(_bones)
	_bones.owner = null
	add_child(_bones)
	if body.get_parent() != _bones:
		body.reparent(_bones, false)
	body.skeleton = NodePath("..")
	_dress(body, noise)
	body.custom_aabb = AABB(Vector3(-0.9, 0.2, -1.2), Vector3(1.8, 1.1, 1.8)) # it is always there
	scene.free()
	for side: String in ["l", "r"]:
		var hand := Hand.new()
		hand.side = side
		hand.usual = DriverHolds.GRIPS[side]
		hand.angle = hand.usual
		hands[side] = hand
		hand.now = _goal(hand)
		hand.fingers = _fingers_of(hand)
		hand.elbow = _elbow_of(hand)
		_feet[side] = DriverHolds.FEET["rest" if side == "l" else "gas"]


func _dress(node: MeshInstance3D, noise: Texture2D) -> void:
	node.layers = Cabin.INSIDE
	for i in node.mesh.get_surface_count():
		var from: BaseMaterial3D = node.mesh.surface_get_material(i)
		var name := from.resource_name
		if not _paints.has(name):
			_paints[name] = _paint(name, from, noise)
		node.set_surface_override_material(i, _paints[name])


static func _paint(name: String, from: BaseMaterial3D, noise: Texture2D) -> StandardMaterial3D:
	var m: StandardMaterial3D = from.duplicate()
	m.vertex_color_use_as_albedo = name == "skin"
	match name:
		"skin":
			Cabin.grain(m, 0.0007, 0.30)
			m.metallic_specular = 0.35
			m.backlight_enabled = true # light goes a little way through it
			m.backlight = Color(0.10, 0.025, 0.015)
		"cloth":
			m.albedo_texture = _stripes()
			m.texture_repeat = false
			Cabin.grain(m, 0.0009, 0.45)
			m.metallic_specular = 0.25
		"rib", "shirt", "tape":
			Cabin.grain(m, 0.0008, 0.5)
			m.metallic_specular = 0.2
		"strap", "shoe":
			Cabin.grain(m, 0.0014, 0.4)
	return m


## Two white stripes down the seam of sleeves and legs. The model says how far each place is from the seam, 128 mm to either side.
static func _stripes() -> ImageTexture:
	var image := Image.create(512, 4, false, Image.FORMAT_RGB8)
	for x in 512:
		var far := absf(x - 255.5) * 0.5 # millimetres
		var much := smoothstep(3.6, 4.6, far) * smoothstep(14.4, 13.4, far)
		for y in 4:
			image.set_pixel(x, y, NAVY.lerp(WHITE, much).linear_to_srgb())
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## The right hand goes to a button and presses it. `button` gives where that is in the car: it may move under the finger.
func press(button: Callable) -> void:
	_button = button
	_pressing = true
	if hands.r.doing == "press" and hands.r.way >= 1.0: # once more
		hands.r.goes("press", 0.16)


## The right hand stays at the rim, and its first finger reaches behind it for the stalk of the wipers.
func flick(stalk: Callable) -> void:
	_stalk = stalk
	_flicking = true


## True until the finger is at the stalk.
func will_flick() -> bool:
	return _flicking and not holds("stalk")


## True once the right hand is there.
func holds(what: String) -> bool:
	return hands.r.doing == what and hands.r.way > 0.9


## How far the eye has moved because the body turned.
func eye() -> Vector3:
	return (DriverHolds.EYE_BACK + past) * back + EYE_LEAN * leans


## `spun` is how far the wheel is turned to the left, `looking` how far the head is turned to the left, both in radians, and
## `push` how hard things in the car are pushed to the right and to the back, in metres per second squared.
func tick(delta: float, spun: float, looking: float, push: Vector2) -> void:
	_time += delta
	_step = delta
	var wants := smoothstep(LOOKS_BACK[0], LOOKS_BACK[1], -looking) if asks != "seat" else 1.0
	back = lerpf(back, wants, 1.0 - exp(-delta * 9.0))
	leans = lerpf(leans, float(hands.r.doing == "press"), 1.0 - exp(-delta * 11.0))
	_sway = _sway.lerp(push, 1.0 - exp(-delta * 5.0))
	_trunk()
	_choose(delta)
	_go_along(spun, delta)
	for side: String in hands:
		_arm(hands[side], delta)
	_legs(delta)
	_watch()


func _bend(bone: String, by: Quaternion) -> void:
	_bones.set_bone_pose_rotation(_index[bone], by)


## The back bends one bone after the other: a breath, a lean in the bends, and the look over the shoulder.
func _trunk() -> void:
	var breath := sin(_time * 1.5) * 0.004
	var turn := Basis.IDENTITY
	var at: Vector3 = _rest.spine_01
	var before := "spine_01"
	for bone: String in ["spine_01", "spine_02", "spine_03"]:
		at += turn * (_rest[bone] - _rest[before])
		before = bone
		var bends := Quaternion.from_euler(Vector3(clampf(-_sway.y, -9.0, 9.0) * 0.0016 - (breath if bone == "spine_03" else 0.0), 0.0, clampf(-_sway.x, -9.0, 9.0) * 0.0022))
		var own := Quaternion.IDENTITY.slerp(DriverHolds.BACK[bone], back) * Quaternion.from_euler(LEAN * leans) * bends
		_bend(bone, own)
		turn = turn * Basis(own)
		_turn[bone] = turn
		_at[bone] = at
	for side: String in ["l", "r"]:
		var bone := "clavicle_" + side
		var own := Quaternion.IDENTITY.slerp(DriverHolds.BACK[bone], back)
		_bend(bone, own)
		_at[bone] = at + turn * (_rest[bone] - _rest.spine_03)
		_turn[bone] = turn * Basis(own)
		_at["upperarm_" + side] = _at[bone] + _turn[bone] * (_rest["upperarm_" + side] - _rest[bone])


## What the right hand has to do just now.
func _choose(delta: float) -> void:
	var hand: Hand = hands.r
	var wants := "wheel"
	if asks:
		wants = asks
	elif handbrake and things.has("brake"):
		wants = "brake"
	elif stirs and things.has("knob"):
		wants = "knob"
	elif _pressing:
		wants = "press"
		_pressing = hand.doing != "press" or hand.way < 1.0
	elif _flicking:
		wants = "stalk"
		_flicking = hand.doing != "stalk" or hand.way < 1.0
	elif back > 0.25 and things.has("seat"):
		wants = "seat"
	if wants == hand.doing:
		hand.since = 0.0
		return
	if wants == "wheel":
		hand.since += delta
		if hand.since < STAYS[hand.doing] or hand.way < 1.0:
			return
		hand.angle = hand.usual
	hand.since = 0.0
	var near := [wants, hand.doing] in [["stalk", "wheel"], ["wheel", "stalk"]]
	hand.goes(wants, 0.34 if wants == "seat" or hand.doing == "seat" else 0.13 if wants == "knob" else 0.17 if wants == "brake" or near else 0.26)
	hand.lifts = 0.3 if near else 1.0


## The rim takes the hands along. One that has gone too far lets go and takes hold further back, while the other holds on.
func _go_along(spun: float, delta: float) -> void:
	var by := spun - _spun
	_spun = spun
	_calm = _calm + delta if absf(by) < delta * 0.8 else 0.0
	for side: String in hands:
		var hand: Hand = hands[side]
		var other: Hand = hands["r" if side == "l" else "l"]
		if not hand.steady():
			continue
		var mirrored := 1.0 if side == "r" else -1.0
		var off := (hand.angle + by - hand.usual) * mirrored # up the rim, whichever side it is
		var more := 1.0 if other.doing == "wheel" else 1.2
		if (off > UP * more or off < -DOWN * more) and other.steady():
			off = -DOWN * 0.55 if off > 0.0 else UP * 0.55
			hand.goes("wheel", 0.19)
		elif _calm > 0.4 and absf(spun) < 0.35 and absf(off) > 0.16 and other.way >= 1.0:
			off = 0.0
			hand.goes("wheel", 0.30)
		hand.angle = hand.usual + clampf(off, -DOWN * more, UP * more) * mirrored # and past that the rim slips through


## Where a hand should be: the wrist, and how far it is turned from the pose of the model.
func _goal(hand: Hand) -> Transform3D:
	if hand.doing == "wheel":
		return _on_the_rim(hand, hand.angle)
	if hand.doing == "stalk":
		var near := _on_the_rim(hand, hand.usual + FLICKS)
		var tip := near * _tip_of(_fingers_of(hand))
		near.origin += (transform.affine_inverse() * (_stalk.call() as Vector3) - tip).limit_length(0.045)
		return near
	if hand.doing == "press":
		return _on_the_button()
	var hold: Dictionary = DriverHolds.ALL[hand.doing]
	var own := Transform3D(Basis(hold.turn), hold.at)
	return (things[hand.doing] as Callable).call() * own if things.has(hand.doing) else own


func _on_the_rim(hand: Hand, angle: float) -> Transform3D:
	var hold: Dictionary = DriverHolds.ALL["wheel_" + hand.side]
	var out := Basis(Vector3.RIGHT, deg_to_rad(-33.0)).z
	var round := Transform3D(Basis(out, angle - hand.usual), Vector3.ZERO)
	round.origin = DriverHolds.HUB - round.basis * DriverHolds.HUB
	var held := _wheel * round * Transform3D(Basis(hold.turn), hold.at)
	var from_hub := Vector3(cos(angle), sin(angle) * cos(deg_to_rad(33.0)), -sin(angle) * sin(deg_to_rad(33.0)))
	var on_rim := _wheel * (DriverHolds.HUB + from_hub * DriverHolds.RIM)
	var along := (_wheel.basis * out.cross(from_hub)).normalized()
	_roll_to_arm(hand, held, along)
	var rolled := Basis(along, hand.roll)
	return Transform3D(rolled * held.basis, on_rim + rolled * (held.origin - on_rim))


## The first finger straight, the others and the thumb as they lie round the gear lever.
func _pointed() -> Array[Quaternion]:
	var them: Array[Quaternion] = []
	them.assign(DriverHolds.ALL.knob.fingers)
	var ahead: Vector3 = (_rest.middle_01_r - _rest.hand_r).normalized()
	var first: Vector3 = (_rest.index_02_r - _rest.index_01_r).normalized()
	var second: Vector3 = (_rest.index_03_r - _rest.index_02_r).normalized()
	them[3] = Quaternion(first, ahead)
	them[4] = Quaternion(second, first).slerp(Quaternion.IDENTITY, 0.12) # never quite straight
	them[5] = Quaternion.IDENTITY.slerp(them[4], 0.8)
	return them


## The hand behind its first finger, palm down, and the end of the finger on the button.
func _on_the_button() -> Transform3D:
	var button: Vector3 = transform.affine_inverse() * (_button.call() as Vector3)
	var points: Vector3 = (button - _at.upperarm_r).normalized().lerp(Vector3(0.0, -0.1, -1.0), 0.45)
	var turned := _frame_of(points, Vector3.LEFT) * _frame_of(_rest.middle_01_r - _rest.hand_r, _rest.index_01_r - _rest.pinky_01_r).transposed()
	return Transform3D(turned, button - turned * _tip_of(_pointing))


## The end of the right first finger, seen from the wrist.
func _tip_of(fingers: Array[Quaternion]) -> Vector3:
	var end: Vector3 = _rest.index_01_r - _rest.hand_r
	var on := Basis.IDENTITY
	for k in 3:
		on = on * Basis(fingers[3 + k])
		var bone := "index_0%d_r" % (k + 1)
		end += on * ((_rest["index_0%d_r" % (k + 2)] - _rest[bone]) if k < 2 else (_rest[bone] - _rest.index_02_r).normalized() * TIP)
	return end


static func _frame_of(way: Vector3, beside: Vector3) -> Basis:
	var x := way.normalized()
	var y := (beside - x * beside.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## A hand that goes up over the rim or down under it rolls round it, as far as a grip allows, to stay in line with its forearm.
func _roll_to_arm(hand: Hand, held: Transform3D, along: Vector3) -> void:
	var elbow: Vector3 = _at["lowerarm_" + hand.side]
	var straight: Vector3 = held.basis * (_rest["hand_" + hand.side] - _rest["lowerarm_" + hand.side])
	var own := straight - along * straight.dot(along)
	var arm := held.origin - elbow
	arm -= along * arm.dot(along)
	if own.length() < 0.03 or arm.length() < 0.03:
		return # the arm lies along the rim, so rolling changes nothing
	hand.roll = lerpf(hand.roll, clampf(own.signed_angle_to(arm, along), -1.047, 1.047), 1.0 - exp(-_step * 14.0))


func _fingers_of(hand: Hand) -> Array[Quaternion]:
	if hand.doing == "press":
		return _pointing.duplicate()
	var them: Array[Quaternion] = []
	if hand.doing not in ["wheel", "stalk"]:
		them.assign(DriverHolds.ALL[hand.doing].fingers)
		return them
	# The rim curves away from a hand that rolls round it, so its fingers close a little differently.
	var roll := clampf(rad_to_deg(hand.roll) / 30.0, -2.0, 1.999)
	var low := int(floorf(roll)) * 30
	for k in 15:
		var q: Quaternion = (DriverHolds.ROLLED[low][k] as Quaternion).slerp(DriverHolds.ROLLED[low + 30][k], roll - low / 30.0)
		if hand.doing == "stalk" and k >= 3 and k < 9: # the first finger straight, and the second half
			q = q.slerp(_pointing[3 + k % 3], 0.95 if k < 6 else 0.5)
		them.append(q if hand.side == "r" else Quaternion(q.x, -q.y, -q.z, q.w))
	return them


func _elbow_of(hand: Hand) -> Vector3:
	return Vector3(0.45, -0.60, 0.05) if hand.doing == "press" else ELBOW_BACK if hand.doing == "seat" else ELBOW * Vector3(1.0 if hand.side == "r" else -1.0, 1.0, 1.0)


func _arm(hand: Hand, delta: float) -> void:
	var goal := _goal(hand)
	var closed := _fingers_of(hand)
	if hand.way < 1.0:
		hand.way = minf(hand.way + delta / hand.takes, 1.0)
		var t := smoothstep(0.0, 1.0, hand.way)
		var air := sin(PI * t) * hand.lifts
		hand.now = hand.from.interpolate_with(goal, t)
		hand.now.origin += Vector3(0.0, 0.025, 0.030) * air
		var open: Array = DriverHolds.ALL.seat.fingers
		for k in closed.size():
			hand.fingers[k] = hand.from_fingers[k].slerp(closed[k], t)
			if hand.side == "r":
				hand.fingers[k] = hand.fingers[k].slerp(open[k], 0.6 * air)
			else:
				var o: Quaternion = open[k]
				hand.fingers[k] = hand.fingers[k].slerp(Quaternion(o.x, -o.y, -o.z, o.w), 0.6 * air)
	else:
		hand.now = goal
		hand.fingers = closed
	hand.elbow = hand.elbow.lerp(_elbow_of(hand), 1.0 - exp(-delta * 10.0))
	var s := hand.side
	_shoulder(s, hand.now.origin)
	var wrist := _reach("upperarm_" + s, "lowerarm_" + s, "hand_" + s, _turn["clavicle_" + s], hand.now.origin, hand.elbow)
	var lower: Basis = _turn["lowerarm_" + s]
	var by := (lower.transposed() * hand.now.basis).get_rotation_quaternion()
	_bend("hand_" + s, by)
	_at["hand_" + s] = wrist
	# The skin between elbow and wrist turns with the hand, as the two bones there do.
	var along: Vector3 = (_rest["hand_" + s] - _rest["lowerarm_" + s]).normalized()
	var angle := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(along), by.w), -PI, PI)
	_bend("twist_" + s, Quaternion(along, angle))
	_turn["twist_" + s] = lower * Basis(along, angle)
	for k in hand.fingers.size():
		_bend("%s_0%d_%s" % [FINGERS[k / 3], k % 3 + 1, s], hand.fingers[k])


func _shoulder(s: String, to: Vector3) -> void:
	var bone := "clavicle_" + s
	var arm := (_rest["lowerarm_" + s] as Vector3).distance_to(_rest["upperarm_" + s]) + (_rest["hand_" + s] as Vector3).distance_to(_rest["lowerarm_" + s])
	var on: Basis = _turn.spine_03
	var own: Basis = _turn[bone]
	var lies: Vector3 = own * (_rest["upperarm_" + s] - _rest[bone])
	var reach: Vector3 = to - _at[bone]
	# How far it has to turn towards the hand: the angle at which shoulder, arm and hand make a triangle, less the one it has
	var has := lies.angle_to(reach)
	var most := arm * 0.965
	var wants := acos(clampf((lies.length_squared() + reach.length_squared() - most * most) / (2.0 * lies.length() * reach.length()), -1.0, 1.0))
	if has <= wants:
		return
	own = Basis(lies.cross(reach).normalized(), minf(has - wants, SHOULDER)) * own
	_turn[bone] = own
	_bend(bone, (on.transposed() * own).get_rotation_quaternion())
	_at["upperarm_" + s] = _at[bone] + own * (_rest["upperarm_" + s] - _rest[bone])


## Two bones bend so that the third begins at `to`, with the joint between them towards `elbow`, seen from the first. Returns where
## the third begins: a little short of it, if it is too far.
func _reach(first: String, second: String, third: String, on: Basis, to: Vector3, elbow: Vector3) -> Vector3:
	var a0: Vector3 = _rest[second] - _rest[first]
	var b0: Vector3 = _rest[third] - _rest[second]
	var a := a0.length()
	var b := b0.length()
	var root: Vector3 = _at[first]
	var far := clampf(root.distance_to(to), absf(a - b) + 0.001, (a + b) * 0.999)
	var way := (to - root).normalized()
	var side := (elbow - way * elbow.dot(way)).normalized()
	var along := (a * a + far * far - b * b) / (2.0 * far)
	var joint := root + way * along + side * sqrt(maxf(a * a - along * along, 0.0))
	var end := root + way * far
	var hinge := a0.cross(b0).normalized()
	var hinged := (joint - root).cross(end - joint).normalized()
	_turn[first] = _frame(joint - root, hinged) * _frame(a0, hinge).transposed()
	_turn[second] = _frame(end - joint, hinged) * _frame(b0, hinge).transposed()
	_bend(first, (on.transposed() * _turn[first]).get_rotation_quaternion())
	_bend(second, ((_turn[first] as Basis).transposed() * _turn[second]).get_rotation_quaternion())
	_at[second] = joint
	return end


static func _frame(way: Vector3, across: Vector3) -> Basis:
	var x := way.normalized()
	return Basis(x, across, x.cross(across))


## The right foot goes from gas to brake, the left one to the clutch.
func _legs(delta: float) -> void:
	var quick := 1.0 - exp(-delta * 16.0)
	var to := {"l": DriverHolds.FEET["clutch" if clutch else "rest"], "r": DriverHolds.FEET["brake" if brake > 0.03 else "gas"]}
	var press := {"l": float(clutch), "r": brake if brake > 0.03 else gas}
	for side: String in to:
		_feet[side] = (_feet[side] as Vector3).lerp(to[side], quick)
		_press[side] = lerpf(_press[side], press[side], quick)
		var thigh := "thigh_" + side
		_at[thigh] = _rest[thigh]
		_reach(thigh, "calf_" + side, "foot_" + side, Basis.IDENTITY, _feet[side] + Vector3(0, -0.006, -0.018) * _press[side], DriverHolds.KNEES[side] - _rest[thigh])
		var foot := Basis(Vector3.RIGHT, -0.20 * _press[side])
		_bend("foot_" + side, ((_turn["calf_" + side] as Basis).transposed() * foot).get_rotation_quaternion())


func _watch() -> void:
	var now := Time.get_time_dict_from_system()
	var seconds: float = now.second + (Time.get_unix_time_from_system() - floorf(Time.get_unix_time_from_system()))
	if Trinkets.ClockFace.fixed:
		now = {"hour": Trinkets.ClockFace.fixed.left(2).to_int(), "minute": Trinkets.ClockFace.fixed.right(2).to_int()}
		seconds = 17.0
	var face := Transform3D(_turn.twist_l, _at.hand_l) * Transform3D(Basis.IDENTITY, -_rest.hand_l) * DriverHolds.WATCH
	var minutes: float = now.minute + seconds / 60.0
	for one: Array in [["watch_hour", (now.hour % 12 + minutes / 60.0) / 12.0], ["watch_minute", minutes / 60.0], ["watch_second", floorf(seconds * 5.0) / 300.0]]:
		(_needles[one[0]] as Node3D).transform = face * Transform3D(Basis(Vector3.UP, -TAU * one[1]), Vector3.ZERO)
