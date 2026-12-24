shader_type spatial;
// Winter street. UV is (metres right of the centre line, metres along the road).

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;

uniform sampler2D puddles : filter_linear, repeat_enable; // across the road (12 m) by along it (1000 m)

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float d = UV.x;
	float s = UV.y;
	float large = texture(noise, world.xz * 0.018).r;
	float mid = texture(noise, world.xz * 0.11).r;
	float fine = texture(noise, world.xz * 0.9).r;
	float along = texture(noise, vec2(d * 0.55, s * 0.012)).r;

	// Tyre tracks in each lane, worn down to ice and wet asphalt.
	float wander = (texture(noise, vec2(s * 0.004, 0.3)).r - 0.5) * 0.9;
	float lane = abs(d) - 2.0 + wander * 0.5;
	float track = max(exp(-pow((lane - 0.76) * 2.7, 2.0)), exp(-pow((lane + 0.76) * 2.7, 2.0)));
	float road = smoothstep(5.4, 4.7, abs(d) + (mid - 0.5) * 1.2);
	float worn = road * clamp(track * 1.25 + (along - 0.52) * 2.4 + (large - 0.5) * 1.7 - 0.12, 0.0, 1.0);
	worn = smoothstep(0.22, 0.72, worn + (fine - 0.5) * 0.35);
	float ice = worn * smoothstep(0.36, 0.62, mid * 0.6 + large * 0.5);

	vec3 snow = mix(vec3(0.60, 0.61, 0.65), vec3(0.80, 0.82, 0.86), fine);
	// Slush and grit near the traffic.
	snow = mix(snow, vec3(0.33, 0.31, 0.30), road * (0.35 + 0.45 * mid) * 0.75);
	vec3 asphalt = mix(vec3(0.020), vec3(0.055), fine);
	ALBEDO = mix(snow, asphalt, worn * 0.93);
	ROUGHNESS = mix(0.78, mix(0.42, 0.13, ice), worn);
	SPECULAR = mix(0.35, 0.6, worn);

	// Standing slush: dark, mirror-smooth water with a grey, soaked rim.
	float pool = 0.0;
	if (abs(d) < 5.8) pool = textureLod(puddles, vec2((d + 6.0) / 12.0, s / 1000.0), 0.0).r + (mid - 0.5) * 0.45 + (fine - 0.5) * 0.18;
	float soaked = smoothstep(0.12, 0.34, pool);
	float water = smoothstep(0.36, 0.44, pool);
	float floes = water * smoothstep(0.60, 0.68, fine * 0.7 + mid * 0.35);
	ALBEDO = mix(ALBEDO, vec3(0.105, 0.098, 0.092) * (0.7 + 0.6 * fine), soaked);
	ALBEDO = mix(ALBEDO, vec3(0.012, 0.011, 0.010), water);
	ALBEDO = mix(ALBEDO, vec3(0.30, 0.30, 0.31), floes);
	ROUGHNESS = mix(mix(ROUGHNESS, 0.34, soaked), mix(0.045, 0.5, floes), water);
	SPECULAR = mix(SPECULAR, 0.55, max(soaked, water));
	worn = max(worn, water * (1.0 - floes));

	// Small relief: crumbly snow, smooth ice.
	float e = 0.35;
	float hx = texture(noise, (world.xz + vec2(e, 0.0)) * 0.9).r - fine;
	float hz = texture(noise, (world.xz + vec2(0.0, e)) * 0.9).r - fine;
	vec3 bump = vec3(-hx, 0.0, -hz) * mix(0.55, 0.05, worn);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);

	// Snow crystals that catch the lamps.
	float near = smoothstep(14.0, 2.0, -VERTEX.z);
	vec2 grain = floor(world.xz * 160.0);
	float glint = step(0.9965, hash(grain + floor(VIEW.xy * 26.0)));
	ROUGHNESS = mix(ROUGHNESS, 0.12, glint * near * (1.0 - worn));
}
