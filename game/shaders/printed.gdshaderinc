// What the light lorries have more than other street cars: the print of a firm, words that a finger left in the dirt, and amber lamps on a roof.
// The picture is game/car/street/saiga.png, made by tools/car/street/saiga/livery.py. Each firm has a row of it, and clear is where nothing is
// printed. A corner's UV2 is its place in the first row; below all rows are strips that belong to one kind of body, whatever the firm.

uniform sampler2D prints : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 grounds[16]; // colour of the body under each print. Last: 1 if the picture is a finger's, and the body has the cab's paint
uniform float row_high = 0.1;
uniform float side_wide = 0.6; // of a row: the side of the body, and then its back
uniform float strips = 0.9; // where they begin
// Numbers in the table, as in tools/car/street/saiga.py.
const int CANVAS = 36;
const int PANEL = 37;
const int DOME = 41;

const vec3 BACK_AT_US = vec3(1.0, 0.9, 0.75) * 0.45; // the letters of the trucks are larger and do with less
const float AS_GROUND = 0.75; // where the words are dark, what is around them lights up, less than letters would: it is so much more of it

// The whole part of `which` is the row. Gives back how much of the dirt a finger has wiped off here. `foil` is the light that the print
// behind throws back to whoever drives there, for each unit of light in the tail lamps, as in street_car.gdshader with number 7; its last
// number is how well dirt slides off it.
float print_on(int stuff, vec2 at, vec3 normal, float which, vec3 paint, inout vec3 base, out vec4 foil) {
	foil = vec4(0.0);
	if (stuff != CANVAS && stuff != PANEL) return 0.0;
	int row = int(which);
	bool strip = at.y > strips - 0.0005;
	vec4 ink = texture(prints, strip ? at : at + vec2(0.0, float(row) * row_high));
	// The metal of a van goes on where the picture ends.
	bool out_of_it = at.y < 0.0 || at.y > row_high || (abs(normal.x) > abs(normal.z) ? at.x < 0.0 || at.x > side_wide : at.x < side_wide || at.x > 1.0);
	if (!strip && out_of_it) ink.a = 0.0;
	bool finger = !strip && grounds[row].w > 0.5;
	base = strip || finger ? paint : grounds[row].rgb;
	if (finger) return ink.a;
	float light = strip ? 1.0 : smoothstep(0.25, 0.45, dot(base, vec3(0.3, 0.6, 0.1))); // is the ground? Under all strips behind it is
	base = mix(base, ink.rgb * 0.8, ink.a);
	float printed = !strip && out_of_it ? 0.0 : max(ink.a, light);
	printed *= smoothstep(0.35, 0.8, normal.z);
	foil = vec4(base * BACK_AT_US * mix(1.0, AS_GROUND, light), mix(0.85, 0.5, light)) * printed;
	return 0.0;
}

// Nobody writes on a clean car.
float grime(float film, float which, vec3 normal, float big, float fine, float outside) {
	if (grounds[int(which)].w < 0.5) return film;
	float back = smoothstep(0.35, 0.95, normal.z);
	float side = (1.0 - abs(normal.y)) * (1.0 - smoothstep(0.2, 0.6, -normal.z));
	return max(film, outside * min((back * 0.55 + side * 0.40) * (0.65 + 0.50 * big + 0.20 * fine), 0.92));
}

vec3 beacon(int stuff, vec3 at, float engine) {
	if (stuff != DOME || engine < 0.5) return vec3(0.0);
	float x = at.x;
	if (at.z > 1.5) // the arrow over a bed: three angles, one after the other, to the left
		return vec3(1.0, 0.36, 0.02) * 3.2 * step(floor((0.565 - x) / 0.36), floor(fract(TIME * 0.9) * 4.0) - 1.0);
	return vec3(1.0, 0.45, 0.06) * 7.0 * step(fract(TIME * 1.3 + step(0.0, x) * 0.5), 0.42);
}
