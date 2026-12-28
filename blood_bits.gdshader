shader_type spatial;
// Tropfen, Fleischstücke, Knochen: ein MultiMesh. Flug, Aufschlag und Verschwinden rechnet die Grafikkarte.
// Instanz: Spalte 0 Geschwindigkeit, Spalte 1 (Start, Flugzeit, Lebensdauer), Spalte 2 Größe, Spalte 3 Startort.
render_mode skip_vertex_transform;

uniform float now = 0.0;
varying flat vec3 tint;
varying flat float wet;

mat3 turned(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 t = axis * (1.0 - c);
	return mat3(
		vec3(t.x * axis.x + c, t.x * axis.y + s * axis.z, t.x * axis.z - s * axis.y),
		vec3(t.y * axis.x - s * axis.z, t.y * axis.y + c, t.y * axis.z + s * axis.x),
		vec3(t.z * axis.x + s * axis.y, t.z * axis.y - s * axis.x, t.z * axis.z + c));
}

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 size = MODEL_MATRIX[2].xyz;
	float age = now - timing.x;
	float fly = clamp(age, 0.0, timing.y);
	vec3 at = MODEL_MATRIX[3].xyz + speed * fly;
	at.y -= 4.9 * fly * fly;
	// Nach dem Aufschlag noch ein kleiner Hüpfer in Flugrichtung.
	float after = clamp((age - timing.y) / 0.32, 0.0, 1.0);
	at.xz += speed.xz * 0.07 * after;
	at.y += sin(after * 3.1416) * 0.07 * INSTANCE_CUSTOM.y;
	float shown = step(0.0, age) * (1.0 - smoothstep(timing.z - 0.5, timing.z, age));
	vec3 axis = normalize(vec3(sin(INSTANCE_CUSTOM.x * 40.0), 0.35, cos(INSTANCE_CUSTOM.x * 57.0)));
	mat3 pose = turned(axis, (fly + after * 0.12) * (5.0 + INSTANCE_CUSTOM.x * 12.0) * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x * 6.0);
	at += pose * (VERTEX * size * shown);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(pose * NORMAL, 0.0)).xyz);
	tint = COLOR.rgb;
	wet = INSTANCE_CUSTOM.z;
}

void fragment() {
	ALBEDO = tint * mix(1.0, 0.72, wet);
	ROUGHNESS = mix(0.8, 0.25, wet);
	SPECULAR = 0.4;
}
