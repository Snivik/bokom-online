shader_type spatial;
render_mode cull_disabled;
// Road signs and marker posts: they throw light back where it came from, so they
// blaze in your own headlights and stay dull from anywhere else.

uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 colour : source_color = vec4(1.0);
uniform float glow = 0.0; // for signs with a lamp inside
uniform float beam = 9.0;

void fragment() {
	vec4 print = texture(face, UV) * colour;
	if (print.a < 0.4) discard;
	ALBEDO = print.rgb;
	EMISSION = print.rgb * glow;
	ROUGHNESS = 0.6;
}

void light() {
	float back = pow(max(dot(LIGHT, VIEW), 0.0), 90.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (max(dot(NORMAL, LIGHT), 0.0) * 0.32 + back * beam);
}
