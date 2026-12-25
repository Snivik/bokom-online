shader_type spatial;
// The big upright screen by the road: pink, red and white pictures that melt into each other.
// Not TIME, see kit_print.gdshader. UV runs from 0 to 1 to the right and up.

#include "res://shaders/kit_village_print.gdshaderinc"

global uniform float now;
uniform float power = 1.9;

void fragment() {
	const float EACH = 9.0; // seconds
	float turn = now / EACH + 0.2;
	float n = floor(turn);
	float melt = smoothstep(0.80, 1.0, turn - n);
	vec2 p = UV;
	p.y += 0.03 * sin(now * 0.35); // the pictures drift a little
	p = (p - 0.5) * (0.92 - 0.05 * sin(now * 0.21)) + 0.5;
	float soft = max(fwidth(UV.y) * 3.0, 0.008);
	vec3 c = fashion(p, mod(n * 2.0 + 1.0, 5.0), soft);
	if (melt > 0.0) c = mix(c, fashion(p, mod(n * 2.0 + 3.0, 5.0), soft), melt);
	// The dots of the panel show from close by.
	vec2 dot_at = fract(UV * vec2(150.0, 250.0)) - 0.5;
	float fine = smoothstep(0.7, 0.15, fwidth(UV.x) * 150.0);
	c *= mix(1.0, 1.55 * smoothstep(0.5, 0.2, length(dot_at)), fine);
	ALBEDO = vec3(0.012);
	EMISSION = c * power;
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
}
