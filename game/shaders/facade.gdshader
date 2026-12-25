shader_type spatial;
// Panel-block wall. UV is in metres. Rooms behind the lit windows are ray-traced
// against a box, so they shift as you drive past.
// Houses of a real city come in other styles, and have shops along the street:
// COLOR.r is 0 where a wall has shops, COLOR.g is 0 where it has no windows.

instance uniform float seed = 0.0;
instance uniform vec3 tint : source_color = vec3(0.55, 0.53, 0.50);
instance uniform float lit_share = 0.30;
instance uniform float flood = 0.0; // lamps at its foot that light the front
instance uniform float style = 0.0; // 0 panels, 1 plaster, 2 brick, 3 glass, 4 shed, 5 church
const vec2 GRID[6] = vec2[](vec2(3.2, 2.8), vec2(3.4, 3.3), vec2(3.1, 3.0), vec2(1.6, 3.6), vec2(5.0, 4.2), vec2(4.4, 7.0));
const vec2 WINDOW[6] = vec2[](vec2(0.95, 0.72), vec2(0.66, 1.0), vec2(0.78, 0.78), vec2(0.74, 1.62), vec2(1.3, 0.5), vec2(0.62, 2.1));
const float SHOP = 4.3; // height of the ground floor where there are shops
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
	int look = int(style + 0.5);
	vec2 grid = GRID[look];
	float bay = grid.x;
	float storey = grid.y;
	bool shop = COLOR.r < 0.5 && UV.y < SHOP;
	vec2 uv = UV - vec2(0.0, COLOR.r < 0.5 ? SHOP : 0.0);
	vec2 cell = floor(uv / grid);
	vec2 p = uv - cell * grid;
	float soft = max(0.012, max(fwidth(UV.x), fwidth(UV.y)) * 0.7);

	// Wall
	float seam = 1.0 - smoothstep(0.02, 0.02 + soft, min(min(p.x, bay - p.x), min(p.y, storey - p.y)));
	float grime = texture(noise, UV * vec2(0.05, 0.02)).r;
	float streak = texture(noise, UV * vec2(0.33, 0.012)).r;
	vec3 wall = tint * (0.72 + 0.35 * grime) * (0.86 + 0.14 * hash(cell)) * mix(1.0, 0.72, smoothstep(0.55, 0.8, streak));
	if (look == 0 || look == 4) {
		wall = mix(wall, wall * 0.45, seam);
	} else if (look == 1) {
		// Rusticated stone below, a string course every third floor.
		float low = step(uv.y, storey * 2.0);
		wall *= mix(1.0, 0.80 - 0.35 * (1.0 - smoothstep(0.02, 0.02 + soft, abs(fract(UV.y / 0.55) - 0.5) * 0.55)), low);
		float course = mod(cell.y, 3.0) == 2.0 ? 1.0 - smoothstep(0.10, 0.10 + soft, p.y) : 0.0;
		wall = mix(wall, vec3(0.60, 0.58, 0.54), course * 0.7);
	} else if (look == 2) {
		vec2 brick = vec2(UV.x / 0.26 + 0.5 * mod(floor(UV.y / 0.085), 2.0), UV.y / 0.085);
		vec2 in_brick = abs(fract(brick) - 0.5);
		float joint = max(smoothstep(0.44, 0.48, in_brick.x), smoothstep(0.36, 0.44, in_brick.y));
		wall *= mix(1.0, 0.80 + 0.4 * hash(floor(brick)) - 0.25 * joint, smoothstep(0.07, 0.01, soft));
	} else if (look == 3) {
		wall *= 0.35;
	}

	float kind = hash(vec2(cell.x, 3.7));
	vec2 centre = vec2(bay * 0.5, look == 0 ? 1.52 : storey * 0.5 + (look == 4 ? 0.8 : 0.1));
	vec2 half_size = WINDOW[look];
	if ((look == 0 || look == 2) && kind < 0.35) half_size.x = 0.62;
	float blank = COLOR.g < 0.5 || uv.y < 0.0 || (look == 4 && hash(cell + 5.0) > 0.3) ? 0.0 : 1.0;
	float frame = box(p, centre, half_size + (look == 1 ? 0.16 : look == 3 ? 0.02 : 0.07), soft) * blank;
	float pane = box(p, centre, half_size, soft) * blank;
	float mullion = max(
		1.0 - smoothstep(0.03, 0.03 + soft, abs(p.x - centre.x - half_size.x * 0.25)),
		(1.0 - smoothstep(0.022, 0.022 + soft, abs(p.y - centre.y - 0.36))) * step(centre.x + half_size.x * 0.25, p.x));
	pane *= 1.0 - mullion;
	float sill = box(p, vec2(centre.x, centre.y - half_size.y - 0.10), vec2(half_size.x + 0.10, 0.045), soft) * blank * (look == 3 ? 0.0 : 1.0);

	vec3 colour = mix(wall, look == 3 ? vec3(0.12) : vec3(0.62), frame);
	colour = mix(colour, vec3(0.80, 0.82, 0.86), sill);

	// Room behind the glass
	float pick = hash(cell + 11.0);
	float lit = step(1.0 - lit_share, pick);
	if (look == 3) lit = step(1.0 - lit_share, hash(vec2(floor(cell.x / 5.0), cell.y) + 11.0)); // whole offices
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
	if (look >= 3) light = look == 5 ? vec3(1.0, 0.62, 0.28) : vec3(0.80, 0.90, 1.0);
	vec3 inside = surface * light * glow;
	// Curtains, drawn to a different width in each flat.
	float open_width = mix(0.15, 0.95, hash(cell + 63.0));
	float cloth = smoothstep(open_width - 0.05, open_width, abs(p.x - centre.x) / half_size.x);
	float folds = 0.72 + 0.28 * sin(p.x * 46.0 + h2 * 20.0);
	inside = mix(inside, light * mix(vec3(0.75, 0.42, 0.25), vec3(0.85, 0.80, 0.70), h2) * folds * 0.62, cloth * (look >= 3 ? 0.0 : 0.92));

	vec3 dark_glass = vec3(0.012, 0.013, 0.017);
	ALBEDO = mix(colour, dark_glass, pane);
	EMISSION = pow(inside, vec3(1.35)) * lit * pane * mix(0.45, 1.25, h2);
	ROUGHNESS = mix(0.88, 0.09, pane);
	SPECULAR = mix(0.3, 0.6, pane);
	// Floodlights stand between the windows and fade upwards.
	float beam = 0.35 + 0.65 * pow(0.5 + 0.5 * cos(6.283 * (UV.x / bay + 0.5)), 2.0);
	EMISSION += colour * (1.0 - pane) * flood * vec3(1.0, 0.70, 0.40) * 0.16 * beam * (0.22 + 0.78 * exp(-max(uv.y, 0.0) / 15.0));
	if (shop) {
		// Wide panes with a lit sign above. Three bays make one shop.
		vec2 q = vec2(mod(UV.x, 3.4), UV.y);
		float which = floor(UV.x / 10.2);
		float s1 = hash(vec2(which, 71.0));
		float s2 = hash(vec2(which, 72.0));
		float open = step(0.24, s1);
		float glass = box(q, vec2(1.7, 1.72), vec2(1.52, 1.38), soft);
		glass *= 1.0 - (1.0 - smoothstep(0.03, 0.03 + soft, abs(q.x - 1.7)));
		float board = box(vec2(mod(UV.x, 10.2), UV.y), vec2(5.1, 3.66), vec2(4.6, 0.33), soft);
		vec3 tone = mix(vec3(1.0, 0.74, 0.42), vec3(0.86, 0.94, 1.0), step(0.62, s2));
		vec3 sign_tone = 0.5 + 0.5 * cos(6.283 * (s2 * 1.7 + vec3(0.0, 0.33, 0.67)));
		float goods = 0.55 + 0.45 * texture(noise, UV * vec2(0.9, 0.7) + s1).r;
		float shelf = 0.75 + 0.25 * smoothstep(0.3, 0.7, texture(noise, UV * vec2(3.1, 0.35)).r);
		vec3 behind = tone * goods * shelf * mix(0.65, 1.15, smoothstep(0.3, 2.9, q.y));
		ALBEDO = mix(tint * 0.42 * (0.7 + 0.4 * grime), dark_glass, max(glass, board));
		EMISSION = behind * glass * mix(0.035, 1.25, open) + sign_tone * board * open * 0.55;
		ROUGHNESS = mix(0.8, 0.12, glass);
		SPECULAR = 0.5;
	}
}
