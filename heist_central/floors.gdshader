shader_type spatial;
// Böden und Dachflächen des Zentralamts: 0 Dielen, 1 Linoleum, 2 Backstein, 3 Zink, 4 Pflaster.
#include "res://heist_central/surface.gdshaderinc"
uniform int surface_kind;
uniform vec3 tint : source_color = vec3(0.54, 0.41, 0.31);
varying vec3 model_point;
varying vec3 model_normal;

void vertex() {
	model_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	model_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float layer = surface_kind==1 ? 12.0 : (surface_kind==2 ? 5.0 : (surface_kind==3 ? 7.0 : (surface_kind==4 ? 8.0 : 3.0)));
	SurfaceSample s = surface_sample(model_point, model_normal, layer, 1.0);
	int index = int(layer);
	ALBEDO = tint*s.color;
	ROUGHNESS = clamp(SURFACE_ROUGH[index]+s.roughness_offset*0.6,0.05,1.0);
	METALLIC = SURFACE_METAL[index];
	NORMAL = normalize((VIEW_MATRIX * vec4(s.world_normal, 0.0)).xyz);
}
