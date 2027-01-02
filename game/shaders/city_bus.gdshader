shader_type spatial;
render_mode cull_disabled;
// The city bus: everything but its panes. Like street_car.gdshader, with what only a bus has: print on the sides, light inside, boards with
// the route, pictures on the walls. The table is game/car/street/bus/stuff.json. See KitVehicles.show_lamps for `own_lamps`.
#include "city_bus.gdshaderinc"

instance uniform vec4 own_paint : instance_index(0) = vec4(-1.0);
instance uniform vec3 own_lamps : instance_index(1) = vec3(0.0);
instance uniform vec4 own_state : instance_index(2) = vec4(0.0); // snow, plate, seed, lit
instance uniform vec2 own_range : instance_index(3) = vec2(0.0, 9999.0);
uniform vec4 tone[64];
uniform vec4 how[64];
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D livery : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pictures : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D routes : filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float mud = 0.95;
uniform float wheel = 0.0;
uniform float leaves = 0.0; // 1: these are the leaves of the doors, each of which knows where it is when it is shut
uniform float wash = 0.03;
uniform float indoors = 0.42; // how bright it is inside
uniform int snow_stuff;
uniform int plate_stuff; // and the front one after it
uniform int paint_stuff;
uniform int black_stuff;
uniform int route_stuff; // in front, at the side, at the back
uniform int print_stuff; // and the screens after it
uniform int strip_stuff;
uniform int aglow_stuff;
const vec3 WALL = vec3(0.50, 0.50, 0.47);
varying flat vec4 paint;
varying flat vec4 state;
varying flat vec3 power;
varying flat int stuff;
varying vec3 local;
varying vec3 shut;
varying vec3 local_normal;
varying float deep;

void vertex() {
	bool single = own_paint.r >= 0.0;
	paint = single ? own_paint : COLOR;
	state = single ? own_state : INSTANCE_CUSTOM;
	power = own_lamps + vec3(9.0, 4.0, 0.0) * state.w;
	stuff = int(fract(UV.x) * 64.0);
	local = VERTEX;
	local_normal = NORMAL;
	shut = VERTEX + vec3(0.0, 0.0, leaves * INSTANCE_CUSTOM.x);
	deep = 0.0;
	bool gone = false;
	if (stuff == snow_stuff) {
		deep = UV.y * state.x * (0.75 + 0.5 * textureLod(noise, VERTEX.xz * 0.25, 0.0).r);
		VERTEX.y += deep;
		gone = state.x < 0.06;
	}
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (gone || away < own_range.x || away >= own_range.y) VERTEX = vec3(0.0);
}

// A board of lamps: `at` in lamps from its upper left corner. Further away they run into one another.
float board(vec2 at, vec2 many, float from, float row) {
	vec2 size = vec2(192.0, 128.0);
	vec2 lamp = floor(at);
	float blur = clamp(max(fwidth(at.x), fwidth(at.y)) * 1.5 - 0.5, 0.0, 1.0);
	vec2 off = vec2(from, row * 16.0);
	float one = textureLod(routes, (lamp + 0.5 + off) / size, 0.0).r * (1.0 - smoothstep(0.30, 0.48, length(at - lamp - 0.5)));
	float all = texture(routes, (at + off) / size).r * 0.55;
	return all * blur + one * (1.0 - blur);
}

void fragment() {
	vec4 c = tone[stuff];
	vec4 h = how[stuff];
	int shines = int(h.z + 0.5);
	bool inner = h.w > 1.5; // belongs to the inside
	float outside = inner ? 0.0 : h.w;
	vec3 base = c.rgb * mix(vec3(1.0), paint.rgb, c.a);
	float rough = h.x;
	vec3 lit = vec3(0.0);
	float inside = 0.0;
	float print = 0.0;
	if (!FRONT_FACING && !inner && wheel < 0.5 && (stuff == paint_stuff || stuff == black_stuff)) { // the walls from within
		base = stuff == black_stuff ? vec3(0.16, 0.17, 0.18) : WALL;
		rough = 0.7;
		outside = 0.0;
		inside = 1.0;
	}
	if (inner) inside = 1.0;
	vec3 flat_normal = normalize(local_normal);
	float lights = own_paint.r >= 0.0 ? 1.0 : state.w; // a parked one is dark unless it was asked for light
	float on = indoors * lights;
	if (wheel < 0.5 && FRONT_FACING && (stuff == paint_stuff || stuff == black_stuff)) {
		vec4 ink = printed(livery, livery_of(state.z), shut, flat_normal);
		base = mix(base, ink.rgb * 0.80, ink.a);
		print = ink.a; // it throws back what light there is, like a road sign
	}
	if (stuff == plate_stuff || stuff == plate_stuff + 1) // of public transport: yellow
		base = texture(plates, vec2(UV2.x, (UV2.y + floor(fract(state.y) * 8.0)) / 10.0)).rgb * vec3(0.78, 0.46, 0.015);
	if (stuff == print_stuff || stuff == print_stuff + 1)
		base = texture(pictures, UV2).rgb;
	if (stuff >= route_stuff && stuff < route_stuff + 3) {
		float row = floor(fract(state.z * 23.7) * 7.999);
		float dot_;
		if (stuff == route_stuff) dot_ = board(vec2(0.9 - local.x, 2.710 - local.y) / 1.8 * 144.0, vec2(144.0, 16.0), 0.0, row);
		else if (stuff == route_stuff + 1) dot_ = board(vec2((-local.z - 2.84) / 1.18 * 144.0, (2.485 - local.y) / 0.16 * 16.0), vec2(144.0, 16.0), 0.0, row);
		else dot_ = board(vec2(local.x + 0.36, 2.82 - local.y) / 0.72 * 48.0, vec2(48.0, 16.0), 144.0, row);
		lit = vec3(1.0, 0.50, 0.05) * dot_ * lights * 2.4;
	}

	float big = texture(noise, local.zy * 0.30 + state.z * 7.0 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 2.1 + local.x * 1.3 + state.z * 3.0).r;
	float rear = smoothstep(0.35, 0.95, flat_normal.z);
	float low = mix(smoothstep(mud, mud * 0.15, local.y + (big - 0.5) * mud * 0.75), 0.45, wheel);
	float film = paint.a * clamp(low * (0.35 + 0.6 * fine) + rear * (0.12 + 0.35 * big) * (1.0 - wheel) + 0.10 * big, 0.0, 1.0) * outside * (1.0 - print * rear * 0.7); // somebody wipes the joke at the back
	base = mix(base, vec3(0.098, 0.090, 0.081), film * 0.72);
	rough = mix(rough, 0.88, film);

	float up = flat_normal.y;
	vec3 facing = abs(flat_normal);
	vec2 flat_place = facing.y > 0.55 ? local.xz : (facing.x > facing.z ? local.zy : local.xy);
	float grain = texture(noise, flat_place * 2.1).r;
	float dust = state.x * smoothstep(0.35, 0.80, up + (grain - 0.5) * 0.5) * float(FRONT_FACING);
	float stuck = state.x * smoothstep(1.00, 1.34, big * 0.62 + fine * 0.55 + smoothstep(mud * 0.75, 0.15, local.y) * 0.42) * (1.0 - smoothstep(0.7, 1.0, abs(up)));
	float snow = stuff == snow_stuff ? 1.0 : max(dust * 0.9, stuck * 0.8) * step(0.5, outside) * (1.0 - wheel * 0.7);
	ALBEDO = mix(base, vec3(0.70, 0.73, 0.78) * (0.86 + 0.28 * grain), snow);
	ROUGHNESS = mix(rough, 0.92, snow);
	METALLIC = h.y * (1.0 - snow) * (1.0 - film);
	SPECULAR = mix(0.5, 0.25, max(snow, inside * 0.6));
	CLEARCOAT = c.a * (1.0 - snow) * (1.0 - film) * (1.0 - inside) * 0.7;
	CLEARCOAT_ROUGHNESS = 0.06;

	float side = power.z < 0.0 ? step(local.x, 0.0) : power.z > 50.0 ? step(0.0, local.x) : 1.0;
	float turn = side * (power.z > 50.0 ? power.z - 50.0 : abs(power.z));
	if (shines == 1) lit = vec3(1.0, 0.97, 0.93) * power.x;
	else if (shines == 2) lit = vec3(0.92, 0.96, 1.0) * power.x * 0.45;
	else if (shines == 3) lit = vec3(1.0, 0.025, 0.012) * min(power.y, 5.0) * 0.8;
	else if (shines == 4) lit = vec3(1.0, 0.030, 0.015) * (min(power.y, 5.0) * 0.07 + max(power.y - 5.5, 0.0) * 1.3);
	else if (shines == 5) lit = vec3(1.0, 0.36, 0.03) * turn;
	else if (shines == 7) lit = base * vec3(1.0, 0.9, 0.75) * min(power.y, 5.0) * 0.05;
	if (inside > 0.5) { // from the strips at the ceiling: brighter above, and darker below the seats
		vec3 n = FRONT_FACING ? flat_normal : -flat_normal;
		float falls = mix(0.30, 1.0, smoothstep(0.3, 2.4, local.y)) * (0.62 + 0.38 * n.y);
		lit = base * vec3(1.0, 0.96, 0.87) * on * falls;
		if (stuff == strip_stuff) lit = vec3(1.0, 0.95, 0.84) * on * 5.0;
		if (stuff == print_stuff + 1) lit = base * on * 2.6;
	}
	if (stuff == aglow_stuff) { // seen from so far away that one only guesses who sits there
		float seat = (facing.x > 0.5 ? local.z : local.x * 1.6) / 0.74;
		vec2 head = vec2(fract(seat) - 0.5, (local.y - 1.38) / 0.74);
		float who = fract(sin(floor(seat) * 12.9 + state.z * 40.0) * 437.5);
		float dark = who > 0.25 ? 1.0 - smoothstep(0.15, 0.19, min(length(head), length((head + vec2(0.0, 0.36)) * vec2(0.75, 1.0)))) : 0.0;
		lit = vec3(1.0, 0.94, 0.82) * on * mix(0.55, 1.1, smoothstep(1.1, 2.4, local.y)) * (1.0 - dark * 0.75) * 0.8;
		ALBEDO = vec3(0.02);
	}
	EMISSION = lit * (1.0 - film * 0.5) * (1.0 - snow) + ALBEDO * (wash + print * (rear > 0.5 ? 0.42 : 0.09)) * (1.0 - inside);
}
