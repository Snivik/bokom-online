// The whole map's ground. TownPlan bakes `map`: metres to any road edge, to the
// nearest road, to the second nearest, and which kinds those two are. Vertices
// are lifted into snowbanks from it, so no mesh has to know where the roads run.
//
// The picture is made from the bottom up: asphalt and what lies on it (road.gdshaderinc),
// snow as deep as snow_lying() says, puddles.
#define MARKS
#include "res://shaders/road.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D map : repeat_disable, filter_linear;
// A big map only has squares of 64 m near its roads: `pages` tells which square of `map` shows a place.
uniform sampler2D pages : repeat_disable, filter_nearest;
uniform bool paged = false;
uniform sampler2D puddle_where : repeat_disable, filter_nearest; // one pixel per 16 m: x, z, direction
uniform sampler2D puddle_how : repeat_disable, filter_nearest; // half length, half width, depth

uniform vec2 size = vec2(2048.0); // of the map in metres
uniform vec2 middle = vec2(0.0);
#ifdef MOUTHS
// Where roads come out from under others: the ground above ends here and the lower one begins.
uniform int mouths = 0;
uniform vec4 mouth_at[8]; // place, direction out
uniform vec2 mouth_size[8]; // half width, metres that belong to the lower road
uniform bool below = false;
#endif
uniform sampler2D relief : repeat_disable, filter_nearest; // height of the ground, and 1 where it lies under a roof
uniform float hilly = 0.0;
// Kinds of road, from RoadKind.
const int KINDS = 16;
uniform float half_wide[KINDS];
uniform vec3 lane_at[KINDS]; // lanes, metres from the middle
uniform float wear_of[KINDS]; // salt and traffic
uniform float bank_of[KINDS]; // height of the snowbanks
uniform float spread_of[KINDS]; // how wide they lie

varying vec3 world;

const float CELL = 2.0; // metres to a pixel of the relief

// Height and roof as the cars feel them: a soft curve through the cells. `steep` is the climb east and south.
vec2 soft_relief(vec2 at, out vec2 steep) {
	vec2 q = (at - middle + size * 0.5) / CELL;
	vec2 f = fract(q);
	ivec2 cell = ivec2(floor(q));
	vec3 wx = vec3(0.5 * (1.0 - f.x) * (1.0 - f.x), 0.5 + f.x - f.x * f.x, 0.5 * f.x * f.x);
	vec3 wy = vec3(0.5 * (1.0 - f.y) * (1.0 - f.y), 0.5 + f.y - f.y * f.y, 0.5 * f.y * f.y);
	vec3 dx = vec3(f.x - 1.0, 1.0 - 2.0 * f.x, f.x) / CELL;
	vec3 dy = vec3(f.y - 1.0, 1.0 - 2.0 * f.y, f.y) / CELL;
	ivec2 last = textureSize(relief, 0) - 1;
	vec2 sum = vec2(0.0);
	steep = vec2(0.0);
	for (int y = 0; y < 3; y++) {
		for (int x = 0; x < 3; x++) {
			vec2 here = texelFetch(relief, clamp(cell + ivec2(x - 1, y - 1), ivec2(0), last), 0).rg;
			sum += here * wx[x] * wy[y];
			steep += here.r * vec2(dx[x] * wy[y], wx[x] * dy[y]);
		}
	}
	return sum;
}

const float PAGE = 64.0; // and one more metre around it, so that no pixel mixes with a stranger
const float FAR = 30.0;

// What TownPlan has baked for this place.
vec4 on_map(vec2 at) {
	vec2 q = at - middle + size * 0.5;
	if (!paged) {
		return textureLod(map, q / size, 0.0);
	}
	vec2 page = floor(clamp(q, vec2(0.0), size - 1.0) / PAGE);
	vec2 square = texelFetch(pages, ivec2(page), 0).rg;
	if (square.x < 0.0) {
		return vec4(FAR, FAR, FAR, 0.0);
	}
	return textureLod(map, (square * (PAGE + 2.0) + 1.0 + q - page * PAGE) / vec2(textureSize(map, 0)), 0.0);
}

// The kinds of the two nearest roads, which must not be mixed with a neighbour's.
int kinds_on_map(vec2 at) {
	vec2 q = at - middle + size * 0.5;
	if (paged) {
		vec2 page = floor(clamp(q, vec2(0.0), size - 1.0) / PAGE);
		vec2 square = texelFetch(pages, ivec2(page), 0).rg;
		if (square.x < 0.0) {
			return 0;
		}
		q = square * (PAGE + 2.0) + 1.0 + q - page * PAGE;
	}
	return int(texelFetch(map, ivec2(q), 0).a + 0.5);
}

float rise(vec2 at) {
	float e = on_map(at).r;
	int kind = kinds_on_map(at) % KINDS;
	float n = textureLod(noise, at * 0.038, 0.0).r * 2.0 - 1.0;
	float d = e / max(spread_of[kind], 0.1);
	float bank = smoothstep(0.05, 1.25, d) * (1.0 - smoothstep(1.65, 3.05, d));
	float h = bank * (0.62 + 0.55 * n + 0.22 * sin((at.x + at.y) * 0.13)) * bank_of[kind];
	h += smoothstep(2.55, 3.05, d) * 0.10;
	h += smoothstep(5.45, 7.65, e) * (0.32 + 0.35 * n);
	return max(h, 0.0);
}

void vertex() {
	float skirt = VERTEX.y; // hides the seams between coarse and fine tiles
	vec2 at = VERTEX.xz;
#ifdef MOUTHS
	// Two mouths belong to one road: from one to the other this is its ceiling, and nothing hangs
	// from that. Such a road may bend, so what counts is how far it is to the line between them.
	for (int i = 0; i + 1 < mouths && !below; i += 2) {
		vec2 along = mouth_at[i + 1].xy - mouth_at[i].xy;
		vec2 from = at - mouth_at[i].xy;
		float t = clamp(dot(from, along) / dot(along, along), 0.0, 1.0);
		if (distance(from, along * t) < mouth_size[i].x + 5.0) {
			skirt = 0.0;
		}
	}
#endif
	vec2 steep;
	vec2 under = hilly > 0.5 ? soft_relief(at, steep) : vec2(0.0);
	VERTEX.y = rise(at) * (1.0 - under.g) + under.r + skirt * (1.0 + 5.0 * hilly);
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
	float d = e + half_wide[kind] + wander;
	vec3 away = abs(d - lane_at[kind]);
	float lane = min(away.x, min(away.y, away.z));
	return exp(-pow((lane - 0.76) * 2.7, 2.0)) * smoothstep(0.5, -0.5, e);
}

// --- How much snow lies there -----------------------------------------------------

// Changes to the snow since the start: red, the share that tyres and ploughs have taken away;
// green, what has fallen or been pushed there since. Black everywhere means none.
uniform sampler2D snow_map : repeat_disable, filter_linear, hint_default_black;
uniform vec3 snow_window = vec3(0.0); // its middle and its size in metres, size 0: there is no such map

struct Spot {
	float e; // metres to the edge of the road
	float road; // 1 on it, 0 beside it
	float track; // 1 where tyres run
	float open; // 1 in squares and car parks
	float wear; // salt and traffic
	float streak; // noise in long streaks along the road
	float large, mid, fine; // noise
	float roofed; // 1 in tunnels
};

// THE place that decides it: 0 is bare road, 1 hides all of it. Everything above the
// asphalt goes by this, so whatever clears or adds snow only has to change it here.
float snow_lying(vec2 at, Spot s) {
	float bare = s.road * clamp(s.track * 1.25 + (s.streak - 0.52) * 2.4 * (1.0 - s.open) + (s.large - 0.5) * 1.7 - 0.12, 0.0, 1.0) * mix(s.wear, 0.85, s.open);
	bare = smoothstep(0.22, 0.72, bare + (s.fine - 0.5) * 0.35) * 0.96;
	// Where the plough and the salt have been through, only a grey film is left between the
	// tracks: most of the way on the busiest roads, now and then on a street, never in a yard.
	float seldom = mix(0.58, 0.40, smoothstep(0.98, 1.14, s.wear));
	float ploughed = smoothstep(seldom, seldom + 0.13, texture(noise, at * 0.0052 + 0.7).r) * smoothstep(0.90, 0.98, s.wear) * (1.0 - s.open);
	bare = max(bare, ploughed * s.road * smoothstep(0.0, -1.7, s.e + (s.mid - 0.5) * 1.6) * smoothstep(0.10, 0.62, s.mid * 0.45 + s.fine * 0.35 + s.streak * 0.35));
	// No snow falls in a tunnel; cars drag in a little, and it ends up along the walls.
	bare = mix(bare, smoothstep(0.25, -0.75, s.e + (s.mid - 0.5) * 1.1 + (s.fine - 0.5) * 0.4), s.roofed);
	float snow = 1.0 - bare;
	if (snow_window.z > 0.0) {
		vec2 q = (at - snow_window.xy) / snow_window.z + 0.5;
		if (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(1.0)))) {
			vec2 change = textureLod(snow_map, q, 0.0).rg;
			snow = clamp(snow * (1.0 - change.r) + change.g, 0.0, 1.0);
		}
	}
	return snow;
}

void fragment() {
	bool gone = false; // where the other of the two levels shows
#ifdef MOUTHS
	for (int i = 0; i < mouths; i++) {
		vec2 from = world.xz - mouth_at[i].xy;
		float out_by = dot(from, mouth_at[i].zw);
		float aside = abs(from.x * mouth_at[i].w - from.y * mouth_at[i].z);
		if (below ? out_by > mouth_size[i].y : out_by > 0.0 && out_by < mouth_size[i].y && aside < mouth_size[i].x) {
			gone = true; // discarded at the end: doing it here cost 3 ms a frame in the tunnel
		}
	}
#endif
	vec2 at = world.xz;
	vec2 px = dFdx(at);
	vec2 py = dFdy(at);
	vec4 here = on_map(at);
	int kinds = kinds_on_map(at);
	int kind = kinds % KINDS;
	float e = here.r;
	float large = texture(noise, at * 0.018).r;
	float mid = texture(noise, at * 0.11).r;
	float fine = texture(noise, at * 0.9).r;
	// Streaks along the road: quick changes across it, slow ones along it.
	float slow = (at.x + at.y) * 0.012;
	float wander = (texture(noise, vec2(slow * 0.33, 0.3)).r - 0.5) * 0.45;
	float ruts = max(tracks(here.g, kind, wander), tracks(here.b, kinds / KINDS, wander));
	vec2 steep = vec2(0.0);

	Spot spot;
	spot.e = e;
	spot.large = large;
	spot.mid = mid;
	spot.fine = fine;
	// In the middle of the road the map is too coarse to tell left from right.
	spot.streak = texture(noise, vec2((max(here.g + half_wide[kind], 1.1) - half_wide[kind]) * 0.55, slow)).r;
	spot.open = smoothstep(0.0, 1.5, here.g) * smoothstep(0.3, -0.5, e); // a square or a car park
	float ring = texture(noise, at * 0.031 + 0.4).r; // where people have been turning circles
	spot.track = mix(ruts, smoothstep(0.045, 0.0, abs(fract(ring * 7.0) - 0.5)) * 0.8, spot.open);
	spot.road = smoothstep(0.55, -0.15, e + (mid - 0.5) * 1.2);
	spot.wear = wear_of[kind];
	spot.roofed = hilly > 0.5 ? soft_relief(at, steep).g : 0.0;
#ifdef MOUTHS
	if (below) { // the wind and the cars carry snow in, less and less of it
		float inside = 1e3;
		for (int i = 0; i < mouths; i++) {
			inside = min(inside, -dot(at - mouth_at[i].xy, mouth_at[i].zw));
		}
		spot.roofed *= smoothstep(-1.0, 15.0, inside + (spot.streak - 0.5) * 22.0 + (mid - 0.5) * 6.0);
	}
#endif
	float snow = snow_lying(at, spot);
	float bare = 1.0 - snow;
	float ice = bare * smoothstep(0.36, 0.62, mid * 0.6 + large * 0.5);

	// The road, wherever one can see any of it. Outside it is soaked with salt water,
	// in a tunnel dry but for what drips off the cars.
	vec3 colour = vec3(0.0);
	float rough = 0.78;
	vec2 grain = vec2(0.0);
	float paint = 0.0;
	if (bare > 0.01 && !gone) {
		Marks marks = marks_at(at, px, py, fine - 0.5 + (mid - 0.5) * 2.0);
		float drip = 1.35 * smoothstep(0.50, 0.68, large * 0.55 + mid * 0.45 + 0.05 * ruts);
		Road road = road_at(at, px, py, marks, large, mid, fine, ruts, mix(0.85 + 0.75 * mid, drip, spot.roofed), mix(ice, 0.4, spot.roofed));
		colour = road.colour;
		rough = road.rough;
		grain = road.lean;
		paint = road.paint * bare;
	}

	vec3 white = mix(vec3(0.60, 0.61, 0.65), vec3(0.80, 0.82, 0.86), fine);
	// Slush and grit near the traffic.
	white = mix(white, vec3(0.33, 0.31, 0.30), spot.road * (0.35 + 0.45 * mid) * 0.75 * spot.wear);
	white = mix(white, vec3(0.10, 0.095, 0.09) * (0.6 + 0.8 * mid), spot.roofed);
	ALBEDO = mix(colour, white, snow);
	ROUGHNESS = mix(rough, 0.78, snow);
	SPECULAR = mix(0.55, 0.35, snow);

	// Standing slush: dark, mirror-smooth water with a grey, soaked rim.
	float pool = 0.0;
	if (e < 0.5) {
		ivec2 cell = ivec2(floor((at - middle) / 16.0)) + ivec2(size / 32.0);
		vec4 how = texelFetch(puddle_how, cell, 0);
		if (how.a > 0.5) {
			vec4 where = texelFetch(puddle_where, cell, 0);
			vec2 from = at - where.xy;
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
	bare = max(bare, water * (1.0 - floes));
	grain *= 1.0 - water;
	paint *= 1.0 - soaked;

	// Small relief: snow pressed by tyres and wind, smooth ice. Headlights graze it
	// at a low angle, which exaggerates every bump, so it is gentle and has two sizes.
	float step_by = 0.35;
	vec2 slope = vec2(texture(noise, (at + vec2(step_by, 0.0)) * 0.9).r, texture(noise, (at + vec2(0.0, step_by)) * 0.9).r) - fine;
	vec2 broad = vec2(texture(noise, (at + vec2(0.9, 0.0)) * 0.11).r, texture(noise, (at + vec2(0.0, 0.9)) * 0.11).r) - mid;
	vec2 lean = slope * mix(0.17, 0.05, spot.road) + broad * 0.22;
	lean *= mix(1.0, 0.45, spot.road); // a road is driven flat
	lean = lean * mix(1.0, 0.2, bare) + grain * bare;
	vec3 bump = -vec3(lean.x, 0.0, lean.y) - vec3(steep.x, 0.0, steep.y);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	// Glass beads in the paint send light back to where it came from. One's own headlights shine
	// from close to the eye, so it is enough to let the paint face the eye a little.
	NORMAL = normalize(NORMAL + VIEW * 0.22 * paint);

	// Snow crystals that catch the lamps.
	float near = smoothstep(14.0, 2.0, -VERTEX.z);
	vec2 flake = floor(at * 160.0);
	float glint = step(0.9965, hash(flake + floor(VIEW.xy * 26.0)));
	ROUGHNESS = mix(ROUGHNESS, 0.12, glint * near * snow);
#ifdef MOUTHS
	if (gone) {
		discard;
	}
#endif
}
