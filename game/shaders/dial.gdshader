shader_type spatial;
// The printed face of an old speedometer, its odometer and its needles. Two small bulbs hang before the
// upper edge and light it from there, so it is bright at the top and fades towards the foot.

uniform sampler2D prints : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tone : source_color = vec4(1.0); // for what has no picture: the needles
uniform float printed = 1.0;
uniform float wide = 1.0; // a needle this much wider than it was built
uniform vec3 bulb : source_color = vec3(1.0, 0.60, 0.27);
uniform float lit = 1.0;
uniform vec3 left_at = vec3(-0.391, 0.946, -0.850); // the bulbs, in the car
uniform vec3 right_at = vec3(-0.211, 0.946, -0.850);
uniform mat4 in_car; // from this part to the car

varying vec3 at;

void vertex() {
	VERTEX.x *= wide;
	at = (in_car * vec4(VERTEX, 1.0)).xyz;
}

float reaches(vec3 from) {
	vec3 d = (at - from) / 0.045;
	return 1.0 / (1.0 + dot(d, d));
}

void fragment() {
	vec3 ink = mix(tone.rgb, texture(prints, UV).rgb, printed);
	ALBEDO = ink;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	EMISSION = ink * bulb * lit * (reaches(left_at) + reaches(right_at) + 0.05);
}
