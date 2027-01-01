shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Puffs of powder snow thrown up by tyres and snowbanks, lit by real lights.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform mat4 cabin_inverse;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 world;
varying vec2 shift;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	size *= step(1.0, -(VIEW_MATRIX * vec4(centre, 1.0)).z); // right at the camera it would cost much and show nothing
	float a = INSTANCE_CUSTOM.x + float(INSTANCE_ID) * 2.4;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * size;
	world = centre + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	shift = fract(vec2(float(INSTANCE_ID) * 0.37, float(INSTANCE_ID) * 0.61));
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
	NORMAL = INV_VIEW_MATRIX[2].xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise, UV * 0.35 + shift).r;
	float body = smoothstep(1.0, 0.1, length(q) + (n - 0.5) * 1.3) * smoothstep(1.0, 0.7, length(q)); // nothing is left at the edge of its square
	// A puff is flat: where it sinks into the road or into a car it fades, or one would see a line there.
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	body *= smoothstep(0.0, 0.55, VERTEX.z - there.z / there.w);
	// Never inside the car, and soft against the camera.
	vec3 local = (cabin_inverse * vec4(world, 1.0)).xyz;
	vec3 past = max(abs(local - vec3(0.0, 0.7, 0.15)) - vec3(0.90, 0.75, 2.0), 0.0);
	float outside = smoothstep(0.0, 0.25, length(past));
	ALBEDO = vec3(0.86, 0.89, 0.95);
	ALPHA = body * COLOR.a * outside * smoothstep(0.3, 1.6, -VERTEX.z);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float through = max(0.0, -dot(LIGHT, VIEW));
	vec3 lit = LIGHT_COLOR * ATTENUATION * (0.20 + 0.45 * pow(through, 4.0));
	DIFFUSE_LIGHT += lit / (1.0 + max(lit.r, max(lit.g, lit.b)) * 0.8); // a headlamp in the middle of a cloud does not burn a hole into the picture
}
