shader_type spatial;
// Whoever drives another car, see Figure. The dials shine on them from below, worked out here and not by a lamp for every car.

uniform float rough = 0.6;
uniform vec3 dials = vec3(-0.30, 0.86, -0.62); // where they are in the car
uniform vec3 glow : source_color = vec3(1.0, 0.62, 0.30);
uniform float glows = 0.10;
instance uniform vec3 own_dye = vec3(1.0);
instance uniform vec3 own_hat = vec3(1.0);
instance uniform float own_look = 0.0; // how far the head is turned to the left, radians
uniform vec3 neck = vec3(-0.330, 1.03, 0.026); // it turns about this, and more and more from here up
uniform bool told = false; // the model says itself what turns, in the fourth part of its colours
uniform float dyed = 0.0; // 1 cloth, 2 wool

varying vec3 place;
varying vec3 away;

void vertex() {
	vec2 off = VERTEX.xz - neck.xz;
	float turn = own_look * (told ? COLOR.a : smoothstep(neck.y - 0.02, neck.y + 0.08, VERTEX.y) * step(length(off), 0.24)); // hands and shoulders stay
	mat2 turned = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn)));
	VERTEX.xz = neck.xz + turned * off;
	NORMAL.xz = turned * NORMAL.xz;
	place = VERTEX;
	away = NORMAL;
}

void fragment() {
	ALBEDO = COLOR.rgb * (dyed > 1.5 ? own_hat : dyed > 0.5 ? own_dye : vec3(1.0));
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	vec3 to = dials - place;
	float far = length(to);
	float lit = clamp(dot(normalize(away), to / far) * 0.85 + 0.15, 0.0, 1.0) / (0.10 + far * far * 1.6);
	EMISSION = ALBEDO * glow * glows * lit;
}
