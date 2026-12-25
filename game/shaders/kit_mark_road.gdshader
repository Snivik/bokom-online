shader_type spatial;
// The road on a flyover: the same asphalt as below, wet and salted, with brown slush
// along the edges. UV is metres from the middle and along.
#include "res://shaders/road.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float half_wide = 5.0;
uniform float lanes = 2.0; // 0 for no lines at all
uniform float lane = 3.5;

void fragment() {
	vec2 px = dFdx(UV);
	vec2 py = dFdy(UV);
	float large = texture(noise, UV * 0.018).r;
	float mid = texture(noise, UV * 0.11).r;
	float fine = texture(noise, UV * 0.9).r;
	float along = texture(noise, vec2(UV.x * 0.55, UV.y * 0.012)).r;
	Marks marks = Marks(0.0, vec3(0.80, 0.80, 0.77), 0.0, 0.0, 0.5, 0.0, 0.0);
	float rut = 0.0;
	if (lanes > 0.0) {
		vec2 wide = max(abs(px) + abs(py), vec2(0.004));
		float x = UV.x + lanes * lane * 0.5;
		float number = clamp(floor(x / lane + 0.5), 0.0, lanes);
		bool between = number > 0.5 && number < lanes - 0.5; // 1.5 between lanes, 1.2 along the edges
		marks.paint = covered(x - number * lane, 0.075, wide.x) * (between ? dashed(UV.y, DASHES[2], wide.y) : 1.0);
		marks.tar = covered(x - number * lane - 0.24 + (fine - 0.5) * 0.1, between ? 0.03 : 0.0, wide.x + 0.01) * step(0.45, large);
		rut = exp(-pow((abs(mod(x, lane) - lane * 0.5) - 0.76) * 2.7, 2.0)) * step(0.0, x) * step(x, lanes * lane);
	}
	Road road = road_at(UV, px, py, marks, large, mid, fine, rut, 0.85 + 0.75 * mid, smoothstep(0.36, 0.62, mid * 0.6 + large * 0.5));
	// Slush that no tyre reaches
	float reach = half_wide - abs(UV.x);
	float slush = clamp(smoothstep(0.95, 0.15, reach + (mid - 0.5) * 1.3 + (fine - 0.5) * 0.4) + smoothstep(0.62, 0.8, along) * 0.25 * smoothstep(0.35, 0.7, mid), 0.0, 1.0);
	ALBEDO = mix(road.colour, mix(vec3(0.20, 0.185, 0.17), vec3(0.50, 0.51, 0.54), smoothstep(0.45, 0.05, reach)) * (0.7 + 0.5 * fine), slush);
	ROUGHNESS = mix(road.rough, 0.8, slush);
	SPECULAR = 0.55;
	float step_by = 0.35;
	vec2 slope = vec2(texture(noise, (UV + vec2(step_by, 0.0)) * 0.9).r, texture(noise, (UV + vec2(0.0, step_by)) * 0.9).r) - fine;
	vec2 lean = slope * 0.03 + road.lean * (1.0 - slush);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-lean.x, 0.0, lean.y, 0.0)).xyz);
}
