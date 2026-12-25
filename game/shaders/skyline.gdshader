shader_type sky;
// The far city: pictures on round walls at different distances. The car moves
// inside them, so near ones slide past far ones. Being the sky they are behind
// everything, snow, smoke and lamp light in the air included. See town/skyline.gd.

uniform sampler2DArray pictures : filter_linear_mipmap, repeat_enable; // light in rgb, a wall in alpha; the ground is at the bottom
uniform sampler2D towers : filter_linear_mipmap, repeat_disable; // the few that stand at a real place
uniform sampler2D state : filter_nearest; // moves every frame; a picture, because setting a uniform would redraw the light of the sky each time
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

uniform vec4 walls[4]; // radius, times the picture goes round, haze in front of it, strength of its lights; the nearest first
uniform vec4 spots[4]; // of the towers: x, z, width and height in metres
uniform vec4 cells[4]; // and where their pictures are
uniform vec2 spot_look[4]; // haze in front of them, strength of their lights
uniform int spot_count = 0;

uniform vec3 top : source_color = vec3(0.010, 0.011, 0.020);
uniform vec3 horizon : source_color = vec3(0.040, 0.028, 0.026);
uniform vec3 below : source_color = vec3(0.030, 0.019, 0.015);
uniform vec3 bottom : source_color = vec3(0.010, 0.008, 0.008);
uniform vec3 haze : source_color = vec3(0.036, 0.027, 0.028); // colour of the map's fog
uniform float haze_light = 0.8;
uniform float veil = 0.65; // how much of the open sky it covers
uniform vec3 dark : source_color = vec3(0.016, 0.014, 0.016); // walls without lights
uniform vec3 glow : source_color = vec3(1.0, 0.72, 0.48); // the city on the clouds
uniform float glowing = 0.012;
uniform float clear_at = 90.0; // the haze gets thinner upwards; at this height a third of it is left

const float WIDE = 4096.0; // dots round one picture
const float TALL = 256.0;

vec3 open_sky(float up) {
	float t = 1.0 - pow(1.0 - clamp(asin(clamp(abs(up), 0.0, 1.0)) / (PI * 0.5), 0.0, 1.0), up >= 0.0 ? 4.0 : 50.0);
	return up >= 0.0 ? mix(horizon, top, t) : mix(below, bottom, t);
}

// Share of the light that gets through haze this thick from a point this high.
float through(float thick, float high) {
	float h = max(high, 1.0) / clear_at;
	return exp(-thick * (1.0 - exp(-h)) / h);
}

// The haze in front of far things, drifting by.
float patches(vec2 way, vec2 eye, float clock, float seed) {
	float a = textureLod(noise, way * 0.13 + eye * 0.00016 + vec2(clock * 0.0011, seed), 2.0).r;
	float b = textureLod(noise, way * 0.31 + eye * 0.00031 - vec2(seed, clock * 0.0017), 2.0).r;
	return 0.6 * a + 0.4 * b;
}

vec4 picture(int i, vec4 drum, vec2 eye, vec2 way, float rise, float dot_angle, out float high) {
	float radius = walls[i].x;
	vec2 off = eye - drum.xy;
	float along = dot(off, way);
	float far = sqrt(max(along * along + radius * radius - dot(off, off), 0.0)) - along;
	vec2 hit = off + way * far;
	high = rise * far;
	float dot_size = TAU * radius / (walls[i].y * WIDE); // metres
	vec2 at = vec2(atan(hit.y, hit.x) / TAU * walls[i].y + drum.z, 1.0 - high / (dot_size * TALL));
	float lod = log2(max(dot_angle * far / dot_size, 1.0)) + float(i) * 0.25; // softer further away
	vec4 found = textureLod(pictures, vec3(at.x, max(at.y, 0.004), float(i)), lod);
	return found * step(0.004, at.y);
}

void sky() {
	vec3 colour = open_sky(EYEDIR.y);
	if (!AT_CUBEMAP_PASS) {
		vec3 mist = haze * haze_light;
		colour = mix(colour, mist, veil);
		vec4 car = texelFetch(state, ivec2(0), 0); // x, z, clock
		float flat_long = length(EYEDIR.xz);
		vec2 way = EYEDIR.xz / max(flat_long, 0.001);
		float rise = EYEDIR.y / max(flat_long, 0.001);
		float dot_angle = max(length(dFdx(EYEDIR)), length(dFdy(EYEDIR)));
		if (rise > 0.0 && rise < 0.9) {
			// Light of the city on the clouds, brighter where more of it is.
			float bright = 0.35 + 1.3 * patches(way, car.xy, car.z, 0.7);
			for (int i = 0; i < spot_count; i++) {
				vec2 to = normalize(spots[i].xy - car.xy);
				bright += 1.6 * spots[i].w / 400.0 * exp(-(1.0 - dot(to, way)) * 26.0);
			}
			colour += glow * glowing * bright * exp(-rise * 7.0);
		}
		// As high as houses reach at the end of the view there is nothing but the haze they vanish in.
		colour = mix(colour, mist, exp(-max(rise - 0.04, 0.0) * 17.0));
		if (rise > 0.0 && rise < 0.30) {
			vec3 cold = colour; // what walls fade into
			float body = smoothstep(0.025, 0.12, rise); // low down a wall is no darker than the haze before it
			for (int i = 3; i >= 0; i--) {
				if (i == 2) { // the towers with a real place stand between the last two walls
					for (int k = 0; k < spot_count; k++) {
						vec2 to = spots[k].xy - car.xy;
						float away = length(to);
						to /= away;
						float ahead = dot(to, way);
						if (ahead < 0.9) continue;
						vec2 at = vec2(way.y * to.x - way.x * to.y, rise) / ahead * away; // metres on a board that faces the car
						vec2 uv = vec2(at.x / spots[k].z + 0.5, 1.0 - at.y / spots[k].w);
						if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0) continue;
						uv = cells[k].xy + uv * cells[k].zw;
						float lod = log2(max(dot_angle * away * cells[k].z * float(textureSize(towers, 0).x) / spots[k].z, 1.0));
						vec4 found = textureLod(towers, uv, lod + 0.3);
						vec3 round_it = textureLod(towers, uv, lod + 3.2).rgb;
						float seen = through(spot_look[k].x * (0.35 + 1.9 * patches(way, car.xy, car.z, 0.31)), at.y);
						float red = step(found.g * 4.0, found.r) * step(0.002, found.r);
						found.rgb *= mix(1.0, 0.25 + 1.2 * smoothstep(-0.2, 0.5, sin(car.z * 2.4 + floor(uv.x * 14.0) * 1.7)), red);
						colour = mix(colour, mix(cold, dark, seen * body), found.a);
						colour += (found.rgb + round_it * 0.7) * spot_look[k].y * seen;
					}
				}
				vec4 now = texelFetch(state, ivec2(1 + i * 2, 0), 0);
				vec4 old = texelFetch(state, ivec2(2 + i * 2, 0), 0);
				float high;
				vec4 found = picture(i, now, car.xy, way, rise, dot_angle, high);
				if (now.w < 0.999) {
					float other;
					found = mix(picture(i, old, car.xy, way, rise, dot_angle, other), found, now.w);
				}
				float thick = walls[i].z * (0.55 + 0.9 * patches(way, car.xy, car.z, float(i) * 0.17));
				float seen = through(thick, high);
				colour = mix(colour, mix(cold, dark, seen * body), found.a);
				colour += found.rgb * walls[i].w * seen;
			}
		}
	}
	COLOR = colour;
}
