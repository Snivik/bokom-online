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
uniform vec2 glass_half = vec2(0.72, 0.86); // half width at the base, height
uniform float glass_taper = 0.135;
uniform float ice_wiped = 0.0; // ice the blades are scraping at
uniform float ice_edge = 0.1; // ice where no blade reaches
uniform float fog = 0.0; // breath on the inside
uniform float warmth = 0.0; // of the glass; it thaws first where the warm air comes up
// Lamps to flare: position in the world, and colour times brightness.
uniform vec3 lamp_at[16];
uniform vec3 lamp_colour[16];
uniform int lamp_count = 0;

const float SWEEP_FROM = 0.07;
const float SWEEP_TO = 1.66;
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
	float a = (atan(q.y, q.x) - SWEEP_FROM) / (SWEEP_TO - SWEEP_FROM);
	if (r < 0.10 || r > blade || a < 0.0 || a > 1.0) return vec4(-999.0, -999.0, 0.0, 0.0);
	int i = int(a * 127.0);
	return vec4(mix(crossed[i], crossed[min(i + 1, 127)], fract(a * 127.0)), 1.0, a * 127.0);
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
	float lately = reach * smoothstep(9.0, 5.5, age); // with the wipers off, ice closes over again

	// Distance from the edge of the glass, for frost.
	float width = glass_half.x - glass_taper * p.y / glass_half.y;
	float edge = min(min(width - abs(p.x), p.y + 0.01), glass_half.y - p.y);
	// Ice grows inwards from the edges and in patches.
	float crystals = n * 0.55 + n2 * 0.30 + n3 * 0.20 + 0.30 * smoothstep(0.13, 0.0, edge);
	float thawed = 0.30 * warmth * smoothstep(0.24, 0.0, p.y);
	float bar = mix(1.02, 0.16, mix(ice_edge, ice_wiped, reach)) + thawed;
	float ice = smoothstep(bar, bar + 0.16, crystals);
	// Under the blades it comes off in arcs, thinner with every stroke.
	vec2 hub = p.x < pivot_b.x + 0.06 ? pivot_a : pivot_b;
	float arc = length(p - hub);
	float ridges = texture(noise, vec2(arc * 3.1, hub.x)).r * 0.62 + texture(noise, vec2(arc * 11.0, 0.7)).r * 0.30 + n * 0.12 + n3 * 0.16;
	float first = smoothstep(4.0, 9.0, wiped.x - wiped.y); // the first stroke in a while leaves more
	float scraped = mix(1.05, 0.42, ice_wiped) - 0.14 * first * ice_wiped + thawed * 0.6;
	ice = mix(ice, smoothstep(scraped, scraped + 0.13, ridges) * (0.75 + 0.25 * smoothstep(0.0, RHYTHM, age)), lately);
	// UV2 tells the panes of the side windows apart.
	float slush = slush_on(p + UV2, wiped, n2, n3, 0.7 * smoothstep(0.50, 0.66, ridges));
	float solid = smoothstep(0.02, 0.30, slush);
	float frost = mix(ice * (0.55 + 0.75 * n2), 0.55 + 2.6 * n3 * n3 + 0.9 * (n2 - 0.4), solid);
	// Powder: single grains at first, then a crust of fine ones between them.
	int spoke = int(wiped.w);
	float thick = powder_edge * (1.0 + 0.6 * smoothstep(0.07, 0.0, edge)); // it gathers at the rim
	if (reach > 0.5) thick = mix(powder[spoke].x, powder[min(spoke + 1, 127)].x, fract(wiped.w));
	float seed = reach * powder[spoke].y;
	vec2 at = p + UV2;
	float grain = max(grains(at, 75.0, 0.65 * thick, seed), max(grains(at, 150.0, 1.4 * thick, seed + 0.3), grains(at, 280.0, 1.6 * thick, seed + 0.6)));
	float fine = texture(noise, at * 47.0 + seed * 0.13).r * 0.55 + n3 * 0.30 + n * 0.35;
	float crust = smoothstep(1.00 - 1.05 * thick, 1.36 - 1.05 * thick, fine) * 0.75 + 0.38 * thick;
	float dusted = min(max(crust, grain * (0.55 + 0.4 * thick)), 0.93) * (1.0 - solid);
	// Fog clears first where the warm air comes up, and never evenly.
	float breath = fog * smoothstep(1.05 - fog, 1.45 - fog, n * 0.7 + 0.45 + 0.35 * smoothstep(0.02, 0.22, p.y));
	breath = clamp(breath, 0.0, 0.93);

	float wet = wetness * (1.0 - 0.75 * max(ice_edge * (1.0 - reach), ice_wiped)); // frozen drops do not run
	wet = min(wet + wetting.y * step(wiped.x, wetting.x) * exp((wetting.x - clock) * 0.25), 1.9);
	vec3 bend = drops(p, 210.0, age, 0.40 * wet);
	vec3 big = drops(p + 0.37, 96.0, age * 0.8, 0.30 * wet);
	bend = mix(bend, big, big.z);
	// A thin film of melt just behind the blade.
	float film = reach * exp(-age * 5.0) * 0.5;

	vec3 seen = textureLod(screen, clamp(SCREEN_UV + bend.xy * vec2(-0.09, 0.15), 0.002, 0.998), 2.0).rgb;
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
	float ice_cover = clamp(ice * (0.86 + 0.3 * n2), 0.0, 0.985) * (1.0 - bend.z);
	float fog_cover = breath * (1.0 - ice_cover) * (1.0 - 0.8 * bend.z);
	vec3 smeared = through_ice * ice_cover + (through_fog + around * 0.35) * fog_cover;
	// Powder glows softly with the lamps and tail lights behind it.
	vec3 through_powder = textureLod(screen, SCREEN_UV, 4.0).rgb * 0.55 + textureLod(screen, SCREEN_UV, 6.0).rgb * 0.45 + around * 0.25;
	smeared = mix(smeared, through_powder * (0.75 + 0.95 * grain), dusted);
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
		flare += lamp_colour[i] * (line * 0.16 + veil * (0.35 + 1.1 * (frost + film + bend.z * 0.4) + 1.6 * breath + 1.3 * ice + 1.2 * dusted));
	}

	float cover = clamp(max(max(solid * 0.97, max(ice_cover, dusted)), fog_cover) + bend.z * 0.94, 0.0, 1.0);
	vec3 tint = mix(vec3(0.75, 0.80, 0.88), vec3(0.56, 0.52, 0.47), solid); // road slush is dirty
	ALBEDO = tint * (frost * (1.0 - bend.z) + fog_cover * 0.16) + vec3(0.80, 0.86, 0.95) * dusted * (0.55 + 1.0 * grain);
	EMISSION = drop_light + smeared + mirrored * (1.0 - 0.7 * ice_cover) + flare;
	ALPHA = cover;
	if (debug_reflection > 0.5) { EMISSION = mirrored; ALBEDO = vec3(0.0); ALPHA = 1.0; }
	ROUGHNESS = 0.6;
	SPECULAR = 0.0;
}

void light() {
	// Frost glows whichever side the lamp is on.
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.045 + 0.07 * abs(dot(NORMAL, LIGHT)));
}
