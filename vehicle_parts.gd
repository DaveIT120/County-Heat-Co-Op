extends RefCounted

enum { NAME, STACK, SIZE, SYSTEM, SERVICE, DRIFT, DURABILITY, DESCRIPTION }

const PARTS := {
	&"fasteners": ["Schrauben und Muttern", 6, Vector2i.ONE, &"body", 12.0, 0.015, 0.14, "Befestigt lose Verkleidung und stellt Karosseriezustand wieder her."],
	&"spark_plug": ["Zündkerze", 4, Vector2i.ONE, &"ignition", 65.0, 0.06, 0.09, "Stellt die Zündung wieder her und verbessert die Leistungsabgabe beim Driften."],
	&"drive_belt": ["Keilriemen", 2, Vector2i.ONE, &"engine", 25.0, 0.09, 0.09, "Repariert den Antrieb und stabilisiert die Leistungsabgabe."],
	&"fuel_line": ["Kraftstoffleitung", 1, Vector2i(2, 1), &"line", 75.0, 0.04, 0.10, "Repariert die Kraftstoffversorgung und verringert Leistungsverluste."],
	&"engine_block": ["Austauschmotor", 1, Vector2i(2, 1), &"engine", 100.0, 0.14, 0.12, "Ersetzt den Motor und verbessert die Leistungsreserven im Drift."],
	&"fuel_can": ["Benzinkanister", 1, Vector2i(2, 2), &"fuel", 45.0, 0.0, 0.0, "Füllt den Tank. Höhere Stufen enthalten mehr Kraftstoff."],
	&"tires": ["Ersatzreifen", 1, Vector2i(2, 1), &"tires", 100.0, 0.26, 0.15, "Ersetzt genau den ausgewählten Reifen. Höhere Stufen verbessern Drift und Haltbarkeit."],
}

const DEFAULTS := {
	&"body": &"fasteners", &"ignition": &"spark_plug", &"engine": &"engine_block",
	&"line": &"fuel_line",
}

# Each row names the task and the input to complete it.
const JOBS := {
	&"fasteners": [["Alte Halter lösen", &"timing"], ["Verkleidung ausrichten", &"hold"], ["Halter festziehen", &"timing"]],
	&"spark_plug": [["Stecker abziehen", &"tap"], ["Alte Kerze herausdrehen", &"timing"], ["Neue Kerze einsetzen", &"hold"], ["Stecker verbinden", &"tap"]],
	&"drive_belt": [["Spannung lösen", &"hold"], ["Riemen abnehmen", &"tap"], ["Neuen Riemen auflegen", &"timing"], ["Riemen spannen", &"hold"]],
	&"fuel_line": [["Leitung abkoppeln", &"tap"], ["Neue Leitung ausrichten", &"hold"], ["Anschluss verriegeln", &"timing"]],
	&"engine_block": [["Motorhalter entriegeln", &"timing"], ["Alten Motor anheben", &"hold"], ["Austauschmotor einsetzen", &"timing"], ["Anschlüsse sichern", &"tap"]],
	&"fuel_can": [["Tankverschluss öffnen", &"tap"], ["Kraftstoff einfüllen", &"hold"], ["Tankverschluss schließen", &"tap"]],
	&"tires": [["Alte Radbolzen im Kreuzmuster lösen", &"cross"], ["Rad abnehmen", &"hold"], ["Ersatzreifen ausrichten", &"timing"], ["Radbolzen im Kreuzmuster anziehen", &"cross"]],
}


static func id_for(base: StringName, level: int) -> StringName:
	return base if level <= 1 else StringName("%s_l%d" % [base, level])


static func base_id(id: StringName) -> StringName:
	if PARTS.has(id):
		return id
	var value := String(id)
	if value.length() > 3 and value.substr(value.length() - 3, 2) == "_l":
		var base := StringName(value.left(value.length() - 3))
		if PARTS.has(base) and value.right(1) in ["2", "3", "4", "5"]:
			return base
	return &""


static func is_part(id: StringName) -> bool:
	return base_id(id) != &""


static func level_of(id: StringName) -> int:
	return 1 if PARTS.has(id) else String(id).right(1).to_int()


static func motion_style(id: StringName) -> int:
	return PARTS.keys().find(base_id(id))


static func item_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for base in PARTS:
		for level in range(1, 6):
			ids.append(id_for(base, level))
	return ids


static func item(id: StringName) -> Dictionary:
	var base := base_id(id)
	if base == &"":
		return {}
	var data: Array = PARTS[base]
	var level := level_of(id)
	var quality := float(level - 1) / 4.0
	var service := minf(100.0, float(data[SERVICE]) * (1.0 + quality * 0.58))
	var drift: float = data[DRIFT] * quality
	var durability: float = data[DURABILITY] * quality
	var description: String = data[DESCRIPTION]
	if data[SYSTEM] != &"fuel":
		description += "\nWartung +%d %%   |   Drift +%d %%   |   Haltbarkeit +%d %%" % [roundi(service), roundi(drift * 100), roundi(durability * 100)]
	else:
		description += "\nTank +%d %%" % roundi(service)
	return {"name": "%s · Stufe %d" % [data[NAME], level], "stack": data[STACK] if level == 1 else 1,
		"size": data[SIZE], "system": data[SYSTEM], "service": service, "drift": drift, "durability": durability,
		"rarity": level, "description": description, "job": JOBS[base], "base": base}
