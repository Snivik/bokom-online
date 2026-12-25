// Fashion pictures without a brand: big flat colours, a face, a gown, blown cloth.
// p runs from 0 to 1 to the right and up; the pictures are 3 wide and 5 high.

float print_hash(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

float oval(vec2 p, vec2 at, vec2 size, float lean) {
	p -= at;
	p = vec2(p.x * cos(lean) + p.y * sin(lean), p.y * cos(lean) - p.x * sin(lean));
	return (length(p / size) - 1.0) * min(size.x, size.y);
}

float fill(float d, float soft) {
	return 1.0 - smoothstep(-soft, soft, d);
}

vec3 fashion(vec2 p, float which, float soft) {
	vec3 pink = vec3(1.0, 0.24, 0.42);
	vec3 red = vec3(0.86, 0.025, 0.05);
	vec3 white = vec3(0.95, 0.86, 0.84);
	vec3 black = vec3(0.035, 0.02, 0.03);
	vec3 skin = vec3(0.90, 0.55, 0.42);
	vec2 q = vec2((p.x - 0.5) * 3.0, p.y * 5.0); // metres
	int kind = int(mod(which, 5.0));
	vec3 c;
	if (kind == 0) { // a face, close
		c = mix(pink, white, smoothstep(0.0, 5.0, q.y + q.x));
		c = mix(c, black, fill(oval(q, vec2(0.12, 2.9), vec2(1.12, 1.45), 0.15), soft));
		c = mix(c, black, fill(max(abs(q.x - 0.62) - 0.52, q.y - 3.0), soft));
		c = mix(c, skin * 0.85, fill(max(abs(q.x + 0.1) - 0.33, abs(q.y - 1.1) - 0.8), soft));
		c = mix(c, skin, fill(oval(q, vec2(-0.12, 2.65), vec2(0.74, 1.05), 0.12), soft));
		c = mix(c, red, fill(oval(q, vec2(-0.24, 2.05), vec2(0.23, 0.085), 0.1), soft));
		c = mix(c, black, fill(oval(q, vec2(-0.45, 2.92), vec2(0.19, 0.05), -0.05), soft));
		c = mix(c, black, fill(oval(q, vec2(0.20, 2.98), vec2(0.19, 0.05), 0.15), soft));
		c = mix(c, red, fill(q.y - 0.75 - q.x * 0.25, soft));
	} else if (kind == 1) { // a gown on red
		c = mix(red * 0.55, red, p.y);
		c = mix(c, pink, fill(oval(q, vec2(0.5, 3.4), vec2(1.15, 1.15), 0.0), soft));
		float wide = 0.17 + 0.95 * pow(clamp((2.9 - q.y) / 2.9, 0.0, 1.0), 1.7);
		float fold = 0.78 + 0.22 * sin((q.x + 0.1) / wide * 9.0);
		c = mix(c, white * fold, fill(max(abs(q.x + 0.1) - wide, q.y - 3.35), soft));
		c = mix(c, skin, fill(max(abs(q.x + 0.1) - 0.30, abs(q.y - 3.50) - 0.16), soft));
		c = mix(c, skin, fill(oval(q, vec2(-0.08, 4.02), vec2(0.17, 0.24), 0.1), soft));
		c = mix(c, black, fill(oval(q, vec2(-0.02, 4.16), vec2(0.23, 0.20), 0.3), soft));
	} else if (kind == 2) { // blown cloth
		float w = q.x + 0.55 * sin(q.y * 0.9 + 0.6) + 0.22 * sin(q.y * 2.3 + q.x * 1.4);
		float s = 0.5 + 0.5 * sin(w * 4.2 + 0.7 * sin(q.y * 1.3));
		c = mix(red, pink, smoothstep(0.2, 0.7, s));
		c = mix(c, white, smoothstep(0.82, 0.99, s));
		c *= 0.62 + 0.38 * smoothstep(0.0, 0.35, s);
	} else if (kind == 3) { // a long coat on white
		c = mix(white, pink, smoothstep(4.0, 0.0, q.y) * 0.75);
		float wide = 0.42 + 0.16 * smoothstep(3.4, 0.6, q.y);
		c = mix(c, black, fill(max(abs(q.x - 0.15) - wide, max(q.y - 3.62, 0.75 - q.y)), soft));
		c = mix(c, red, fill(max(abs(q.x - 0.15 + (3.6 - q.y) * 0.10) - 0.07, max(q.y - 3.6, 1.0 - q.y)), soft));
		c = mix(c, black, fill(max(abs(abs(q.x - 0.15) - 0.20) - 0.09, max(q.y - 0.8, 0.12 - q.y)), soft));
		c = mix(c, skin, fill(oval(q, vec2(0.13, 4.02), vec2(0.19, 0.27), 0.0), soft));
		c = mix(c, red, fill(oval(q, vec2(0.17, 4.22), vec2(0.44, 0.10), 0.12), soft));
	} else { // halves
		float cut = q.x * 0.8 + (q.y - 2.6) * 0.45;
		c = mix(white, pink, fill(cut, soft));
		c = mix(c, red, fill(oval(q, vec2(0.0, 2.7), vec2(0.95, 0.95), 0.0), soft));
		c = mix(c, black, fill(abs(length(q - vec2(0.35, 2.2)) - 0.72) - 0.05, soft));
		c = mix(c, white, fill(max(abs(q.x) - 1.0, abs(q.y - 0.55) - 0.09), soft));
	}
	return c;
}
