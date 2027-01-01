class_name SnowSpray
extends Node3D
## Powder thrown up by the driven wheels and by hitting a snowbank.

var material: ShaderMaterial
var wheels: Array[GPUParticles3D] = []
var bank: GPUParticles3D
var bursts: Array[GPUParticles3D] = [] # one-off splashes, used in turn
var plumes := {} # CarLook -> what its wheels throw up
var next_burst := 0


func _emitter(amount: int, life: float, size: Vector2, spread: float, speed: Vector2, strength: float) -> GPUParticles3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = material
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.16
	how.direction = Vector3(0, 0.45, 1)
	how.spread = spread
	how.initial_velocity_min = speed.x
	how.initial_velocity_max = speed.y
	how.gravity = Vector3(0.5, -2.6, 0.2)
	how.damping_min = 1.2
	how.damping_max = 2.4
	how.angular_velocity_min = -60.0
	how.angular_velocity_max = 60.0
	how.scale_min = size.x
	how.scale_max = size.y
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.22))
	grow.add_point(Vector2(1, 1.0))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	how.scale_curve = grow_texture
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.4, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, strength), Color(1, 1, 1, strength * 0.5), Color(1, 1, 1, 0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	how.color_ramp = fade_texture
	var node := GPUParticles3D.new()
	node.amount = amount
	node.lifetime = life
	node.process_material = how
	node.draw_pass_1 = quad
	node.local_coords = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 16, 80))
	node.amount_ratio = 0.0
	add_child(node)
	return node


func build(town: Town) -> void:
	material = town.shader("powder", {"noise": town.noise})
	for x: float in [-0.74, 0.74]:
		var wheel := _emitter(90, 1.3, Vector2(0.7, 1.9), 22.0, Vector2(2.0, 5.5), 0.34)
		wheel.position = Vector3(x, 0.16, 1.62)
		wheels.append(wheel)
	for i in 6:
		var burst := _emitter(150, 1.0, Vector2(0.35, 1.25), 55.0, Vector2(2.0, 6.5), 0.95)
		burst.one_shot = true
		burst.explosiveness = 0.86
		burst.emitting = false
		burst.amount_ratio = 1.0
		burst.top_level = true
		(burst.process_material as ParticleProcessMaterial).gravity = Vector3(0, -7.5, 0)
		bursts.append(burst)
	bank = _emitter(130, 1.1, Vector2(0.6, 1.8), 42.0, Vector2(1.5, 6.0), 0.55)


## The snow that rolls along the blade of a plough and flies off at its right end.
func _wave() -> GPUParticles3D:
	var wave := _emitter(420, 1.0, Vector2(0.5, 1.7), 16.0, Vector2(3.5, 8.0), 0.34)
	var how: ParticleProcessMaterial = wave.process_material
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(1.7, 0.3, 0.15)
	how.direction = Vector3(0.9, 0.32, -0.6)
	how.gravity = Vector3(0.3, -5.0, 0.2)
	# And what the brush whirls up: a thin low cloud that hangs behind the truck, in the light of its lamps.
	var mist := _emitter(70, 1.5, Vector2(0.8, 2.4), 40.0, Vector2(0.5, 2.4), 0.20)
	mist.reparent(wave, false)
	mist.transform = Transform3D(Basis(Vector3.UP, 0.27), Vector3(0, -0.1, 0)) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 7.2))
	(mist.process_material as ParticleProcessMaterial).emission_sphere_radius = 0.9
	(mist.process_material as ParticleProcessMaterial).gravity = Vector3(0.3, -0.5, 0.2)
	return wave


## What a racer throws up: a white wall as high as its roof that hides it from whoever is right behind.
func _wall() -> GPUParticles3D:
	var wall := _emitter(160, Wake.LASTS, Vector2(1.3, 2.7), 24.0, Vector2(0.8, 3.0), 0.80)
	var how: ParticleProcessMaterial = wall.process_material
	how.inherit_velocity_ratio = 0.5 # the car pulls it along, or at speed it would lie on the road behind you
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.0))
	(how.scale_curve as CurveTexture).curve = grow
	return wall


## Slush thrown up at a spot in the world, carried along by whatever hit it.
func splash(at: Vector3, carried: Vector3, strength: float, size := 1.0) -> void:
	var burst := bursts[next_burst]
	next_burst = (next_burst + 1) % bursts.size()
	var how: ParticleProcessMaterial = burst.process_material
	var throw := Vector3(0, 2.2 + 2.6 * strength, 0) + carried * 0.45
	how.direction = throw.normalized()
	how.spread = rad_to_deg(atan2(2.0 + 2.5 * strength, throw.length()))
	how.initial_velocity_min = throw.length() * 0.6
	how.initial_velocity_max = throw.length() * 1.25
	how.scale_min = 0.35 * size
	how.scale_max = (0.6 + 0.9 * strength) * size
	burst.global_position = at
	burst.restart()


## Snow from the roof of a car: in lumps and powder, over the edge that it was thrown to.
func shed(pose: Transform3D, carried: Vector3, load: RoofLoad) -> void:
	var much := load.take()
	if much > 0.0:
		splash(pose * Vector3(randf_range(-0.4, 0.4), 1.65, 0.1 - 0.75 * load.ahead), carried * 2.0, clampf(much * 2.0, 0.0, 0.7), 0.5)


## A car goes into a snowbank with its nose: snow bursts up in front of it and falls on its bonnet.
func bury(pose: Transform3D, carried: Vector3, hard: float) -> void:
	for x: float in [-0.55, 0.55]:
		splash(pose * Vector3(x, 0.55, -2.0), carried * 0.5, 0.5 + 1.1 * hard)
	splash(pose * Vector3(0.0, 0.8, -1.7), carried * 0.35, 0.4 + 0.9 * hard)


## Or with its tail: a high plume behind it, to the side of the bank.
func thump(pose: Transform3D, carried: Vector3, side: float, hard: float) -> void:
	for z: float in [1.5, 2.1]:
		splash(pose * Vector3(0.9 * side, 0.4, z), carried * 0.6, 0.5 + 1.2 * hard)


const MIST := 45.0 # metres from which the thin cloud of a brush is not seen: it is large and see-through, so it is dear


## The cloud of powder that follows every moving car. `others` holds pairs of
## a CarLook and what moves it.
func follow_traffic(others: Array, eye: Vector3) -> void:
	for look: CarLook in plumes.keys():
		if not is_instance_valid(look.node) or look.node.is_queued_for_deletion():
			plumes[look].queue_free()
			plumes.erase(look)
	for pair: Array in others:
		var look: CarLook = pair[0]
		var near := look.node.global_position.distance_to(eye) < 75.0
		if near and not plumes.has(look):
			var plume := _wave() if pair[1].get("blade") else _wall() if pair[1].get("races") else _emitter(140, Wake.LASTS, Vector2(0.7, 2.3), 34.0, Vector2(0.8, 3.0), 0.42)
			plume.top_level = true
			plumes[look] = plume
		if plumes.has(look):
			var plume: GPUParticles3D = plumes[look]
			var hangs := near or look.node.global_position.distance_to(eye) < 100.0 # what is in the air comes down first
			if plume.visible != hangs: # or it would be reckoned for as long as its car is out there
				plume.visible = hangs
				if hangs:
					plume.restart()
			if not hangs:
				continue
			if pair[1].get("blade"):
				plume.global_transform = look.node.global_transform * Transform3D(Basis(Vector3.UP, -0.27), Vector3(0.25, 0.4, -4.3))
				plume.amount_ratio = Wake.thrown(pair[1]) if near else 0.0
				var mist: GPUParticles3D = plume.get_child(0)
				mist.amount_ratio = plume.amount_ratio
				mist.visible = look.node.global_position.distance_squared_to(eye) < MIST * MIST
				if look.work:
					look.work.pushes = pair[1].pushes
				continue
			plume.global_transform = look.node.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 2.0))
			var sliding := Wake.sliding(pair[1])
			var how: ParticleProcessMaterial = plume.process_material
			how.emission_sphere_radius = 0.6 + 0.3 * sliding
			how.initial_velocity_max = 3.0 + 3.5 * sliding
			plume.amount_ratio = Wake.thrown(pair[1]) / (Wake.MOST if pair[1].get("races") else 1.0) if near else 0.0 # what lands on your glass comes from the same number


## Call every frame. `pose` is the car's placement; amounts run from 0 to 1.
func update(pose: Transform3D, wheel_amount: float, bank_amount: float, in_bank: Snowbank, velocity: Vector3) -> void:
	global_transform = pose
	material.set_shader_parameter("cabin_inverse", pose.affine_inverse())
	for wheel in wheels:
		wheel.amount_ratio = clampf(wheel_amount, 0.0, 1.0)
	bank.amount_ratio = clampf(bank_amount, 0.0, 1.0)
	bank.position = Vector3(0.95 * in_bank.side, 0.45, -1.7 if in_bank.nose >= in_bank.tail else 1.8)
	var how: ParticleProcessMaterial = bank.process_material
	how.direction = Vector3(-0.35 * in_bank.side, 0.9, 0.15)
	how.initial_velocity_max = clampf(2.5 + velocity.length() * 0.22, 2.5, 9.0)
