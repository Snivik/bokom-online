extends Check
## The aerial of our own car: it swings, comes to rest, and stands where the shader looks for it.
##   godot --headless --path game -s res://tests/whip_test.gd


func _init() -> void:
	var whip := Whip.new()
	for i in 600:
		whip.tick(1.0 / 60.0, Vector2.ZERO, 0.0)
	check(whip.tip.length() < 0.001, "it stands still in a car that stands")
	whip.tick(1.0 / 60.0, Vector2.ZERO, 0.0, 0.6)
	var most := 0.0
	var turns := 0
	var before := 0.0
	for i in 60:
		whip.tick(1.0 / 60.0, Vector2.ZERO, 0.0)
		most = maxf(most, whip.tip.length())
		turns += int(whip.tip.y * before < 0.0)
		before = whip.tip.y
	check(most > 0.015 and most < 0.15, "a hole in the road makes it nod by %d mm" % roundi(most * 1000.0))
	check(turns in range(5, 8), "three times a second (%d half swings)" % turns)
	for i in 300:
		whip.tick(1.0 / 60.0, Vector2.ZERO, 0.0)
	check(whip.tip.length() < 0.002, "and it comes to rest")
	var back := 0.0
	var far := 0.0
	for i in 1200:
		whip.tick(1.0 / 60.0, Vector2.ZERO, 28.0)
		back += whip.tip.y / 1200.0
		far = maxf(far, whip.tip.length())
	check(back > 0.05 and back < 0.16 and far < Whip.MOST, "at 100 km/h the wind holds it %d mm back, %d at most" % [roundi(back * 1000.0), roundi(far * 1000.0)])
	whip = Whip.new()
	for i in 240:
		whip.tick(1.0 / 60.0, Vector2(-5.0, 0.0), 0.0)
	check(whip.tip.x < -0.005, "a bend to the right throws it to the left")
	var slow := Whip.new()
	for i in 200:
		slow.tick(0.2, Vector2(4.0, 0.0), 30.0, 0.5 if i % 9 == 0 else 0.0)
	check(slow.tip.is_finite() and slow.tip.length() <= Whip.MOST, "a slow computer does not shake it to pieces")
	for which: String in CarKit.DRIVEN:
		var about := CarKit.facts(which)
		if not about.has("whip"):
			continue
		var scene: Node = (load("res://car/models/%s/car.gltf" % CarKit.model(which)) as PackedScene).instantiate()
		var body: MeshInstance3D = scene.find_child("body", true, false)
		var foot := Vector3(about.whip.x, about.whip.y, about.whip.z)
		var long: float = about.whip.w
		var highest := 0.0
		var others := 0
		for i in body.mesh.get_surface_count():
			for p: Vector3 in body.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var up := p - foot
				if up.y > 0.02 and Vector2(up.x, up.z - up.y * 0.032).length() < 0.006: # as in the shader
					highest = maxf(highest, up.y)
					others += int(body.mesh.surface_get_material(i).resource_name != "chrome")
		check(absf(highest - long) < 0.004, "%s: the shader finds the rod up to its tip (%d of %d mm)" % [which, roundi(highest * 1000.0), roundi(long * 1000.0)])
		check(others == 0, "%s: and bends nothing else" % which)
		scene.free()
	done()
