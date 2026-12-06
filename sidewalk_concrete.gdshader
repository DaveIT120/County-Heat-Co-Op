shader_type spatial;
render_mode cull_disabled;

uniform sampler2D road_atlas : filter_nearest, repeat_disable;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 surface = texture(road_atlas,(world_pos.xz + 2048.0) / 4096.0).rgb;
	if (surface.r > 0.26 || surface.b < 0.5 || surface.g < 0.25) {
		discard;
	}
	vec2 tile = abs(fract(world_pos.xz*0.75) - vec2(0.5));
	float seam = smoothstep(0.475,0.49,max(tile.x,tile.y));
	ALBEDO = mix(vec3(0.57,0.55,0.49),vec3(0.37,0.36,0.32), seam);
	ROUGHNESS = 0.94;
}
