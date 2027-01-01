shader_type spatial;
render_mode cull_disabled;
// Fir twigs on a roof: sheets with a picture of real needles (tools/car/models/2101/fir_twigs.py), lit as the heap they lie in.
// COLOR: red how much light gets there, green which shade of green, blue how readily snow stays.
#include "fir_load.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 out_way;

void vertex() {
	local = VERTEX;
	VERTEX = swung(VERTEX, UV2);
	out_way = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec4 seen = texture(picture, UV, -1.2);
	vec2 dots = UV * vec2(textureSize(picture, 0));
	float lod = max(0.5 * log2(max(dot(dFdx(dots), dFdx(dots)), dot(dFdy(dots), dFdy(dots)))), 0.0);
	vec3 way = texture(bumps, UV).rgb * 2.0 - 1.0;
	float light = COLOR.r;
	vec3 paint = seen.rgb * mix(vec3(0.60, 0.72, 0.66), vec3(1.05, 0.90, 0.48), COLOR.g);
	// Powder that stayed on top of the needles. Its pattern is laid along the twig: one from above would run down the steep ones in stripes.
	float wide = texture(noise, UV * 2.3 + COLOR.g * 7.0).r;
	float fine = texture(noise, UV * 13.0 + COLOR.g * 3.0).r;
	float up = normalize(out_way).y;
	float snow = smoothstep(0.50, 0.78, wide * 0.45 + fine * 0.35 + (way.z - 0.6) * 0.5 + COLOR.b * 0.42 + up * 0.10 - 0.16) * smoothstep(0.02, 0.35, COLOR.b) * (0.35 + 0.65 * own_kept);
	ALBEDO = mix(paint, vec3(0.66, 0.70, 0.77), snow * 0.9) * (0.06 + 0.94 * light * light);
	// The sheet leans every needle its own way.
	vec3 lean = TANGENT * way.x + BINORMAL * way.y;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(out_way), 0.0)).xyz + lean * 0.9 * smoothstep(4.0, 0.0, lod));
	ROUGHNESS = mix(0.58, 0.9, snow);
	SPECULAR = mix(0.30, 0.25, snow) * light;
	BACKLIGHT = paint * 0.25 * light;
	AO = light;
	AO_LIGHT_AFFECT = 0.4;
	ALPHA = seen.a * (1.0 + lod * 0.06); // hardly more: closed up, a twig gets lobes like a leaf
	ALPHA_SCISSOR_THRESHOLD = 0.52;
}
