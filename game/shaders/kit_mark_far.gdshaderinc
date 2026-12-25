// Landmarks that stand above the houses. The haze takes them like everything else, only it
// is thinner higher up, so that tall ones look out of it for a while. Where it has closed
// they melt into the sky, or a tower would stand before the skyline as a pale cut-out.

uniform float sight = 420.0; // metres at which the haze of the map has closed
const float CLEAR_AT = 90.0; // the height where a third of it is left; the skyline has the same

vec4 never_cut(vec4 clip) {
	// Depth is reversed: 0 is the far end of the view.
	clip.z = max(clip.z, clip.w * 0.00001 / (1.0 + clip.w * 0.001));
	return clip;
}

// How much brighter a thing this high must shine than the map's haze would leave it.
float through_haze(vec3 at, float high) {
	float h = max(high, 1.0) / CLEAR_AT;
	float closed = smoothstep(0.0, sight, length(at));
	return min((1.02 - closed * (1.0 - exp(-h)) / h) / (1.02 - closed), 4.0);
}

bool melted(vec3 at, vec2 dot_at) {
	float grain = fract(52.9829189 * fract(dot(floor(dot_at), vec2(0.06711056, 0.00583715))));
	return smoothstep(sight * 0.80, sight * 1.15, length(at)) > grain * 0.98 + 0.01;
}
