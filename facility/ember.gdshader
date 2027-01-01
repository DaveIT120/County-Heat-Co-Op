shader_type spatial;
render_mode cull_back;
// Verkohlte Haut mit Glut in den Rissen: Was im Modell orange gemalt ist, leuchtet und atmet.
varying vec3 spot;
void vertex() { spot = VERTEX; }
void fragment() {
	vec3 c = COLOR.rgb;
	float hot = smoothstep(0.14, 0.55, c.r-c.b);
	float breath = 0.65+0.35*sin(TIME*2.3+spot.y*6.0)+0.18*sin(TIME*11.0+spot.x*30.0+spot.y*17.0);
	ALBEDO = mix(c*0.8, vec3(0.02), hot);
	ROUGHNESS = 0.9;
	EMISSION = vec3(c.r, c.g*0.45, c.b*0.15)*hot*breath*1.7;
}
