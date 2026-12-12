shader_type spatial;

varying vec2 metre;
uniform vec4 tint : source_color;
uniform int pattern = 0;

void vertex() {
	metre = VERTEX.xz;
}

void fragment() {
	vec2 at = metre;
	vec2 grain = floor(at * 27.0);
	float noise = fract(sin(dot(grain,vec2(12.9898,78.233)))*43758.5453);
	float shade = 0.94 + 0.10 * noise;
	if (pattern == 1 || pattern == 3) {
		vec2 tiles = at / (pattern == 1 ? 0.24 : 0.62);
		vec2 joint = abs(fract(tiles) - 0.5);
		float edge = smoothstep(0.465,0.495,max(joint.x,joint.y));
		float checker = mod(floor(tiles.x)+floor(tiles.y),2.0);
		shade = mix(shade,0.72,edge);
		if (pattern == 1) {
			ALBEDO = mix(tint.rgb,vec3(0.83,0.86,0.78),checker)*shade;
		} else {
			ALBEDO = tint.rgb*shade;
		}
	} else if (pattern == 2) {
		float offset = mod(floor(at.x/0.22)*0.43,1.3);
		float edge = max(step(0.96,fract(at.x/0.22)),step(0.98,fract((at.y+offset)/1.3)));
		ALBEDO = tint.rgb*mix(shade,0.65,edge);
	} else if (pattern == 4) {
		float vein = pow(0.5+0.5*sin(at.x*10.0+at.y*5.0+sin(at.y*6.0)),24.0);
		ALBEDO = tint.rgb*(0.99-vein*0.19);
	} else {
		ALBEDO = tint.rgb*shade;
	}
	ROUGHNESS = pattern == 4 || pattern == 1 ? 0.54 : 0.86;
}
