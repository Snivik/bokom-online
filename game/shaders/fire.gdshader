shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, skip_vertex_transform, fog_disabled;
// Flames above a barrel: tongues that run up a card which always turns to the camera and stands upright.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float strength = 1.5;
varying float seed;

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = normalize((INV_VIEW_MATRIX[3].xyz - foot) * vec3(1.0, 0.0, 1.0));
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	VERTEX = (VIEW_MATRIX * vec4(foot + across * VERTEX.x + vec3(0.0, VERTEX.y, 0.0) + to * 0.1, 1.0)).xyz;
	seed = fract(foot.x * 0.37 + foot.z * 0.71);
}

void fragment() {
	vec2 at = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); // y: 0 at the rim of the barrel, 1 at the top
	float t = TIME + seed * 40.0;
	float slow = texture(noise, vec2(at.x * 0.16 + seed, at.y * 0.22 - t * 0.34)).r;
	float fast = texture(noise, vec2(at.x * 0.45 - seed, at.y * 0.40 - t * 0.92)).r;
	float wind = (texture(noise, vec2(seed, t * 0.07)).r - 0.5) * 0.9 * at.y;
	float body = 1.0 - smoothstep(0.10, 0.95, abs(at.x - wind) / mix(0.82, 0.16, pow(at.y, 0.8)));
	float heat = body * (1.25 - at.y * 1.15) + (slow - 0.5) * 1.5 * smoothstep(0.0, 0.3, at.y) + (fast - 0.5) * 0.9;
	heat = clamp(heat * body, 0.0, 1.0) * smoothstep(0.0, 0.05, at.y);
	ALBEDO = mix(mix(vec3(0.9, 0.10, 0.01), vec3(1.0, 0.42, 0.05), smoothstep(0.1, 0.5, heat)), vec3(1.0, 0.80, 0.38), smoothstep(0.5, 1.0, heat)) * smoothstep(0.04, 0.5, heat) * strength;
}
