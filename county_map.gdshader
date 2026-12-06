shader_type canvas_item;
render_mode unshaded;

uniform vec2 center_m = vec2(0.0);
uniform float span_m = 4096.0;

void fragment() {
	vec2 position_m = center_m + (UV - vec2(0.5)) * span_m;
	vec2 location = position_m / 4096.0 + vec2(0.5);
	if (location.x < 0.0 || location.x > 1.0 || location.y < 0.0 || location.y > 1.0) {
		COLOR = vec4(0.061, 0.088, 0.099, 1.0);
	} else {
		vec3 data = texture(TEXTURE, location).rgb;
		float metro = (1.0 - smoothstep(0.88, 1.06, abs(position_m.x) / 690.0)) *
			(1.0 - smoothstep(0.86, 1.04, abs(position_m.y) / 490.0));
		vec3 ground = mix(vec3(0.15, 0.24, 0.21), vec3(0.214, 0.263, 0.244), metro);
		vec2 chart = abs(fract(position_m / (span_m > 1200.0 ? 500.0 : 50.0) + vec2(0.5)) - vec2(0.5));
		float grid = 1.0 - smoothstep(0.006, 0.019, min(chart.x, chart.y));
		ground += grid * 0.028;
		vec3 shape = mix(ground, vec3(0.29, 0.37, 0.41), smoothstep(0.16, 0.77, data.b));
		shape = mix(shape, vec3(0.73, 0.68, 0.56), smoothstep(0.05, 0.74, data.r));
		COLOR = vec4(shape, 1.0);
	}
}
