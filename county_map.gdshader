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
	float slope = altitude - texture(relief,location + vec2(-0.006, -0.006)).r;
	float terrace = floor(altitude * 7.0) / 7.0;
	vec3 ground = mix(vec3(0.88, 0.88, 0.83),vec3(0.53, 0.57, 0.52), smoothstep(0.03,0.72,terrace));
	ground += clamp(slope * 0.73,-0.10,0.075);
	float apron = data.b * (1.0-data.r);
	ground = mix(ground,vec3(0.77,0.78,0.72),apron * smoothstep(0.0,0.65,data.g) * 0.7);
	float px = clamp(length(fwidth(location)) * 0.65, 0.00029, 0.00155);
	float border = max(max(texture(TEXTURE,location+vec2(px,0)).r,texture(TEXTURE,location-vec2(px,0)).r),
		max(texture(TEXTURE,location+vec2(0,px)).r,texture(TEXTURE,location-vec2(0,px)).r));
	float line = smoothstep(0.045,0.45,border);
	vec3 shape = mix(ground,vec3(0.39,0.43,0.39),line);
	shape = mix(shape,vec3(0.982,0.979,0.940),smoothstep(0.04,0.74,data.r));
	float center_line = data.r * data.g * (1.0-data.b);
	shape = mix(shape,vec3(0.87,0.70,0.28),smoothstep(0.07,0.61,center_line) * (1.0 - smoothstep(360.0,1250.0,span_m)));
	if (any(lessThan(location,vec2(0.0))) || any(greaterThan(location,vec2(1.0)))) {
		shape = vec3(0.16,0.24,0.25);
	}
	COLOR = vec4(shape,1.0);
}
