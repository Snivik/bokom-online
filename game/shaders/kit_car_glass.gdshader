shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix;
// Second skin of a hollow vehicle: only its window panes, dark and shiny, fogged
// from the inside and dirty from the outside.

uniform sampler2D finish : filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 inside : source_color = vec3(1.0, 0.86, 0.64);
uniform vec2 pane = vec2(0.98, 2.55); // bottom and top of the side windows
varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	if (texture(finish, UV).g < 0.93 || UV2.x > 0.0) discard;
	float big = texture(noise, local.zy * 0.33 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 1.9 + local.x).r;
	float height = (local.y - pane.x) / (pane.y - pane.x);
	float sides = smoothstep(0.5, 0.9, abs(local_normal.x));
	float mist = sides * smoothstep(0.75, -0.25, height + (big - 0.5) * 0.9) * (0.5 + 0.5 * fine);
	float dirt = smoothstep(0.55, 0.0, height) * (0.2 + 0.4 * big);
	ALBEDO = mix(vec3(0.010, 0.012, 0.014), vec3(0.10, 0.095, 0.09), dirt);
	EMISSION = inside * mist * 0.55;
	ALPHA = clamp(0.26 + mist * 0.42 + dirt * 0.3, 0.0, 0.92);
	ROUGHNESS = 0.05 + 0.4 * dirt;
	SPECULAR = 0.7;
}
