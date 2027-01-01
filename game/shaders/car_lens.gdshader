shader_type spatial;
render_mode cull_back, depth_draw_never;
// The glass of a lamp of our own cars. One looks through it at the bowl and the bulb, and when it is lit it glows itself.

instance uniform vec3 own_lamps : instance_index(1) = vec3(0.0); // how bright: head, tail; and which indicators flash, see CarLook
uniform vec4 tone : source_color = vec4(1.0); // alpha: how much of the glass one sees
uniform vec4 kind = vec4(0.0); // which of the three lights it belongs to: headlamps, tail lamps, indicators. The last: this one only for braking
uniform vec3 glow : source_color = vec3(1.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat vec3 power;
varying vec3 local;

void vertex() {
	power = own_lamps;
	local = VERTEX;
}

void fragment() {
	float side = power.z < 0.0 ? step(local.x, 0.0) : power.z > 50.0 ? step(0.0, local.x) : 1.0;
	float blink = side * (power.z > 50.0 ? power.z - 50.0 : abs(power.z));
	float tail = mix(power.y, max(power.y - 5.0, 0.0), kind.w);
	float much = kind.x * power.x + kind.y * tail + kind.z * blink;
	float dirt = 0.75 + 0.5 * texture(noise, local.xy * 1.7).r;
	// Light goes through coloured glass twice, in and out again, so by day one hardly sees what is behind it.
	float deep = 1.0 - min(tone.r, min(tone.g, tone.b)) / max(max(tone.r, max(tone.g, tone.b)), 0.001);
	ALBEDO = tone.rgb * mix(0.22, 0.8, deep); // clear glass is not milk
	EMISSION = glow * much * dirt;
	ALPHA = mix(mix(tone.a, 0.94, deep), 1.0, clamp(much * 0.12, 0.0, 0.75));
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
