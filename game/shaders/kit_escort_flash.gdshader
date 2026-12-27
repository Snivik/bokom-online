shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled, cull_disabled;
// Blue and red flashing lamps of KitEscort, and the glow round each of them in snowy air.
// Both are one mesh: UV2.x is the size of a glow or 0 for the lamp glass itself, UV2.y is
// 0 for blue, 1 for red and 2 for blue that keeps the beat of the red. How bright they are just now is worked out in KitEscort.power(),
// because the light they throw has to keep time with them.

instance uniform vec2 own_flash : instance_index(0) = vec2(0.0); // blue, red
global uniform float haze_end;
uniform vec3 blue = vec3(0.015, 0.10, 1.0);
uniform vec3 red = vec3(1.0, 0.012, 0.02);
varying vec3 shine;
varying float glow;

void vertex() {
	float power = UV2.y < 0.5 ? own_flash.x : own_flash.y;
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	glow = step(0.001, UV2.x);
	shine = (UV2.y > 0.5 && UV2.y < 1.5 ? red : blue) * power;
	if (glow > 0.5) {
		float away = length(at);
		// These carry further through the haze than anything else on the road.
		shine *= exp(-away * 0.0024) * (1.0 - smoothstep(haze_end * 1.05, haze_end * 1.3, away));
		shine *= 0.35 + 0.65 * smoothstep(3.0, 14.0, away);
		shine *= smoothstep(1.0, 5.0, -at.z); // beside your window it would lie over your own cabin like a veil
		at *= 1.0 - min(0.7 / max(away, 1.4), 0.5); // before its own roof
		at.xy += (UV * 2.0 - 1.0) * UV2.x * 0.5 * (1.0 + away * 0.011);
	}
	VERTEX = power > 0.001 ? at : vec3(0.0);
}

void fragment() {
	if (glow > 0.5) {
		float r = length(UV * 2.0 - 1.0);
		float wide = max(exp(-r * r * 5.5) - exp(-5.5), 0.0);
		ALBEDO = shine * (wide * 1.15 + exp(-r * r * 60.0) * 4.5) + vec3(0.25, 0.3, 0.4) * dot(shine, vec3(1.0)) * exp(-r * r * 500.0);
	} else {
		// Rows of bright points behind ribbed glass.
		vec2 cell = abs(fract(UV) - 0.5);
		float point = smoothstep(0.42, 0.10, max(cell.x, cell.y));
		ALBEDO = shine * (2.0 + 9.0 * point) + vec3(0.5) * dot(shine, vec3(1.0)) * point * point;
	}
}
