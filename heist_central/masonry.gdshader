shader_type spatial;
#include "res://heist_central/surface.gdshaderinc"
uniform vec3 tint : source_color = vec3(0.47,0.29,0.2);
varying vec3 world_at;
varying vec3 world_n;
void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_n = (MODEL_MATRIX * vec4(NORMAL,0.0)).xyz;
}
void fragment() {
	SurfaceSample s = surface_sample(world_at, world_n, 5.0, 1.0);
	ALBEDO = tint*s.color;
	ROUGHNESS = clamp(0.9+s.roughness_offset*0.5,0.4,1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(s.world_normal, 0.0)).xyz);
}
