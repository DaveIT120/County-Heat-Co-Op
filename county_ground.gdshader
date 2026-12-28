shader_type spatial;

varying vec3 world_pos;
uniform vec4 mown_bounds = vec4(0.0);
// Stadtgebiet: Pflaster statt Wiese (city_infill.gd)
uniform sampler2D city_map : filter_linear, repeat_disable;
uniform vec4 city_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D road_atlas : filter_linear, repeat_disable;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float variation = sin(p.x * 0.057 + sin(p.y * 0.081)) * cos(p.y * 0.029);
	vec3 meadow = mix(vec3(0.13, 0.23, 0.11), vec3(0.34, 0.36, 0.16), 0.5 + 0.5 * variation);
	if (p.x>=mown_bounds.x && p.y>=mown_bounds.y && p.x<mown_bounds.z && p.y<mown_bounds.w) {
		float stripe = smoothstep(0.06,0.14,abs(fract(p.y/4.0)-0.25));
		vec3 lawn = mix(vec3(0.20,0.30,0.125),vec3(0.155,0.234,0.085),0.5+0.32*variation);
		meadow = lawn*(1.0+stripe*0.05);
	}
	float trail_x = 42.0 * sin(p.y * 0.005) + 10.0 * sin(p.y * 0.019);
	float distance_to_trail = abs(p.x - trail_x);
	float dirt = 1.0 - smoothstep(2.4, 3.8, distance_to_trail + 0.4 * sin(p.y * 0.7));
	vec3 ground = mix(meadow, vec3(0.35, 0.27, 0.17), dirt);
	vec3 road = texture(road_atlas, (p + vec2(2048.5)) / 4096.0).rgb;
	// Blue-only atlas areas are construction lots. Roads and sidewalks have their own geometry.
	ALBEDO = mix(ground, vec3(0.35, 0.32, 0.24) + variation * 0.025, road.b * (1.0 - road.r) * (1.0 - smoothstep(0.1, 0.45, road.g)));
	vec2 spot = (p - city_rect.xy) / city_rect.zw;
	if (spot.x > 0.0 && spot.y > 0.0 && spot.x < 1.0 && spot.y < 1.0) {
		float town = smoothstep(0.35, 0.65, texture(city_map, spot).r);
		if (town > 0.0) {
			// Kopfsteinpflaster in versetzten Reihen, von weitem eine ruhige Fläche
			vec2 stone = vec2(p.x * 2.6 + step(1.0, mod(p.y * 3.4, 2.0)) * 0.5, p.y * 3.4);
			vec2 f = abs(fract(stone) - 0.5);
			float near = 1.0 - smoothstep(0.10, 0.45, fwidth(stone.x) + fwidth(stone.y));
			float tone = fract(sin(dot(floor(stone), vec2(12.9898, 78.233))) * 43758.5453);
			vec3 cobble = mix(vec3(0.37, 0.36, 0.34), vec3(0.50, 0.48, 0.44), mix(0.5, tone, near));
			cobble *= mix(1.0, 0.62, near * smoothstep(0.40, 0.47, max(f.x, f.y)));
			cobble *= 0.94 + 0.07 * variation;
			ALBEDO = mix(ALBEDO, cobble, town);
		}
	}
	ROUGHNESS = 1.0;
}
