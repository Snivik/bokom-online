// Shop windows on a frosty night, for houses, kiosks and petrol stations. The glass is
// misted and ice grows in from its edges, so whatever stands behind it is only a warm,
// uneven glow with soft patches of colour. Only what sticks on the glass has edges.
//
// at      metres along the shop, and above the foot of the glass
// look    how far the sight runs aside and up for every metre into the room
// rims    metres to the nearest side of the opening, to its foot and to its top
// own     a number of the shop's own; kind is 0..4, see LIGHTS
// soft    size of a pixel in metres
// Whoever includes this has the uniform `noise` already.

const vec3 LIGHTS[5] = { // grocer's, café, chemist's, flowers, clothes
	vec3(1.0, 0.79, 0.52), vec3(1.0, 0.57, 0.25), vec3(0.76, 0.91, 1.0), vec3(1.0, 0.70, 0.66), vec3(1.0, 0.87, 0.70) };
const vec3 GOODS[5] = {
	vec3(0.62, 0.42, 0.26), vec3(0.42, 0.22, 0.12), vec3(0.52, 0.66, 0.62), vec3(0.50, 0.36, 0.34), vec3(0.40, 0.34, 0.36) };
const float MIXED[5] = { 0.50, 0.30, 0.30, 0.65, 0.40 }; // how colourful they are

float own_pick(float n, float salt) {
	return fract(sin(n * 12.9898 + salt * 78.233) * 43758.547);
}

vec3 behind_frost(vec2 at, vec2 look, float high, int kind, float own, out vec3 haze) {
	look = clamp(look, vec2(-2.0), vec2(2.0));
	vec3 light = LIGHTS[kind];
	float full = 0.35 + 0.65 * own_pick(own, 1.0);

	// Lamps under the ceiling: round ones over tables, wide ones over shelves. Not all burn alike.
	vec2 hall = at + look * 1.2;
	float gap = mix(1.7, 3.1, own_pick(own, 2.0));
	vec2 lamp = vec2((fract(hall.x / gap + own_pick(own, 3.0)) - 0.5) * gap, hall.y - high * (kind == 1 ? 0.78 : 0.96));
	float strong = 0.55 + 1.1 * smoothstep(0.35, 0.65, textureLod(noise, vec2(hall.x * 0.043 + own * 0.37, own * 0.19), 3.0).r);
	float glow = strong * exp(-dot(lamp * vec2(kind == 1 ? 1.0 : 0.62, 1.0), lamp * vec2(kind == 1 ? 1.0 : 0.62, 1.0)) * 1.5);
	float bulb = strong * (kind == 1 ? exp(-dot(lamp, lamp) * 38.0) : 0.5 * exp(-pow(abs(lamp.x) * 1.5, 4.0) - lamp.y * lamp.y * 40.0));
	float fall = mix(0.16, 0.62, smoothstep(0.0, high, hall.y)) * (0.6 + 0.4 * strong);
	float bright = fall + 1.15 * glow;

	// The far wall: rows of shelves, no more than bands of mingled colour.
	vec2 wall = at + look * 2.4;
	vec2 where = wall * vec2(0.10, 0.17) + vec2(own * 0.31, own * 0.17);
	vec3 many = smoothstep(vec3(0.38), vec3(0.62), vec3(textureLod(noise, where, 3.5).r, textureLod(noise, where + 0.37, 3.5).r, textureLod(noise, where + vec2(0.71, 0.23), 3.5).r));
	vec3 goods = GOODS[kind] * mix(vec3(0.75), 0.35 + 1.3 * many, MIXED[kind]);
	float rows = kind == 0 || kind == 2 ? 0.66 + 0.34 * cos(6.2832 * wall.y / 0.58) : 1.0;
	float stocked = full * smoothstep(0.30, 0.55, textureLod(noise, vec2(wall.x * 0.09 + own * 0.7, own * 0.43), 3.0).r) * smoothstep(high * 0.95, high * 0.6, wall.y);
	vec3 seen = mix(vec3(0.62, 0.58, 0.52), goods * rows, 0.35 + 0.65 * stocked) * light * bright;

	// Something tall and something low close to the glass: flowers, dummies, boxes, people at tables.
	vec2 front = at + look * 0.55;
	float wide = kind == 1 ? 1.05 : 0.86;
	float n = floor(front.x / wide) + own * 17.0;
	float tall = kind == 4 ? 1.75 : (kind == 1 ? 1.25 : mix(0.45, 1.5, own_pick(n, 4.0)));
	vec2 off = vec2((fract(front.x / wide) - 0.5) * wide - 0.10 * (own_pick(n, 5.0) - 0.5), front.y - tall * 0.42);
	float shape = length(off / vec2(0.24 + 0.05 * own_pick(n, 6.0), tall * 0.52));
	shape = min(shape, kind == 1 || kind == 4 ? length((off - vec2(0.0, tall * 0.50)) / 0.17) : 9.0);
	float stands = smoothstep(1.35, 0.45, shape) * step(own_pick(n, 7.0), 0.25 + full * 0.6);
	vec3 its = kind == 3 ? 0.55 * vec3(own_pick(n, 8.0) * 1.5, 0.35 + 0.4 * own_pick(n, 9.0), own_pick(n, 10.0)) : mix(vec3(0.10, 0.08, 0.07), GOODS[kind] * vec3(own_pick(n, 8.0), own_pick(n, 9.0), own_pick(n, 10.0)), 0.6);
	seen = mix(seen, its * light * (0.7 * fall + 0.25 * glow), stands * 0.88);
	seen += light * bulb * 1.3;

	// Breath on the inside of the glass takes the rest of the shape rims, most of it low down.
	haze = light * (0.62 * fall + 0.62 * glow + 0.04);
	float misted = mix(0.08, 0.42, own_pick(own, 11.0)) + 0.26 * smoothstep(high * 0.6, 0.0, at.y);
	float runs = texture(noise, vec2(at.x * 1.3 + own, at.y * 0.16)).r; // where drops ran down it
	misted *= 1.0 - 0.30 * smoothstep(0.55, 0.80, runs);
	return mix(seen, haze, clamp(misted, 0.0, 0.92));
}

// Ice on the glass: x how thick it is, y its grain.
vec2 ice_on(vec2 at, vec3 rims, float own) {
	float cold = mix(0.45, 1.15, own_pick(own, 12.0));
	float tongue = texture(noise, at * vec2(0.62, 0.45) + own * 0.23).r;
	float fern = texture(noise, at * vec2(2.7, 2.1) + vec2(tongue * 0.7, own * 0.41)).r;
	float grown = exp(-max(rims.x, 0.0) * 5.0) + 1.15 * exp(-max(rims.y, 0.0) * 2.8) + 0.55 * exp(-max(rims.z, 0.0) * 6.0);
	float ice = smoothstep(0.22, 0.80, grown * cold * (0.15 + 1.35 * tongue) + (fern - 0.5) * 0.55 * smoothstep(0.05, 0.5, grown));
	return vec2(ice, fern);
}

// Paper on the glass: a poster or two and the opening hours. `q` from the middle of the opening.
vec4 paper_on(vec2 q, vec2 opening, float n, float soft) {
	vec4 paper = vec4(0.0);
	for (int i = 0; i < 2; i++) {
		float m = n * 3.7 + float(i) * 9.1;
		bool hours = i == 1;
		if (own_pick(m, 13.0) > (hours ? 0.30 : 0.42)) continue;
		vec2 size = hours ? vec2(0.11, 0.15) : mix(vec2(0.21, 0.30), vec2(0.30, 0.42), own_pick(m, 14.0));
		vec2 e = q - vec2((own_pick(m, 15.0) - 0.5) * 2.0 * max(opening.x - size.x - 0.15, 0.0), (hours ? 0.02 : -0.05) + 0.35 * (own_pick(m, 16.0) - 0.5));
		vec2 rim = 1.0 - smoothstep(vec2(-soft), vec2(soft), abs(e) - size);
		vec3 dye = 0.5 + 0.5 * cos(6.2832 * (own_pick(m, 17.0) + vec3(0.0, 0.33, 0.67)));
		vec3 print = hours ? vec3(0.72) : mix(vec3(0.62, 0.58, 0.50), dye * 0.55, step(0.45, own_pick(m, 18.0)));
		vec2 f = e / size;
		float line = smoothstep(0.30, 0.42, abs(fract(f.y * (hours ? 3.5 : 2.5) + 0.2) - 0.5)) * step(abs(f.x + 0.12 * own_pick(floor(f.y * 3.5), m)), 0.72);
		float detail = 1.0 - smoothstep(0.02, 0.06, soft);
		print = mix(print, hours ? vec3(0.10, 0.10, 0.14) : vec3(0.75, 0.70, 0.60) * (1.0 - dye * 0.4), mix(0.30, line, detail) * (hours || f.y < 0.15 ? 0.75 : 0.0));
		if (!hours) print = mix(print, dye.brg * 0.6, smoothstep(0.62, 0.50, length((f - vec2(0.0, 0.52)) * vec2(1.0, 1.25))) * 0.8);
		paper = mix(paper, vec4(print, 1.0), rim.x * rim.y);
	}
	return paper;
}

// A board of small lamps that says ОТКРЫТО, 0.9 m wide, `q` from its middle.
const int OPEN_SIGN[7] = { 488162862, 1044516996, 590236209, 1025047056, 589092537, 1044516996, 488162862 };
vec2 open_sign(vec2 q, float soft) {
	const float PITCH = 0.022;
	vec2 dot_at = q / PITCH + vec2(20.5, 3.0);
	vec2 body = 1.0 - smoothstep(vec2(-soft), vec2(soft), abs(q) - vec2(0.50, 0.115));
	float on = 0.0;
	if (dot_at.x > 0.0 && dot_at.x < 41.0 && dot_at.y > 0.0 && dot_at.y < 6.0) {
		ivec2 c = ivec2(int(mod(floor(dot_at.x), 6.0)), int(floor(dot_at.y)));
		if (c.x < 5) on = float((OPEN_SIGN[int(dot_at.x / 6.0)] >> (c.y * 5 + 4 - c.x)) & 1);
		on *= mix(1.4 * smoothstep(0.52, 0.30, length(fract(dot_at) - 0.5)), 0.75, smoothstep(0.004, 0.012, soft));
		on = mix(on, 0.33, smoothstep(0.012, 0.05, soft));
	}
	return vec2(on, body.x * body.y);
}
