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
	vec4 seen = texture(picture, UV);
	vec2 dots = UV * vec2(textureSize(picture, 0));
	float lod = max(0.5 * log2(max(dot(dFdx(dots), dFdx(dots)), dot(dFdy(dots), dFdy(dots)))), 0.0);
	vec3 way = texture(bumps, UV).rgb * 2.0 - 1.0;
	float light = COLOR.r;
	vec3 paint = seen.rgb * mix(vec3(0.80, 0.92, 1.05), vec3(1.25, 1.12, 0.78), COLOR.g);
	float wide = texture(noise, local.xz * 1.7 + local.y).r;
	float fine = texture(noise, local.xz * 9.0 + local.y * vec2(5.0, 7.0)).r;
	// Powder that stayed on top of the needles.
	float up = normalize(out_way).y;
	float snow = smoothstep(0.76, 1.10, wide * 0.70 + fine * 0.55 + (way.z - 0.6) * 0.75 + 0.14 + up * 0.20 - 0.33) * COLOR.b * (0.35 + 0.65 * own_kept);
	ALBEDO = mix(paint * 1.5, vec3(0.66, 0.70, 0.77), snow * 0.9) * (0.12 + 0.88 * light);
	// The sheet leans every needle its own way.
	vec3 lean = TANGENT * way.x + BINORMAL * way.y;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(out_way), 0.0)).xyz + lean * 0.9 * smoothstep(4.0, 0.0, lod));
	ROUGHNESS = mix(0.58, 0.9, snow);
	SPECULAR = mix(0.40, 0.25, snow) * light;
	BACKLIGHT = paint * 0.5 * light;
	AO = light;
	AO_LIGHT_AFFECT = 0.4;
	ALPHA = seen.a * (1.0 + lod * 0.22);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
