shader_type spatial;
// Lit window of a kiosk or a big shop, misted and frosted (frosted.gdshaderinc).

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 pane = vec2(1.42, 1.35); // metres
instance uniform vec3 shop = vec3(0.0); // a number of its own, what it sells, metres from its middle to this pane

#include "res://shaders/frosted.gdshaderinc"

void fragment() {
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 face = normalize(NORMAL);
	vec3 along = normalize(cross(up, face) + vec3(1e-5));
	vec2 look = -vec2(dot(VIEW, along), dot(VIEW, up)) / max(dot(VIEW, face), 0.03);
	vec2 step_size = fwidth(UV);
	float soft = clamp(max(step_size.x, step_size.y) * 0.7, 0.002, 0.6);
	vec2 at = vec2(UV.x + shop.z, UV.y + pane.y * 0.5);
	vec3 haze;
	vec3 seen = behind_frost(at, look, max(pane.y, 1.9), int(mod(shop.y, 5.0)), shop.x, haze);
	vec2 ice = ice_on(at, vec3(pane.x * 0.5 - abs(UV.x), at.y, pane.y - at.y), shop.x);
	seen = mix(seen, haze * 0.75 * (0.45 + 1.1 * ice.y), ice.x * 0.9);
	vec4 paper = paper_on(UV, pane * 0.5, shop.x * 3.0 + floor(shop.z), soft);
	ALBEDO = mix(vec3(0.02) + vec3(0.20, 0.22, 0.25) * ice.x * (0.3 + 1.0 * ice.y), paper.rgb * 0.75, paper.a);
	EMISSION = mix(seen, paper.rgb * haze * 0.45, paper.a);
	ROUGHNESS = mix(0.1, 0.7, max(ice.x, paper.a));
}
