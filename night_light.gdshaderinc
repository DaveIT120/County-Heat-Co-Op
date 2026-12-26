// Gemeinsam für night_rooms (entfernte Häuser) und night_house (das nächste Haus): So sehen beide gleich aus.
// scene ist das fertige Bild bei gleichmäßigem Nachtlicht, also etwa Eigenfarbe mal bläuliches Dunkel.

const vec3 LAMP_TINT = vec3(4.1, 3.1, 1.95);
const float DARK_ROOM = 0.06;

// Wie viel Licht einer Lampe an einer Stelle ankommt.
float lamp_share(vec3 at, vec3 normal, vec3 lamp) {
	vec3 way = lamp - at;
	float gap = length(way);
	return max(dot(normal, way / max(gap, 0.05)), 0.0) / (1.0 + gap * gap * 0.055);
}

vec3 lit_room(vec3 scene, vec3 at, vec3 normal, vec3 lamp) {
	return min(scene, vec3(0.42)) * LAMP_TINT * (0.58 + 1.35 * lamp_share(at, normal, lamp)) + vec3(0.016, 0.011, 0.005);
}
