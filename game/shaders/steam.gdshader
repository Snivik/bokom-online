shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Steam over a hot cup. It has no light of its own: only a lamp outside shows it.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;

void vertex() { // turned to the camera, but always upright
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	mat4 stands = mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(right, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * stands;
}

void fragment() {
	float up = 1.0 - UV.y;
	float bend = (texture(noise, vec2(clock * 0.021, up * 0.30 - clock * 0.10)).r - 0.5) * up;
	float x = (UV.x - 0.5 + bend * 0.7) * 2.0;
	float wide = mix(0.30, 0.95, up);
	float wisps = texture(noise, vec2(x * 0.16 + 0.3, up * 0.24 - clock * 0.13)).r * 0.6 + texture(noise, vec2(x * 0.42, up * 0.6 - clock * 0.21)).r * 0.4;
	ALBEDO = vec3(0.92);
	ALPHA = smoothstep(wide, wide * 0.2, abs(x)) * smoothstep(0.42, 0.75, wisps) * smoothstep(0.0, 0.12, up) * smoothstep(1.0, 0.35, up) * 0.34;
}

void light() { // drops scatter it to all sides
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.22;
}
