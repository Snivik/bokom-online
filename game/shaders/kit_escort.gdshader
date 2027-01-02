shader_type spatial;
render_mode cull_disabled;
// The cars of KitEscort: kit_car.gdshader for paint that is washed every day. It keeps
// the same pictures, the same instance values and the same snow; what differs is polish,
// chrome that is metal, salt at the sills, whiter lamps, and a bonnet still warm from the drive.

instance uniform vec4 own_paint : instance_index(0) = vec4(-1.0); // for single cars: paint, dirt
instance uniform vec3 own_lamps : instance_index(1) = vec3(0.0); // brightness: headlamps, tail lamps, indicators
instance uniform vec4 own_state : instance_index(2) = vec4(0.0); // snow, plate, seed, lit
instance uniform vec2 own_range : instance_index(3) = vec2(0.0, 9999.0); // drawn between these distances from the eye
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float mud = 0.6; // height the salt reaches, metres
uniform float wash = 0.012; // light of the whole town on the paint
uniform float cowl = -1.0; // z where the bonnet ends
uniform vec3 lamp_tint = vec3(0.80, 0.91, 1.0);
uniform float lamp_gain = 1.15;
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
	float swept = clamp(-UV2.y, 0.0, 1.0) * smoothstep(0.62, 0.50, state.x);
	float lying = textureLod(noise, bed.xz * 0.45, 0.0).r;
	float warm = smoothstep(cowl + 0.15, cowl - 0.15, VERTEX.z) * smoothstep(0.6, 0.3, state.x);
	thick = CUSTOM0.w * state.x * (0.72 + 0.55 * lying) * (1.0 - swept) * (1.0 - 0.85 * warm);
	VERTEX.y += thick;
	bed.y += thick;
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (away < own_range.x || away >= own_range.y) VERTEX = vec3(0.0);
	NORMAL = normalize(mix(NORMAL, CUSTOM0.xyz, smoothstep(0.0, 0.05, thick)));
}

void fragment() {
	vec3 c;
	vec3 how;
	if (UV2.y > 0.5 && UV2.y < 1.5) {
		c = texture(plates, vec2(UV.x, (UV.y + floor(fract(state.y) * 8.0)) / 10.0)).rgb * 0.8;
		how = vec3(0.0, 0.45, 0.0);
	} else {
		c = texture(colour, UV).rgb;
		how = texture(finish, UV).rgb;
	}
	float glass = smoothstep(0.90, 0.97, how.g);
	float chrome = (1.0 - how.r) * (1.0 - how.b) * smoothstep(0.72, 0.80, how.g) * smoothstep(0.30, 0.45, c.g);

	vec3 base = mix(c, c * paint.rgb, how.r);
	float rough = mix(0.92, 0.05, how.g);
	float big = texture(noise, local.zy * 0.42 + state.z * 7.0 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 2.6 + local.x * 1.3 + state.z * 3.0).r;
	float streak = texture(noise, vec2(local.z * 0.30 + state.z, local.y * 2.4)).r; // drawn out by the wind

	// Dried salt: pale at the sills and behind the wheels, a veil on the tail, nearly nothing above.
	float rear = smoothstep(0.35, 0.95, local_normal.z);
	float low = smoothstep(mud, mud * 0.30, local.y + (big - 0.5) * mud * 0.5 + (streak - 0.5) * mud * 0.35);
	float film = paint.a * clamp(low * (0.45 + 0.60 * fine) + rear * (0.08 + 0.36 * big) + 0.07 * big, 0.0, 1.0);
	if (UV2.y > 5.5) film = paint.a * (0.05 + 0.22 * fine); // a wheel
	film *= mix(1.0, 0.5, glass) * (UV2.x > 0.0 ? 0.0 : 1.0) * (how.g < 0.03 ? 0.4 : 1.0);
	base = mix(base, vec3(0.170, 0.165, 0.158), film * 0.75);
	rough = mix(rough, 0.85, film);
	chrome *= 1.0 - film;

	float up = normalize(local_normal).y;
	vec3 facing = abs(normalize(local_normal));
	vec2 flat_place = facing.y > 0.55 ? bed.xz : (facing.x > facing.z ? bed.zy : bed.xy);
	float grain = texture(noise, flat_place * 2.1).r;
	float snow = smoothstep(0.004, 0.020, thick + (grain - 0.5) * min(0.022, thick * 1.5));
	float dust = state.x * smoothstep(0.35, 0.80, up + (grain - 0.5) * 0.5) * (1.0 + min(UV2.y, 0.0));
	float stuck = state.x * (1.0 - step(5.5, UV2.y)) * smoothstep(1.00, 1.34, big * 0.62 + fine * 0.55 + low * 0.42) * (1.0 - smoothstep(0.7, 1.0, abs(up)));
	float frost = glass * smoothstep(0.25, 0.7, state.x) * (0.30 + 0.70 * smoothstep(0.35, 0.65, big * 0.6 + fine * 0.4));
	snow = max(snow, max(dust * 0.9, max(stuck * 0.8, frost * 0.75)));
	if (UV2.x > 0.0) snow = 0.0;

	vec3 white = vec3(0.70, 0.73, 0.78) * (0.86 + 0.28 * grain);
	ALBEDO = mix(base, white, snow);
	ROUGHNESS = mix(rough, 0.92, snow);
	METALLIC = 0.75 * chrome * (1.0 - snow);
	SPECULAR = mix(0.5 + 0.35 * how.r * (1.0 - film), 0.25, snow);
	CLEARCOAT = how.r * (1.0 - snow) * (1.0 - film);
	CLEARCOAT_ROUGHNESS = 0.05;

	float red = step(c.g * 2.2, c.r) * step(0.02, c.r);
	float amber = (1.0 - red) * step(c.b * 1.8, c.g) * step(c.g * 1.1, c.r);
	float clear = 1.0 - max(red, amber);
	float ahead = step(local.z, 0.0);
	vec3 lit = lamp_tint * lamp_gain * clear * ahead * power.x * dot(c, vec3(0.6));
	lit += vec3(1.0, 0.03, 0.015) * red * (1.0 - ahead) * power.y * (0.3 + c.r);
	lit += vec3(1.0, 0.36, 0.03) * amber * power.z;
	EMISSION = lit * how.b * (1.0 - film * 0.6) * (1.0 - snow);
	EMISSION += ALBEDO * wash + vec3(0.10, 0.004, 0.003) * red * how.b; // lamp glass throws a little back even when it is off
}
