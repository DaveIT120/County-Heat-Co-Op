shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
// Wasseroberfläche von oben und unten. Wellen nur im Licht, das Netz bleibt flach.
uniform vec4 tint : source_color = vec4(0.12, 0.43, 0.52, 1.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 wave(vec2 p) {
	vec2 s = vec2(0.0);
	s += vec2(0.8, 0.6) * cos(dot(p, vec2(0.8, 0.6)) * 2.1 + TIME * 1.1);
	s += vec2(-0.5, 0.86) * cos(dot(p, vec2(-0.5, 0.86)) * 3.7 - TIME * 1.5) * 0.7;
	s += vec2(0.95, -0.3) * cos(dot(p, vec2(0.95, -0.3)) * 6.3 + TIME * 2.1) * 0.4;
	return s;
}

void fragment() {
	vec2 slope = wave(at.xz) * 0.055;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	if (!FRONT_FACING) {
		up = -up;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float foam = smoothstep(1.35, 2.0, abs(slope.x + slope.y) * 18.0);
	ALBEDO = mix(tint.rgb, vec3(0.62, 0.83, 0.88), rim * 0.55 + foam * 0.25);
	ALPHA = FRONT_FACING ? mix(0.62, 0.9, rim) : 0.55;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
