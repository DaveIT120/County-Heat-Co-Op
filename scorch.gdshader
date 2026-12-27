shader_type spatial;
// Verkohlter Boden nach Explosionen und Feuer. INSTANCE_CUSTOM: Zufall, Startzeit, Ende.
render_mode depth_draw_never, shadows_disabled, cull_disabled;
uniform float now = 0.0;
varying flat vec4 look;

void vertex() {
	look = INSTANCE_CUSTOM;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	float rays = 0.10 * sin(angle * 7.0 + look.r * 30.0) + 0.09 * sin(angle * 13.0 + look.r * 71.0) + 0.05 * sin(angle * 29.0);
	float edge = 1.0 - length(p) + rays - 0.12;
	float grit = hash(floor((p + look.r) * 26.0));
	float shown = smoothstep(0.0, 0.34, edge + (grit - 0.5) * 0.16);
	ALBEDO = mix(vec3(0.075, 0.066, 0.058), vec3(0.012), smoothstep(0.2, 0.7, edge)) * (0.75 + grit * 0.5);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	ALPHA = shown * 0.93 * (1.0 - smoothstep(look.b - 8.0, look.b, now));
}
