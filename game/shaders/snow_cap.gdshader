shader_type spatial;
render_mode cull_back;
// A night's snowfall on a parked car: the same shape drawn once more, with
// everything that faces up raised by the depth of the snow.

uniform float depth = 0.11;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying float thick;
varying vec3 world;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	float lying = textureLod(noise, at.xz * 0.35, 0.0).r;
	thick = smoothstep(0.42, 0.90, up) * step(0.55, VERTEX.y);
	VERTEX.y += thick * depth * (0.65 + 0.7 * lying);
	world = at + vec3(0.0, thick * depth, 0.0);
}

void fragment() {
	// Height is mixed in, or the pattern would run down the sides in stripes.
	vec2 spot = world.xz + world.y * vec2(1.31, -1.73);
	float fine = texture(noise, spot * 2.3).r;
	if (thick < 0.10 + 0.16 * fine) discard;
	vec2 e = vec2(0.02, 0.0);
	float h = texture(noise, spot * 0.9).r;
	vec3 lean = normalize(vec3(h - texture(noise, (spot + e.xy) * 0.9).r, 0.12, h - texture(noise, (spot + e.yx) * 0.9).r));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(lean - vec3(0.0, 1.0, 0.0), 0.0)).xyz * 0.22);
	ALBEDO = vec3(0.70, 0.73, 0.79) * (0.88 + 0.24 * fine);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
