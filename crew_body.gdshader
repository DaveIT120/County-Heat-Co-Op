shader_type spatial;
// Blender-Körperteile der Figuren (models/crew_body.glb, crew_body_rig.gd): ein Mesh je Gelenk,
// die Vertexfarbe (R × 255) sagt, welcher Farbplatz der Figur gilt (Haut, Oberteil, Hose …).
// Je Platz Farbe, Stoffebene und Metallanteil als Uniform-Arrays. Stoffe wie character_surface.gdshader.
// Projektion im Objektraum der jeweiligen Box (in Metern), damit nichts „schwimmt“, wenn sich die Figur
// bewegt. Quelle der Texturen: art/blender/make_character_textures.py.

uniform sampler2DArray char_detail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray char_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 slot_color[13] : source_color;
uniform float slot_layer[13];
uniform float slot_metal[13];
// Blut am Körper, 0 bis etwa 0.7: kantige Flecken, dazwischen rohes Fleisch (county_gore.gd).
uniform float blood = 0.0;
// Ebene einer Wand (Normale, Abstand): Was dahinter läge, wird auf sie gedrückt. 0 = aus (county_vents.gd).
uniform vec4 cut = vec4(0.0);

const float TILE[10] = float[10](0.45, 0.3, 0.09, 0.07, 0.11, 0.12, 0.12, 0.14, 0.1, 0.09);
const float BUMP[10] = float[10](0.15, 0.05, 0.5, 0.3, 0.45, 0.3, 0.3, 0.35, 0.2, 0.5);
// Wie stark die Detailtextur die Grundfarbe verändert (1 = voll).
const float CONTRAST[10] = float[10](0.5, 0.35, 1.0, 0.6, 0.9, 0.6, 0.45, 0.7, 0.5, 0.8);
const float ROUGH[10] = float[10](-1.0, 0.62, 0.55, 0.85, 0.82, 0.8, 0.42, 0.7, 0.66, 0.9);

varying vec3 local_at;
varying vec3 local_n;
varying vec3 stain_at;
varying vec3 base_color;
varying float base_layer;
varying float base_metal;

float cell(vec3 at) {
	return fract(sin(dot(floor(at), vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_at = VERTEX * scale;
	local_n = NORMAL;
	// Zusammengefasste Leichen (county_ragdoll.gd) tragen den alten Ort in UV und UV2, sonst sprängen die Flecken.
	stain_at = UV2.y > 0.5 ? vec3(UV, UV2.x) : local_at;
	if (cut.x != 0.0 || cut.z != 0.0) {
		vec3 there = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float behind = dot(there, cut.xyz) - cut.w;
		if (behind > 0.0) {
			VERTEX = (inverse(MODEL_MATRIX) * vec4(there - cut.xyz * behind, 1.0)).xyz;
		}
	}
	int slot = clamp(int(COLOR.r * 255.0 + 0.5), 0, 12);
	base_color = slot_color[slot];
	base_layer = slot_layer[slot];
	base_metal = slot_metal[slot];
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
	int index = clamp(int(base_layer + 0.5), 0, 9);
	uv /= TILE[index];
	vec4 d = texture(char_detail, vec3(uv, float(index)));
	vec3 nm = texture(char_normal, vec3(uv, float(index))).xyz * 2.0 - 1.0;
	ALBEDO = base_color * mix(vec3(1.0), d.rgb * 2.0, CONTRAST[index]);
	float rough = ROUGH[index] >= 0.0 ? ROUGH[index] : mix(0.7, 0.35, base_metal);
	ROUGHNESS = clamp(rough + (d.a - 0.5) * 0.8, 0.05, 1.0);
	METALLIC = base_metal;
	if (blood > 0.0) {
		vec3 at = stain_at + vec3(3.013, 5.021, 7.017);
		// Große Flecken mit ausgefranstem Rand, nach unten verlaufen; auf Haut weniger als auf Stoff.
		vec3 run = at * vec3(1.0, 0.55, 1.0);
		float patch_noise = cell(run / 0.115) * 0.46 + cell(run / 0.041) * 0.30 + cell(run / 0.0145) * 0.24;
		if (patch_noise < blood * (index == 1 ? 0.62 : 0.95)) {
			float tone = cell(run / 0.0145 + 19.0) * 0.6 + cell(run / 0.041 + 7.0) * 0.4;
			vec3 wet = mix(vec3(0.26, 0.010, 0.012), vec3(0.56, 0.018, 0.020), tone);
			ALBEDO = blood > 0.42 && tone > 0.86 ? vec3(0.62, 0.15, 0.19) : mix(wet, ALBEDO * vec3(0.75, 0.05, 0.05), 0.18);
			ROUGHNESS = 0.36;
			METALLIC = 0.0;
		}
	}
	vec3 object_normal = normalize(n * max(nm.z, 0.2) + (t * nm.x + b * nm.y) * BUMP[index]);
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(object_normal, 0.0))).xyz);
}
