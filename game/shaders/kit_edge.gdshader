shader_type spatial;
render_mode cull_disabled;
// Fences, walls and rails all wear this one material; the mesh says what each part is made of.
// COLOR: the paint, and in alpha how open the spot is (0 deep in a corner).
// UV: metres along, metres above the ground.
// UV2.x: metres below the ledge that water runs from; for snow, how unevenly it lies.
// UV2.y: the stuff, numbered as in KitEdges; a half more means somebody painted over the scribbles
// (on granite: a joint every metre; on snow: it melts away into the wet road where COLOR.a goes to 0).

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
const int MINERAL = 0;
const int PAINTED = 1;
const int STEEL = 2;
const int SNOW = 3;
const int STONE = 4;
const int GRANITE = 5;
const int ZINC = 6;
const int ICE = 7;
const int CHIPPED = 8;
const int ENAMEL = 9;
varying flat int stuff;
varying flat float half_more;
varying flat float pick;
varying vec3 world;
varying vec3 way;

float grain(vec2 p) {
	return texture(noise, p).r;
}

float hash(float p) {
	p = fract(p * 0.1031 + 0.113);
	p *= p + 33.33;
	return fract(p * (p + p));
}

// Metres that the surface stands out, for the small relief.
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
		// Seen from the world, so that the snow of two pieces meets.
		float lies = textureLod(noise, world.xz * 0.23, 2.0).r + 0.4 * textureLod(noise, world.xz * 0.9, 3.0).r - 0.7;
		VERTEX += (NORMAL * vec3(1.0, 0.4, 1.0) + vec3(0.0, 0.6, 0.0)) * lies * 2.0 * UV2.x;
		world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec3 n = normalize(way) * (FRONT_FACING ? 1.0 : -1.0);
	bool lying = stuff == SNOW || (stuff != STONE && abs(n.y) > 0.45);
	vec2 on = lying ? world.xz + world.y * vec2(1.31, -1.73) : UV + vec2(pick * 37.0, 0.0);
	float high = UV.y;
	float under = UV2.x;
	float mid = grain(on * 0.47 + 0.3);
	float fine = grain(on * 2.9);
	float trickle = lying ? 0.0 : grain(vec2(on.x * 0.83, on.y * 0.021 + pick));
	float streak = smoothstep(0.50, 0.74, trickle) * exp(-max(under, 0.0) * 0.45);
	float splash = lying ? 0.0 : smoothstep(0.85, -0.05, high + (mid - 0.5) * 0.9);
	vec3 mud = vec3(0.085, 0.072, 0.060);
	float shine = 0.88;
	float gloss = 0.35;
	float iron = 0.0;
	vec2 bumps = vec2(0.0);
	float open = COLOR.a;

	if (stuff == MINERAL || stuff == CHIPPED) {
		if (half_more > 0.5) {
			float cell = floor(UV.x / 5.0 + 0.5) + pick * 91.0;
			for (float k = 0.0; k < 2.0; k++) {
				vec2 at = vec2((hash(cell + k * 7.0) - 0.5) * 2.4, 0.75 + 0.6 * hash(cell + 3.0 + k));
				vec2 size = vec2(0.25 + 0.55 * hash(cell + 5.0 + k), 0.18 + 0.22 * hash(cell + 6.0 + k));
				vec2 out_by = abs(vec2(fract(UV.x / 5.0 + 0.5) * 5.0 - 2.5, high) - at) - size + (mid - 0.5) * 0.12;
				float painted = smoothstep(0.012, -0.012, max(out_by.x, out_by.y)) * step(0.45, hash(cell + 9.0 + k));
				paint = mix(paint, paint * mix(vec3(0.62, 0.64, 0.68), vec3(1.05, 0.96, 0.80), hash(cell + 12.0 + k)), painted);
			}
		}
		if (stuff == CHIPPED) {
			paint = mix(paint, vec3(0.23, 0.22, 0.21), smoothstep(0.665, 0.70, grain(on * 0.8 + 0.2) * 0.6 + fine * 0.4 + splash * 0.10));
		}
		paint *= 0.72 + 0.42 * mid + 0.18 * fine;
		paint *= 1.0 - 0.52 * streak;
		paint = mix(paint, mud, splash * 0.62);
		bumps = vec2(0.0028, 0.0010);
	} else if (stuff == PAINTED) {
		paint *= 0.86 + 0.24 * mid;
		paint *= 1.0 - 0.25 * streak;
		paint = mix(paint, mud * 1.3, splash * 0.5);
		shine = 0.42 + 0.3 * splash + 0.15 * mid;
		gloss = 0.5;
	} else if (stuff == STEEL) {
		float rust = smoothstep(0.38, 0.62, mid * 0.6 + trickle * 0.25 + fine * 0.25);
		paint = mix(paint, vec3(0.120, 0.062, 0.034) * (0.6 + 0.8 * fine), rust * 0.85);
		paint = mix(paint, vec3(0.24, 0.23, 0.22), smoothstep(0.55, 0.75, grain(on * 1.1 + 0.7)) * 0.4); // dried salt
		shine = mix(0.42, 0.85, rust);
		iron = 0.35 * (1.0 - rust);
		gloss = 0.5;
	} else if (stuff == ZINC) {
		paint *= 0.70 + 0.35 * mid + 0.25 * step(0.55, fine);
		paint = mix(paint, mud * 1.6, smoothstep(0.55, 0.8, mid) * 0.5 + splash * 0.3);
		shine = 0.46;
		iron = 0.35;
		gloss = 0.55;
	} else if (stuff == STONE) {
		float vein = grain(on * vec2(1.3, 2.1) + 0.6);
		paint *= 0.45 + 0.50 * mid + 0.55 * vein;
		paint = mix(paint, paint * vec3(1.25, 0.95, 0.68), smoothstep(0.55, 0.75, grain(on * 0.9 + 0.1)) * 0.6);
		paint *= 0.80 + 0.45 * smoothstep(0.35, 0.65, grain(on * 7.0));
		paint *= 1.0 - 0.45 * streak;
		paint = mix(paint, mud, splash * 0.35);
		bumps = vec2(0.030, 0.011);
		shine = 0.74 + 0.2 * fine;
		gloss = 0.45;
	} else if (stuff == GRANITE) {
		paint *= mix(0.55, 1.35, smoothstep(0.25, 0.75, grain(on * 23.0)));
		paint *= 0.82 + 0.3 * mid;
		if (half_more > 0.5) {
			float joint = abs(fract(UV.x + 0.5) - 0.5);
			float soft = max(fwidth(UV.x), 0.003);
			paint *= 1.0 - 0.75 * smoothstep(0.008 + soft, 0.006, joint) * min(1.0, 0.016 / soft);
		}
		paint *= 1.0 - 0.4 * streak;
		paint = mix(paint, mud, splash * (half_more > 0.5 ? 0.25 : 0.55));
		bumps = vec2(0.0, 0.002);
		shine = 0.62;
		gloss = 0.5;
	} else if (stuff == ENAMEL) {
		paint *= 0.86 + 0.2 * mid;
		paint *= 1.0 - 0.35 * streak;
		paint = mix(paint, mud, splash * 0.45);
		shine = 0.34 + 0.25 * mid;
		gloss = 0.5;
	} else if (stuff == ICE) {
		shine = 0.12;
		gloss = 0.7;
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
	if (stuff < SNOW || (stuff > SNOW && stuff != ICE)) {
		// What the wind left on every edge that looks up.
		float held = stuff == STONE ? 0.42 : 0.62;
		float dust = smoothstep(held, held + 0.14, n.y + (fine - 0.5) * 0.7 + (mid - 0.5) * 0.5) * step(0.12, n.y);
		paint = mix(paint, vec3(0.62, 0.64, 0.68) * (0.8 + 0.3 * fine), dust);
		shine = mix(shine, 0.9, dust);
		iron *= 1.0 - dust;
	}
	if (bumps.y > 0.0) {
		vec3 t = lying ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 b = lying ? vec3(0.0, 0.0, 1.0) : cross(n, t);
		float here = relief(on, bumps);
		vec2 lean = vec2(relief(on + vec2(0.006, 0.0), bumps), relief(on + vec2(0.0, 0.006), bumps)) - here;
		NORMAL = normalize((VIEW_MATRIX * vec4(n - (t * lean.x + b * lean.y) / 0.006, 0.0)).xyz);
	}
	ALBEDO = paint * mix(0.30, 1.0, open);
	AO = open;
	ROUGHNESS = shine;
	SPECULAR = gloss * open;
	METALLIC = iron;
}
