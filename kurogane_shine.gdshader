shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back;
// Lichtschein der Neonschilder auf dem Boden (kurogane.gd), nur nachts.
uniform float night = 0.0;

void vertex() {
	if (night < 0.05) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = COLOR.rgb * pow(max(0.0, 1.0 - d), 1.8) * 0.34 * night;
}
