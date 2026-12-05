shader_type spatial;

varying vec3 world_pos;
uniform sampler2D road_atlas : filter_linear, repeat_disable;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float variation = sin(p.x * 0.057 + sin(p.y * 0.081)) * cos(p.y * 0.029);
	vec3 meadow = mix(vec3(0.13, 0.23, 0.11), vec3(0.34, 0.36, 0.16), 0.5 + 0.5 * variation);
	float trail_x = 42.0 * sin(p.y * 0.005) + 10.0 * sin(p.y * 0.019);
	float distance_to_trail = abs(p.x - trail_x);
	float dirt = 1.0 - smoothstep(2.4, 3.8, distance_to_trail + 0.4 * sin(p.y * 0.7));
	vec3 ground = mix(meadow, vec3(0.35, 0.27, 0.17), dirt);
	vec3 road = texture(road_atlas, (p + vec2(2048.5)) / 4096.0).rgb;
	float grain = sin(p.x * 2.3) * cos(p.y * 1.7) * 0.009 / (1.0 + length(fwidth(p)));
	ground = mix(ground, vec3(0.35, 0.32, 0.24) + variation * 0.025, road.b);
	vec2 joints = abs(mod(p, 2.4) - 1.2);
	float joint = 1.0 - smoothstep(0.015, 0.05 + length(fwidth(p)), min(joints.x, joints.y));
	ground = mix(ground, vec3(0.53, 0.51, 0.47) - 0.07 * joint, road.b * min(1.0, road.g * 2.0));
	vec2 uv = (p + vec2(2048.5)) / 4096.0;
	float curb = max(max(texture(road_atlas, uv+vec2(0.00024,0)).r, texture(road_atlas, uv-vec2(0.00024,0)).r),
		max(texture(road_atlas, uv+vec2(0,0.00024)).r, texture(road_atlas, uv-vec2(0,0.00024)).r));
	ground = mix(ground, vec3(0.65,0.63,0.57), curb * road.b * road.g);
	ground = mix(ground, vec3(0.065, 0.074, 0.079) + grain, smoothstep(0.05, 0.95, road.r));
	ALBEDO = mix(ground, vec3(0.75, 0.62, 0.32), smoothstep(0.5, 0.95, road.g));
	float paint = road.r * road.b;
	float aa = clamp(fwidth(paint), 0.035, 0.45);
	ALBEDO = mix(ALBEDO, vec3(0.69,0.68,0.61), smoothstep(0.5-aa,0.5+aa,paint));
	ROUGHNESS = 1.0;
}
