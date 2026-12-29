shader_type spatial;
// Rauch, Feuer und Staub: ein MultiMesh aus Flächen zur Kamera, die Grafikkarte rechnet Flug, Wachsen und Verblassen.
// Instanz: Spalte 0 Geschwindigkeit, Spalte 1 (Start, Lebensdauer, Bremse), Spalte 2 (Größe Anfang, Ende, Art), Spalte 3 Ort.
// Art: 0 dunkler Rauch, 1 Feuer, 2 Staub, 3 weißer Nebel, 4 Funken.
render_mode skip_vertex_transform, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float now = 0.0;
uniform vec3 daylight : source_color = vec3(1.0);
varying flat float kind;
varying flat float share;
varying flat float seed;

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 size = MODEL_MATRIX[2].xyz;
	float age = now - timing.x;
	share = clamp(age / timing.y, 0.0, 1.0);
	kind = size.z;
	seed = INSTANCE_CUSTOM.x;
	float path = timing.z > 0.01 ? (1.0 - exp(-timing.z * age)) / timing.z : age;
	vec3 at = MODEL_MATRIX[3].xyz + speed * path;
	at.y += (kind < 0.5 ? 0.55 : kind < 1.5 ? 1.1 : 0.08) * age;
	float grown = mix(size.x, size.y, 1.0 - pow(1.0 - share, 2.0));
	if (age < 0.0 || share >= 1.0) grown = 0.0;
	float turn = seed * 6.28 + age * (seed - 0.5) * 1.6;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * grown;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(corner, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float lumps = sin(p.x * 5.0 + seed * 40.0) * sin(p.y * 5.7 + seed * 23.0) * 0.16 + sin((p.x + p.y) * 9.0 + seed * 11.0) * 0.06;
	float edge = 0.80 - length(p) + lumps;
	float body = smoothstep(0.0, 0.32, edge);
	float fade = smoothstep(0.0, 0.08, share) * (1.0 - smoothstep(0.55, 1.0, share));
	vec3 tint = vec3(0.10, 0.095, 0.09) + 0.07 * edge;
	float solid = 0.62;
	if (kind > 0.5 && kind < 1.5) {
		float heat = clamp(edge * 1.8 + 0.42 - share * 0.9, 0.0, 1.0);
		tint = mix(vec3(0.75, 0.10, 0.02), mix(vec3(1.0, 0.45, 0.06), vec3(1.0, 0.93, 0.55), smoothstep(0.55, 1.0, heat)), smoothstep(0.1, 0.6, heat));
		solid = 0.92;
	} else if (kind > 1.5 && kind < 2.5) {
		tint = vec3(0.42, 0.36, 0.29) * daylight;
		solid = 0.55;
	} else if (kind > 2.5 && kind < 3.5) {
		tint = (vec3(0.78, 0.80, 0.82) + 0.12 * edge) * daylight;
		solid = 0.94;
	} else if (kind > 4.5) {
		// Wasserstrahl
		tint = (vec3(0.70, 0.83, 0.92) + 0.20 * edge) * daylight;
		solid = 0.62;
	} else if (kind > 3.5) {
		tint = vec3(1.0, 0.82, 0.36);
		body = step(0.35, edge);
		solid = 1.0;
	} else {
		tint *= mix(0.6, 1.0, daylight.r);
	}
	ALBEDO = tint;
	ALPHA = body * fade * solid;
}
