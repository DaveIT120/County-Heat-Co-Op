shader_type canvas_item;
// Rausch im Kanal (canal_trip.gd): Bild atmet und wabert, Farben wandern, am Rand laufen sie auseinander.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount = 0.0;
uniform float time = 0.0;

void fragment() {
	vec2 p = SCREEN_UV - 0.5;
	float edge = dot(p, p);
	// In der Mitte bleibt es ruhig, damit man noch zielen kann.
	float loose = amount * smoothstep(0.0, 0.22, edge);
	vec2 at = SCREEN_UV;
	at += vec2(sin(p.y * 11.0 + time * 1.3), cos(p.x * 9.0 + time * 1.1)) * 0.0135 * loose;
	at -= p * (0.014 * sin(time * 0.9) + 0.010) * amount;
	vec2 split = p * 0.018 * loose;
	vec3 c = texture(screen, at).rgb;
	c.r = texture(screen, at + split).r;
	c.b = texture(screen, at - split).b;
	// Farbton dreht sich langsam, am Rand mehr
	float turn = (0.30 * sin(time * 0.37 + p.x * 3.0) + 0.24 * sin(time * 0.61 + p.y * 4.0)) * amount * (0.45 + 2.2 * edge);
	vec3 k = vec3(0.57735);
	c = c * cos(turn) + cross(k, c) * sin(turn) + k * dot(k, c) * (1.0 - cos(turn));
	float grey = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(vec3(grey), c, 1.0 + 0.55 * amount);
	c += vec3(0.055, 0.0, 0.075) * loose;
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
