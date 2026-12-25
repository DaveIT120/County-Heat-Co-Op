shader_type sky;

uniform vec3 sky_top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform float sun_visibility = 1.0;
uniform float daylight = 1.0;
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
uniform float moon_visibility = 0.0;

void sky() {
	float height = smoothstep(0.0, 0.85, EYEDIR.y);
	vec3 base = mix(horizon, sky_top, height);
	float direction = dot(normalize(sun_direction), EYEDIR);
	float disk = smoothstep(0.99972, 0.99985, direction) * sun_visibility;
	float halo = pow(max(0.0, direction), 145.0) * sun_visibility * 0.18;
	vec2 grid = floor(SKY_COORDS * vec2(760.0, 480.0));
	float random = fract(sin(dot(grid, vec2(127.1, 311.7))) * 43758.5453);
	float stars = step(0.9988, random) * (1.0 - daylight) * height * 0.34;
	float moon = dot(normalize(moon_direction), EYEDIR);
	float moon_disk = smoothstep(0.99930, 0.99945, moon) * moon_visibility;
	float moon_halo = pow(max(0.0, moon), 260.0) * moon_visibility * 0.16;
	COLOR = base + vec3(0.80, 0.88, 1.0) * (moon_disk * 0.95 + moon_halo) + vec3(1.0, 0.73, 0.39) * (disk * 3.5 + halo) + stars;
}
