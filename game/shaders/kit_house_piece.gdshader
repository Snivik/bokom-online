shader_type spatial;
render_mode cull_disabled;
// Balconies, doors, pipes and all else that hangs on houses, drawn many at once
// (town/kit/house_pieces.gd). Vertex colour: paint, and in .a what it is made of, 0..255.
// INSTANCE_CUSTOM: a second paint, and floor(floodlight x 10) + a number of its own from 0 to 1.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

const int PLAIN = 0, PAINTED = 1, SNOW = 2, GLASS = 3, GLOW = 4, BARS = 5, BALUSTERS = 6, GUARD = 7, NET = 8, SHEET = 9, ICE = 10, FAN = 11, IRON = 12, GLOW_PAINT = 13, WINDOW = 14, BRICKS = 15;
const vec3 SNOW_WHITE = vec3(0.70, 0.73, 0.79);

varying flat int stuff;
varying flat vec4 own;
varying vec3 world;
varying flat vec2 side;
varying vec2 spot; // world metres on whichever plane the face lies in

void vertex() {
	stuff = int(COLOR.a * 255.0 + 0.5);
	own = INSTANCE_CUSTOM;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 way = abs(mat3(MODEL_MATRIX) * NORMAL);
	spot = way.y > max(way.x, way.z) ? world.xz : vec2(way.x > way.z ? world.z : world.x, world.y);
	side = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xz + 1e-6);
}

float line(float off, float half_wide, float soft) {
	return smoothstep(half_wide + soft, max(half_wide - soft * 0.3, 0.0), abs(off));
}

void fragment() {
	float flood = floor(own.a) * 0.1;
	float self = fract(own.a);
	float n = texture(noise, spot * 0.35).r;
	float fine = texture(noise, spot * 1.9).r;
	vec2 width = fwidth(UV);
	float soft = clamp(max(width.x, width.y) * 0.7, 0.001, 0.3);
	vec3 colour = COLOR.rgb * (0.72 + 0.5 * n);
	vec3 shine = vec3(0.0);
	float rough = 0.82;
	float metal = 0.0;
	float spec = 0.35;
	float there = 1.0;
	vec3 lean = vec3(0.0);
	if (stuff == PAINTED) {
		colour = own.rgb * COLOR.rgb * (0.78 + 0.6 * n) * (0.9 + 0.2 * fine);
	} else if (stuff == SHEET) {
		colour = own.rgb * COLOR.rgb * (0.66 + 0.55 * n) * (0.88 + 0.12 * cos(UV.x * 57.0) * smoothstep(0.03, 0.01, soft));
		lean = TANGENT * sin(UV.x * 57.0) * 0.45 * smoothstep(0.03, 0.01, soft);
		rough = 0.6;
	} else if (stuff == SNOW) {
		colour = SNOW_WHITE * (0.80 + 0.34 * fine);
		lean = (VIEW_MATRIX * vec4(fine - 0.5, 0.0, n - 0.5, 0.0)).xyz * 0.6;
		rough = 0.93;
		spec = 0.25;
	} else if (stuff == IRON) {
		colour = COLOR.rgb;
		rough = 0.5;
		spec = 0.5;
	} else if (stuff == GLASS || stuff == WINDOW) {
		// Glazing of balconies: junk, plants and washing behind it; some have a lamp on.
		float lit = step(stuff == WINDOW ? 0.35 : 0.93, self);
		float pile = fract(sin(floor(UV.x / 0.47) * 12.99 + self * 78.2) * 437.5);
		float dark = step(UV.y, pile * 1.25 - 0.3) * step(abs(fract(UV.x / 0.47) - 0.5), 0.45);
		vec3 warm = mix(vec3(1.0, 0.62, 0.30), vec3(1.0, 0.82, 0.60), fract(self * 37.0));
		colour = mix(vec3(0.014, 0.016, 0.020), vec3(0.05, 0.045, 0.04), dark * 0.8);
		shine = warm * lit * mix(0.30, 0.07, dark) * (0.6 + 0.6 * smoothstep(0.0, 1.4, UV.y));
		rough = 0.08;
		spec = 0.6;
	} else if (stuff == GLOW) {
		shine = COLOR.rgb * 4.0;
		colour = vec3(0.0);
	} else if (stuff == GLOW_PAINT) {
		shine = own.rgb * COLOR.rgb * 1.6;
		colour = vec3(0.05);
	} else if (stuff == BARS) {
		// An iron rail: upright bars, two rings of ornament between them.
		float gap = 0.115;
		float upright = line((fract(UV.x / gap) - 0.5) * gap, 0.0065, soft);
		vec2 c = vec2((fract(UV.x / (gap * 4.0)) - 0.5) * gap * 4.0, UV.y - 0.48);
		float ring = max(line(length(c) - 0.15, 0.008, soft), line(length(c) - 0.07, 0.007, soft)) * step(0.4, fract(own.a * 7.0));
		float flat_bar = max(line(UV.y - 0.10, 0.011, soft), line(UV.y - 0.84, 0.011, soft));
		there = max(max(upright, ring), flat_bar);
		there = mix(there, 0.30 + 0.5 * flat_bar, smoothstep(0.012, 0.05, soft));
		colour = COLOR.rgb;
		rough = 0.5;
	} else if (stuff == GUARD) {
		// A window guard: bars with a sun in the corner, as welded in every yard.
		float gap = 0.13;
		float bars = line((fract(UV.x / gap) - 0.5) * gap, 0.007, soft);
		vec2 c = UV - vec2(0.75, 0.0);
		if (self > 0.45) {
			float ray = (fract(atan(c.x, c.y) / 0.2618) - 0.5) * 0.2618 * length(c);
			bars = max(line(length(c) - 0.35, 0.009, soft), line(ray, 0.007, soft) * step(0.35, length(c)));
		}
		there = max(bars, max(line(UV.y - 0.55, 0.009, soft), line(UV.y - 1.15, 0.009, soft)));
		there = mix(there, 0.32, smoothstep(0.012, 0.05, soft));
		colour = mix(vec3(0.05, 0.05, 0.055), mix(vec3(0.42), vec3(0.16, 0.09, 0.06), step(0.6, fract(self * 13.0))), step(0.3, fract(self * 13.0)));
		rough = 0.6;
	} else if (stuff == BALUSTERS) {
		float gap = 0.24;
		float x = (fract(UV.x / gap) - 0.5) * gap;
		float y = UV.y / 0.72;
		float r = 0.045 + 0.040 * exp(-pow((y - 0.33) / 0.20, 2.0)) - 0.014 * exp(-pow((y - 0.78) / 0.1, 2.0));
		if (y < 0.07 || y > 0.93) r = 0.085;
		there = line(x, r, soft);
		there = mix(there, 0.55, smoothstep(0.03, 0.12, soft));
		lean = TANGENT * (x / r) * 1.2;
		colour = mix(own.rgb, vec3(0.48, 0.45, 0.40), 0.5) * (0.7 + 0.4 * n) * (1.0 - 0.45 * pow(abs(x / r), 3.0));
	} else if (stuff == NET) {
		// Torn dust net over scaffolding: folds between the ties, holes with ragged edges.
		vec2 at = vec2(dot(world.xz, side), world.y);
		soft = clamp(fwidth(at.x) + fwidth(at.y), 0.001, 0.3);
		float hang = texture(noise, at * vec2(0.16, 0.035)).r;
		float tear = texture(noise, at * vec2(0.055, 0.075) + 0.4).r + 0.10 * (texture(noise, at * 0.7).r - 0.5);
		vec2 weave = abs(fract(at / 0.02) - 0.5);
		there = 1.0 - smoothstep(0.70, 0.705, tear);
		float tie = min(abs(fract(at.x / 2.5) - 0.5) * 2.5, abs(fract(at.y / 2.0) - 0.5) * 2.0);
		colour = own.rgb * (0.65 + 0.7 * hang) * (0.8 + 0.4 * n) * mix(1.0, 0.7 + 0.6 * step(0.25, max(weave.x, weave.y)), smoothstep(0.008, 0.002, soft));
		colour *= 0.62 + 0.38 * smoothstep(0.02, 0.35, tie);
		lean = TANGENT * (texture(noise, at * vec2(0.16, 0.035) + vec2(0.01, 0.0)).r - hang) * 9.0;
		there *= 0.90;
		rough = 0.95;
	} else if (stuff == ICE) {
		colour = vec3(0.45, 0.52, 0.58) * (0.7 + 0.5 * fine);
		rough = 0.12;
		spec = 0.7;
	} else if (stuff == FAN) {
		vec2 c = UV - vec2(0.29, 0.27);
		float r = length(c);
		float grille = 0.5 + 0.5 * cos(r * 220.0) * smoothstep(0.012, 0.004, soft);
		colour = mix(COLOR.rgb * (0.7 + 0.4 * n), vec3(0.05) + 0.10 * grille, step(r, 0.215));
	} else if (stuff == BRICKS) {
		vec2 b = vec2(UV.x / 0.26 + 0.5 * mod(floor(UV.y / 0.085), 2.0), UV.y / 0.085);
		vec2 f = abs(fract(b) - 0.5);
		float joint = max(smoothstep(0.44, 0.48, f.x), smoothstep(0.36, 0.45, f.y)) * smoothstep(0.03, 0.01, soft);
		colour = own.rgb * (0.65 + 0.5 * n) * (1.0 - 0.4 * joint);
	}
	// Bars thinner than a pixel become a fine screen, which the smoothing turns into grey.
	if (there < 0.98) {
		float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (there <= grain * 0.98 + 0.01) discard;
	}
	shine += colour * flood * vec3(1.0, 0.70, 0.40) * 0.13;
	shine += colour * vec3(1.0, 0.70, 0.46) * 0.026; // the street's light, thrown back up by the snow
	ALBEDO = colour;
	EMISSION = shine;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL = normalize(NORMAL + lean);
}
