shader_type spatial;

varying vec3 world_pos;
uniform vec2 city_half;
uniform vec2 block_size;
uniform float half_road;
uniform float sidewalk;

// Keep distant road paint and concrete joints from flickering.
float stripe(float distance_to_line, float width, float footprint) {
	return 1.0 - smoothstep(width, width + footprint, distance_to_line);
}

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
	vec2 outside = abs(p) - city_half;
	float extent = max(outside.x, outside.y);
	float aa = max(0.025, length(fwidth(p)) * 0.6);
	if (extent < half_road + sidewalk) {
		vec2 local = mod(p + city_half, block_size);
		vec2 axis = min(local, block_size - local);
		bool runs_north = axis.x < axis.y;
		float across = min(axis.x, axis.y);
		float along = runs_north ? p.y : p.x;
		float approach = max(axis.x, axis.y);
		float grain = sin(p.x * 2.3) * cos(p.y * 1.7) * 0.009 / (1.0 + aa);
		vec3 asphalt = vec3(0.068, 0.077, 0.081) + grain;
		float dash = stripe(abs(mod(along, 9.0) - 4.5), 1.9, aa);
		float paint = stripe(across, 0.08, aa) * dash * smoothstep(10.0, 13.0, approach);
		asphalt = mix(asphalt, vec3(0.86, 0.72, 0.39), paint / (1.0 + 3.0 * aa));
		float crossing = stripe(abs(approach - half_road - 2.0), 1.0, aa)
			* stripe(abs(mod(across, 1.25) - 0.625), 0.3, aa)
			* (1.0 - smoothstep(half_road - 1.0, half_road, across));
		asphalt = mix(asphalt, vec3(0.76), crossing / (1.0 + 3.0 * aa));
		vec2 joints = abs(mod(p, 2.0) - 1.0);
		float seam = stripe(min(joints.x, joints.y), 0.025, aa) / (1.0 + 6.0 * aa);
		vec3 concrete = vec3(0.48, 0.47, 0.43) - seam * 0.10;
		ground = mix(vec3(0.32, 0.30, 0.23) + variation * 0.03, concrete,
			stripe(across, half_road + sidewalk, aa));
		ground = mix(ground, asphalt, stripe(across, half_road, aa));
	}
	ALBEDO = ground;
	ROUGHNESS = 1.0;
}
