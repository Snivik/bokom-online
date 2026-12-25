shader_type spatial;
render_mode world_vertex_coords;
// The whole town's ground. TownPlan bakes `map`: metres to any road edge, to the
// nearest road, to the second nearest, and which kinds those two are. Vertices
// are lifted into snowbanks from it, so no mesh has to know where the roads run.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D map : repeat_disable, filter_linear;
uniform sampler2D puddle_where : repeat_disable, filter_nearest; // one pixel per 16 m: x, z, direction
uniform sampler2D puddle_how : repeat_disable, filter_nearest; // half length, half width, depth

const float SIDE = 2048.0;
const float HALF[5] = {8.6, 4.85, 3.4, 4.4, 3.7}; // the same as TownPlan.HALF
const float LANE_IN[5] = {2.1, 2.05, 1.5, 1.95, 1.7}; // and TownPlan.LANES
const float LANE_OUT[5] = {5.8, 99.0, 99.0, 99.0, 99.0};
const float WEAR[5] = {1.15, 1.0, 0.72, 0.62, 0.70}; // salt and traffic
const float BANKS[5] = {1.0, 1.0, 0.75, 1.15, 0.45};

varying vec3 world;

vec2 on_map(vec2 at) {
	return at / SIDE + 0.5;
}

float rise(vec2 at) {
	float e = textureLod(map, on_map(at), 0.0).r;
	int kind = int(texelFetch(map, ivec2(at + SIDE * 0.5), 0).a + 0.5) % 8;
	float n = textureLod(noise, at * 0.038, 0.0).r * 2.0 - 1.0;
	float bank = smoothstep(0.05, 1.25, e) * (1.0 - smoothstep(1.65, 3.05, e));
	float h = bank * (0.62 + 0.55 * n + 0.22 * sin((at.x + at.y) * 0.13)) * BANKS[kind];
	h += smoothstep(2.55, 3.05, e) * 0.10;
	h += smoothstep(5.45, 7.65, e) * (0.32 + 0.35 * n);
	return max(h, 0.0) + (e < 0.1 ? 0.012 * n : 0.0);
}

void vertex() {
	float skirt = VERTEX.y; // hides the seams between coarse and fine tiles
	vec2 at = VERTEX.xz;
	VERTEX.y = rise(at) + skirt;
	const float APART = 0.35;
	NORMAL = normalize(vec3(rise(at - vec2(APART, 0.0)) - rise(at + vec2(APART, 0.0)), 2.0 * APART, rise(at - vec2(0.0, APART)) - rise(at + vec2(0.0, APART))));
	world = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Tyre tracks in each lane of a road, `e` metres from its edge.
float tracks(float e, int kind, float wander) {
	float d = e + HALF[kind] + wander;
	float lane = min(abs(d - LANE_IN[kind]), abs(d - LANE_OUT[kind]));
	return exp(-pow((lane - 0.76) * 2.7, 2.0)) * smoothstep(0.5, -0.5, e);
}

void fragment() {
	vec4 here = texture(map, on_map(world.xz));
	int kinds = int(texelFetch(map, ivec2(world.xz + SIDE * 0.5), 0).a + 0.5);
	int kind = kinds % 8;
	float e = here.r;
	float large = texture(noise, world.xz * 0.018).r;
	float mid = texture(noise, world.xz * 0.11).r;
	float fine = texture(noise, world.xz * 0.9).r;
	// Streaks along the road: quick changes across it, slow ones along it.
	float slow = (world.x + world.z) * 0.012;
	float along = texture(noise, vec2(here.g * 0.55, slow)).r;

	float wander = (texture(noise, vec2(slow * 0.33, 0.3)).r - 0.5) * 0.45;
	float open = smoothstep(0.0, 1.5, here.g) * smoothstep(0.3, -0.5, e); // a square or a car park
	float track = max(tracks(here.g, kind, wander), tracks(here.b, kinds / 8, wander));
	float ring = texture(noise, world.xz * 0.031 + 0.4).r; // where people have been turning circles
	track = mix(track, smoothstep(0.045, 0.0, abs(fract(ring * 7.0) - 0.5)) * 0.8, open);
	float road = smoothstep(0.55, -0.15, e + (mid - 0.5) * 1.2);
	float worn = road * clamp(track * 1.25 + (along - 0.52) * 2.4 * (1.0 - open) + (large - 0.5) * 1.7 - 0.12, 0.0, 1.0) * mix(WEAR[kind], 0.85, open);
	worn = smoothstep(0.22, 0.72, worn + (fine - 0.5) * 0.35);
	float ice = worn * smoothstep(0.36, 0.62, mid * 0.6 + large * 0.5);

	vec3 snow = mix(vec3(0.60, 0.61, 0.65), vec3(0.80, 0.82, 0.86), fine);
	// Slush and grit near the traffic.
	snow = mix(snow, vec3(0.33, 0.31, 0.30), road * (0.35 + 0.45 * mid) * 0.75 * WEAR[kind]);
	vec3 asphalt = mix(vec3(0.020), vec3(0.055), fine);
	ALBEDO = mix(snow, asphalt, worn * 0.93);
	ROUGHNESS = mix(0.78, mix(0.42, 0.13, ice), worn);
	SPECULAR = mix(0.35, 0.6, worn);

	// Standing slush: dark, mirror-smooth water with a grey, soaked rim.
	float pool = 0.0;
	if (e < 0.5) {
		ivec2 cell = ivec2(floor(world.xz / 16.0)) + int(SIDE / 32.0);
		vec4 how = texelFetch(puddle_how, cell, 0);
		if (how.a > 0.5) {
			vec4 where = texelFetch(puddle_where, cell, 0);
			vec2 from = world.xz - where.xy;
			vec2 q = vec2(dot(from, where.zw), from.x * where.w - from.y * where.z) / how.xy;
			pool = clamp(1.3 - dot(q, q), 0.0, 1.0);
			pool += ((mid - 0.5) * 0.45 + (fine - 0.5) * 0.18) * smoothstep(0.0, 0.12, pool);
		}
	}
	float soaked = smoothstep(0.12, 0.34, pool);
	float water = smoothstep(0.36, 0.44, pool);
	float floes = water * smoothstep(0.60, 0.68, fine * 0.7 + mid * 0.35);
	ALBEDO = mix(ALBEDO, vec3(0.105, 0.098, 0.092) * (0.7 + 0.6 * fine), soaked);
	ALBEDO = mix(ALBEDO, vec3(0.012, 0.011, 0.010), water);
	ALBEDO = mix(ALBEDO, vec3(0.30, 0.30, 0.31), floes);
	ROUGHNESS = mix(mix(ROUGHNESS, 0.34, soaked), mix(0.045, 0.5, floes), water);
	SPECULAR = mix(SPECULAR, 0.55, max(soaked, water));
	worn = max(worn, water * (1.0 - floes));

	// Small relief: snow pressed by tyres and wind, smooth ice. Headlights graze it
	// at a low angle, which exaggerates every bump, so it is gentle and has two sizes.
	float step_by = 0.35;
	vec2 slope = vec2(texture(noise, (world.xz + vec2(step_by, 0.0)) * 0.9).r, texture(noise, (world.xz + vec2(0.0, step_by)) * 0.9).r) - fine;
	vec2 broad = vec2(texture(noise, (world.xz + vec2(0.9, 0.0)) * 0.11).r, texture(noise, (world.xz + vec2(0.0, 0.9)) * 0.11).r) - mid;
	vec2 lean = slope * mix(0.17, 0.05, road) + broad * 0.22;
	vec3 bump = -vec3(lean.x, 0.0, lean.y) * mix(1.0, 0.2, worn);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);

	// Snow crystals that catch the lamps.
	float near = smoothstep(14.0, 2.0, -VERTEX.z);
	vec2 grain = floor(world.xz * 160.0);
	float glint = step(0.9965, hash(grain + floor(VIEW.xy * 26.0)));
	ROUGHNESS = mix(ROUGHNESS, 0.12, glint * near * (1.0 - worn));
}
