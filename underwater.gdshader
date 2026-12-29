shader_type spatial;
// Liegt als Blatt direkt vor der Kamera, nur solange sie unter Wasser ist: trübe, dunkel, und die Oberfläche schimmert
// von unten. clear = 1 mit Taucherbrille.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float clear : hint_range(0.0, 1.0) = 0.0;
uniform float surface_y = 0.0;
// 0 an der Oberfläche, 1 in großer Tiefe
uniform float deep = 0.0;
// Die letzten Sekunden Luft: das Bild wird vom Rand her schwarz.
uniform float choke = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float sway = mix(1.0, 0.25, clear);
	uv += vec2(sin(uv.y * 13.0 + TIME * 1.7), cos(uv.x * 11.0 + TIME * 1.3)) * 0.0045 * sway;
	float raw = texture(depth, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw) * 2.0 - 1.0, 1.0);
	view.xyz /= view.w;
	float far = min(length(view.xyz), 200.0);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(view.xyz, 0.0)).xyz);
	float lod = mix(3.4, 0.35, clear) + min(far, 12.0) * mix(0.14, 0.03, clear);
	vec3 seen = textureLod(screen, uv, min(lod, 5.0)).rgb;
	vec3 water = mix(mix(vec3(0.055, 0.19, 0.225), vec3(0.008, 0.034, 0.050), deep), mix(vec3(0.07, 0.29, 0.34), vec3(0.016, 0.085, 0.120), deep), clear);
	// Oberfläche von unten
	float up = ray.y > 0.02 ? (surface_y - eye.y) / ray.y : 1e5;
	if (up < far) {
		vec2 p = (eye + ray * up).xz;
		float glint = sin(p.x * 2.3 + TIME * 1.2 + sin(p.y * 1.7 - TIME)) * sin(p.y * 2.9 - TIME * 1.4 + sin(p.x * 1.9));
		seen = mix(seen, vec3(0.22, 0.47, 0.50) * (0.75 + 0.45 * smoothstep(0.35, 0.95, glint)), 0.72);
		far = up;
	}
	float haze = 1.0 - exp(-far * mix(0.42, 0.050, clear) * (1.0 + deep * mix(0.7, 0.35, clear)));
	seen *= mix(vec3(0.42, 0.72, 0.74), vec3(1.00, 1.42, 1.45), clear) * mix(1.0, mix(0.34, 0.85, clear), deep);
	seen = mix(seen, water, haze);
	vec2 edge = SCREEN_UV - 0.5;
	float rim = dot(edge, edge) * 2.0;
	seen *= 1.0 - smoothstep(0.12, 1.0, rim) * mix(0.75, 0.35, clear);
	seen *= 1.0 - choke * smoothstep(0.55 - choke * 0.55, 0.9 - choke * 0.55, sqrt(rim) + 0.15);
	ALBEDO = seen;
}
