shader_type spatial;

varying vec3 world_pos;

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
	ALBEDO = mix(meadow, vec3(0.35, 0.27, 0.17), dirt);
	ROUGHNESS = 1.0;
}
