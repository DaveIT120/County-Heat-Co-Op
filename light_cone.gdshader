shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Scheinwerfer und Taschenlampen im Freien, auf alles projiziert, was im Bild zu sehen ist. Echte Lampen
// fallen auf großen Flächen wie der Straße aus: Der Renderer erlaubt nur acht je Mesh.

uniform sampler2D depth_view : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_view : hint_screen_texture, repeat_disable, filter_nearest;
uniform float night = 1.0;

varying flat mat4 to_lamp;
varying flat vec4 lamp; // r Reichweite, g halber Abstand der zwei Lampen (negativ: eine Lampe, Stärke), b Kosinus außen, a Kosinus innen; b = -2: rundum

void vertex() {
	// Der Quader steckt schon im Mesh, die Instanz selbst ist nicht skaliert.
	to_lamp = inverse(MODEL_MATRIX);
	lamp = INSTANCE_CUSTOM;
}

float shine(vec3 at, vec3 normal, float side) {
	vec3 ray = at - vec3(side, 0.0, 0.0);
	float far = length(ray);
	vec3 way = ray / max(far, 0.05);
	float cone = smoothstep(lamp.b, lamp.a, -way.z);
	float fade = 1.0 - smoothstep(0.35, 1.0, far / lamp.r);
	float facing = 0.35 + 0.65 * abs(dot(normal, way));
	return cone * fade * facing / (1.0 + far * far * 0.006);
}

void fragment() {
	float depth = texture(depth_view, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 at = (to_lamp * INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	bool round = lamp.b < -1.5;
	if (round ? length(at) > lamp.r : at.z > -0.05 || -at.z > lamp.r) {
		discard;
	}
	vec3 normal = normalize(cross(dFdx(at), dFdy(at)) + vec3(0.0, 1e-7, 0.0));
	float light = lamp.g > 0.01 ? shine(at, normal, lamp.g) + shine(at, normal, -lamp.g) : shine(at, normal, 0.0) * -lamp.g;
	if (round) {
		// Handylicht: ein weicher Kreis um den Spieler.
		float near = 1.0 - smoothstep(0.25, 1.0, length(at) / lamp.r);
		light = near * (0.45 + 0.55 * abs(dot(normal, normalize(at)))) * -lamp.g;
	}
	// Nah dran nicht überstrahlen.
	light = light / (1.0 + light * 0.30);
	vec3 scene = texture(screen_view, SCREEN_UV).rgb;
	// Das Mondlicht ist blau; geteilt durch diese Farbe bleibt etwa die Eigenfarbe der Fläche.
	vec3 surface = min(scene / vec3(0.74, 0.86, 1.06), vec3(0.34));
	ALBEDO = surface * vec3(1.0, 0.95, 0.80) * light * mix(0.35, 3.3, night);
}
