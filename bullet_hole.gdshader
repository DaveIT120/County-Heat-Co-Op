shader_type spatial;
render_mode unshaded, cull_disabled;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float angle = atan(p.y, p.x);
	float radius = length(p) + 0.055 * sin(angle * 9.0) + 0.025 * cos(angle * 17.0);
	if (radius > 0.92) {
		discard;
	}
	vec3 center = vec3(0.055, 0.045, 0.036);
	vec3 rim = vec3(0.26, 0.21, 0.16);
	ALBEDO = mix(center, rim, smoothstep(0.47, 0.90, radius));
}
