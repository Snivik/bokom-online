shader_type canvas_item;
render_mode blend_add, unshaded;
// A street lamp seen from a plane: a bulb that never gets smaller than a pixel or so, and the light it throws on the snow.

uniform float metre = 1.0; // in pixels
uniform float bright = 1.0;
uniform vec4 colour : source_color = vec4(1.0, 0.6, 0.25, 1.0);
const float POOL = 17.0; // metres that its light reaches
const float BULB = 1.1;

varying float wide; // half of the quad, in metres
varying float beat;

void vertex() {
	wide = max(POOL, 5.0 / metre);
	VERTEX *= wide * 2.0;
	float n = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	beat = 0.86 + 0.14 * sin(TIME * (0.7 + n * 2.4) + n * 40.0); // the air in between is never still
}

void fragment() {
	float far = length(UV - 0.5) * 2.0 * wide;
	float bulb = max(BULB, 1.55 / metre);
	float core = exp(-pow(far / bulb, 2.0) * 1.1);
	float pool = pow(max(1.0 - far / POOL, 0.0), 2.0);
	// From high up the pools run together, so each of them counts for less.
	float high = smoothstep(1.6, 0.15, metre);
	COLOR = vec4(mix(colour.rgb, vec3(1.0), 0.45 * (1.0 - high)) * core * mix(1.0, 0.95, high) * beat + colour.rgb * pool * mix(0.62, 0.42, high), 1.0);
	COLOR.rgb *= bright;
}
