shader_type spatial;
// A string of small lights on a dashboard: wire, sockets, strips of tape, and bulbs that glow, each in its own colour.
// COLOR is the paint, and alpha 1 is a bulb. UV2 says how far a bulb jumps, in metres, and a number of its own for when.

uniform float power = 1.0; // of the car, see Electrics
uniform float shiver = 0.0; // how much the road shakes it, 0 to 1
uniform float glow = 3.2;
global uniform float now;

void vertex() {
	float beat = UV2.y * 6.283;
	VERTEX.y += UV2.x * shiver * abs(sin(now * 31.0 + beat * 5.0) * sin(now * 19.0 + beat * 3.0)); // up only: below is the dashboard
}

void fragment() {
	float bulb = step(0.9, COLOR.a);
	// Slow, and never quite dark: nobody should have to look at it.
	float breath = 0.80 + 0.20 * sin(now * 0.9 + UV2.y * 6.283);
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0); // brightest where one looks through the middle of the glass
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * 0.35, bulb);
	ROUGHNESS = mix(0.45, 0.12, bulb);
	SPECULAR = 0.4;
	EMISSION = bulb * mix(COLOR.rgb * COLOR.rgb, COLOR.rgb + 0.10, core * 0.6) * (0.35 + 0.65 * core) * breath * power * glow;
}
