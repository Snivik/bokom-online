shader_type spatial;
render_mode cull_disabled;
// Any object with snow settled on the surfaces that face up.

uniform vec3 base : source_color = vec3(0.1);
uniform float cover = 0.5;
uniform float gloss = 0.8;
uniform float only_snow = 0.0;
uniform float ragged = 0.7;
uniform float car = 0.0; // 1 draws car windows, door gaps and a dark sill
uniform float swept = 0.0; // 1 when the driver has cleared the windows
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 world_normal;
varying vec3 local;
varying vec3 local_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local = VERTEX;
	local_normal = NORMAL;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float n = texture(noise, world.xz * 0.35 + world.y * 0.2).r;
	float up = normalize(world_normal).y;
	float snow = smoothstep(1.0 - cover, 1.25 - cover, up + (n - 0.5) * ragged);
	if (only_snow > 0.5 && snow < 0.5) discard;
	vec3 paint = base;
	float shine = gloss;
	if (car > 0.5) {
		vec3 ln = normalize(local_normal);
		float sides = step(0.62, abs(ln.x));
		// Side windows with a pillar between the doors; front and rear screens between the roof posts.
		float high = smoothstep(0.985, 0.995, local.y) * smoothstep(1.325, 1.315, local.y);
		float door = smoothstep(0.045, 0.055, abs(local.z - 0.30)) * smoothstep(-0.78, -0.76, local.z) * smoothstep(1.18, 1.16, local.z);
		float screen = smoothstep(0.70, 0.68, abs(local.x) + (local.y - 0.95) * 0.32) * max(smoothstep(-0.40, -0.44, local.z), smoothstep(0.84, 0.88, local.z));
		float glass = high * mix(screen, door, sides);
		float gap = sides * step(local.y, 0.985) * step(0.32, local.y) * (1.0 - smoothstep(0.006, 0.012, min(abs(local.z - 0.30), min(abs(local.z + 0.72), abs(local.z - 1.12)))));
		paint = mix(paint, vec3(0.008, 0.009, 0.011), glass);
		shine = mix(shine, 0.07, glass);
		paint *= 1.0 - 0.85 * gap;
		paint = mix(paint, vec3(0.05, 0.048, 0.045), smoothstep(0.42, 0.26, local.y) * 0.8); // road dirt
		snow *= 1.0 - glass * mix(0.35, 0.92, swept);
	}
	ALBEDO = mix(paint, vec3(0.72, 0.74, 0.79) * (0.85 + 0.3 * n), snow);
	ROUGHNESS = mix(shine, 0.88, snow);
	SPECULAR = mix(0.5, 0.3, snow);
}
