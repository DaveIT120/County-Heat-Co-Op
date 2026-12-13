shader_type canvas_item;
render_mode unshaded;

uniform vec2 center_m = vec2(0.0);
uniform float span_m = 4096.0;
uniform sampler2D relief : filter_linear, repeat_disable;

void fragment() {
	vec2 position_m = center_m + (UV - vec2(0.5)) * span_m;
	vec2 location = position_m / 4096.0 + vec2(0.5);
	vec3 data = texture(TEXTURE, location).rgb;
	float altitude = texture(relief,location).r;
	float terrace = floor(altitude * 7.0) / 7.0;
	vec3 ground = mix(vec3(0.88, 0.88, 0.83),vec3(0.53, 0.57, 0.52), smoothstep(0.03,0.72,terrace));
	float apron = data.b * (1.0-data.r);
	ground = mix(ground,vec3(0.77,0.78,0.72),apron * smoothstep(0.0,0.65,data.g) * 0.7);
	vec3 shape = mix(ground,vec3(0.39,0.43,0.39),smoothstep(0.04,0.23,data.r));
	shape = mix(shape,vec3(0.982,0.979,0.940),smoothstep(0.19,0.74,data.r));
	float center_line = data.r * data.g * (1.0-data.b);
	shape = mix(shape,vec3(0.87,0.70,0.28),smoothstep(0.07,0.61,center_line) * (1.0 - smoothstep(360.0,1250.0,span_m)));
	if (any(lessThan(location,vec2(0.0))) || any(greaterThan(location,vec2(1.0)))) {
		shape = vec3(0.16,0.24,0.25);
	}
	COLOR = vec4(shape,1.0);
}
