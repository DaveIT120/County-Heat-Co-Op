shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Eine Flamme: steht immer aufrecht und dreht sich zur Kamera. Mitte ist der Ursprung, Größe aus der Skalierung.
varying float seed;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	seed = fract(at.x*3.1+at.z*7.7+size*13.0);
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 spot = at+side*VERTEX.x*size+vec3(0.0, VERTEX.y*size, 0.0);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(spot, 1.0);
}
void fragment() {
	vec2 p = vec2(UV.x-0.5, 1.0-UV.y);
	float t = TIME*1.9+seed*40.0;
	p.x += (noise(vec2(p.y*3.0, t*1.4))-0.5)*0.42*p.y;
	float wide = 0.40*(1.0-p.y)*smoothstep(-0.02, 0.16, p.y)+0.02;
	float body = 1.0-smoothstep(wide*0.35, wide, abs(p.x));
	float lick = noise(vec2(p.x*7.0+seed*9.0, p.y*4.0-t*2.4))*0.65+noise(vec2(p.x*15.0, p.y*9.0-t*4.2))*0.35;
	float heat = clamp(body*1.25-(1.0-lick)*(0.55+p.y*1.35), 0.0, 1.0);
	ALBEDO = mix(vec3(0.75, 0.07, 0.005), vec3(1.0, 0.42, 0.08), smoothstep(0.3, 1.0, heat))*heat*0.9;
	ALPHA = heat;
}
