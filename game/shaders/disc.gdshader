shader_type spatial;
render_mode cull_disabled;
// The playing side of a compact disc. Its grooves lie in circles, 1.6 thousandths of a millimetre apart, and spread every
// lamp into a rainbow.

const float GROOVE = 1600.0; // nanometres
const vec3 MIDDLE = vec3(0.0, -0.074, 0.0); // of the disc, in the toy

varying vec3 across; // from the middle outwards, as the camera sees it

vec3 colour_of(float wave) { // nanometres
	vec3 far = (vec3(wave) - vec3(610.0, 540.0, 455.0)) / vec3(42.0, 38.0, 30.0);
	return exp(-far * far);
}

void vertex() {
	across = mat3(MODELVIEW_MATRIX) * normalize(VERTEX - MIDDLE + vec3(1e-5, 0.0, 0.0));
}

void fragment() {
	ALBEDO = vec3(0.62, 0.63, 0.66);
	METALLIC = 1.0;
	ROUGHNESS = 0.16;
	SPECULAR = 0.5;
}

void light() {
	vec3 half_way = normalize(LIGHT + VIEW);
	float shine = pow(max(abs(dot(NORMAL, half_way)), 0.0), 5000.0) * 9.0; // the lamp itself, as small as in a mirror
	vec3 out_ = normalize(across);
	float along = abs(dot(cross(NORMAL, out_), LIGHT + VIEW)); // light spreads only outwards and inwards
	float path = abs(dot(out_, LIGHT + VIEW)) * GROOVE;
	vec3 rainbow = vec3(0.0);
	for (int n = 1; n <= 3; n++) {
		rainbow += colour_of(path / float(n)) / float(n);
	}
	SPECULAR_LIGHT += (rainbow * exp(-along * along * 30.0) * 1.6 + shine * ALBEDO) * LIGHT_COLOR * ATTENUATION;
}
