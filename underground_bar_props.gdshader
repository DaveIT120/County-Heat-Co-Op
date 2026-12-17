shader_type spatial;
render_mode cull_disabled;
// Zweiseitige Kopie von heist_central/surface.gdshader für die Untergrund-Bar (dünne Platten, Fächer).
// Texturierte Oberfläche für das Zentralamt.
// - Zusammengefasste Boxen (MultiMesh): Farbe aus der Instanzfarbe, Ebene im Alphakanal (0..15)/255.
// - Blender-Modelle: Farbe aus "tint", Ebene aus "layer", Projektion im Objektraum (bewegte Teile).
#include "res://heist_central/surface.gdshaderinc"

uniform bool from_instance = true;
uniform vec3 tint : source_color = vec3(1.0);
uniform float layer = 0.0;
uniform bool object_space = false;
uniform float tile_scale = 1.0;
uniform float metallic_override = -1.0;
uniform float roughness_override = -1.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

varying vec3 surface_at;
varying vec3 surface_n;
varying vec3 surface_color;
varying float surface_layer;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	if (object_space) {
		surface_at = VERTEX;
		surface_n = NORMAL;
	} else {
		surface_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		surface_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	}
	if (from_instance) {
		// Wie die bisherige Box-Zusammenfassung: Instanzfarbe ohne sRGB-Umrechnung (gleiche Helligkeit wie vorher).
		surface_color = COLOR.rgb;
		surface_layer = floor(COLOR.a * 255.0 + 0.5);
	} else {
		surface_color = tint;
		surface_layer = layer;
	}
}

void fragment() {
	SurfaceSample s = surface_sample(surface_at, surface_n, surface_layer, tile_scale);
	int index = clamp(int(surface_layer + 0.5), 0, 15);
	ALBEDO = surface_color * s.color;
	float rough = roughness_override >= 0.0 ? roughness_override : SURFACE_ROUGH[index];
	ROUGHNESS = clamp(rough + s.roughness_offset * 0.6, 0.04, 1.0);
	METALLIC = metallic_override >= 0.0 ? metallic_override : SURFACE_METAL[index];
	vec3 wn = s.world_normal;
	if (object_space) {
		wn = (MODEL_MATRIX * vec4(wn, 0.0)).xyz;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = emission_color * emission_energy;
}
