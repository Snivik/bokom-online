shader_type spatial;
render_mode cull_disabled, depth_draw_always, skip_vertex_transform;
// Tubes, bars and wires, each a strip that turns to the eye and is lit as if it were round.
// One that is thinner than a pixel is drawn a pixel wide and lets through what it does not
// cover, so that a lattice a few hundred metres away neither flickers nor falls apart.
// NORMAL runs along the rod. UV: which edge, height over the foot. UV2: half its thickness,
// and the floodlight on it (from below, or from lamps above if negative). COLOR is the paint.
#include "res://shaders/kit_mark_far.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float cover = 1.0; // snow on those that lie
uniform float gloss = 0.5;
uniform vec3 flood_tint = vec3(0.86, 0.93, 1.0);
uniform float flood_from = 0.0;
uniform float flood_tall = 30.0;
varying vec3 across;
varying vec3 toward;
varying vec3 local;
varying float side;
varying float share;
varying float lies;
varying float high;

void vertex() {
	local = VERTEX;
	high = UV.y;
	lies = smoothstep(0.55, 0.9, 1.0 - abs(normalize(mat3(MODEL_MATRIX) * NORMAL).y)) * smoothstep(0.008, 0.02, UV2.x);
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	across = normalize(cross(along, at) + vec3(0.00001, 0.0, 0.0));
	toward = cross(across, along);
	toward *= dot(toward, at) > 0.0 ? -1.0 : 1.0;
	float pixel = -at.z / abs(PROJECTION_MATRIX[1][1]) * 2.0 / VIEWPORT_SIZE.y;
	float wide = max(UV2.x, pixel * 0.62);
	share = UV2.x / wide;
	side = UV.x;
	VERTEX = at + across * side * wide;
	NORMAL = toward;
}

void fragment() {
	NORMAL = normalize(across * side + toward * sqrt(max(1.0 - side * side, 0.0)));
	float up = dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float fine = texture(noise, local.xz * 0.9 + local.y * 0.31).r;
	float snow = smoothstep(0.25, 0.6, up + (fine - 0.5) * 0.7) * lies * cover;
	vec3 paint = pow(COLOR.rgb, vec3(2.2)) * (0.7 + 0.6 * fine);
	ALBEDO = mix(paint, vec3(0.50, 0.52, 0.57), snow);
	ROUGHNESS = mix(gloss, 0.9, snow);
	SPECULAR = 0.4;
	float rise = abs(high - flood_from);
	EMISSION = ALBEDO * flood_tint * abs(UV2.y) * (0.15 + 0.85 * exp(-rise / flood_tall)) * through_haze(VERTEX, high);
	ALPHA = share * (1.0 - smoothstep(sight * 0.80, sight * 1.15, length(VERTEX)));
}
