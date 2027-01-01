shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The light that the bulbs of garland.gdshader throw on the dashboard: a soft spot around each. UV runs from -1 to 1 across it, and
// alpha of COLOR says how much gets there.

uniform float power = 1.0;
uniform float glow = 0.24;
global uniform float now;

void fragment() {
	float away = length(UV);
	float breath = 0.80 + 0.20 * sin(now * 0.9 + UV2.y * 6.283); // as in garland.gdshader
	ALBEDO = COLOR.rgb * COLOR.a * pow(max(1.0 - away, 0.0), 2.0) * breath * power * glow;
}
