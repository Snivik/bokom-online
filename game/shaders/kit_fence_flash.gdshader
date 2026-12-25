shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled, cull_disabled;
// Lamps of a railway crossing: a bright lens that stays on its plate, or the glow round it, which
// faces the camera. As halo.gdshader, but two of them can take turns.

uniform vec3 colour : source_color = vec3(1.0, 0.1, 0.05);
uniform float strength = 1.0;
uniform float blink = 0.0; // flashes a second
uniform float phase = 0.0; // 0 to 1
uniform bool lens = false;
global uniform float haze_end;
varying float fade;

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float away = -centre.z;
	fade = exp(-away * 0.0045) * (1.0 - smoothstep(haze_end * 0.45, haze_end, away));
	if (blink > 0.0) fade *= smoothstep(-0.2, 0.2, sin((TIME * blink + phase) * 6.283));
	vec3 facing = normalize(mat3(MODELVIEW_MATRIX) * vec3(0.0, 0.0, 1.0)); // from behind the plate hides it
	fade *= smoothstep(0.0, 0.25, dot(facing, -normalize(centre)));
	if (lens) {
		VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		fade *= smoothstep(2.0, 12.0, away);
		VERTEX = centre + VERTEX * (1.0 + away * 0.006);
	}
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (lens) {
		ALBEDO = colour * smoothstep(1.0, 0.82, r) * (0.7 + 0.8 * exp(-r * r * 3.0)) * strength * fade;
	} else {
		ALBEDO = colour * (max(exp(-r * r * 5.5) - exp(-5.5), 0.0) * 0.42 + exp(-r * r * 90.0) * 1.2) * strength * fade;
	}
}
