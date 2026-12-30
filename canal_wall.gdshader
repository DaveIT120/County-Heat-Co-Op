shader_type spatial;
render_mode cull_back;
// Kanäle (county_canals.gd): alles in einem Mesh. COLOR.rgb Farbe, COLOR.a Art: 0 glatt, 0.25 Ziegel, 0.5 Beton mit
// Flecken, 0.75 Wasser, 1 leuchtet selbst. Sonne und Mond kommen hier nicht herunter, nur Lampen zählen.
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
	float rough = 0.92;
	vec2 p = abs(face.y) > 0.5 ? at.xz : vec2(abs(face.x) > 0.5 ? at.z : at.x, at.y);
	float near = 1.0 - smoothstep(0.02, 0.12, max(fwidth(p.x), fwidth(p.y)));
	if (kind > 0.9) {
		EMISSION = paint * 2.2;
	} else if (kind > 0.62) {
		// Trübes Wasser: ziehende Schlieren
		float flow = cloud(p * 1.7 + vec2(TIME * 0.35, TIME * 0.12)) * 0.6 + cloud(p * 4.3 - vec2(TIME * 0.22, 0.0)) * 0.4;
		paint *= 0.65 + 0.75 * flow;
		paint += vec3(0.05, 0.06, 0.05) * smoothstep(0.66, 0.74, flow);
		rough = 0.12;
	} else if (kind > 0.37) {
		float stain = smoothstep(0.52, 0.80, cloud(p * 0.42) * 0.65 + cloud(p * 1.9) * 0.35);
		paint *= 0.88 + 0.16 * cloud(p * 7.0);
		paint = mix(paint, paint * 0.30, stain);
		vec2 slab = abs(fract(p / 2.5) - 0.5);
		paint *= mix(1.0, 0.62, near * smoothstep(0.488, 0.496, max(slab.x, slab.y)));
	} else if (kind > 0.12) {
		vec2 brick = vec2(p.x * 2.2 + step(1.0, mod(p.y * 6.0, 2.0)) * 0.5, p.y * 6.0);
		vec2 f = fract(brick);
		float joint = max(step(f.x, 0.05), step(f.y, 0.12));
		paint *= mix(0.92, mix(0.80 + 0.34 * hash(floor(brick)), 0.45, joint), near);
	}
	if (kind < 0.62 && abs(face.y) < 0.5) {
		// Nässe und Moos von unten
		float wet = 1.0 - smoothstep(0.2, 1.5, at.y + cloud(p * 1.3) * 0.9);
		paint = mix(paint, vec3(0.035, 0.055, 0.03), wet * 0.62);
		rough = mix(rough, 0.45, wet);
	}
	ALBEDO = paint;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT) * 0.85 + 0.15, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
		if (ROUGHNESS < 0.5) {
			SPECULAR_LIGHT += pow(max(0.0, dot(NORMAL, normalize(LIGHT + VIEW))), 60.0) * ATTENUATION * LIGHT_COLOR * 0.35;
		}
	}
}
