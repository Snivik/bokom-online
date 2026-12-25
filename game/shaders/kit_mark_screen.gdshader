shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Panes of a noise screen: pale green glass, dirty at the foot, with snow in the
// corners. UV is metres along and height above the foot.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float pane = 2.0;
uniform float tall = 1.5;
uniform float shine = 0.045; // the city's glow caught in the glass

void fragment() {
	float grime = texture(noise, UV * vec2(0.21, 0.35)).r;
	float drip = texture(noise, vec2(UV.x * 0.9, UV.y * 0.05)).r;
	float dirt = smoothstep(0.55, 0.0, UV.y + (grime - 0.5) * 0.5) * 0.55 + smoothstep(0.5, 0.8, drip) * 0.18;
	vec2 q = vec2(min(fract(UV.x / pane), 1.0 - fract(UV.x / pane)) * pane, min(UV.y, tall - UV.y));
	float edge = 1.0 - smoothstep(0.03, 0.05 + fwidth(UV.x), min(q.x, q.y));
	float snow = smoothstep(0.10, 0.02, UV.y + q.x * 0.10 + (grime - 0.5) * 0.12);
	vec3 glass = vec3(0.16, 0.34, 0.27);
	ALBEDO = mix(mix(glass, vec3(0.23, 0.22, 0.20), dirt), mix(vec3(0.10, 0.13, 0.12), vec3(0.55, 0.57, 0.62), snow), max(edge, snow));
	EMISSION = glass * shine * (1.0 - dirt);
	ROUGHNESS = mix(0.08, 0.7, max(dirt, snow));
	SPECULAR = 0.6;
	ALPHA = max(0.42 + 0.4 * dirt, max(edge * 0.85, snow));
}
