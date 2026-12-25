shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// A loose layer of bare creeper hanging a hand's breadth in front of a wall, snow caught in it.
// COLOR.a: how dense it is there. The share of each pixel that it covers is worked out, so nothing flickers.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 way;

#include "res://shaders/kit_fence_vines.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), way));
	vec2 p = vec2(dot(world.xz, t.xz), world.y + (world.x * t.z - world.z * t.x) * 0.8);
	float pixel = max(fwidth(p.x), fwidth(p.y));
	// Whole curtains of it in some places, a few stems in others.
	float bush = smoothstep(0.62 - 0.34 * COLOR.a, 0.74 - 0.30 * COLOR.a, texture(noise, p * vec2(0.21, 0.13) + 0.1).r);
	vec3 stems = creeper(noise, p + UV2.x, pixel, 0.7 + 0.8 * bush);
	float lumps = texture(noise, p * 3.1).r;
	float there = smoothstep(0.02, 0.30, COLOR.a);
	float bark_share = max(stems.y, stems.x * mix(0.25, 1.0, bush)) * there;
	float snow = stems.z * bush * there * 0.95;
	ALPHA = max(bark_share, snow);
	vec3 bark = mix(vec3(0.050, 0.034, 0.024), vec3(0.090, 0.066, 0.048), stems.y) * (0.6 + 0.8 * lumps);
	ALBEDO = mix(bark, vec3(0.60, 0.62, 0.66) * (0.70 + 0.5 * lumps), snow / max(ALPHA, 0.001));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
