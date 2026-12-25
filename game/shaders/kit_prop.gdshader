shader_type spatial;
render_mode cull_disabled;
// Painted street furniture, every part of a thing in one mesh.
// COLOR.rgb is the paint. COLOR.a below a half is half the roughness, above a half the part
// is a lamp and this is its strength. UV.x is metal, or for a lamp how often it blinks.
// UV.y is how readily snow stays on the part.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 world_normal;
varying float foot;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = mat3(MODEL_MATRIX) * NORMAL;
	foot = VERTEX.y;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	if (COLOR.a > 0.505) {
		float power = COLOR.a * 2.0 - 1.0;
		float on = UV.x > 0.0 ? smoothstep(-0.2, 0.2, sin(TIME * UV.x * 6.283 + world.x)) : 1.0;
		ALBEDO = paint * 0.05;
		EMISSION = paint * power * power * 40.0 * on;
		ROUGHNESS = 0.25;
	} else {
		vec3 n = normalize(world_normal);
		float patchy = texture(noise, world.xz * 0.35 + world.y * vec2(0.23, 0.31)).r;
		float fine = texture(noise, world.xz * 1.9 + world.y * vec2(1.3, 1.7)).r;
		float streak = texture(noise, vec2((world.x + world.z) * 0.45, world.y * 0.05)).r;
		paint *= (0.74 + 0.42 * streak) * (0.86 + 0.28 * fine);
		// Salt and slush thrown up from the road.
		float splashed = smoothstep(0.85, 0.0, foot + (streak - 0.5) * 0.9) * 0.55 * step(0.01, UV.y); // not on wet iron in the road
		paint = mix(paint, max(vec3(0.17, 0.16, 0.145), paint * 0.6) * (0.7 + 0.6 * fine), splashed * (1.0 - UV.y * smoothstep(0.5, 0.9, n.y)));
		// It lies on top, and a little of it clings to the side the wind came from.
		float lying = smoothstep(1.0 - UV.y, 1.25 - UV.y, n.y + (patchy - 0.5) * 0.7);
		float clinging = smoothstep(0.72, 0.95, dot(n, vec3(0.62, 0.10, 0.78)) * 0.5 + (fine - 0.5) * 0.2 + (patchy - 0.5) * 1.2) * UV.y;
		float snow = UV.y > 0.0 ? max(lying, clinging * 0.8) : 0.0;
		ALBEDO = mix(paint, vec3(0.70, 0.73, 0.79) * (0.80 + 0.36 * fine), snow);
		ROUGHNESS = mix(COLOR.a * 2.0, 0.9, max(snow, splashed));
		METALLIC = UV.x * (1.0 - max(snow, splashed));
		SPECULAR = mix(0.5, 0.25, snow);
		EMISSION = vec3(0.036, 0.028, 0.026) * snow * max(n.y, 0.0); // the glow of the city sky
	}
}
