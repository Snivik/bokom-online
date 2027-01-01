shader_type spatial;
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled;
// Car glass at night: melting snow, wipers, frost, a faint reflection of the
// dashboard, and lamps that flare along the wiper scratches.
// UV is in metres on the glass: x from the centre line, y up from the base.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D reflection : filter_linear, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float reflect_strength = 1.0;
uniform float wipers = 1.0;
uniform float debug_reflection = 0.0;
uniform float clock = 0.0;
uniform float wetness = 1.0;
uniform vec2 crossed[128]; // per angle: clock when a blade last crossed it, and the time before that
// Slush on the glass, each piece on its own; see thrown_slush.gd.
uniform vec4 slush_at[32]; // where (x, y), how big, when it landed
uniform vec4 slush_how[32]; // which way it was flung, how much is left, shape: above 0 a lump, below 0 specks
uniform int slush_count = 0;
// Dry powder from the car in front; see glass_powder.gd.
uniform vec2 powder[128]; // per angle: how thick, and the stroke that wiped it last
uniform float powder_edge = 0.0; // how thick where no blade reaches
uniform vec2 wetting = vec2(-99.0, 0.0); // last splash of water: when, and how much
uniform vec2 pivot_a = vec2(-0.52, -0.02);
uniform vec2 pivot_b = vec2(0.08, -0.02);
uniform float blade = 0.60;
uniform float sweep_to = 1.66; // angle at which the blades turn back
uniform vec2 glass_half = vec2(0.72, 0.86); // half width at the base, height
uniform float glass_taper = 0.135;
// The tiles of this window, row by row from the bottom left; see glass_pane.gd.
uniform sampler2D tile_air : filter_nearest, repeat_disable; // temperature, fog inside, alcohol, warm air
uniform sampler2D tile_still : filter_nearest, repeat_disable; // ice, snow, water where no blade reaches
uniform sampler2D tile_swept : filter_nearest, repeat_disable; // under the blades, and when the last stroke began
uniform sampler2D tile_before : filter_nearest, repeat_disable; // the same before that stroke
uniform vec2 tile_half = vec2(0.625, 0.469); // half the width and the height they cover
uniform vec4 states[2]; // where the states meet, in degrees
uniform float missing[24]; // share each part of the blades leaves in this stroke
uniform float missed[24]; // and in the one before
uniform float began = -999.0; // when this stroke began
uniform float run = 0.0; // how far hot water has run up the glass, in metres
uniform float side_pane = 0.0; // 1 on the side windows
uniform float show_tiles = 0.0; // paint the temperatures on the glass
// Lamps to flare: position in the world, and colour times brightness.
uniform vec3 lamp_at[16];
uniform vec3 lamp_colour[16];
uniform int lamp_count = 0;

const float SWEEP_FROM = 0.07;
const float RHYTHM = 2.3; // seconds in which drops and scraped ice come back

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Clock times when a blade last crossed this spot and the time before; z is 1 where one reaches, w its angle.
vec4 wiped_at(vec2 p, vec2 pivot) {
	vec2 q = p - pivot;
	float r = length(q);
	float a = (atan(q.y, q.x) - SWEEP_FROM) / (sweep_to - SWEEP_FROM);
	if (r < 0.10 || r > blade || a < 0.0 || a > 1.0) return vec4(-999.0, -999.0, 0.0, 0.0);
	int i = int(a * 127.0);
	return vec4(mix(crossed[i], crossed[min(i + 1, 127)], fract(a * 127.0)), 1.0, a * 127.0);
}

// Smooth between the four tiles around a spot.
vec4 tiles(sampler2D from, vec2 p) {
	ivec2 size = textureSize(from, 0);
	vec2 g = vec2(p.x + tile_half.x, p.y) / vec2(2.0 * tile_half.x, tile_half.y) * vec2(size) - 0.5;
	ivec2 b = ivec2(floor(g));
	vec2 f = fract(g);
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		vec2 w = mix(1.0 - f, f, vec2(o));
		sum += texelFetch(from, clamp(b + o, ivec2(0), size - 1), 0) * w.x * w.y;
	}
	return sum;
}

// Ice, snow and water under the blades. Where the blade has not passed yet in this stroke, what lay there before.
vec3 swept(vec2 p, float crossed_at) {
	ivec2 size = textureSize(tile_swept, 0);
	vec2 g = vec2(p.x + tile_half.x, p.y) / vec2(2.0 * tile_half.x, tile_half.y) * vec2(size) - 0.5;
	ivec2 b = ivec2(floor(g));
	vec2 f = fract(g);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		vec2 w = mix(1.0 - f, f, vec2(o));
		ivec2 at = clamp(b + o, ivec2(0), size - 1);
		vec4 now = texelFetch(tile_swept, at, 0);
		sum += (crossed_at >= now.a - 0.002 ? now.rgb : texelFetch(tile_before, at, 0).rgb) * w.x * w.y;
	}
	return sum;
}

vec3 state_colour(float t) {
	if (t < states[0].x) return vec3(0.35, 0.45, 1.0);
	if (t < states[0].y) return vec3(0.35, 0.80, 1.0);
	if (t < states[0].z) return vec3(0.45, 1.0, 0.75);
	if (t < states[0].w) return vec3(0.55, 1.0, 0.25);
	if (t < states[1].x) return vec3(1.0, 0.80, 0.15);
	return vec3(1.0, 0.25, 0.12);
}

// How thick the slush is here. `rest` is what one pass of a blade leaves behind.
float slush_on(vec2 p, vec4 wiped, float n2, float n3, float rest) {
	float most = 0.0;
	for (int i = 0; i < slush_count; i++) {
		vec4 at = slush_at[i];
		vec4 how = slush_how[i];
		float stretch = length(how.xy);
		vec2 d = p - at.xy;
		float far = at.z * stretch * 1.5;
		if (dot(d, d) > far * far || wiped.y > at.w) continue; // elsewhere, or wiped twice
		vec2 along = how.xy / stretch;
		vec2 q = vec2(dot(d, along) / stretch, dot(d, vec2(-along.y, along.x))) / at.z;
		float r = length(q);
		float body;
		if (how.w > 0.0) {
			// A lump, with fingers where it burst on the glass.
			float fingers = textureLod(noise, q / max(r, 0.01) * 0.11 + how.w, 0.0).r;
			r = r * (1.75 - 1.3 * fingers) + (n2 - 0.5) * 0.55 + (n3 - 0.5) * 0.45 + (1.0 - how.z) * 0.7;
			body = smoothstep(1.0, 0.72, r) * (0.72 + 0.5 * n2);
		} else {
			// Specks, thinning out towards the edge.
			vec2 cell = mat2(vec2(cos(how.w), sin(how.w)), vec2(-sin(how.w), cos(how.w))) * d * 80.0;
			vec2 id = floor(cell);
			float h = hash(id + how.w * 13.0);
			float size = (0.08 + 0.36 * h * h * h) * how.z * step(hash(id + how.w * 5.0), 0.62 - 0.60 * r);
			vec2 off = (vec2(hash(id + 4.7), hash(id + 8.9)) - 0.5) * (1.0 - 2.0 * size); // anywhere in its cell
			body = smoothstep(size, size * 0.55, length(fract(cell) - 0.5 - off)) * step(0.03, size);
		}
		most = max(most, body * (wiped.x > at.w ? rest : 1.0));
	}
	return most;
}

// Grains of powder. More of them show as `thick` goes from 0 to 1, each in its own place.
float grains(vec2 p, float cells, float thick, float seed) {
	vec2 cell = p * cells + seed * vec2(17.31, 9.73);
	vec2 id = floor(cell);
	float h = hash(id + 3.1);
	float size = 0.10 + 0.26 * h * h;
	vec2 off = (vec2(hash(id + 4.7), hash(id + 8.9)) - 0.5) * (1.0 - 2.0 * size);
	return smoothstep(size, size * 0.45, length(fract(cell) - 0.5 - off)) * step(hash(id + 1.3), thick);
}

// Drops: xy is the bend of the glass, z is coverage.
vec3 drops(vec2 p, float cells, float age, float keep) {
	vec2 id = floor(p * cells);
	vec2 f = fract(p * cells) - 0.5;
	float h = hash(id + cells);
	float h2 = hash(id * 1.7 + 5.0);
	vec2 off = (vec2(hash(id + 9.1), hash(id + 3.3)) - 0.5) * 0.5;
	float born = 0.15 + h2 * RHYTHM * 2.1;
	float grow = clamp((age - born) * 2.5, 0.0, 1.0);
	float radius = mix(0.12, 0.40, h * h) * grow * step(1.0 - keep, hash(id + 21.0));
	vec2 q = f - off;
	q *= mat2(vec2(1.0, 0.25 * (h - 0.5)), vec2(0.0, 0.9));
	float r = length(q);
	float inside = smoothstep(radius, radius * 0.72, r) * step(0.02, radius);
	return vec3(q / max(radius, 0.02) * inside, inside);
}

void fragment() {
	vec2 p = UV;
	vec4 wiped = vec4(-999.0, -999.0, 0.0, 0.0);
	if (wipers > 0.5) {
		vec4 other = wiped_at(p, pivot_b);
		wiped = wiped_at(p, pivot_a);
		if (other.x > wiped.x || wiped.z < 0.5) wiped = other;
	}
	float age = clamp(clock - wiped.x, 0.0, 99.0);
	float n = texture(noise, p * 1.9).r;
	float n2 = texture(noise, p * 11.0).r;
	float n3 = texture(noise, p * 23.0 + 0.4).r;
	float reach = wiped.z;
	float still_dry = reach * smoothstep(9.0, 5.5, age); // with the wipers off, drops close over the arcs again

	// What the tiles say. A little wobble hides their edges.
	vec2 on = p + UV2;
	vec2 wobble = on + (vec2(n, n2) - 0.5) * 0.030;
	vec4 air = tiles(tile_air, wobble);
	vec3 lies = reach > 0.5 ? swept(p, wiped.x) : tiles(tile_still, wobble).rgb;
	float warm = smoothstep(states[0].y, states[0].z, air.r); // slush gets wet and clear
	float hot = smoothstep(states[0].z, states[0].w + 4.0, air.r);

	// Distance from the edge of the glass, for frost.
	float width = glass_half.x - glass_taper * p.y / glass_half.y;
	float edge = min(min(width - abs(p.x), p.y + 0.01), glass_half.y - p.y);
	// Breath starts where the glass is hottest, with a soft, uneven rim.
	float breath = smoothstep(0.02, 0.75, air.g * 1.15 + (n - 0.5) * 0.30 * smoothstep(0.0, 0.3, air.g) + (n2 - 0.5) * 0.10 * air.g);
	breath *= (0.80 + 0.14 * air.g) * (0.90 + 0.10 * n3);

	// Ice: a crust that grows in patches and from the edges, the same under the blades and beside them.
	float crystals = n * 0.55 + n2 * 0.30 + n3 * 0.20 + 0.30 * smoothstep(0.13, 0.0, edge);
	float bar = mix(1.02, 0.16, lies.r);
	float ice = smoothstep(bar, bar + 0.16, crystals);
	// The blades leave arcs in whatever lies under them.
	vec2 hub = p.x < pivot_b.x + 0.06 ? pivot_a : pivot_b;
	float arc = length(p - hub);
	float ridges = texture(noise, vec2(arc * 3.1, hub.x)).r * 0.62 + texture(noise, vec2(arc * 11.0, 0.7)).r * 0.30 + n * 0.12 + n3 * 0.16;
	ice = mix(ice, ice * (0.80 + 0.45 * smoothstep(0.45, 0.70, ridges)), reach); // they only scratch it
	float leaves = 0.0; // what the clogged parts of a blade miss
	if (reach > 0.5) {
		int which = p.x < pivot_b.x + 0.06 ? 0 : 12;
		float part = clamp((arc - 0.10) / (blade - 0.10) * 12.0 - 0.5 + (n3 - 0.5) * 0.9, 0.0, 10.99);
		int k = which + int(part);
		bool fresh = wiped.x >= began - 0.002;
		leaves = fresh ? mix(missing[k], missing[k + 1], fract(part)) : mix(missed[k], missed[k + 1], fract(part));
	}
	// UV2 tells the panes of the side windows apart.
	float slush = slush_on(on, wiped, n2, n3, 0.7 * smoothstep(0.50, 0.66, ridges));
	// Slush smeared by the blades: arcs, broader and wetter as it warms up.
	float pushed = reach * clamp(lies.g * mix(0.75, 2.3, leaves), 0.0, 1.0);
	float turn = atan(p.y - hub.y, p.x - hub.x);
	float drag = textureLod(noise, vec2(turn * 0.16 + arc * 0.9, arc * 7.3), 0.0).r * 0.6 + textureLod(noise, vec2(turn * 0.45, arc * 21.0 + 0.3), 0.0).r * 0.4; // streaks along the stroke
	float arcs = ridges * 0.55 + drag * 0.50 + leaves * 0.30;
	float smudge = smoothstep(1.02 - 0.95 * pushed, 1.30 - 0.95 * pushed, arcs) * step(0.01, pushed) * (0.30 + 0.62 * pushed) * (1.0 - 0.45 * warm);
	float solid = smoothstep(0.02, 0.30, slush);
	float frost = mix(ice * (0.55 + 0.75 * n2), 0.55 + 2.6 * n3 * n3 + 0.9 * (n2 - 0.4), solid);
	// Powder: single grains at first, then a crust of fine ones between them.
	int spoke = int(wiped.w);
	float thick = powder_edge * (1.0 + 0.6 * smoothstep(0.07, 0.0, edge)); // it gathers at the rim
	if (reach > 0.5) thick = mix(powder[spoke].x, powder[min(spoke + 1, 127)].x, fract(wiped.w));
	// Snow that lies on the glass looks the same, only thicker.
	thick = clamp(thick + lies.g * mix(1.15, 0.30, reach), 0.0, 1.0);
	float seed = reach * powder[spoke].y;
	vec2 at = on;
	float grain = max(grains(at, 75.0, 0.65 * thick, seed), max(grains(at, 150.0, 1.4 * thick, seed + 0.3), grains(at, 280.0, 1.6 * thick, seed + 0.6)));
	float fine = texture(noise, at * 47.0 + seed * 0.13).r * 0.55 + n3 * 0.30 + n * 0.35;
	float crust = smoothstep(1.00 - 1.05 * thick, 1.36 - 1.05 * thick, fine) * 0.75 + 0.38 * thick;
	float dusted = min(max(crust, grain * (0.55 + 0.4 * thick)), 0.93) * (1.0 - solid);

	float wet = wetness * (0.30 + 1.5 * lies.b + 0.5 * warm * lies.g) * (1.0 - 0.8 * lies.r); // frozen drops do not run
	wet = min(wet + wetting.y * step(wiped.x, wetting.x) * exp((wetting.x - clock) * 0.25), 1.9);
	vec3 bend = drops(p, 210.0, age, 0.40 * wet);
	vec3 big = drops(p + 0.37, 96.0, age * 0.8, 0.30 * wet);
	bend = mix(bend, big, big.z);
	// Hot water runs: the wind drives crooked trickles up the windscreen, and back along the side windows.
	vec2 flowing = side_pane > 0.5 ? vec2(on.y - on.x * 0.32, on.x + on.y * 0.32) : on.xy;
	float wander = (texture(noise, vec2(flowing.x * 0.35, flowing.y * 0.45)).r - 0.5) * 1.9 + (texture(noise, vec2(flowing.x * 1.3, flowing.y * 1.9 + 0.4)).r - 0.5) * 0.55;
	float lane_at = flowing.x * 62.0 + wander;
	float lane = floor(lane_at);
	float chance = hash(vec2(lane, 7.0));
	float beside = abs(fract(lane_at) - 0.5);
	float bead = texture(noise, vec2(lane * 0.317, flowing.y * (0.9 + chance) - run * (0.4 + chance))).r;
	float thin = mix(0.05, 0.17, chance * chance) * (0.6 + 0.6 * smoothstep(0.45, 0.75, bead));
	float trickle = hot * smoothstep(0.08, 0.6, lies.b) * step(0.42, chance + lies.b * 0.45) * smoothstep(thin + 0.05, thin, beside) * smoothstep(0.46, 0.60, bead + 0.12 * lies.b) * (1.0 - ice);
	vec2 across_it = side_pane > 0.5 ? vec2(-0.3, 1.0) : vec2(1.0, 0.0);
	bend = mix(bend, vec3(across_it * (fract(lane_at) - 0.5) / max(thin, 0.02) * 0.45 + vec2(0.0, (bead - 0.55) * 0.8), 0.75), trickle);
	// A thin film of melt just behind the blade, and washer fluid until it dries.
	float film = max(reach * exp(-age * 5.0) * 0.5, 0.0);
	float fluid = smoothstep(0.03, 0.45, air.b) * (1.0 - bend.z);
	bend.xy += (vec2(n2, n3) - 0.5) * 1.3 * fluid * (1.0 - bend.z);

	vec3 seen = textureLod(screen, clamp(SCREEN_UV + bend.xy * vec2(-0.09, 0.15) * mix(1.0, 0.35, fluid), 0.002, 0.998), 2.0).rgb;
	float rim = bend.z * dot(bend.xy, bend.xy);
	vec3 drop_light = seen * (1.0 - 0.6 * rim) * bend.z;
	// Ice and fog let light through but smear it: the street turns into soft blots.
	vec2 warp = SCREEN_UV + (vec2(n2, n3) - 0.5) * 0.03 * ice;
	vec3 around = textureLod(screen, SCREEN_UV, 8.0).rgb;
	// Feathery crystals: thick ones glow with whatever light is about, thin ones let shapes through.
	float n4 = texture(noise, p * vec2(41.0, 29.0) + n * 0.8).r;
	float feathers = 1.0 - abs(2.0 * fract(n2 * 1.7 + n4 * 0.9) - 1.0);
	vec3 through_ice = mix(textureLod(screen, clamp(warp, 0.002, 0.998), 5.0).rgb, around * vec3(0.95, 1.0, 1.1), 0.45) * (0.40 + 1.15 * feathers * feathers + 0.35 * n3);
	vec3 through_fog = textureLod(screen, SCREEN_UV, 5.2).rgb * 0.65 + textureLod(screen, SCREEN_UV, 7.0).rgb * 0.35;
	float ice_cover = clamp(ice * (0.86 + 0.3 * mix(n2, drag, reach * 0.7)), 0.0, 0.985) * (1.0 - bend.z);
	float fog_cover = breath * (1.0 - ice_cover) * (1.0 - 0.8 * bend.z);
	vec3 smeared = through_ice * ice_cover + (through_fog + around * 0.35) * fog_cover;
	// Powder glows softly with the lamps and tail lights behind it.
	vec3 through_powder = textureLod(screen, SCREEN_UV, 4.0).rgb * 0.55 + textureLod(screen, SCREEN_UV, 6.0).rgb * 0.45 + around * 0.25;
	smeared = mix(smeared, through_powder * (0.75 + 0.95 * grain), dusted);
	// Smudged by the blades: wet streaks, bright where they are thin.
	smeared = mix(smeared, through_powder * (0.45 + 1.05 * drag), smudge);
	// Slush is dark and solid from inside; light only gets through where it is thin.
	smeared = mix(smeared, around * vec3(0.85, 0.92, 1.0) * (0.07 + 1.1 * exp(-slush * 4.5) + 0.35 * n3 * n3), solid);

	// The dashboard, mirrored in the glass.
	float facing = abs(dot(NORMAL, VIEW));
	float fresnel = 0.04 + 0.96 * pow(1.0 - facing, 5.0);
	vec3 mirrored = texture(reflection, vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y)).rgb;
	mirrored *= fresnel * 1.9 * reflect_strength * (1.0 - bend.z * 0.7);

	// Lamps flare across fine scratches left by the blades, plus a soft veil.
	vec2 q = p - (p.x < pivot_b.x + 0.05 ? pivot_a : pivot_b);
	vec2 tangent_uv = normalize(vec2(-q.y, q.x));
	tangent_uv = normalize(tangent_uv + (hash(floor(vec2(length(q) * 900.0, 1.0))) - 0.5) * 0.05);
	vec3 scratch = (INV_VIEW_MATRIX * vec4(TANGENT * tangent_uv.x + BINORMAL * tangent_uv.y, 0.0)).xyz;
	vec3 right = (INV_VIEW_MATRIX * vec4(TANGENT, 0.0)).xyz;
	vec3 rise = (INV_VIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz;
	vec3 here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 flare = vec3(0.0);
	float streaky = 0.25 + 1.5 * pow(texture(noise, vec2(length(q) * 9.0, 0.15)).r, 2.0) + 0.5 * hash(vec2(floor(length(q) * 2300.0), 7.0));
	for (int i = 0; i < lamp_count; i++) {
		vec3 to_lamp = normalize(lamp_at[i] - here);
		vec3 h = to_lamp + to_eye;
		float off = length(h);
		float across = dot(h, scratch);
		float line = exp(-across * across * 21000.0) * exp(-off * 8.5) * streaky * wipers * reach;
		float veil = exp(-off * 18.0) * 0.16 + exp(-off * 5.0) * 0.016;
		// Each drop is a tiny lens holding an upside-down picture of the lamp.
		vec2 image = vec2(dot(h, right), dot(h, rise)) * 0.8;
		vec2 miss = bend.xy + image;
		flare += lamp_colour[i] * bend.z * exp(-dot(miss, miss) * 55.0) * 2.2;
		flare += lamp_colour[i] * (line * 0.16 + veil * (0.35 + 1.1 * (frost + film + bend.z * 0.4) + 1.6 * breath + 1.3 * ice + 1.2 * max(dusted, smudge)));
	}

	float cover = clamp(max(max(solid * 0.97, max(ice_cover, max(dusted, smudge))), fog_cover) + bend.z * 0.94, 0.0, 1.0);
	vec3 tint = mix(vec3(0.75, 0.80, 0.88), vec3(0.56, 0.52, 0.47), solid); // road slush is dirty
	ALBEDO = tint * (frost * (1.0 - bend.z) + fog_cover * 0.16) + vec3(0.80, 0.86, 0.95) * (dusted * (0.55 + 1.0 * grain) + smudge * (1.0 - dusted) * (0.25 + 0.75 * drag));
	vec3 fluid_light = seen * vec3(0.80, 0.93, 1.05);
	EMISSION = mix(drop_light + smeared, fluid_light, fluid * 0.75 * (1.0 - cover)) + mirrored * (1.0 - 0.7 * ice_cover) + flare;
	ALPHA = mix(cover, 1.0, fluid * 0.75 * (1.0 - cover));
	if (show_tiles > 0.01) {
		vec2 grid = vec2(on.x + tile_half.x, on.y) / vec2(2.0 * tile_half.x, tile_half.y) * vec2(textureSize(tile_air, 0));
		vec2 line = smoothstep(vec2(0.06), vec2(0.02), min(fract(grid), 1.0 - fract(grid)));
		vec3 colour = state_colour(texelFetch(tile_air, clamp(ivec2(floor(grid)), ivec2(0), textureSize(tile_air, 0) - 1), 0).r);
		float much = show_tiles * mix(0.30, 0.75, max(line.x, line.y));
		EMISSION = mix(EMISSION, colour * 0.22, much);
		ALBEDO *= 1.0 - much;
		ALPHA = max(ALPHA, much);
	}
	if (debug_reflection > 0.5) { EMISSION = mirrored; ALBEDO = vec3(0.0); ALPHA = 1.0; }
	ROUGHNESS = 0.6;
	SPECULAR = 0.0;
}

void light() {
	// Frost glows whichever side the lamp is on.
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.045 + 0.07 * abs(dot(NORMAL, LIGHT)));
}
