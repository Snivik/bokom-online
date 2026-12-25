shader_type spatial;
render_mode cull_disabled;
// Bushes and creeper in winter: withered leaves, dark gaps between them, snow caught on top.
// COLOR.rgb  the leaves; COLOR.a  how much snow lies on them, 0..1

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 spot;
varying vec3 way;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 n = normalize(way);
	vec2 p = abs(n.y) > 0.8 ? spot.xz : (abs(n.x) > abs(n.z) ? spot.zy : spot.xy);
	float soft = clamp(max(fwidth(p.x), fwidth(p.y)), 0.002, 1.0);
	float near = smoothstep(0.10, 0.02, soft); // 1 where single leaves can be told apart
	float lumps = texture(noise, p * vec2(0.55, 0.42)).r;
	float leaves = texture(noise, p * vec2(3.1, 2.3) + 0.3).r;
	float twigs = texture(noise, p * vec2(5.3, 1.4) + 0.7).r;
	vec3 leaf = pow(COLOR.rgb, vec3(2.2)) * (0.55 + 1.0 * texture(noise, p * 0.9 + 0.2).r);
	float gap = smoothstep(0.56, 0.40, leaves * 0.6 + twigs * 0.4) * mix(0.55, 1.0, near);
	vec3 colour = mix(leaf, vec3(0.020, 0.014, 0.010), gap * 0.85);
	colour *= 0.40 + 1.25 * smoothstep(0.36, 0.66, lumps);
	float snow = smoothstep(0.57, 0.66, lumps * 0.45 + leaves * 0.35 + n.y * 0.28 + (COLOR.a - 0.5) * 0.34);
	colour = mix(colour, vec3(0.62, 0.65, 0.70) * (0.75 + 0.4 * leaves), snow);
	vec3 along = normalize((VIEW_MATRIX * vec4(n.z, 0.0, -n.x + 1e-4, 0.0)).xyz);
	vec3 up = cross(normalize(NORMAL), along);
	vec2 tilt = vec2(leaves - 0.5, twigs - 0.5) * 2.4 * near + vec2(lumps - 0.5, texture(noise, p * 0.5 + 0.5).r - 0.5) * 1.4;
	ALBEDO = colour;
	EMISSION = colour * vec3(1.0, 0.70, 0.46) * 0.09;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	NORMAL = normalize(normalize(NORMAL) + along * tilt.x + up * tilt.y);
}
