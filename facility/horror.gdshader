shader_type canvas_item;
// Bild der Anlage: Korn, Vignette, Farbverlust, Wackeln. fear 0..1, eye 0..1 (Lidschlag), haze Farbe über allem.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float fear = 0.0;
uniform float eye = 0.0;
uniform float time = 0.0;
uniform float flip = 0.0;
uniform float dream = 0.0;
uniform vec4 haze : source_color = vec4(0.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float beat = pow(max(0.0, sin(time * 6.2)), 12.0) * fear;
	uv = 0.5 + c * (1.0 - 0.018 * beat);
	uv = mix(uv, vec2(uv.x, 1.0 - uv.y), step(0.5, flip));
	uv.x += fear * 0.0035 * sin(uv.y * 38.0 + time * 5.0);
	uv += dream * 0.012 * vec2(sin(uv.y * 11.0 + time * 1.3), cos(uv.x * 9.0 + time * 1.1));
	float split = 0.0008 + 0.0060 * fear * dot(c, c) * 4.0;
	vec3 paint = vec3(texture(screen, uv + c * split).r, texture(screen, uv).g, texture(screen, uv - c * split).b);
	float grey = dot(paint, vec3(0.30, 0.59, 0.11));
	paint = mix(paint, vec3(grey), 0.12 + 0.45 * fear);
	paint = mix(paint, vec3(grey) * vec3(0.78, 0.86, 1.18) + 0.16 * (1.0 - grey) * smoothstep(0.1, 0.75, length(c)), 0.82 * dream);
	paint += (hash(uv * vec2(911.0, 743.0) + fract(time) * 37.0) - 0.5) * (0.035 + 0.075 * fear);
	float edge = smoothstep(0.28 - 0.10 * fear, 0.86, length(c * vec2(1.05, 1.0)));
	paint *= 1.0 - edge * (0.72 + 0.25 * fear + 0.2 * beat);
	paint = mix(paint, haze.rgb, haze.a);
	paint *= mix(1.0, 1.0 - smoothstep(0.5 * (1.0 - eye) - 0.02, 0.5 * (1.0 - eye) + 0.02, abs(c.y)), step(0.001, eye));
	COLOR = vec4(paint, 1.0);
}
