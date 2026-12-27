extends RefCounted
## Seltene Anbauteile fürs Auto: Spoiler, Hutzen, Rammbügel … Man findet sie in der Stadt oder baut sie von einem
## geklauten Wagen ab. Angebracht werden sie in der Mod-Garage (mod_garage.gd, paint_view.gd). Rein optisch.
## Modelle: art/blender/car_mods.py → models/car_mods.glb, Einbau: car_mod_rig.gd.

const SLOTS := {&"spoiler":"Heck",&"hood":"Motorhaube",&"front":"Front",&"roof":"Dach",&"sides":"Seiten",&"exhaust":"Auspuff",&"glow":"Unterboden"}
enum { NAME, SLOT, RARITY, VALUE, TEXT }
const ITEMS := {
	&"mod_ducktail":["Entenbürzel",&"spoiler",2,240,"Kleine Abrisskante mit drittem Bremslicht. Dezent, für hiesige Verhältnisse."],
	&"mod_gt_wing":["GT-Flügel",&"spoiler",3,620,"Schwarzer Rennflügel auf Stahlfüßen. Erzeugt Abtrieb und Neid."],
	&"mod_biplane":["Doppeldecker",&"spoiler",4,1300,"Zwei Tragflächen, Spanndrähte, Kokarden. Hebt trotzdem nicht ab."],
	&"mod_crane_wings":["Kranichschwingen",&"spoiler",5,3200,"Vergoldeter Kranich mit gespreizten Schwingen. Stand angeblich einmal auf einem Dienstwagen."],
	&"mod_scoop":["Lufthutze",&"hood",2,220,"Holt Luft für einen Motor, der sie nicht braucht."],
	&"mod_blower":["Kompressor",&"hood",4,1450,"Verchromter Lader mit drei offenen Klappen. Ragt genau dort auf, wo man hinschauen müsste."],
	&"mod_ornament":["Kühlerfigur „Goldkranich“",&"hood",5,2600,"Handgegossen, 24 Karat, sehr spitz."],
	&"mod_splitter":["Frontlippe",&"front",2,210,"Schwarze Lippe mit roter Kante. Hasst Bordsteine."],
	&"mod_bullbar":["Rammbügel",&"front",3,560,"Verchromte Rohre mit zwei Zusatzlampen."],
	&"mod_horns":["Stierhörner",&"front",4,1250,"Echtes Horn, echte Messingringe, fragwürdige Herkunft."],
	&"mod_rack":["Dachträger",&"roof",2,260,"Mit Ersatzrad, Kanister und einer Kiste, die niemand öffnen will."],
	&"mod_lightbar":["Lichtbalken",&"roof",3,540,"Acht Strahler. Der Gegenverkehr kennt dich jetzt."],
	&"mod_fin":["Haifischflosse",&"roof",3,600,"In Wagenfarbe. Bitte dazu die passende Musik summen."],
	&"mod_duck":["Gummiente XXL",&"roof",4,1400,"Aufblasbar, mit Sonnenbrille. Wackelt in Kurven."],
	&"mod_skirts":["Seitenschweller",&"sides",2,230,"Macht den Wagen tiefer, ohne ihn tiefer zu machen."],
	&"mod_sidepipes":["Sidepipes",&"sides",4,1200,"Vier Krümmer und ein dickes Rohr pro Seite. Nicht mit Shorts aussteigen."],
	&"mod_twin":["Doppelrohr",&"exhaust",2,240,"Vier Endrohre und ein Diffusor."],
	&"mod_stacks":["Schornsteine",&"exhaust",3,640,"Verchromte Truckrohre links und rechts vom Dach."],
	&"mod_jet":["Düsentriebwerk",&"exhaust",5,3600,"Ausgemustert, sagt der Vorbesitzer. Zündet beim Gasgeben noch."],
	&"mod_glow_cyan":["Unterbodenlicht Türkis",&"glow",3,480,"Leuchtröhren unter dem Wagen."],
	&"mod_glow_pink":["Unterbodenlicht Pink",&"glow",3,480,"Leuchtröhren unter dem Wagen."],
	&"mod_glow_gold":["Unterbodenlicht Gold",&"glow",4,980,"Leuchtröhren unter dem Wagen. Sieht aus, als würde man auf Geld fahren."],
}
const GLOWS := {&"mod_glow_cyan":Color("#25e0ff"),&"mod_glow_pink":Color("#ff3fc0"),&"mod_glow_gold":Color("#ffb52e")}
## Wie oft welche Seltenheit fällt.
const ODDS := {2:55,3:28,4:13,5:4}
## Chance, dass in einem aufgebrochenen Behälter zusätzlich ein Anbauteil liegt.
const FIND := {"garage":0.30,"dealer":0.30,"fuel":0.18,"stash":0.22,"parking":0.25}
const FIND_ELSEWHERE := 0.04


static func is_mod(id: StringName) -> bool:
	return ITEMS.has(id)


static func slot_of(id: StringName) -> StringName:
	return ITEMS[id][SLOT] if ITEMS.has(id) else &""


static func item(id: StringName) -> Dictionary:
	var data: Array = ITEMS[id]
	return {"name":data[NAME],"stack":1,"size":Vector2i(2,1),"rarity":data[RARITY],"value":data[VALUE],"slot":data[SLOT],
		"description":"%s\nAnbauteil · %s · nur in der Mod-Garage „Lack & Chrom“ anzubringen." % [data[TEXT],SLOTS[data[SLOT]]]}


## Nur gültige Teile am richtigen Platz (kommt auch übers Netz herein).
static func clean(value: Variant) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for slot: Variant in value:
			if (slot is StringName or slot is String) and SLOTS.has(StringName(slot)) and (value[slot] is StringName or value[slot] is String):
				var id := StringName(value[slot])
				if slot_of(id)==StringName(slot):
					result[StringName(slot)] = id
	return result


static func roll(rng: RandomNumberGenerator) -> StringName:
	var total := 0
	for level: int in ODDS:
		total += ODDS[level]
	var pick := rng.randi_range(1,total)
	for level: int in ODDS:
		pick -= ODDS[level]
		if pick<=0:
			var list := ITEMS.keys().filter(func(id): return ITEMS[id][RARITY]==level)
			return list[rng.randi_range(0,list.size()-1)]
	return ITEMS.keys()[0]


## Beim Aufbrechen eines Behälters: Anbauteil oder &"".
static func find(kind: String) -> StringName:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return roll(rng) if rng.randf()<float(FIND.get(kind,FIND_ELSEWHERE)) else &""


## Etwa jedes zwanzigste Auto auf der Straße ist schon aufgemotzt. Gleiche Nummer, gleiches Auto.
static func street(serial: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["street_mods",serial])
	var result := {}
	if rng.randf()<0.055:
		for i in rng.randi_range(1,3):
			var id := roll(rng)
			result[slot_of(id)] = id
	return result
