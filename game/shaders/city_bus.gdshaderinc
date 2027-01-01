// What is printed on the city bus: the bands of game/car/street/bus/livery.png, as tools/car/street/bus/livery.py lays them out.

const float MIDDLE = 0.28; // metres before the middle of the bus: there the lettering has its own middle
const vec2 PICTURE = vec2(12.0, 3.734375); // its size in metres

// Two of three say that they are a cat.
int livery_of(float dice) {
	float one = fract(dice * 5.31);
	return one < 0.67 ? 0 : 1;
}

// `at` is a place on the closed bus, `out` which way the metal looks there.
vec4 printed(sampler2D livery, int which, vec3 at, vec3 out_) {
	bool side = abs(out_.x) > 0.6;
	float across, down;
	bool there;
	if (side) {
		across = 6.0 + (out_.x > 0.0 ? -at.z - MIDDLE : MIDDLE + at.z);
		there = (at.y > 0.205 && at.y < 1.195) || (at.y > 2.745 && at.y < 3.045);
		down = (at.y < 2.0 ? 1.20 - at.y : 4.05 - at.y) + float(which) * 1.31;
	} else {
		bool ahead = out_.z < 0.0;
		across = 1.3 + (ahead ? -at.x : at.x);
		there = abs(at.z) > 5.6 && abs(out_.z) > 0.5 && abs(at.x) < 1.25 && (ahead ? at.y > 0.625 && at.y < 1.015 : at.y > 1.045 && at.y < 1.735);
		down = 2.62 + (ahead ? 1.02 - at.y : 2.14 - at.y);
		across += float(which) * 2.6;
	}
	float along = side ? at.z : at.x;
	vec2 dx = vec2(dFdx(along), dFdx(at.y)) / PICTURE;
	vec2 dy = vec2(dFdy(along), dFdy(at.y)) / PICTURE;
	vec4 ink = textureGrad(livery, vec2(across, down) / PICTURE, dx, dy);
	return there ? ink : vec4(0.0);
}
