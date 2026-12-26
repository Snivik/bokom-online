shader_type canvas_item;
render_mode unshaded;
// The rows of the living snow, drawn along their roads as seen from above: red is loose
// snow, green packed snow, blue ice. See SnowView.

uniform sampler2DArray rows : repeat_disable, filter_linear;

void fragment() {
	float sheet = floor(UV.y / 1024.0);
	vec3 lying = texture(rows, vec3(UV.x, (UV.y - sheet * 1024.0) / float(textureSize(rows, 0).y), sheet)).rgb;
	float aside = abs(UV.x - 0.5) * 2.0;
	COLOR = vec4(lying, COLOR.a * smoothstep(1.0, 0.97, aside));
}
