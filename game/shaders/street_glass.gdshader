shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Windows and lamp glasses of the street cars, see street_car.gdshader. Frosted over on one that has stood.

instance uniform vec4 own_paint : instance_index(0) = vec4(-1.0);
instance uniform vec4 own_state : instance_index(2) = vec4(0.0);
instance uniform vec2 own_range : instance_index(3) = vec2(0.0, 9999.0);
uniform vec4 tone[64];
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat vec4 state;
varying flat int stuff;
varying vec3 local;

void vertex() {
	state = own_paint.r >= 0.0 ? own_state : INSTANCE_CUSTOM;
	stuff = int(fract(UV.x) * 64.0);
	local = VERTEX;
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (away < own_range.x || away >= own_range.y) VERTEX = vec3(0.0);
}

void fragment() {
	bool smoked = stuff == 57; // see tools/car/street/escort.py
	bool window = stuff == 9 || smoked;
	float big = texture(noise, local.zy * 0.42 + state.z * 7.0 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 2.6 + local.x * 1.3 + state.z * 3.0).r;
	float frost = smoothstep(0.25, 0.7, state.x) * (0.30 + 0.70 * smoothstep(0.35, 0.65, big * 0.6 + fine * 0.4)) * (window ? 1.0 : 0.5);
	ALBEDO = mix(tone[stuff].rgb, vec3(0.60, 0.64, 0.70), frost);
	ALPHA = mix(smoked ? 0.95 : window ? 0.66 : stuff == 11 ? 0.40 : 0.14, 1.0, frost * 0.9);
	ROUGHNESS = mix(0.05, 0.85, frost);
	SPECULAR = 0.6;
}
