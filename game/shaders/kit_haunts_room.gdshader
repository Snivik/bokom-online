shader_type spatial;
// A restaurant behind its panes: laid tables with lamps, people, a cloth under the ceiling, a brick
// wall with bottles. Nothing of it is there, each pixel works out what one would see.
// UV     metres along the wall and above the floor inside
// UV2    where the group of panes begins, and how wide one is
// COLOR  the frame

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

const vec3 CANDLE = vec3(1.0, 0.69, 0.33);
const float DEEP = 7.4;
const float HIGH = 2.75;

varying flat vec3 way;
varying flat vec3 frame;

void vertex() {
	way = NORMAL;
	frame = pow(COLOR.rgb, vec3(2.2));
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130) + 0.071);
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

float inside_of(vec2 p, vec2 middle, vec2 size, float soft) {
	return smoothstep(1.0 + soft, 1.0 - soft, length((p - middle) / size));
}

float box(vec2 p, vec2 middle, vec2 half_size, float soft) {
	vec2 d = abs(p - middle) - half_size;
	return smoothstep(soft, -soft, max(d.x, d.y));
}

void fragment() {
	vec3 face = normalize(NORMAL);
	vec3 along = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(way.z, 0.0, -way.x, 0.0)).xyz);
	vec3 up = cross(face, along);
	vec3 ray = -vec3(dot(VIEW, along), dot(VIEW, up), dot(VIEW, face));
	vec2 slant = ray.xy / max(-ray.z, 0.05);
	vec2 q = UV;
	float soft = clamp(max(fwidth(q.x), fwidth(q.y)), 0.002, 0.5);

	// The shell of the room.
	float up_there = slant.y > 0.001 ? (HIGH - q.y) / slant.y : 1e3;
	float down_there = slant.y < -0.001 ? -q.y / slant.y : 1e3;
	float hit = min(DEEP, min(up_there, down_there));
	vec2 p = q + slant * hit;
	vec3 seen;
	if (hit == DEEP) {
		vec2 b = vec2(p.x / 0.25 + 0.5 * mod(floor(p.y / 0.08), 2.0), p.y / 0.08);
		seen = vec3(0.42, 0.20, 0.11) * (0.7 + 0.5 * mix(0.5, hash(floor(b)), smoothstep(0.05, 0.015, soft)));
		float bay = floor(p.x / 2.6);
		vec2 in_bay = vec2(fract(p.x / 2.6) * 2.6 - 1.3, p.y);
		if (hash(vec2(bay, 3.0)) < 0.55) { // shelves with bottles
			float shelf = box(in_bay, vec2(0.0, 1.45), vec2(0.95, 0.80), soft);
			vec2 s = vec2(in_bay.x / 0.105, (in_bay.y - 0.65) / 0.40);
			float bottle = smoothstep(0.42, 0.30, abs(fract(s.x) - 0.5)) * step(fract(s.y), 0.72) * step(0.12, fract(s.y));
			vec3 wine = mix(vec3(0.05, 0.10, 0.04), vec3(0.32, 0.07, 0.04), hash(floor(s) + 7.0)) * (0.5 + 1.3 * hash(floor(s)));
			seen = mix(seen, mix(vec3(0.20, 0.10, 0.05), wine, bottle), shelf);
		} else { // a picture with its own small lamp
			float picture = box(in_bay, vec2(0.0, 1.55), vec2(0.55, 0.38), soft);
			seen = mix(seen, vec3(0.62, 0.42, 0.20) * (0.5 + texture(noise, p * 0.5 + bay * 0.3).r), picture);
		}
		seen *= 0.55 + 1.5 * exp(-dot((in_bay - vec2(0.0, 2.05)) * vec2(0.8, 1.2), (in_bay - vec2(0.0, 2.05)) * vec2(0.8, 1.2)) * 2.0);
	} else if (slant.y > 0.0) { // cloth hung in waves under the roof
		seen = vec3(0.86, 0.72, 0.52) * (0.62 + 0.30 * sin(hit * 5.2) + 0.10 * sin(p.x * 3.0)) * 0.95;
	} else {
		seen = vec3(0.22, 0.12, 0.06) * (0.7 + 0.5 * step(0.5, fract(p.x / 0.3)));
	}

	// Rows of tables from the back to the front, and the lamps that hang between them.
	for (int k = 0; k < 3; k++) {
		float z = 5.5 - float(k) * 2.1;
		float hang = z + 0.9;
		if (hang < hit) {
			vec2 h = q + slant * hang;
			float n = floor(h.x / 1.9);
			vec2 lamp = vec2((n + 0.5) * 1.9, 2.02 + 0.16 * hash(vec2(n, float(k))));
			float r = length(h - lamp);
			seen = mix(seen, vec3(0.10, 0.06, 0.03), smoothstep(0.012 + soft, 0.012, abs(h.x - lamp.x)) * step(lamp.y, h.y) * min(1.0, 0.02 / soft));
			seen += CANDLE * 0.32 * exp(-r * r * 9.0);
			seen = mix(seen, vec3(3.4, 2.5, 1.5), smoothstep(0.13 + soft, 0.12 - soft * 0.5, r));
		}
		if (z < hit) {
			vec2 t = q + slant * z;
			float n = floor(t.x / 2.3);
			vec2 e = vec2(t.x - (n + 0.5) * 2.3, t.y);
			float taken = hash(vec2(n, float(k) + 11.0));
			float dim = 1.0 - 0.10 * float(k);
			for (float s = -1.0; s < 2.0; s += 2.0) { // who sits on either side
				float who = hash(vec2(n * 2.0 + s, float(k) + 21.0));
				if (who < 0.68) {
					vec3 dress = mix(vec3(0.07, 0.06, 0.07), 0.16 + 0.10 * cos(6.28 * (who * 5.0 + vec3(0.0, 0.12, 0.26))), 0.7);
					float lean = s * (0.74 + 0.10 * who);
					seen = mix(seen, dress * dim, inside_of(e, vec2(lean, 0.72), vec2(0.23, 0.45), soft * 3.0));
					seen = mix(seen, vec3(0.46, 0.27, 0.17) * dim, inside_of(e, vec2(lean - s * 0.05, 1.27), vec2(0.095, 0.125), soft * 6.0));
					seen = mix(seen, vec3(0.06, 0.04, 0.03), inside_of(e, vec2(lean, 1.33), vec2(0.105, 0.09), soft * 6.0) * step(1.31, e.y));
				} else { // an empty chair
					seen = mix(seen, vec3(0.13, 0.065, 0.03), box(e, vec2(s * 0.80, 0.55), vec2(0.045, 0.46), soft));
				}
			}
			vec3 cloth = vec3(0.92, 0.84, 0.70) * (0.72 + 0.25 * sin(e.x * 26.0)) * 0.95;
			seen = mix(seen, cloth, box(e, vec2(0.0, 0.52), vec2(0.50, 0.24), soft));
			seen = mix(seen, vec3(1.15, 1.02, 0.80), box(e, vec2(0.0, 0.76), vec2(0.52, 0.022), soft));
			seen = mix(seen, vec3(0.10, 0.02, 0.02), box(e, vec2(0.24, 0.93), vec2(0.026, 0.14), soft) * step(0.4, taken));
			seen = mix(seen, vec3(2.6, 1.5, 0.7), box(e, vec2(-0.05, 0.95), vec2(0.075 - (e.y - 0.95) * 0.25, 0.075), soft));
			seen += CANDLE * 0.22 * exp(-dot(e - vec2(-0.05, 0.93), e - vec2(-0.05, 0.93)) * 14.0);
		}
	}
	seen *= CANDLE * 1.02;

	// Warm breath on the cold glass, thickest at the sill, and the bars between the panes.
	float mist = smoothstep(0.52, 0.95, texture(noise, q * vec2(0.35, 0.22)).r * 0.6 + (1.0 - smoothstep(0.30, 1.35, q.y)) * 0.46);
	seen = mix(seen, CANDLE * 0.62, mist * 0.6);
	float x = q.x - UV2.x;
	float m = fract(x / UV2.y + 1e-3) * UV2.y;
	float off = min(m, UV2.y - m);
	float bar = smoothstep(0.030 + soft, max(0.030 - soft * 0.4, 0.0), off) * min(1.0, 0.05 / soft);
	ALBEDO = mix(vec3(0.014), frame, bar);
	EMISSION = seen * (1.0 - bar) * 1.5 + frame * CANDLE * bar * 0.55;
	ROUGHNESS = mix(0.10, 0.6, max(bar, mist * 0.6));
	SPECULAR = 0.5;
}
