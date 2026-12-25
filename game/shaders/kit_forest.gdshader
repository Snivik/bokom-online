shader_type spatial;
render_mode cull_disabled;
// Trees, bushes and dry grass: bark, and cards with needles or twigs, all in one material.
// COLOR.rgb is the paint and COLOR.a how readily snow stays. UV is a place in the picture; for bark
// it is 0 to 1 around the trunk and metres up. UV2.x says what it is, UV2.y how much light gets there.
// See town/kit/forest_stock.gd, which has the same numbers.

const int CARD = 0;
const int PINE_BARK = 1;
const int BIRCH_BARK = 2;
const int GREY_BARK = 3;
const int TWIGS = 4;
const int LOOSE = 5;

const vec3 SNOW = vec3(0.70, 0.73, 0.79);
const vec3 WIND = vec3(0.62, 0.10, 0.78); // where it came from: snow clings to that side

uniform sampler2D picture : filter_linear_mipmap, repeat_disable; // light and dark, snow, wood, cover
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float cut = 0.42;
global uniform float now;

varying vec3 world;
varying vec3 out_way;
varying flat float own; // a number of the tree's own

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	own = fract(dot(foot.xz, vec2(0.7131, 0.3917)));
	if (UV2.x > 4.5) { // grass and bushes give way to the wind
		float gust = sin(now * 1.7 + foot.x * 0.35) + 0.5 * sin(now * 4.3 + foot.z * 0.9 + VERTEX.x * 3.0);
		VERTEX.xz += vec2(0.008, 0.010) * gust * VERTEX.y * VERTEX.y;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = mat3(MODEL_MATRIX) * NORMAL;
}

// Turns a normal by the slope of a height in metres that is known only dot by dot.
vec3 bumped(vec3 n, vec3 p, float high) {
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	float det = dot(px, a);
	vec3 slope = sign(det) * (dFdx(high) * a + dFdy(high) * b);
	return normalize(abs(det) * n - slope);
}

void fragment() {
	int what = int(UV2.x + 0.5);
	vec3 n = normalize(out_way);
	vec2 dots = UV * vec2(textureSize(picture, 0));
	float lod = max(0.5 * log2(max(dot(dFdx(dots), dFdx(dots)), dot(dFdy(dots), dFdy(dots)))), 0.0);
	float far = -VERTEX.z;
	float patchy = texture(noise, world.xz * 0.31 + world.y * vec2(0.19, 0.27)).r;
	vec3 paint = COLOR.rgb;
	float cover = 1.0;
	float snow = 0.0;
	float rough = 0.95;
	float high = 0.0;
	vec3 view_n = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	if (what == CARD || what >= TWIGS) {
		// Thin things vanish in the smaller pictures. Needles make up for it by covering more; twigs, which
		// would close up into leaves like that, are taken from a sharper one instead.
		bool thin = what >= TWIGS;
		vec4 seen = textureLod(picture, UV, clamp(thin ? lod - 1.3 : lod, 0.0, 5.0));
		cover = seen.a * (1.0 + lod * (thin ? 0.10 : 0.32));
		paint *= 0.25 + 1.5 * seen.r;
		float under = smoothstep(0.18, -0.12, dot(n, normalize(CAMERA_POSITION_WORLD - world))); // seen from below
		float fine = texture(noise, world.xz * 1.3 + world.y * vec2(0.9, 1.1)).r;
		float lying = seen.g * 0.95 + (patchy - 0.5) * 0.7 + (fine - 0.5) * 0.7 - 0.70 + COLOR.a * 0.2;
		float twig = texture(noise, world.xz * 4.1 + world.y * vec2(3.1, 3.7)).r;
		lying += (twig - 0.5) * 0.8 * smoothstep(40.0, 10.0, far);
		snow = smoothstep(0.0, 0.30, lying) * COLOR.a * (1.0 - 0.80 * under) * (0.55 + 0.45 * seen.r);
		// A flat card lit evenly looks like folded paper: every handful of needles leans another way.
		vec3 lean = vec3(fine, twig, texture(noise, world.zy * 2.3 + world.x * 1.7).r) - 0.5;
		view_n = normalize((VIEW_MATRIX * vec4(n + lean * vec3(2.6, 1.2, 2.6), 0.0)).xyz);
		paint *= 1.0 - 0.45 * under;
	} else {
		// Around the trunk every pattern has to repeat a whole number of times.
		float y = UV.y;
		float slow = texture(noise, vec2(UV.x + own, y * 0.11 + own * 3.0)).r;
		if (what == PINE_BARK) {
			float young = smoothstep(3.5, 9.5, y + (slow - 0.5) * 9.0);
			float crack = texture(noise, vec2(UV.x * 2.0 + own, y * 0.42)).r;
			float flake = texture(noise, vec2(UV.x * 4.0 + own * 2.0, y * 1.30 + own)).r;
			float deep = 1.0 - smoothstep(0.0, 0.11, abs(crack - 0.5)) * smoothstep(0.0, 0.06, abs(flake - 0.52) + 0.012);
			vec3 old_bark = mix(vec3(0.105, 0.086, 0.074), vec3(0.235, 0.200, 0.175), smoothstep(0.3, 0.7, flake)) * (1.0 - 0.78 * deep);
			vec3 new_bark = mix(vec3(0.27, 0.115, 0.048), vec3(0.47, 0.235, 0.105), smoothstep(0.3, 0.72, flake)) * (1.0 - 0.35 * deep);
			paint *= mix(old_bark, new_bark, young);
			high = (1.0 - deep) * mix(0.014, 0.003, young) + flake * 0.006;
		} else if (what == BIRCH_BARK) {
			float dash = texture(noise, vec2(UV.x + own, y * 3.1)).r;
			float scar = texture(noise, vec2(UV.x + own * 3.0, y * 0.55 + own)).r;
			float fine = texture(noise, vec2(UV.x * 5.0, y * 1.1)).r;
			float black = max(smoothstep(0.62, 0.70, dash) * 0.75, smoothstep(0.63, 0.69, scar + (fine - 0.5) * 0.15));
			float foot = smoothstep(1.5, 0.2, y + (slow - 0.5) * 2.4) * smoothstep(0.35, 0.6, fine + 0.15);
			paint *= mix(vec3(0.56, 0.545, 0.51) * (0.82 + 0.36 * slow), vec3(0.030, 0.026, 0.024), max(black, foot));
			high = -max(black, foot) * 0.004;
			rough = 0.7;
		} else {
			float crack = texture(noise, vec2(UV.x * 3.0 + own, y * 0.5)).r;
			float fine = texture(noise, vec2(UV.x * 6.0 + own, y * 1.7)).r;
			float deep = 1.0 - smoothstep(0.0, 0.10, abs(crack - 0.5));
			paint *= mix(vec3(0.085, 0.076, 0.068), vec3(0.185, 0.172, 0.155), fine) * (1.0 - 0.6 * deep);
			high = (1.0 - deep) * 0.007 + fine * 0.004;
		}
		float near = smoothstep(30.0, 9.0, far);
		if (near > 0.0) {
			view_n = normalize(mix(view_n, bumped(view_n, VERTEX, high), near * 0.85));
		}
		// It lies on whatever leans, is plastered along one side, and is drifted up around the foot.
		float grain = texture(noise, vec2(UV.x * 3.0, y * 0.9) + own).r;
		float lying = smoothstep(0.42, 0.62, n.y + (patchy - 0.5) * 0.4);
		float clinging = smoothstep(0.80, 1.02, dot(n, WIND) * 0.62 + (grain - 0.5) * 0.9 + (slow - 0.5) * 1.5 + high * 14.0) * 0.9;
		float drift = 0.8 * smoothstep(0.26, 0.08, y + (grain - 0.5) * 0.45) * step(0.5, COLOR.a);
		snow = max(max(lying, clinging) * COLOR.a, drift);
	}

	paint *= mix(0.25, 1.0, UV2.y);
	ALBEDO = mix(paint, SNOW * (0.80 + 0.32 * patchy) * mix(0.55, 1.0, UV2.y), snow);
	ROUGHNESS = mix(rough, 0.9, snow);
	SPECULAR = mix(0.35, 0.25, snow);
	NORMAL = view_n;
	AO = UV2.y;
	EMISSION = vec3(0.036, 0.028, 0.026) * snow * max(n.y, 0.0) * 0.5; // the glow of the sky
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = cut;
}
