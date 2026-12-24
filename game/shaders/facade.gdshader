shader_type spatial;
// Panel-block wall. UV is in metres. Rooms behind the lit windows are ray-traced
// against a box, so they shift as you drive past.

instance uniform float seed = 0.0;
instance uniform vec3 tint : source_color = vec3(0.55, 0.53, 0.50);
instance uniform float lit_share = 0.30;
uniform float bay = 3.2;
uniform float storey = 2.8;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;

float hash(vec2 p) {
	p = fract((p + seed) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

float box(vec2 p, vec2 centre, vec2 half_size, float soft) {
	vec2 q = abs(p - centre) - half_size;
	return 1.0 - smoothstep(-soft, soft, max(q.x, q.y));
}

void fragment() {
	vec2 grid = vec2(bay, storey);
	vec2 cell = floor(UV / grid);
	vec2 p = UV - cell * grid;
	float soft = max(0.012, max(fwidth(UV.x), fwidth(UV.y)) * 0.7);

	// Wall
	float seam = 1.0 - smoothstep(0.02, 0.02 + soft, min(min(p.x, bay - p.x), min(p.y, storey - p.y)));
	float grime = texture(noise, UV * vec2(0.05, 0.02)).r;
	float streak = texture(noise, UV * vec2(0.33, 0.012)).r;
	vec3 wall = tint * (0.72 + 0.35 * grime) * (0.86 + 0.14 * hash(cell)) * mix(1.0, 0.72, smoothstep(0.55, 0.8, streak));
	wall = mix(wall, wall * 0.45, seam);

	float kind = hash(vec2(cell.x, 3.7));
	vec2 centre = vec2(bay * 0.5, 1.52);
	vec2 half_size = vec2(kind < 0.35 ? 0.62 : 0.95, 0.72);
	float frame = box(p, centre, half_size + 0.07, soft);
	float pane = box(p, centre, half_size, soft);
	float mullion = max(
		1.0 - smoothstep(0.03, 0.03 + soft, abs(p.x - centre.x - half_size.x * 0.25)),
		(1.0 - smoothstep(0.022, 0.022 + soft, abs(p.y - centre.y - 0.36))) * step(centre.x + half_size.x * 0.25, p.x));
	pane *= 1.0 - mullion;
	float sill = box(p, vec2(centre.x, centre.y - half_size.y - 0.10), vec2(half_size.x + 0.10, 0.045), soft);

	vec3 colour = mix(wall, vec3(0.62), frame);
	colour = mix(colour, vec3(0.80, 0.82, 0.86), sill);

	// Room behind the glass
	float pick = hash(cell + 11.0);
	float lit = step(1.0 - lit_share, pick);
	vec3 ray = -vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
	ray.z = min(ray.z, -0.02);
	vec3 from = vec3(p, 0.0);
	vec3 room = vec3(bay, storey, -3.6);
	vec3 far = vec3(ray.x > 0.0 ? room.x : 0.0, ray.y > 0.0 ? room.y : 0.0, room.z);
	vec3 reach = (far - from) / (ray + vec3(1e-5));
	float hit = min(reach.x, min(reach.y, reach.z));
	vec3 at = from + ray * hit;
	float h2 = hash(cell + 27.0);
	float h3 = hash(cell + 41.0);
	vec3 paper = mix(vec3(0.75, 0.58, 0.36), vec3(0.62, 0.70, 0.60), h2);
	paper = mix(paper, vec3(0.80, 0.74, 0.66), step(0.6, h3));
	vec3 surface = hit == reach.z ? paper : (hit == reach.y ? (ray.y > 0.0 ? vec3(0.85) : vec3(0.30, 0.18, 0.10)) : paper * 0.8);
	// A dark wardrobe or cupboard against the back wall.
	if (hit == reach.z && abs(at.x - bay * (0.25 + 0.5 * h2)) < 0.5 && at.y < 2.0) surface *= 0.35;
	vec3 lamp = vec3(bay * 0.5, storey - 0.35, -1.7);
	float glow = 1.0 / (0.35 + dot(at - lamp, at - lamp) * 0.55);
	vec3 light = mix(vec3(1.0, 0.60, 0.26), vec3(1.0, 0.80, 0.55), h3);
	light = mix(light, vec3(0.72, 0.86, 1.0), step(0.88, h2));
	light = mix(light, vec3(0.95, 0.18, 0.85), step(0.965, h3)); // seedlings under a grow lamp
	vec3 inside = surface * light * glow;
	// Curtains, drawn to a different width in each flat.
	float open_width = mix(0.15, 0.95, hash(cell + 63.0));
	float cloth = smoothstep(open_width - 0.05, open_width, abs(p.x - centre.x) / half_size.x);
	float folds = 0.72 + 0.28 * sin(p.x * 46.0 + h2 * 20.0);
	inside = mix(inside, light * mix(vec3(0.75, 0.42, 0.25), vec3(0.85, 0.80, 0.70), h2) * folds * 0.62, cloth * 0.92);

	vec3 dark_glass = vec3(0.012, 0.013, 0.017);
	ALBEDO = mix(colour, dark_glass, pane);
	EMISSION = pow(inside, vec3(1.35)) * lit * pane * mix(0.45, 1.25, h2);
	ROUGHNESS = mix(0.88, 0.09, pane);
	SPECULAR = mix(0.3, 0.6, pane);
}
