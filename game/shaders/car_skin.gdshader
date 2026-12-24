shader_type spatial;
render_mode cull_disabled;
// Outside of a downloaded car model: its own pictures, with the paint changed to
// the colour this car was given, road grime low down and snow on top.

instance uniform vec3 own_paint : instance_index(0) = vec3(0.0); // black keeps the model's colour
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white; // green rough, blue metal
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tone : source_color = vec4(1.0);
uniform vec3 factory = vec3(0.0); // the paint's colour in the picture; black if this is not paint
uniform float rough = 1.0;
uniform float metal = 1.0;
uniform float cover = 0.3; // how much of the car snow has settled on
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
	vec3 base = texture(colour, UV).rgb * tone.rgb;
	float is_paint = step(0.01, factory.r + factory.g + factory.b);
	if (is_paint > 0.5 && paint.r + paint.g + paint.b > 0.001) {
		vec3 share = base / max(factory, vec3(0.02));
		float clean = smoothstep(0.30, 0.85, min(share.r, min(share.g, share.b)));
		base = mix(min(base, vec3(0.10, 0.09, 0.08) + base * 0.35), paint * min(share, vec3(1.15)), clean);
	}
	vec3 made = texture(finish, UV).rgb;
	float big = texture(noise, local.zy * 0.45 + paint.rg * 9.0 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 2.7 + local.x).r;
	float up = normalize(world_normal).y * (FRONT_FACING ? 1.0 : -1.0);
	float lying = texture(noise, world.xz * 0.6).r;
	float snow = smoothstep(1.02 - cover, 1.12 - cover, up * 0.85 + (lying - 0.5) * 0.35 + (fine - 0.5) * 0.12) * step(0.15, up);
	float grime = smoothstep(0.80, 0.22, local.y + (big - 0.5) * 0.5) * (0.35 + 0.5 * fine);
	base = mix(base, vec3(0.115, 0.108, 0.100), grime * 0.75);
	ALBEDO = mix(base, vec3(0.74, 0.77, 0.82) * (0.9 + 0.2 * fine), snow);
	ROUGHNESS = mix(mix(clamp(made.g * rough, 0.12, 1.0), 0.88, grime), 0.9, snow);
	METALLIC = made.b * metal * (1.0 - max(grime, snow));
	SPECULAR = mix(0.5, 0.3, snow);
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - snow;
	CLEARCOAT = is_paint * (1.0 - snow) * (1.0 - grime) * 0.6;
	CLEARCOAT_ROUGHNESS = 0.10;
}
