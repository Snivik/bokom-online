shader_type spatial;
render_mode cull_disabled;
// Car paint with road grime low down and snow on whatever faces up.
// Every car sets its own colour in own_paint.

instance uniform vec3 own_paint : instance_index(0) = vec3(0.0);
uniform float cover = 0.4;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 world_normal;
varying vec3 local;
varying flat vec3 paint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	local = VERTEX;
	paint = own_paint;
}

void fragment() {
	float big = texture(noise, local.zy * 0.45 + paint.rg * 9.0).r;
	float fine = texture(noise, local.zy * 2.7 + local.x).r;
	float up = normalize(world_normal).y * (FRONT_FACING ? 1.0 : -1.0);
	float lying = texture(noise, world.xz * 0.6).r;
	float snow = smoothstep(1.02 - cover, 1.12 - cover, up * 0.85 + (lying - 0.5) * 0.35 + (fine - 0.5) * 0.12);
	// Salt and slush thrown up by the wheels.
	float grime = smoothstep(0.85, 0.22, local.y + (big - 0.5) * 0.5) * (0.45 + 0.5 * fine);
	vec3 colour = mix(paint, vec3(0.115, 0.108, 0.100), grime * 0.85);
	ALBEDO = mix(colour, vec3(0.74, 0.77, 0.82) * (0.9 + 0.2 * fine), snow);
	ROUGHNESS = mix(mix(0.30, 0.85, grime), 0.9, snow);
	SPECULAR = mix(0.5, 0.3, snow);
	CLEARCOAT = (1.0 - snow) * (1.0 - grime) * 0.8;
	CLEARCOAT_ROUGHNESS = 0.08;
}
