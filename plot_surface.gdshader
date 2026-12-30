shader_type spatial;
// Alle Bauteile eines Grundstücks teilen sich dieses Material. COLOR: Farbe, UV: Meter auf der Fläche,
// UV2: Material und Größe, CUSTOM0: Musterfarbe und Muster (plot_parts.gd).
#include "res://patterns.gdshaderinc"

varying flat vec4 ink;
varying flat vec2 kind;
varying vec3 tint;

void vertex() {
	ink = vec4(pow(CUSTOM0.rgb, vec3(2.2)), CUSTOM0.a);
	kind = UV2;
	tint = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	int material = int(kind.x + 0.5);
	float size = max(kind.y, 0.05);
	vec2 at = UV;
	float blur = clamp(length(fwidth(at)) , 0.0, 4.0);
	float close = 1.0 - smoothstep(0.02, 0.12, blur);
	vec3 color = tint;
	int way = int(ink.a + 0.5);
	if (way > 0) {
		vec2 p = at / size;
		float soft = clamp(length(fwidth(p)) * 0.7, 0.002, 0.5);
		color = mix(color, ink.rgb, mix(pattern(way, p, soft), pattern_mean(way), smoothstep(0.35, 0.5, soft)));
	}
	float rough = 0.85;
	float metal = 0.0;
	float grain = p_noise(at * 9.0) * 0.5 + p_noise(at * 31.0) * 0.5 - 0.5;
	if (material == 1) {
		color *= 1.0 + grain * 0.14 * close;
	} else if (material == 2) {
		vec2 f = abs(fract(at / vec2(2.4, 1.2)) - 0.5);
		float seam = max(smoothstep(0.494, 0.499, f.x), smoothstep(0.488, 0.498, f.y));
		color *= 1.0 + (p_noise(at * 2.3) - 0.5) * 0.16 + grain * 0.10 * close - seam * 0.22 * close;
	} else if (material == 3) {
		vec2 b = at / vec2(0.26, 0.085);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 f = abs(fract(b) - 0.5);
		float joint = max(smoothstep(0.455, 0.475, f.x), smoothstep(0.40, 0.45, f.y));
		float tone = p_hash(floor(b));
		vec3 brick = color * (0.80 + 0.36 * tone);
		color = mix(mix(color, mix(brick, vec3(0.52, 0.49, 0.44), joint), 1.0), color * 0.94, 1.0 - close);
	} else if (material == 4) {
		vec2 b = at / vec2(2.2, 0.15);
		b.x += p_hash(vec2(floor(b.y), 3.0));
		float gap = smoothstep(0.455, 0.49, abs(fract(b.y) - 0.5));
		float fibre = p_noise(vec2(at.x * 2.0, at.y * 46.0)) - 0.5;
		color *= (0.86 + 0.26 * p_hash(floor(b))) * (1.0 + fibre * 0.24 * close) * (1.0 - gap * 0.45 * close);
		rough = 0.7;
	} else if (material == 5) {
		vec2 b = at / vec2(0.62, 0.11);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 f = abs(fract(b) - 0.5);
		float fibre = p_noise(vec2(at.x * 3.0, at.y * 60.0)) - 0.5;
		color *= mix(1.0, (0.82 + 0.34 * p_hash(floor(b))) * (1.0 + fibre * 0.2) * (1.0 - 0.4 * max(smoothstep(0.49, 0.497, f.x), smoothstep(0.45, 0.48, f.y))), close);
		rough = 0.38;
	} else if (material == 6) {
		vec2 f = abs(fract(at / 0.3) - 0.5);
		float joint = smoothstep(0.475, 0.49, max(f.x, f.y));
		color = mix(color * (0.95 + 0.10 * p_hash(floor(at / 0.3))), vec3(0.62), joint * 0.7 * close);
		rough = 0.22;
	} else if (material == 7) {
		float vein = abs(p_noise(at * vec2(0.5, 1.7) + p_noise(at * 3.1) * 0.7) - 0.5);
		vec2 f = abs(fract(at / 1.2) - 0.5);
		color = mix(color, color * 0.62, (1.0 - smoothstep(0.0, 0.022, vein)) * 0.32 * close);
		color *= 1.0 - smoothstep(0.494, 0.498, max(f.x, f.y)) * 0.25 * close;
		rough = 0.16;
	} else if (material == 8) {
		color *= 1.0 + (p_noise(vec2(at.x * 70.0, at.y * 1.4)) - 0.5) * 0.10 * close;
		rough = 0.38;
		metal = 0.55;
	} else if (material == 9) {
		vec2 b = at / vec2(0.24, 0.32);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 f = fract(b);
		float bow = abs(f.x - 0.5) * 2.0;
		color *= mix(0.92, (0.62 + 0.5 * f.y) * (1.0 - 0.45 * bow * bow) * (0.9 + 0.2 * p_hash(floor(b))), close);
	} else if (material == 10) {
		color *= 0.82 + 0.5 * p_noise(at * 5.0) * p_noise(at * 23.0 + 4.0) + 0.10 * sin(at.x * 0.7) * sin(at.y * 0.9) + grain * 0.35 * close;
		rough = 1.0;
	} else if (material == 11) {
		color *= 0.80 + 0.42 * p_noise(at * 3.0) + grain * 0.3 * close;
		rough = 1.0;
	} else if (material == 12) {
		vec2 id = floor(at * 13.0 + p_noise(at * 9.0));
		color *= mix(0.95, 0.68 + 0.6 * p_hash(id), close);
		rough = 1.0;
	} else if (material == 13) {
		color *= 1.0 + (p_noise(at * 90.0) - 0.5) * 0.34 * close;
		rough = 1.0;
	} else if (material == 14) {
		EMISSION = color * 1.6;
	} else if (material == 15) {
		vec2 b = at / vec2(0.40, 0.20);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 f = abs(fract(b) - 0.5);
		color *= mix(0.94, (0.82 + 0.32 * p_hash(floor(b))) * (1.0 - 0.5 * max(smoothstep(0.47, 0.49, f.x), smoothstep(0.44, 0.47, f.y))), close);
	}
	ALBEDO = clamp(color, 0.0, 1.0);
	ROUGHNESS = rough;
	METALLIC = metal;
}
