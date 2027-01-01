shader_type spatial;
render_mode cull_disabled;
// Outside of a downloaded car model: its own pictures, with the paint changed to
// the colour this car was given, road grime low down and snow on top.

instance uniform vec3 own_paint : instance_index(0) = vec3(0.0); // black keeps the model's colour
instance uniform vec2 own_whip : instance_index(1) = vec2(0.0); // how far the tip of the aerial is bent, to the right and to the back: see Whip
uniform vec4 whip = vec4(0.0); // its foot, and how long it is; none if 0
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white; // green rough, blue metal
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tone : source_color = vec4(1.0);
uniform vec3 factory = vec3(0.0); // the paint's colour in the picture; black if this is not paint
uniform float rough = 1.0;
uniform float metal = 1.0;
uniform float cover = 0.3; // how much of the car snow has settled on
uniform float soiled = 1.0; // how much of the road sticks to it
uniform float age = 0.0; // what the years have done, 0 to 1. Only for our own models: it needs their edges in COLOR.r
uniform float gnaws = 1.0; // how much of that is rust on its edges, and how black it is
uniform float chromed = 0.0; // 1 if this is chrome and not paint
uniform vec3 axles = vec3(0.0); // where the front and the rear wheels are along the car, and how high
uniform vec3 other = vec3(1.0); // one panel was painted again, not quite in the same colour
uniform int other_panel = -1; // its number, as tools/car/into_game.py wrote it in green
uniform vec4 sprayed = vec4(0.0); // somebody painted this part from a can, matt: its colour, and 1
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 world_normal;
varying vec3 local;
varying vec3 local_normal;
varying float edge;
varying float panel;
varying float bare; // how much of its paint an accident took, 0 to 1 (tools/car/blender/damage.py)
varying flat vec3 paint;

// The noise laid on from the side, from above and from ahead, whichever way the metal faces.
float cloud(vec3 at, vec3 share, float often) {
	return texture(noise, at.zy * often + 0.13).r * share.x + texture(noise, at.zx * often + 0.57).r * share.y + texture(noise, at.xy * often + 0.31).r * share.z;
}

vec4 dice(vec2 at) { // four random numbers for a field of a grid (Hoskins, "Hash without sine")
	vec4 p = fract(at.xyxy * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p += dot(p, p.wzxy + 33.33);
	return fract((p.xxyz + p.yzzw) * p.zywx);
}

// Single spots on a grid, no two alike: how deep inside one we are, 0 to 1. `share` is how many fields have one.
float spots(vec2 at, float field, float share, float ragged) {
	vec4 luck = dice(floor(at / field));
	vec2 off = fract(at / field) - 0.3 - 0.4 * luck.xy;
	off.x *= 0.7 + 0.6 * fract(luck.z * 17.0);
	float wide = 0.06 + 0.25 * luck.w * luck.w;
	return step(luck.z, share) * clamp(1.0 - (length(off) + ragged * wide) / wide, 0.0, 1.0);
}

// Which way metal that was never quite flat, and has been leaned on for forty winters, points off its true direction.
vec3 waves(vec3 at) {
	vec3 a = vec3(cos(dot(at, vec3(7.1, 11.3, 9.7)) + 1.0), cos(dot(at, vec3(-5.3, 13.9, 6.1)) + 2.2), cos(dot(at, vec3(12.7, 4.1, -8.3)) + 0.4));
	vec3 b = vec3(cos(dot(at, vec3(19.0, -14.0, 23.0))), cos(dot(at, vec3(-17.0, 21.0, 15.0)) + 1.7), cos(dot(at, vec3(13.0, 25.0, -19.0)) + 0.9));
	return a * 0.011 + b * 0.007;
}

// Dents of a palm's width from car parks and snow shovels: middle, and how wide. They only bend the light.
const vec4 DENTS[7] = { vec4(0.78, 0.70, 0.52, 0.075), vec4(-0.79, 0.62, -0.30, 0.060), vec4(-0.78, 0.74, 1.62, 0.085), vec4(0.30, 0.85, -1.62, 0.070),
	vec4(-0.22, 0.90, -1.25, 0.055), vec4(0.76, 0.58, -1.72, 0.065), vec4(0.24, 0.86, 1.72, 0.060) };

vec3 dents(vec3 at) {
	vec3 lean = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		vec3 off = at - DENTS[i].xyz;
		float far = length(off) / DENTS[i].w;
		lean -= off / DENTS[i].w * smoothstep(1.0, 0.35, far) * 0.085;
	}
	return lean;
}

void vertex() {
	local_normal = NORMAL;
	edge = COLOR.r;
	panel = COLOR.g;
	bare = COLOR.b;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	local = VERTEX;
	if (whip.w > 0.0) {
		vec3 up = VERTEX - whip.xyz;
		if (up.y > 0.02 && length(up.xz - vec2(0.0, up.y * 0.032)) < 0.006) { // nothing else is this close to its line
			float share = up.y / whip.w;
			share *= share * (3.0 - share) * 0.5; // as a rod bends that is held at one end
			VERTEX.xz += own_whip * share;
			VERTEX.y -= dot(own_whip, own_whip) * share * share * 0.6 / whip.w; // it gets no longer
		}
	}
	paint = sprayed.a > 0.5 ? sprayed.rgb : own_paint;
}

void fragment() {
	vec3 base = texture(colour, UV).rgb * tone.rgb;
	float is_paint = step(0.01, factory.r + factory.g + factory.b);
	if (is_paint > 0.5 && paint.r + paint.g + paint.b > 0.001) {
		vec3 share = base / max(factory, vec3(0.002)); // not more, or a car whose red has hardly any blue in it stays half red under every other paint
		float clean = smoothstep(0.30, 0.85, min(share.r, min(share.g, share.b)));
		base = mix(min(base, vec3(0.10, 0.09, 0.08) + base * 0.35), paint * min(share, vec3(1.15)), clean);
	}
	vec3 made = texture(finish, UV).rgb;
	float dull = 0.0;
	float rust = 0.0;
	if (age > 0.0) {
		vec3 facing = normalize(local_normal);
		vec3 share = pow(abs(facing), vec3(6.0));
		share /= share.x + share.y + share.z;
		vec2 flat_ = share.x > 0.5 ? local.zy : (share.y > 0.5 ? local.zx : local.xy + 7.0);
		float wide = cloud(local, share, 0.31);
		float close = cloud(local, share, 9.0);
		float ragged = (texture(noise, flat_ * 23.0).r - 0.5) * 1.5;
		// Where water, salt and stones get at it.
		vec2 hub = vec2(local.z - (local.z < 0.0 ? axles.x : axles.y), local.y - axles.z);
		float side = step(0.5, abs(local.x)) * share.x;
		float arch = smoothstep(0.070, 0.0, length(hub) - 0.335) * side * step(-0.16, hub.y);
		float thrown = smoothstep(0.62, 0.36, hub.x) * step(0.0, hub.x) * smoothstep(0.62, 0.30, local.y) * side; // behind a wheel
		float low = smoothstep(0.40, 0.25, local.y);
		float nose = smoothstep(-1.45, -1.90, local.z) * (1.0 - 0.6 * share.x);
		if (chromed < 0.5) {
			float again = 1.0 - step(0.5, abs(panel * 255.0 - float(other_panel)));
			base *= mix(vec3(1.0), other, again);
			// The sun has bleached what faces it, and the paint there has gone to chalk.
			float bleached = clamp(max(facing.y, 0.0) * 1.1 + 0.16 + (wide - 0.5) * 0.7, 0.0, 1.0) * (1.0 - 0.5 * again) * age;
			float grey = dot(base, vec3(0.3, 0.55, 0.15));
			base = mix(base, base * 0.93 + vec3(grey * 0.22 + 0.012) * vec3(1.2, 1.0, 0.92), bleached);
			base *= 1.0 + (wide - 0.5) * 0.16 * age;
			dull = bleached * 0.8 + 0.12 * age;
			// Rust comes through at folded edges, round the arches and along the sills, as blisters with a brown ring.
			float eaten = gnaws * clamp(edge * 0.45 + arch * arch * 0.9 + low * 0.55 + (wide - 0.5) * 0.5 * (edge + arch + low), 0.0, 1.0);
			float blister = max(spots(flat_, 0.030, eaten * 1.0 * age, ragged), spots(flat_ + 3.7, 0.013, eaten * 0.9 * age, ragged));
			float gnawed = smoothstep(0.80, 0.86, close * 0.62 + eaten * 0.50 * (0.4 + age));
			float rusty = max(smoothstep(0.18, 0.34, blister), gnawed);
			float ring = max(smoothstep(0.0, 0.22, blister), smoothstep(0.71, 0.84, close * 0.62 + eaten * 0.50 * (0.4 + age)));
			// Stones take the paint off in small chips, down to the primer, and the deep ones have rusted.
			float hit = clamp(0.025 + nose * 0.34 + thrown * 0.30 + arch * 0.15 + edge * 0.06, 0.0, 1.0) * age;
			float chip = max(smoothstep(0.10, 0.25, spots(flat_ + 1.3, 0.017, hit, ragged * 0.6)), smoothstep(0.10, 0.25, spots(flat_ + 5.1, 0.0065, hit * 0.9, 0.0)));
			// Rusty water runs down from it.
			float run = smoothstep(0.58, 0.85, texture(noise, vec2((local.z + local.x) * 6.0, local.y * 0.30)).r) * (1.0 - share.y) * clamp(arch + low * 0.5 + nose * 0.25 + edge * 0.3, 0.0, 1.0);
			// Somebody once walked past with a key.
			float key = smoothstep(0.0010, 0.0004, abs(local.y - 0.715 - 0.012 * sin(local.z * 5.0) - 0.004 * sin(local.z * 23.0))) * step(0.6, local.x) * smoothstep(-0.62, -0.40, local.z) * smoothstep(0.66, 0.50, local.z);
			base = mix(base, base * vec3(0.60, 0.42, 0.30) + vec3(0.040, 0.016, 0.005), max(ring * 0.65, run * 0.35 * age));
			base = mix(base, mix(vec3(0.16, 0.13, 0.115), vec3(0.060, 0.024, 0.012), step(0.45, dice(floor((flat_ + 1.3) / 0.017)).x)), chip * 0.85);
			base = mix(base, vec3(0.20, 0.17, 0.15), key * 0.7 * age);
			base = mix(base, mix(mix(vec3(0.110, 0.040, 0.014), vec3(0.028, 0.011, 0.007), gnaws), vec3(0.135, 0.044, 0.013), smoothstep(0.35, 0.72, texture(noise, flat_ * 14.0).r)), rusty);
			rust = max(rusty, chip * 0.6);
			dull = max(dull, max(ring * 0.7, rust));
			dull = max(dull, sprayed.a * 0.9);
			// Where the metal was bent hard or scraped: a pale line of primer, old filler that crumbles, and rust in the middle of it.
			if (bare > 0.02) {
				float torn = bare + (close - 0.5) * 0.75 + (texture(noise, flat_ * 31.0).r - 0.5) * 0.30;
				float primer = smoothstep(0.40, 0.45, torn);
				float filler = smoothstep(0.47, 0.52, torn);
				float grain = texture(noise, flat_ * 17.0 + 0.4).r;
				float deep = smoothstep(0.70, 0.98, torn + (grain - 0.5) * 0.7);
				base = mix(base, vec3(0.23, 0.17, 0.14), primer * 0.8);
				base = mix(base, mix(vec3(0.270, 0.150, 0.058), vec3(0.165, 0.076, 0.028), smoothstep(0.3, 0.7, grain)), filler);
				base = mix(base, mix(vec3(0.066, 0.028, 0.014), vec3(0.190, 0.066, 0.018), smoothstep(0.40, 0.70, texture(noise, flat_ * 11.0).r)), deep * filler);
				rust = max(rust, filler);
				dull = max(dull, primer);
			}
			NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (waves(local) + dents(local)) * age * 1.4);
		} else {
			// Pitted chrome: pinholes with a brown bloom round them, most where salt water dries.
			float often = clamp(0.10 + low * 0.25 + nose * 0.22 + smoothstep(1.6, 1.9, local.z) * 0.20 + (wide - 0.5), 0.02, 0.75) * age;
			float pin = max(spots(flat_, 0.019, often * 0.7, ragged * 0.7), spots(flat_ + 2.9, 0.008, often, 0.0));
			base = mix(base, vec3(0.20, 0.095, 0.040), smoothstep(0.0, 0.25, pin) * 0.6);
			base = mix(base, vec3(0.060, 0.022, 0.010), smoothstep(0.25, 0.45, pin));
			rust = smoothstep(0.15, 0.45, pin);
			dull = clamp((wide - 0.40) * 0.9, 0.0, 0.5) * age;
		}
	}
	float big = texture(noise, local.zy * 0.45 + paint.rg * 9.0 + local.x * 0.2).r;
	float fine = texture(noise, local.zy * 2.7 + local.x).r;
	float up = normalize(world_normal).y * (FRONT_FACING ? 1.0 : -1.0);
	float lying = texture(noise, local.xz * 0.6 + paint.gb * 5.0).r; // by its place on the car: one on the map runs through the snow as the car drives, and flickers
	float snow = smoothstep(1.02 - cover, 1.12 - cover, up * 0.85 + (lying - 0.5) * 0.35 + (fine - 0.5) * 0.12) * step(0.15, up);
	float grime = smoothstep(0.80, 0.22, local.y + (big - 0.5) * 0.5) * (0.35 + 0.5 * fine) * soiled;
	base = mix(base, vec3(0.115, 0.108, 0.100), grime * 0.75);
	ALBEDO = mix(base, vec3(0.74, 0.77, 0.82) * (0.9 + 0.2 * fine), snow);
	ROUGHNESS = mix(mix(mix(clamp(made.g * rough, 0.12, 1.0), 0.72, max(dull * (chromed > 0.5 ? 0.35 : 0.8), rust)), 0.88, grime), 0.9, snow);
	METALLIC = made.b * metal * (1.0 - max(max(grime, snow), rust));
	SPECULAR = mix(0.5, 0.3, snow);
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - snow;
	CLEARCOAT = is_paint * (1.0 - snow) * (1.0 - grime) * (1.0 - dull) * 0.6;
	CLEARCOAT_ROUGHNESS = 0.10;
}
