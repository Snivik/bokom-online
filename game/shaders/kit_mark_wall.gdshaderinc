// Window walls of the landmarks. UV is in metres, COLOR is the paint, and its
// alpha is 0 where a wall has no windows. Rooms behind lit windows are
// ray-traced against a box, as in facade.gdshader.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 grid = vec2(3.4, 3.3); // bay and storey
uniform vec4 window = vec4(0.0, 0.1, 0.66, 1.0); // where its middle is in the bay, and half its size
uniform bool arched = false;
uniform vec2 panes = vec2(2.0, 1.0);
uniform float frame_wide = 0.10;
uniform vec3 frame : source_color = vec3(0.66, 0.65, 0.62);
uniform vec3 glass = vec3(0.012, 0.013, 0.017);
uniform vec3 rib : source_color = vec3(0.6);
uniform float rib_half = 0.0; // upright ribs between the bays
uniform vec3 band : source_color = vec3(0.6);
uniform float band_half = 0.0; // bands at the floors
uniform int weave = 0; // 1 stone blocks, 2 lace panels, 3 brick, 4 smooth panels
uniform float lit_share = 0.2;
uniform float lit_run = 1.0; // bays that are lit together
uniform float homes = 1.0; // curtains and wallpaper; 0 for offices
uniform float lamps = 1.0; // how bright the rooms are
uniform vec3 office_light = vec3(0.80, 0.90, 1.0);
uniform float deep = 3.6;
uniform float hall = 0.0; // light everywhere in a big room
uniform vec3 flood_tint = vec3(1.0, 0.70, 0.40);
uniform float flood_tall = 14.0;
uniform float sheen = 0.0; // the glow of the city in the glass
varying vec3 local;
varying vec3 ray_across;
varying vec3 ray_up;
varying vec3 ray_out;
varying flat vec2 lamp;

float hash(vec2 p) {
	p = fract((p + 3.7) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y * 17.17);
}

float opening(vec2 q, vec2 h) {
	if (arched) {
		float top = h.y - h.x;
		return q.y > top ? length(q - vec2(0.0, top)) - h.x : max(abs(q.x) - h.x, -h.y - q.y);
	}
	return max(abs(q.x) - h.x, abs(q.y) - h.y);
}

float box_of(vec2 q, vec2 h, float soft) {
	vec2 d = abs(q) - h;
	return 1.0 - smoothstep(-soft, soft, max(d.x, d.y));
}

// Leaves and scrolls cut into a concrete screen; q is -1 to 1 over the panel.
float lace(vec2 q) {
	q.x = abs(q.x);
	q.y = abs(fract(q.y * 1.5 + 0.25) - 0.5) * 2.0;
	float scroll = abs(length(q - vec2(0.42, 0.42)) - 0.34) - 0.075;
	float bud = length((q - vec2(0.42, 0.42)) * vec2(1.0, 0.7)) - 0.11;
	float leaf = max(length(q - vec2(0.95, -0.05)) - 0.42, 0.16 - length(q - vec2(0.80, 0.10)));
	float stem = abs(q.x - 0.07 * sin(q.y * 6.3)) - 0.07;
	return min(min(scroll, bud), min(leaf, stem));
}

void vertex() {
	local = VERTEX;
	vec3 up_axis = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ray_out = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ray_across = normalize(cross(ray_out, up_axis));
	ray_up = cross(ray_across, ray_out);
	lamp = UV2;
#ifdef FAR
	POSITION = never_cut(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
#endif
}

void fragment() {
	vec2 cell = floor(UV / grid);
	vec2 p = UV - cell * grid;
	vec2 width = max(fwidth(UV), vec2(0.0001));
	float soft = max(0.012, max(width.x, width.y) * 0.7);
	// Windows too small to see melt into an even glimmer.
	float melt = smoothstep(0.35, 0.95, max(width.x / grid.x, width.y / grid.y));

	float grime = texture(noise, UV * vec2(0.05, 0.02)).r;
	float drip = texture(noise, UV * vec2(0.33, 0.012)).r;
	float fine = texture(noise, UV * 0.5).r;
	vec3 wall = pow(COLOR.rgb, vec3(2.2)) * (0.70 + 0.30 * grime + 0.16 * fine) * mix(1.0, 0.82, smoothstep(0.5, 0.8, drip));
	if (weave == 1) {
		vec2 stone = vec2(1.3, 0.55);
		vec2 q = UV / stone + vec2(0.5 * mod(floor(UV.y / stone.y), 2.0), 0.0);
		vec2 near = min(fract(q), 1.0 - fract(q)) * stone;
		float joint = 1.0 - smoothstep(0.018, 0.02 + soft, min(near.x, near.y));
		wall *= mix(1.0, (0.84 + 0.3 * hash(floor(q))) * (1.0 - 0.5 * joint), smoothstep(0.35, 0.08, soft));
	} else if (weave == 2) {
		// Marbled blocks with a groove between them.
		vec2 block = grid * vec2(1.0, 0.25);
		vec2 near = min(fract(UV / block), 1.0 - fract(UV / block)) * block;
		float marble = texture(noise, UV * vec2(0.31, 0.26) + hash(floor(UV / block)) * 7.0).r;
		wall *= 0.80 + 0.34 * smoothstep(0.25, 0.8, marble);
		wall *= 1.0 - 0.45 * (1.0 - smoothstep(0.02, 0.022 + soft, min(near.x, near.y)));
	} else if (weave == 3) {
		vec2 brick = vec2(UV.x / 0.26 + 0.5 * mod(floor(UV.y / 0.085), 2.0), UV.y / 0.085);
		vec2 in_brick = abs(fract(brick) - 0.5);
		float joint = max(smoothstep(0.44, 0.48, in_brick.x), smoothstep(0.36, 0.44, in_brick.y));
		wall *= mix(1.0, 0.80 + 0.4 * hash(floor(brick)) - 0.25 * joint, smoothstep(0.07, 0.01, soft));
	} else if (weave == 4) {
		vec2 near = min(p, grid - p);
		wall *= 1.0 - 0.55 * (1.0 - smoothstep(0.02, 0.022 + soft, min(near.x, near.y))) * (1.0 - melt);
	}
	float at_rib = rib_half > 0.0 ? 1.0 - smoothstep(rib_half - soft, rib_half + soft, min(p.x, grid.x - p.x)) : 0.0;
	float at_band = band_half > 0.0 ? 1.0 - smoothstep(band_half - soft, band_half + soft, min(p.y, grid.y - p.y)) : 0.0;
	wall = mix(wall, band * (0.75 + 0.35 * grime), at_band);
	wall = mix(wall, rib * (0.75 + 0.35 * grime), at_rib);

	vec2 centre = grid * 0.5 + window.xy;
	vec2 half_size = window.zw;
	float blank = COLOR.a < 0.5 || UV.y < 0.0 ? 0.0 : 1.0;
	vec2 q = p - centre;
	float d = opening(q, half_size);
	float edge = (1.0 - smoothstep(-soft, soft, d - frame_wide)) * blank;
	float pane = (1.0 - smoothstep(-soft, soft, d)) * blank;
	vec2 part = abs(fract((q / half_size * 0.5 + 0.5) * panes) - 0.5);
	vec2 bar = (0.5 - part) / panes * half_size * 2.0;
	float bars = max(panes.x > 1.0 ? 1.0 - smoothstep(0.028, 0.03 + soft, bar.x) : 0.0, panes.y > 1.0 ? 1.0 - smoothstep(0.028, 0.03 + soft, bar.y) : 0.0);
	pane *= 1.0 - bars * smoothstep(0.30, 0.10, soft);
	vec3 colour = mix(wall, frame, edge);
	if (weave == 2 && mod(cell.x, 2.0) > 0.5) {
		// Every other bay is a kitchen balcony behind a screen from floor to floor.
		vec2 screen_half = vec2(0.94, grid.y * 0.5 - 0.30);
		float screen = box_of(p - grid * 0.5, screen_half, soft) * blank;
		float hole = smoothstep(-0.04, 0.05, lace((p - grid * 0.5) / screen_half));
		float mist = smoothstep(0.03, 0.16, soft);
		float border = box_of(p - grid * 0.5, screen_half + 0.12, soft) * blank;
		colour = mix(wall, vec3(0.42, 0.42, 0.40) * (0.8 + 0.3 * grime), border);
		pane = screen * mix(hole, 0.48, mist);
	}

	// The room behind the glass
	float lit = step(1.0 - lit_share, hash(vec2(floor(cell.x / lit_run), cell.y) + 11.0));
	vec3 ray = -vec3(dot(VIEW, ray_across), dot(VIEW, ray_up), dot(VIEW, ray_out));
	ray.z = min(ray.z, -0.02);
	vec3 room = vec3(grid, -deep);
	vec3 far = vec3(ray.x > 0.0 ? room.x : 0.0, ray.y > 0.0 ? room.y : 0.0, room.z);
	vec3 reach = (far - vec3(p, 0.0)) / (ray + vec3(1e-5));
	if (homes < 0.01) reach.x = 1e6; // offices and halls have no walls between the windows
	float hit = min(reach.x, min(reach.y, reach.z));
	vec3 at = vec3(p, 0.0) + ray * hit;
	float h2 = hash(cell + 27.0);
	float h3 = hash(cell + 41.0);
	vec3 paper = mix(vec3(0.72, 0.71, 0.66), mix(mix(vec3(0.75, 0.58, 0.36), vec3(0.62, 0.70, 0.60), h2), vec3(0.80, 0.74, 0.66), step(0.6, h3)), homes);
	vec3 surface = hit == reach.z ? paper : (hit == reach.y ? (ray.y > 0.0 ? vec3(0.85) : vec3(0.30, 0.18, 0.10)) : paper * 0.8);
	if (hit == reach.z && abs(at.x - grid.x * (0.25 + 0.5 * h2)) < 0.5 && at.y < 2.0) surface *= 0.35;
	vec3 bulb = vec3(grid.x * 0.5, grid.y - 0.35, -deep * 0.47);
	float things = texture(noise, vec2(at.x + UV.x - p.x, at.z * 0.5) * 0.07).r;
	float shine = max(1.0 / (0.35 + dot(at - bulb, at - bulb) * 0.55), hall * (0.45 + 0.75 * clamp(at.y / grid.y, 0.0, 1.0)) * mix(0.7, 1.2, smoothstep(0.3, 0.7, things)));
	vec3 light = mix(vec3(1.0, 0.60, 0.26), vec3(1.0, 0.80, 0.55), h3);
	light = mix(office_light, mix(light, vec3(0.72, 0.86, 1.0), step(0.88, h2)), homes);
	vec3 inside = surface * light * shine;
	float open_width = mix(0.15, 0.95, hash(cell + 63.0));
	float cloth = smoothstep(open_width - 0.05, open_width, abs(q.x) / half_size.x);
	inside = mix(inside, light * mix(vec3(0.75, 0.42, 0.25), vec3(0.85, 0.80, 0.70), h2) * (0.72 + 0.28 * sin(p.x * 46.0 + h2 * 20.0)) * 0.62, cloth * homes * 0.92);
	vec3 rooms = pow(inside, vec3(1.35)) * lit * mix(0.45, 1.25, h2);
	float share = blank * 4.0 * half_size.x * half_size.y / (grid.x * grid.y);
	vec3 blur = light * lit_share * share * 0.30;
	pane = mix(pane, share, melt);

	ALBEDO = mix(colour, glass, pane);
	float faint = pow(1.0 - max(dot(VIEW, NORMAL), 0.0), 2.0);
	EMISSION = mix(rooms * pane, blur, melt) * lamps + pane * sheen * vec3(0.9, 0.75, 0.70) * (0.25 + faint);
	ROUGHNESS = mix(0.86, 0.10, pane);
	SPECULAR = mix(0.3, 0.6, pane);
	float rise = local.y - lamp.x;
	float beam = step(-0.3, rise) * (0.12 + 0.88 * exp(-max(rise, 0.0) / flood_tall));
	EMISSION += colour * (1.0 - pane * 0.93) * flood_tint * lamp.y * beam;
#ifdef FAR
	EMISSION *= through_haze(VERTEX, local.y);
	if (melted(VERTEX, FRAGCOORD.xy)) discard;
#endif
}
