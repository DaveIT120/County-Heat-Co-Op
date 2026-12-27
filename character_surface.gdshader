shader_type spatial;
render_mode cull_disabled;
// Figuren mit Stofftexturen (Haut, Haar, Baumwolle, Denim, Wolle, Leder, Nylon, Gummi, Strick).
// Projektion im Objektraum der jeweiligen Box (in Metern), damit nichts „schwimmt“, wenn sich die Figur
// bewegt. Quelle der Texturen: art/blender/make_character_textures.py.
// - Zusammengefasste Figuren (MultiMesh): Farbe aus der Instanzfarbe, Ebene im Alphakanal (/255).
// - Einzelteile (Spielerfigur, Zwischensequenzen): Farbe aus "tint", Ebene aus "layer".

uniform sampler2DArray char_detail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray char_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool from_instance = true;
// Händler (merchant_rig.gd): Farbe und Stoff je Eckpunkt, Ebenen 20 Metall, 30 lackiert, 40 leuchtend.
uniform bool srgb_vertex = false;
uniform vec3 tint : source_color = vec3(1.0);
uniform float layer = 0.0;
uniform float metallic_value = 0.0;
uniform float roughness_value = 0.75;

const float TILE[10] = float[10](0.45, 0.3, 0.09, 0.07, 0.11, 0.12, 0.12, 0.14, 0.1, 0.09);
const float BUMP[10] = float[10](0.15, 0.05, 0.5, 0.3, 0.45, 0.3, 0.3, 0.35, 0.2, 0.5);
// Wie stark die Detailtextur die Grundfarbe verändert (1 = voll).
const float CONTRAST[10] = float[10](0.5, 0.35, 1.0, 0.6, 0.9, 0.6, 0.45, 0.7, 0.5, 0.8);
const float ROUGH[10] = float[10](-1.0, 0.62, 0.55, 0.85, 0.82, 0.8, 0.42, 0.7, 0.66, 0.9);

varying vec3 local_at;
varying vec3 local_n;
varying vec3 base_color;
varying float base_layer;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_at = VERTEX * scale;
	local_n = NORMAL;
	if (from_instance) {
		// Wie die bisherige Box-Zusammenfassung: Instanzfarbe ohne sRGB-Umrechnung.
		base_color = srgb_vertex ? pow(COLOR.rgb, vec3(1.45)) : COLOR.rgb;
		base_layer = floor(COLOR.a * 255.0 + 0.5);
	} else {
		base_color = tint;
		base_layer = layer;
	}
}

void fragment() {
	vec3 n = normalize(local_n);
	vec3 an = abs(n);
	vec2 uv;
	vec3 t;
	vec3 b;
	if (an.y >= an.x && an.y >= an.z) {
		uv = local_at.xz;
		t = vec3(1.0, 0.0, 0.0);
		b = vec3(0.0, 0.0, -sign(n.y));
	} else if (an.x >= an.z) {
		uv = vec2(local_at.z * -sign(n.x), local_at.y);
		t = vec3(0.0, 0.0, -sign(n.x));
		b = vec3(0.0, 1.0, 0.0);
	} else {
		uv = vec2(local_at.x * sign(n.z), local_at.y);
		t = vec3(sign(n.z), 0.0, 0.0);
		b = vec3(0.0, 1.0, 0.0);
	}
	int index = base_layer < 9.5 ? int(base_layer + 0.5) : 0;
	uv /= TILE[index];
	vec4 d = texture(char_detail, vec3(uv, float(index)));
	vec3 nm = texture(char_normal, vec3(uv, float(index))).xyz * 2.0 - 1.0;
	ALBEDO = base_color * mix(vec3(1.0), d.rgb * 2.0, CONTRAST[index]);
	float rough = ROUGH[index] >= 0.0 ? ROUGH[index] : roughness_value;
	ROUGHNESS = clamp(rough + (d.a - 0.5) * 0.8, 0.05, 1.0);
	METALLIC = metallic_value;
	if (base_layer > 39.0) {
		EMISSION = base_color * 1.7;
	} else if (base_layer > 29.0) {
		ROUGHNESS = 0.18;
	} else if (base_layer > 19.0) {
		METALLIC = 0.55;
		ROUGHNESS = 0.32;
	}
	vec3 object_normal = normalize(n * max(nm.z, 0.2) + (t * nm.x + b * nm.y) * BUMP[index]);
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(object_normal, 0.0))).xyz);
}
