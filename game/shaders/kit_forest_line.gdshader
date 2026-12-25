shader_type spatial;
render_mode cull_disabled;
// The depth of a wood: whole rows of trees on one picture, for behind the real ones.
// See the tree lines in town/kit/forest_stock.gd. COLOR.r is a number of the strip's own.

uniform sampler2D picture : filter_linear_mipmap, repeat_enable; // light and dark, snow, wood, cover
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float cut = 0.42;
uniform float slice = 0.219; // how much of a picture one tree gets: SLICE / LINE_WIDE

varying vec3 world;

void vertex() {
	if (INSTANCE_CUSTOM.w > 0.5) { // a piece of a line that stands for one tree
		UV = vec2(INSTANCE_CUSTOM.x + UV.x * slice, (INSTANCE_CUSTOM.y + mix(0.004, 0.996, UV.y)) / 3.0);
		COLOR.r = INSTANCE_CUSTOM.z;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 dots = UV * vec2(textureSize(picture, 0));
	float lod = max(0.5 * log2(max(dot(dFdx(dots), dFdx(dots)), dot(dFdy(dots), dFdy(dots)))), 0.0);
	vec4 seen = textureLod(picture, UV, min(lod, 4.0));
	float patchy = texture(noise, world.xz * 0.05 + world.y * 0.07).r;
	vec3 wood = mix(vec3(0.20, 0.13, 0.085), vec3(0.17, 0.16, 0.15), COLOR.r);
	vec3 paint = mix(vec3(0.030, 0.046, 0.028), wood, seen.b) * seen.r * (0.6 + 0.8 * patchy);
	float snow = seen.g * smoothstep(0.30, 0.65, patchy + 0.12);
	ALBEDO = mix(paint, vec3(0.42, 0.44, 0.48), snow * 0.7);
	EMISSION = vec3(0.036, 0.028, 0.026) * snow * 0.22;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	ALPHA = seen.a * (1.0 + lod * 0.25);
	ALPHA_SCISSOR_THRESHOLD = cut;
}
