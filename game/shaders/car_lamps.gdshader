shader_type spatial;
render_mode cull_disabled;
// Lamp glasses. The picture's own colours say which bulb is behind each piece:
// red for tail lamps, amber for indicators, clear for headlamps.

instance uniform vec3 own_lamps : instance_index(1) = vec3(0.0); // brightness: headlamps, tail lamps, indicators; those below 0 only on the left, above 50 only on the right
uniform sampler2D colour : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 tone : source_color = vec4(1.0);
uniform float front = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat vec3 power;
varying vec3 local;

void vertex() {
	power = own_lamps;
	local = VERTEX;
}

void fragment() {
	vec3 c = texture(colour, UV).rgb * tone.rgb;
	float amber = step(c.b, c.g * 0.75) * step(c.g * 1.15, c.r) * step(c.r * 0.10, c.g);
	float red = step(c.g * 2.0, c.r) * step(0.015, c.r) * (1.0 - amber);
	float clear = 1.0 - max(amber, red);
	float dirt = 0.75 + 0.5 * texture(noise, local.xy * 1.7).r;
	vec3 lit = vec3(1.0, 0.92, 0.78) * clear * front * power.x * (0.5 + dot(c, vec3(0.6)));
	lit += vec3(1.0, 0.03, 0.015) * red * (1.0 - front) * power.y;
	float side = power.z < 0.0 ? step(local.x, 0.0) : power.z > 50.0 ? step(0.0, local.x) : 1.0;
	lit += vec3(1.0, 0.36, 0.03) * amber * side * (power.z > 50.0 ? power.z - 50.0 : abs(power.z));
	ALBEDO = c * 0.8;
	EMISSION = lit * dirt;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
