shader_type spatial;
render_mode cull_back;
// Blut auf den Armen der Ich-Ansicht, als zweiter Durchgang über Haut und Ärmel. Gleiche Flecken wie crew_body.gdshader.
uniform float blood = 0.0;
varying vec3 at;

float cell(vec3 p) {
	return fract(sin(dot(floor(p), vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX * scale + vec3(3.013, 5.021, 7.017);
	VERTEX += NORMAL * 0.0006 / scale;
}

void fragment() {
	vec3 run = at * vec3(1.0, 1.0, 0.55);
	float noise = cell(run / 0.062) * 0.46 + cell(run / 0.024) * 0.30 + cell(run / 0.0095) * 0.24;
	if (noise >= blood * 0.85) {
		discard;
	}
	float tone = cell(run / 0.0095 + 19.0) * 0.6 + cell(run / 0.024 + 7.0) * 0.4;
	ALBEDO = mix(vec3(0.26, 0.010, 0.012), vec3(0.56, 0.018, 0.020), tone);
	ROUGHNESS = 0.36;
}
