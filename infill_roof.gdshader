shader_type spatial;
// Dächer der Altstadt in der Ferne: Kacheln, die die Nahansicht zeichnet, fallen hier weg (city_infill.gd).
uniform float beyond = 180.0;
uniform float tile = 64.0;

void vertex() {
	vec2 middle = (floor(MODEL_MATRIX[3].xz / tile) + 0.5) * tile;
	if (distance(CAMERA_POSITION_WORLD.xz, middle) < beyond) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
