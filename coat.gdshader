shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Farbe, Muster und Aufkleber als dünne Schicht über dem eigentlichen Material (paint_kit.gd legt sie als
// material_overlay auf). Nichts davon braucht eigene UVs: Alles wird im Raum des ganzen Gegenstands berechnet
// (rest = Lage dieses Teils darin), so laufen Muster und Aufkleber über mehrere Teile hinweg und
// bewegen sich trotzdem mit jedem einzelnen mit.
#include "res://patterns.gdshaderinc"

const int MANY = 18;
const int MOST = 12;
// 0: ein Teil, ein Eintrag. 1: Figur, Farbplatz in COLOR.r (crew_body.gdshader). 2: Karosserie, Bereich in UV2.x.
uniform int mode = 0;
uniform vec4 coat[18] : source_color;
uniform vec4 look[18];
uniform vec3 ink[18] : source_color;
uniform mat4 rest = mat4(1.0);
uniform float lift = 0.0004;
uniform float gloss = 0.7;
uniform float metal = 0.0;
uniform int stickers = 0;
uniform mat4 place[12];
uniform float tile[12];
uniform int prints[12];
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;

varying vec3 at;
varying vec3 facing;
varying flat int index;

void vertex() {
	at = (rest * vec4(VERTEX, 1.0)).xyz;
	facing = (rest * vec4(NORMAL, 0.0)).xyz;
	index = mode == 0 ? 0 : clamp(int((mode == 1 ? COLOR.r * 255.0 : UV2.x) + 0.5), 0, MANY - 1);
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	VERTEX += NORMAL * lift / size;
}

void fragment() {
	vec3 n = normalize(facing);
	vec4 body = coat[index];
	vec4 how = look[index];
	vec3 color = body.rgb;
	float cover = body.a;
	if (how.x > 0.5) {
		vec3 an = abs(n);
		vec2 uv = an.y >= an.x && an.y >= an.z ? at.xz : an.x >= an.z ? vec2(at.z * -sign(n.x), at.y) : vec2(at.x * sign(n.z), at.y);
		float c = cos(how.z);
		float s = sin(how.z);
		uv = mat2(vec2(c, s), vec2(-s, c)) * uv / max(how.y, 0.001);
		float blur = clamp(max(fwidth(uv.x), fwidth(uv.y)), 0.004, 0.6);
		int kind = int(how.x + 0.5);
		float amount = mix(pattern(kind, uv, blur), pattern_mean(kind), kind == 15 ? 0.0 : smoothstep(0.35, 0.6, blur)) * how.w;
		color = cover > 0.0 ? mix(color, ink[index], amount) : ink[index];
		cover = max(cover, amount);
	}
	for (int i = 0; i < stickers && i < MOST; i++) {
		if (((prints[i] >> index) & 1) == 0) {
			continue;
		}
		vec3 q = (place[i] * vec4(at, 1.0)).xyz;
		vec3 way = mat3(place[i]) * n;
		if (abs(q.x) < 0.5 && abs(q.y) < 0.5 && abs(q.z) < 0.35 && way.z > 0.25 * length(way)) {
			vec2 corner = vec2(mod(tile[i], 6.0), floor(tile[i] / 6.0));
			vec4 print = textureLod(sheet, (corner + clamp(vec2(q.x, -q.y) + 0.5, 0.004, 0.996)) / vec2(6.0, 4.0), 0.0);
			float a = print.a;
			color = mix(cover > 0.0 ? color : print.rgb, print.rgb, a);
			cover = a + cover * (1.0 - a);
		}
	}
	if (cover < 0.02) {
		discard;
	}
	ALBEDO = color;
	ALPHA = cover;
	ROUGHNESS = gloss;
	METALLIC = metal;
}
