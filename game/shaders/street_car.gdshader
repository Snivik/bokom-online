shader_type spatial;
render_mode cull_disabled;
// The street cars of StreetCars: everything but their window glass. A corner's u says what it is made of: a number in the table
// game/car/street/stuff.json, made by tools/car/blender/street.py. Its whole part picks: 0 is always there, 1 to 3 are three
// kinds of rim, 4 to 6 three grilles, 7 to 9 three ways the headlamps are filled, and each car shows one of each.

instance uniform vec4 own_paint : instance_index(0) = vec4(-1.0); // for single cars: paint, dirt
instance uniform vec3 own_lamps : instance_index(1) = vec3(0.0); // brightness: headlamps, tail lamps, indicators; those below 0 only on the left, above 50 only on the right
instance uniform vec4 own_state : instance_index(2) = vec4(0.0); // snow, plate, seed, lit
instance uniform vec2 own_range : instance_index(3) = vec2(0.0, 9999.0); // drawn between these distances from the eye
uniform vec4 tone[64]; // colour, and how much of it is the car's own paint
uniform vec4 how[64]; // roughness, metal, what makes it shine, and 1 if it is out in the weather
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float mud = 0.75; // height the road dirt reaches, metres
uniform float swell = 0.0; // how high snow lies on a mesh that has no snow of its own
uniform float wheel = 0.0; // 1: this is a wheel, whose middle is its origin
uniform float wash = 0.012; // light of the whole town on the paint
#ifdef PRINTED // the light lorries: LightLorries puts this word before the code
#include "res://shaders/printed.gdshaderinc"
#endif
const int SNOW = 29;
const int SWEPT = 33; // snow on a windscreen
const int PLATE = 30; // and 31, the front one
const int COAT = 22; // to 24: what people wear
const vec3 COATS[6] = vec3[6](vec3(0.030, 0.042, 0.085), vec3(0.150, 0.028, 0.026), vec3(0.085, 0.090, 0.072), vec3(0.028, 0.028, 0.030), vec3(0.120, 0.085, 0.050), vec3(0.16, 0.165, 0.17));
varying flat vec4 paint;
varying flat vec4 state;
varying flat vec3 power;
varying flat int stuff;
varying vec3 local;
varying vec3 local_normal;
varying vec3 bed; // where on the car snow lies, and not where on the map: the pattern would run through it as the car drives

void vertex() {
	bool single = own_paint.r >= 0.0;
	paint = single ? own_paint : COLOR;
	state = single ? own_state : INSTANCE_CUSTOM;
	power = own_lamps + vec3(9.0, 4.0, 0.0) * state.w;
	int picked = int(UV.x);
	stuff = int(fract(UV.x) * 64.0);
	local = VERTEX;
	local_normal = NORMAL;
	bed = VERTEX + fract(state.z * vec3(3.7, 0.0, 9.1)) * 20.0;
	bool gone = false;
	if (picked > 0) {
		int group = (picked - 1) / 3;
		gone = int(fract(state.z * (17.31 + float(group) * 9.77)) * 2.999) != (picked - 1) % 3;
	}
	if (stuff == SNOW || stuff == SWEPT) {
		float lying = textureLod(noise, bed.xz * 0.45, 0.0).r;
		float deep = UV.y * state.x * (0.72 + 0.55 * lying);
		// Drivers sweep their windows, unless the car has stood for days.
		if (stuff == SWEPT) deep *= smoothstep(0.50, 0.62, state.x);
		VERTEX.y += deep;
		bed.y += deep;
		gone = gone || state.x < 0.06;
	} else {
		VERTEX.y += swell * state.x * how[stuff].w * smoothstep(0.55, 0.9, NORMAL.y) * step(0.55, VERTEX.y);
	}
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (gone || away < own_range.x || away >= own_range.y) VERTEX = vec3(0.0);
}

void fragment() {
	vec4 c = tone[stuff];
	vec4 h = how[stuff];
	int shines = int(h.z + 0.5);
	float outside = h.w;
	vec3 base = c.rgb * mix(vec3(1.0), paint.rgb, c.a);
	float rough = h.x;
	if (stuff == PLATE || stuff == PLATE + 1)
		base = texture(plates, vec2(UV2.x, (UV2.y + floor(fract(state.y) * 8.0)) / 10.0)).rgb * 0.8;
	if (stuff >= COAT && stuff < COAT + 3)
		base = COATS[int(fract(state.z * (31.7 + float(stuff) * 5.3)) * 5.999)];

#ifdef PRINTED
	vec4 foil;
	float written = print_on(stuff, UV2, local_normal, state.y, paint.rgb, base, foil);
#endif
	float big = texture(noise, local.zy * 0.42 + state.z * 7.0 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 2.6 + local.x * 1.3 + state.z * 3.0).r;
	// Winter film: thick behind the wheels and on the tail, thin everywhere.
	vec3 flat_normal = normalize(local_normal);
	float rear = smoothstep(0.35, 0.95, flat_normal.z);
	float low = mix(smoothstep(mud, mud * 0.22, local.y + (big - 0.5) * mud * 0.75), 0.45, wheel);
	float film = paint.a * clamp(low * (0.62 + 0.6 * fine) + rear * (0.30 + 0.50 * big) * (1.0 - wheel) + 0.16 * big, 0.0, 1.0) * outside;
#ifdef PRINTED
	film = mix(grime(film, state.y, flat_normal, big, fine, outside * (1.0 - wheel)), 0.06, written) * (1.0 - foil.a);
#endif
	base = mix(base, vec3(0.098, 0.090, 0.081), film * 0.85);
	rough = mix(rough, 0.88, film);

	// Snow: what lies, a dusting on every ledge, and what the wind stuck to the sides.
	float up = flat_normal.y;
	vec3 facing = abs(flat_normal);
	vec2 flat_place = facing.y > 0.55 ? bed.xz : (facing.x > facing.z ? bed.zy : bed.xy);
	float grain = texture(noise, flat_place * 2.1).r;
	bool lies = stuff == SNOW || stuff == SWEPT;
	float dust = state.x * smoothstep(0.35, 0.80, up + (grain - 0.5) * 0.5);
	float ground = smoothstep(mud * 0.75, 0.15, local.y) * (1.0 - wheel);
	float side_grain = texture(noise, local.zy * 4.7 + local.x * 2.9).r;
	float stuck = state.x * smoothstep(1.00, 1.34, big * 0.62 + side_grain * 0.55 + ground * 0.42) * (1.0 - smoothstep(0.7, 1.0, abs(up)));
	float snow = lies ? 1.0 : max(dust * 0.9, stuck * 0.8) * step(0.5, outside) * (1.0 - wheel * 0.7);
	vec3 white = vec3(0.70, 0.73, 0.78) * (0.86 + 0.28 * grain);
	ALBEDO = mix(base, white, snow);
	ROUGHNESS = mix(rough, 0.92, snow);
	METALLIC = h.y * (1.0 - snow) * (1.0 - film);
	SPECULAR = mix(0.5, 0.25, snow);
	CLEARCOAT = c.a * (1.0 - snow) * (1.0 - film) * 0.7;
	CLEARCOAT_ROUGHNESS = 0.06;

	float side = power.z < 0.0 ? step(local.x, 0.0) : power.z > 50.0 ? step(0.0, local.x) : 1.0;
	float turn = side * (power.z > 50.0 ? power.z - 50.0 : abs(power.z));
	vec3 lit = vec3(0.0);
	if (shines == 1) lit = vec3(1.0, 0.95, 0.88) * power.x;
	else if (shines == 2) lit = vec3(0.92, 0.96, 1.0) * power.x * 0.45;
	else if (shines == 3) lit = vec3(1.0, 0.025, 0.012) * min(power.y, 5.0) * 0.8;
	else if (shines == 4) lit = vec3(1.0, 0.030, 0.015) * (min(power.y, 5.0) * 0.07 + max(power.y - 5.5, 0.0) * 1.3);
	else if (shines == 5) lit = vec3(1.0, 0.36, 0.03) * turn;
	else if (shines == 7) lit = base * vec3(1.0, 0.9, 0.75) * min(power.y, 5.0) * 0.05;
	else if (shines == 8) lit = vec3(1.0, 0.62, 0.12) * min(power.x, 9.0) * 0.16;
	else if (shines == 9) lit = vec3(0.35, 0.55, 0.9) * min(power.x, 9.0) * 0.035;
#ifdef PRINTED
	lit += beacon(stuff, local, power.x) + foil.rgb * clamp(power.y, 0.0, 5.0);
#endif
	EMISSION = lit * (1.0 - film * 0.5) * (1.0 - snow) + ALBEDO * wash;
}
