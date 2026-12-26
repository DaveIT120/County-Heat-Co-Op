shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Zimmer von außen gesehen: Jeder Quader ist ein Raum. Was hinter der Scheibe in diesem Raum liegt, wird
// fast schwarz (kein Licht an) oder warm hell (Licht an). Die Hauswand verdeckt den Quader, gerechnet wird
// darum nur an Fenstern und offenen Türen.

uniform sampler2D depth_view : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_view : hint_screen_texture, repeat_disable, filter_nearest;
uniform float strength = 0.0;
// Taschenlampen, die gerade hineinleuchten: Ort und Reichweite, Richtung und Kosinus des Öffnungswinkels.
uniform vec4 torch_at[5];
uniform vec4 torch_aim[5];

varying flat mat4 to_room;
varying flat vec4 state;

void vertex() {
	to_room = inverse(MODEL_MATRIX);
	state = INSTANCE_CUSTOM;
}

void fragment() {
	float depth = texture(depth_view, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	vec3 inside = abs((to_room * vec4(world, 1.0)).xyz);
	if (max(inside.x, max(inside.y, inside.z)) > 0.5) {
		discard;
	}
	vec3 scene = texture(screen_view, SCREEN_UV).rgb;
	float torch = 0.0;
	for (int i = 0; i < 5; i++) {
		vec3 ray = world - torch_at[i].xyz;
		float far = length(ray);
		if (far < torch_at[i].w) {
			float cone = smoothstep(torch_aim[i].w, mix(torch_aim[i].w, 1.0, 0.45), dot(ray / max(far, 0.01), torch_aim[i].xyz));
			torch = max(torch, cone * (1.0 - far / torch_at[i].w * 0.6));
		}
	}
	vec3 dark = scene * 0.045;
	// Echte Lampe (nah dran) unverändert lassen, sonst warmes Licht nachbilden.
	vec3 warm = mix(scene * vec3(2.3, 1.95, 1.45) + vec3(0.040, 0.028, 0.012), scene, state.g);
	vec3 result = mix(dark, warm, state.r);
	ALBEDO = mix(scene, max(result, scene * torch), strength);
	ALPHA = 1.0;
}
