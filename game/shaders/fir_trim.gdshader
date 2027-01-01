shader_type spatial;
render_mode cull_disabled;
// What lies and hangs on a load of fir twigs: glass balls, berries, satin ribbons, rope and hooks, and lumps of snow.
// COLOR is its paint, and alpha how it shines: 0 cloth, rope and wood, 0.25 satin, 0.5 a berry, 0.7 steel, 1 a glass ball. For snow red is the number of its lump.
#include "fir_load.gdshaderinc"

uniform bool is_snow = false;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	if (is_snow) { // a lump that has slid off is gone below the twigs
		float gone = smoothstep(own_kept - 0.03, own_kept + 0.03, COLOR.r * 0.94 + 0.03);
		VERTEX.y -= gone * 0.09;
	}
	VERTEX = swung(VERTEX, UV2);
}

void fragment() {
	float fine = texture(noise, local.xz * 6.0 + local.y * vec2(4.0, 3.0)).r;
	if (is_snow) {
		vec2 spot = local.xz * 3.1;
		vec2 e = vec2(0.02, 0.0);
		float h = texture(noise, spot).r;
		vec3 lean = vec3(h - texture(noise, spot + e.xy).r, 0.0, h - texture(noise, spot + e.yx).r);
		// Its edge is thin and has holes where needles come through.
		ALPHA = clamp(COLOR.g * 2.6 + (texture(noise, local.xz * 9.0).r - 0.5) * 0.9 + 0.38, 0.0, 1.0);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(lean * 2.2, 0.0)).xyz);
		ALBEDO = vec3(0.70, 0.73, 0.79) * (0.88 + 0.24 * fine);
		ALBEDO *= mix(0.62, 1.0, smoothstep(0.05, 0.75, COLOR.g)); // thin at its edge: the dark twigs show through
		ROUGHNESS = 0.92;
		SPECULAR = 0.25;
	} else {
		float shine = COLOR.a;
		vec3 paint = COLOR.rgb;
		float on_top = smoothstep(0.55, 0.9, normalize(local_normal).y + (fine - 0.5) * 0.7);
		if (shine > 0.1 && shine < 0.2) { // the dark inside of the heap
			ROUGHNESS = 1.0;
			SPECULAR = 0.0;
			on_top = 0.0;
		} else if (shine < 0.1) { // two strands, twisted
			float strand = sin(UV.y * 420.0 + UV.x * 12.566);
			paint *= 0.72 + 0.28 * strand;
			ROUGHNESS = 0.95;
			SPECULAR = 0.2;
		} else if (shine < 0.4) {
			ROUGHNESS = 0.38 + 0.1 * sin(UV.x * 90.0);
			ANISOTROPY = 0.5;
			BACKLIGHT = paint * 0.4;
			on_top = 0.0;
		} else if (shine < 0.6) {
			ROUGHNESS = 0.28;
			on_top *= 0.5;
		} else if (shine < 0.9) {
			METALLIC = 0.6;
			ROUGHNESS = 0.42;
			on_top = 0.0;
		} else { // silvered inside, lacquered outside
			METALLIC = 0.35; // more, and it is black at night: there is little to mirror
			ROUGHNESS = 0.22 + 0.10 * fine;
			CLEARCOAT = 0.6;
			CLEARCOAT_ROUGHNESS = 0.06;
			on_top *= 0.55;
		}
		ALBEDO = mix(paint, vec3(0.68, 0.72, 0.78), on_top);
		ROUGHNESS = mix(ROUGHNESS, 0.9, on_top);
		METALLIC *= 1.0 - on_top;
	}
}
