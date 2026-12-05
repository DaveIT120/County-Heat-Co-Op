extends RefCounted

# These are gameplay profiles. Times, spread and damage are tuning values.
enum { TITLE, STYLE, AMMO_ID, CAPACITY, INTERVAL, SPREAD, AUTO }
const WEAPONS := {
	&"pistol": ["County Pistol", &"pistol", &"rounds", 12, 0.19, 0.017, false],
	&"compact_pistol": ["Compact 9", &"pistol", &"rounds", 15, 0.17, 0.019, false],
	&"heavy_pistol": ["Heavy Service .45", &"pistol", &"ammo_45acp", 8, 0.24, 0.015, false],
	&"double_revolver": ["Double-Action Revolver", &"revolver", &"ammo_357", 6, 0.35, 0.009, false],
	&"single_revolver": ["Frontier Revolver", &"revolver", &"ammo_45colt", 6, 0.49, 0.012, false],
	&"police_smg": ["Police SMG", &"smg", &"rounds", 30, 0.09, 0.024, true],
	&"machine_pistol": ["Compact Machine Pistol", &"smg", &"ammo_45acp", 30, 0.065, 0.043, true],
	&"quiet_smg": ["Suppressed Police SMG", &"smg", &"rounds", 30, 0.10, 0.027, true],
	&"bullpup_smg": ["Bullpup SMG", &"bullpup", &"ammo_57", 50, 0.083, 0.028, true],
	&"pump_shotgun": ["Pump Shotgun", &"pump", &"ammo_12g", 6, 0.68, 0.056, false],
	&"auto_shotgun": ["Semi-Auto Shotgun", &"tube", &"ammo_12g", 7, 0.31, 0.063, false],
	&"double_shotgun": ["Double-Barrel Shotgun", &"break", &"ammo_12g", 2, 0.24, 0.074, false],
	&"light_carbine": ["Light Carbine", &"carbine", &"ammo_556", 30, 0.096, 0.020, true],
	&"full_rifle": ["Full-Length Assault Rifle", &"rifle", &"ammo_76239", 30, 0.11, 0.024, true],
	&"bullpup_rifle": ["Bullpup Rifle", &"bullpup", &"ammo_556", 30, 0.10, 0.018, true],
	&"battle_rifle": ["Battle Rifle", &"rifle", &"ammo_76251", 20, 0.20, 0.012, false],
	&"lever_rifle": ["Lever-Action Rifle", &"lever", &"ammo_3030", 6, 0.48, 0.010, false],
	&"bolt_rifle": ["Bolt-Action Hunting Rifle", &"bolt", &"ammo_308", 5, 0.92, 0.005, false],
	&"marksman_rifle": ["Semi-Auto Marksman Rifle", &"rifle", &"ammo_76251", 20, 0.29, 0.008, false],
	&"light_mg": ["Light Machine Gun", &"belt", &"ammo_556", 60, 0.10, 0.032, true],
	&"heavy_mg": ["Heavy Machine Gun", &"mounted", &"ammo_50", 40, 0.13, 0.021, true],
}

const AMMO := {
	&"rounds": ["9 mm", 24],
	&"ammo_45acp": [".45 ACP", 24],
	&"ammo_357": [".357 Magnum", 18],
	&"ammo_45colt": [".45 Colt", 18],
	&"ammo_57": ["5.7×28 mm", 50],
	&"ammo_12g": ["12 gauge", 14],
	&"ammo_556": ["5.56×45 mm", 60],
	&"ammo_76239": ["7.62×39 mm", 45],
	&"ammo_76251": ["7.62×51 mm", 40],
	&"ammo_3030": [".30-30 Winchester", 18],
	&"ammo_308": [".308 Winchester", 18],
	&"ammo_50": [".50 BMG", 40],
}

const PARTS := {
	&"dot": "Reflex sight",
	&"scope": "Hunting scope",
	&"extended": "County Pistol extended magazine",
	&"brake": "Compensator",
	&"suppressor": "Suppressor",
	&"choke": "Tight choke",
}

const SLOT_NAMES := {&"sight": "Sight", &"magazine": "Magazine", &"barrel": "Barrel"}
const BOX_PROFILES := [&"pistol", &"smg", &"bullpup", &"carbine", &"rifle", &"belt", &"mounted"]


static func weapon(id: StringName) -> Dictionary:
	var row: Array = WEAPONS.get(id, WEAPONS[&"pistol"])
	var style: StringName = row[STYLE]
	var shotgun := style in [&"pump", &"tube", &"break"]
	var sidearm := style in [&"pistol", &"revolver"]
	var reload := 1.10
	if style in [&"revolver", &"lever", &"pump", &"tube"]:
		reload = 1.55
	elif style in [&"belt", &"mounted"]:
		reload = 2.45
	return {
		"name": row[TITLE], "style": style, "ammo": row[AMMO_ID], "capacity": row[CAPACITY],
		"interval": row[INTERVAL], "spread": row[SPREAD], "automatic": row[AUTO], "slot": 1 if sidearm else 0,
		"pellets": 6 if shotgun else 1, "range": 44.0 if shotgun else (115.0 if not sidearm else 75.0),
		"reload": reload, "mounted": style == &"mounted",
	}


static func magazine_for(id: StringName) -> StringName:
	if not WEAPONS.has(id) or WEAPONS[id][STYLE] not in BOX_PROFILES:
		return &""
	return &"extended" if id == &"pistol" else StringName(String(id) + "_mag")


static func item(id: StringName) -> Dictionary:
	if WEAPONS.has(id):
		return {"name": WEAPONS[id][TITLE], "stack": 1}
	if AMMO.has(id):
		return {"name": AMMO[id][0] + " ammunition", "stack": AMMO[id][1]}
	if PARTS.has(id):
		return {"name": PARTS[id], "stack": 1}
	if String(id).ends_with("_mag"):
		var gun := StringName(String(id).trim_suffix("_mag"))
		if magazine_for(gun) == id:
			var label := "Extended belt box" if WEAPONS[gun][STYLE] in [&"belt", &"mounted"] else "Extended magazine"
			return {"name": "%s · %s" % [WEAPONS[gun][TITLE], label], "stack": 1}
	if id == &"grenade":
		return {"name": "Grenade", "stack": 3}
	return {}


static func choices(id: StringName, slot: StringName) -> Array:
	var style: StringName = weapon(id).style
	match slot:
		&"magazine":
			var part := magazine_for(id)
			return [] if part.is_empty() else [part]
		&"sight":
			if style in [&"bolt", &"lever"]:
				return [&"scope"]
			if style in [&"carbine", &"rifle", &"bullpup"]:
				return [&"dot", &"scope"]
			if style not in [&"revolver", &"break", &"mounted"]:
				return [&"dot"]
		&"barrel":
			if style in [&"pump", &"tube"]:
				return [&"choke"]
			if style in [&"pistol", &"smg", &"carbine", &"rifle", &"bullpup", &"bolt"]:
				return [&"suppressor", &"brake"]
	return []


static func factory_parts(id: StringName) -> Dictionary:
	return {
		&"sight": &"scope" if id in [&"bolt_rifle", &"marksman_rifle"] else &"",
		&"magazine": &"",
		&"barrel": &"suppressor" if id == &"quiet_smg" else &"",
	}


static func capacity(id: StringName, magazine: StringName) -> int:
	var standard: int = weapon(id).capacity
	return standard if magazine.is_empty() else standard + maxi(4, roundi(standard * 0.5))
