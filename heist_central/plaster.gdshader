shader_type spatial;
#include "res://heist_central/surface.gdshaderinc"
uniform vec3 plaster_tint : source_color = vec3(0.914,0.851,0.753);
varying vec3 world_at;
varying vec3 world_n;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_n = (MODEL_MATRIX * vec4(NORMAL,0.0)).xyz;
}

void fragment() {
	SurfaceSample s = surface_sample(world_at, world_n, 4.0, 1.0);
	ALBEDO = plaster_tint*s.color;
	ROUGHNESS = clamp(0.94+s.roughness_offset*0.4,0.5,1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(s.world_normal, 0.0)).xyz);
}
