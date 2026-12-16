shader_type spatial;
uniform vec3 tint : source_color = vec3(0.47,0.29,0.2);
varying vec3 world_at;
void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz);
	vec2 at = vec2(abs(normal.x)>0.5 ? world_at.z : world_at.x, world_at.y);
	at.x += mod(floor(at.y/0.115),2.0)*0.139;
	vec2 brick = at/vec2(0.278,0.115);
	vec2 uv = fract(brick);
	vec2 dist = min(uv,1.0-uv);
	float seam = smoothstep(0.009,0.031,min(dist.x,dist.y*0.67));
	float tone = fract(sin(dot(floor(brick),vec2(51.34,21.97)))*13739.51);
	ALBEDO = mix(tint*0.50,tint*(0.78+tone*0.34),seam);
	ROUGHNESS = 0.91;
}
