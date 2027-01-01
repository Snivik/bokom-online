extends Check
## The inside of the car we built ourselves: what moves, what is lit, and that the wipers lie on the glass.
##   godot --headless --fixed-fps 60 --path game -s res://tests/cabin_test.gd

const DT := 1.0 / 60.0

var game: Node3D
var cabin: OreCabin
var spun := 0.0 # the steering wheel, in radians to the left


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


## Degrees by which a part is turned away from where it rests, about its own axis.
func turned(name: String) -> float:
	var by: Basis = (cabin.places[name] as Transform3D).basis.inverse() * (cabin.parts[name] as Node3D).transform.basis
	return rad_to_deg(by.x.signed_angle_to(Vector3.RIGHT, -OreCabin.TURNS))


func lit(name: String) -> float:
	return cabin._paint((cabin.parts[name] as MeshInstance3D).mesh.surface_get_material(0)).emission_energy_multiplier


func _dials() -> void:
	for at: Array in OreCabin.SPEEDS:
		if absf(OreCabin.needle_at(at[0]) - at[1]) > 0.01:
			check(false, "the needle points at %d" % at[0])
	check(OreCabin.needle_at(-5.0) == OreCabin.SPEEDS[0][1] and OreCabin.needle_at(400.0) == OreCabin.SPEEDS[-1][1] and is_equal_approx(OreCabin.needle_at(110.0), 20.25), "the needle points at every printed number, between them in proportion, and never past the ends")
	var read := []
	for kilometres: float in [0.0, 84519.0, 99999.0, 84519.5, 12399.5]:
		cabin._odometer(kilometres)
		var drums := []
		for k in 5:
			drums.append(snappedf(fposmod(turned("drum_%d" % (k + 1)) / OreCabin.DRUM, 10.0), 0.01))
		read.append(drums)
	check(read == [[0.0, 0.0, 0.0, 0.0, 0.0], [8.0, 4.0, 5.0, 1.0, 9.0], [9.0, 9.0, 9.0, 9.0, 9.0], [8.0, 4.0, 5.0, 1.5, 9.5], [1.0, 2.0, 3.5, 9.5, 9.5]], "the odometer shows the kilometres, and a drum takes the next along when it passes from 9 to 0: %s" % [read])


func _wipers() -> void:
	var glass := (cabin.meshes["glass_front"] as Mesh).create_trimesh_shape().get_faces()
	var least := INF
	var most := -INF
	for step in 12:
		var angle := lerpf(Wipers.FROM, cabin.blades.to, step / 11.0)
		cabin._sweep(angle)
		for i in 2:
			var node := cabin.wipers[i] as MeshInstance3D
			var from := node.position
			var tip := from
			for p: Vector3 in node.mesh.get_faces():
				var at := node.transform * p
				if at.distance_to(from) > tip.distance_to(from):
					tip = at
			var off := INF
			for k in range(0, glass.size(), 3):
				off = minf(off, Geometry3D.get_closest_point_to_segment(tip, glass[k], glass[k + 1]).distance_to(tip))
			least = minf(least, off)
			most = maxf(most, off)
	check(most < 0.045, "the tips of the wipers stay within %.0f to %.0f mm of the windscreen all the way" % [least * 1000.0, most * 1000.0])
	check(cabin.wipers.size() == 2 and cabin.wipers[0].layers & 1 and cabin.wipers[0].layers & Cabin.INSIDE, "and they are lit from both sides")


## What hangs, stands and lies about in it.
func _things() -> void:
	var things := cabin.things
	var seen := []
	for k in Trinkets.TOYS.size():
		seen.append(things.toy)
		check(things._twist.get_child_count() == 1 and things._twist.get_child(0).name == "toy_" + things.toy, "%s hangs from the mirror" % Trinkets.TOYS[things.toy])
		things.hang(Trinkets.after(things.toy, Trinkets.TOYS))
	check(seen.size() == Trinkets.TOYS.size() and things.toy == seen[0], "and after the last one comes the first")
	things.hang("nothing")
	things.pour("poison")
	check(things.toy == seen[0] and things.drink == "change", "what does not exist changes nothing")
	for drink: String in Trinkets.DRINKS:
		things.pour(drink)
		var parts := things._inside.get_children().map(func(one: Node) -> String: return one.name)
		check(parts == (["cup_coffee", "steam"] if drink == "coffee" else ["cup_" + drink]) and things.change.visible == (drink == "change") and things.holder.visible, "%s is in the holder" % Trinkets.DRINKS[drink])
	things.pour("change")
	var out := 0.0
	var nod := 0.0
	for i in 900:
		things.tick(1.0 / 60.0, Vector2(sin(i * 0.05), cos(i * 0.031)) * 7.0, float(i % 90 == 0))
		nod = maxf(nod, absf(things._nods[1].rotation.x))
		for k in things.change.spots.size():
			out = maxf(out, things.change.spots[k].length() + things.change.sizes[k])
	check(out < things.change.bowl + 0.003 and things.change.clink > 0.0, "coins slide and clink but stay in the bowl, at most %.1f mm from its middle" % (out * 1000.0))
	check(nod > 0.05 and nod < 0.4, "the dog nods by up to %.0f degrees" % rad_to_deg(nod))
	for i in 600:
		things.tick(1.0 / 60.0, Vector2.ZERO, 0.0)
	check(absf(things._nods[1].rotation.x) < 0.01, "and comes to rest")
	things.pour("cola")
	things.rattle = 0.0
	things.tick(1.0 / 60.0, Vector2.ZERO, 1.0)
	check(things.rattle > 0.3, "ice rattles over a hole in the road")
	things.pour("change")
	things.pour("coffee")
	var steam: PackedFloat32Array = cabin.weather.front.steam
	var wettest := cabin.weather.front.place(steam.find(Array(steam).max()))
	check(absf(wettest.x - cabin.cup_at.origin.x) < 0.04 and wettest.y < 0.25, "coffee steams up the glass above the cup")
	things.pour("change")
	check(cabin.weather.front.steam.is_empty(), "and nothing else does")
	_disc()
	var old := Cabin.of("2105")
	check(old.tray_at != Vector3.ZERO and old.standing.has("duck"), "the older car keeps its tray and gets a duck")
	old.free()


## What the disc on a string throws about the car.
func _disc() -> void:
	var things := cabin.things
	var toy := things.toy
	things.hang("disc")
	var disc := things._disc
	things._twist.rotation.y = 0.0
	things.hanging.rotation = Vector3.ZERO
	var at := disc.global_position
	var out := disc.global_basis.z
	things.shine([[at + (out + Vector3(0, 0.5, 0)) * 20.0, Vector3(1.0, 0.8, 0.5)]])
	var way: Vector3 = -disc._lights[0].global_basis.z
	check(disc._lights[0].visible and not disc._lights[1].visible and way.distance_to((out - Vector3(0, 0.5, 0)).normalized()) < 0.01, "the disc throws a lamp back as a mirror would")
	things._twist.rotation.y = 0.2
	things.shine([[at + (out + Vector3(0, 0.5, 0)) * 20.0, Vector3(1.0, 0.8, 0.5)]])
	check(absf(rad_to_deg((way * Vector3(1, 0, 1)).angle_to(-disc._lights[0].global_basis.z * Vector3(1, 0, 1))) - rad_to_deg(0.4)) < 0.5, "and the spot runs twice as fast as the disc turns")
	# Lamps go by, and nothing may flash up when one takes over from another
	var most := 0.0
	var before := {}
	for i in 600:
		var lamps := []
		for k in 5:
			lamps.append([at + Vector3(3.0 * (k % 2) - 5.0, 4.0, k * 9.0 - 20.0 + i * 0.03), Vector3.ONE * (0.4 + 0.1 * k)])
		things._twist.rotation.y = sin(i * 0.02) * 2.5
		things.shine(lamps)
		var now := {}
		for light in disc._lights:
			if light.visible:
				now[(-light.global_basis.z).snappedf(0.0001)] = light.light_energy
		for spot: Vector3 in now:
			var was := 0.0
			for old: Vector3 in before:
				if old.distance_to(spot) < 0.2:
					was = maxf(was, before[old])
			most = maxf(most, now[spot] - was)
		before = now
	check(most < 1.2, "no spot appears at once, at most %.2f of %.1f in one picture" % [most, DiscLight.ENERGY])
	things.hang("tree")
	check(things._disc == null, "a fir tree throws nothing")
	things.hang(toy)


## The gear lever by itself: how far its knob is thrown about, in millimetres, over some seconds.
func _shaken(lever: LooseLever, rpm: float, pull: float, road := 0.0, shifting := false, fps := 60, seconds := 3.0) -> float:
	var sum := 0.0
	var mean := Vector2.ZERO
	var spots: PackedVector2Array = []
	for i in int(seconds * fps):
		lever.tick(1.0 / fps, rpm, pull, Vector2.ZERO, road, 0.0, shifting)
		if i > fps: # it has come to rest from what was before
			spots.append(lever.lean)
			mean += lever.lean
	mean /= spots.size()
	for one in spots:
		sum += one.distance_squared_to(mean)
	return tan(deg_to_rad(sqrt(sum / spots.size()))) * 345.0


## Half an hour of driving with a change of gear every six seconds, up three times and down three times.
func _crunching() -> void:
	seed(5)
	var hand: Object = cabin.driver.hands.r
	var was := [hand.doing, hand.way, cabin._gear, cabin._lever]
	cabin.lever = LooseLever.new()
	var idle := {"gas": 0.0, "brake": 0.0, "handbrake": false}
	var gear := 0
	var up := 0
	var heard: Array[float] = []
	var wrong := 0
	var early := 0
	var longest := 0.0
	for change in 300:
		var before := gear
		gear = [1, 2, 3, 2, 1, 0][change % 6]
		up += int(gear > before)
		var took := 0.0
		for i in 180:
			cabin.work(idle, gear, i < 6, 1.0 / 30.0)
			hand.doing = "knob" # it is there, see _driver() for how it gets there
			hand.way = 1.0
			cabin.lever.tick(1.0 / 30.0, 1500.0, 0.0, Vector2.ZERO, 0.0, 0.0, i < 6)
			took += float(cabin.stirs) / 30.0
			if cabin.lever.crunch > 0.0:
				heard.append(change * 6.0 + i / 30.0)
				wrong += int(gear < before)
				cabin.lever.clack = 0.0
				cabin.lever.crunch = 0.0
			elif cabin.lever._grinds > 0.0 and cabin.lever.clack > 0.9:
				early += 1
		longest = maxf(longest, took)
	hand.doing = was[0]
	hand.way = was[1]
	cabin._gear = was[2]
	cabin._lever = was[3]
	var apart := 1e9
	for i in range(1, heard.size()):
		apart = minf(apart, heard[i] - heard[i - 1])
	check(heard.size() >= 3 and heard.size() <= 20 and apart > LooseLever.SPARED - 5.0, "in half an hour with %d changes up the teeth grind %d times, never twice within %.0f s" % [up, heard.size(), apart])
	check(wrong == 0 and early == 0 and longest < 1.0, "never on the way down, and the gear goes in after %.2f s at the latest, with its knock at the end" % longest)


func _loose_lever() -> void:
	var idle := _shaken(LooseLever.new(), 850.0, 0.0)
	var smooth := _shaken(LooseLever.new(), 3200.0, 0.3)
	var buzzing := _shaken(LooseLever.new(), 2350.0, 1.0)
	var rough := _shaken(LooseLever.new(), 3200.0, 0.3, 0.8)
	check(idle > 1.0 and idle < 6.0 and buzzing > 1.5 and buzzing < 6.0, "the knob of the gear lever trembles by %.1f mm at idle and %.1f mm at 2350 turns" % [idle, buzzing])
	check(smooth < idle * 0.6 and smooth < buzzing * 0.6 and rough > smooth * 1.5, "less between those, %.1f mm, and more on a bad road, %.1f mm" % [smooth, rough])
	check(_shaken(LooseLever.new(), 2350.0, 1.0, 0.0, true) < buzzing * 0.35, "a hand on it calms it")
	var slow := _shaken(LooseLever.new(), 900.0, 0.2, 0.5, false, 30)
	var quick := _shaken(LooseLever.new(), 900.0, 0.2, 0.5, false, 144)
	check(absf(slow - quick) < 0.2 * quick, "the same at 30 and at 144 frames a second: %.1f and %.1f mm" % [slow, quick])
	var one := LooseLever.new()
	one.tick(1.0 / 60.0, 3000.0, 0.0, Vector2.ZERO, 0.0, 0.0, true)
	var out := one.clack
	one.clack = 0.0
	one.tick(1.0 / 60.0, 3000.0, 0.0, Vector2.ZERO, 0.0, 0.0, false)
	check(out > 0.2 and one.clack > out, "it knocks when a gear comes out, and harder when the next goes in")
	_crunching()
	var far := 0.0
	var pushed := RandomNumberGenerator.new()
	pushed.seed = 1
	for i in 6000:
		one.tick(1.0 / 60.0, pushed.randf_range(850.0, 7000.0), pushed.randf(), Vector2(pushed.randf_range(-12, 12), pushed.randf_range(-12, 12)), 1.0, float(i % 40 == 0) * 2.0, i % 70 < 10)
		far = maxf(far, one.lean.length())
	check(far > 1.0 and far < 3.5, "however hard it is thrown about, it stays within %.1f degrees and never looks as if in another gear" % far)
	for i in 180:
		one.tick(1.0 / 60.0, 3200.0, 0.0, Vector2.ZERO, 0.0, 0.0, false)
	check(one.lean.length() < 0.35, "and comes to rest")


## Where a bone of the driver really is, as the skeleton has it.
func bone(name: String) -> Transform3D:
	var bones: Skeleton3D = cabin.driver._bones
	return bones.get_bone_global_pose(bones.find_bone(name))


## How far the middle of a hand's grip is from the middle of the rim, in millimetres.
func off_the_rim(side: String) -> float:
	var hand: Driver.Hand = cabin.driver.hands[side]
	var hold: Dictionary = DriverHolds.ALL["wheel_" + side]
	var out := Vector3(0.0, sin(deg_to_rad(33.0)), cos(deg_to_rad(33.0)))
	var gripped := DriverHolds.HUB + Vector3.RIGHT.rotated(out, hand.usual) * DriverHolds.RIM
	var wrist := bone("hand_" + side)
	var middle := cabin.driver.transform * (wrist * ((Transform3D(Basis(hold.turn), hold.at)).affine_inverse() * gripped))
	var wheel: Transform3D = (cabin.wheel.get_parent() as Node3D).transform
	var on := wheel.affine_inverse() * middle
	return Vector2(Vector2(on.x, on.y).length() - DriverHolds.RIM, on.z).length() * 1000.0


func tick(back := 0.0) -> void:
	cabin.driver.tick(DT, spun, back, Vector2.ZERO)


func _driver() -> void:
	var driver := cabin.driver
	var idle := {"gas": 0.0, "brake": 0.0, "handbrake": false}
	spun = 0.0
	cabin._lever = OreCabin.GATES[0]
	for i in 120:
		cabin.work(idle, 0, false, DT)
		tick()
	check(off_the_rim("l") < 2.0 and off_the_rim("r") < 2.0, "both hands hold the rim, %.1f and %.1f mm from the middle of it" % [off_the_rim("l"), off_the_rim("r")])
	var bones := {}
	for pair: Array in [["upperarm_l", "lowerarm_l"], ["lowerarm_l", "hand_l"], ["upperarm_r", "lowerarm_r"], ["lowerarm_r", "hand_r"], ["thigh_r", "calf_r"], ["calf_r", "foot_r"]]:
		bones[pair] = bone(pair[0]).origin.distance_to(bone(pair[1]).origin)

	# From lock to lock and back, as fast as the wheel in the game goes
	var worst := 0.0
	var both_off := 0
	var grips := 0
	var held := 0
	var bent := 0.0
	var jump := 0.0
	var before := {"l": bone("hand_l").origin, "r": bone("hand_r").origin}
	for i in 60 * 20:
		spun = sin(i * DT * 1.3) * 3.6
		var steady: bool = driver.hands.l.way >= 1.0 and driver.hands.r.way >= 1.0
		tick()
		if steady and not (driver.hands.l.way >= 1.0 and driver.hands.r.way >= 1.0):
			grips += 1
		both_off += int(driver.hands.l.way < 1.0 and driver.hands.r.way < 1.0)
		for side: String in ["l", "r"]:
			if driver.hands[side].way >= 1.0:
				held += 1
				worst = maxf(worst, off_the_rim(side))
				bent = maxf(bent, rad_to_deg((bone("lowerarm_" + side).basis.inverse() * bone("hand_" + side).basis).get_rotation_quaternion().get_angle()))
			jump = maxf(jump, before[side].distance_to(bone("hand_" + side).origin))
			before[side] = bone("hand_" + side).origin
	check(grips >= 8 and both_off == 0 and held > 1500, "turning the wheel from lock to lock takes %d new grips, and one hand always holds on" % grips)
	check(worst < 8.0, "a hand that holds is never more than %.1f mm from the rim" % worst)
	check(jump < 0.06, "and no hand moves faster than %.1f m a second" % (jump / DT))
	check(bent < 100.0, "the wrist turns by up to %.0f degrees with the forearm's twist" % bent)
	spun = 0.0
	for i in 180:
		tick()
	check(absf(driver.hands.l.angle - driver.hands.l.usual) < 0.17 and absf(driver.hands.r.angle - driver.hands.r.usual) < 0.17, "on a straight road the hands go back to where they belong")

	# Into third, with the hand on the knob before the lever moves
	var fourth: Vector2 = OreCabin.GATES[3]
	var third: Vector2 = OreCabin.GATES[2]
	cabin._lever = fourth
	var early := 0.0
	var took := -1.0
	for i in 90:
		cabin.work(idle, 2, i < 10, DT)
		tick()
		if not driver.holds("knob"):
			early = maxf(early, cabin._lever.distance_to(fourth) if took < 0.0 else 0.0)
		if took < 0.0 and cabin._lever.distance_to(third) < 0.5:
			took = i * DT
	check(early == 0.0 and took > 0.1 and took < 0.45, "the lever waits for the hand and is in gear %.2f s after the car" % took)
	for i in 60:
		tick()
	check(driver.hands.r.doing == "wheel", "then the hand goes back to the wheel")

	# The handbrake
	idle.handbrake = true
	for i in 30:
		cabin.work(idle, 2, false, DT)
		tick()
	var hold: Dictionary = DriverHolds.ALL.brake
	var lifted := (bone("hand_r").origin - hold.at as Vector3).y
	check(driver.holds("brake") and lifted > 0.05, "the hand pulls the handbrake up by %.0f mm" % (lifted * 1000.0))
	idle.handbrake = false
	for i in 90:
		cabin.work(idle, 2, false, DT)
		tick()

	# Looking back
	for i in 90:
		tick(-2.2)
	check(driver.holds("seat") and driver.eye().distance_to(DriverHolds.EYE_BACK + CarKit.facts(game.car_id).get("past_seat", Vector3.ZERO)) < 0.003 and bone("hand_r").origin.distance_to(DriverHolds.ALL.seat.at) < 0.004, "looking back over the right shoulder, the body turns and the hand lies on the other seat")
	check(driver.hands.l.doing == "wheel" and off_the_rim("l") < 6.0, "while the left one holds the wheel, %.1f mm from the rim" % off_the_rim("l"))
	for i in 90:
		tick()
	check(driver.eye().length() < 0.001 and driver.hands.r.doing == "wheel", "and back again")
	var longer := 0.0
	for pair: Array in bones:
		longer = maxf(longer, absf(bones[pair] - bone(pair[0]).origin.distance_to(bone(pair[1]).origin)))
	check(longer < 0.0002, "arms and legs keep their length")

	# A finger for the stereo and the heater
	for what: String in ["stereo", "heater"]:
		cabin.press(what)
		var there := -1
		var closest := INF
		for i in 60:
			tick()
			var last := bone("index_03_r")
			var beyond: Vector3 = driver._rest.index_03_r - driver._rest.index_02_r
			var end := driver.transform * (last * (beyond.normalized() * Driver.TIP))
			closest = minf(closest, end.distance_to(driver._button.call()) * 1000.0)
			if there < 0 and driver.holds("press"):
				there = i
		check(there > 5 and there < 24 and closest < 5.0 and driver.hands.r.doing == "wheel", "a finger is on the %s after %.2f s, %.1f mm from the button, and the hand goes back" % [what, there * DT, closest])
		for i in 30:
			tick()

	# And one for the stalk of the wipers, while the rest of the hand stays at the wheel
	var mode := cabin.blades.mode
	cabin.blades.mode = Wipers.OFF
	for i in 60:
		cabin._move_things(0.0)
		tick()
	cabin.blades.mode = Wipers.FAST
	cabin.flick()
	var moved := -1
	var touched := -1
	var near := INF
	var away := 0.0
	for i in 60:
		cabin._move_things(0.0)
		tick()
		var last := bone("index_03_r")
		var beyond: Vector3 = driver._rest.index_03_r - driver._rest.index_02_r
		var end := driver.transform * (last * (beyond.normalized() * Driver.TIP))
		if driver.holds("stalk"):
			touched = i if touched < 0 else touched
			near = minf(near, end.distance_to(cabin._wiper_stalk()) * 1000.0)
			away = maxf(away, off_the_rim("r"))
		if moved < 0 and absf(cabin._set.stalk_wiper) > 0.5:
			moved = i
	check(touched > 4 and touched < 16 and near < 3.0 and driver.hands.r.doing == "wheel", "a finger is under the wiper stalk after %.2f s, %.1f mm from it, and goes back" % [touched * DT, near])
	check(moved >= touched - 1 and absf(cabin._set.stalk_wiper + 6.0 * Wipers.FAST) < 0.2, "the stalk waits for it")
	check(away < 45.0 and off_the_rim("l") < 2.0, "and the hand is never more than %.0f mm off the rim" % away)
	cabin.blades.mode = mode
	for i in 60:
		cabin._move_things(0.0)
		tick()

	Trinkets.ClockFace.fixed = "03:00"
	tick()
	var hour: Vector3 = -(driver._needles.watch_hour as Node3D).basis.z
	var minute: Vector3 = -(driver._needles.watch_minute as Node3D).basis.z
	check(absf(rad_to_deg(hour.angle_to(minute)) - 90.0) < 3.0, "the watch shows the time")
	Trinkets.ClockFace.fixed = ""


## The lamps follow the engine and whatever else uses power.
func _electrics() -> void:
	# Mean, least and most light of the dials, of the headlamps, and how often a second the dials go up or down by a tenth, over 20 seconds.
	var watch := func(revs: float, use := {}, beat := false) -> Array:
		var power := Electrics.new()
		power.settle(revs, use)
		var seen: Array[float] = []
		var road := 0.0
		for i in 1200:
			var now: Dictionary = use.merged({"stereo": 0.15 + 0.85 * maxf(0.0, 1.0 - fmod(i * DT * 2.1, 1.0) * 2.5)}, true) if beat else use
			power.tick(DT, revs, now)
			seen.append(power.light)
			road += power.beam / 1200.0
		var turns: Array[int] = []
		var low := seen[0]
		var high := seen[0]
		var way := 0
		for i in seen.size():
			low = minf(low, seen[i])
			high = maxf(high, seen[i])
			if way <= 0 and seen[i] - low >= 0.1 or way >= 0 and high - seen[i] >= 0.1:
				way = 1 if seen[i] - low >= 0.1 and way <= 0 else -1
				turns.append(i)
				low = seen[i]
				high = seen[i]
		var most := 0
		for one in turns:
			most = maxi(most, turns.filter(func(other: int) -> bool: return other >= one and other < one + 60).size())
		return [seen.reduce(func(sum: float, x: float) -> float: return sum + x) / 1200.0, seen.min(), seen.max(), road, most / 2.0]
	var idle: Array = watch.call(850.0)
	var drives: Array = watch.call(2500.0)
	var races: Array = watch.call(5000.0)
	check(idle[0] > 0.25 and idle[0] < 0.45 and drives[0] > 0.95 and races[0] > drives[0] + 0.05, "the dials give %.2f of their light at idle, %.2f at 2500 revs and %.2f at 5000" % [idle[0], drives[0], races[0]])
	var weak := []
	for use: Dictionary in [{"wipers": 2.0}, {"fan": 2}, {"stereo": 1.0}, {"brakes": 1.0}, {"horn": 1.0}]:
		if watch.call(850.0, use)[0] > idle[0] - 0.025 or watch.call(2500.0, use)[0] > drives[0] - 0.025:
			weak.append(use)
	check(weak.is_empty(), "wipers, fan, a loud stereo, brake lamps and horn each make them dimmer, at idle and on the road %s" % [weak if weak else ""])
	var all := {"wipers": 2.0, "fan": 2, "stereo": 1.0, "brakes": 1.0}
	var worst: Array = watch.call(850.0, all)
	var loaded: Array = watch.call(2500.0, all)
	check(worst[1] > 0.10 and worst[0] < idle[0] * 0.65 and worst[3] > 0.45 and loaded[0] < drives[0] - 0.15 and loaded[3] > 0.7, "with everything on %.2f at idle and %.2f on the road, where the headlamps still give %.2f" % [worst[0], loaded[0], loaded[3]])
	var depth := func(one: Array) -> float: return (one[2] - one[1]) / one[0]
	check(depth.call(idle) > 0.15 and depth.call(drives) > 0.04 and depth.call(races) < 0.035, "they flicker: by %.0f%% at idle, %.0f%% on the road, %.0f%% at high revs" % [depth.call(idle) * 100.0, depth.call(drives) * 100.0, depth.call(races) * 100.0])
	var often := 0.0
	for revs: float in [850.0, 1000.0, 1150.0, 1300.0, 1600.0, 2000.0, 2600.0, 3500.0, 5000.0]:
		for use: Dictionary in [{}, {"wipers": 2.0, "fan": 2}]:
			for beat: bool in [false, true]:
				often = maxf(often, watch.call(revs, use, beat)[4])
	check(often <= 3.0, "and never so that it hurts: %.1f flashes of a tenth in a second at most, music and all" % often)
	var power := Electrics.new()
	var steady := true
	var flickers := 0.0
	power.settle(3000.0)
	for i in 1800:
		power.tick(DT, 3000.0)
		steady = steady and power.left > 0.95
	for i in 1800:
		power.tick(DT, 3000.0, {}, 0.6)
		flickers += float(power.left < 0.8) / 1800.0
	check(steady and flickers > 0.05 and flickers < 0.4 and power.beam > 0.95, "the left headlamp goes out for a moment when the road shakes the car (%.0f%% of the time), and only then" % (flickers * 100.0))


## The needle dances about the speed, and nobody is told a wrong one.
func _needle() -> void:
	var watch := func(kmh: float, rpm: float, road: float) -> Array: # mean, and how far it strays
		var one := CableNeedle.new()
		var mean := 0.0
		var most := 0.0
		var strays := 0.0
		for i in 3600:
			one.tick(DT, kmh, rpm, road, 0.0)
			mean += one.off / 3600.0
			strays += one.off * one.off / 3600.0
			most = maxf(most, absf(one.off))
		return [mean, sqrt(strays), most]
	var stands: Array = watch.call(0.0, 850.0, 0.0)
	var slow: Array = watch.call(20.0, 1800.0, 0.6)
	var fast: Array = watch.call(120.0, 4500.0, 1.0)
	check(stands[1] > 0.8 and stands[2] < 4.0 and absf(stands[0]) < 0.1 and watch.call(0.0, 0.0, 0.0)[2] == 0.0, "standing, the needle quivers with the engine, by %.1f degrees, and not without it" % stands[2])
	var blipped := CableNeedle.new()
	var calm := 0.0
	var hard := 0.0
	var revs := 850.0
	for i in 240:
		if i >= 120:
			revs = move_toward(revs, 4500.0 if i % 60 < 30 else 850.0, 7000.0 * DT)
		blipped.tick(DT, 0.0, revs, 0.0, 0.0)
		if i < 120:
			calm = maxf(calm, absf(blipped.off))
		else:
			hard = maxf(hard, absf(blipped.off))
	check(hard > calm * 1.2 and OreCabin.needle_at(20.0) - OreCabin.needle_at(0.0) > hard * 1.8, "more when somebody blips the throttle, %.1f degrees, and it never looks like 20 km/h" % hard)
	# Is it to be seen from the seat? How far its tip goes to and fro on a screen of 1080 lines.
	var rest: Transform3D = cabin.places.needle_speed
	var eye: Vector3 = cabin.eye_at
	var tip := func(degrees: float) -> Vector3: return rest * (Basis(OreCabin.TURNS, deg_to_rad(OreCabin.needle_at(0.0) + degrees)) * Vector3(0.0, 0.034, 0.0))
	var goes: float = ((tip.call(stands[1] * 1.4) as Vector3) - eye).angle_to((tip.call(-stands[1] * 1.4) as Vector3) - eye) * 540.0 / tan(deg_to_rad(game.camera.fov) / 2.0)
	check(goes > 2.5, "and from the seat its tip goes to and fro by %.1f pixels at idle" % goes)
	check(slow[1] > fast[1] * 1.2 and fast[1] > 0.3 and slow[2] < Quirks.MOST and absf(slow[0]) < 0.2 and absf(fast[0]) < 0.2, "it dances by %.1f degrees at 20 km/h and %.1f at 120, about the true speed" % [slow[2], fast[2]])
	var follows := CableNeedle.new()
	follows.tick(DT, 0.0, 850.0, 0.0, 0.0)
	var early := 0.0
	var past := 0.0
	for i in 180:
		follows.tick(DT, 60.0, 2500.0, 0.0, 0.0)
		early = follows.late if i == 6 else early
		past = maxf(past, follows.late)
	check(early < -15.0 and past > 1.0 and past < 12.0 and absf(follows.late) < 0.5, "the magnet drags it along late (%.0f km/h behind after a tenth of a second) and %.0f km/h too far, and then it is right" % [-early, past])
	var one := CableNeedle.new()
	one.tick(DT, 0.0, 850.0, 0.0, 1.0)
	var jumps := 0.0
	for i in 60:
		one.tick(DT, 0.0, 850.0, 0.0, 0.0)
		jumps = maxf(jumps, absf(one.off))
	check(jumps > 1.0 and jumps <= Quirks.MOST and absf(one.off) < 4.0, "a hole makes it jump by %.1f degrees, and a second later only the engine shakes it" % jumps)
	var other := Cabin.of("2105")
	check(cabin.needle and not other.needle and not CarKit.facts("2105").has("lamps"), "the 2105 has a steady one, and steady lamps")
	other.free()


## The same in the car itself.
func _electrics_inside() -> void:
	var kit := CarKit.of("ore", game.town.noise, game.town.plates)
	var sinks := (kit.parts.wheel as Mesh).get_aabb().size.y * 0.5 - kit.radius
	check(kit.low > 0.02 and sinks > 0.0 and sinks < 0.012, "lowered as it is, it still stands on its wheels, %.0f mm deep in the snow" % (sinks * 1000.0))
	var dark := []
	for revs: float in [3000.0, 850.0]:
		for i in 60:
			game._shine(DT, revs, 0.0)
			cabin._move_things(0.0)
		dark.append([game.headlights[0 if CarKit.facts(game.car_id).get("dead", {}).get("head", 0.0) == 1.0 else 1].light_energy, cabin.bulbs[0].light_energy, cabin._dials[0].get_shader_parameter("lit"), lit("lens_lamps")])
	var follow := true
	for k in 4:
		follow = follow and dark[1][k] < dark[0][k] * 0.85
	check(follow and lit("lens_battery") > 0.1, "in the car the headlamps, the dials and their glow go down together, and the battery lamp glows: %s" % [dark])
	var body: CarLook = CarLook.new(game.town, game, "ore", Color.BLACK, 0.5, game._beam_pattern())
	var other: CarLook = CarLook.new(game.town, game, "2105", CarKit.PAINTS[0], 0.5, game._beam_pattern())
	body.power.settle(3000.0)
	body.show_at(Transform3D.IDENTITY, 1.0, 0.0)
	var bright: float = body._beam.light_energy
	body.power.settle(850.0)
	body.show_at(Transform3D.IDENTITY, 1.0, 0.0)
	check(body._beam.light_energy < bright * 0.8 and not other.power and is_equal_approx(body.node.position.y, -CarKit.KINDS.ore.low), "others see it too, and the car sits as low for them")
	var front: Node3D = body._wheels.filter(func(one: Node3D) -> bool: return one.position.z < 0.0)[0]
	body.show_at(Transform3D.IDENTITY, 1.0, 1.3, 0.0, 0.4)
	check(absf(front.basis.x.z - sin(0.4)) < 0.01, "its front wheels turn with the steering")
	for metres in 60: # round a bend of 20 m to the left
		body.show_at(Transform3D(Basis(Vector3.UP, metres * 0.25 / 20.0), Vector3.ZERO), 1.0, metres * 0.25)
	var bend := -body._turned
	check(absf(bend - atan(2.4 / 20.0)) < 0.02, "and in traffic with the bend (%.1f degrees)" % rad_to_deg(bend))
	body.node.free()
	other.node.free()


## A version of a car takes from that one all that it does not have of its own.
func _racing_version() -> void:
	var usual := CarKit.of("ore", game.town.noise, game.town.plates)
	var kit := CarKit.of("ore9", game.town.noise, game.town.plates)
	check(kit.parts.wheel == usual.parts.wheel and kit.low == usual.low and EngineVoice.of("ore9") == EngineVoice.of("ore"), "the racing version shares wheel, height and engine with the car that it was")
	check((kit.places.wheel_fl as Transform3D).origin.distance_to((usual.places.wheel_fl as Transform3D).origin) < 0.002, "and without bumpers its middle is still where that one's is")
	check(CarKit.numbers("ore9").TORQUE == CarKit.numbers("ore").TORQUE and CarKit.numbers("ore9").MASS < CarKit.numbers("ore").MASS, "it has the same engine and less to carry")
	var parent := Node3D.new()
	var made := kit.assemble(parent, Color.BLACK, 0.5)
	check(parent.get_children().filter(func(one: Node) -> bool: return one is MeshInstance3D and (one as MeshInstance3D).mesh == kit.parts.get("plate")).size() == 1, "it has no plate in front")
	var steel := made.wheels.map(func(hub: Node3D) -> Array: return [hub.position.x > 0.0, (hub.get_child(0) as MeshInstance3D).get_surface_override_material(0)]) as Array
	check(steel[0][0] != steel[1][0] and kit.dressed["wheel 1"] != kit.dressed["wheel"], "and other wheels on the right than on the left")
	parent.free()
	var skin: ArrayMesh = kit.parts.body
	var bare := 0
	for i in skin.get_surface_count():
		if skin.surface_get_material(i).resource_name == "paint_red":
			for one: Color in skin.surface_get_arrays(i)[Mesh.ARRAY_COLOR]:
				bare += int(one.b > 0.5)
	check(bare > 500, "%d corners of its metal know that an accident took their paint" % bare)


## The same car with something on its roof: only that is new, and it stays clear of the car.
func _loaded_version() -> void:
	var plain := CarKit.of("ore9", game.town.noise, game.town.plates)
	var kit := CarKit.of("ore9fir", game.town.noise, game.town.plates)
	check(["body", "doors", "glass", "stickers", "wheel"].all(func(part: String) -> bool: return kit.parts[part] == plain.parts[part]) and kit.about.plate == plain.about.plate and CarKit.family("ore9fir") == "ore", "the one with the load is number 9 itself, down to its plate and engine")
	check(not plain.parts.keys().any(func(part: String) -> bool: return part.begins_with("load_")), "and number 9 carries nothing")
	var light := CarKit.numbers("ore9fir").merged({"MASS": 0, "YAW_INERTIA": 0, "WEIGHT_TRANSFER": 0, "AIR": 0, "PRESS": 0}, true)
	check(light == CarKit.numbers("ore9").merged({"MASS": 0, "YAW_INERTIA": 0, "WEIGHT_TRANSFER": 0, "AIR": 0, "PRESS": 0}, true), "only weight and wind make it drive otherwise")
	var bare := Cabin.of("ore9")
	var lit := Cabin.of("ore9fir")
	check(kit.parts.has("load_garland") and bare.glows.size() + 2 == lit.glows.size(), "a string of lights lies on its dashboard, and two weak lights do for all its bulbs")
	lit.build(game.town.noise, game.town.plates)
	var tired := Electrics.new()
	tired.settle(750.0, {"fan": 2, "wipers": 2.0})
	lit.dim(tired)
	var string: ShaderMaterial = (lit.get_node("garland") as MeshInstance3D).material_override if (lit.get_node("garland") as MeshInstance3D).material_override else (lit.get_node("garland") as MeshInstance3D).get_active_material(0)
	check(tired.light < 0.5 and is_equal_approx(string.get_shader_parameter("power"), tired.light), "and it gets dimmer with the headlamps, at idle down to %.2f" % tired.light)
	bare.free()
	lit.free()
	var whip: Vector4 = kit.about.whip
	var near_whip := INF
	var lowest := INF
	for part: String in ["load_needles", "load_trim", "load_snow"]:
		for p: Vector3 in (kit.parts[part] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var up := p.y - whip.y
			var share := clampf(up / whip.w, 0.0, 1.0)
			var back := 0.17 * share * share * (3.0 - share) * 0.5 # as far as the wind of 100 km/h ever bends it, see whip_test.gd
			if up < whip.w:
				near_whip = minf(near_whip, Vector2(p.x - whip.x, maxf(0.0, p.z - whip.z - up * 0.032 - back)).length())
			if absf(p.x) < 0.5 and p.z < -0.6:
				lowest = minf(lowest, p.y)
	check(near_whip > 0.02, "the aerial swings %d mm clear of it" % roundi(near_whip * 1000.0))
	check(lowest > 1.24, "nothing hangs lower before the windscreen than %.2f m, where its sun strip ends" % lowest)
	var load := RoofLoad.new([] as Array[MeshInstance3D])
	for i in 600:
		load.tick(1.0 / 60.0, Vector2(2.0, -3.0), 20.0)
	check(load.kept == 1.0 and load.take() == 0.0 and load.swing.is_finite() and load.shiver > 0.1, "driving as usual leaves the snow where it is")
	load.tick(1.0 / 60.0, Vector2(0.0, -6.0), 20.0, 0.0, 6.0)
	check(load.kept < 0.8 and load.ahead == 1.0 and load.take() > 0.2 and load.take() == 0.0, "a crash throws some of it ahead, once")
	for i in 400:
		load.tick(0.2, Vector2(9.0, 9.0), 45.0, 1.0, 9.0)
	check(load.kept >= 0.0 and load.swing.length() <= RoofLoad.MOST and load.swing.is_finite(), "and there is never less than none")
	for i in 3100:
		load.tick(0.1, Vector2.ZERO, 0.0)
	check(load.kept == 1.0 and load.swing.length() < 0.01 and load.shiver < 0.01, "in five minutes it is white again, and stands still")


## The estate has the cabin, engine, wheels and front half of the Öre, at the same places, and a tail of its own.
func _estate() -> void:
	var usual := CarKit.of("ore", game.town.noise, game.town.plates)
	var kit := CarKit.of("tvaa", game.town.noise, game.town.plates)
	check(kit.parts.wheel == usual.parts.wheel and kit.low == usual.low and EngineVoice.of("tvaa") == EngineVoice.of("ore") and EngineVoice.of("tvaa"), "the estate shares wheel, height and engine with the saloon")
	var apart := 0.0
	for hub: String in ["wheel_fl", "wheel_fr", "wheel_bl", "wheel_br"]:
		apart = maxf(apart, (kit.places[hub] as Transform3D).origin.distance_to((usual.places[hub] as Transform3D).origin))
	var mine := (load("res://car/models/tvaa/inside.gltf") as PackedScene).instantiate()
	var theirs := (load("res://car/models/ore/inside.gltf") as PackedScene).instantiate()
	for one: String in ["steering", "shifter", "handbrake", "needle_speed", "mirror_inside", "pedal_gas"]:
		apart = maxf(apart, (mine.find_child(one, true, false) as Node3D).position.distance_to((theirs.find_child(one, true, false) as Node3D).position))
	check(apart < 0.0005, "and everything one holds is where it was (%.2f mm)" % (apart * 1000.0))
	var back: AABB = ((mine.find_child("glass_back", true, false) as MeshInstance3D).mesh as Mesh).get_aabb()
	check(back.end.z > 1.6 and back.size.z < 0.25, "its rear windows stand upright %.2f m behind the middle" % back.end.z)
	mine.free()
	theirs.free()
	var lamps: ArrayMesh = kit.parts.lamps_rear
	var box := AABB()
	for i in lamps.get_surface_count():
		if lamps.surface_get_material(i).resource_name == "lens_tail":
			for p: Vector3 in lamps.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				box = box.expand(p) if box.has_surface() else AABB(p, Vector3.ONE * 0.0001)
	check(box.size.y > 0.5 and box.end.y > 1.28 and box.end.x < 0.68, "its tail lamps are pylons, red from %.2f to %.2f m, and stay within the body" % [box.position.y, box.end.y])
	var fronts := ["ore", "ore9", "tvaa", "tvaa2"].map(func(which: String) -> bool:
		var some: Mesh = CarKit.of(which, game.town.noise, game.town.plates).parts.lamps_front
		return range(some.get_surface_count()).any(func(i: int) -> bool: return some.surface_get_material(i).resource_name == "lens_park") and absf(maxf(-some.get_aabb().position.x, some.get_aabb().end.x) - 0.778) < 0.004) # two of them have lost one
	check(not false in fronts, "all cars of our make wear the same front, with a lamp on each corner: %s" % [fronts])
	var whole := usual.parts.body as Mesh
	check((kit.parts.body as Mesh).get_aabb().end.z < whole.get_aabb().end.z and kit.about.has("tail") and kit.about.tail != usual.about.tail, "it is a little shorter than the saloon, and its light comes from its own lamps")




## The estate with branches: they lie on its rack, over the sledge, and cut into neither roof nor sledge.
func _loaded_estate() -> void:
	var plain := CarKit.of("tvaa", game.town.noise, game.town.plates)
	var kit := CarKit.of("tvaafir", game.town.noise, game.town.plates)
	check(["body", "doors", "glass", "wheel"].all(func(part: String) -> bool: return kit.parts[part] == plain.parts[part]) and kit.parts.has("load_garland") and CarKit.numbers("tvaafir").PRESS > 0.0, "the estate with branches is the estate itself, with lights on its dashboard")
	var top := {} # how high the car is, by centimetres
	for part: String in ["body", "doors"]:
		var mesh: ArrayMesh = kit.parts[part]
		for i in mesh.get_surface_count():
			for p: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if p.y > 1.2 and p.z > -0.4:
					var cell := Vector2i(floori(p.x * 100.0), floori(p.z * 100.0))
					top[cell] = maxf(top.get(cell, 0.0), p.y)
	var through := 0
	var lowest := INF
	var ends := [INF, -INF]
	for part: String in ["load_needles", "load_trim", "load_snow"]:
		for p: Vector3 in (kit.parts[part] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			lowest = minf(lowest, p.y)
			ends = [minf(ends[0], p.z), maxf(ends[1], p.z)]
			through += int(part == "load_needles" and p.y < top.get(Vector2i(floori(p.x * 100.0), floori(p.z * 100.0)), 0.0) - 0.002)
	check(through == 0, "%d corners of a needle are inside of the car" % through)
	check(ends[0] > -0.45 and ends[1] < 1.95 and lowest > 1.15, "they end behind the windscreen (%.2f) and do not hang before the rear doors (%.2f), at the sides down to %.2f m" % [ends[0], ends[1], lowest])


## The estate made ready for races: its bashed corner in front is part of the model, and the lamp in it gives no light to anybody.
func _one_lamp() -> void:
	var plain := CarKit.of("tvaa", game.town.noise, game.town.plates)
	var kit := CarKit.of("tvaa2", game.town.noise, game.town.plates)
	check(kit.parts.wheel == plain.parts.wheel and EngineVoice.of("tvaa2") == EngineVoice.of("tvaa") and CarKit.numbers("tvaa2").TORQUE == CarKit.numbers("tvaa").TORQUE and CarKit.numbers("tvaa2").MASS < CarKit.numbers("tvaa").MASS, "the racing estate has the estate's wheels and engine, and less to carry")
	var mine: ArrayMesh = kit.parts.lamps_front
	var sides := {}
	for i in mine.get_surface_count():
		var box := AABB(mine.surface_get_arrays(i)[Mesh.ARRAY_VERTEX][0], Vector3.ZERO)
		for p: Vector3 in mine.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			box = box.expand(p)
		sides[mine.surface_get_material(i).resource_name] = [box.position.x, box.end.x, (kit.dressed.lamps_front[i] as ShaderMaterial).get_shader_parameter("kind") if kit.dressed.lamps_front[i] is ShaderMaterial else null]
	check(sides.lens_head[1] < 0.0 and sides.lens_park[1] < 0.0 and sides.lens_dead[0] > 0.0 and sides.lens_dead[2] == Vector4.ZERO and sides.lens_turn[1] > 0.6, "nothing glows in the right lamp, and that side still blinks: %s" % [sides])
	var bashed := func(from: CarKit) -> float: # how far ahead the right corner reaches, less the left one
		var far := [-INF, -INF]
		var skin: ArrayMesh = from.parts.body
		for i in skin.get_surface_count():
			if skin.surface_get_material(i).resource_name == "paint_red":
				for p: Vector3 in skin.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					if absf(p.x) > 0.55 and p.y > 0.55 and p.y < 0.85:
						far[int(p.x > 0.0)] = maxf(far[int(p.x > 0.0)], -p.z)
		return far[1] - far[0]
	check(absf(bashed.call(plain)) < 0.003 and bashed.call(kit) < -0.05, "its right wing was pushed in by %d mm" % roundi(-1000.0 * bashed.call(kit)))
	var parent := Node3D.new()
	root.add_child(parent)
	var looks := ["tvaa", "tvaa2"].map(func(which: String) -> CarLook: return CarLook.new(game.town, parent, which, Color.WHITE, 0.5, null))
	check(looks[0]._front.size() == 2 and looks[1]._front.size() == 1 and (looks[1]._front[0] as Transform3D).origin.x < 0.0, "others see one light come towards them")
	check(looks[1]._beam.position.x < -0.5 and looks[0]._beam.position.x == 0.0 and is_equal_approx(looks[1]._strong * 2.0, looks[0]._strong), "which lights the road from the left, with half as much")
	parent.free()
	var on: Array = game.headlights.map(func(beam: SpotLight3D) -> bool: return beam.visible and beam.light_energy > 1.0)
	check(on == ([true, false] if game.car_id == "tvaa2" else [true, true]), "and whoever drives it has the left one only: %s" % [on])


## The estate with diodes: only its tail lamps are others. They go out for moments on the road and never while it stands.
func _mended_lamps() -> void:
	var plain := CarKit.of("tvaa", game.town.noise, game.town.plates)
	var kit := CarKit.of("tvaaled", game.town.noise, game.town.plates)
	check(plain.parts.keys().all(func(part: String) -> bool: return part in ["plate", "wheel_shade"] or (kit.parts[part] == plain.parts[part]) == (part != "lamps_rear")), "the estate with diodes is the estate itself but for its tail lamps")
	var names := range(kit.parts.lamps_rear.get_surface_count()).map(func(i: int) -> String: return kit.parts.lamps_rear.surface_get_material(i).resource_name)
	check(["lens_diode_tail", "lens_diode_brake", "lens_diode_turn", "lens_dead", "lens_reverse", "lens_number", "tape_blue"].all(func(one: String) -> bool: return one in names) and not "lens_tail" in names and not "lens_brake" in names, "their glass is gone but for the reversing lamp: %s" % [names])
	var box: AABB = kit.parts.lamps_rear.get_aabb()
	var old: AABB = plain.parts.lamps_rear.get_aabb()
	check(box.size.x < old.size.x + 0.02 and box.end.z < old.end.z + 0.01 and not CarKit.garlanded("tvaaled") and CarKit.garlanded("tvaafir"), "they stay where the old ones were, and bring no lights for the dashboard")
	var parent := Node3D.new()
	root.add_child(parent)
	var look := CarLook.new(game.town, parent, "tvaaled", Color.WHITE, 0.5, null)
	var out := [0, 0]
	for i in 6000:
		out[0] += int(look.contact(0.0, 1.0 / 60.0) < 0.5)
	for i in 6000:
		out[1] += int(look.contact(0.25, 1.0 / 60.0) < 0.5)
	check(out[0] == 0 and out[1] > 120 and out[1] < 900, "they are steady while it stands, and dark for %.1f%% of the time at 54 km/h" % (out[1] / 60.0))
	parent.free()


func _init() -> void:
	game = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	game.records = Records.new("user://records_cabin_test.cfg")
	game.map_id = GameMap.DEFAULT
	var wanted := Array(OS.get_cmdline_user_args()).filter(func(one: String) -> bool: return CarKit.DRIVEN.has(one))
	game.car_id = wanted[0] if wanted else "ore"
	root.add_child(game)
	for i in 2000:
		if game.ready_to_play:
			break
		await process_frame
	check(game.cabin.kind == game.car_id and game.player.MASS == CarKit.numbers(game.car_id).MASS and game.cabin.has_node("stickers") == game.cabin.kit.parts.has("stickers"), "%s: one sits in the car that was chosen" % game.car_id)
	check(game.cabin is OreCabin and Cabin.of("2105") is not OreCabin, "each car has its own cabin")
	check(CarKit.driven("ore") == "ore" and CarKit.driven("tank") == "2105" and CarKit.driven(7) == "2105" and CarKit.driven(null) == "2105", "nobody can bring a car that does not exist")
	cabin = game.cabin
	for id: String in CarKit.DRIVEN:
		check(CarKit.KINDS.has(id), "%s can be seen from outside too" % id)
	_dials()
	_wipers()
	_things()
	_electrics()
	_needle()
	_electrics_inside()
	_loose_lever()
	_driver()
	game.play("roam")
	await wait(0.5)
	var was := cabin.mileage
	var gears := {}
	var clutch := 0.0
	var gas := 0.0
	var fastest := 0.0
	var apart := 0.0
	Input.action_press("gas")
	for i in 60 * 8:
		await process_frame
		gears[game.player.model.gear] = cabin._lever
		clutch = maxf(clutch, absf(turned("pedal_clutch")))
		gas = maxf(gas, absf(turned("pedal_gas")))
		fastest = maxf(fastest, game.speed * 3.6)
		if i < 60 * 4: # later it may have met a snowbank
			apart = maxf(apart, absf(turned("needle_speed") - cabin.needle.off - OreCabin.needle_at(game.speed * 3.6 + cabin.needle.late)))
	check(fastest > 30.0 and apart < 6.0, "up to %.0f km/h the needle follows within %.1f degrees" % [fastest, apart])
	check(gears.size() >= 2 and clutch > 10.0 and gas > 10.0, "the lever went through %d gears, with clutch and gas pressed by %.0f and %.0f degrees" % [gears.size(), clutch, gas])
	check(cabin.mileage - was > 0.02 and cabin.mileage - was < 0.4, "the odometer counted %.0f m" % ((cabin.mileage - was) * 1000.0))
	Input.action_release("gas")
	Input.action_press("handbrake")
	await wait(0.6)
	check(lit("lens_brake_warn") > 0.4 and lit("lens_lamps") > 0.4 and lit("lens_beam") < 0.05 and turned("handbrake") > 15.0, "with the handbrake up its lamp burns, and that of the lights")
	Input.action_release("handbrake")
	await wait(0.6)
	check(lit("lens_brake_warn") < 0.05 and absf(turned("handbrake")) < 3.0, "and it goes out again")
	game.menu.open("cars")
	await process_frame
	var words: Array = game.menu._list.get_children().map(func(one: Control) -> String: return one.text if one is Button else "")
	check(words == CarKit.DRIVEN.values().map(func(one: Array) -> String: return one[0]) + ["Back"], "the menu offers every car: %s" % [words])
	_racing_version()
	_loaded_version()
	_estate()
	_loaded_estate()
	_one_lamp()
	_mended_lamps()
	done()
