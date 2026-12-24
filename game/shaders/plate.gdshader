shader_type spatial;
// Picks one of eight number plates, a different one for each car.

instance uniform float own_pick : instance_index(1) = 0.0;
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic;
varying flat float pick;

void vertex() {
	pick = floor(fract(own_pick) * 8.0);
}

void fragment() {
	ALBEDO = texture(plates, vec2(UV.x, (UV.y + pick) / 8.0)).rgb * 0.8;
	ROUGHNESS = 0.4;
}
