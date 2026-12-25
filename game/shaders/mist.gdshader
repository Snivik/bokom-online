shader_type fog;
// Banks of winter mist that drift low over the streets. Lamps and headlights shine
// into them like into the rest of the air, so they glow in the colour of the light.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float thick = 0.11; // of the densest banks, per metre
uniform float tall = 1.7; // metres above the ground where a third of it is left
uniform float clear = 0.5; // the higher, the more of the street is free of it
uniform float ground = 0.0; // height of the road under the car
uniform vec2 wind = vec2(0.9, 0.35); // metres a second

void fog() {
	vec3 p = WORLD_POSITION;
	float over = max(p.y - ground + 0.5, 0.0);
	vec2 at = p.xz - wind * TIME;
	// Large banks with streets free of it in between, broken up by smaller wisps that climb and turn over.
	float bank = textureLod(noise, at * 0.0021, 1.0).r;
	float wisp = textureLod(noise, at * 0.0125 + vec2(over * 0.021, -over * 0.013 - TIME * 0.004), 1.0).r;
	float much = smoothstep(clear, clear + 0.16, bank * 0.6 + wisp * 0.4);
	// It ends softly before the light in the air does.
	float away = distance(p.xz, OBJECT_POSITION.xz);
	// Never inside the car: the air around it stays clear.
	float outside = smoothstep(3.0, 7.0, away);
	DENSITY = thick * much * exp(-over / tall) * outside * (1.0 - smoothstep(70.0, 95.0, away));
	ALBEDO = vec3(0.90, 0.94, 1.0);
}
