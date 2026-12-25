shader_type spatial;
// Whatever stands behind the shop windows, lit by itself. COLOR is paint or the tint of the
// light, its alpha a quarter of the brightness. UV is in metres, UV2 the kind of a part and a
// number of its own.
// The snow of the ground runs on under the houses, higher than the floors of the shops. So what
// stands behind a pane is drawn as if it were pressed flat against the glass, in its right order:
// CUSTOM0 is that pane, x and z of the way it faces, how far out it lies, and 1. And it is only
// drawn where one looks through that pane: CUSTOM1 is its middle along the wall, half its width,
// its foot and its top. Else a room at a corner would show through the wall round the corner.

#include "res://shaders/kit_village_print.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
varying flat vec2 what;
varying vec3 ray_across;
varying vec3 ray_up;
varying vec3 ray_out;
varying float up;
varying flat vec4 pane;
varying flat vec4 rim;
varying flat vec3 eye;
varying vec3 place;

float hash(vec2 p) {
	p = fract((p + 3.7) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

float slot(vec2 q, vec2 half_size, float soft) {
	vec2 d = abs(q) - half_size;
	return 1.0 - smoothstep(-soft, soft, max(d.x, d.y));
}

void vertex() {
	what = UV2;
	up = NORMAL.y;
	vec3 up_axis = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ray_out = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ray_across = normalize(cross(ray_out, up_axis) + vec3(1e-5));
	ray_up = cross(ray_across, ray_out);
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	pane = CUSTOM0;
	rim = CUSTOM1;
	place = VERTEX;
	if (CUSTOM0.w > 0.5) {
		vec3 out_there = vec3(CUSTOM0.x, 0.0, CUSTOM0.y);
		eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float before = dot(eye, out_there) - CUSTOM0.z;
		float behind = CUSTOM0.z - dot(VERTEX, out_there);
		if (before > 0.02 && behind > 0.0) {
			vec4 on_glass = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(mix(eye, VERTEX, before / (before + behind)), 1.0);
			POSITION.z = mix(on_glass.z / on_glass.w, POSITION.z / POSITION.w, 0.04) * POSITION.w;
		}
	}
}

// The back wall of a shop, `at` in metres.
vec3 back_wall(vec2 at, float own, float soft) {
	int look = int(own * 4.99);
	vec3 plaster = vec3(0.80, 0.77, 0.72);
	float spots = 0.55 + 0.75 * exp(-pow((fract(at.x / 1.5) - 0.5) * 2.6, 2.0)) * smoothstep(0.4, 3.2, at.y);
	vec3 c = plaster * spots * mix(0.62, 1.0, smoothstep(0.0, 2.6, at.y));
	if (look == 0) { // lit niches with bags and shoes
		vec2 grid = vec2(1.25, 0.62);
		vec2 cell = floor((at - vec2(0.0, 0.55)) / grid);
		vec2 p = at - vec2(0.0, 0.55) - (cell + 0.5) * grid;
		float in_rows = step(0.0, cell.y) * step(cell.y, 2.5) * step(0.18, hash(cell + own * 31.0));
		float hole = slot(p, vec2(0.54, 0.25), soft) * in_rows;
		c = mix(c * 0.55, vec3(1.35, 1.22, 1.0) * (0.75 + 0.7 * smoothstep(-0.25, 0.25, p.y)), hole);
		for (int k = -1; k <= 1; k++) {
			float h = hash(cell + vec2(float(k) * 7.0, own * 50.0));
			vec2 q = p - vec2(float(k) * 0.34, -0.25 + 0.10 + 0.05 * h);
			float bag = slot(q, vec2(0.085 + 0.05 * h, 0.10 + 0.05 * h), soft);
			float grip = 1.0 - smoothstep(0.010, 0.012 + soft, abs(length((q - vec2(0.0, 0.10 + 0.05 * h)) * vec2(1.0, 0.8)) - 0.065));
			vec3 dye = h < 0.3 ? vec3(0.03) : (h < 0.5 ? vec3(0.42, 0.03, 0.03) : (h < 0.75 ? vec3(0.40, 0.21, 0.09) : vec3(0.62, 0.56, 0.48)));
			c = mix(c, dye, max(bag, grip * step(0.0, q.y)) * hole);
		}
	} else if (look == 1) { // a rail with clothes
		float n = floor(at.x / 0.11);
		float bay = floor(at.x / 2.4);
		float h = hash(vec2(n, own * 90.0));
		float rail = step(0.22, hash(vec2(bay, own * 70.0)));
		float x = at.x - bay * 2.4;
		float hung = smoothstep(0.14, 0.14 + soft, x) * (1.0 - smoothstep(2.24, 2.24 + soft, x)) * rail;
		float foot = 0.72 + 0.35 * hash(vec2(floor(at.x / 0.55), own * 20.0));
		float cloth = hung * smoothstep(foot - soft, foot + soft, at.y) * (1.0 - smoothstep(1.92, 1.92 + soft, at.y));
		float round_it = 0.55 + 0.45 * sin(fract(at.x / 0.11) * 3.1416);
		vec3 dye = h < 0.38 ? vec3(0.05) : (h < 0.58 ? vec3(0.62, 0.56, 0.46) : (h < 0.76 ? vec3(0.38, 0.22, 0.10) : (h < 0.88 ? vec3(0.45, 0.03, 0.05) : vec3(0.10, 0.12, 0.22))));
		c = mix(c * 1.15, dye * round_it * 1.1, cloth * smoothstep(0.25, 0.04, soft));
		c = mix(c, vec3(0.22), cloth * smoothstep(0.04, 0.25, soft));
		c = mix(c, vec3(0.05), hung * slot(vec2(0.0, at.y - 1.97), vec2(1.0, 0.018), soft));
		c += vec3(0.7, 0.62, 0.5) * hung * exp(-pow((at.y - 2.25) * 4.0, 2.0));
	} else if (look == 3) { // a jeweller: dark bronze, a row of small bright cases
		float leaf = floor(at.x / 0.8);
		c = vec3(0.30, 0.17, 0.08) * spots * (0.75 + 0.4 * hash(vec2(leaf, own * 40.0)));
		c *= 1.0 - 0.55 * (1.0 - smoothstep(0.008, 0.01 + soft, min(fract(at.x / 0.8), 1.0 - fract(at.x / 0.8)) * 0.8));
		vec2 p = vec2((fract(at.x / 1.6) - 0.5) * 1.6, at.y - 1.42);
		float open = slot(p, vec2(0.42, 0.30), soft);
		c = mix(c, vec3(1.6, 1.42, 1.15) * (0.7 + 0.7 * smoothstep(-0.3, 0.3, p.y)), open);
		c = mix(c, vec3(0.10, 0.08, 0.10), open * smoothstep(0.17, 0.17 - soft, length((p + vec2(0.0, 0.16)) * vec2(1.0, 0.8))));
		c += vec3(0.9, 0.62, 0.30) * exp(-pow((at.y - 2.75) * 7.0, 2.0)) * 0.8;
	} else if (look == 4) { // tall folds of cloth between strips of light
		float x = fract(at.x / 2.3) * 2.3;
		float strip = 1.0 - smoothstep(0.05, 0.06 + soft, abs(x - 1.15));
		c = mix(vec3(0.62, 0.52, 0.42), vec3(0.46, 0.05, 0.08), step(0.5, hash(vec2(floor(at.x / 2.3 + 0.5), own * 11.0))));
		c *= (0.62 + 0.38 * sin(at.x * 27.0 + 1.6 * sin(at.x * 4.1))) * (0.55 + 0.75 * exp(-abs(x - 1.15) * 1.7));
		c = mix(c, vec3(2.0, 1.8, 1.5), strip * step(0.15, at.y) * step(at.y, 2.9));
	} else { // a big picture on a plain wall
		vec2 p = vec2(mod(at.x, 4.2) - 2.1, at.y - 1.62);
		float frame = slot(p, vec2(0.84, 1.29), soft);
		c = mix(c, vec3(0.05), frame);
		c = mix(c, fashion(p / vec2(1.56, 2.5) + 0.5, floor(own * 97.0 + floor(at.x / 4.2)), max(soft, 0.01)) * 1.15, slot(p, vec2(0.78, 1.25), soft));
	}
	return c;
}

void fragment() {
	if (pane.w > 0.5) {
		vec3 out_there = vec3(pane.x, 0.0, pane.y);
		float before = dot(eye, out_there) - pane.z;
		float behind = max(pane.z - dot(place, out_there), 0.0);
		vec3 through = mix(eye, place, before / (before + behind));
		if (before < 0.02 || abs(dot(through, vec3(pane.y, 0.0, -pane.x)) - rim.x) > rim.y || through.y < rim.z || through.y > rim.w) {
			discard;
		}
	}
	int kind = int(what.x + 0.5);
	float own = what.y;
	float soft = clamp(max(fwidth(UV.x), fwidth(UV.y)) * 0.7, 0.004, 0.5);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float power = COLOR.a * 4.0;
	vec3 seen = vec3(0.5);
	float gloss = 0.9;
	if (kind == 0) { // a thing under the spots of the ceiling
		float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
		seen = vec3((0.42 + 0.42 * up) + 0.42 * facing * facing);
		seen += vec3(0.05) * facing;
	} else if (kind == 1) {
		seen = back_wall(UV, own, soft);
	} else if (kind == 2) { // a ceiling with rows of spots
		vec2 p = (fract(UV / vec2(1.5, 1.3)) - 0.5) * vec2(1.5, 1.3);
		float spot = 1.0 - smoothstep(0.055, 0.06 + soft, length(p));
		seen = vec3(0.48, 0.46, 0.43) + vec3(5.0, 4.6, 4.0) * spot * min(1.0, 0.08 / soft);
	} else if (kind == 3) { // a floor of pale stone
		vec2 near = min(fract(UV / 0.9), 1.0 - fract(UV / 0.9)) * 0.9;
		seen = vec3(0.50, 0.47, 0.42) * (0.75 + 0.4 * texture(noise, UV * 0.2).r) * (1.0 - 0.3 * (1.0 - smoothstep(0.006, 0.008 + soft, min(near.x, near.y))));
	} else if (kind == 4) { // a lit poster, UV from 0 to 1
		seen = fashion(UV, floor(own), max(fwidth(UV.y) * 3.0, 0.008));
	} else if (kind == 5) { // a side wall
		seen = vec3(0.70, 0.66, 0.60) * mix(0.5, 0.95, smoothstep(0.0, 2.8, UV.y));
	} else if (kind == 6) { // rooms of the hotel, traced against a box
		vec2 grid = vec2(3.6, 3.5);
		vec2 cell = floor(UV / grid);
		vec2 p = UV - cell * grid;
		vec3 ray = -vec3(dot(VIEW, ray_across), dot(VIEW, ray_up), dot(VIEW, ray_out));
		ray.z = min(ray.z, -0.02);
		const float DEEP = 4.2;
		vec3 far = vec3(ray.x > 0.0 ? grid.x : 0.0, ray.y > 0.0 ? grid.y : 0.0, -DEEP);
		vec3 reach = (far - vec3(p, 0.0)) / (ray + vec3(1e-5));
		float hit = min(reach.x, min(reach.y, reach.z));
		vec3 at = vec3(p, 0.0) + ray * hit;
		float h = hash(cell + own * 60.0);
		float h2 = hash(cell + 27.0);
		vec3 paper = mix(vec3(0.62, 0.40, 0.20), vec3(0.70, 0.58, 0.42), h2);
		seen = hit == reach.z ? paper : (hit == reach.y ? (ray.y > 0.0 ? vec3(0.72, 0.64, 0.52) : vec3(0.25, 0.15, 0.08)) : paper * 0.85);
		if (hit == reach.z && at.y < 1.15 && abs(at.x - 1.8) < 1.05) seen = vec3(0.20, 0.10, 0.05); // the head of a bed
		vec3 bulb = vec3(0.5 + 2.6 * step(0.5, h2), 1.35, -DEEP + 0.4);
		vec3 off = at - bulb;
		seen *= 0.50 + 1.5 / (0.35 + dot(off, off) * 0.9);
		float open_width = mix(0.35, 1.0, hash(cell + 63.0));
		float side = abs(p.x - 1.8) / 1.8;
		float cloth = smoothstep(open_width - 0.03, open_width, side);
		seen = mix(seen, vec3(0.95, 0.70, 0.42) * (0.75 + 0.25 * sin(p.x * 40.0)) * 0.75, cloth);
		seen *= h < 0.16 ? 0.10 : mix(0.65, 1.2, hash(cell + 5.0));
		seen *= 1.0 - 0.9 * (1.0 - smoothstep(0.03, 0.035 + soft, min(p.x, grid.x - p.x)));
		gloss = 0.12;
	} else if (kind == 7) { // bottles on lit shelves behind a bar
		vec2 grid = vec2(0.105, 0.46);
		vec2 cell = floor(UV / grid);
		vec2 p = UV - cell * grid;
		float h = hash(cell + own * 40.0);
		float bottle = slot(p - vec2(0.052, 0.13), vec2(0.036, 0.13), soft);
		bottle = max(bottle, slot(p - vec2(0.052, 0.30), vec2(0.013, 0.07), soft)) * step(0.12, h);
		vec3 dye = h < 0.4 ? vec3(0.55, 0.22, 0.03) : (h < 0.6 ? vec3(0.06, 0.22, 0.06) : (h < 0.8 ? vec3(0.75, 0.62, 0.40) : vec3(0.30, 0.03, 0.02)));
		vec3 shelf = vec3(1.25, 0.95, 0.55) * mix(1.25, 0.65, p.y / grid.y);
		seen = mix(mix(shelf, dye, bottle), shelf * 0.62, smoothstep(0.02, 0.09, soft));
		seen *= 1.0 - 0.85 * slot(vec2(0.0, p.y - 0.44), vec2(1.0, 0.018), soft);
	} else if (kind == 8) { // a wall of lit wood, for halls
		float n = floor(UV.x / 0.42);
		seen = vec3(0.70, 0.38, 0.15) * (0.75 + 0.4 * hash(vec2(n, own * 30.0))) * mix(0.55, 1.25, smoothstep(0.0, 3.0, UV.y));
		seen *= 1.0 - 0.6 * (1.0 - smoothstep(0.012, 0.014 + soft, min(fract(UV.x / 0.42), 1.0 - fract(UV.x / 0.42)) * 0.42));
		float glow = exp(-pow((fract(UV.x / 3.6) - 0.5) * 3.4, 2.0));
		seen *= 0.62 + 0.75 * glow;
	} else if (kind == 10 && own < 0.0) { // the lit underside of a slab, UV from its middle
		seen = vec3(0.55 + 0.9 * exp(-pow(fract(UV.x / 1.5 + 0.5) - 0.5, 2.0) * 14.0 - UV.y * UV.y * 1.3));
	} else if (kind == 10) { // tall glazing of a hall, lamps under its ceiling, things standing about
		float bay = floor(UV.x / 1.55);
		float near = min(fract(UV.x / 1.55), 1.0 - fract(UV.x / 1.55)) * 1.55;
		float glow = 0.38 + 0.95 * exp(-pow((UV.y - 3.5) * 0.62, 2.0)) * (0.8 + 0.4 * hash(vec2(floor(UV.x / 3.1), own * 9.0)));
		seen = vec3(1.0, 0.90, 0.78) * glow;
		float shelf = texture(noise, vec2(UV.x * 0.13 + own, 0.3)).r;
		float things = smoothstep(-0.15, 0.15, 0.5 + 2.6 * smoothstep(0.42, 0.66, shelf) - UV.y);
		seen = mix(seen, vec3(0.16, 0.10, 0.06), things * 0.75);
		seen *= 1.0 - 0.9 * (1.0 - smoothstep(0.035, 0.04 + soft, near));
		seen *= 1.0 - 0.85 * (1.0 - smoothstep(0.03, 0.035 + soft, abs(UV.y - 2.9)));
		gloss = 0.12;
	} else { // even light: lamps, bands, glazing far inside
		seen = vec3(1.0);
	}
	ALBEDO = vec3(0.01);
	EMISSION = seen * tint * power;
	ROUGHNESS = gloss;
	SPECULAR = gloss < 0.5 ? 0.5 : 0.1;
}
