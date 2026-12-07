extends RefCounted

const HOMES := ["house", "villa", "terrace", "apartment"]
const FIRST := ["Avery", "Blake", "Cameron", "Ellis", "Frankie", "Harper", "Jamie", "Jordan", "Morgan", "Quinn", "Riley", "Sage", "Sam", "Taylor"]
const FAMILY := ["Bennett", "Brooks", "Carter", "Chen", "Costa", "Diaz", "Foster", "Hughes", "Kim", "Klein", "Lane", "Martin", "Patel", "Reed", "Rivera", "Scott", "Shaw", "Turner", "Woods"]
const CIVILIAN_SIDEARM_CHANCE := 0.18
const SIDEARMS := [&"compact_pistol",&"double_revolver",&"pistol"]
const JOBS := ["Werkstattmechaniker", "Gärtnerin", "Koch", "Buchhalterin", "Pfleger", "Studentin", "Ladenbesitzer", "Architektin"]
const TITLES := {"office": "County Offices", "hotel": "County Grand Hotel", "market": "Greenway Groceries", "fuel": "Milepost Fuel", "bank": "County Trust", "jeweler": "Opal & Ore", "police": "County Police", "garage": "County Motor Works", "cafe": "Copper Cup"}
const Valuables := preload("res://city_valuables.gd")


static func make(seed_value: int, kind: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var owner: String = "%s %s" % [FIRST[rng.randi_range(0, FIRST.size()-1)], FAMILY[rng.randi_range(0, FAMILY.size()-1)]]
	var difficulty := rng.randi_range(1, 100) / 10.0
	var title: String = "Haus von %s" % owner if kind in HOMES else TITLES.get(kind, kind.capitalize())
	var job: String = JOBS[rng.randi_range(0,JOBS.size()-1)]
	var sidearm: StringName = SIDEARMS[rng.randi_range(0,SIDEARMS.size()-1)] if rng.randf()<CIVILIAN_SIDEARM_CHANCE else &""
	return {"title": title, "owner": owner, "difficulty": difficulty,
		"description": job, "sidearm":sidearm, "seed": seed_value}


static func reward(fixture: String, seed_value: int) -> StringName:
	match fixture:
		"painting": return &"painting"
		"closet": return &"safe_key"
		"vase": return &"gold_watch" if seed_value % 2 else &"cash_bundle"
		"loose": return &"cash_bundle" if seed_value%2 else &"gold_watch"
		"safe": return &"briefcase" if seed_value % 2 else &"antique_clock"
	return &""


static func extra_fixture(difficulty: float) -> String:
	return "safe" if difficulty >= 6.0 else "vase"


static func loot_list(profile: Dictionary, kind: String, layout_seed: int) -> String:
	var fixtures := ["painting","loose",["closet","vase","safe"][layout_seed%3]]
	if kind in HOMES:
		fixtures.append("closet")
		fixtures.append(extra_fixture(profile.difficulty))
	elif kind == "bank":
		fixtures[1] = "safe"
	var names := PackedStringArray()
	for fixture in fixtures:
		var id := reward(fixture, layout_seed)
		if id != &"" and not Valuables.ITEMS[id][0] in names:
			names.append(Valuables.ITEMS[id][0])
	return ", ".join(names)
