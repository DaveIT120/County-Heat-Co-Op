shader_type spatial;
// Autoscheiben: 0 heil, dazwischen Sprünge, ab 1 herausgeschossen (nur Zacken am Rand bleiben).
// state: Windschutzscheibe, Heck, links, rechts. pane -1: Scheibe aus der Lage im Wagen bestimmen.
render_mode cull_disabled, depth_draw_never;
uniform vec4 state = vec4(0.0);
uniform vec4 tint : source_color = vec4(0.44, 0.65, 0.74, 0.26);
uniform int pane = -1;
varying vec3 at;
varying vec3 way;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float web(vec2 p, vec2 c) {
	vec2 d = p - c;
	float r = length(d);
	float a = atan(d.y, d.x);
	float ray = abs(fract(a * 1.59 + hash(c) * 3.0 + sin(r * 9.0) * 0.12) - 0.5);
	float spoke = smoothstep(0.035 / max(r * 5.0, 0.25), 0.0, ray) * smoothstep(0.42, 0.05, r);
	float ring = smoothstep(0.10, 0.0, abs(fract(r * 11.0 + sin(a * 6.0) * 0.16) - 0.5)) * smoothstep(0.26, 0.04, r);
	return clamp(spoke + ring * 0.6 + smoothstep(0.022, 0.012, r), 0.0, 1.0);
}

void vertex() {
	at = VERTEX;
	way = NORMAL;
}

void fragment() {
	int side = pane;
	if (side < 0) {
		vec3 n = abs(way);
		side = n.x > max(n.y * 0.8, n.z) ? (at.x < 0.0 ? 2 : 3) : (at.z < 0.35 ? 0 : 1);
	}
	float hurt = state[side];
	vec2 p = side >= 2 ? at.zy : at.xy;
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
	ROUGHNESS = 0.16;
	if (hurt >= 0.999) {
		// Übrig bleiben Zacken in einem groben Muster.
		float bits = hash(floor(p * 7.0) + float(side) * 3.7);
		vec2 f = fract(p * 7.0) - 0.5;
		if (bits < 0.80 || f.x + f.y * (bits - 0.9) * 8.0 > 0.0) discard;
		ALBEDO = vec3(0.75, 0.84, 0.88);
		ALPHA = 0.55;
	} else if (hurt > 0.01) {
		float lines = 0.0;
		int holes = 1 + int(hurt * 4.0);
		for (int i = 0; i < holes; i++) {
			vec2 c = vec2((hash(vec2(float(i), float(side))) - 0.5) * 1.0, (side >= 2 ? 1.30 : 1.32) + (hash(vec2(float(side), float(i) + 4.0)) - 0.5) * 0.26);
			if (pane >= 0) c.y -= 1.32;
			lines = max(lines, web(p, c));
		}
		ALBEDO = mix(tint.rgb, vec3(0.92, 0.96, 0.98), lines);
		ALPHA = max(tint.a + hurt * 0.12, lines * 0.85);
	}
}
