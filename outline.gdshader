shader_type spatial;
// Farbiger Rand um eine Figur (county_extras.gd mark()).
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.25, 0.16, 1.0);
uniform float width = 0.024;

void vertex() {
	float far = clamp(length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.11, 1.0, 5.0);
	VERTEX += NORMAL * width * far;
}

void fragment() {
	ALBEDO = tint.rgb;
}
