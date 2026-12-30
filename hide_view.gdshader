shader_type canvas_item;
render_mode unshaded;
// Blick aus einem Versteck: Dunkelheit mit einer Öffnung. shape 0 Spalt unter dem Deckel, 1 Lamellen,
// 2 Flechtwerk, 3 Schlüsselloch, 4 Türspalt. open: wie groß die Öffnung ist.
uniform int shape = 0;
uniform float open = 0.2;
uniform float fade = 1.0;
uniform vec3 tint : source_color = vec3(0.02, 0.022, 0.025);

float hole(vec2 p, float soft) {
	if (shape == 0) {
		float bend = 0.10 * p.x * p.x;
		return 1.0 - smoothstep(open - soft, open + soft, abs(p.y + bend * 0.4));
	}
	if (shape == 1) {
		float row = abs(fract(p.y * 3.5) - 0.5) * 2.0;
		float inside = 1.0 - smoothstep(0.80, 0.84, abs(p.x) / 1.25);
		return (1.0 - smoothstep(open - 0.06, open + 0.06, row)) * inside * (1.0 - smoothstep(0.86, 0.90, abs(p.y)));
	}
	if (shape == 2) {
		vec2 cell = p * 5.5;
		cell.x += step(1.0, mod(floor(cell.y), 2.0)) * 0.5;
		vec2 at = abs(fract(cell) - 0.5) * 2.0;
		return (1.0 - smoothstep(open - 0.08, open + 0.10, max(at.x * 0.8, at.y)));
	}
	if (shape == 3) {
		float ring = length(p + vec2(0.0, open * 0.7));
		float slot = max(abs(p.x) - open * (0.42 + 0.35 * smoothstep(0.0, open * 2.2, p.y)), max(-p.y, p.y - open * 2.1));
		return max(1.0 - smoothstep(open - soft, open + soft, ring), 1.0 - smoothstep(-soft, soft, slot));
	}
	float gap = 1.0 - smoothstep(open - soft, open + soft, abs(p.x));
	return gap * (1.0 - smoothstep(0.92, 0.97, abs(p.y)));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float clear = hole(p, 0.018);
	// Durch die Öffnung wird es zum Rand hin dunkler.
	float shade = 0.18 + 0.30 * smoothstep(0.3, 1.8, length(p));
	COLOR = vec4(tint, max(mix(1.0, shade, clear), 1.0 - fade));
}
