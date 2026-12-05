shader_type spatial;
varying vec2 metre;
uniform vec4 timber : source_color;
void vertex() {
	metre = VERTEX.xz;
}
void fragment() {
	float row = floor(metre.x / 0.19);
	float along = metre.y + mod(row * 0.73, 1.65);
	float board = fract(sin(dot(vec2(row,floor(along/1.65)),vec2(12.99,48.17)))*4375.3);
	vec2 joint = abs(fract(vec2(metre.x/0.19,along/1.65)+0.5)-0.5)*vec2(0.19,1.65);
	float edge = smoothstep(0.001,0.004+min(0.01,length(fwidth(metre))),min(joint.x,joint.y));
	float grain = sin(metre.x*270.0+2.0*sin(metre.y*3.1+row))*exp(-60.0*fwidth(metre.x));
	ALBEDO = timber.rgb*(0.78+0.20*board+0.035*grain)*(0.72+0.28*edge);
	ROUGHNESS = 0.53+0.15*board;
}
