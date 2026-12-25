shader_type spatial;
// Not TIME: with that and "discard" the engine redraws the shadows of every lamp near this in every frame.
global uniform float now;
// Signs, boards and lit adverts cut out of one shared picture; UV counts its pixels.
// COLOR.r throws headlights back, COLOR.g is light from inside. Screens (COLOR.b) change
// every few seconds between the pictures at UV and UV2. A COLOR.b of 0.25 is a frosted shop
// window: UV2 runs over the pane, whose width and height are COLOR.a and COLOR.r x 8 m.

uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying flat float phase;
varying flat float throws;
varying float away;

#include "res://shaders/frosted.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	throws = COLOR.b > 0.1 && COLOR.b < 0.4 ? 0.0 : COLOR.r;
	away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	phase = fract(MODEL_MATRIX[3].x * 0.031 + MODEL_MATRIX[3].z * 0.017);
}

void fragment() {
	vec2 pixels = vec2(textureSize(face, 0));
	if (COLOR.b > 0.1 && COLOR.b < 0.4) {
		// Far down in the smaller sizes of the picture nothing has an edge any more.
		vec2 pane = vec2(COLOR.a, COLOR.r) * 8.0;
		vec2 at = vec2(UV2.x, 1.0 - UV2.y) * pane;
		vec2 a = UV / pixels;
		vec2 o = vec2(11.0, 9.0) / pixels;
		vec3 seen = (textureLod(face, a + o, 4.2).rgb + textureLod(face, a - o, 4.2).rgb + textureLod(face, a + vec2(o.x, -o.y), 4.2).rgb + textureLod(face, a - vec2(o.x, -o.y), 4.2).rgb) * 0.25;
		seen = mix(vec3(dot(seen, vec3(0.3, 0.6, 0.1))), seen, 0.55);
		float own = floor(phase * 40.0);
		vec2 spot = vec2(world.x + world.z, at.y);
		float lamps = textureLod(noise, vec2(spot.x * 0.11, 0.3), 2.0).r;
		seen *= mix(0.30, 1.15, smoothstep(0.0, pane.y, at.y)) * (0.45 + 1.1 * lamps);
		vec3 haze = textureLod(face, a, 6.0).rgb * mix(0.35, 0.95, UV2.y < 0.5 ? 1.0 - UV2.y : 0.5) * (0.4 + 0.9 * lamps);
		float misted = 0.35 + 0.35 * UV2.y - 0.25 * smoothstep(0.56, 0.72, texture(noise, vec2(spot.x * 1.9, at.y * 0.10)).r);
		vec2 ice = ice_on(spot, vec3(min(at.x, pane.x - at.x), at.y, pane.y - at.y), own);
		seen = mix(mix(seen, haze, misted), haze * (0.45 + 1.1 * ice.y), ice.x * 0.85);
		ALBEDO = vec3(0.02) + vec3(0.20, 0.22, 0.25) * ice.x * (0.3 + 1.0 * ice.y);
		EMISSION = seen * COLOR.g * 8.0;
		ROUGHNESS = mix(0.12, 0.7, ice.x);
		SPECULAR = 0.3;
	} else {
		vec4 print = texture(face, UV / pixels);
		if (COLOR.b > 0.5) {
			float turn = fract(now / 17.0 + phase) * 2.0;
			float wipe = clamp(turn < 1.0 ? turn * 14.0 : (2.0 - turn) * 14.0, 0.0, 1.0);
			print = mix(print, texture(face, UV2 / pixels), wipe);
		}
		if (print.a < 0.5) discard;
		print.rgb /= print.a;
		float dirt = texture(noise, vec2((world.x + world.z) * 0.4, world.y * 0.25)).r;
		ALBEDO = print.rgb * mix(0.04, 0.46 + 0.34 * dirt, throws);
		// Signs answer even to the stray light above the low beams, and only whoever sits behind the lamps sees it.
		float answer = throws * 0.16 * smoothstep(130.0, 25.0, away) * smoothstep(0.15, 0.8, dot(NORMAL, VIEW));
		EMISSION = print.rgb * (COLOR.g * 8.0 + answer);
		ROUGHNESS = 0.45;
		SPECULAR = 0.4 * throws; // or a screen would mirror the lamp that stands for its own light
	}
}

void light() {
	float back = pow(max(dot(LIGHT, VIEW), 0.0), 90.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (max(dot(NORMAL, LIGHT), 0.0) * 0.32 + back * 8.0 * throws);
}
