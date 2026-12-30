shader_type spatial;
render_mode cull_back;
// Reihenhäuser der Altstadt (city_infill.gd). Jedes Haus ist ein einziger Würfel; Fenster, Rahmen, Läden, Sockel und
// Schmutz rechnet der Shader aus den Metern an der Wand. INSTANCE_CUSTOM: Seed, Etagen, Art.
uniform float night = 0.0;
// Fernansicht: nur Häuser zeigen, deren Kachel die Nahansicht nicht mehr zeichnet.
uniform float beyond = 0.0;
uniform float tile = 64.0;
varying vec2 wall; // Meter an der Wand entlang ab Mitte, Höhe
varying float wide;
varying float up;
varying flat float seed;
varying flat float levels;
varying flat float front;
varying flat float japan; // 1: Kurogane, Fachwerk mit Papierfenstern
varying flat float gate; // 1: Haustür ist ausgeschnitten, dahinter steht row_house.gd

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 at = VERTEX * size;
	bool side = abs(NORMAL.x) > 0.5;
	wall = vec2(side ? at.z : at.x, at.y + size.y * 0.5);
	wide = side ? size.z : size.x;
	up = size.y;
	front = NORMAL.z > 0.5 ? 1.0 : 0.0;
	seed = INSTANCE_CUSTOM.x + (side ? 0.13 : 0.0) + (NORMAL.x + NORMAL.z < 0.0 ? 0.37 : 0.0);
	levels = INSTANCE_CUSTOM.y;
	gate = INSTANCE_CUSTOM.z;
	japan = INSTANCE_CUSTOM.w;
	if (beyond > 0.0) {
		vec3 centre = MODEL_MATRIX[3].xyz;
		vec2 middle = (floor(centre.xz / tile) + 0.5) * tile;
		if (distance(CAMERA_POSITION_WORLD.xz, middle) < beyond) {
			VERTEX = vec3(0.0);
		}
	}
}

void fragment() {
	if (gate > 0.5 && front > 0.5 && abs(wall.x) < 0.64 && wall.y < 2.27) {
		discard;
	}
	vec3 paint = COLOR.rgb;
	float storey = up / max(levels, 1.0);
	float level = floor(wall.y / storey);
	float h = wall.y - level * storey;
	float soft = max(fwidth(wall.x), fwidth(wall.y)) * 0.8;
	// Putz oder Ziegel
	float blotch = hash(floor(wall * 0.9) + seed) * 0.05;
	paint *= 0.94 + blotch;
	if (fract(seed * 7.31) > 0.62 && japan < 0.5) {
		vec2 brick = vec2(wall.x * 3.6 + step(1.0, mod(wall.y * 11.0, 2.0)) * 0.5, wall.y * 11.0);
		vec2 f = fract(brick);
		float joint = max(step(f.x, 0.07), step(f.y, 0.13));
		float sharp = 1.0 - smoothstep(0.16, 0.42, max(fwidth(brick.x), fwidth(brick.y)));
		paint *= mix(0.93, mix(0.90 + 0.18 * hash(floor(brick)), 0.72, joint), sharp);
	}
	// Sockel, Geschossband, Schmutz nach unten
	paint = mix(paint, vec3(0.36, 0.34, 0.31), 1.0 - smoothstep(0.62 - soft, 0.62 + soft, wall.y));
	paint = mix(paint, paint * 1.18, step(0.5, level) * (1.0 - smoothstep(0.10, 0.10 + soft, h)));
	paint *= mix(0.74, 1.0, smoothstep(0.0, 3.6, wall.y));
	vec3 glow = vec3(0.0);
	float shine = 0.92;
	if (abs(NORMAL.y) < 2.0 && levels > 0.5) {
		float count = max(1.0, floor((wide - 0.7) / 2.15));
		float cell = wide / count;
		float column = floor((wall.x + wide * 0.5) / cell);
		float x = wall.x + wide * 0.5 - (column + 0.5) * cell;
		float pick = hash(vec2(column + 3.0, level + 1.0) + seed * 17.0);
		// Vorn steht die Tür in der Mitte; an den Seiten sind weniger Fenster.
		bool open = front > 0.5 ? !(level < 0.5 && abs(column - floor(count * 0.5)) < 0.5) : pick < 0.52 && level > 0.5;
		if (open && wide > 2.6) {
			vec2 d = abs(vec2(x, h - storey * 0.53)) - vec2(0.50, 0.68);
			float edge = max(d.x, d.y);
			float frame = 1.0 - smoothstep(0.10, 0.10 + soft, edge);
			float pane = 1.0 - smoothstep(-0.02, -0.02 + soft, edge);
			float bars = max(1.0 - smoothstep(0.03, 0.03 + soft, abs(x)), 1.0 - smoothstep(0.03, 0.03 + soft, abs(h - storey * 0.60)));
			if (fract(seed * 3.77) > 0.45 && japan < 0.5) {
				// Fensterläden
				vec2 s = abs(vec2(abs(x) - 0.80, h - storey * 0.53)) - vec2(0.20, 0.72);
				float flap = 1.0 - smoothstep(0.0, soft, max(s.x, s.y));
				vec3 leaf = mix(vec3(0.20, 0.32, 0.27), mix(vec3(0.36, 0.20, 0.16), vec3(0.22, 0.29, 0.40), step(0.5, fract(seed * 9.1))), step(0.33, fract(seed * 5.3)));
				paint = mix(paint, leaf * (0.86 + 0.14 * step(0.5, fract(h * 9.0))), flap * step(1.05, cell * 0.5));
			}
			paint = mix(paint, vec3(0.86, 0.84, 0.77), frame);
			vec3 glass = mix(vec3(0.10, 0.14, 0.17), vec3(0.30, 0.40, 0.45), 0.35 + 0.4 * pick);
			// Vorhang
			glass = mix(glass, vec3(0.62, 0.58, 0.50), step(0.55, fract(pick * 13.0)) * step(0.24, abs(x)) * 0.8);
			float lit = step(hash(vec2(column, level) + seed * 31.0), 0.26) * night;
			paint = mix(paint, glass, pane * (1.0 - bars));
			glow = vec3(1.0, 0.72, 0.38) * lit * pane * (1.0 - bars) * (0.55 + 0.35 * pick);
			shine = mix(shine, 0.25, pane * (1.0 - bars));
			if (japan > 0.5 && levels < 3.5) {
				// Papierfenster: helles Gitter, abends oft warm erleuchtet
				vec2 g = abs(fract(vec2(x * 4.0, h * 3.2)) - 0.5);
				float grid = smoothstep(0.42, 0.46, max(g.x, g.y)) * (1.0 - smoothstep(0.25, 0.7, soft * 4.0));
				float on = step(hash(vec2(column, level) + seed * 31.0), 0.46) * night;
				vec3 paper = mix(vec3(0.80, 0.77, 0.67), vec3(0.16, 0.10, 0.07), grid);
				paint = mix(paint, mix(paper, vec3(0.16, 0.10, 0.07), frame * (1.0 - pane)), max(frame, pane));
				glow = vec3(1.0, 0.66, 0.32) * on * pane * (1.0 - grid) * (0.42 + 0.3 * pick);
				shine = 0.8;
			}
		}
	}
	if (japan > 0.5 && levels > 0.5 && levels < 3.5) {
		// Dunkle Balken: Pfosten, Schwelle, Riegel
		float gap = wide / max(2.0, floor(wide / 1.9));
		float post = abs(fract((wall.x + wide * 0.5) / gap + 0.5) - 0.5) * gap;
		float beam = min(abs(h - storey + 0.10), abs(h - 0.10));
		float wood = 1.0 - smoothstep(0.075, 0.075 + soft, min(post, beam));
		wood *= step(0.62, wall.y);
		paint = mix(paint, vec3(0.135, 0.090, 0.066), wood * (1.0 - 0.8 * step(0.01, glow.r)));
	}
	ALBEDO = paint;
	EMISSION = glow;
	ROUGHNESS = shine;
}
