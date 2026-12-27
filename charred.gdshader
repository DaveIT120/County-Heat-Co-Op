shader_type spatial;
// Verkohlte Haut und Kleidung: schwarz mit Rissen, anfangs glimmt es noch darin.
uniform float cool = 1.0;
varying vec3 at;
float cell(vec3 p) { return fract(sin(dot(floor(p), vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex() { at = VERTEX; }
void fragment() {
	float big = cell(at / 0.045 + 3.0);
	float fine = cell(at / 0.016 + 9.0);
	ALBEDO = mix(vec3(0.018, 0.016, 0.015), vec3(0.085, 0.070, 0.060), big * 0.6 + fine * 0.4);
	float ember = step(0.90, fine) * step(0.45, big);
	EMISSION = vec3(1.0, 0.26, 0.04) * ember * (0.45 + 0.30 * sin(TIME * 3.0 + big * 20.0));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
