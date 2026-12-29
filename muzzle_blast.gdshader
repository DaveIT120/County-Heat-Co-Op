shader_type spatial;
// Mündungsfeuer und Pulverdampf (muzzle_blast.gd). INSTANCE_CUSTOM: Art (0 Stern, 1 Flammenzunge, 2 Funke, 3 Rauch),
// Zufall, Alter 0..1, Stärke. Feuer addiert, Rauch deckt.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float daylight = 1.0;
// Die Waffenbühne ist durchsichtig: Dort muss auch das Feuer Deckung haben, sonst verschwindet es beim Zusammensetzen.
uniform bool staged = false;
varying flat vec4 info;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.30 + noise(p * 4.3 + 1.7) * 0.15; }

void vertex() {
	info = INSTANCE_CUSTOM;
	if (info.x < 0.5 || info.x > 2.5) {
		// Stern und Rauch schauen immer zur Kamera, gedreht nach Zufall.
		float size = length(MODEL_MATRIX[0].xyz);
		float a = info.y * 6.283 + (info.x > 2.5 ? info.z * (info.y - 0.5) * 1.6 : 0.0);
		vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * size;
		vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(q, 0.0), 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float seed = info.y * 37.0;
	float left = 1.0 - info.z;
	vec3 color = vec3(0.0);
	float cover = 0.0;
	if (info.x < 0.5) {
		float r = length(p);
		float a = atan(p.y, p.x);
		float rays = 0.45 + 0.35 * pow(abs(cos(a * 2.5 + seed)), 6.0) + 0.20 * noise(vec2(a * 3.0, seed));
		float glow = smoothstep(rays, rays * 0.25, r) + 0.35 * smoothstep(1.0, 0.0, r) * smoothstep(1.0, 0.0, r);
		color = mix(vec3(1.0, 0.36, 0.06), vec3(1.0, 0.93, 0.70), smoothstep(0.55, 0.05, r)) * glow * left * 1.6 * info.w;
	} else if (info.x < 1.5) {
		// Zunge: v = 0 an der Mündung, 1 an der Spitze.
		float along = UV.y;
		float wide = (0.16 + 0.95 * sin(pow(along, 0.62) * 3.14159)) * (1.0 - along * 0.55);
		float ripple = (noise(vec2(p.x * 3.0 + seed, along * 5.0 - info.z * 7.0)) - 0.5) * 0.9;
		float body = smoothstep(wide, wide * 0.15, abs(p.x) + ripple * along * 0.6) * smoothstep(1.0, 0.65, along + ripple * 0.3);
		color = mix(vec3(1.0, 0.30, 0.04), vec3(1.0, 0.90, 0.62), smoothstep(0.35, 0.95, body) * (1.0 - along * 0.7)) * body * left * 1.7 * info.w;
	} else if (info.x < 2.5) {
		float line = smoothstep(1.0, 0.0, abs(p.x)) * smoothstep(1.0, 0.5, abs(p.y));
		color = vec3(1.0, 0.66, 0.26) * line * left * 2.0 * info.w;
	} else {
		float r = length(p);
		float fray = cloud(p * 1.7 + vec2(seed, info.z * 0.9));
		float shape = smoothstep(1.0, 0.25, r + (fray - 0.5) * 0.95);
		float fade = smoothstep(0.0, 0.10, info.z) * pow(left, 1.6);
		cover = shape * fade * info.w;
		// Am Anfang noch vom Feuer beleuchtet.
		vec3 smoke = mix(vec3(0.66, 0.65, 0.63), vec3(0.44, 0.44, 0.45), fray) * daylight + vec3(0.9, 0.45, 0.16) * smoothstep(0.10, 0.0, info.z);
		color = smoke * cover;
	}
	if (staged && info.x < 2.5) {
		cover = clamp(max(color.r, max(color.g, color.b)), 0.0, 1.0);
		color = min(color, vec3(1.0));
	}
	ALBEDO = color;
	ALPHA = clamp(cover, 0.0, 1.0);
}
