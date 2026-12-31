shader_type spatial;
render_mode cull_back;
// Anlage (build.gd): alles in einem Mesh. COLOR.rgb Farbe, COLOR.a Art: 0 glatt, 0.25 Fliesen, 0.5 Beton in Platten,
// 0.75 Riffelblech, 1 leuchtet selbst. alarm 0..1 zieht alles Leuchtende ins Rote.
uniform float alarm = 0.0;
varying vec3 at;
varying vec3 face;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
	face = NORMAL;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float kind = COLOR.a;
	float rough = 0.88;
	vec2 p = abs(face.y) > 0.5 ? at.xz : vec2(abs(face.x) > 0.5 ? at.z : at.x, at.y);
	float near = 1.0 - smoothstep(0.02, 0.10, max(fwidth(p.x), fwidth(p.y)));
	if (kind > 0.9) {
		EMISSION = mix(paint, vec3(0.75, 0.02, 0.01) * max(paint.r, max(paint.g, paint.b)), alarm) * 2.4;
	} else if (kind > 0.62) {
		vec2 g = fract(vec2(p.x + p.y, p.x - p.y) * 5.0) - 0.5;
		paint *= 0.80 + 0.45 * near * step(abs(g.x), 0.10) * step(abs(g.y), 0.36);
		paint *= 0.72 + 0.4 * cloud(p * 1.1);
		rough = 0.42;
	} else if (kind > 0.37) {
		float stain = smoothstep(0.55, 0.85, cloud(p * vec2(0.9, 0.28)) * 0.7 + cloud(p * 2.3) * 0.3);
		paint *= 0.90 + 0.14 * cloud(p * 9.0);
		paint = mix(paint, paint * 0.42, stain);
		vec2 slab = abs(fract(p / vec2(1.6, 1.2)) - 0.5);
		paint *= mix(1.0, 0.55, near * smoothstep(0.486, 0.494, max(slab.x, slab.y)));
	} else if (kind > 0.12) {
		vec2 t = p / 0.64;
		vec2 slab = abs(fract(t) - 0.5);
		paint *= 0.90 + 0.12 * hash(floor(t));
		paint *= mix(1.0, 0.48, near * smoothstep(0.468, 0.482, max(slab.x, slab.y)));
		paint = mix(paint, paint * 0.45, smoothstep(0.62, 0.86, cloud(p * 0.7)));
		rough = 0.35;
	}
	// Dreck in den unteren Ecken
	if (kind < 0.62 && abs(face.y) < 0.5) {
		paint *= mix(0.55, 1.0, smoothstep(0.0, 0.55, at.y + 0.35 * cloud(p * 2.1)));
	}
	ALBEDO = paint;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT) * 0.85 + 0.15, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
		if (ROUGHNESS < 0.5) {
			SPECULAR_LIGHT += pow(max(0.0, dot(NORMAL, normalize(LIGHT + VIEW))), 50.0) * ATTENUATION * LIGHT_COLOR * 0.45;
		}
	}
}
