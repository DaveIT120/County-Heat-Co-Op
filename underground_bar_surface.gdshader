shader_type spatial;
render_mode cull_disabled;
// Verfugte Flächen der Untergrund-Bar (0 Backstein, 1 Dielen, 2 Fliesen). Fugenraster wie bisher,
// darüber die Blender-Detailtexturen des Zentralamts (Backstein, Dielen, Linoleum/Glasur).
#include "res://heist_central/surface.gdshaderinc"

uniform vec4 tint : source_color;
uniform vec4 joints : source_color;
uniform vec2 size_m;
uniform int pattern;
varying vec3 surface_pos;
varying vec3 face_normal;

void vertex() {
	surface_pos = VERTEX;
	face_normal = NORMAL;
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
	// Je Stein/Diele/Fliese eigener Ausschnitt der Detailtextur.
	// Godot 4.3 versteht verschachtelte ?: hier nicht, darum ausgeschrieben.
	float layer = 12.0;
	if (pattern == 0) {
		layer = 6.0;
	} else if (pattern == 1) {
		layer = 3.0;
	}
	vec3 shifted = surface_pos + vec3(grain * 3.7, grain * 1.3, grain * 5.1);
	SurfaceSample s = surface_sample(shifted, face_normal, layer, 0.5);
	float face = edge_mix.x * edge_mix.y;
	ALBEDO = mix(joints.rgb * 0.85, tint.rgb * variation * mix(vec3(1.0), s.color, 0.85), face);
	float base_rough = pattern == 2 ? 0.42 : 0.82;
	ROUGHNESS = clamp(base_rough + s.roughness_offset * 0.6 + (1.0 - face) * 0.15, 0.05, 1.0);
	vec3 n = normalize(mix(face_normal, s.world_normal, face));
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(n, 0.0))).xyz);
}
