shader_type spatial;

uniform vec3 plaster_tint : source_color = vec3(0.914,0.851,0.753);
varying vec3 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 axis = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz);
	vec2 at = vec2(abs(axis.x)>0.5 ? world_at.z : world_at.x, world_at.y);
	vec2 grain = floor(at*94.0);
	float fleck = fract(sin(dot(grain,vec2(71.11,19.74)))*41615.41)*0.064-0.032;
	float sweep = sin(at.x*10.4+sin(at.y*8.6))*cos(at.y*13.8)*0.014;
	ALBEDO = plaster_tint*(1.0+fleck+sweep);
	ROUGHNESS = 0.96;
}
