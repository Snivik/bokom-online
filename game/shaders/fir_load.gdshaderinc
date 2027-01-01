// How a load on a roof swings, for all that it is made of. UV2 says how far each corner goes, in metres, and when.
// The numbers of the car come from RoofLoad (car/roof_load.gd).

instance uniform vec3 own_swing : instance_index(0) = vec3(0.0); // thrown to the right and to the back, about -1 to 1, and how much it shivers
instance uniform float own_kept : instance_index(1) = 1.0; // how much of its snow still lies on it
global uniform float now;

vec3 swung(vec3 at, vec2 swing) {
	float beat = swing.y * 6.283;
	vec3 shiver = vec3(sin(now * 21.0 + beat * 3.0) + 0.6 * sin(now * 33.0 + beat * 7.0), sin(now * 27.0 + beat * 5.0) * 0.8, sin(now * 18.0 + beat * 2.0) + 0.5 * sin(now * 37.0 + beat));
	float own = 0.8 + 0.4 * sin(beat * 11.0);
	vec3 away = vec3(own_swing.x, -0.35 * length(own_swing.xy), own_swing.y) * own + shiver * own_swing.z * 0.35;
	return at + away * swing.x;
}
