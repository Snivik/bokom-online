shader_type canvas_item;
// Looks at the finished picture and says how bright every part of it is. See night_drive/recorder.gd.

uniform sampler2D picture : filter_linear, repeat_disable;
uniform vec2 cells = vec2(32.0, 18.0);
const int LOOKS = 12; // across each cell, and down

void fragment() {
	vec2 corner = floor(UV * cells);
	float sum = 0.0;
	for (int y = 0; y < LOOKS; y++) {
		for (int x = 0; x < LOOKS; x++) {
			sum += dot(textureLod(picture, (corner + (vec2(float(x), float(y)) + 0.5) / float(LOOKS)) / cells, 0.0).rgb, vec3(0.2126, 0.7152, 0.0722));
		}
	}
	COLOR = vec4(vec3(sum / float(LOOKS * LOOKS)), 1.0);
}
