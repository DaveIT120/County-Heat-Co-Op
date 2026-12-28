shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Zimmer entfernter Häuser: Jeder Quader ist ein Raum, dunkel oder mit Licht. Die Hauswand verdeckt den
// Quader, gerechnet wird darum nur an Fenstern und offenen Türen.
#include "res://night_light.gdshaderinc"

uniform sampler2D depth_view : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_view : hint_screen_texture, repeat_disable, filter_nearest;
uniform float strength = 0.0;

varying flat mat4 to_room;
varying flat vec3 size;
varying flat float lit;
varying flat float shown;

void vertex() {
	to_room = inverse(MODEL_MATRIX);
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lit = INSTANCE_CUSTOM.r;
	shown = 1.0 - smoothstep(165.0, 215.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
}

void fragment() {
	float depth = texture(depth_view, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 at = (to_room * INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz * size;
	vec3 eye = (to_room * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * size;
	vec3 normal = normalize(cross(dFdx(at), dFdy(at)) + vec3(0.0, 1e-7, 0.0));
	normal *= sign(dot(normal, eye - at) + 1e-6);
	// Etwas ins Zimmer hinein messen: Die Wand liegt genau auf der Grenze und würde sonst flackern.
	vec3 over = abs(at + normal * 0.045 + normalize(eye - at) * 0.02) - size * 0.5;
	if (max(over.x, max(over.y, over.z)) > 0.0) {
		discard;
	}
	vec3 scene = texture(screen_view, SCREEN_UV).rgb;
	vec3 result = scene * DARK_ROOM;
	if (lit > 0.5) {
		result = lit_room(scene, at, normal, vec3(0.0, size.y * 0.5 - 0.55, 0.0));
	}
	ALBEDO = mix(scene, result, strength * shown);
	ALPHA = 1.0;
}
