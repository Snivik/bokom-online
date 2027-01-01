shader_type spatial;
// Picks a number plate from game/car/plates.png (tools/car/blender/plates.py draws them, and says how they are made).

instance uniform float own_pick : instance_index(1) = 0.0; // below 1 one of the eight for everybody, from 1 on one that belongs to a car
instance uniform float own_lamp : instance_index(2) = 0.0; // how bright the little lamp over the rear plate is
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float rows = 10.0; // in the picture
const vec2 SIZE = vec2(520.0, 112.0); // millimetres
varying flat float pick;
varying flat vec2 smear; // each plate has its own dirt

void vertex() {
	pick = rows < 1.5 ? 0.0 : own_pick < 1.0 ? floor(fract(own_pick) * 8.0) : 7.0 + floor(own_pick);
	smear = vec2(own_pick * 3.7, own_pick * 1.9);
}

vec4 plate(vec2 at) {
	return texture(plates, vec2(at.x, (clamp(at.y, 0.004, 0.996) + pick) / rows));
}

void fragment() {
	vec4 here = plate(UV);
	// The letters are pressed out of the metal, 1.2 mm high.
	vec2 rise = vec2(plate(UV + vec2(1.0, 0.0) / SIZE).a - plate(UV - vec2(1.0, 0.0) / SIZE).a, plate(UV - vec2(0.0, 1.0) / SIZE).a - plate(UV + vec2(0.0, 1.0) / SIZE).a) * 0.6;
	NORMAL = normalize(NORMAL - normalize(dFdx(VERTEX)) * rise.x * sign(dFdx(UV.x)) - normalize(-dFdy(VERTEX)) * rise.y * sign(dFdy(UV.y)));
	float cloud = texture(noise, UV * vec2(0.9, 0.35) + smear).r;
	float spots = texture(noise, UV * vec2(4.6, 1.0) + smear * 2.0).r;
	float dirt = clamp(smoothstep(0.35, 0.95, cloud * 0.8 + UV.y * 0.35) * 0.6 + smoothstep(0.62, 0.80, spots) * 0.35 + 0.08, 0.0, 0.8);
	ALBEDO = mix(here.rgb * 0.8, vec3(0.115, 0.108, 0.100), dirt);
	ROUGHNESS = mix(0.4, 0.9, dirt);
	vec2 off = (UV - vec2(0.5, 1.25)) * SIZE / 112.0;
	EMISSION = ALBEDO * vec3(1.0, 0.72, 0.42) * own_lamp / (0.35 + dot(off, off));
}
