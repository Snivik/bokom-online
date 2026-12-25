shader_type spatial;
// Dark setts laid in fans, with pale rings, half under snow. The rim runs out raggedly.
// UV is metres from the middle of the patch, UV2.x its half width and UV2.y its half depth.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
varying flat vec2 half_size;
varying vec3 world;

float hash(vec2 p) {
	p = fract((p + 3.7) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

void vertex() {
	half_size = UV2;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float soft = max(fwidth(UV.x), fwidth(UV.y));
	float wide = texture(noise, world.xz * 0.021).r;
	float patchy = texture(noise, world.xz * 0.11).r;
	float fine = texture(noise, world.xz * 0.9).r;
	// Fans: rows of arches, every other row shifted by half an arch.
	const float R = 1.3;
	vec2 best = vec2(1e3, 0.0);
	float ring = 0.0;
	float along = 0.0;
	float row0 = floor(UV.y / (R * 0.5));
	for (int k = 0; k < 3; k++) {
		float row = row0 - float(k);
		float shift = mod(row, 2.0) * 0.5;
		float col = floor(UV.x / (2.0 * R) + shift) + 0.5 - shift;
		vec2 off = UV - vec2(col * 2.0 * R, row * R * 0.5);
		float d = length(off);
		if (d < R) {
			ring = d;
			along = atan(off.x, off.y);
			best = vec2(row, col);
		}
	}
	float n = floor(ring / 0.10);
	float around = along * max(n * 0.10 + 0.05, 0.05) / 0.10;
	vec2 stone = vec2(abs(fract(ring / 0.10) - 0.5), abs(fract(around) - 0.5));
	float joint = smoothstep(0.38, 0.46, max(stone.x, stone.y));
	float tone = hash(vec2(n, floor(around)) + best * 3.0);
	float near = smoothstep(0.09, 0.02, soft);
	vec3 c = vec3(0.060, 0.060, 0.064) * mix(1.0, 0.65 + 0.7 * tone, near) * (1.0 - 0.55 * joint * near);
	c = mix(c, vec3(0.30, 0.29, 0.27) * (0.8 + 0.4 * tone), smoothstep(R - 0.115, R - 0.10, ring)); // the pale ring that closes a fan
	// Snow lies in the joints first, then in drifts.
	float lie = smoothstep(0.54, 0.66, wide * 0.5 + patchy * 0.55 + (fine - 0.5) * 0.18);
	float snow = max(lie, joint * near * 0.75);
	vec2 rim = half_size - abs(UV);
	float left = min(rim.x, rim.y) + ((patchy - 0.5) * 2.4 + (fine - 0.5) * 0.5) * min(1.0, min(half_size.x, half_size.y) * 0.3);
	if (left < 0.25) discard;
	snow = max(snow, smoothstep(0.9, 0.35, left));
	ALBEDO = mix(c, vec3(0.62, 0.64, 0.69) * (0.85 + 0.2 * fine), snow);
	ROUGHNESS = mix(0.38, 0.9, snow);
	SPECULAR = 0.4;
}
