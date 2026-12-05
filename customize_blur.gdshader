shader_type canvas_item;
render_mode unshaded;

uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 p = SCREEN_PIXEL_SIZE * 5.0;
	vec3 value = texture(world_screen, SCREEN_UV).rgb * 0.16;
	value += texture(world_screen, SCREEN_UV + vec2(p.x, 0.0)).rgb * 0.105;
	value += texture(world_screen, SCREEN_UV - vec2(p.x, 0.0)).rgb * 0.105;
	value += texture(world_screen, SCREEN_UV + vec2(0.0, p.y)).rgb * 0.105;
	value += texture(world_screen, SCREEN_UV - vec2(0.0, p.y)).rgb * 0.105;
	value += texture(world_screen, SCREEN_UV + p).rgb * 0.075;
	value += texture(world_screen, SCREEN_UV - p).rgb * 0.075;
	value += texture(world_screen, SCREEN_UV + vec2(p.x, -p.y)).rgb * 0.075;
	value += texture(world_screen, SCREEN_UV + vec2(-p.x, p.y)).rgb * 0.075;
	value += texture(world_screen, SCREEN_UV + vec2(p.x * 2.0, 0.0)).rgb * 0.03;
	value += texture(world_screen, SCREEN_UV - vec2(p.x * 2.0, 0.0)).rgb * 0.03;
	COLOR = vec4(value * vec3(0.55, 0.59, 0.66), 1.0);
}
