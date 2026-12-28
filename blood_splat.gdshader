shader_type spatial;
// Blut als flache, kantige Scherben: ein MultiMesh für alle. Kein discard und keine Textur, dadurch bleiben
// auch Tausende billig. Die mittlere Spalte jeder Instanz trägt keine Form (die Scherbe ist flach),
// sondern Aufschlagzeit, Dauer des Aufklappens und Lebensdauer.
render_mode skip_vertex_transform, cull_disabled;

uniform float now = 0.0;
varying flat vec3 tint;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	// INSTANCE_CUSTOM: Zufall, Art (0 Lache, 1 Spritzer, 2 Hirn), Zeitpunkt des Wegwischens (0 = nie)
	vec3 timing = MODEL_MATRIX[1].xyz;
	float age = now - timing.x;
	float seed = INSTANCE_CUSTOM.x * 63.0;
	float size = smoothstep(0.0, max(timing.y, 0.001), age) * step(age, timing.z);
	if (INSTANCE_CUSTOM.z > 0.0) {
		size *= 1.0 - smoothstep(INSTANCE_CUSTOM.z - 0.25, INSTANCE_CUSTOM.z, now);
	}
	// Jede Ecke sitzt anders: unregelmäßige Vierecke statt lauter Quadrate.
	float corner = seed + step(0.0, VERTEX.x) * 3.1 + step(0.0, VERTEX.z) * 7.3;
	vec2 form = VERTEX.xz * (0.62 + 0.38 * vec2(hash(corner), hash(corner + 1.7)));
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 normal = normalize(cross(MODEL_MATRIX[2].xyz, MODEL_MATRIX[0].xyz));
	float distance_to_eye = distance(at, CAMERA_POSITION_WORLD);
	size *= step(distance_to_eye, 60.0);
	// Weiter weg etwas mehr Abstand zur Fläche, sonst flimmert es.
	at += (MODEL_MATRIX[0].xyz * form.x + MODEL_MATRIX[2].xyz * form.y) * size + normal * min(0.0006 * distance_to_eye, 0.03);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	float tone = hash(seed + 5.0);
	vec3 red = mix(vec3(0.60, 0.005, 0.007), vec3(0.84, 0.012, 0.012), tone);
	if (INSTANCE_CUSTOM.y > 1.5) {
		red = mix(vec3(0.85, 0.24, 0.30), vec3(0.62, 0.07, 0.17), tone);
	}
	// Frisch dunkelrot und feucht, später braun.
	tint = red * mix(vec3(0.62), vec3(0.40, 0.55, 0.50), clamp(age / 200.0, 0.0, 1.0));
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.34;
	SPECULAR = 0.35;
}
