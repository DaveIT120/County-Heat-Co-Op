shader_type spatial;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec2 grid = world_position.xz * vec2(0.85,1.2);
	vec2 edge = min(fract(grid),1.0-fract(grid));
	float seam = 1.0-smoothstep(0.012,0.028+max(fwidth(grid.x),fwidth(grid.y)),min(edge.x,edge.y));
	float tile = fract(sin(dot(floor(grid),vec2(12.9898,78.233)))*43758.5453);
	vec3 stone = mix(vec3(0.50,0.53,0.51),vec3(0.69,0.69,0.61),tile);
	ALBEDO = mix(stone,vec3(0.40,0.44,0.43),seam*0.72);
	ROUGHNESS = 0.79;
}
