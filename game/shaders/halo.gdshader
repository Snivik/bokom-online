shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Round glow that always faces the camera and fades out up close.

uniform vec3 colour : source_color = vec3(1.0, 0.5, 0.2);
uniform float strength = 0.6;
uniform float blink = 0.0; // flashes a second
uniform vec3 faces = vec3(0.0); // which way a lamp of a car shines, or nothing for one that shines all round. From behind it has no glow
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
global uniform float haze_end; // metres at which the haze has closed; lights get further through it than walls
varying float fade;
varying float below; // metres under the lamp

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float away = -centre.z;
	fade = smoothstep(3.0, 16.0, away) * exp(-away * 0.0045) * (1.0 - smoothstep(haze_end * 0.45, haze_end, away));
	if (blink > 0.0) fade *= smoothstep(-0.2, 0.2, sin(TIME * blink * 6.283 + MODEL_MATRIX[3].x));
	if (faces != vec3(0.0)) fade *= smoothstep(-0.05, 0.45, dot(normalize((MODELVIEW_MATRIX * vec4(faces, 0.0)).xyz), normalize(-centre)));
	below = -VERTEX.y;
	VERTEX = centre + VERTEX * (1.0 + away * 0.006);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float g = exp(-r * r * 5.5) - exp(-5.5);
	float core = exp(-r * r * 90.0);
	if (faces != vec3(0.0) && below > 0.1) { // it hangs low, and would end on the road in a line
		vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
		g *= mix(1.0, smoothstep(0.0, 0.9, VERTEX.z - there.z / there.w), smoothstep(0.1, 0.45, below));
	}
	ALBEDO = colour * (max(g, 0.0) * 0.42 + core * 1.2) * strength * fade;
}
