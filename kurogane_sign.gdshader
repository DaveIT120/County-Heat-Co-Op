shader_type spatial;
render_mode cull_back, specular_disabled;
// Neonschilder von Kurogane: ein Bogen mit 32 hohen und 32 breiten Schildern (tools/city/make_kurogane.py).
// INSTANCE_CUSTOM: 0 hoch / 1 breit, Nummer, Zufall
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform float night = 0.0;
varying flat float power;

void vertex() {
	float cell = INSTANCE_CUSTOM.y;
	if (INSTANCE_CUSTOM.x < 0.5) {
		UV = vec2((mod(cell, 16.0) + UV.x) / 16.0, (floor(cell / 16.0) + UV.y) * 0.25);
	} else {
		UV = vec2((mod(cell, 4.0) + UV.x) * 0.25, 0.5 + (floor(cell / 4.0) + UV.y) / 16.0);
	}
	// Jedes zwölfte flackert.
	float broken = step(0.92, INSTANCE_CUSTOM.z);
	float jump = step(0.35, fract(sin(floor(TIME * 9.0) + INSTANCE_CUSTOM.z * 60.0) * 43758.5));
	power = mix(1.0, 0.25 + 0.75 * jump, broken);
}

void fragment() {
	vec3 paint = texture(sheet, UV).rgb;
	ALBEDO = paint * 0.55;
	EMISSION = paint * power * mix(0.25, 1.9, night);
	ROUGHNESS = 0.6;
}
