shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Panes of a noise screen. COLOR.rgb is the tint, COLOR.a how much it hides.
// UV: metres along, metres above the lower edge of the pane.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 on = vec2(world.x + world.z, world.y);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float cloud = texture(noise, on * 0.31).r;
	float drops = texture(noise, on * vec2(2.3, 0.30)).r;
	float dirt = smoothstep(1.7, 0.0, UV.y + (cloud - 0.5) * 1.6) * (0.45 + 0.7 * drops);
	float frost = smoothstep(0.50, 0.72, cloud * 0.6 + drops * 0.4) * 0.5;
	float snow = smoothstep(0.02, -0.02, UV.y - 0.045 - (cloud - 0.5) * 0.14);
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = mix(mix(mix(tint, tint * 0.6 + 0.12, frost), vec3(0.19, 0.18, 0.16), dirt * 0.5), vec3(0.62, 0.64, 0.68), snow);
	ALPHA = mix(clamp(COLOR.a + 0.25 * edge + 0.25 * dirt + 0.20 * frost, 0.0, 0.94), 0.97, snow);
	ROUGHNESS = mix(0.08 + 0.35 * dirt + 0.3 * frost, 0.9, snow);
	SPECULAR = 0.6;
}
