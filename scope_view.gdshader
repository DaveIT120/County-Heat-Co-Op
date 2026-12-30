shader_type canvas_item;
render_mode unshaded;

uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float aperture : hint_range(0.025, 0.5) = 0.12;
uniform bool sniper = false;
uniform bool lens_pass = false;
uniform float lens_zoom = 1.0;
// Neigung der Waffe beim Lehnen: Das Fadenkreuz kippt mit.
uniform float cant = 0.0;
uniform sampler2D world_view : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float distance_from_center = length(p);
	float pixel = SCREEN_PIXEL_SIZE.y;
	float rim = smoothstep(aperture * 0.92, aperture * 1.02, distance_from_center);
	float edge = smoothstep(aperture * 0.61, aperture, distance_from_center);
	float turn_c = cos(cant);
	float turn_s = sin(cant);
	p = vec2(p.x * turn_c - p.y * turn_s, p.x * turn_s + p.y * turn_c);
	vec2 axes = abs(p);
	float weight = max(pixel * 0.72, aperture * 0.0018);
	float heavy_ends = smoothstep(aperture * 0.28, aperture * 0.43, max(axes.x, axes.y));
	float crosshair = 1.0 - smoothstep(weight, weight + pixel * 0.7,
		min(axes.x, axes.y) - heavy_ends * max(pixel * 0.8, aperture * 0.0075));
	crosshair *= (1.0 - smoothstep(aperture * 0.81, aperture * 0.88, distance_from_center));
	if (sniper) {
		vec2 graduations = abs(vec2(mod(p.x + aperture * 0.08, aperture * 0.16),
			mod(p.y + aperture * 0.08, aperture * 0.16)) - aperture * 0.08);
		float ticks_x = step(pixel * 2.0, axes.x) * (1.0 - smoothstep(weight, weight + pixel, graduations.x));
		float ticks_y = step(pixel * 2.0, axes.y) * (1.0 - smoothstep(weight, weight + pixel, graduations.y));
		float ticks = max(ticks_x * (1.0 - step(aperture * 0.06, axes.y)),
			ticks_y * (1.0 - step(aperture * 0.06, axes.x)));
		crosshair = max(crosshair, ticks * (1.0 - step(aperture * 0.73, distance_from_center)));
	}
	float dot_size = max(pixel, aperture * 0.004);
	float dot = 1.0 - smoothstep(dot_size, dot_size + pixel, distance_from_center);
	vec3 shade = vec3(0.026, 0.033, 0.039);
	if (lens_pass) {
		vec3 scene = texture(world_view, (SCREEN_UV - vec2(0.5)) / lens_zoom + vec2(0.5)).rgb;
		vec3 glass = mix(scene * vec3(0.97, 1.0, 0.98), shade, edge * 0.35);
		vec3 marks = mix(shade, vec3(1.0, 0.69, 0.34), dot);
		vec3 sight = mix(glass, marks, max(crosshair * 0.90, dot));
		if (sniper) {
			COLOR = vec4(sight * (1.0 - rim), opacity);
		} else {
			COLOR = vec4(sight, (1.0 - rim) * opacity);
		}
	} else {
		COLOR = vec4(shade, rim * 0.89 * opacity);
	}
}
