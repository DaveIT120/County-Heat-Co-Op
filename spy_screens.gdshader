shader_type spatial;
render_mode unshaded, cull_back;
// Zeichenregen auf den Bildschirmen des geheimen Raums: jede Spalte läuft in ihrem Tempo, die Zeichen sind gewürfelte Punktmuster.
// INSTANCE_CUSTOM: x = Versatz, y = Seitenverhältnis, z = 1: zeigt einen Zielkreis statt Regen.
uniform float alarm = 0.0;
varying flat vec3 own;

void vertex() {
	own = INSTANCE_CUSTOM.xyz;
}

float roll(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 grid = vec2(floor(16.0 * own.y), 16.0);
	vec2 at = vec2(UV.x, UV.y) * grid;
	vec2 cell = floor(at);
	vec2 inner = fract(at);
	float speed = 2.5 + 5.0 * roll(vec2(cell.x, own.x));
	float head = fract((TIME * speed + 40.0 * roll(vec2(cell.x + 9.0, own.x))) / 30.0) * 30.0;
	float behind = head - cell.y;
	float bright = behind < 0.0 ? 0.0 : exp(-behind * 0.20);
	vec2 dot_at = floor(inner * vec2(4.0, 5.0));
	float ink = step(0.48, roll(cell * 1.7 + dot_at * 3.1 + floor(TIME * 1.5 + roll(cell) * 9.0) + own.x));
	ink *= step(dot_at.x, 2.5) * step(dot_at.y, 3.5);
	vec3 tint = mix(vec3(0.16, 1.0, 0.45), vec3(1.0, 0.22, 0.12), alarm);
	vec3 look = tint * ink * bright + (behind >= 0.0 && behind < 1.0 ? vec3(0.6) * ink : vec3(0.0)) + tint * 0.03;
	if (own.z > 0.5) {
		vec2 p = (UV - 0.5) * vec2(own.y, 1.0);
		float r = length(p);
		float ring = smoothstep(0.008, 0.0, abs(r - 0.34)) + smoothstep(0.006, 0.0, abs(r - 0.20)) + smoothstep(0.004, 0.0, min(abs(p.x), abs(p.y))) * step(r, 0.42);
		float sweep = fract((atan(p.y, p.x) / 6.28318) - TIME * 0.25);
		look = tint * (ring * 0.8 + pow(sweep, 6.0) * step(r, 0.34) * 0.5 + 0.03);
	}
	ALBEDO = look * 1.3;
}
