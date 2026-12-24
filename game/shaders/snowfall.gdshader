shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, ambient_light_disabled;
// Falling snow that wraps around the camera and is lit by every real light nearby.
// Flakes stretch along their motion relative to the camera, like a camera shutter.

uniform vec3 camera_at;
uniform vec3 camera_velocity;
uniform mat4 cabin_inverse;
uniform vec3 cabin_min = vec3(-0.86, 0.0, -2.35);
uniform vec3 cabin_max = vec3(0.86, 1.40, 2.3);
uniform vec3 extent = vec3(34.0, 15.0, 34.0);
uniform vec3 wind = vec3(1.1, -1.55, 0.5);
uniform float shutter = 0.016;
uniform float clock = 0.0;
uniform float brightness = 1.0;

varying float fade;

vec3 hash3(float n) {
	return fract(sin(vec3(n, n + 1.7, n + 4.1)) * vec3(43758.5453, 22578.1459, 19642.3490));
}

void vertex() {
	vec3 h = hash3(float(INSTANCE_ID) * 0.731 + 3.0);
	vec3 h2 = hash3(float(INSTANCE_ID) * 1.271 + 9.0);
	vec3 fall = wind * (0.75 + 0.5 * h2.x);
	vec3 sway = vec3(sin(clock * (0.8 + h2.y) + h.x * 40.0), 0.3 * sin(clock * 1.7 + h.z * 30.0), cos(clock * (0.7 + h2.z) + h.y * 40.0)) * 0.35;
	vec3 at = h * extent + fall * clock + sway;
	at = mod(at - camera_at + extent * 0.5, extent) - extent * 0.5 + camera_at;

	vec3 local = (cabin_inverse * vec4(at, 1.0)).xyz;
	bool hidden = all(greaterThan(local, cabin_min)) && all(lessThan(local, cabin_max));
	// Snow may come right up to the sloping windscreen and over the bonnet.
	hidden = hidden && local.z > mix(-1.02, -0.38, (local.y - 0.955) / 0.333);

	vec3 view_at = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec3 smear = (VIEW_MATRIX * vec4((fall - camera_velocity) * shutter, 0.0)).xyz;
	vec3 to_eye = normalize(-view_at);
	vec3 smear_flat = smear - to_eye * dot(smear, to_eye);
	float length_flat = length(smear_flat);
	vec3 axis = length_flat > 1e-5 ? smear_flat / length_flat : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(axis, to_eye));

	float size = mix(0.006, 0.017, h2.y * h2.y);
	// Never thinner than about a pixel: fade instead, so distant flakes do not flicker.
	float pixel = -view_at.z * 0.0013;
	float shown = max(size, pixel);
	fade = pow(size / shown, 1.6) * size / (size + length_flat * 0.33);
	fade *= smoothstep(0.5, 1.4, -view_at.z) * smoothstep(extent.x * 0.5, extent.x * 0.36, length(at.xz - camera_at.xz));
	if (hidden) shown = 0.0;
	VERTEX = view_at + side * VERTEX.x * shown * 2.0 + axis * VERTEX.y * (shown * 2.0 + length_flat);
	NORMAL = to_eye;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float soft = smoothstep(1.0, 0.15, length(q));
	ALBEDO = vec3(1.0);
	ALPHA = soft * fade * brightness;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	// Snow scatters forward: brightest when the lamp is behind the flake.
	float forward = max(0.0, -dot(LIGHT, VIEW));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.22 + 0.9 * pow(forward, 5.0));
}
