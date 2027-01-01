class_name DiscLight
extends Node3D
## What a compact disc on a string throws about the car: for every lamp that shines on it a white spot, with the hole of the
## disc in the middle, and a ring of rainbow round that. As it turns, they run across the roof, the doors and your sleeves.
## The disc is this node: its playing side looks along its own Z.

const TRACK := 1600.0 # nanometres from groove to groove
const WAVES := {"b": 455.0, "g": 540.0, "r": 610.0} # and those of the light
const HALF := deg_to_rad(28.0) # half the angle of the picture that is thrown
const SPOT := Vector2(0.0075, 0.039) / 0.65 # the hole and the rim of the disc, as big as they arrive on something 65 cm away
const PRINTED := 0.22 # what the side with the label throws back
const AT_ONCE := 2 # lamps
const ENERGY := 8.0

var _lights: Array[SpotLight3D] = []

static var _picture: ImageTexture


func _init() -> void:
	for i in AT_ONCE:
		var light := SpotLight3D.new()
		light.light_projector = picture()
		light.spot_angle = rad_to_deg(HALF)
		light.spot_angle_attenuation = 0.05 # the picture fades by itself
		light.spot_range = 2.6
		light.spot_attenuation = 0.6
		light.light_specular = 0.2
		light.light_cull_mask = Cabin.INSIDE
		light.layers = Cabin.INSIDE
		light.light_volumetric_fog_energy = 0.0
		light.shadow_enabled = true # without it Godot throws no picture
		light.shadow_caster_mask = 1 << 19 # but nothing is on this layer, so it draws none
		light.visible = false
		light.top_level = true
		add_child(light)
		_lights.append(light)


## `lamps` holds what shines into the car: where in the world each one is, and its colour times its strength.
func throw(lamps: Array) -> void:
	var at := global_position
	var out := global_basis.z.normalized()
	var them := []
	for lamp: Array in lamps:
		var to: Vector3 = ((lamp[0] as Vector3) - at).normalized()
		var faces := out.dot(to)
		var colour: Vector3 = lamp[1]
		var much := absf(faces) * (1.0 if faces > 0.0 else PRINTED) * maxf(colour.x, maxf(colour.y, colour.z))
		if much > 0.002:
			them.append([much, out * 2.0 * faces - to, colour])
	them.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var rest: float = them[AT_ONCE][0] if them.size() > AT_ONCE else 0.0 # so that nothing jumps when another lamp takes over
	for i in AT_ONCE:
		var light := _lights[i]
		light.visible = i < them.size() and them[i][0] > rest
		if not light.visible:
			continue
		var way: Vector3 = them[i][1]
		var colour: Vector3 = them[i][2]
		colour /= maxf(colour.x, maxf(colour.y, colour.z))
		light.look_at_from_position(at, at + way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
		light.light_color = Color(colour.x, colour.y, colour.z)
		light.light_energy = ENERGY * minf(them[i][0] - rest, 1.6)


## How far from the middle of the picture, 0 to 1, light of this wave length arrives.
static func ring(wave: float) -> float:
	return tan(asin(wave / TRACK)) / tan(HALF)


static func picture() -> ImageTexture:
	if _picture:
		return _picture
	const SIZE := 256
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var hole := SPOT.x / tan(HALF)
	var rim := SPOT.y / tan(HALF)
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / (SIZE * 0.5) - Vector2.ONE
			var far := p.length()
			var spot := smoothstep(rim + 0.018, rim - 0.018, far) * smoothstep(hole - 0.014, hole + 0.014, far)
			var round := p.angle()
			var streaks := 0.62 + 0.24 * sin(round * 3.0 + 0.7) + 0.14 * sin(round * 7.0 + 2.1) # no disc is quite flat
			var ends := smoothstep(1.0, 0.93, far)
			var tone := Color.BLACK
			for channel: String in WAVES:
				var off := (far - ring(WAVES[channel])) / 0.10
				tone[{"r": 0, "g": 1, "b": 2}[channel]] = clampf(spot + 0.65 * streaks * exp(-off * off) * ends, 0.0, 1.0)
			image.set_pixel(x, y, tone)
	image.generate_mipmaps()
	_picture = ImageTexture.create_from_image(image)
	return _picture
