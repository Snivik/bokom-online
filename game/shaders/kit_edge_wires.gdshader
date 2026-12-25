shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Welded wire fence. A few metres away the wires are thinner than a pixel, so the share
// of the pixel that they cover is worked out instead of drawn, and nothing flickers.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 pitch = vec2(0.05, 0.2);
varying vec3 world;

float laid(float at, float every, float wide) {
	return floor(at / every) * wide + min(mod(at, every), wide);
}

float wires(float at, float every, float wide, float pixel) {
	return clamp((laid(at + pixel * 0.5, every, wide) - laid(at - pixel * 0.5, every, wide)) / pixel, 0.0, 1.0);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pixel = max(fwidth(UV), vec2(0.0004));
	float up = wires(UV.x, pitch.x, 0.0065, pixel.x);
	float across = wires(UV.y, pitch.y, 0.008, pixel.y);
	float clump = smoothstep(0.42, 0.72, texture(noise, world.xz * 1.9 + world.y * 0.7).r);
	float snow = wires(UV.y - 0.006, pitch.y, 0.012 * clump, pixel.y) * clump;
	float metal = 1.0 - (1.0 - up) * (1.0 - across);
	ALPHA = max(metal, snow);
	ALBEDO = mix(pow(COLOR.rgb, vec3(2.2)) * 1.5, vec3(0.62, 0.64, 0.68), snow / max(ALPHA, 0.001));
	ROUGHNESS = 0.5;
}
