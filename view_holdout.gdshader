shader_type spatial;
// Radiert in der Bühne der Ich-Ansicht alles aus, was hinter dem Opfer liegt (first_person_rig.gd).
render_mode unshaded, blend_mul, depth_draw_never, cull_back, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
