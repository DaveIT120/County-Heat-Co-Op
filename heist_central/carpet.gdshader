shader_type spatial;
uniform vec2 size = vec2(15.0,10.0);
uniform vec3 weave : source_color = vec3(0.66,0.48,0.28);
uniform vec3 edge : source_color = vec3(0.31,0.14,0.08);
uniform vec3 thread : source_color = vec3(0.82,0.65,0.36);

void fragment() {
	vec2 p = (UV-0.5)*size;
	vec2 margin = (0.5-abs(UV-0.5))*size;
	float d = min(margin.x,margin.y);
	float line = 1.0-smoothstep(0.023,0.042,abs(d-0.12));
	line = max(line,1.0-smoothstep(0.024,0.047,abs(d-0.33)));
	float diamonds = 1.0-smoothstep(0.055,0.12,abs(abs(fract(p.x*0.74)-0.5)+abs(fract(p.y*0.74)-0.5)-0.34));
	float center = 1.0-smoothstep(0.07,0.15,abs(length(p*vec2(0.77,1.0))-1.1));
	vec3 color = mix(weave,thread,diamonds*0.22+center*0.36);
	color = mix(color,edge,1.0-smoothstep(0.43,0.48,d));
	ALBEDO = mix(color,thread,line*0.68)*(0.97+0.03*sin(p.x*121.0)*sin(p.y*139.0));
	ROUGHNESS = 0.99;
}
