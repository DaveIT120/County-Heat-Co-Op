shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0,0.84,0.37,1.0);

void vertex() {
	// Use the item's rendered translation, including rigid-body interpolation.
	vec3 world = MODEL_MATRIX[3].xyz + VERTEX + vec3(0.0,0.36,0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world,1.0);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = 0.57 * tint.a;
}
