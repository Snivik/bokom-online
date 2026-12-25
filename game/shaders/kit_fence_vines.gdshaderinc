// Bare creeper: thin lines that wander up a wall. They are the places where a soft noise
// passes one half, so each keeps its width, however near or far one stands.

// Metres to the middle of the nearest stem of one size.
float stem(sampler2D speckle, vec2 p, float size) {
	const float e = 0.004;
	float n = textureLod(speckle, p, 2.0).r;
	vec2 rise = vec2(textureLod(speckle, p + vec2(e, 0.0), 2.0).r, textureLod(speckle, p + vec2(0.0, e), 2.0).r) - n;
	return abs(n - 0.5) / max(length(rise) / e, 0.4) / size;
}

// The share of a pixel that stems cover: x all of them, y the thick ones, z the snow that sits on them.
vec3 creeper(sampler2D speckle, vec2 at, float pixel, float dense) {
	const vec2 up = vec2(1.0, 0.36);
	float thick = stem(speckle, at * up * 0.21, 0.21);
	float thin = 1e3;
	for (float k = 1.0; k < 5.0; k++) {
		float size = 0.18 + k * 0.19;
		thin = min(thin, stem(speckle, at * up * size + vec2(k * 0.37, k * 0.61), size));
	}
	float soft = max(pixel, 0.002);
	float caught = texture(speckle, at * vec2(1.7, 1.1) + 0.7).r * 0.5 + texture(speckle, at * 5.3).r * 0.5;
	float lies = smoothstep(0.575, 0.66, caught) * 0.017; // how thick the snow is on a stem here
	return vec3(clamp(0.5 - (min(thin - 0.0034 * dense, thick - 0.011)) / soft, 0.0, 1.0),
		clamp(0.5 - (thick - 0.011) / soft, 0.0, 1.0),
		lies > 0.002 ? clamp(0.5 - (min(thin, thick) - lies) / soft, 0.0, 1.0) * min(1.0, lies / soft * 2.0) : 0.0);
}
