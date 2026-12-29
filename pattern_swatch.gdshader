shader_type canvas_item;
#include "res://patterns.gdshaderinc"
uniform int kind = 0;
uniform vec4 base : source_color = vec4(0.2, 0.25, 0.3, 1.0);
uniform vec4 ink : source_color = vec4(0.95, 0.75, 0.2, 1.0);
uniform float turn = 0.0;

void fragment() {
	vec2 uv = (UV - 0.5) * vec2(1.35, 1.0) * 3.2;
	if (kind == 15) {
		uv /= 3.2;
	}
	uv.y = -uv.y;
	COLOR = mix(base, ink, pattern(kind, uv, 0.03));
}
