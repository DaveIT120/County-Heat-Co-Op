shader_type canvas_item;
// Schwarze Maske mit rundem Glas, weicher Rand mit leichter Verdunkelung.
uniform float aspect = 1.7778;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(p);
	float mask = smoothstep(0.468, 0.482, r);
	float shade = smoothstep(0.30, 0.48, r) * 0.55;
	COLOR = vec4(0.0, 0.0, 0.0, max(mask, shade));
}
