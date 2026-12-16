shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

varying float distance_fade;
varying float offset;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 center = (VIEW_MATRIX * vec4(origin, 1.0)).xyz;
	distance_fade = 1.0 - smoothstep(13.0, 27.0, length(center));
	offset = dot(origin, vec3(0.37, 0.59, 0.21));
	POSITION = PROJECTION_MATRIX * vec4(center + VERTEX, 1.0);
}

float sparkle(vec2 p) {
	p = abs(p);
	float diamond = 1.0 - smoothstep(0.055, 0.18, p.x + p.y);
	float arms = (1.0 - smoothstep(0.004, 0.035, min(p.x, p.y)))
		* (1.0 - smoothstep(0.035, 0.46, max(p.x, p.y)));
	return max(diamond, arms);
}

void fragment() {
	vec2 p = UV - 0.5;
	float phase = TIME * 3.4 + offset;
	float pulse = 0.40 + 0.60 * pow(0.5 + 0.5 * sin(phase), 2.0);
	float main = sparkle(p) * pulse;
	vec2 orbit = vec2(cos(phase * 0.4), sin(phase * 0.4)) * 0.30;
	float accent = sparkle((p - orbit) * 2.5) * 0.42 * (1.0 - pulse);
	ALBEDO = vec3(1.0, 0.81, 0.46);
	ALPHA = max(main, accent) * distance_fade * 0.88;
}
