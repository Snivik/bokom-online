// Stone, concrete, plaster and iron of the landmarks: painted by vertex colour,
// with dirt, drip streaks, snow on what faces up, and floodlight from below (or,
// where its strength is negative, from lamps above).

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float cover = 0.5; // how readily snow lies
uniform float streaks = 0.14;
uniform float gloss = 0.85;
uniform float metal = 0.0;
uniform float glow = 9.0; // of parts whose colour has alpha
uniform vec2 joints = vec2(0.0); // size of the blocks or panels, 0 for none
uniform vec3 flood_tint = vec3(1.0, 0.70, 0.40);
uniform float flood_tall = 9.0;
varying vec3 local;
varying vec3 local_normal;
varying float up;
varying flat vec2 lamp;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	lamp = UV2;
#ifdef FAR
	POSITION = never_cut(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
#endif
}

void fragment() {
	vec3 n = normalize(local_normal);
	vec2 uv = abs(n.y) > 0.8 ? local.xz : vec2(abs(n.x) > abs(n.z) ? local.z : local.x, local.y);
	float grime = texture(noise, uv * 0.055).r;
	float fine = texture(noise, uv * 0.45).r;
	float drip = texture(noise, vec2(uv.x * 0.21, uv.y * 0.016)).r;
	vec3 paint = pow(COLOR.rgb, vec3(2.2)) * (0.62 + 0.45 * grime + 0.22 * fine);
	paint *= 1.0 - streaks * smoothstep(0.42, 0.80, drip) * step(abs(n.y), 0.8);
	if (joints.x > 0.0) {
		vec2 q = uv / joints + vec2(0.5 * mod(floor(uv.y / joints.y), 2.0) * step(joints.y, 1.0), 0.0);
		vec2 near = min(fract(q), 1.0 - fract(q)) * joints;
		float soft = max(fwidth(uv.x), fwidth(uv.y));
		paint *= mix(1.0, 0.5, (1.0 - smoothstep(0.012, 0.014 + soft, min(near.x, near.y))) * step(abs(n.y), 0.8) * smoothstep(0.25, 0.05, soft));
	}
	float snow = smoothstep(1.0 - cover, 1.2 - cover, up + (fine - 0.5) * 0.3) * (1.0 - step(0.02, COLOR.a));
	ALBEDO = mix(paint, vec3(0.50, 0.52, 0.57) * (0.85 + 0.3 * fine), snow);
	ROUGHNESS = mix(gloss, 0.9, snow);
	METALLIC = metal * (1.0 - snow);
	SPECULAR = 0.35;
	// Floodlights stand at the foot: what faces down is bright, what faces up is dark.
	float rise = local.y - lamp.x;
	float beam = step(-0.3, rise) * (0.12 + 0.88 * exp(-max(rise, 0.0) / flood_tall)) * clamp(0.62 - 0.55 * n.y, 0.05, 1.2);
	if (lamp.y < 0.0) beam = -(0.15 + 0.85 * exp(-max(-rise, 0.0) / flood_tall)) * clamp(0.70 + 0.5 * n.y, 0.05, 1.2); // or they hang above
	EMISSION = pow(COLOR.rgb, vec3(2.2)) * COLOR.a * glow + ALBEDO * flood_tint * lamp.y * beam;
	EMISSION += ALBEDO * snow * vec3(0.050, 0.040, 0.038); // the sky over a city is never quite dark
#ifdef FAR
	EMISSION *= through_haze(VERTEX, local.y);
	if (melted(VERTEX, FRAGCOORD.xy)) discard;
#endif
}
