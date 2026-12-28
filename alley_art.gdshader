shader_type spatial;
render_mode cull_back, depth_draw_never;
// Graffiti, Plakate und Straßenkreide aus einem Bogen (assets/alley_art.png). INSTANCE_CUSTOM.x: Feld.
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec2 field;
void vertex() {
	float n = floor(INSTANCE_CUSTOM.x + 0.5);
	field = vec2(mod(n, 8.0), floor(n / 8.0));
}
void fragment() {
	vec4 paint = texture(sheet, (field + clamp(UV, 0.01, 0.99)) / vec2(8.0, 6.0));
	ALBEDO = paint.rgb;
	ALPHA = paint.a * COLOR.a;
	ROUGHNESS = 0.85;
}
