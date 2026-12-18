extends RefCounted

const SLOTS := {&"shirt": "Oberteil", &"eyewear": "Brille", &"vest": "Schutzweste", &"headwear": "Kopfbedeckung"}
const SHIRTS := [&"", &"hawaiian_shirt", &"crew_tee", &"burgundy_tee", &"county_blazer"]
const STORE := {&"crew_tee":35,&"burgundy_tee":45,&"sunglasses":60,&"hawaiian_shirt":85,&"county_blazer":180,&"vespers_hat":0}
const STARTER := [&"crew_tee",&"burgundy_tee",&"sunglasses"]
const PATTERNS := {&"island_sample":&"hawaiian_shirt",&"tailor_sample":&"county_blazer"}
const ITEMS := {
	&"vespers_hat":{"name":"Vespers alter Zylinder","slot":&"headwear"},
	&"crew_tee":{"name":"Marineblaues T-Shirt","slot":&"shirt","color":"#3f5470"},
	&"burgundy_tee":{"name":"Bordeauxrotes T-Shirt","slot":&"shirt","color":"#842f48"},
	&"county_blazer":{"name":"Dunkles Sakko","slot":&"shirt","color":"#242731"},
	&"hawaiian_shirt": {"name": "Hawaii-Hemd", "slot": &"shirt"},
	&"sunglasses": {"name": "Sonnenbrille", "slot": &"eyewear"},
	&"light_vest": {"name": "Leichte Schutzweste", "slot": &"vest", "color": "#647460", "speed": 0.98,
		"protection": [0.55, 0.36, 0.12, 0.06, 0.0]},
	&"patrol_vest": {"name": "Streifenweste", "slot": &"vest", "color": "#344253", "speed": 0.94,
		"protection": [0.48, 0.57, 0.30, 0.17, 0.04]},
	&"heavy_vest": {"name": "Schwere Schutzweste", "slot": &"vest", "color": "#41484a", "speed": 0.88,
		"protection": [0.38, 0.51, 0.59, 0.64, 0.24]},
}

const AMMO_GROUPS := [
	"Kurzwaffen", "Schrot", "Karabiner", "Gewehre", "Schwere Munition",
]
const VESTS := [&"", &"light_vest", &"patrol_vest", &"heavy_vest"]


static func item(id: StringName) -> Dictionary:
	return ITEMS.get(id, {})


static func protection(vest: StringName, caliber: StringName) -> float:
	var group := _ammo_group(caliber)
	var profile := item(vest)
	if group < 0 or profile.is_empty() or not profile.has("protection"):
		return 0.0
	return profile.protection[group]


static func movement_multiplier(vest: StringName) -> float:
	return item(vest).get("speed", 1.0)


static func encode(outfit: Dictionary) -> int:
	var vest: int = maxi(0, VESTS.find(outfit.get(&"vest", &"")))
	var shirt := int(outfit.get(&"shirt") == &"hawaiian_shirt")
	var eyewear := int(outfit.get(&"eyewear") == &"sunglasses")
	var style := maxi(0,SHIRTS.find(outfit.get(&"shirt",&"")))
	var headwear := int(outfit.get(&"headwear")==&"vespers_hat")
	return vest | (shirt << 2) | (eyewear << 3) | (style << 4) | (headwear << 7)


static func decode(value: int) -> Dictionary:
	return {
		&"vest": VESTS[value & 3],
		&"shirt": SHIRTS[clampi((value >> 4) & 7,0,SHIRTS.size()-1)] if value & 112 else (&"hawaiian_shirt" if value & 4 else &""),
		&"eyewear": &"sunglasses" if value & 8 else &"",
		&"headwear": &"vespers_hat" if value & 128 else &"",
	}


static func _ammo_group(caliber: StringName) -> int:
	match caliber:
		&"rounds", &"ammo_45acp", &"ammo_357", &"ammo_45colt", &"ammo_57": return 0
		&"ammo_12g": return 1
		&"ammo_556", &"ammo_76239": return 2
		&"ammo_76251", &"ammo_3030", &"ammo_308": return 3
		&"ammo_50": return 4
	return -1
