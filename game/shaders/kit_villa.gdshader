shader_type spatial;
// Everything the villas and landmarks of Рублёвка are made of, in one material, so that a
// whole cell of the map is one draw call. town/kit/villa_heap.gd writes the meshes:
// COLOR    the paint, and in .a what the surface is, 0..255
// UV       metres along and up, or x 9999: then they come from where the point lies
// UV2      walls: length and storey; windows: half their size; panels: the size of one
// CUSTOM0  height of the ground, a number of its own, how (each stuff has its own use for
//          it), strength of the floodlights at the foot
// The nodes may be moved but not turned.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;

const int PAINT = 0, PLASTER = 1, BRICK = 2, STONE = 3, BOARDS = 4, PLANKS = 5, TILES = 6, SEAM = 7, SLATE = 8, SNOW = 9,
	PANELS = 10, CONCRETE = 11, GLOW = 12, WINDOW = 13, HALL = 14, SHOP = 15, GOLD = 16, RAIL = 17, GARLAND = 18, IRON = 19;
const vec3 SNOW_WHITE = vec3(0.70, 0.73, 0.79);
const vec3 WARM = vec3(1.0, 0.70, 0.40);

#include "res://shaders/frosted.gdshaderinc"

varying vec3 at;
varying flat vec3 way;
varying flat vec4 own; // CUSTOM0
varying float ground; // walls on a slope have a different one at each end
varying flat vec4 paint;

void vertex() {
	at = VERTEX;
	way = NORMAL;
	own = CUSTOM0;
	ground = CUSTOM0.x;
	paint = vec4(pow(COLOR.rgb, vec3(2.2)), floor(COLOR.a * 255.0 + 0.5));
}

float hash(vec2 p) {
	p = fract((p + own.y) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

float line(float off, float half_wide, float soft) {
	return smoothstep(half_wide + soft, max(half_wide - soft * 0.4, 0.0), abs(off)) * min(1.0, half_wide * 1.6 / soft);
}

float box(vec2 q, vec2 half_size, float soft) {
	vec2 d = abs(q) - half_size;
	return 1.0 - smoothstep(-soft, soft, max(d.x, d.y));
}

// Below 0 inside the opening. 0 square, 1 round top, 2 pointed top.
float opening(vec2 q, vec2 h, int top) {
	float d = max(abs(q.x) - h.x, abs(q.y) - h.y);
	if (top == 1) {
		float spring = h.y - h.x;
		return q.y > spring ? length(vec2(q.x, q.y - spring)) - h.x : d;
	}
	if (top == 2) {
		float spring = h.y - h.x * 1.732;
		return q.y > spring ? length(vec2(abs(q.x) + h.x, q.y - spring)) - 2.0 * h.x : d;
	}
	return d;
}

// Snow that has not slid off a roof: 1 where it lies.
float lying(vec2 uv, float cover, float soft) {
	float big = texture(noise, uv * vec2(0.047, 0.034) + own.y * 0.37).r;
	float mid = texture(noise, uv * vec2(0.21, 0.15) + own.y * 0.11).r;
	return smoothstep(0.50, 0.53 + soft * 0.2, big * 0.72 + mid * 0.28 + (cover - 0.5) * 0.85);
}

// Lamps on a string: `off` metres beside it, `s` along it.
float bulbs(float off, float s, float gap, float soft) {
	float wide = max(0.026, soft);
	float dots = pow(0.5 + 0.5 * cos(6.2832 * s / gap), 5.0);
	return exp(-off * off / (wide * wide)) * mix(dots, 0.34, smoothstep(gap * 0.12, gap * 0.4, soft)) * min(1.0, 0.07 / wide);
}

// A living room behind a window. `from` is where the look enters it.
vec3 look_in(vec3 from, vec3 ray, vec3 room, float n, out vec3 light) {
	vec3 far = vec3(ray.x > 0.0 ? room.x : 0.0, ray.y > 0.0 ? room.y : 0.0, -room.z);
	vec3 reach = (far - from) / (ray + vec3(1e-5));
	float hit = min(reach.x, min(reach.y, reach.z));
	vec3 spot = from + ray * hit;
	float h2 = hash(vec2(n, 27.0));
	float h3 = hash(vec2(n, 41.0));
	vec3 paper = mix(vec3(0.75, 0.60, 0.42), vec3(0.72, 0.68, 0.60), h2);
	vec3 surface = paper * 0.8;
	if (hit == reach.y) {
		surface = ray.y > 0.0 ? vec3(0.85) : vec3(0.30, 0.18, 0.10);
	} else if (hit == reach.z) {
		surface = paper;
		if (abs(spot.x - room.x * (0.25 + 0.5 * h2)) < 0.6 && spot.y < 2.0) surface *= 0.32;
		else if (abs(spot.x - room.x * (0.75 - 0.5 * h2)) < 0.42 && abs(spot.y - 1.75) < 0.28) surface *= vec3(0.55, 0.42, 0.35);
	}
	light = mix(vec3(1.0, 0.60, 0.26), vec3(1.0, 0.78, 0.50), h3);
	vec3 lamp = vec3(room.x * 0.5, room.y - 0.5, -room.z * 0.47);
	float glow = 1.0 / (0.35 + dot(spot - lamp, spot - lamp) * 0.42);
	vec3 to_lamp = lamp - from;
	float near = length(to_lamp - ray * clamp(dot(to_lamp, ray), 0.0, hit));
	return surface * light * glow + 2.4 * smoothstep(0.20, 0.11, near) * light;
}

// A shop floor or an office: rows of lamps under the ceiling, a far wall in patches.
vec3 look_through(vec2 q, vec3 ray, float high, float share, bool plain, float soft, out float lit) {
	const float DEEP = 8.0;
	vec3 far = vec3(0.0, ray.y > 0.0 ? high + 0.35 : -0.15, -DEEP);
	float up_there = (far.y - q.y) / (ray.y + 1e-5);
	float back = far.z / ray.z;
	float hit = min(up_there, back);
	vec3 spot = vec3(q, 0.0) + ray * hit;
	float hall = floor(q.x / 9.0);
	lit = step(hash(vec2(hall, 31.0)), share);
	vec3 light = mix(vec3(1.0, 0.60, 0.29), vec3(1.0, 0.74, 0.46), hash(vec2(hall, 33.0)));
	vec3 seen;
	if (hit == back) {
		// The far wall: shelves full of small things in some bays, cloth or wood in others.
		float shop = floor(spot.x / 4.2);
		float kind = plain ? 1.0 : hash(vec2(shop, 35.0));
		seen = mix(vec3(0.66, 0.55, 0.42), vec3(0.46, 0.27, 0.15), hash(vec2(shop, 34.0)) * (plain ? 0.35 : 1.0));
		if (kind < 0.6 && spot.y < high * 0.70) {
			vec2 b = spot.xy / vec2(0.34, 0.46);
			vec3 thing = mix(vec3(0.52, 0.42, 0.32), 0.45 + 0.45 * cos(6.2832 * (hash(floor(b)) + vec3(0.0, 0.33, 0.67))), 0.30) * (0.35 + 0.9 * hash(floor(b) + 3.0));
			thing = mix(vec3(0.16, 0.09, 0.05), thing, step(0.14, fract(b.y)) * step(fract(b.y), 0.35 + 0.6 * hash(floor(b) + 5.0)));
			seen = mix(thing, vec3(0.30, 0.22, 0.16), smoothstep(0.05, 0.16, soft));
		} else if (kind > 0.6) {
			seen *= 1.0 - 0.5 * step(abs(mod(spot.x, 4.2) - 2.1), 0.5) * step(spot.y, 2.1); // a door
		}
		seen *= 0.40 + 0.42 * spot.y / high;
		if (!plain) seen += light * 1.2 * box(vec2(mod(spot.x, 4.2) - 2.1, spot.y - high * 0.80), vec2(1.1, 0.13), 0.04) * step(0.45, hash(vec2(shop, 36.0)));
	} else if (ray.y > 0.0) {
		float lamps = step(abs(fract(spot.x / 1.9) - 0.5), 0.17) * step(abs(fract(spot.z / 1.7) - 0.5), 0.17);
		seen = vec3(0.42) + lamps * 3.4;
	} else {
		seen = vec3(0.30, 0.25, 0.20);
	}
	// People, rails of clothes and plants close behind the glass.
	vec2 front = q + ray.xy * (1.2 / -ray.z);
	float n = floor(front.x / 1.15);
	float tall = mix(0.7, 1.7, hash(vec2(n, 37.0)));
	float body = length(vec2((fract(front.x / 1.15) - 0.5) * 1.15 / 0.26, (front.y - tall * 0.45) / (tall * 0.55)));
	seen *= 1.0 - 0.75 * smoothstep(1.1, 0.8, body) * step(hash(vec2(n, 38.0)), plain ? 0.22 : 0.45);
	return seen * light;
}

void fragment() {
	int stuff = int(paint.a);
	vec3 n = normalize(way);
	vec3 side = abs(n.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x));
	vec2 uv = UV.x < 9000.0 ? UV : vec2(dot(at, side), dot(at, cross(n, side)));
	vec3 face = normalize(NORMAL);
	vec3 along = normalize((VIEW_MATRIX * vec4(side, 0.0)).xyz);
	vec3 up = cross(face, along);
	vec2 width = max(abs(dFdx(uv)) + abs(dFdy(uv)), vec2(0.0005));
	float soft = clamp(max(width.x, width.y) * 0.6, 0.002, 0.8);
	float close = smoothstep(0.05, 0.010, soft); // 1 where single bricks can be told apart
	float high = at.y - ground;
	int flags = int(own.z);
	float grime = texture(noise, uv * vec2(0.05, 0.03) + own.y * 0.13).r;
	float fine = texture(noise, uv * 0.9).r;
	float drip = texture(noise, vec2(uv.x * 0.33, uv.y * 0.014) + own.y * 0.07).r;
	vec3 colour = paint.rgb * (0.70 + 0.42 * grime) * (0.88 + 0.24 * fine);
	vec3 shine = vec3(0.0);
	vec2 tilt = vec2(0.0);
	float rough = 0.86;
	float spec = 0.3;
	float metal = 0.0;
	float takes = 1.0; // how much of the outer light it throws back

	if (stuff <= PLANKS && stuff != PAINT) {
		// --- Walls. how: 1 stone corners, 2 belts between the storeys, 4 stone foot, 8 white belts in the brick, 16 half-timbered
		vec3 wall = colour * mix(1.0, 0.74, smoothstep(0.55, 0.82, drip));
		bool measured = UV.x < 9000.0 && UV2.x > 0.0;
		vec3 pale = vec3(0.50, 0.46, 0.39) * (0.75 + 0.4 * grime) * (0.9 + 0.2 * fine);
		if (stuff == BRICK) {
			vec2 b = vec2(uv.x / 0.26 + 0.5 * mod(floor(uv.y / 0.085), 2.0), uv.y / 0.085);
			vec2 f = fract(b) - 0.5;
			vec2 rim = smoothstep(vec2(0.44, 0.34), vec2(0.485, 0.46), abs(f));
			float joint = max(rim.x, rim.y);
			wall *= mix(1.0, 0.72 + 0.52 * hash(floor(b)), close);
			wall = mix(wall, paint.rgb * 0.45 + 0.09, joint * close * 0.65);
			tilt += sign(f) * rim * close * 0.35;
		} else if (stuff == PLASTER) {
			float worn = texture(noise, uv * 0.11 + own.y * 0.31).r;
			wall = mix(wall, wall * 1.12 + 0.012, smoothstep(0.58, 0.62, worn) * 0.6);
		} else if (stuff == STONE) {
			// Rough blocks in uneven courses.
			float course = uv.y / 0.36 + 0.5 * texture(noise, vec2(0.3, uv.y * 0.02)).r;
			float row = floor(course);
			float x = uv.x / mix(0.50, 0.86, hash(vec2(row, 3.0))) + hash(vec2(row, 4.0)) * 7.0 + (fine - 0.5) * 0.10;
			vec2 f = vec2(fract(x), fract(course + (fine - 0.5) * 0.12));
			vec2 rim = min(f, 1.0 - f) * vec2(0.66, 0.36);
			float joint = 1.0 - smoothstep(0.010, 0.030 + soft, min(rim.x, rim.y));
			float detail = smoothstep(0.16, 0.04, soft);
			wall *= mix(1.0, 0.70 + 0.58 * hash(vec2(floor(x), row)), detail);
			wall *= 1.0 - 0.55 * joint * detail;
			tilt += (sign(f - 0.5) * (1.0 - smoothstep(vec2(0.0), vec2(0.09), rim)) * 0.8 + (vec2(texture(noise, uv * 1.7).r, texture(noise, uv * 1.7 + 0.4).r) - 0.5) * 2.2) * detail;
		} else {
			// Boards: level ones lap over each other, upright ones stand side by side.
			vec2 b = stuff == BOARDS ? uv : uv.yx;
			float pitch = UV2.y < 0.0 ? -UV2.y : 0.15;
			float row = floor(b.y / pitch);
			float f = fract(b.y / pitch);
			float piece = floor(b.x / 3.6 + hash(vec2(row, 5.0)));
			float tone = hash(vec2(row, piece));
			float detail = smoothstep(pitch * 0.6, pitch * 0.15, soft);
			float grain = texture(noise, vec2(b.x * 0.10 + tone * 9.0, b.y * 1.9 + tone)).r;
			wall *= mix(1.0, (0.62 + 0.62 * tone) * (0.62 + 0.76 * grain), detail);
			float gap = stuff == BOARDS ? smoothstep(0.14, 0.02, f) * 0.62 : smoothstep(0.07, 0.03, min(f, 1.0 - f)) * 0.85;
			wall *= 1.0 - gap * detail;
			if (stuff == BOARDS) tilt.y -= 0.22 * detail;
			else tilt.x += (step(0.5, f) - 0.5) * 0.9 * smoothstep(0.16, 0.05, min(f, 1.0 - f)) * detail;
			rough = 0.72;
			// Snow blown into the grain.
			wall = mix(wall, SNOW_WHITE * 0.7, smoothstep(0.55, 0.95, grain + 0.35 * exp(-max(high, 0.0) * 1.6)) * smoothstep(0.45, 0.8, texture(noise, uv * 0.07 + own.y).r) * 0.35 * detail);
		}
		if (measured) {
			if ((flags & 16) == 16) {
				// Dark timbers over plaster: posts, rails, and a brace in every second field.
				vec2 field = vec2(UV2.x / max(1.0, round(UV2.x / 1.5)), UV2.y * 0.5);
				vec2 f = fract(uv / field) * field;
				float beam = max(line(min(f.x, field.x - f.x), 0.10, soft), line(min(f.y, field.y - f.y), 0.10, soft));
				float odd = mod(floor(uv.x / field.x) + floor(uv.y / field.y), 2.0);
				beam = max(beam, odd * line((f.x / field.x - f.y / field.y) * min(field.x, field.y) * 0.7, 0.08, soft));
				wall = mix(wall, vec3(0.075, 0.040, 0.022) * (0.6 + 0.8 * fine), beam);
			}
			float from_end = min(uv.x, UV2.x - uv.x);
			if ((flags & 1) == 1 && uv.y > 0.0) {
				float block = step(1.0, mod(uv.y / 0.40, 2.0));
				float corner = 1.0 - smoothstep(-soft, soft, from_end - 0.36 - 0.24 * block);
				float seam = line(fract(uv.y / 0.40) * 0.40 - 0.01, 0.018, soft);
				wall = mix(wall, pale * (1.0 - 0.5 * seam), corner);
				tilt *= 1.0 - corner;
			}
			if ((flags & 2) == 2 && uv.y > 1.0) {
				float off = fract(uv.y / UV2.y + 0.5) * UV2.y - UV2.y * 0.5;
				wall = mix(wall, pale, line(off, 0.13, soft));
				wall = mix(wall, SNOW_WHITE * 0.9, line(off - 0.16, 0.035, soft));
				wall *= 1.0 - 0.45 * line(off + 0.19, 0.06, soft + 0.02);
			}
		}
		if ((flags & 8) == 8) {
			float off = fract(uv.y / 1.15) * 1.15 - 0.55;
			wall = mix(wall, vec3(0.56, 0.54, 0.50) * (0.75 + 0.4 * grime), line(off, 0.085, soft));
		}
		if ((flags & 4) == 4 && (measured ? uv.y : high) < 0.0) {
			vec2 f = fract(vec2(uv.x / 0.7 + 0.5 * mod(floor(uv.y / 0.3), 2.0), uv.y / 0.3));
			wall = vec3(0.17, 0.155, 0.14) * (0.6 + 0.6 * fine) * (1.0 - 0.4 * close * step(min(min(f.x, 1.0 - f.x) * 0.7, min(f.y, 1.0 - f.y) * 0.3), 0.015));
		}
		// Wet at the foot, and snow blown against it.
		wall *= mix(0.60, 1.0, smoothstep(0.0, 1.3, high + fine * 0.6 - 0.2));
		float drift = smoothstep(0.17, 0.10, high + 0.02 * fine - 0.4 * (textureLod(noise, vec2(dot(at.xz, vec2(0.05, 0.043)), 0.4), 3.0).r - 0.40));
		wall = mix(wall, SNOW_WHITE * 0.72, drift);
		tilt = mix(tilt, vec2(0.0, 1.0), drift); // it leans, so lamps on the road do not hit it squarely
		colour = wall;
	} else if (stuff == TILES || stuff == SEAM || stuff == SLATE) {
		// --- Roofs. how: the share that still has its snow
		vec3 roof = colour;
		if (stuff == TILES) {
			float detail = smoothstep(0.09, 0.03, soft);
			float wave = sin(uv.x * 31.4);
			float f = fract(uv.y / 0.35);
			tilt.x += wave * 0.5 * detail;
			roof *= 1.0 + detail * (0.22 * cos(uv.x * 31.4) - 0.5 * smoothstep(0.86, 0.98, f));
			rough = 0.42;
		} else if (stuff == SEAM) {
			float seam = line(fract(uv.x / 0.52) * 0.52 - 0.26, 0.018, soft);
			roof *= 1.0 - 0.5 * seam;
			tilt.x += sign(fract(uv.x / 0.52) - 0.5) * seam;
			rough = 0.38;
		} else {
			vec2 b = vec2(uv.x / 0.28 + 0.5 * mod(floor(uv.y / 0.19), 2.0), uv.y / 0.19);
			float detail = smoothstep(0.12, 0.03, soft);
			vec2 f = fract(b);
			roof *= mix(1.0, (0.66 + 0.6 * hash(floor(b))) * (1.0 - 0.6 * max(smoothstep(0.80, 0.96, f.y), smoothstep(0.42, 0.48, abs(f.x - 0.5)))), detail);
			rough = 0.55;
		}
		spec = 0.45;
		float snow = lying(uv, own.z, soft);
		float above = lying(uv + vec2(0.05, 0.16), own.z, soft);
		roof *= 1.0 - 0.45 * clamp(above - snow, 0.0, 1.0); // the shade of its edge
		tilt *= 1.0 - snow;
		tilt.y += (above - snow) * -0.9;
		tilt += (vec2(fine, texture(noise, uv * 0.9 + 0.31).r) - 0.5) * 0.5 * snow;
		colour = mix(roof, SNOW_WHITE * (0.84 + 0.3 * fine), snow);
		rough = mix(rough, 0.93, snow);
		spec = mix(spec, 0.25, snow);
		takes = mix(1.1, 1.0, snow);
	} else if (stuff == SNOW) {
		colour = SNOW_WHITE * (0.84 + 0.3 * fine);
		tilt = (vec2(fine, texture(noise, uv * 0.9 + 0.31).r) - 0.5) * 0.7;
		rough = 0.93;
		spec = 0.25;
		takes = 0.9;
	} else if (stuff == PANELS) {
		// Cladding: big plates with a dark gap between them.
		vec2 size = max(UV2, vec2(0.3));
		vec2 cell = floor(uv / size);
		vec2 f = fract(uv / size) * size;
		vec2 near = min(f, size - f);
		colour = paint.rgb * (0.84 + 0.24 * hash(cell)) * (0.80 + 0.3 * grime) * mix(1.0, 0.85, smoothstep(0.5, 0.8, drip));
		colour *= 1.0 - 0.7 * line(min(near.x, near.y), 0.014, soft);
		tilt += (vec2(hash(cell + 7.0), hash(cell + 9.0)) - 0.5) * 0.035;
		rough = own.z > 0.0 ? own.z : 0.42;
		spec = 0.45;
	} else if (stuff == CONCRETE) {
		colour *= mix(1.0, 0.62, smoothstep(0.5, 0.8, drip));
	} else if (stuff == GLOW) {
		colour = vec3(0.0);
		shine = paint.rgb * own.z;
	} else if (stuff == GOLD) {
		// Lamps from below and the orange street, bent round the dome.
		vec3 bounced = reflect(-VIEW, face);
		float down = dot(bounced, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		metal = 1.0;
		rough = 0.24;
		colour = paint.rgb;
		float streak = 0.7 + 0.3 * sin(atan(n.x, n.z) * 24.0);
		shine = paint.rgb * (0.10 + own.w * 0.13 + own.w * (0.95 * smoothstep(0.25, -0.75, down) + 0.8 * exp(-pow((down + 0.25) * 5.0, 2.0)) * streak));
	} else if (stuff == IRON) {
		colour = paint.rgb * (0.7 + 0.6 * fine);
		rough = 0.5;
		spec = 0.5;
	} else if (stuff == RAIL) {
		// how: 0 iron bars, 1 turned stone, 2 a sheet of glass. Between the bars it is nearly dark.
		if (own.z > 1.5) {
			colour = vec3(0.05, 0.06, 0.06);
			rough = 0.06;
			spec = 0.6;
			shine = vec3(0.020, 0.017, 0.014) * (0.6 + 0.8 * fract(uv.x / 1.5 + uv.y * 0.3));
			colour = mix(colour, SNOW_WHITE * 0.8, smoothstep(0.14, 0.05, uv.y + (fine - 0.5) * 0.1));
		} else {
			float gap = own.z > 0.5 ? 0.26 : 0.13;
			float y = uv.y / 0.9;
			float r = own.z > 0.5 ? 0.05 + 0.045 * exp(-pow((y - 0.33) / 0.2, 2.0)) : 0.011;
			float bar = line((fract(uv.x / gap) - 0.5) * gap, r, soft);
			bar = mix(bar, own.z > 0.5 ? 0.55 : 0.25, smoothstep(gap * 0.2, gap * 0.6, soft));
			colour = mix(vec3(0.030, 0.026, 0.022), colour, bar);
		}
	} else if (stuff == GARLAND) {
		// how: 0 one string, more: a fringe that hangs that far
		float strand = floor(uv.x / 0.17);
		float drop = -uv.y;
		float hang = own.z * (0.35 + 0.65 * hash(vec2(strand, 15.0)));
		float fringe = bulbs((fract(uv.x / 0.17) - 0.5) * 0.17, drop, 0.11, soft) * step(0.0, drop) * step(drop, hang);
		fringe = mix(fringe, 0.15 * smoothstep(own.z, 0.0, drop), smoothstep(0.02, 0.09, soft));
		float string = bulbs(uv.y + 0.02, uv.x, 0.12, soft);
		shine = vec3(1.0, 0.58, 0.20) * (string * 7.0 + fringe * 5.0 * step(0.01, own.z)) + colour * vec3(1.0, 0.60, 0.26) * 0.55 * exp(-abs(uv.y) * 2.0);
	}

	vec3 dir = -vec3(dot(VIEW, along), dot(VIEW, up), dot(VIEW, face));
	dir.z = min(dir.z, -0.04);
	if (stuff == WINDOW) {
		// --- One window with the frame round it. how: 1 round, 2 pointed top; 4 small panes; 8 wide
		// panes; 16 garland; 32 no frame on the wall; 64 brown wood; 128 dark metal; its fraction: lit
		vec2 h = UV2;
		vec2 q = UV;
		int top = flags & 3;
		float seed = floor(own.y * 100.0);
		float lit = step(0.05, fract(own.z));
		float d = opening(q, h, top);
		float in_hole = 1.0 - smoothstep(-soft, soft * 0.5, d);
		vec3 wood = vec3(0.56, 0.56, 0.54);
		if ((flags & 64) == 64) wood = vec3(0.16, 0.080, 0.038);
		if ((flags & 128) == 128) wood = vec3(0.030, 0.031, 0.034);
		if ((flags & 32) == 32) colour = wood * 0.8;
		tilt += (abs(q.x) - h.x > abs(q.y) - h.y ? vec2(sign(q.x), 0.0) : vec2(0.0, sign(q.y))) * 0.5 * smoothstep(0.06, 0.12, d) * close;
		colour *= 1.0 - 0.35 * line(d - 0.02, 0.02, soft);
		// The sill with its snow.
		float heap = 0.03 + 0.09 * texture(noise, vec2(q.x * 0.45, seed * 0.37)).r;
		float below = q.y + h.y;
		if (below < heap && abs(q.x) < h.x + 0.09 && below > -0.05) {
			colour = SNOW_WHITE * (0.85 + 0.3 * fine);
			tilt = vec2(0.0, 0.8);
			in_hole = 0.0;
		} else if (below < -0.05) {
			colour *= 1.0 - 0.45 * smoothstep(-0.16, -0.05, below) * step(abs(q.x), h.x + 0.09);
		}
		if (in_hole > 0.0) {
			float deep = (flags & 8) == 8 ? 0.10 : 0.16;
			vec2 e = q + dir.xy / -dir.z * deep;
			float de = opening(e, h, top);
			vec3 seen;
			vec3 glow = vec3(0.0);
			float glass = 0.0;
			if (de > 0.0) {
				seen = paint.rgb * mix(0.85, 0.45, clamp(d / (d - de), 0.0, 1.0));
				if (e.y < -h.y) seen = SNOW_WHITE * 0.9;
			} else {
				float bar = 1.0 - smoothstep(0.055, 0.055 + soft, -de);
				if ((flags & 8) == 8) {
					float parts = max(1.0, round(h.x * 2.0 / 1.25));
					float w = h.x * 2.0 / parts;
					float x = fract((e.x + h.x) / w) * w;
					bar = max(bar, line(min(x, w - x), 0.028, soft));
				} else if ((flags & 4) == 4) {
					vec2 panes = vec2(max(2.0, round(h.x * 2.0 / 0.42)), max(2.0, round(h.y * 2.0 / 0.46)));
					vec2 w = h * 2.0 / panes;
					vec2 x = fract((e + h) / w) * w;
					x = min(x, w - x);
					bar = max(bar, max(line(x.x, 0.016, soft), line(x.y, 0.016, soft)));
					bar = max(bar, line(e.x, 0.045, soft));
				} else {
					if (h.x > 0.42) bar = max(bar, line(e.x - (hash(vec2(seed, 19.0)) < 0.35 ? h.x * 0.3 : 0.0), 0.034, soft));
					if (h.y > 0.85) bar = max(bar, line(e.y - h.y * 0.45, 0.026, soft));
				}
				glass = 1.0 - bar;
				vec3 light;
				float wide = max(h.x * 2.0 + 0.9, 3.4);
				float foot = clamp(2.5 - h.y * 2.0, 0.04, 0.9);
				vec3 inside = look_in(vec3(e.x + wide * 0.5, e.y + h.y + foot, 0.0), dir, vec3(wide, 2.8, 4.2), seed, light);
				// Curtains, drawn to a different width in each room, or a thin one across it all.
				float h2 = hash(vec2(seed, 27.0));
				float open_width = mix(0.20, 0.95, hash(vec2(seed, 63.0)));
				if ((flags & 8) == 8) open_width = max(open_width, 0.72);
				float cloth = smoothstep(open_width - 0.05, open_width, abs(e.x) / h.x);
				float folds = 0.72 + 0.28 * sin(e.x * 46.0 + h2 * 20.0) * smoothstep(0.05, 0.01, soft);
				vec3 dye = mix(vec3(0.75, 0.42, 0.25), vec3(0.85, 0.80, 0.70), h2);
				float veil = step(0.62, hash(vec2(seed, 65.0))) * 0.55;
				inside = mix(inside, light * folds * 0.42, veil);
				inside = mix(inside, light * dye * folds * 0.62, cloth * 0.92);
				glow = pow(inside, vec3(1.35)) * lit * glass * mix(0.6, 1.2, h2);
				vec3 dark = vec3(0.012, 0.013, 0.017) + dye * folds * 0.10 * max(cloth, veil * 0.6);
				seen = mix(dark, wood * (0.8 + 0.3 * fine), bar);
				// Dark panes show the night sky over the town.
				glow += vec3(0.022, 0.015, 0.011) * (1.0 - lit) * glass * (0.35 + 0.65 * (e.y + h.y) / (2.0 * h.y)) * (0.5 + 1.2 * hash(vec2(seed, 67.0)));
			}
			colour = mix(colour, seen, in_hole);
			shine = glow * in_hole;
			tilt *= 1.0 - in_hole;
			rough = mix(rough, mix(0.6, 0.08, glass), in_hole);
			spec = mix(spec, 0.6, glass * in_hole);
			takes = 1.0 - 0.9 * glass * in_hole;
		}
		if ((flags & 16) == 16) {
			float s = abs(q.x) - h.x > abs(q.y) - h.y ? q.y : q.x;
			shine += vec3(1.0, 0.58, 0.20) * bulbs(d - 0.09, s, 0.12, soft) * 7.0 + colour * vec3(1.0, 0.60, 0.26) * 0.55 * exp(-abs(d - 0.09) * 5.0);
		}
	} else if (stuff == HALL) {
		// --- A long band of glass. UV2: width of a pane, height; how: the share that is lit, 0..1; 2 more for a plain room
		float x = fract(UV.x / UV2.x) * UV2.x;
		float bar = max(line(min(x, UV2.x - x), 0.032, soft), max(line(UV.y - 0.04, 0.05, soft), line(UV.y - UV2.y + 0.04, 0.05, soft)));
		float lit;
		vec3 inside = look_through(UV, dir, UV2.y, own.z < 1.5 ? own.z : own.z - 2.0, own.z > 1.5, soft, lit);
		float glass = 1.0 - bar;
		float faint = pow(1.0 - max(dot(VIEW, face), 0.0), 2.0);
		colour = mix(vec3(0.012, 0.013, 0.016), paint.rgb, bar);
		shine = inside * glass * mix(0.030, 0.62, lit) + vec3(0.9, 0.75, 0.70) * 0.012 * faint * glass;
		rough = mix(0.5, 0.08, glass);
		spec = 0.6;
		takes = bar;
	} else if (stuff == SHOP) {
		// --- A shop window on a frosty night. UV2: half its size; how: what is sold, 0..4
		vec2 h = UV2;
		float bar = 1.0 - smoothstep(0.05, 0.05 + soft, h.x - abs(UV.x));
		bar = max(bar, 1.0 - smoothstep(0.05, 0.05 + soft, h.y - abs(UV.y)));
		float parts = max(1.0, round(h.x * 2.0 / 1.5));
		float w = h.x * 2.0 / parts;
		float x = fract((UV.x + h.x) / w) * w;
		bar = max(bar, line(min(x, w - x), 0.026, soft));
		float seed = floor(own.y * 100.0);
		vec2 spot = UV + h;
		vec3 haze;
		vec3 inside = behind_frost(spot, dir.xy / -dir.z, h.y * 2.0, int(own.z), seed, haze);
		vec2 ice = ice_on(spot, vec3(h.x - abs(UV.x), UV.y + h.y, h.y - UV.y), seed);
		inside = mix(inside, haze * 0.75 * (0.45 + 1.1 * ice.y), ice.x * 0.9);
		vec4 paper = paper_on(UV, h, seed * 3.0, soft);
		inside = mix(inside, paper.rgb * haze * 0.45, paper.a);
		if (h.x > 0.8 && hash(vec2(seed, 71.0)) > 0.40) {
			vec2 board = open_sign(vec2(UV.x - h.x * 0.45, UV.y - h.y * 0.5), soft);
			inside = mix(inside, vec3(1.0, 0.05, 0.03) * (board.x * 4.0 + 0.03), board.y);
		}
		colour = mix(mix(vec3(0.014), vec3(0.2) * ice.y, ice.x), paint.rgb, bar);
		shine = inside * (1.0 - bar) * 0.95;
		rough = mix(0.12, 0.6, max(bar, ice.x));
		spec = 0.5;
		takes = bar;
	}

	// The street's own light, thrown back up by the snow.
	shine += colour * vec3(1.0, 0.70, 0.46) * 0.105 * takes * (0.45 + 0.55 * exp(-max(high, 0.0) / 14.0)) * (1.0 - metal);
	// Floodlights stand along the foot and fade upwards; what faces up stays dark.
	if (own.w > 0.0 && stuff != GOLD) {
		float beam = 0.62 + 0.38 * cos(6.2832 * (uv.x / 3.4 + own.y));
		beam *= (0.16 + 0.84 * exp(-max(high, 0.0) / 6.5)) * clamp(0.75 - 0.75 * n.y, 0.04, 1.3);
		shine += colour * own.w * WARM * beam * takes;
	}
	ALBEDO = colour;
	EMISSION = shine;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	NORMAL = normalize(face + along * tilt.x + up * tilt.y);
}
