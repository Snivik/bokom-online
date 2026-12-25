shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Pale green panes of a noise screen beside a wet road: thin glass, spray from below, snow along the foot.
// UV: metres along, metres above the lower edge of the pane.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 on = vec2(world.x + world.z, world.y);
	float cloud = texture(noise, on * 0.31).r;
	float drops = texture(noise, on * vec2(2.3, 0.35)).r;
	float dirt = smoothstep(1.3, 0.0, UV.y + (cloud - 0.5) * 1.2) * (0.5 + 0.7 * drops);
	float snow = smoothstep(0.02, -0.02, UV.y - 0.10 - (cloud - 0.5) * 0.35);
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	float rim = smoothstep(1.17, 1.20, abs(UV.x)); // the cut edge glows green
	ALBEDO = mix(mix(mix(vec3(0.34, 0.54, 0.42), vec3(0.25, 0.75, 0.48), rim), vec3(0.20, 0.19, 0.17), dirt), vec3(0.62, 0.64, 0.68), snow);
	ALPHA = mix(clamp(0.30 + 0.32 * edge + 0.35 * dirt + 0.4 * rim, 0.0, 0.9), 0.96, snow);
	ROUGHNESS = mix(0.06 + 0.4 * dirt, 0.9, snow);
	SPECULAR = 0.6;
}
