shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Lebensbalken über den Köpfen in den Kanälen (canal_people.gd)
uniform float share = 1.0;
uniform vec3 tint : source_color = vec3(0.85, 0.12, 0.10);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV;
	float edge = step(p.x, 0.012) + step(0.988, p.x) + step(p.y, 0.14) + step(0.86, p.y);
	vec3 fill = p.x < share ? tint * (0.75 + 0.4 * (1.0 - p.y)) : vec3(0.05, 0.04, 0.05);
	ALBEDO = edge > 0.5 ? vec3(0.62, 0.60, 0.58) : fill;
}
