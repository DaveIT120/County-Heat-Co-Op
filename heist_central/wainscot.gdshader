shader_type spatial;
// Lambris: Rahmenfelder 0,61 x 1,10 m mit Fase, darauf dunkle Holzmaserung.
#include "res://heist_central/surface.gdshaderinc"
uniform vec3 wood_tint : source_color = vec3(0.431,0.227,0.165);
varying vec3 world_at;
varying vec3 world_n;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_n = (MODEL_MATRIX * vec4(NORMAL,0.0)).xyz;
}

void fragment() {
	vec3 axis = normalize(world_n);
	vec2 at = vec2(abs(axis.x)>0.5 ? world_at.z : world_at.x, world_at.y);
	vec2 su = fract(vec2(at.x/0.61,at.y/1.10));
	vec2 edge = min(su,1.0-su);
	float dist = min(edge.x,edge.y);
	float shade = 0.82+0.21*smoothstep(0.035,0.105,dist);
	float bevel = smoothstep(0.058,0.082,dist)-smoothstep(0.084,0.107,dist);
	SurfaceSample s = surface_sample(world_at, world_n, 2.0, 1.0);
	ALBEDO = wood_tint*s.color*(shade+bevel*0.19);
	ROUGHNESS = clamp(0.66+s.roughness_offset*0.6,0.2,1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(s.world_normal, 0.0)).xyz);
}
