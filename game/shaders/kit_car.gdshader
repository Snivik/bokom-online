shader_type spatial;
render_mode cull_disabled;
// Not TIME: with that and "discard" the engine redraws the shadows of every lamp near this in every frame.
global uniform float now;
// Vehicles of KitVehicles. One picture per kind holds every panel, lamp and wheel;
// a second one says how it is made: red takes the paint, green is smooth (1 is
// window glass), blue is a lamp glass. Snow lifts the skin itself, so a buried
// car has a real white loaf on it.

instance uniform vec4 own_paint : instance_index(0) = vec4(-1.0); // for single cars: paint, dirt
instance uniform vec3 own_lamps : instance_index(1) = vec3(0.0); // brightness: headlamps, tail lamps, indicators
instance uniform vec4 own_state : instance_index(2) = vec4(0.0); // snow, plate, seed, lit
instance uniform vec2 own_range : instance_index(3) = vec2(0.0, 9999.0); // drawn between these distances from the eye
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float hollow = 0.0; // 1: windows are holes and the back of the skin is a lit saloon
uniform vec3 inside : source_color = vec3(1.0, 0.86, 0.64);
uniform float mud = 0.8; // height the road dirt reaches, metres
uniform float wash = 0.012; // light of the whole town on the paint
uniform vec2 sign_step = vec2(0.0); // from one route board to the next in the picture
varying flat vec4 paint;
varying flat vec4 state;
varying flat vec3 power;
varying float thick;
varying vec3 local;
varying vec3 local_normal;
varying vec3 bed; // where on the car snow lies. Not where on the map: the pattern would run through it as the car drives, and flicker

void vertex() {
	bool single = own_paint.r >= 0.0;
	paint = single ? own_paint : COLOR;
	state = single ? own_state : INSTANCE_CUSTOM;
	power = own_lamps + vec3(9.0, 4.0, 0.0) * state.w;
	local = VERTEX;
	local_normal = NORMAL;
	bed = VERTEX + fract(state.z * vec3(3.7, 0.0, 9.1)) * 20.0;
	// Drivers sweep their windows, unless the car has stood for days.
	float swept = clamp(-UV2.y, 0.0, 1.0) * smoothstep(0.62, 0.50, state.x);
	float lying = textureLod(noise, bed.xz * 0.45, 0.0).r;
	thick = CUSTOM0.w * state.x * (0.72 + 0.55 * lying) * (1.0 - swept);
	VERTEX.y += thick;
	bed.y += thick;
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (away < own_range.x || away >= own_range.y) VERTEX = vec3(0.0);
	NORMAL = normalize(mix(NORMAL, CUSTOM0.xyz, smoothstep(0.0, 0.05, thick)));
}

float grain_side(vec3 at) {
	return texture(noise, at.zy * 4.7 + at.x * 2.9).r;
}

void fragment() {
	vec2 uv = UV;
	vec3 c;
	vec3 how;
	if (UV2.y > 0.5 && UV2.y < 1.5) {
		c = texture(plates, vec2(UV.x, (UV.y + floor(fract(state.y) * 8.0)) / 10.0)).rgb * 0.8;
		how = vec3(0.0, 0.45, 0.0);
	} else {
		if (UV2.y > 1.5 && UV2.y < 2.5) uv += sign_step * floor(fract(state.z) * 4.0);
		c = texture(colour, uv).rgb;
		how = texture(finish, uv).rgb;
	}
	float glass = smoothstep(0.90, 0.97, how.g);
	bool behind = !FRONT_FACING;
	if (hollow > 0.5 && glass > 0.5) discard;

	vec3 base = mix(c, c * paint.rgb, how.r);
	float rough = mix(0.92, 0.05, how.g);
	float big = texture(noise, local.zy * 0.42 + state.z * 7.0 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 2.6 + local.x * 1.3 + state.z * 3.0).r;

	// Winter film: thick behind the wheels and on the tail, thin everywhere.
	float rear = smoothstep(0.35, 0.95, local_normal.z);
	float low = smoothstep(mud, mud * 0.22, local.y + (big - 0.5) * mud * 0.75);
	float film = paint.a * clamp(low * (0.62 + 0.6 * fine) + rear * (0.38 + 0.60 * big) + 0.16 * big, 0.0, 1.0);
	film *= mix(1.0, 0.55, glass) * (UV2.x > 0.0 ? 0.15 : 1.0) * (how.g < 0.03 ? 0.4 : 1.0);
	base = mix(base, vec3(0.098, 0.090, 0.081), film * 0.85);
	rough = mix(rough, 0.88, film);

	// Snow: the loaf, a dusting on every ledge, and what the wind stuck to the sides.
	float up = normalize(local_normal).y;
	vec3 facing = abs(normalize(local_normal));
	vec2 flat_place = facing.y > 0.55 ? bed.xz : (facing.x > facing.z ? bed.zy : bed.xy);
	float grain = texture(noise, flat_place * 2.1).r;
	float snow = smoothstep(0.004, 0.020, thick + (grain - 0.5) * min(0.022, thick * 1.5));
	float dust = state.x * smoothstep(0.35, 0.80, up + (grain - 0.5) * 0.5) * step(local.y, 90.0) * (1.0 + min(UV2.y, 0.0));
	float ground = smoothstep(mud * 0.75, 0.15, local.y);
	float stuck = state.x * smoothstep(1.00, 1.34, big * 0.62 + grain_side(local) * 0.55 + ground * 0.42) * (1.0 - smoothstep(0.7, 1.0, abs(up)));
	float frost = glass * smoothstep(0.25, 0.7, state.x) * (0.30 + 0.70 * smoothstep(0.35, 0.65, big * 0.6 + fine * 0.4));
	snow = max(snow, max(dust * 0.9, max(stuck * 0.8, frost * 0.75)));
	if (UV2.x > 0.0) snow = 0.0;

	vec3 white = vec3(0.70, 0.73, 0.78) * (0.86 + 0.28 * grain);
	ALBEDO = mix(base, white, snow);
	ROUGHNESS = mix(rough, 0.92, snow);
	SPECULAR = mix(0.5, 0.25, snow);
	CLEARCOAT = how.r * (1.0 - snow) * (1.0 - film) * 0.7;
	CLEARCOAT_ROUGHNESS = 0.08;

	float red = step(c.g * 2.2, c.r) * step(0.02, c.r);
	float amber = (1.0 - red) * step(c.b * 1.8, c.g) * step(c.g * 1.1, c.r);
	float clear = 1.0 - max(red, amber);
	float ahead = step(local.z, 0.0);
	vec3 lit = vec3(1.0, 0.94, 0.84) * clear * ahead * power.x * dot(c, vec3(0.6));
	lit += vec3(1.0, 0.03, 0.015) * red * (1.0 - ahead) * power.y * (0.3 + c.r);
	lit += vec3(1.0, 0.36, 0.03) * amber * power.z;
	EMISSION = lit * how.b * (1.0 - film * 0.6) * (1.0 - snow);
	EMISSION += ALBEDO * wash;
	if (UV2.x > 0.0) {
		ALBEDO *= 0.15;
		// Own light: signs, beacons, and the saloon with its lamps along the ceiling.
		float from_top = hollow > 0.5 ? 0.55 + 0.45 * normalize(local_normal).y : 1.0;
		EMISSION = base * UV2.x * mix(vec3(1.0), inside * from_top, step(how.b, 0.5) * hollow);
		if (UV2.y > 2.5) EMISSION *= 0.04 + smoothstep(-0.2, 0.2, sin(now * 8.8 + local.x * 9.0));
	}
	if (hollow > 0.5 && behind && UV2.x <= 0.0) {
		float strip = smoothstep(0.16, 0.10, abs(abs(local.x) - 0.62)) * step(2.4, local.y);
		ALBEDO = vec3(0.07);
		ROUGHNESS = 0.7;
		CLEARCOAT = 0.0;
		EMISSION = inside * (0.26 + 0.42 * smoothstep(0.4, 2.6, local.y) + strip * 3.5);
	}
}
