// The road under the snow, in two layers: asphalt, and what lies on it (paint, tar,
// patches, iron). Used by the ground and by the decks of flyovers. It knows nothing
// of snow; whoever includes it lays that on top.

uniform sampler2D asphalt : repeat_enable, filter_linear_mipmap_anisotropic; // lean, stone, cracks; from tools/make_road.gd
uniform sampler2D road_signs : repeat_disable, filter_linear_mipmap_anisotropic, hint_default_black;

// --- What lies on the asphalt ---------------------------------------------------

struct Marks {
	float paint; // how much of this spot is painted
	vec3 colour; // of that paint
	float tar; // seams and sealed cracks
	float mended; // lies in a patch
	float tone; // of the patch, 0 to 1
	float iron;
	float iron_high; // 0 in the grooves of a cover, 1 on top
};

// Metres of paint and of gap for each kind of line, ГОСТ Р 51256-2018: 1.1, 1.5, 1.5, 1.6, 1.14.1.
const vec2 DASHES[5] = {vec2(1.0, 0.0), vec2(1.0, 3.0), vec2(3.0, 9.0), vec2(3.0, 1.0), vec2(0.4, 0.6)};

// The share of a stretch `wide` metres long, around `x`, that lies between -half and half.
float covered(float x, float half_line, float wide) {
	return clamp((min(x + wide * 0.5, half_line) - max(x - wide * 0.5, -half_line)) / wide, 0.0, 1.0);
}

float dash_until(float u, vec2 dash) {
	float whole = dash.x + dash.y;
	float turn = floor(u / whole);
	return turn * dash.x + min(u - turn * whole, dash.x);
}

// The same for a row of dashes: exact, so a far line fades to its average and never flickers.
float dashed(float u, vec2 dash, float wide) {
	return dash.y > 0.0 ? (dash_until(u + wide * 0.5, dash) - dash_until(u - wide * 0.5, dash)) / wide : 1.0;
}

#ifdef MARKS
// Written by RoadMarks.pictures(): for each cell where its list starts and how long it is, and the
// lists, two pixels to a thing. The first one is enough to know that a thing is too far to the side.
uniform sampler2D mark_cells : repeat_disable, filter_nearest;
uniform sampler2D mark_things : repeat_disable, filter_nearest;
uniform vec2 mark_corner; // of the first cell
const float MARK_CELL = 4.0;

// `px` and `py`: how far one pixel goes on the road, to the right and down the screen.
Marks marks_at(vec2 at, vec2 px, vec2 py, float shaky) {
	Marks m = Marks(0.0, vec3(0.80, 0.80, 0.77), 0.0, 0.0, 0.5, 0.0, 0.0);
	ivec2 cell = ivec2(floor((at - mark_corner) / MARK_CELL));
	ivec2 cells = textureSize(mark_cells, 0);
	if (cell.x < 0 || cell.y < 0 || cell.x >= cells.x || cell.y >= cells.y) {
		return m;
	}
	int list = int(texelFetch(mark_cells, cell, 0).r + 0.5);
	int first = (list / 32) * 2;
	int many = list % 32;
	int row = textureSize(mark_things, 0).x;
	vec2 here = at - mark_corner - (vec2(cell) + 0.5) * MARK_CELL;
	float near = 0.2 + length(px) + length(py);
	float hidden = 0.0;
	for (int i = 0; i < many; i++) {
		int n = first + i * 2;
		vec4 place = texelFetch(mark_things, ivec2(n % row, n / row), 0);
		vec2 line = place.xy;
		float across = here.x * line.y - here.y * line.x - place.z;
		if (abs(across) > place.w + near) {
			continue;
		}
		vec4 how = texelFetch(mark_things, ivec2(n % row + 1, n / row), 0);
		int kind = int(how.z + 0.5);
		float half_long = (how.y - how.x) * 0.5;
		float along = dot(here, line);
		float from_middle = along - (how.x + how.y) * 0.5;
		if (kind <= 10) { // a line from one place to another
			float wide = max(abs(px.x * line.y - px.y * line.x) + abs(py.x * line.y - py.y * line.x), 0.004);
			float far = max(abs(dot(px, line)) + abs(dot(py, line)), 0.004);
			if (kind == 10) {
				m.tar = max(m.tar, covered(across + shaky * 0.10, place.w, wide + 0.01) * covered(from_middle, half_long + 0.03, far));
			} else {
				float there = covered(across, place.w, wide) * covered(from_middle, half_long, far);
				if (there > 0.0) {
					m.paint += there * dashed(how.w + along, DASHES[kind], far);
				}
			}
		} else { // lies around a place: patches, signs, covers
			vec2 right = vec2(-line.y, line.x);
			vec2 q = vec2(-across, from_middle);
			vec2 half_size = vec2(place.w, half_long);
			if (abs(q.y) > half_long + 0.2) {
				continue;
			}
			if (kind < 20) {
				vec2 inside = half_size - abs(q + shaky * 0.07);
				float soft = max(length(px) + length(py), 0.01) * 0.5;
				float rim = min(inside.x, inside.y);
				float in_it = smoothstep(-soft, soft, rim);
				m.mended = max(m.mended, in_it);
				m.tone = mix(m.tone, how.w, in_it);
				m.tar = max(m.tar, in_it * (1.0 - smoothstep(0.035, 0.05 + soft, rim)) * step(0.35, how.w));
				hidden = max(hidden, kind == 12 ? in_it : 0.0);
			} else {
				int sign = kind - 20;
				vec2 whole = half_size * 2.0;
				vec2 uv = q / whole;
				if (max(abs(uv.x), abs(uv.y)) < 0.49) {
					vec2 corner = vec2(float(sign % 8), float(sign / 8));
					vec2 scale = vec2(1.0, -1.0) / whole / vec2(8.0, 2.0);
					vec2 gx = vec2(dot(px, right), dot(px, line)) * scale;
					vec2 gy = vec2(dot(py, right), dot(py, line)) * scale;
					// No further than the small versions in which signs do not touch yet.
					vec3 seen = textureGrad(road_signs, (corner + vec2(uv.x, -uv.y) + 0.5) / vec2(8.0, 2.0), clamp(gx, -0.02, 0.02), clamp(gy, -0.02, 0.02)).rgb;
					if (sign >= 14) {
						m.iron = max(m.iron, seen.r);
						m.iron_high = mix(m.iron_high, seen.g * (1.0 - 0.6 * seen.b), seen.r);
					} else if (seen.r > 0.0) {
						m.paint += seen.r;
						m.colour = mix(m.colour, vec3(0.42, 0.035, 0.025), clamp(seen.g / seen.r, 0.0, 1.0));
						m.colour = mix(m.colour, vec3(0.03), clamp(seen.b / seen.r, 0.0, 1.0));
					}
				}
			}
		}
	}
	m.paint = min(m.paint, 1.0) * (1.0 - hidden) * (1.0 - m.iron);
	return m;
}
#endif

// --- The surface ------------------------------------------------------------------

struct Road {
	vec3 colour;
	float rough;
	vec2 lean; // which way it slopes, for the light
	float paint; // what is left of the paint
};

// Asphalt of a Moscow winter with its marks. The three noises are samples of the town's noise
// at 0.018, 0.11 and 0.9 to a metre. `rut`: 1 where all tyres run. `damp`: 0 dry, 1 wet, more: a film of water.
// `glazed`: how much of that film has frozen smooth.
Road road_at(vec2 at, vec2 px, vec2 py, Marks m, float large, float mid, float fine, float rut, float damp, float glazed) {
	Road r;
	float pixel = max(length(px), length(py)); // metres
	// Far away the stones are only their average.
	vec4 grain = pixel < 0.06 ? textureGrad(asphalt, at / 1.8, px / 1.8, py / 1.8) : vec4(0.5, 0.5, 0.40, 0.0);
	// The same picture four times as large, turned, for cracks and the uneven colour of old asphalt.
	mat2 turned = mat2(vec2(0.137, 0.053), vec2(-0.053, 0.137));
	vec4 broad = textureLod(asphalt, turned * at, log2(max((pixel * 0.35 + min(length(px), length(py)) * 0.65) * 150.0, 1.0)));
	float fresh = m.mended * step(m.tone, 0.45); // some patches are new and black, some old and pale
	float stone = mix(0.32, grain.b, smoothstep(0.03, 0.006, pixel)) ;
	float bare_stone = 0.55 + 0.45 * rut - 0.4 * fresh; // tyres wear the tar off the stones

	vec3 tar = mix(vec3(0.042, 0.040, 0.038), vec3(0.066, 0.064, 0.061), mid);
	vec3 colour = tar + vec3(0.175, 0.170, 0.162) * stone * bare_stone * (0.75 + 0.5 * broad.b);
	colour *= 0.72 + 0.56 * large + 0.35 * (mid - 0.5);
	colour *= mix(1.0, mix(0.62, 1.18, m.tone), m.mended);
	// Oil and rubber darken the ruts a little, salt whitens what no tyre touches.
	colour *= 1.0 - 0.16 * rut;
	colour = mix(colour, vec3(0.20, 0.195, 0.19), (1.0 - rut) * smoothstep(0.42, 0.75, mid * 0.6 + fine * 0.4) * 0.34 * (1.0 - min(damp, 1.0)));
	float tired = smoothstep(0.40, 0.62, large) * (1.0 - m.mended);
	float crack = broad.a * tired * smoothstep(0.05, 0.015, pixel);
	colour *= 1.0 - 0.72 * crack;
	float rough = mix(0.88, 0.70, rut) - 0.10 * grain.b;

	// Tar in the seams: black, smooth, a little proud.
	colour = mix(colour, vec3(0.012, 0.012, 0.013), m.tar * 0.88);
	rough = mix(rough, 0.42, m.tar);

	// Paint, scraped by ploughs and studs: gone from the tops of the stones first, more so in the ruts.
	float worn = 0.30 + 0.34 * rut + 0.55 * (mid - 0.5) + 0.50 * (large - 0.5);
	float close = smoothstep(0.02, 0.004, pixel);
	float flakes = mix(0.5, 0.35 + 0.45 * grain.b + 0.35 * (fine - 0.5), close) + 0.7 * (fine - 0.5);
	float left = smoothstep(worn - 0.20, worn + 0.16, flakes + 0.16) * (1.0 - 0.8 * crack);
	r.paint = m.paint * left;
	vec3 paint = m.colour * (0.80 + 0.25 * fine) * (0.86 + 0.14 * grain.b);
	colour = mix(colour, paint, r.paint);
	rough = mix(rough, 0.52, r.paint);

	// Iron: rusty in the grooves, polished on top.
	colour = mix(colour, mix(vec3(0.022, 0.017, 0.013), vec3(0.085, 0.078, 0.072), m.iron_high), m.iron);
	rough = mix(rough, mix(0.85, 0.36, m.iron_high), m.iron);

	r.lean = (grain.rg - 0.5) * mix(0.55, 0.34, rut) * (1.0 - 0.6 * m.tar) * (1.0 - 0.55 * r.paint) * (1.0 - 0.8 * m.iron);

	// Water darkens the road, fills the pores and shines; paint stays pale under it.
	float wet = min(damp, 1.0);
	colour *= mix(1.0, mix(0.40, 0.72, r.paint), wet);
	float film = smoothstep(0.75, 1.5, damp) * (1.0 - 0.35 * grain.b * close);
	rough = mix(rough, mix(0.40, 0.30, rut), wet);
	rough = mix(rough, mix(0.24, 0.13, glazed), film);
	r.lean *= 1.0 - 0.45 * wet - 0.42 * film;
	// Far away the grain is too small to see, but it still scatters the light.
	float unseen = smoothstep(0.004, 0.03, pixel);
	r.rough = sqrt(clamp(rough * rough + 0.035 * unseen * (1.0 - 0.8 * film), 0.0, 1.0));
	r.colour = colour;
	return r;
}
