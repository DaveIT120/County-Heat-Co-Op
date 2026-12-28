shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Das Haus, in oder vor dem man steht. Licht bleibt in seinem Raum; hinaus kommt es nur durch offene Türen:
// Eine Stelle ist hell, wenn die Linie von ihr zur Lampe durch die Türöffnung geht.
#include "res://night_light.gdshaderinc"

const int ROOMS = 40;
const int DOORS = 20;
const int PHONES = 3;
uniform sampler2D depth_view : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_view : hint_screen_texture, repeat_disable, filter_nearest;
uniform float strength = 0.0;
uniform mat4 to_house;
uniform vec4 bounds; // halbe Breite, halbe Tiefe, unten, oben
uniform int room_count = 0;
uniform vec4 room_rect[ROOMS]; // Mitte x/z, halbe Größe x/z
uniform vec4 room_info[ROOMS]; // unten, oben, Licht an
uniform int door_count = 0;
uniform vec4 door_at[DOORS]; // Mitte der Schwelle, halbe Breite
uniform vec4 door_way[DOORS]; // Richtung durch die Tür x/z, Höhe, Raum, der Licht abbekommt (-1 = draußen)
uniform vec4 door_lamp[DOORS]; // Ort der Lampe dahinter, Öffnung 0..1
uniform vec4 phone_at[PHONES]; // Ort, Reichweite (0 = aus)
uniform float phone_room[PHONES];
const int GATES = 14;
uniform int gate_count = 0;
uniform vec4 gate_at[GATES]; // Mitte der Schwelle, halbe Breite
uniform vec4 gate_way[GATES]; // Richtung hindurch x/z, Höhe, Öffnung 0..1
uniform vec2 gate_sides[GATES]; // Räume auf beiden Seiten (-1 = draußen)

// Wie viel von der Lampe durch eine Öffnung an der Stelle ankommt.
float through(vec3 at, vec3 lamp, vec4 gate, vec4 way_info) {
	vec3 way = vec3(way_info.x, 0.0, way_info.y);
	vec3 ray = lamp - at;
	float across = dot(way, ray);
	float share = dot(way, gate.xyz - at) / (abs(across) > 0.001 ? across : 0.001);
	if (share <= 0.0 || share >= 1.0) {
		return 0.0;
	}
	vec3 hit = at + ray * share - gate.xyz;
	float side = abs(dot(hit, vec3(-way.z, 0.0, way.x)));
	float soft = 0.03 + 0.10 * length(ray) * share;
	return (1.0 - smoothstep(gate.w - soft, gate.w + soft, side)) * (1.0 - smoothstep(way_info.z - soft, way_info.z + soft * 0.5, hit.y)) * way_info.w;
}

void fragment() {
	float depth = texture(depth_view, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 at = (to_house * INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	vec3 eye = (to_house * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 normal = normalize(cross(dFdx(at), dFdy(at)) + vec3(0.0, 1e-7, 0.0));
	normal *= sign(dot(normal, eye - at) + 1e-6);
	// Wände liegen genau auf der Raumgrenze. Ohne diesen Schritt ins Zimmer hinein entscheidet das Rauschen
	// der Tiefe, zu welchem Raum sie gehören, und die Wand flackert.
	vec3 spot = at + normal * 0.045 + normalize(eye - at) * 0.02;
	bool indoors = abs(spot.x) < bounds.x && abs(spot.z) < bounds.y && spot.y > bounds.z && spot.y < bounds.w;
	if (!indoors && (door_count + gate_count == 0 || abs(at.x) > bounds.x + 8.0 || abs(at.z) > bounds.y + 8.0 || abs(at.y) > 5.0)) {
		discard;
	}
	int room = -1;
	if (indoors) {
		// Liegt eine Stelle in keinem Raum (Wände, Nischen), gilt der nächste: nie grundlos schwarz.
		float nearest = 1e6;
		for (int i = 0; i < room_count; i++) {
			vec2 off = abs(spot.xz - room_rect[i].xy) - room_rect[i].zw;
			float gap = max(off.x, off.y);
			if (gap < nearest && spot.y > room_info[i].x && spot.y <= room_info[i].y) {
				nearest = gap;
				room = i;
				if (gap <= 0.0) {
					break;
				}
			}
		}
	}
	vec3 scene = texture(screen_view, SCREEN_UV).rgb;
	vec3 result = indoors ? scene * DARK_ROOM : scene;
	if (room >= 0 && room_info[room].z > 0.5) {
		vec3 lamp = vec3(room_rect[room].x, room_info[room].y - 0.55, room_rect[room].y);
		result = lit_room(scene, at, normal, lamp);
	} else {
		float spill = 0.0;
		for (int i = 0; i < door_count; i++) {
			if (int(round(door_way[i].w)) != room) {
				continue;
			}
			vec3 way = vec3(door_way[i].x, 0.0, door_way[i].y);
			// Abglanz von Boden und Wänden rund um die Öffnung: kein harter schwarzer Rand.
			if (indoors) {
				spill += 0.20 * door_lamp[i].w * exp(-0.45 * distance(at, door_at[i].xyz + vec3(0.0, 1.0, 0.0)));
			}
			vec3 ray = door_lamp[i].xyz - at;
			float across = dot(way, ray);
			float share = dot(way, door_at[i].xyz - at) / (abs(across) > 0.001 ? across : 0.001);
			if (share <= 0.0 || share >= 1.0) {
				continue;
			}
			vec3 gate = at + ray * share - door_at[i].xyz;
			float side = abs(dot(gate, vec3(-way.z, 0.0, way.x)));
			// Weicher Rand, je weiter hinter der Tür, desto weicher.
			float soft = 0.03 + 0.10 * length(ray) * share;
			float open = (1.0 - smoothstep(door_at[i].w - soft, door_at[i].w + soft, side)) * (1.0 - smoothstep(door_way[i].z - soft, door_way[i].z + soft * 0.5, gate.y));
			spill += open * door_lamp[i].w * (0.22 + 2.6 * lamp_share(at, normal, door_lamp[i].xyz));
		}
		result += min(scene, vec3(0.42)) * LAMP_TINT * spill;
	}
	for (int i = 0; i < PHONES; i++) {
		if (phone_at[i].w > 0.0 && distance(at, phone_at[i].xyz) < phone_at[i].w) {
			int home = int(round(phone_room[i]));
			float reach = home == room ? 1.0 : 0.0;
			for (int g = 0; g < gate_count && home != room; g++) {
				ivec2 sides = ivec2(round(gate_sides[g]));
				if ((sides.x == home && sides.y == room) || (sides.y == home && sides.x == room)) {
					reach = max(reach, through(at, phone_at[i].xyz, gate_at[g], gate_way[g]));
				}
			}
			if (reach > 0.0) {
				vec3 ray = at - phone_at[i].xyz;
				float near = 1.0 - smoothstep(0.15, 1.0, length(ray) / phone_at[i].w);
				result = max(result, min(scene, vec3(0.42)) * vec3(1.9, 1.75, 1.35) * near * reach * (0.45 + 0.55 * max(dot(normal, -normalize(ray + vec3(1e-4))), 0.0)));
			}
		}
	}
	ALBEDO = mix(scene, result, strength);
	ALPHA = 1.0;
}
