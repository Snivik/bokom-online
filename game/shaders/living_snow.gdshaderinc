// The state of the snow on the roads, as SnowView draws it: loose, packed and ice, each 0 to 1.

uniform sampler2D snow_near : repeat_disable, filter_linear, hint_default_transparent;
uniform sampler2D snow_far : repeat_disable, filter_linear, hint_default_transparent;
uniform vec3 snow_near_at = vec3(0.0); // the middle and the size in metres, size 0: there is no such picture
uniform vec3 snow_far_at = vec3(0.0);

// What lies in yards and car parks, where nobody keeps count: Snow.PLAIN.
const vec3 SNOW_PLAIN = vec3(0.12, 0.70, 0.06);

vec4 snow_once(vec2 at) {
	vec2 q = (at - snow_near_at.xy) / max(snow_near_at.z, 1.0) + 0.5;
	vec2 rim = abs(q - 0.5);
	if (snow_near_at.z > 0.0 && max(rim.x, rim.y) < 0.495) {
		return textureLod(snow_near, q, 0.0);
	}
	if (snow_far_at.z > 0.0) {
		return textureLod(snow_far, (at - snow_far_at.xy) / snow_far_at.z + 0.5, 0.0);
	}
	return vec4(0.0);
}

// The average over what one pixel covers, or far tracks would flicker. `a` is how much of it is road.
vec4 snow_seen(vec2 at, vec2 px, vec2 py) {
	vec2 longer = dot(px, px) > dot(py, py) ? px : py;
	vec4 sum = snow_once(at);
	if (dot(longer, longer) > 0.02) {
		sum += snow_once(at - longer * 0.36) + snow_once(at + longer * 0.36) + snow_once(at + longer * 0.18) + snow_once(at - longer * 0.18);
		sum *= 0.2;
	}
	return vec4(mix(SNOW_PLAIN, sum.rgb / max(sum.a, 0.001), step(0.004, sum.a)), sum.a);
}

// Metres that the snow stands above the asphalt.
float snow_high(vec3 lying) {
	return lying.x * 0.20 + lying.y * 0.04;
}
