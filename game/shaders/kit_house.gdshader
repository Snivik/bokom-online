shader_type spatial;
// Walls, ledges and roof of one house; town/kit/houses.gd builds the mesh.
// UV: metres along the wall (whole bays) and above its foot. UV2: metres from
// the start of the wall, and its length. Vertex colour, as numbers 0..255:
// r what the surface is, g what the ground floor is, b 1 second paint + 2 real
// balconies hang here, a first floor with balconies + 16 x every how many (ledges: their shade).
// Windows are holes with a real depth, and the rooms behind them are ray-traced,
// so both shift as you drive past.

instance uniform vec3 tint : source_color = vec3(0.55, 0.53, 0.50);
instance uniform vec3 tint2 : source_color = vec3(0.35, 0.33, 0.30); // ground floor, stripes or end walls
instance uniform vec4 grid = vec4(3.4, 3.3, 4.3, 30.0); // bay, storey, height of the ground floor, of the walls
instance uniform vec4 pane = vec4(0.72, 0.95, 1.75, 0.2); // half width, half height, middle above the floor, depth in the wall
instance uniform vec4 how = vec4(0.0, 0.15, 0.0, 1.0); // seed, share of lit windows, floodlight, finish
instance uniform vec4 more = vec4(0.0); // surrounds, window frames, what takes the second paint, garlands
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;

const int PANEL = 0, PLASTER = 1, BRICK = 2, GLASS = 3, GRID = 4, SHEET = 5, RAW = 6; // finish
const int WINDOWS = 0, BALCONY = 1, LOGGIA = 2, STAIRS = 3, BLANK = 4, NARROW = 6, SHAFT = 7; // columns
const int SHOP = 1, ARCHED = 2, DOOR = 3, LOBBY = 4, PASSAGE = 5, SHUT = 6, CAT = 8; // ground floor
const int STONE = 16, SNOW = 17, DENTILS = 18, ROOF = 19, FIRST = 20, SECOND = 21, CONCRETE = 22, SOFFIT = 23, RED_BRICK = 24, LAMP_BAND = 25;
const vec3 SNOW_WHITE = vec3(0.70, 0.73, 0.79);

#include "res://shaders/frosted.gdshaderinc"

varying flat ivec4 code;

void vertex() {
	code = ivec4(COLOR * 255.0 + 0.5);
}

float hash(vec2 p) {
	p = fract((p + how.x) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

float box(vec2 q, vec2 half_size, float soft) {
	vec2 d = abs(q) - half_size;
	return 1.0 - smoothstep(-soft, soft, max(d.x, d.y));
}

// Below 0 inside the hole in the wall. 0 square, 1 round top, 2 balcony door with a window, 3 flat arch
float hole(vec2 q, vec2 h, int type) {
	float d = max(abs(q.x) - h.x, abs(q.y) - h.y);
	if (type == 1) {
		float spring = h.y - h.x;
		return q.y > spring ? length(vec2(q.x, q.y - spring)) - h.x : d;
	}
	if (type == 2) {
		float foot = 0.12 - pane.z;
		float door = max(abs(q.x + h.x - 0.38) - 0.38, abs(q.y - (h.y + foot) * 0.5) - (h.y - foot) * 0.5);
		return min(door, max(abs(q.x - 0.38) - h.x + 0.38, abs(q.y) - h.y));
	}
	if (type == 3) return max(d, length(vec2(q.x, q.y - h.y + 1.5)) - 1.5);
	return d;
}

float star(vec2 p, float size) {
	float turn = 6.2832 / 5.0;
	float a = mod(atan(p.x, p.y) + turn * 0.5, turn) - turn * 0.5;
	vec2 q = length(p) * vec2(sin(abs(a)), cos(a));
	return dot(q - vec2(0.0, size), normalize(vec2(0.62, 0.30)));
}

float cat(vec2 c, float mood) {
	float wag = sin(TIME * 1.3 + mood * 20.0);
	vec2 body = mood < 0.6 ? vec2(0.10, 0.17) : vec2(0.20, 0.10);
	float d = (length((c - vec2(0.0, body.y * 0.95)) / body) - 1.0) * body.x;
	vec2 head = c - (mood < 0.6 ? vec2(0.0, 0.365) : vec2(-0.17, 0.215));
	d = min(d, length(head * vec2(0.92, 1.08)) - 0.075);
	vec2 ear = vec2(abs(head.x) - 0.045, head.y - 0.055);
	d = min(d, max(abs(ear.x) + ear.y * 0.42 - 0.032, -ear.y - 0.02));
	float along = clamp((c.x - body.x * 0.7) / 0.22, 0.0, 1.0);
	return min(d, length(c - vec2(body.x * 0.7 + along * 0.22, 0.03 + along * along * (0.05 + 0.05 * wag))) - 0.022);
}

// Small lamps on a string: `off` metres beside it, `s` along it.
float bulbs(float off, float s, float gap, float soft) {
	float wide = max(0.022, soft);
	float on = exp(-off * off / (wide * wide));
	float dots = pow(0.5 + 0.5 * cos(6.2832 * s / gap), 6.0);
	return on * mix(dots, 0.32, smoothstep(gap * 0.12, gap * 0.4, soft)) * min(1.0, 0.055 / wide);
}

// The name over a shop, too far off to be read: strokes that might be letters.
float letters(vec2 q, float half_wide, float seed2, float soft) {
	vec2 at = vec2(q.x / 0.40, q.y / 0.44 + 0.5);
	float n = floor(at.x) + seed2 * 31.0;
	vec2 f = vec2(fract(at.x), at.y);
	float inside = step(abs(q.x), half_wide) * step(0.0, f.y) * step(f.y, 1.0) * step(f.x, 0.78);
	float ink = step(f.x, 0.18) * step(0.15, hash(vec2(n, 81.0))) + step(0.60, f.x) * step(0.35, hash(vec2(n, 82.0)));
	ink += step(0.82, f.y) * step(0.4, hash(vec2(n, 83.0))) + step(abs(f.y - 0.5), 0.09) * step(0.45, hash(vec2(n, 84.0))) + step(f.y, 0.18) * step(0.5, hash(vec2(n, 85.0)));
	return inside * mix(min(ink, 1.0), 0.45, smoothstep(0.02, 0.08, soft));
}

vec3 many_colours(float s) {
	return 0.5 + 0.5 * cos(6.2832 * (hash(vec2(s, 9.0)) + vec3(0.0, 0.33, 0.67)));
}

// What is seen of a room `room` metres wide, high and deep. `from` is where the look enters it.
vec3 look_in(vec3 from, vec3 ray, vec3 room, vec2 cell, bool office, out vec3 light) {
	vec3 far = vec3(ray.x > 0.0 ? room.x : 0.0, ray.y > 0.0 ? room.y : 0.0, -room.z);
	vec3 reach = (far - from) / (ray + vec3(1e-5));
	float hit = min(reach.x, min(reach.y, reach.z));
	vec3 at = from + ray * hit;
	float h2 = hash(cell + 27.0);
	float h3 = hash(cell + 41.0);
	vec3 paper = mix(vec3(0.75, 0.58, 0.36), vec3(0.62, 0.70, 0.60), h2);
	paper = mix(paper, vec3(0.80, 0.74, 0.66), step(0.6, h3));
	vec3 surface = paper * 0.8;
	if (hit == reach.y) {
		surface = ray.y > 0.0 ? vec3(0.85) : vec3(0.30, 0.18, 0.10);
	} else if (hit == reach.z) {
		surface = paper;
		// A dark wardrobe or cupboard, and a picture or shelf beside it.
		if (abs(at.x - room.x * (0.25 + 0.5 * h2)) < 0.5 && at.y < 2.0) surface *= 0.35;
		else if (abs(at.x - room.x * (0.75 - 0.5 * h2)) < 0.3 && abs(at.y - 1.75) < 0.2) surface *= vec3(0.6, 0.4, 0.35);
	}
	light = mix(vec3(1.0, 0.60, 0.26), vec3(1.0, 0.80, 0.55), h3);
	light = mix(light, vec3(0.72, 0.86, 1.0), step(0.88, h2));
	light = mix(light, vec3(0.95, 0.18, 0.85), step(0.975, h3)); // seedlings under a grow lamp
	vec3 lamp = vec3(room.x * 0.5, room.y - 0.45, -room.z * 0.47);
	if (office) {
		light = mix(vec3(0.80, 0.90, 1.0), vec3(1.0, 0.86, 0.66), step(0.7, h2));
		surface = hit == reach.y && ray.y > 0.0 ? vec3(0.7) + 2.2 * step(abs(fract(at.x / 1.5) - 0.5), 0.14) * step(abs(fract(at.z / 1.8) - 0.5), 0.33) : vec3(0.52) * (hit == reach.z ? 0.7 + 0.5 * hash(floor(at.xy / vec2(0.9, 0.7))) : 1.0);
		lamp.y = room.y + 0.6;
	}
	float glow = 1.0 / (0.35 + dot(at - lamp, at - lamp) * (office ? 0.22 : 0.55));
	vec3 seen = surface * light * glow;
	// The chandelier itself.
	vec3 to_lamp = lamp - from;
	float near = length(to_lamp - ray * clamp(dot(to_lamp, ray), 0.0, hit));
	return seen + (office ? 0.0 : 2.2 * smoothstep(0.17, 0.10, near)) * light;
}

void fragment() {
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 face = normalize(NORMAL);
	vec3 along = normalize(cross(face, up) + vec3(1e-5));
	float far_off = length(VERTEX);
	vec2 step_size = fwidth(UV);
	float soft = clamp(max(step_size.x, step_size.y) * 0.7, 0.004, 0.6);
	float close = smoothstep(0.045, 0.010, soft); // 1 where single bricks can be told apart
	float grime = texture(noise, UV * vec2(0.05, 0.02) + how.x * 0.013).r;
	float fine = texture(noise, UV * 0.9).r;
	vec2 tilt = vec2(0.0);
	vec3 colour = vec3(0.5);
	vec3 shine = vec3(0.0);
	float rough = 0.88;
	float spec = 0.3;
	float flood = how.z;
	int finish = int(how.w + 0.5);
	int second = int(more.z + 0.5); // 1 ground floor, 2 bands under the windows, 3 stripes, 4 ground and first floor, 5 plinth
	float feast = more.w;

	if (code.r >= 16) {
		vec3 stone = mix(tint * 1.2, vec3(0.46, 0.43, 0.38), 0.45) * (0.76 + 0.4 * grime);
		if (code.r == SNOW) {
			colour = SNOW_WHITE * (0.84 + 0.3 * fine);
			tilt = (vec2(fine, texture(noise, UV * 0.9 + 0.31).r) - 0.5) * 0.7;
			rough = 0.93;
			flood *= 0.5;
		} else if (code.r == DENTILS) {
			float tooth = smoothstep(0.24, 0.24 + soft / 0.42, abs(fract(UV.x / 0.42) - 0.5));
			colour = stone * mix(1.0, 0.36, tooth * smoothstep(0.42, 0.10, soft));
		} else if (code.r == ROOF) {
			// Sheet metal with standing seams, mostly under snow.
			float seam = smoothstep(0.42, 0.48, abs(fract(UV.x / 0.55) - 0.5));
			float lying = smoothstep(0.42, 0.52, float(code.a) / 255.0 - 0.5 + texture(noise, UV * vec2(0.21, 0.13)).r);
			colour = mix(tint2 * (1.0 - 0.5 * seam * close), SNOW_WHITE * (0.84 + 0.3 * fine), lying);
			tilt.x = (fine - 0.5) * 0.5 * lying;
			rough = mix(0.5, 0.92, lying);
		} else if (code.r == FIRST) {
			colour = tint * (0.84 + 0.45 * grime);
		} else if (code.r == SECOND) {
			colour = tint2 * (0.7 + 0.4 * grime) * (0.85 + 0.3 * fine);
		} else if (code.r == CONCRETE) {
			colour = vec3(0.27, 0.262, 0.25) * (0.55 + 0.9 * grime) * (0.8 + 0.4 * fine);
			// Marks of the boards it was cast in, and rust running down.
			colour *= 1.0 - 0.25 * close * smoothstep(0.44, 0.5, abs(fract(UV.y / 0.32) - 0.5));
			colour = mix(colour, vec3(0.16, 0.08, 0.04), smoothstep(0.62, 0.75, texture(noise, UV * vec2(0.7, 0.05)).r) * 0.5);
		} else if (code.r == SOFFIT) {
			colour = stone * 0.55;
			flood *= 1.3;
		} else if (code.r == RED_BRICK) {
			vec2 b = vec2(UV.x / 0.26 + 0.5 * mod(floor(UV.y / 0.085), 2.0), UV.y / 0.085);
			vec2 f = abs(fract(b) - 0.5);
			float joint = max(smoothstep(0.45, 0.48, f.x), smoothstep(0.38, 0.44, f.y));
			colour = mix(tint2, vec3(0.34, 0.32, 0.29), joint * close * 0.7) * (0.7 + 0.5 * mix(0.5, hash(floor(b)), close)) * (0.7 + 0.5 * grime);
		} else if (code.r == LAMP_BAND) {
			colour = vec3(0.1);
			shine = tint2 * 2.6;
		} else {
			colour = stone * (0.85 + 0.3 * fine);
		}
		colour *= code.r == ROOF || code.r == SNOW ? 1.0 : 0.35 + 0.65 * float(code.a) / 255.0;
	} else {
		float bay = grid.x;
		float storey = grid.y;
		float rows = floor((grid.w - grid.z - 0.2) / storey);
		bool low = UV.y < grid.z;
		float lift = code.r == STAIRS ? storey * 0.5 : 0.0; // windows between the floors
		float y = UV.y - lift - grid.z;
		float row = max(floor(y / storey), -1.0);
		vec2 cell = vec2(floor(UV.x / bay), row);
		vec2 p = vec2(UV.x - cell.x * bay, y - row * storey);
		float plinth = second == 5 ? 1.15 : clamp(grid.z - storey, 0.45, 0.8);
		float from_end = min(UV2.x, UV2.y - UV2.x);

		// --- The wall itself
		bool takes_second = (code.b & 1) == 1 || (second == 1 && low) || (second == 4 && row < 1.0);
		vec3 paint = (takes_second ? tint2 : tint) * 1.2;
		float streak = texture(noise, UV * vec2(0.33, 0.012) + how.x * 0.07).r;
		vec3 wall = paint * (0.72 + 0.36 * grime) * (0.92 + 0.16 * fine) * mix(1.0, 0.70, smoothstep(0.55, 0.8, streak));
		if (finish == PANEL) {
			vec2 e = vec2(min(p.x, bay - p.x), min(fract(UV.y / storey - grid.z / storey), 1.0 - fract(UV.y / storey - grid.z / storey)) * storey);
			float gap = min(e.x, e.y);
			wall *= 0.86 + 0.18 * hash(cell + 3.0);
			float smear = 1.0 - smoothstep(0.045, 0.06 + soft, gap - 0.035 * fine);
			wall = mix(wall, mix(vec3(0.16), vec3(0.42), step(0.5, hash(cell + 8.0))), smear * 0.55);
			wall *= 1.0 - 0.75 * (1.0 - smoothstep(0.010, 0.012 + soft, gap)) * min(1.0, 0.03 / soft);
			tilt += (vec2(step(p.x, bay * 0.5), step(0.5, fract(UV.y / storey - grid.z / storey))) * 2.0 - 1.0) * vec2(1.0, -1.0) * (1.0 - smoothstep(0.0, 0.03, gap)) * close * 0.5;
			vec2 tile = abs(fract(UV / 0.048) - 0.5);
			wall *= 1.0 - 0.16 * smoothstep(0.38, 0.47, max(tile.x, tile.y)) * smoothstep(0.012, 0.005, soft);
		} else if (finish == BRICK || ((code.b & 1) == 1 && second == 6)) {
			vec2 b = vec2(UV.x / 0.26 + 0.5 * mod(floor(UV.y / 0.085), 2.0), UV.y / 0.085);
			vec2 f = fract(b) - 0.5;
			vec2 rim = smoothstep(vec2(0.44, 0.34), vec2(0.485, 0.46), abs(f));
			float joint = max(rim.x, rim.y);
			wall *= mix(1.0, 0.76 + 0.46 * hash(floor(b)), close);
			wall = mix(wall, paint * 0.5 + 0.10, joint * close * 0.65);
			tilt += sign(f) * rim * close * 0.35;
			wall = mix(wall, vec3(0.46), smoothstep(0.66, 0.9, streak) * 0.25); // salts washed out of it
			if (second == 3) wall = mix(wall, tint2 * (0.7 + 0.4 * grime), box(vec2(0.0, mod(UV.y, 1.35) - 0.7), vec2(9.0, 0.13), soft));
		} else if (finish == PLASTER) {
			// Mended and repainted places, and bald ones near the ground.
			float worn = texture(noise, UV * 0.11 + how.x * 0.31).r;
			wall = mix(wall, wall * vec3(1.13, 1.12, 1.10) + 0.015, smoothstep(0.60, 0.61 + soft * 0.1, worn) * 0.6);
			float bald = texture(noise, UV * 0.37 + how.x * 0.17).r + 0.10 * exp(-max(UV.y, 0.0) * 0.5);
			wall = mix(wall, vec3(0.36, 0.33, 0.29) * (0.7 + 0.5 * fine), smoothstep(0.79, 0.80 + soft * 0.1, bald) * (second == 1 && low ? 0.0 : 0.55));
			float blocks = (more.x > 1.5 || second == 1 || second == 4) && (low || (second == 4 && row < 1.0)) && UV.y > plinth ? 1.0 : 0.0;
			float corner = more.x > 1.5 && blocks < 0.5 && UV2.y > 6.0 ? step(from_end, 0.55 + 0.3 * step(1.0, mod(UV.y / 0.45, 2.0))) : 0.0;
			if (blocks + corner > 0.0) {
				vec2 size = blocks > 0.5 ? vec2(bay / 3.0, storey / 6.0) : vec2(9.0, 0.45);
				vec2 b = vec2(UV.x / size.x + 0.5 * mod(floor(UV.y / size.y), 2.0), UV.y / size.y);
				vec2 f = fract(b);
				vec2 rim = vec2(1.0) - smoothstep(vec2(0.012), vec2(0.055 + soft), min(f, 1.0 - f) * size);
				tilt += sign(f - 0.5) * rim * close * 0.9;
				wall = mix(wall, wall * 0.42, max(rim.x, rim.y) * min(1.0, 0.05 / soft) * 0.8) * (0.9 + 0.2 * hash(floor(b)));
				wall = mix(wall, vec3(0.50, 0.47, 0.42) * (0.75 + 0.4 * grime), corner * 0.45);
			}
			if (second == 2) wall = mix(wall, tint2 * (0.72 + 0.4 * grime), box(vec2(0.0, p.y - 0.42), vec2(9.0, 0.38), soft));
		} else if (finish == GLASS) {
			wall = tint * 0.30 * (0.9 + 0.2 * grime);
			rough = 0.35;
		} else if (finish == GRID) {
			wall = paint * (0.86 + 0.2 * grime);
			float gap = min(min(p.x, bay - p.x), abs(p.y - 0.02));
			wall *= 1.0 - 0.6 * (1.0 - smoothstep(0.006, 0.008 + soft, gap)) * min(1.0, 0.02 / soft);
			rough = 0.6;
		} else if (finish == SHEET) {
			tilt.x += sin(UV.x * 31.4) * 0.7 * close;
			wall *= 1.0 - 0.12 * close * cos(UV.x * 31.4);
			rough = 0.6;
		}
		if (UV.y < plinth && finish != GLASS && finish != SHEET) {
			wall = (second == 5 ? tint2 : mix(vec3(0.20, 0.19, 0.18), paint * 0.5, 0.35)) * (0.6 + 0.6 * fine) * (0.8 + 0.4 * grime);
			wall *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.05, plinth - UV.y));
		}
		// Old graffiti painted over in almost the right colour.
		vec2 spot = vec2(floor(UV.x / 7.0), 3.0);
		if (finish != GLASS && finish != GRID && UV.y > plinth && UV.y < 2.6 && hash(spot + 60.0) < 0.25) {
			vec2 at = vec2(mod(UV.x, 7.0) - 1.5 - 4.0 * hash(spot + 61.0), UV.y - 1.0 - 0.5 * hash(spot + 62.0));
			wall = mix(wall, vec3(0.40, 0.37, 0.32) * (0.8 + 0.4 * hash(spot + 63.0)), 0.55 * box(at + (fine - 0.5) * 0.08, vec2(0.5 + hash(spot + 64.0), 0.35), soft));
		}
		// Wet and salty at the foot, dusted with snow where it meets the ground.
		wall *= mix(0.55, 1.0, smoothstep(0.0, 1.5, UV.y + fine * 0.7 - 0.3));
		wall = mix(wall, SNOW_WHITE * 0.9, smoothstep(0.17, 0.12, UV.y + 0.02 * fine - 0.5 * (textureLod(noise, vec2(UV.x * 0.05, 0.4), 4.0).r - 0.42)));
		colour = wall;

		// --- What hole there is here
		vec3 ray = -vec3(dot(VIEW, along), dot(VIEW, up), dot(VIEW, face));
		ray.z = min(ray.z, -0.03);
		vec2 middle = vec2(bay * 0.5, pane.z);
		vec2 h = pane.xy;
		float deep = pane.w;
		int type = 0;
		int frames = int(more.y + 0.5); // 0 homes, 1 small panes, 2 offices, 3 arched small panes, 4 white curtain wall
		bool open = code.r != BLANK && row < rows;
		bool balcony = false;
		if (code.r == BALCONY && row >= 0.0) {
			int first = code.a & 15;
			balcony = int(row) >= first && (int(row) - first) % max(code.a >> 4, 1) == 0;
			if (balcony) {
				type = 2;
				h.x = 1.05;
			}
		} else if (code.r == NARROW) {
			h.x *= 0.66;
		} else if (code.r == STAIRS) {
			h = vec2(0.62, min(h.y, 0.62));
			open = open && row >= 0.0 && row < rows - 1.0;
		} else if (code.r == LOGGIA && row >= 0.0) {
			h = vec2(bay * 0.5 - 0.14, 0.68);
			middle.y = 1.72;
			deep = 0.06;
		} else if (code.r == SHAFT) {
			h = vec2(bay * 0.5 - 0.10, storey * 0.5 - 0.10);
			middle.y = storey * 0.5;
			deep = 0.05;
			frames = 4;
		}
		if (frames == 3) type = row < 0.0 || finish == BRICK ? 3 : 1;
		if (low && (code.g == DOOR || code.g == SHUT)) open = false;
		if (finish == SHEET && hash(cell + 5.0) > 0.3) open = false;
		bool shop = low && (code.g == SHOP || code.g == ARCHED || code.g == LOBBY);
		if (shop) {
			p = vec2(mod(UV.x, bay), UV.y);
			middle = code.g == ARCHED ? vec2(bay * 0.5, 1.85) : vec2(bay * 0.5, 1.86);
			h = code.g == ARCHED ? vec2(min(bay * 0.5 - 0.5, 1.3), 1.5) : vec2(bay * 0.5 - (code.g == LOBBY ? 0.05 : 0.24), code.g == LOBBY ? grid.z * 0.5 - 0.35 : 1.42);
			if (code.g == LOBBY) middle.y = grid.z * 0.5;
			type = code.g == ARCHED ? 1 : 0;
			deep = code.g == LOBBY ? 0.12 : 0.32;
			open = code.r != BLANK;
		}
		if (low && code.g == PASSAGE) {
			p = vec2(mod(UV.x, bay), UV.y);
			middle = vec2(bay * 0.5, grid.z * 0.5 - 0.6);
			h = vec2(bay * 0.5 - 0.22, grid.z * 0.5 + 0.2);
			type = 1;
			open = true;
		}
		vec2 q = p - middle;
		float d = hole(q, h, type);
		float in_hole = open ? 1.0 - smoothstep(-soft, soft * 0.5, d) : 0.0;

		// Moulded frames round the windows, ledges over some, streaks below the sills.
		if (open && !shop && finish != GLASS && finish != GRID && code.r != LOGGIA && code.r != SHAFT) {
			vec3 light_stone = mix(paint, vec3(0.62, 0.60, 0.55), 0.55) * (0.8 + 0.3 * grime);
			if (more.x > 0.5 || type == 3) {
				float band = smoothstep(0.17 + soft, 0.17, d);
				colour = mix(colour, light_stone, band * (type == 3 && finish == BRICK ? 0.35 : 0.85));
				tilt = mix(tilt, vec2(0.0), band);
				tilt += (abs(q.x) - h.x > abs(q.y) - h.y ? vec2(sign(q.x), 0.0) : vec2(0.0, sign(q.y))) * (smoothstep(0.10, 0.17, d) * band - 0.6 * smoothstep(0.05, 0.0, d)) * close;
				if (more.x > 1.5 && row >= 1.0 && mod(row, 2.0) == 1.0) {
					vec2 l = q - vec2(0.0, h.y + 0.34);
					colour = mix(colour, light_stone, box(l, vec2(h.x + 0.30, 0.09), soft));
					colour = mix(colour, SNOW_WHITE, box(l - vec2(0.0, 0.12), vec2(h.x + 0.29, 0.045), soft));
					colour *= 1.0 - 0.45 * box(l + vec2(0.0, 0.14), vec2(h.x + 0.24, 0.05), soft + 0.02);
				}
			} else {
				colour = mix(colour, light_stone, smoothstep(0.06 + soft, 0.06, d) * 0.6);
			}
			float below = -q.y - h.y;
			colour *= 1.0 - 0.38 * step(0.0, below) * exp(-below * 1.6) * smoothstep(h.x + 0.14, h.x, abs(q.x)) * smoothstep(0.35, 0.7, texture(noise, vec2(UV.x * 0.8, cell.y * 0.3)).r);
			// The tin sill and the snow on it.
			float heap = 0.03 + 0.10 * texture(noise, vec2(UV.x * 0.45, cell.y * 0.37 + how.x)).r;
			float sill = box(q + vec2(0.0, h.y + 0.02 - heap * 0.5), vec2(h.x + 0.09, heap * 0.5 + 0.02), soft) * step(type == 2 ? -h.x + 0.76 : -9.0, q.x);
			colour = mix(colour, SNOW_WHITE * (0.8 + 0.3 * fine), sill);
			tilt = mix(tilt, vec2(0.0, 0.9), sill);
			in_hole *= 1.0 - sill;
			colour *= 1.0 - 0.5 * box(q + vec2(0.0, h.y + 0.10), vec2(h.x + 0.09, 0.05), soft + 0.02);
		}

		if (low && code.g == PASSAGE && open) {
			// Through the arch into the yard: a lamp on the vault, snow at the far end.
			vec3 from = vec3(q.x + h.x, UV.y, 0.0);
			vec3 room = vec3(h.x * 2.0, middle.y + h.y, 12.0);
			vec3 far = vec3(ray.x > 0.0 ? room.x : 0.0, ray.y > 0.0 ? room.y : 0.0, -room.z);
			vec3 reach = (far - from) / (ray + vec3(1e-5));
			float hit = min(reach.x, min(reach.y, reach.z));
			vec3 at = from + ray * hit;
			vec3 lamp = vec3(room.x * 0.5, room.y - 0.3, -5.0);
			float glow = 1.0 / (0.6 + dot(at - lamp, at - lamp) * 0.35);
			vec3 side = hit == reach.y && ray.y < 0.0 ? vec3(0.42, 0.40, 0.38) : paint * 0.55 * (0.7 + 0.5 * texture(noise, at.zy * 0.3).r);
			vec3 yard = mix(vec3(0.045, 0.042, 0.045), vec3(0.012), smoothstep(0.4, 1.2, at.y)) + vec3(1.0, 0.62, 0.3) * 0.5 * step(0.9, hash(floor(at.xy * vec2(1.6, 1.1)))) * step(1.8, at.y);
			colour = mix(colour, vec3(0.03), in_hole);
			shine = in_hole * (hit == reach.z ? yard : side * vec3(1.0, 0.72, 0.42) * glow * 1.1 + side * 0.012);
			tilt *= 1.0 - in_hole;
		} else if (in_hole > 0.0) {
			vec2 e = q + ray.xy / -ray.z * deep;
			float de = hole(e, h, type);
			vec3 seen;
			vec3 lit_up = vec3(0.0);
			float gloss = 0.0;
			vec2 lean = vec2(0.0);
			if (de > 0.0) {
				// The side of the hole.
				vec2 into = -normalize(vec2(hole(e + vec2(0.01, 0.0), h, type), hole(e + vec2(0.0, 0.01), h, type)) - de + 1e-6);
				float back = clamp(d / (d - de), 0.0, 1.0);
				seen = (finish == GRID ? paint : mix(wall, vec3(0.55), 0.5)) * mix(0.95, 0.55, back);
				lean = into * 2.6;
				if (into.y > 0.7) seen = SNOW_WHITE * 0.9;
			} else {
				float old = frames == 0 ? step(hash(cell + 17.0), 0.36) : 0.0;
				float bar = 1.0 - smoothstep(0.055, 0.055 + soft, -de);
				float split = type == 2 ? -h.x + 0.76 : h.x * mix(0.0, 0.25, old);
				float rail = 0.032;
				if (shop) {
					bar = max(1.0 - smoothstep(0.05, 0.05 + soft, -de), code.g == ARCHED ? max(box(e, vec2(0.04, 9.0), soft), box(e - vec2(0.0, h.y - h.x), vec2(9.0, 0.05), soft)) : box(e, vec2(0.03, 9.0), soft));
				} else if (frames == 1 || frames == 3) {
					vec2 small = abs(fract(vec2(e.x / (h.x * 2.0 / 4.0) + 0.0, (e.y + h.y) / 0.62)) - 0.5) * vec2(h.x * 0.5, 0.62);
					bar = max(bar, 1.0 - smoothstep(0.0, soft + 0.004, min(h.x * 0.25 - small.x, 0.31 - small.y) - 0.022));
					bar = max(bar, box(e, vec2(0.045, 9.0), soft));
				} else if (frames == 4) {
					vec2 big = vec2(mod(e.x + h.x, h.x) , e.y + h.y - 1.0);
					bar = max(bar, max(box(vec2(big.x - h.x * 0.5 * step(9.0, big.x), 0.0) , vec2(0.035, 1.0), soft), box(vec2(0.0, big.y), vec2(1.0, 0.035), soft)));
				} else if (frames == 2) {
					bar *= 0.8;
				} else {
					bar = max(bar, box(vec2(e.x - split, 0.0), vec2(rail, 1.0), soft));
					if (h.x > 1.0 && type == 0) bar = max(bar, box(vec2(abs(e.x) - h.x * 0.5, 0.0), vec2(rail, 1.0), soft));
					bar = max(bar, old * box(vec2(0.0, e.y - h.y + 0.45), vec2(1.0, 0.026), soft) * step(split, e.x));
				}
				vec3 wood = mix(vec3(0.60, 0.61, 0.60), vec3(0.20, 0.11, 0.06), old * step(0.55, hash(cell + 19.0)));
				if (shop || frames == 2) wood = vec3(0.045);
				if (frames == 3 && finish == BRICK) wood = vec3(0.42, 0.42, 0.40);
				if (type == 2 && e.x < split && e.y < -h.y + 0.05) bar = 1.0; // the closed lower half of the balcony door
				float glass = 1.0 - bar;
				vec3 light;
				vec3 inside;
				float lit;
				vec3 cloth_dark = vec3(0.0);
				float dull = 0.0; // ice or paper on the glass
				const vec3 light_of_snow = vec3(0.020, 0.016, 0.012);
				if (shop) {
					float which = floor(UV.x / (bay * 3.0));
					float s1 = hash(vec2(which, 71.0));
					float s2 = hash(vec2(which, 72.0));
					lit = code.g == LOBBY ? 1.0 : mix(0.03, 1.0, step(0.22, s1));
					// Next doors are never of the same kind.
					float own = which + floor(how.x * 7.0);
					vec2 at = vec2(UV.x + e.x - q.x, e.y + h.y);
					vec3 haze;
					inside = behind_frost(at, ray.xy / -ray.z, h.y * 2.0, int(mod(which * 2.0 + floor(how.x * 7.0), 5.0)), own, haze);
					vec2 ice = ice_on(at, vec3(code.g == ARCHED ? -de : h.x - abs(e.x), e.y + h.y, code.g == ARCHED ? 9.0 : h.y - e.y), own);
					inside = mix(inside, (haze * 0.75 + light_of_snow) * (0.45 + 1.1 * ice.y), ice.x * 0.9);
					vec4 paper = paper_on(e + vec2(0.0, 0.1), h, cell.x + own * 5.0, soft);
					inside = mix(inside, paper.rgb * haze * 0.45, paper.a);
					cloth_dark = mix(vec3(0.20, 0.22, 0.25) * ice.x * (0.3 + 1.0 * ice.y), paper.rgb * 0.75, paper.a);
					dull = max(ice.x, paper.a);
					if (s1 > 0.70 && mod(cell.x, 3.0) == 1.0) {
						vec2 board = open_sign(vec2(h.x * (fract(s2 * 9.0) < 0.5 ? 0.5 : -0.5) - e.x, e.y - (code.g == ARCHED ? 0.47 : h.y * 0.55)), soft);
						inside = mix(inside, (s2 < 0.6 ? vec3(1.0, 0.05, 0.03) : vec3(0.08, 1.0, 0.30)) * (board.x * 4.0 + 0.03), board.y);
						cloth_dark *= 1.0 - board.y;
					}
					// A New Year string along the top.
					float s = e.x + bay * cell.x;
					inside += many_colours(floor(s / 0.17)) * 3.0 * bulbs(e.y - h.y + 0.16 + 0.07 * cos(s * 6.2832 / 1.3), s, 0.17, soft) * step(0.62, s1) * (code.g == LOBBY ? 0.0 : 1.0);
					lit_up = inside * lit * glass * 0.95;
				} else {
					bool office = finish == GLASS || finish == GRID || (frames > 0 && frames != 4);
					float wing = finish == GLASS || finish == GRID ? 5.0 : 2.0;
					float pick = office ? hash(vec2(floor(cell.x / wing), cell.y) + 11.0) : hash(cell + 11.0);
					lit = step(1.0 - how.y * (code.r == STAIRS || code.r == SHAFT ? 6.0 : 1.0), pick);
					float mood = hash(cell + 77.0);
					bool cat_here = low && code.g == CAT;
					if (cat_here) lit = 1.0;
					inside = look_in(vec3(e + middle + vec2(office ? bay * mod(cell.x, wing) : 0.0, 0.0), 0.0), ray, vec3(bay * (office ? wing : 1.0), storey, office ? 6.0 : 3.6), cell, office, light);
					float h2 = hash(cell + 27.0);
					// Curtains, drawn to a different width in each flat, or a thin one across it all.
					float open_width = cat_here ? 0.86 : mix(0.15, 0.95, hash(cell + 63.0));
					float cloth = smoothstep(open_width - 0.05, open_width, abs(e.x) / h.x);
					float folds = 0.72 + 0.28 * sin(e.x * 46.0 + h2 * 20.0) * smoothstep(0.05, 0.01, soft);
					vec3 dye = mix(vec3(0.75, 0.42, 0.25), vec3(0.85, 0.80, 0.70), h2);
					float veil = cat_here ? 0.0 : step(0.55, hash(cell + 65.0)) * 0.55;
					if (!office && code.r != STAIRS && code.r != SHAFT) {
						inside = mix(inside, light * folds * 0.42, veil);
						inside = mix(inside, light * dye * folds * 0.62, cloth * 0.92);
						cloth_dark = dye * folds * 0.16 * max(cloth, veil * 0.6);
					}
					if (code.r == STAIRS || code.r == SHAFT) inside = light * (0.30 + 0.35 * smoothstep(-h.y, h.y, e.y));
					// Someone watches the telly in the dark.
					float telly = office ? 0.0 : step(0.98, hash(cell + 91.0)) * (1.0 - lit);
					inside = mix(inside, vec3(0.36, 0.50, 1.0) * 0.20 * (0.6 + 0.8 * texture(noise, vec2(TIME * 0.07, cell.x * 0.13 + cell.y * 0.31)).r) * (0.5 + 0.5 * smoothstep(h.y, -h.y, e.y)), telly);
					lit_up = pow(inside, vec3(1.35)) * max(lit, telly) * glass * mix(0.45, 1.25, h2);
					if (cat_here) {
						float side = hash(cell + 5.0) - 0.5;
						float fur = cat(vec2((e.x - side * h.x * 0.8) * (side > 0.0 ? 1.0 : -1.0), e.y + h.y - 0.05) / 1.25, hash(cell + 6.0));
						float shape = 1.0 - smoothstep(-0.003, 0.003 + soft, fur);
						lit_up = mix(lit_up, light * 0.02 * smoothstep(-0.02, 0.0, fur) + 0.002, shape * glass);
						cloth_dark = mix(cloth_dark, mix(vec3(0.012), vec3(0.075, 0.032, 0.012), step(0.5, hash(cell + 7.0))), shape);
					}
					if (!office && code.r != STAIRS && code.r != SHAFT && !cat_here) {
						if (mood < 0.030) {
							float s = e.x + e.y * (abs(e.x) > h.x * 0.7 ? 1.0 : 0.0);
							float off = abs(max(abs(e.x) - h.x, abs(e.y) - h.y) + 0.13);
							float blink = 0.55 + 0.45 * sin(TIME * 2.2 + floor(s / 0.13) * 2.1);
							vec3 tone = mood < 0.018 ? many_colours(floor(s / 0.13)) : vec3(1.0, 0.62, 0.26);
							lit_up += tone * 3.4 * blink * bulbs(off, e.x + e.y, 0.13, soft) * glass;
						} else if (mood < 0.052 && row < 6.0) {
							vec2 t = e - vec2(h.x * 0.25, -h.y + 0.05);
							float tree = step(abs(t.x), (0.85 - t.y) * 0.36 * (0.75 + 0.25 * fract(t.y * 5.5))) * step(0.0, t.y);
							vec2 knob = fract(t / 0.115 + 0.5 * floor(t.y / 0.115)) - 0.5;
							lit_up = mix(lit_up, vec3(0.004, 0.012, 0.006), tree * glass);
							lit_up += tree * glass * many_colours(floor(t.y / 0.115) * 7.0 + floor(t.x / 0.115)) * 2.6 * mix(smoothstep(0.24, 0.12, length(knob)), 0.14, smoothstep(0.02, 0.06, soft)) * (0.6 + 0.4 * sin(TIME * 1.7 + floor(t.y / 0.115) * 2.0));
							lit_up += vec3(1.0, 0.7, 0.25) * 3.0 * smoothstep(0.075, 0.05, length(t - vec2(0.0, 0.87))) * glass;
						} else if (mood < 0.057) {
							float ray_star = star(e - vec2(0.0, 0.15), 0.32);
							lit_up += (vec3(1.0, 0.55, 0.22) * 1.6 * smoothstep(0.01 + soft, 0.0, ray_star) + vec3(1.0, 0.5, 0.2) * 0.12 * exp(-max(ray_star, 0.0) * 9.0)) * glass;
						}
					}
				}
				seen = mix(vec3(0.012, 0.013, 0.017) + cloth_dark, wood, bar);
				// Snow drifted against the glass.
				float drift = shop ? 0.0 : step(e.y + h.y, 0.02 + 0.09 * texture(noise, vec2(UV.x * 0.5, cell.y * 0.21)).r);
				if (finish == GLASS || code.r == LOGGIA || code.r == SHAFT) drift = 0.0;
				seen = mix(seen, SNOW_WHITE * 0.85, drift);
				lit_up *= 1.0 - drift;
				gloss = glass * (1.0 - drift) * (1.0 - 0.85 * dull);
			}
			colour = mix(colour, seen, in_hole);
			shine = lit_up * in_hole;
			tilt = mix(tilt, lean, in_hole);
			rough = mix(rough, mix(0.6, 0.08, gloss), in_hole);
			spec = mix(spec, 0.6, gloss * in_hole);
			flood *= 1.0 - gloss * in_hole;
		}

		// --- Balconies drawn flat, where no real ones hang or they are too far off to be seen
		float flat_one = (code.b & 2) == 2 ? smoothstep(118.0, 135.0, far_off) : 1.0;
		if (flat_one > 0.0 && (balcony || (code.r == LOGGIA && row >= 0.0 && row < rows))) {
			float h5 = hash(cell + 55.0);
			bool glazed = code.r == LOGGIA || h5 > 0.55;
			vec3 front = code.r == LOGGIA ? mix(vec3(0.55), tint2, step(0.45, hash(vec2(cell.x, 5.0)))) : mix(vec3(0.42, 0.41, 0.39), tint * 0.8, h5);
			front = mix(front, vec3(0.20, 0.30, 0.36), step(0.86, h5));
			float wide = bay * (code.r == LOGGIA ? 0.47 : 0.43);
			vec2 b = vec2(p.x - bay * 0.5, p.y);
			float board = box(b - vec2(0.0, 0.52), vec2(wide, 0.52), soft) * (glazed || h5 > 0.25 ? 1.0 : 0.55) * flat_one;
			colour = mix(colour, front * (0.6 + 0.5 * grime), board);
			shine *= 1.0 - board;
			rough = mix(rough, 0.8, board);
			spec = mix(spec, 0.3, board);
			tilt *= 1.0 - board;
			if (code.r == BALCONY) {
				float snow_line = box(b - vec2(0.0, glazed ? 2.62 : 1.08), vec2(wide, 0.05), soft) * flat_one;
				colour = mix(colour, SNOW_WHITE * 0.9, snow_line);
				shine *= 1.0 - snow_line;
			}
			colour *= 1.0 - 0.5 * flat_one * box(b - vec2(0.0, storey - 0.12), vec2(wide, 0.14), soft + 0.03);
		}

		// Names over the shops, where no real ones hang. Three bays make one shop.
		if (low && (code.g == SHOP || code.g == ARCHED) && code.r != BLANK && (code.b & 2) == 0) {
			float which = floor(UV.x / (bay * 3.0));
			float s2 = hash(vec2(which, 72.0));
			float s3 = hash(vec2(which, 73.0));
			float awake = step(0.22, hash(vec2(which, 71.0)));
			vec3 tone = s3 < 0.5 ? vec3(1.0, 0.90, 0.74) : (s3 < 0.72 ? vec3(1.0, 0.10, 0.06) : (s3 < 0.88 ? vec3(0.12, 1.0, 0.30) : vec3(0.20, 0.45, 1.0)));
			float ink = letters(vec2(mod(UV.x, bay * 3.0) - bay * 1.5, UV.y - 3.72), bay * (0.35 + 0.6 * s2), which, soft);
			shine += tone * ink * awake * 1.4;
		}

		// Garlands over the whole front: amber strings down the piers and along the ledges, red frames.
		if (feast < 0.0 && low) {
			// A fringe of warm lamps hanging from the ledge over the ground floor.
			float strand = floor(UV.x / 0.15);
			float drop = grid.z - 0.28 - UV.y;
			float long = 0.25 + 0.65 * hash(vec2(strand, 15.0));
			float hang = bulbs((fract(UV.x / 0.15) - 0.5) * 0.15, drop, 0.10, soft) * step(0.0, drop) * step(drop, long);
			hang = mix(hang, 0.20 * smoothstep(0.9, 0.0, drop) * step(0.0, drop), smoothstep(0.02, 0.09, soft));
			shine += vec3(1.0, 0.62, 0.24) * hang * 5.0 + colour * vec3(1.0, 0.60, 0.26) * 0.35 * exp(-abs(drop) * 1.6);
		}
		if (feast > 0.0 && UV.y > 0.4) {
			float gap = 0.14;
			vec2 f = p - middle;
			float amber = bulbs(p.y - 0.10, UV.x, gap, soft) + bulbs(min(p.x, bay - p.x) - 0.16, UV.y, gap, soft) + bulbs(min(p.x, bay - p.x) - 0.42, UV.y + 0.05, gap, soft);
			vec2 rim = abs(f) - pane.xy;
			float red = bulbs(max(rim.x, rim.y) - 0.20, rim.x > rim.y ? UV.y : UV.x, gap, soft) + 0.8 * bulbs(max(rim.x, rim.y) - 0.34, rim.x > rim.y ? UV.y : UV.x, gap, soft);
			float bulge = exp(-abs(max(rim.x, rim.y) - 0.26) * 4.0);
			shine += feast * (vec3(1.0, 0.50, 0.12) * amber * 7.0 + vec3(1.0, 0.035, 0.015) * red * 9.0);
			shine += feast * colour * (vec3(1.0, 0.42, 0.10) * (0.50 * exp(-min(p.x, bay - p.x) * 3.0) + 0.35 * exp(-abs(p.y - 0.1) * 2.5)) + vec3(1.0, 0.05, 0.02) * 0.6 * bulge) * step(0.0, max(rim.x, rim.y));
		}
	}

	// The street's own light, thrown back up by the snow.
	shine += colour * vec3(1.0, 0.70, 0.46) * 0.040 * (0.35 + 0.65 * exp(-max(UV.y, 0.0) / 14.0)) * (1.0 - 0.8 * float(code.r < 16 && spec > 0.55)) * (finish == GLASS || finish == GRID ? 2.2 : 1.0);
	// Floodlights stand between the windows and fade upwards.
	if (flood > 0.0) {
		float beam = code.r >= 16 ? 0.7 : 0.35 + 0.65 * pow(0.5 + 0.5 * cos(6.283 * (UV.x / grid.x + 0.5)), 2.0);
		shine += colour * flood * vec3(1.0, 0.70, 0.40) * 0.16 * beam * (0.22 + 0.78 * exp(-max(UV.y - 4.0, 0.0) / 15.0));
	}
	ALBEDO = colour;
	EMISSION = shine;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize(face + along * tilt.x + up * tilt.y);
}
