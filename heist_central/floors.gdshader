shader_type spatial;
uniform int surface_kind;
uniform vec3 tint : source_color = vec3(0.54, 0.41, 0.31);
varying vec3 model_point;

float noise_id(vec2 at) {
	return fract(sin(dot(at,vec2(93.91,67.37)))*43758.54);
}

void vertex() {
	model_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = model_point.xz;
	vec2 pitch = vec2(2.4,0.16);
	if (surface_kind==1) {
		pitch = vec2(2.0,0.44);
	} else if (surface_kind==2) {
		pitch = vec2(0.30);
	} else if (surface_kind==3) {
		pitch = vec2(0.6,2.4);
	} else if (surface_kind==4) {
		pitch = vec2(0.16,0.12);
	}
	float row = floor(at.y / pitch.y);
	if (surface_kind==0) {
		pitch.x = mix(1.6,2.8,noise_id(vec2(row,2.0)));
		at.x += noise_id(vec2(row,1.0))*pitch.x;
	} else if (surface_kind==4) {
		at.x += mod(row,2.0)*pitch.x*0.5;
	}
	vec2 cell = at/pitch;
	vec2 edge = min(fract(cell),1.0-fract(cell))*pitch;
	float joint = 1.0-smoothstep(0.002,0.009,min(edge.x,edge.y));
	float wear = sin(at.x*6.0+sin(at.y*14.0))*0.022+sin(at.y*105.0)*0.015;
	float lightness = 0.91+noise_id(floor(cell))*0.17+wear;
	ALBEDO = tint*lightness*(1.0-joint*0.35);
	ROUGHNESS = surface_kind==1 ? 0.45 : (surface_kind==3 ? 0.57 : 0.84);
}
