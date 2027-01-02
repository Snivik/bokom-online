shader_type spatial;
// Passengers of the city bus. Every part of the body is a stuff of its own (game/car/street/bus/folk.json), so heads turn and arms bend here
// and a whole bus is two draws. BusFolk says how each one sits:
// INSTANCE_CUSTOM: head to the left, head up (radians); right arm, its swing. COLOR: left arm, its swing; who it is + how much it kneels (0 to 0.9); mood.
// An arm: 0 in the lap, 1 palm on the glass, 2 up high, 3 on the steering wheel. Mood: -1 over a phone, 0 calm, 1 laughs.

uniform vec4 dye[32]; // colour, roughness
uniform vec4 limb[32]; // x: part of the body, y: whose colour it takes
uniform vec3 shoulder; // right one: to the side, up, ahead
uniform float elbow; // height of both in metres
uniform float neck;
uniform float indoors = 0.42;
uniform float grown = 0.0;
const vec3 COATS[8] = vec3[8](vec3(0.62, 0.035, 0.030), vec3(0.02, 0.19, 0.55), vec3(0.72, 0.36, 0.02), vec3(0.04, 0.33, 0.13), vec3(0.42, 0.06, 0.36), vec3(0.03, 0.34, 0.40), vec3(0.72, 0.16, 0.24), vec3(0.50, 0.50, 0.46));
const vec3 CAPS[8] = vec3[8](vec3(0.05, 0.25, 0.65), vec3(0.75, 0.42, 0.03), vec3(0.65, 0.05, 0.05), vec3(0.70, 0.70, 0.66), vec3(0.06, 0.38, 0.20), vec3(0.60, 0.12, 0.34), vec3(0.80, 0.30, 0.04), vec3(0.20, 0.10, 0.45));
const vec3 DARK[6] = vec3[6](vec3(0.045, 0.060, 0.110), vec3(0.170, 0.040, 0.038), vec3(0.120, 0.120, 0.095), vec3(0.055, 0.055, 0.060), vec3(0.190, 0.130, 0.080), vec3(0.090, 0.140, 0.120));
const vec3 SKIN[4] = vec3[4](vec3(0.66, 0.41, 0.30), vec3(0.72, 0.47, 0.35), vec3(0.58, 0.34, 0.22), vec3(0.36, 0.20, 0.12));
const vec3 HAIR[4] = vec3[4](vec3(0.045, 0.024, 0.014), vec3(0.26, 0.15, 0.06), vec3(0.45, 0.30, 0.12), vec3(0.24, 0.07, 0.02));
varying flat vec3 colour;
varying flat float rough;
varying flat float shine;
varying flat float glow;
varying float high;

vec3 spin_x(vec3 p, float a) { return vec3(p.x, p.y * cos(a) - p.z * sin(a), p.y * sin(a) + p.z * cos(a)); }
vec3 spin_y(vec3 p, float a) { return vec3(p.x * cos(a) + p.z * sin(a), p.y, p.z * cos(a) - p.x * sin(a)); }
vec3 spin_z(vec3 p, float a) { return vec3(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a), p.z); }

void vertex() {
	int stuff = int(fract(UV.x) * 64.0);
	int part = int(limb[stuff].x + 0.5);
	int whose = int(limb[stuff].y + 0.5);
	float who = floor(COLOR.b);
	float kneels = fract(COLOR.b) / 0.9;
	float mood = COLOR.a;
	float dice = fract(who * 0.6180340 + 0.13);
	high = VERTEX.y;
	bool gone = false;
	if (part == 1 || part >= 6) { // head, with all that is on it
		vec3 at = vec3(0.0, neck, 0.0);
		VERTEX = spin_y(spin_x(VERTEX - at, INSTANCE_CUSTOM.y), INSTANCE_CUSTOM.x) + at;
		NORMAL = spin_y(spin_x(NORMAL, INSTANCE_CUSTOM.y), INSTANCE_CUSTOM.x);
		if (part == 6) gone = mood > 0.5;
		if (part == 7) gone = mood <= 0.5;
		if (part == 8) gone = grown > 0.5 || fract(dice * 7.0) < 0.35;
		if (part == 9) gone = grown > 0.5 || fract(dice * 11.0) < 0.55;
	} else if (part == 2 || part == 3) {
		float side = part == 2 ? 1.0 : -1.0;
		float lift = part == 2 ? INSTANCE_CUSTOM.z : COLOR.r;
		float swing = part == 2 ? INSTANCE_CUSTOM.w : COLOR.g;
		// Forward at the shoulder, out to the side, bent at the elbow.
		vec3 lap = mood < -0.5 ? vec3(0.50, -0.20, 1.35) : vec3(0.42, -0.10, 1.05);
		vec3 pose = mix(lap, vec3(0.50, 0.10, 1.90), clamp(lift, 0.0, 1.0));
		pose = mix(pose, vec3(2.45, -0.52, 0.35), clamp(lift - 1.0, 0.0, 1.0));
		pose = mix(pose, vec3(1.15, -0.06, 0.45), clamp(lift - 2.0, 0.0, 1.0));
		vec3 at = vec3(shoulder.x * side, shoulder.y, -shoulder.z);
		vec3 joint = vec3(at.x, elbow, at.z);
		float bends = smoothstep(elbow + 0.025, elbow - 0.025, VERTEX.y);
		VERTEX = spin_z(spin_x(VERTEX - joint, pose.z * bends), swing * bends) + joint - at;
		NORMAL = spin_z(spin_x(NORMAL, pose.z * bends), swing * bends);
		VERTEX = spin_z(spin_x(VERTEX, pose.x), pose.y * side) + at;
		NORMAL = spin_z(spin_x(NORMAL, pose.x), pose.y * side);
	} else if (part == 4) { // legs go under whoever turns to the window
		VERTEX.z *= 1.0 - 0.72 * kneels;
		VERTEX.y *= VERTEX.y < 0.0 ? 1.0 - 0.9 * kneels : 1.0;
	} else if (part == 5) gone = mood > -0.5;
	if (gone) VERTEX = vec3(0.0, 0.1, 0.0);

	colour = dye[stuff].rgb;
	rough = dye[stuff].a;
	int pick = int(dice * 7.999);
	if (whose == 1) colour *= grown > 0.5 ? DARK[pick % 6] : COATS[pick];
	else if (whose == 2) colour *= grown > 0.5 ? DARK[(pick * 5 + 2) % 6] * 1.6 : CAPS[int(fract(dice * 5.7) * 7.999)];
	else if (whose == 3) colour *= SKIN[int(fract(dice * 13.3) * 3.4)];
	else if (whose == 4) colour *= grown > 0.5 && fract(dice * 9.0) > 0.5 ? vec3(0.42, 0.42, 0.43) : HAIR[int(fract(dice * 3.9) * 3.999)];
	else if (whose == 5) colour *= CAPS[int(fract(dice * 8.3) * 7.999)] * (grown > 0.5 ? 0.6 : 1.0);
	shine = part == 5 && colour.b > 0.9 ? 1.6 : 0.0;
	glow = mood < -0.5 && part != 4 ? 1.0 : 0.0;
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	// Lit from the ceiling, and a little from everywhere: faces and mittens must read at once from a car that races past.
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float falls = 0.72 + 0.38 * dot(NORMAL, up);
	EMISSION = colour * vec3(1.0, 0.95, 0.86) * indoors * falls * 1.5 + colour * shine + colour * vec3(0.25, 0.40, 0.75) * glow * indoors * 0.5 * max(NORMAL.z, 0.0);
}
