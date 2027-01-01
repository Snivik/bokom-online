shader_type spatial;
render_mode cull_disabled; // no alpha_to_coverage: with it these are drawn after the windows and vanish behind them
// What is stuck on a car: a film with worn edges and the same road dirt as the paint round it (car_skin.gdshader).
// From behind, through a window, it is grey, and what shines from outside comes through a little.

uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float age = 0.6;
uniform float soiled = 1.0;
varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	// It lies less than a millimetre above the paint. From afar that is not enough to tell which one is in front.
	float far = length(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * min(far, 80.0) * 0.00016;
}

void fragment() {
	vec4 here = texture(print, UV);
	vec3 off = abs(local_normal);
	vec2 flat_ = off.x > 0.6 ? local.zy : (off.y > 0.6 ? local.zx : local.xy);
	float wide = texture(noise, flat_ * 0.9 + 0.2).r;
	float close = texture(noise, flat_ * 7.0).r;
	float fine = texture(noise, flat_ * 2.7).r;
	// Stones and a brush have scratched it, and here and there a piece is gone.
	float gone = smoothstep(0.80, 0.84, close * 0.70 + wide * 0.42) * age;
	float scratch = smoothstep(0.76, 0.86, texture(noise, vec2(flat_.x * 0.8 + flat_.y * 3.0, flat_.y * 34.0)).r) * 0.35 * age;
	vec3 base = here.rgb * (0.90 - 0.18 * wide * age) * (1.0 - scratch);
	float grime = smoothstep(0.80, 0.22, local.y + (texture(noise, local.zy * 0.45).r - 0.5) * 0.5) * (0.35 + 0.5 * fine) * soiled;
	base = mix(base, vec3(0.115, 0.108, 0.100), grime * 0.75);
	if (!FRONT_FACING) {
		base = mix(vec3(0.20), base, 0.25) * 0.55;
	}
	ALBEDO = base;
	BACKLIGHT = here.rgb * 0.30;
	ROUGHNESS = mix(0.42, 0.88, grime);
	ALPHA = here.a * (1.0 - gone);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
