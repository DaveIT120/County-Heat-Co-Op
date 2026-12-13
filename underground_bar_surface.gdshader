shader_type spatial;
render_mode cull_disabled;

uniform vec4 tint : source_color;
uniform vec4 joints : source_color;
uniform vec2 size_m;
uniform int pattern;
varying vec3 surface_pos;

void vertex() {
	surface_pos = VERTEX;
}

void fragment() {
	vec2 at = pattern == 1 ? surface_pos.xz : surface_pos.xy;
	vec2 tile = at / size_m;
	float row = floor(tile.y);
	if (pattern == 0) {
		tile.x += mod(row, 2.0) * 0.5;
	} else if (pattern == 1) {
		tile.x += mod(row, 3.0) * 0.31;
	}
	vec2 cell = fract(tile);
	vec2 edge = min(cell, vec2(1.0) - cell);
	vec2 feather = max(fwidth(tile), vec2(0.001));
	vec2 width = pattern == 1 ? vec2(0.010, 0.026) : vec2(0.022, 0.039);
	vec2 edge_mix = smoothstep(width, width + feather, edge);
	float grain = fract(sin(dot(floor(tile), vec2(12.9898, 78.233))) * 43758.5453);
	float variation = mix(0.80, 1.12, grain);
	ALBEDO = mix(joints.rgb, tint.rgb * variation, edge_mix.x * edge_mix.y);
	ROUGHNESS = pattern == 2 ? 0.52 : 0.82;
}
