// Gemeinsame Oberflächen-Texturen des Zentralamts (Detail- und Normal-Texture2DArray).
// Die Detailkarte multipliziert die Grundfarbe (0,5 = unverändert), damit die Palette aus dem
// Heist-Guide erhalten bleibt. A der Detailkarte verschiebt die Rauheit.
// Ebenen: 0 lackiert, 1 Eiche, 2 Holz dunkel, 3 Dielen, 4 Putz, 5 Backstein, 6 Sandstein,
// 7 Zink, 8 Pflaster, 9 Messing, 10 Eisen, 11 Stoff, 12 Linoleum, 13 Teppichflor, 14 Laub, 15 Papier.

uniform sampler2DArray surface_detail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray surface_normal : hint_normal, filter_linear_mipmap, repeat_enable;

// Kachelgröße je Ebene in Metern.
const float SURFACE_TILE[16] = float[16](1.6, 1.0, 1.0, 2.4, 2.0, 2.2, 2.4, 2.4, 1.92, 0.5, 1.0, 0.25, 1.76, 0.3, 1.0, 0.3);
const float SURFACE_ROUGH[16] = float[16](0.62, 0.66, 0.62, 0.72, 0.93, 0.9, 0.88, 0.55, 0.9, 0.36, 0.5, 0.95, 0.4, 0.98, 0.85, 0.9);
const float SURFACE_METAL[16] = float[16](0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.55, 0.0, 0.85, 0.55, 0.0, 0.0, 0.0, 0.0, 0.0);
const float SURFACE_BUMP[16] = float[16](0.3, 0.6, 0.6, 0.9, 0.7, 1.0, 0.9, 0.7, 1.0, 0.3, 0.5, 0.6, 0.4, 0.8, 1.0, 0.2);

struct SurfaceSample {
	vec3 color;
	float roughness_offset;
	vec3 world_normal;
};

// Planare Projektion entlang der dominanten Achse der Flächennormale (Boxen sind achsparallel).
SurfaceSample surface_sample(vec3 at, vec3 normal, float layer, float tile_scale) {
	vec3 n = normalize(normal);
	vec3 an = abs(n);
	vec2 uv;
	vec3 t;
	vec3 b;
	if (an.y >= an.x && an.y >= an.z) {
		uv = at.xz;
		t = vec3(1.0, 0.0, 0.0);
		b = vec3(0.0, 0.0, -sign(n.y));
	} else if (an.x >= an.z) {
		uv = vec2(at.z * -sign(n.x), at.y);
		t = vec3(0.0, 0.0, -sign(n.x));
		b = vec3(0.0, 1.0, 0.0);
	} else {
		uv = vec2(at.x * sign(n.z), at.y);
		t = vec3(sign(n.z), 0.0, 0.0);
		b = vec3(0.0, 1.0, 0.0);
	}
	int index = clamp(int(layer + 0.5), 0, 15);
	uv /= SURFACE_TILE[index] * tile_scale;
	vec4 d = texture(surface_detail, vec3(uv, float(index)));
	vec3 nm = texture(surface_normal, vec3(uv, float(index))).xyz * 2.0 - 1.0;
	SurfaceSample s;
	s.color = d.rgb * 2.0;
	s.roughness_offset = d.a - 0.5;
	s.world_normal = normalize(n * max(nm.z, 0.2) + (t * nm.x + b * nm.y) * SURFACE_BUMP[index]);
	return s;
}
