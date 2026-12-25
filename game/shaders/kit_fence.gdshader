shader_type spatial;
render_mode cull_disabled;
// Everything solid of KitFences wears this one material; the mesh says what each part is made of.
// COLOR: the paint, and in alpha how open the spot is (0 deep in a corner); on GROUND how much snow lies there.
// UV: metres along, metres above the ground.
// UV2.x: metres below the ledge that water runs from; for snow, how unevenly it lies.
// UV2.y: the stuff, numbered as in KitFences; a half more says something else of each.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
const int MINERAL = 0; // a half more: rust runs down it
const int PAINTED = 1; // a half more: it flakes and rusts from the foot up
const int STEEL = 2;
const int SNOW = 3; // a half more: it melts away where COLOR.a goes to 0
const int ZINC = 6;
const int ICE = 7;
const int BRICK = 10; // a half more: wet, with white salt
const int TIMBER = 11; // a half more: the grain runs upright
const int PLASTER = 12; // a half more: with creeper on it
const int RUBBLE = 13;
const int GROUND = 14;
const int RUBBER = 15; // a half more: smooth
const int RAIL = 16;
const int RUSTY = 17;
const int CLOTH = 18;
const int SIDING = 19;
const int GLOW = 20;
varying flat int stuff;
varying flat float half_more;
varying flat float pick;
varying vec3 world;
varying vec3 way;

#include "res://shaders/kit_fence_vines.gdshaderinc"

float grain(vec2 p) {
	return texture(noise, p).r;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float relief(vec2 p, vec2 amount) {
	return grain(p * 0.83) * amount.x + grain(p * 3.7 + 0.4) * amount.y;
}

void vertex() {
	stuff = int(UV2.y + 0.01);
	half_more = step(0.25, fract(UV2.y + 0.01));
	pick = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 8.0), vec2(0.129898, 0.78233))) * 4375.85);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = mat3(MODEL_MATRIX) * NORMAL;
	if (stuff == SNOW) {
		// The same as in kit_edge, so that snow of both meets.
		float lies = textureLod(noise, world.xz * 0.23, 2.0).r + 0.4 * textureLod(noise, world.xz * 0.9, 3.0).r - 0.7;
		VERTEX += (NORMAL * vec3(1.0, 0.4, 1.0) + vec3(0.0, 0.6, 0.0)) * lies * 2.0 * UV2.x;
		world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec3 n = normalize(way) * (FRONT_FACING ? 1.0 : -1.0);
	bool lying = stuff == SNOW || stuff == GROUND || abs(n.y) > 0.45;
	vec3 t = lying ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 b = lying ? vec3(0.0, 0.0, 1.0) : cross(n, t);
	vec2 on = lying ? world.xz + world.y * vec2(1.31, -1.73) : UV + vec2(pick * 37.0, 0.0);
	if (stuff == SNOW || stuff == GROUND) {
		// Heaps and banks have steep sides, on which a picture laid from above would be drawn out into streaks.
		on = n.y > 0.60 ? world.xz : vec2(abs(n.x) > abs(n.z) ? world.z : world.x, world.y);
	}
	float high = UV.y;
	float under = UV2.x;
	float mid = grain(on * 0.47 + 0.3);
	float fine = grain(on * 2.9);
	float trickle = lying ? 0.0 : grain(vec2(on.x * 0.83, on.y * 0.021 + pick));
	float streak = smoothstep(0.50, 0.74, trickle) * exp(-max(under, 0.0) * 0.45);
	float splash = lying ? 0.0 : smoothstep(0.95, -0.05, high + (mid - 0.5) * 0.9);
	const vec3 mud = vec3(0.085, 0.072, 0.060);
	const vec3 rust = vec3(0.150, 0.060, 0.026);
	float shine = 0.88;
	float gloss = 0.35;
	float iron = 0.0;
	float held = 0.62; // how steep a face may be that still holds snow
	vec2 bumps = vec2(0.0);
	vec2 lean = vec2(0.0); // how the face tilts, along and up
	float open = COLOR.a;

	if (stuff == MINERAL) {
		paint *= 0.70 + 0.44 * mid + 0.20 * fine;
		paint *= 1.0 - 0.55 * streak;
		if (half_more > 0.5) {
			float run = smoothstep(0.52, 0.66, grain(vec2(on.x * 0.61, on.y * 0.05 + 0.2))) * (0.35 + 0.65 * fine);
			paint = mix(paint, rust * 1.5, run * 0.65 * exp(-max(under, 0.0) * 0.9));
			paint = mix(paint, vec3(0.16, 0.14, 0.12), smoothstep(0.60, 0.68, grain(on * 0.9 + 0.2) * 0.65 + fine * 0.35) * 0.8);
		}
		paint = mix(paint, mud, splash * 0.5);
		bumps = vec2(0.0035, 0.0014);
	} else if (stuff == PAINTED) {
		paint *= 0.84 + 0.26 * mid + 0.10 * (pick - 0.5);
		paint *= 1.0 - 0.32 * streak;
		shine = 0.52 + 0.15 * mid;
		if (half_more > 0.5) {
			float off = smoothstep(0.60, 0.67, grain(on * 1.7 + 0.1) * 0.6 + fine * 0.4 + 0.24 * exp(-max(high, 0.0) * 3.2));
			paint = mix(paint, rust * (0.6 + 0.9 * fine), off);
			shine = mix(shine, 0.9, off);
		}
		// Dried salt: a pale veil over the lowest metre, thrown up by every car that passes.
		float salt = lying ? 0.0 : smoothstep(1.7, 0.0, high + (mid - 0.5) * 1.6);
		paint = mix(paint, vec3(0.130, 0.118, 0.105), salt * 0.42 * (0.4 + 0.9 * fine));
		shine = mix(shine, 0.8, salt * 0.7);
		held = 0.80; // it slides off paint
		gloss = 0.22; // or the lamps would wash the colour out
	} else if (stuff == STEEL || stuff == RUSTY) {
		float eaten = stuff == RUSTY ? smoothstep(0.24, 0.44, mid * 0.5 + fine * 0.5) : smoothstep(0.44, 0.66, mid * 0.6 + trickle * 0.25 + fine * 0.25);
		vec3 crust = mix(rust * 0.55, vec3(0.24, 0.10, 0.040), smoothstep(0.35, 0.70, grain(on * vec2(1.7, 0.9) + 0.4)));
		paint = mix(paint, crust * (0.65 + 0.7 * fine), eaten * (stuff == RUSTY ? 0.96 : 0.8));
		paint *= 1.0 - 0.4 * streak;
		shine = mix(0.45, 0.86, eaten);
		iron = 0.3 * (1.0 - eaten);
		bumps = vec2(0.0, stuff == RUSTY ? 0.0020 : 0.0006);
	} else if (stuff == ZINC) {
		paint *= 0.70 + 0.35 * mid + 0.22 * step(0.55, fine);
		paint = mix(paint, mud * 1.6, smoothstep(0.55, 0.8, mid) * 0.5 + splash * 0.3);
		shine = 0.48;
		iron = 0.35;
		gloss = 0.55;
	} else if (stuff == BRICK) {
		const float COURSE = 0.077;
		const float LONG = 0.262;
		vec2 p = vec2(UV.x, world.y);
		vec2 px = max(fwidth(p), vec2(0.0006));
		float row = floor(p.y / COURSE);
		float u = p.x / LONG + 0.5 * mod(row, 2.0);
		vec2 f = vec2(fract(u) * LONG, fract(p.y / COURSE) * COURSE);
		vec2 edge = min(f, vec2(LONG, COURSE) - f);
		const float JOINT = 0.0055;
		vec2 in_x = clamp((edge - JOINT) / px + 0.5, 0.0, 1.0);
		float near = clamp(1.6 - px.y / COURSE * 2.4, 0.0, 1.0);
		float face = mix(0.82, in_x.x * in_x.y, near);
		float own = mix(0.5, hash(vec2(floor(u), row)), near);
		float burnt = mix(0.12, step(0.86, hash(vec2(row, floor(u) + 7.0))), near);
		vec3 clay = paint * (0.62 + 0.62 * own) * mix(vec3(1.0), vec3(0.45, 0.42, 0.44), burnt);
		clay *= 0.75 + 0.5 * fine;
		vec3 mortar = vec3(0.19, 0.175, 0.16) * (0.7 + 0.6 * mid);
		paint = mix(mortar, clay, face);
		paint *= 1.0 - 0.5 * streak;
		shine = 0.90;
		if (half_more > 0.5) {
			// Water comes through this wall: dark and wet below, white where it dried.
			float seep = grain(vec2(world.x * 0.31 + world.z * 0.29, world.y * 0.035));
			float wet = smoothstep(0.50, 0.62, seep) * smoothstep(-0.2, 1.2, under);
			float bloom = smoothstep(0.52, 0.60, grain(vec2(world.x * 0.37 + world.z * 0.41, world.y * 0.09) + 0.43)) * smoothstep(0.45, 0.80, fine * 0.7 + mid * 0.4);
			paint = mix(paint, vec3(0.42, 0.40, 0.37), bloom * 0.30 * (1.0 - wet));
			paint *= mix(1.0, 0.50, wet);
			shine = mix(0.90, 0.30, wet);
			gloss = mix(0.35, 0.6, wet);
		}
		paint = mix(paint, mud, splash * 0.45);
		lean = sign(f - vec2(LONG, COURSE) * 0.5) * (1.0 - smoothstep(vec2(JOINT), vec2(JOINT + 0.006), edge)) * 0.45 * smoothstep(0.35, 1.0, near);
		held = 0.5;
	} else if (stuff == TIMBER) {
		vec2 along = half_more > 0.5 ? on.yx : on;
		float own = hash(floor(vec2(COLOR.r, COLOR.g) * 255.0 + 0.5));
		float vein = grain(vec2(along.x * 0.09, along.y * 2.6) + own);
		paint *= 0.55 + 0.75 * vein + 0.18 * fine;
		paint *= 1.0 - 0.4 * streak;
		paint = mix(paint, vec3(0.115, 0.108, 0.100), smoothstep(0.50, 0.72, grain(vec2(along.x * 0.31, along.y * 0.9) + 0.7)) * 0.45); // gone grey
		paint = mix(paint, mud, splash * 0.4);
		shine = 0.78;
	} else if (stuff == PLASTER) {
		paint *= 0.72 + 0.40 * mid + 0.16 * fine;
		paint *= 1.0 - 0.45 * streak;
		float fallen = smoothstep(0.645, 0.655, grain(on * 0.37 + 0.6) + 0.10 * splash);
		paint = mix(paint, vec3(0.20, 0.085, 0.052) * (0.6 + 0.7 * fine), fallen * 0.8);
		if (half_more > 0.5) {
			vec2 p = vec2(dot(world.xz, t.xz), world.y);
			vec3 stems = creeper(noise, p + 3.1, max(fwidth(p.x), fwidth(p.y)), 1.6);
			paint = mix(paint * (1.0 - 0.35 * stems.x), vec3(0.030, 0.021, 0.015), stems.x * 0.85);
		}
		paint = mix(paint, mud, splash * 0.5);
		bumps = vec2(0.004, 0.0012);
	} else if (stuff == RUBBLE) {
		vec2 p = vec2(UV.x + pick * 13.0, UV.y) / vec2(0.36, 0.27);
		p += (vec2(textureLod(noise, on * 0.9, 3.0).r, textureLod(noise, on * 0.9 + 0.5, 3.0).r) - 0.5) * 0.45;
		vec2 cell = floor(p);
		float first = 9.0;
		float second = 9.0;
		vec2 from = vec2(0.0);
		vec2 id = vec2(0.0);
		for (float y = -1.0; y <= 1.0; y++) {
			for (float x = -1.0; x <= 1.0; x++) {
				vec2 k = cell + vec2(x, y);
				vec2 r = k + 0.14 + 0.72 * vec2(hash(k), hash(k + 57.3)) - p;
				float d = dot(r, r);
				if (d < first) {
					second = first;
					first = d;
					from = -r;
					id = k;
				} else {
					second = min(second, d);
				}
			}
		}
		float rim = (sqrt(second) - sqrt(first)) * 0.30; // about metres to the joint
		float px = max(max(fwidth(UV.x), fwidth(UV.y)), 0.0006);
		float near = clamp(1.4 - px * 9.0, 0.0, 1.0);
		float face = mix(0.85, smoothstep(0.012 - px, 0.026 + px, rim), near);
		float own = mix(0.5, hash(id + 11.7), near);
		paint = mix(paint, mix(vec3(0.33, 0.31, 0.29), paint * vec3(1.06, 0.90, 0.84), step(0.38, own)), 0.75 * near) * (0.78 + 0.40 * own);
		paint *= 0.66 + 0.36 * grain(on * vec2(1.3, 2.1) + 0.6) + 0.32 * fine;
		paint = mix(vec3(0.185, 0.175, 0.165) * (0.6 + 0.8 * fine), paint, face);
		paint *= 1.0 - 0.45 * streak;
		paint = mix(paint, mud, splash * 0.35);
		lean = from * (1.0 - smoothstep(0.03, 0.10, rim)) * 1.1 * near;
		bumps = vec2(0.008, 0.0030);
		held = 0.60;
		shine = 0.80;
	} else if (stuff == GROUND) {
		float stones = grain(on * 6.1);
		float clods = grain(on * 1.3 + 0.2);
		paint *= 0.50 + 0.65 * clods + 0.45 * smoothstep(0.45, 0.70, stones);
		paint = mix(paint, vec3(0.20, 0.19, 0.18), smoothstep(0.60, 0.66, stones) * 0.7);
		float cover = smoothstep(0.02, 0.22, COLOR.a + (n.y - 0.75) * 1.3 + (mid - 0.5) * 1.1 + (fine - 0.5) * 0.5 - 0.5);
		paint = mix(paint, vec3(0.60, 0.62, 0.66) * (0.8 + 0.3 * fine), cover);
		bumps = mix(vec2(0.05, 0.020), vec2(0.010, 0.003), cover);
		shine = 0.93;
		gloss = 0.25;
		open = 1.0;
		held = 9.0;
	} else if (stuff == RUBBER) {
		vec2 px = max(fwidth(world.xz), vec2(0.0006));
		vec2 f = (fract(UV / 0.055) - 0.5) * 0.055;
		float stud = smoothstep(0.018 + px.x, 0.013, length(f)) * clamp(1.3 - px.x * 45.0, 0.0, 1.0);
		float seam = smoothstep(0.011 + px.x, 0.005, abs(fract(UV.x / 0.6 + 0.5) - 0.5) * 0.6);
		if (half_more > 0.5) { // steel and concrete that wheels run over
			stud = 0.0;
			seam = 0.0;
		}
		paint *= (0.75 + 0.5 * mid + 0.45 * stud) * (1.0 - 0.75 * seam);
		paint = mix(paint, vec3(0.105, 0.098, 0.090), smoothstep(0.35, 0.80, grain(on * 0.4) * 0.7 + fine * 0.3) * 0.5); // salt in the dips
		shine = 0.55 + 0.35 * mid;
		held = 9.0;
		lean = -f / 0.018 * stud * 0.35;
	} else if (stuff == RAIL) {
		float top = smoothstep(0.75, 0.95, n.y);
		paint = mix(rust * (0.35 + 0.6 * fine), vec3(0.62, 0.61, 0.60), top);
		shine = mix(0.88, 0.30 + 0.12 * mid, top);
		iron = top * 0.55; // the night has little that pure metal could mirror
		gloss = 0.5;
		held = 9.0;
	} else if (stuff == CLOTH) {
		paint *= 0.80 + 0.32 * mid;
		vec2 px = max(fwidth(on), vec2(0.0006));
		paint *= 1.0 - 0.18 * step(0.5, fract(on.x / 0.012)) * clamp(1.0 - px.x * 120.0, 0.0, 1.0);
		paint *= 1.0 - 0.35 * streak;
		paint = mix(paint, mud * 1.5, splash * 0.4);
		shine = 0.62;
	} else if (stuff == SIDING) {
		const float LAP = 0.19;
		float px = max(fwidth(UV.y), 0.0006);
		float f = fract(UV.y / LAP);
		float near = clamp(1.5 - px / LAP * 2.5, 0.0, 1.0);
		float shade = smoothstep(1.0 - 0.13 - px / LAP, 1.0 - 0.02, f) * near;
		paint *= 0.88 + 0.18 * mid;
		paint *= 1.0 - 0.30 * streak;
		paint = mix(paint, mud * 1.4, splash * 0.40);
		paint *= 1.0 - 0.72 * shade;
		lean = vec2(0.0, -0.16) * near;
		shine = 0.55;
	} else if (stuff == GLOW) {
		EMISSION = paint * under * (0.75 + 0.5 * mid);
		paint = vec3(0.02);
		shine = 0.15;
	} else if (stuff == ICE) {
		shine = 0.10 + 0.25 * fine;
		gloss = 0.75;
		bumps = vec2(0.006, 0.0010);
		EMISSION = paint * 0.004;
	} else {
		paint *= 0.86 + 0.28 * fine;
		bumps = vec2(0.008, 0.0017);
		shine = 0.92;
		if (half_more > 0.5) {
			float left = smoothstep(0.0, 0.25, COLOR.a - 0.75 * grain(on * 0.9) - 0.25 * fine + 0.12);
			paint = mix(vec3(0.030, 0.029, 0.028), paint * (0.6 + 0.8 * mid), left);
			shine = mix(0.30, 0.92, left);
			bumps *= left;
			open = 1.0;
		}
		gloss = 0.25;
	}
	if (stuff != SNOW && stuff != ICE && stuff != GLOW) {
		// What the wind left on every edge that looks up.
		float dust = smoothstep(held, held + 0.14, n.y + (fine - 0.5) * 0.7 + (mid - 0.5) * 0.5) * step(0.12, n.y);
		paint = mix(paint, vec3(0.62, 0.64, 0.68) * (0.8 + 0.3 * fine), dust);
		shine = mix(shine, 0.9, dust);
		iron *= 1.0 - dust;
		lean *= 1.0 - dust;
	}
	if (bumps.y > 0.0) {
		float here = relief(on, bumps);
		lean -= (vec2(relief(on + vec2(0.006, 0.0), bumps), relief(on + vec2(0.0, 0.006), bumps)) - here) / 0.006;
	}
	if (lean != vec2(0.0)) {
		NORMAL = normalize((VIEW_MATRIX * vec4(n + t * lean.x + b * lean.y, 0.0)).xyz);
	}
	ALBEDO = paint * mix(0.30, 1.0, open);
	AO = open;
	ROUGHNESS = shine;
	SPECULAR = gloss * open;
	METALLIC = iron;
}
