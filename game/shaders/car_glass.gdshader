shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Car windows from outside: dark, shiny, and frosted or snowed over when parked.

uniform float snowed = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float n = texture(noise, local.zy * 0.55 + local.x * 0.3).r;
	float fine = texture(noise, local.zy * 3.0 + local.x * 1.7).r;
	float frost = smoothstep(0.78 - 0.42 * snowed, 1.0 - 0.36 * snowed, n * 0.75 + fine * 0.35);
	frost *= mix(0.22, 1.0, smoothstep(0.15, 0.7, snowed)); // on a car that is driven it is only a breath of white
	ALBEDO = mix(vec3(0.006, 0.007, 0.008), vec3(0.62, 0.66, 0.72), frost);
	ALPHA = mix(0.62, 1.0, max(frost, snowed * 0.75));
	ROUGHNESS = mix(0.05, 0.85, frost);
	SPECULAR = 0.65;
}
