shader_type spatial;
// Blutflecken und Lachen: ein MultiMesh für alle. Die mittlere Spalte jeder Instanz trägt keine Form
// (die Fläche ist flach), sondern Entstehungszeit, Wachsdauer und Lebensdauer.
render_mode skip_vertex_transform, cull_disabled;

uniform float now = 0.0;
varying flat vec4 look;   // Zufall, Art (0 Lache, 1 Spritzer, 2 mit Hirn), weggewischt, Alter
varying vec2 spot;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	vec3 timing = MODEL_MATRIX[1].xyz;
	float age = now - timing.x;
	float grow = 1.0 - pow(1.0 - clamp(age / max(timing.y, 0.001), 0.0, 1.0), 2.6);
	float size = mix(0.22, 1.0, grow) * step(0.0, age) * step(age, timing.z);
	vec3 at = MODEL_MATRIX[3].xyz + (MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[2].xyz * VERTEX.z) * size;
	if (INSTANCE_CUSTOM.y > 2.5) {
		// Laufspur: oben fest, wächst nach unten.
		at = MODEL_MATRIX[3].xyz + (MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[2].xyz * (VERTEX.z + 1.0) * grow) * step(0.0, age) * step(age, timing.z);
	}
	vec3 normal = normalize(cross(MODEL_MATRIX[2].xyz, MODEL_MATRIX[0].xyz));
	// Weiter weg etwas mehr Abstand zur Wand, sonst flimmert es.
	float distance_to_eye = distance(at, CAMERA_POSITION_WORLD);
	at += normal * min(0.0006 * distance_to_eye, 0.03);
	at = mix(at, MODEL_MATRIX[3].xyz, step(70.0, distance_to_eye));
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	look = vec4(INSTANCE_CUSTOM.xyz, clamp(age / 110.0, 0.0, 1.0));
	spot = UV * 2.0 - 1.0;
}

void fragment() {
	float seed = look.x * 63.0;
	float turn = atan(spot.y, spot.x);
	float far = length(spot);
	float splash = step(0.5, look.y);
	float edge = sin(turn * 3.0 + seed) * 0.5 + sin(turn * 5.0 - seed * 1.7) * 0.32 + sin(turn * 11.0 + seed * 2.3) * 0.18;
	float rim = mix(0.72 + edge * 0.13, 0.50 + edge * 0.24, splash);
	float inside = rim - far;
	// Abgesetzte Tropfen rings um einen Spritzer
	for (int i = 0; i < 11; i++) {
		float n = seed + float(i) * 3.7;
		float way = hash(n) * 6.2831;
		float reach = mix(0.80, 0.58 + hash(n + 1.0) * 0.34, splash);
		inside = max(inside, (0.035 + hash(n + 2.0) * 0.075) - distance(spot, vec2(cos(way), sin(way)) * reach));
	}
	if (look.y > 2.5) {
		// Schmale Spur mit dickem Tropfen am Ende
		float body = 0.42 + 0.18 * sin(spot.y * 5.0 + seed) - abs(spot.x);
		float drop = 0.95 - length(vec2(spot.x, (spot.y - 0.90) * 9.0));
		inside = max(body * step(spot.y, 0.92), drop) * 0.6;
	}
	// Weggewischt: es bleiben immer dünnere Streifen, dann nichts.
	inside -= look.z * (0.30 + 0.9 * abs(sin(spot.x * 9.0 + spot.y * 4.0 + seed)));
	if (inside < 0.0) {
		discard;
	}
	float thick = smoothstep(0.0, 0.22, inside);
	vec3 fresh = mix(vec3(0.58, 0.008, 0.008), vec3(0.36, 0.003, 0.005), thick);
	vec3 dry = mix(vec3(0.13, 0.020, 0.012), vec3(0.060, 0.008, 0.006), thick);
	ALBEDO = mix(fresh, dry, look.w);
	if (look.y > 1.5 && look.y < 2.5) {
		// Hirn: ein paar rosa Klumpen in der Mitte
		float lump = sin(spot.x * 17.0 + seed) * sin(spot.y * 15.0 - seed) + sin((spot.x + spot.y) * 23.0 + seed * 3.0) * 0.4;
		ALBEDO = mix(ALBEDO, vec3(0.56, 0.21, 0.20), smoothstep(0.55, 0.75, lump) * (1.0 - smoothstep(0.20, 0.45, far)));
	}
	ROUGHNESS = mix(0.42, 0.85, look.w);
	SPECULAR = 0.12;
}
