shader_type spatial;
render_mode cull_disabled;
// Panes of the city bus: clear, for one is to see who waves. Where lettering runs over a door one still sees through it.
#include "city_bus.gdshaderinc"

instance uniform vec4 own_paint : instance_index(0) = vec4(-1.0);
instance uniform vec4 own_state : instance_index(2) = vec4(0.0);
instance uniform vec2 own_range : instance_index(3) = vec2(0.0, 9999.0);
uniform vec4 tone[64];
uniform sampler2D livery : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float leaves = 0.0;
uniform int window_stuff;
varying flat vec4 state;
varying flat int stuff;
varying vec3 shut;
varying vec3 local_normal;

void vertex() {
	state = own_paint.r >= 0.0 ? own_state : INSTANCE_CUSTOM;
	stuff = int(fract(UV.x) * 64.0);
	shut = VERTEX + vec3(0.0, 0.0, leaves * INSTANCE_CUSTOM.x);
	local_normal = NORMAL;
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (away < own_range.x || away >= own_range.y) VERTEX = vec3(0.0);
}

void fragment() {
	bool window = stuff == window_stuff;
	float big = texture(noise, shut.zy * 0.42 + state.z * 7.0 + shut.x * 0.2).r;
	float fine = texture(noise, shut.zy * 2.6 + shut.x * 1.3 + state.z * 3.0).r;
	float frost = smoothstep(0.35, 0.8, state.x) * (0.30 + 0.70 * smoothstep(0.35, 0.65, big * 0.6 + fine * 0.4)) * (window ? 1.0 : 0.5);
	ALBEDO = mix(tone[stuff].rgb, vec3(0.60, 0.64, 0.70), frost);
	ALPHA = mix(window ? 0.10 : 0.14, 1.0, frost * 0.9);
	if (window && FRONT_FACING) {
		vec4 ink = printed(livery, livery_of(state.z), shut, normalize(local_normal));
		ALBEDO = mix(ALBEDO, ink.rgb * 0.8, ink.a);
		ALPHA = max(ALPHA, ink.a * 0.45);
	}
	ROUGHNESS = mix(0.05, 0.85, frost);
	SPECULAR = 0.35;
}
