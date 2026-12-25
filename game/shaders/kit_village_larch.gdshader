shader_type spatial;
// Larch planks, honey-coloured, washed by floodlights. UV is metres along the wall and above
// the ground. COLOR is the paint, its alpha how strongly the floodlights reach a part.
// UV2.x is the height of the roof and UV2.y a number for each box; below 0 the part is an
// upright fin: UV runs over its depth and height, and UV2.y tells how much light comes from behind.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 lamp_tint = vec3(1.0, 0.76, 0.45);
uniform float lamp = 0.84;
const float BOARD = 0.15;
const float LONG = 6.0;
varying vec2 how;
varying vec3 up_view;

float hash(vec2 p) {
	p = fract((p + 3.7) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

void vertex() {
	how = UV2;
	up_view = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float light;
	vec3 tint = lamp_tint;
	if (how.x < -1.5) { // a white pole
		tint = vec3(1.0, 0.90, 0.76);
		light = COLOR.a * lamp;
	} else if (how.x < 0.0) {
		// Light from the rooms runs forward along a fin and fades; the front edge has the street's.
		float tone = hash(COLOR.rg * 97.0);
		float grain = texture(noise, vec2(UV.x * 1.7 + tone, UV.y * 0.04)).r;
		paint *= 0.80 + 0.40 * grain;
		light = COLOR.a * lamp * mix(0.75, 1.0, smoothstep(0.0, 5.0, UV.y)) + how.y * exp(-max(UV.x, 0.0) * 3.2);
	} else {
		float row = UV.y / BOARD;
		float n = floor(row);
		float f = row - n;
		float soft = max(fwidth(row), 0.02);
		float run = UV.x / LONG;
		float part = floor(run);
		float near = 1.0 - smoothstep(0.35, 1.6, soft); // single boards can be told apart

		float one = hash(vec2(n, part * 7.0 + how.y * 31.0));
		float few = hash(vec2(floor(n / 6.0), part * 3.0 + how.y * 17.0));
		float grain = texture(noise, vec2(UV.x * 0.05 + one * 3.0, UV.y * 1.7)).r;
		float fine = texture(noise, vec2(UV.x * 0.35 + one * 5.0, UV.y * 9.0)).r;
		float tone = 1.0 + (one - 0.5) * 0.42 * near + (few - 0.5) * 0.12;
		tone *= 0.84 + 0.32 * grain;
		tone *= mix(1.0, 0.86 + 0.28 * fine, near);
		vec3 wood = paint * tone;
		// Some boards are redder, some more yellow.
		wood *= mix(vec3(1.0), mix(vec3(1.07, 0.92, 0.80), vec3(0.98, 1.06, 1.12), hash(vec2(n + 9.0, part + how.y * 5.0))), near * 0.8);

		// A shadow in every joint; far off only its average is left.
		float joint = 1.0 - smoothstep(0.05, 0.06 + soft, min(f, 1.0 - f));
		wood *= 1.0 - 0.52 * joint * smoothstep(1.3, 0.25, soft) - 0.06 * smoothstep(0.25, 1.3, soft);
		float across = max(fwidth(UV.x), 0.002);
		float to_seam = abs(fract(run + 0.5) - 0.5) * LONG;
		float seam = (1.0 - smoothstep(0.010, 0.012 + across, to_seam)) * min(1.0, 0.045 / across);
		wood *= 1.0 - 0.62 * seam;

		float under_roof = mix(0.60, 1.0, smoothstep(0.0, 1.1, how.x - UV.y));
		float foot = texture(noise, vec2(UV.x * 0.13, 0.4)).r;
		float low = mix(0.55, 1.0, smoothstep(0.0, 1.0, UV.y - foot * 0.25));
		wood *= under_roof * low;
		// Powder clings to the lowest boards.
		float dust = texture(noise, vec2(UV.x * 0.09, UV.y * 0.5 + 0.7)).r;
		wood = mix(wood, vec3(0.42, 0.42, 0.43), smoothstep(0.34, 0.0, UV.y + 0.3 * (dust - 0.5)) * dust * 0.4);
		paint = wood;

		// Pools of the floodlights, four heads to a pole, never quite even.
		float pools = 0.0;
		float cell = floor(UV.x / 7.0);
		for (int k = -1; k <= 1; k++) {
			float c = cell + float(k);
			vec2 middle = vec2((c + 0.3 + 0.4 * hash(vec2(c, how.y * 13.0))) * 7.0, 3.6 + 2.2 * hash(vec2(c + 40.0, how.y * 13.0)));
			vec2 off = (UV - middle) / vec2(4.2, 3.4);
			pools += exp(-dot(off, off)) * (0.75 + 0.5 * hash(vec2(c + 80.0, how.y)));
		}
		light = COLOR.a * lamp * (0.30 + 0.92 * pools);
		NORMAL = normalize(NORMAL + up_view * (f - 0.5) * 0.22 * near);
	}
	ALBEDO = paint;
	EMISSION = paint * tint * light;
	ROUGHNESS = 0.72;
	SPECULAR = 0.28;
}
