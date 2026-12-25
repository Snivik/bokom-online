shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Overhead wires. They are never drawn thinner than a pixel, but let more light through instead.

uniform vec4 colour : source_color = vec4(0.05, 0.05, 0.055, 1.0);
varying float share;

void vertex() {
	// UV.x is the half thickness; the mesh itself has none.
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float pixel = -at.z / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y); // half of one
	float wide = max(UV.x, pixel * 1.1);
	share = UV.x / wide;
	vec3 along = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec3 across = cross(along, normalize(at));
	VERTEX += inverse(mat3(MODELVIEW_MATRIX)) * (normalize(across) * wide * UV.y);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = colour.rgb;
	ALPHA = clamp(share * 1.5, 0.0, 1.0);
	ROUGHNESS = 0.6;
}
