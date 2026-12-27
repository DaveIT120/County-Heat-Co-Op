extends RefCounted

const SLOTS := {&"shirt": "Oberteil", &"eyewear": "Brille", &"vest": "Schutzweste", &"headwear": "Kopfbedeckung", &"gloves": "Handschuhe", &"mask": "Maske"}
const SHIRTS := [&"", &"hawaiian_shirt", &"crew_tee", &"burgundy_tee", &"county_blazer"]
const STORE := {&"crew_tee":35,&"burgundy_tee":45,&"sunglasses":60,&"hawaiian_shirt":85,&"county_blazer":180,&"work_gloves":25,&"knit_gloves":30,&"leather_gloves":90,&"tactical_gloves":140,&"white_mask":70,&"vespers_hat":0}
const STARTER := [&"crew_tee",&"burgundy_tee",&"sunglasses",&"work_gloves",&"knit_gloves",&"leather_gloves",&"tactical_gloves"]
## Neue Masken hier anhängen (höchstens sieben) und unten in ITEMS eintragen: "color" für das Tuch, "full" für
## eine Maske über das ganze Gesicht.
const MASKS := [&"", &"white_mask"]
const GLOVES := [&"", &"work_gloves", &"knit_gloves", &"leather_gloves", &"tactical_gloves"]
## Schnitt des Grundoutfits je Eintrag "style" im Charaktereditor.
const CUTS := [&"tee",&"long",&"suit",&"shirt"]
const PATTERNS := {&"island_sample":&"hawaiian_shirt",&"tailor_sample":&"county_blazer"}
const ITEMS := {
	&"vespers_hat":{"name":"Vespers alter Zylinder","slot":&"headwear"},
	&"crew_tee":{"name":"Marineblaues T-Shirt","slot":&"shirt","color":"#3f5470"},
	&"burgundy_tee":{"name":"Bordeauxrotes T-Shirt","slot":&"shirt","color":"#842f48"},
	&"county_blazer":{"name":"Dunkles Sakko","slot":&"shirt","color":"#242731","cut":&"suit"},
	&"work_gloves":{"name":"Arbeitshandschuhe","slot":&"gloves","color":"#a98149"},
	&"knit_gloves":{"name":"Strickhandschuhe","slot":&"gloves","color":"#4a5d78"},
	&"leather_gloves":{"name":"Schwarze Lederhandschuhe","slot":&"gloves","color":"#242225"},
	&"tactical_gloves":{"name":"Taktische Handschuhe","slot":&"gloves","color":"#4d5342"},
	&"white_mask":{"name":"Weiße Maske","slot":&"mask","color":"#e6e3da","full":true},
	&"hawaiian_shirt": {"name": "Hawaii-Hemd", "slot": &"shirt"},
	&"sunglasses": {"name": "Sonnenbrille", "slot": &"eyewear"},
	&"light_vest": {"name": "Leichte Schutzweste", "slot": &"vest", "color": "#647460", "speed": 0.98,
		"protection": [0.45, 0.20, 0.05, 0.0, 0.0], "armor": 25, "run": 0.96},
	&"patrol_vest": {"name": "Streifenweste", "slot": &"vest", "color": "#344253", "speed": 0.94,
		"protection": [0.58, 0.50, 0.32, 0.18, 0.05], "armor": 50, "run": 0.86},
	&"heavy_vest": {"name": "Schwere Schutzweste", "slot": &"vest", "color": "#41484a", "speed": 0.88,
		"protection": [0.70, 0.66, 0.60, 0.55, 0.28], "armor": 100, "run": 0.70},
}

const AMMO_GROUPS := [
	"Kurzwaffen", "Schrot", "Karabiner", "Gewehre", "Schwere Munition",
]
const VESTS := [&"", &"light_vest", &"patrol_vest", &"heavy_vest"]


static func item(id: StringName) -> Dictionary:
	return ITEMS.get(id, {})


## tee = kurze Ärmel; long, shirt und suit bedecken alles bis zu den Händen.
static func cut(outfit: Dictionary, style: int) -> StringName:
	var shirt: StringName = outfit.get(&"shirt",&"")
	return item(shirt).get("cut",&"tee") if shirt!=&"" else CUTS[clampi(style,0,CUTS.size()-1)]


static func protection(vest: StringName, caliber: StringName) -> float:
	var group := _ammo_group(caliber)
	var profile := item(vest)
	if group < 0 or profile.is_empty() or not profile.has("protection"):
		return 0.0
	return profile.protection[group]


## Zusätzliche Lebenspunkte einer frischen Weste.
static func armor(vest: StringName) -> int:
	return item(vest).get("armor",0)


## Schwere Westen bremsen vor allem beim Rennen.
static func run_multiplier(vest: StringName) -> float:
	return item(vest).get("run",1.0)


static func movement_multiplier(vest: StringName) -> float:
	return item(vest).get("speed", 1.0)


static func encode(outfit: Dictionary) -> int:
	var vest: int = maxi(0, VESTS.find(outfit.get(&"vest", &"")))
	var shirt := int(outfit.get(&"shirt") == &"hawaiian_shirt")
	var eyewear := int(outfit.get(&"eyewear") == &"sunglasses")
	var style := maxi(0,SHIRTS.find(outfit.get(&"shirt",&"")))
	var headwear := int(outfit.get(&"headwear")==&"vespers_hat")
	return vest | (shirt << 2) | (eyewear << 3) | (style << 4) | (headwear << 7) | (maxi(0,GLOVES.find(outfit.get(&"gloves",&""))) << 8) | (maxi(0,MASKS.find(outfit.get(&"mask",&""))) << 11)


static func decode(value: int) -> Dictionary:
	return {
		&"vest": VESTS[value & 3],
		&"shirt": SHIRTS[clampi((value >> 4) & 7,0,SHIRTS.size()-1)] if value & 112 else (&"hawaiian_shirt" if value & 4 else &""),
		&"eyewear": &"sunglasses" if value & 8 else &"",
		&"headwear": &"vespers_hat" if value & 128 else &"",
		&"gloves": GLOVES[clampi((value >> 8) & 7,0,GLOVES.size()-1)],
		&"mask": MASKS[clampi((value >> 11) & 7,0,MASKS.size()-1)],
	}


static func _ammo_group(caliber: StringName) -> int:
	match caliber:
		&"rounds", &"ammo_45acp", &"ammo_357", &"ammo_45colt", &"ammo_57": return 0
		&"ammo_12g": return 1
		&"ammo_556", &"ammo_76239": return 2
		&"ammo_76251", &"ammo_3030", &"ammo_308": return 3
		&"ammo_50": return 4
	return -1
