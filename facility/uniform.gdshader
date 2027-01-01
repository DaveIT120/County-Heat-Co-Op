shader_type spatial;
// Uniformen der Anlage. COLOR.r Materialplatz (0..15), .g Schatten in Fugen, .b Kante. Farben je Einheit in paint.
render_mode specular_schlick_ggx;
uniform vec3 paint[16] : source_color;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap;
uniform float camo = 0.0;
uniform float stripes = 0.0;
// Stoff, Tasche, Panzer, Kante, Metall, Licht, Glas, Haut, Haar, Gummi, Farbe, Messing, Weiß, Leder, Fleisch, Knochen
const float ROUGH[16] = {0.92, 0.88, 0.46, 0.42, 0.30, 0.5, 0.07, 0.62, 0.70, 0.66, 0.60, 0.30, 0.68, 0.55, 0.50, 0.55};
const float SHINY[16] = {0.0, 0.0, 0.18, 0.28, 0.70, 0.0, 0.10, 0.0, 0.0, 0.0, 0.0, 0.62, 0.0, 0.0, 0.0, 0.0};
const float CLOTH[16] = {1.0, 1.0, 0.10, 0.06, 0.05, 0.0, 0.0, 0.12, 0.35, 0.25, 0.30, 0.08, 0.30, 0.45, 0.30, 0.25};
const float WEAR[16] = {0.10, 0.16, 0.42, 0.50, 0.55, 0.0, 0.0, 0.0, 0.10, 0.10, 0.18, 0.45, 0.05, 0.22, 0.12, 0.10};
varying flat int slot;
uniform float blood = 0.0;
varying vec3 way;

void vertex() {
	slot = int(COLOR.r * 255.0) / 16;
	way = abs(NORMAL);
}

void fragment() {
	vec2 uv = UV;
	vec4 fine = texture(weave, uv * 7.0);
	vec4 wide = texture(weave, uv * 1.6 + 0.37);
	vec3 tone = paint[slot];
	if (slot == 0 && camo > 0.0) {
		tone = mix(tone, paint[10], step(0.56, wide.a) * camo);
		tone = mix(tone, paint[1], step(0.60, texture(weave, uv.yx * 2.3 + 0.11).a) * camo);
	}
	if (slot == 0 && stripes > 0.0) {
		tone = mix(tone, vec3(0.62), stripes * (1.0 - smoothstep(0.03, 0.07, abs(fract(uv.x * 38.0) - 0.5))) * step(way.y, 0.8));
	}
	float shade = COLOR.g;
	tone *= mix(1.0 - 0.06 * CLOTH[slot] - 0.04, 1.0 + 0.06 * CLOTH[slot] + 0.03, fine.b) * mix(0.93, 1.06, wide.b);
	tone = mix(tone, tone * 1.5 + vec3(0.085), COLOR.b * COLOR.b * WEAR[slot]);
	float wet = blood > 0.0 && slot != 5 ? smoothstep(0.62 - blood * 0.11, 0.66 - blood * 0.11, texture(weave, uv * 1.1 + 0.71).a) : 0.0;
	tone = mix(tone, vec3(0.16, 0.008, 0.006), wet * 0.92);
	ALBEDO = slot == 5 ? vec3(0.0) : tone * mix(0.42, 1.0, shade);
	AO = shade;
	ROUGHNESS = clamp(ROUGH[slot] + (fine.b - 0.5) * 0.25 - wet * 0.35, 0.04, 1.0);
	METALLIC = SHINY[slot];
	SPECULAR = slot == 6 || slot == 14 ? 0.8 : 0.45;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.001), NORMAL));
	NORMAL = normalize(NORMAL + CLOTH[slot] * 0.24 * ((fine.r - 0.5) * side + (fine.g - 0.5) * cross(NORMAL, side)));
	// Leuchtfelder; ein Hauch Gegenlicht trennt dunkle Uniformen vom dunklen Gang
	EMISSION = slot == 5 ? paint[5] * 1.15 : tone * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * 0.20;
}
