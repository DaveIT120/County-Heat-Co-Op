extends RefCounted

const HOMES := ["house", "villa", "terrace", "apartment"]
const FIRST := ["Avery", "Blake", "Cameron", "Ellis", "Frankie", "Harper", "Jamie", "Jordan", "Morgan", "Quinn", "Riley", "Sage", "Sam", "Taylor"]
const FAMILY := ["Bennett", "Brooks", "Carter", "Chen", "Costa", "Diaz", "Foster", "Hughes", "Kim", "Klein", "Lane", "Martin", "Patel", "Reed", "Rivera", "Scott", "Shaw", "Turner", "Woods"]
const CIVILIAN_SIDEARM_CHANCE := 0.18
const SIDEARMS := [&"compact_pistol",&"double_revolver",&"pistol"]
const JOBS := ["Werkstattmechaniker", "Gärtnerin", "Koch", "Buchhalterin", "Pfleger", "Studentin", "Ladenbesitzer", "Architektin"]
const TITLES := {"office": "County Offices", "hotel": "County Grand Hotel", "market": "Greenway Groceries", "fuel": "Milepost Fuel", "bank": "County Trust", "jeweler": "Opal & Ore", "police": "County Police", "garage": "County Motor Works", "clothing": "County Clothing", "dealer": "County Auto Sales", "cafe": "Copper Cup", "hospital": "County Hospital", "firehouse": "County Fire Department"}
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


const KURO_FIRST := ["Aiko","Haruto","Yuki","Kenta","Sakura","Ren","Emi","Takumi","Hana","Sota","Naomi","Kazuo","Mei","Shiro"]
const KURO_FAMILY := ["Tanaka","Sato","Suzuki","Yamamoto","Kobayashi","Mori","Ishikawa","Fujita","Ogawa","Nakamura","Hayashi","Endo","Aoki","Ueda"]
const KURO_TITLES := {"office":"Kurogane Tower","hotel":"Grand Hotel Kurogane","market":"Konbini Kurogane","fuel":"Tankstelle Kurogane","bank":"Kurogane-Bank","jeweler":"Juwelier Hoseki","police":"Polizeiwache Kurogane","garage":"Werkstatt Seibi","dealer":"Autohaus Kurogane","cafe":"Ramen Kokuryu"}


## Bewohner und Läden in Kurogane.
static func kurogane(profile: Dictionary, kind: String) -> void:
	var number := absi(int(profile.seed))
	profile.owner = "%s %s" % [KURO_FIRST[number%KURO_FIRST.size()],KURO_FAMILY[(number/17)%KURO_FAMILY.size()]]
	profile.title = "Haus von %s" % profile.owner if kind in HOMES else KURO_TITLES.get(kind,profile.title)


# Hospitals, galleries and casinos share loot with existing professional and collector sites.
const POOLS := {
	"house":[&"bandage",&"gold_watch",&"jewelry_box",&"laptop",&"game_console",&"silver_cutlery",&"television",&"vintage_guitar",&"collector_card",&"cash_bundle",&"antique_clock",&"bat",&"hammer",&"pan",&"cleaver",&"stim_speed",&"stim_pain"],
	"villa":[&"first_aid",&"pearl_necklace",&"jewelry_box",&"wall_safe",&"ming_vase",&"bronze_statue",&"scarab_amulet",&"antique_coin",&"electric_bike",&"small_painting",&"katana",&"stim_second",&"stim_quiet"],
	"police":[&"first_aid",&"police_badge",&"evidence_usb",&"radio_handset",&"locked_dossier",&"bodycam_dock",&"police_armor",&"medical_case",&"baton",&"stim_aim",&"stim_tough"],
	"dealer":[&"luxury_car_key",&"gold_watch",&"drill_set",&"electric_bike"],
	"garage":[&"bandage",&"crowbar",&"hammer",&"hatchet",&"sledge",&"pitchfork",&"prod",&"torque_wrench",&"luxury_car_key",&"drill_set",&"catalytic_converter",&"chainsaw",&"sport_engine",&"electric_bike",&"stim_power"],
	"office":[&"first_aid",&"laptop",&"server_drives",&"locked_dossier",&"medical_case",&"surgery_set",&"ultrasound",&"defibrillator",&"blood_cooler",&"microscope",&"stim_reload",&"stim_sense"],
	"bank":[&"gold_ingot",&"deposit_box",&"coin_album",&"cash_bundle",&"briefcase",&"antique_coin"],
	"jeweler":[&"diamond_ring",&"ruby_necklace",&"gold_watch",&"gold_ingot",&"pearl_necklace",&"scarab_amulet"],
	"hotel":[&"casino_chips",&"aged_whisky",&"hotel_safe",&"roulette_wheel",&"vintage_guitar",&"cash_bundle",&"stim_sober",&"stim_quiet"],
	"market":[&"cigarette_carton",&"till_drawer",&"collector_card",&"grow_box",&"game_console",&"cash_bundle",&"stim_speed",&"stim_sober"],
	"fuel":[&"cigarette_carton",&"till_drawer",&"cash_bundle",&"torque_wrench",&"drill_set",&"stim_speed"],
	"clothing":[&"cash_bundle",&"till_drawer",&"gold_watch"],
	"firehouse":[&"first_aid",&"bandage",&"hatchet",&"crowbar",&"torque_wrench",&"drill_set",&"stim_regen",&"stim_jump"],
	"hospital":[&"first_aid",&"bandage",&"medical_case",&"surgery_set",&"ultrasound",&"defibrillator",&"blood_cooler",&"microscope",&"stim_health",&"stim_regen",&"stim_revive",&"stim_team",&"stim_pain",&"stim_full"],
	"cafe":[&"aged_whisky",&"cash_bundle",&"till_drawer",&"silver_cutlery",&"stim_sober"]
}


static func reward(fixture: String, seed_value: int, kind := "house") -> StringName:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,fixture,kind])
	if fixture=="painting":
		return &"small_painting" if rng.randf()<0.7 else &"painting"
	if fixture=="closet" and kind in HOMES and rng.randf()<0.24:
		return &"island_sample" if rng.randf()<0.6 else &"tailor_sample"
	if fixture=="closet" and kind in HOMES and rng.randf()<0.20:
		return [&"knit_gloves",&"work_gloves",&"leather_gloves"][rng.randi()%3]
	# Uhren: in Schubladen, Tresoren und Schränken, beim Juwelier und in Villen eher teure.
	if fixture in ["closet","safe","loose","drawer","cabinet"]:
		var chance: float = {"jeweler":0.42,"villa":0.16,"bank":0.14,"hotel":0.12,"clothing":0.12}.get(kind,0.07)
		var clock: StringName = preload("res://outfit_catalog.gd").find_watch(rng,chance,1 if kind in ["jeweler","villa","bank"] or fixture=="safe" else 0)
		if clock!=&"":
			return clock
	if fixture=="closet" and rng.randf()<0.48:
		return &"safe_key"
	if fixture not in ["closet","safe","loose","vase","cabinet","drawer"]:
		return &""
	var pool: Array = POOLS.get(kind,POOLS.house)
	var candidates: Array[StringName] = []
	var weights := PackedFloat32Array()
	for id: StringName in pool:
		if fixture=="vase" and Valuables.ITEMS[id][2]!=Vector2i.ONE:
			continue
		if fixture in ["loose","closet","safe","cabinet","drawer"] and Valuables.bulky(id):
			continue
		candidates.append(id)
		var tier: int = Valuables.ITEMS[id][3]
		weights.append(pow(0.82 if fixture=="safe" else 0.48,tier-1))
	if candidates.is_empty():
		return &"cash_bundle"
	return candidates[rng.rand_weighted(weights)]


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
		var id := reward(fixture, layout_seed,kind)
		if preload("res://outfit_catalog.gd").item(id).get("slot",&"")==&"watch":
			names.append(preload("res://outfit_catalog.gd").item(id).name)
		if Valuables.ITEMS.has(id) and not Valuables.ITEMS[id][0] in names:
			names.append(Valuables.ITEMS[id][0])
	return ", ".join(names)
