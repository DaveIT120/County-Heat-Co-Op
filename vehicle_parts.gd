extends RefCounted

enum { NAME, STACK, SIZE, SYSTEM, SERVICE }

const PARTS := {
	&"fasteners": ["Schrauben und Muttern", 6, Vector2i.ONE, &"body", 12.0],
	&"spark_plug": ["Zündkerze", 4, Vector2i.ONE, &"ignition", 65.0],
	&"drive_belt": ["Keilriemen", 2, Vector2i.ONE, &"engine", 25.0],
	&"fuel_line": ["Kraftstoffleitung", 1, Vector2i(2, 1), &"line", 75.0],
	&"engine_block": ["Austauschmotor", 1, Vector2i(2, 1), &"engine", 100.0],
	&"fuel_can": ["Benzinkanister", 1, Vector2i(2, 2), &"fuel", 45.0],
}


static func item(id: StringName) -> Dictionary:
	var part: Array = PARTS.get(id, [])
	if part.is_empty():
		return {}
	return {"name": part[NAME], "stack": part[STACK], "size": part[SIZE], "system": part[SYSTEM], "service": part[SERVICE]}
