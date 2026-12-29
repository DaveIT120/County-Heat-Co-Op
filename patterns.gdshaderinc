// Muster für Waffen, Kleidung und Autos (coat.gdshader) und ihre Vorschau (pattern_swatch.gdshader).
// at: Ort in Wiederholungen des Musters, ergibt 0 (Grundfarbe) bis 1 (Musterfarbe).

float p_hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float p_noise(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(p_hash(i), p_hash(i + vec2(1, 0)), f.x), mix(p_hash(i + vec2(0, 1)), p_hash(i + vec2(1, 1)), f.x), f.y);
}

float p_edge(float distance_in, float blur) {
	return smoothstep(-blur, blur, distance_in);
}

float pattern(int kind, vec2 at, float blur) {
	vec2 cell = fract(at) - 0.5;
	vec2 id = floor(at);
	if (kind == 1) { // Streifen
		return p_edge(0.25 - abs(cell.x), blur);
	}
	if (kind == 2) { // Schachbrett
		vec2 s = abs(fract(at) - 0.5) - 0.25;
		float x = p_edge(-s.x, blur);
		float y = p_edge(-s.y, blur);
		return x + y - 2.0 * x * y;
	}
	if (kind == 3) { // Punkte, versetzt
		vec2 o = fract(at + vec2(0.5 * mod(id.y, 2.0), 0.0)) - 0.5;
		return p_edge(0.29 - length(o), blur);
	}
	if (kind == 4) { // Schotten
		float wide = p_edge(0.20 - abs(cell.x), blur) * 0.42 + p_edge(0.20 - abs(cell.y), blur) * 0.42;
		float thin = max(p_edge(0.035 - abs(abs(cell.x) - 0.36), blur), p_edge(0.035 - abs(abs(cell.y) - 0.36), blur));
		return min(1.0, wide + thin * 0.6);
	}
	if (kind == 5) { // Tarnung
		float n = p_noise(at * 1.7) * 0.6 + p_noise(at * 3.9 + 11.0) * 0.4;
		float m = p_noise(at * 1.3 + 31.0) * 0.6 + p_noise(at * 4.3 + 5.0) * 0.4;
		return max(p_edge(n - 0.56, blur * 0.5), 0.5 * p_edge(m - 0.55, blur * 0.5));
	}
	if (kind == 6) { // Tiger
		float bend = p_noise(at * vec2(1.6, 0.9)) * 1.5 + p_noise(at * 4.0) * 0.18;
		float wave = abs(fract(at.y + bend) - 0.5);
		return p_edge(0.06 + 0.17 * p_noise(at * vec2(1.1, 0.6) + 7.0) - wave, blur);
	}
	if (kind == 7) { // Leopard
		float best = 9.0;
		float turn = 0.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 g = id + vec2(float(x), float(y));
				vec2 d = g + 0.5 + (vec2(p_hash(g), p_hash(g + 17.0)) - 0.5) * 0.7 - at;
				if (length(d) < best) {
					best = length(d);
					turn = atan(d.y, d.x) + p_hash(g + 5.0) * 6.28;
				}
			}
		}
		float ring = 0.085 - abs(best - 0.27 + 0.03 * sin(turn * 5.0));
		return p_edge(min(ring, 0.6 + sin(turn * 3.0) - 0.1), blur) + p_edge(0.07 - best, blur) * 0.6;
	}
	if (kind == 8) { // Flammen
		float x = at.x + 0.13 * sin(at.y * 6.2831) + 0.5 * mod(id.y, 2.0);
		float tongue = 1.0 - pow(abs(fract(x) - 0.5) * 2.0, 0.75);
		float small = 0.55 * (1.0 - pow(abs(fract(x + 0.5) - 0.5) * 2.0, 0.6)) ;
		return p_edge(max(tongue, small) * 0.95 - fract(at.y), blur);
	}
	if (kind == 9) { // Sterne
		vec2 o = fract(at + vec2(0.5 * mod(id.y, 2.0), 0.0)) - 0.5;
		float angle = atan(o.x, o.y);
		float slice = 6.2831 / 5.0;
		float a = abs(mod(angle + slice * 0.5, slice) - slice * 0.5);
		vec2 q = length(o) * vec2(sin(a), cos(a));
		vec2 tip = vec2(0.0, 0.40);
		vec2 dent = 0.165 * vec2(sin(slice * 0.5), cos(slice * 0.5));
		vec2 e = dent - tip;
		return p_edge(-(e.x * (q.y - tip.y) - e.y * (q.x - tip.x)) / length(e), blur);
	}
	if (kind == 10) { // Herzen
		vec2 o = (fract(at + vec2(0.5 * mod(id.y, 2.0), 0.0)) - 0.5) * 2.9;
		o.y -= 0.15;
		float h = pow(o.x * o.x + o.y * o.y - 0.75, 3.0) - o.x * o.x * o.y * o.y * o.y * 1.4;
		return p_edge(-h, blur * 1.6);
	}
	if (kind == 11) { // Waben
		vec2 r = vec2(1.0, 1.732);
		vec2 a = mod(at, r) - r * 0.5;
		vec2 b = mod(at - r * 0.5, r) - r * 0.5;
		vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
		return p_edge(max(g.x, dot(g, vec2(0.5, 0.866))) - 0.43, blur);
	}
	if (kind == 12) { // Zickzack
		return p_edge(0.25 - abs(fract(at.y + abs(cell.x) * 0.9) - 0.5), blur);
	}
	if (kind == 13) { // Ziegel
		vec2 o = fract(at * vec2(1.0, 2.0) + vec2(0.5 * mod(floor(at.y * 2.0), 2.0), 0.0)) - 0.5;
		return p_edge(max(abs(o.x) - 0.455, (abs(o.y) - 0.41) * 0.5), blur);
	}
	if (kind == 14) { // Farbspritzer
		float best = 0.0;
		for (int layer = 0; layer < 3; layer++) {
			vec2 q = at * (1.0 + float(layer) * 1.3) + float(layer) * 7.3;
			vec2 g = floor(q);
			vec2 d = fract(q) - 0.5 - (vec2(p_hash(g), p_hash(g + 9.0)) - 0.5) * 0.5;
			float size = 0.05 + 0.26 * p_hash(g + 3.0) * p_hash(g + 21.0);
			best = max(best, p_edge(size * (1.0 + 0.35 * sin(atan(d.y, d.x) * 5.0 + p_hash(g) * 6.0)) - length(d), blur));
		}
		return best;
	}
	if (kind == 15) { // Verlauf
		return clamp(at.y + 0.5, 0.0, 1.0);
	}
	return 0.0;
}

float pattern_mean(int kind) {
	return kind == 1 || kind == 2 || kind == 12 || kind == 8 ? 0.5 : kind == 11 || kind == 13 || kind == 14 ? 0.2 : 0.3;
}
