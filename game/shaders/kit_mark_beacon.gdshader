shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// A light on a far tower: a glow that never gets smaller than a few pixels.
#include "res://shaders/kit_mark_far.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0, 0.06, 0.03);
uniform float strength = 1.0;
uniform float blink = 0.0; // flashes a second
uniform float haze = 0.0014; // a lamp carries further than what it lights
varying float seen;

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float away = -centre.z;
	seen = smoothstep(4.0, 20.0, away) * exp(-away * haze);
	if (blink > 0.0) seen *= smoothstep(-0.3, 0.3, sin(TIME * blink * 6.283 + MODEL_MATRIX[3].x * 0.7));
	VERTEX = centre + VERTEX * max(1.0, away * 0.0022);
	POSITION = never_cut(PROJECTION_MATRIX * vec4(VERTEX, 1.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = colour * (max(exp(-r * r * 5.5) - exp(-5.5), 0.0) * 0.42 + exp(-r * r * 60.0) * 1.6) * strength * seen;
}
