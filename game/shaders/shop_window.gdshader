shader_type spatial;
// Lit kiosk window with shelves of goods behind it.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = UV + 5.0;
	float shelf = fract(p.y / 0.30);
	vec2 cell = floor(vec2(p.x / 0.085, p.y / 0.30));
	float h = hash(cell);
	float inside = step(abs(fract(p.x / 0.085) - 0.5), 0.40) * step(0.06, shelf) * step(shelf, 0.35 + 0.5 * h);
	vec3 goods = 0.5 + 0.5 * cos(6.283 * (hash(cell + 4.0) + vec3(0.0, 0.33, 0.67)));
	vec3 back = vec3(1.0, 0.84, 0.62) * (0.55 + 0.45 * shelf);
	vec3 seen = mix(back, goods * vec3(0.55, 0.45, 0.34), inside);
	seen *= mix(1.0, 0.25, step(shelf, 0.06));
	float mist = texture(noise, p * 0.8).r;
	ALBEDO = vec3(0.02);
	EMISSION = mix(seen, vec3(1.0, 0.86, 0.68) * 0.7, smoothstep(0.45, 0.8, mist) * 0.6) * 0.85;
	ROUGHNESS = 0.1;
}
