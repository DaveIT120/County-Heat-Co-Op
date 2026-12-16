shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 boss_feet;
uniform bool compatibility = true;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, compatibility ? depth * 2.0 - 1.0 : depth);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	vec3 offset = world - boss_feet;
	float keep = (1.0 - smoothstep(0.74, 0.93, length(offset.xz))) * step(0.06, offset.y) * step(offset.y, 2.20);
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(vec3(luma), color, keep);
	ALPHA = 1.0;
}
