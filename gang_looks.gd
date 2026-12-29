extends RefCounted
## Baukasten für gewöhnliche Bandenbosse: Kopf, Körper, Ausrüstung, Haut, Haare und Bandenfarbe werden gemischt.
## Teile: art/blender/gangs.py → models/gangs.glb, zusammengesetzt von merchant_rig.gd. Aus einer Zahl entsteht auf
## jedem Rechner derselbe Boss. Die seltenen, fest gestalteten Bosse stehen in bosses.gd.

const SKIN := ["#d8ab8a","#b98465","#8a5a3e","#5f3d2b","#e4c0a6","#a5714e"]
const HAIR := ["#17130f","#3a2a1e","#6a4a2a","#8f8f8a","#7a2f16"]
const EYES := ["#6f8fa8","#4a3426","#6b7f4a","#9aa7ad","#b03a22"]
## Köpfe und Körper je Art. F = Frau.
const HEADS := {"gang":["h_schaedel","h_haube","h_stahl","h_klappe","h_tuch","h_eisen","h_brand","h_irokese","h_gas","h_zopf","h_witwe","h_grinsen","h_kiefer","h_binden","h_moni"],
	"police":["h_swat","h_veteran","h_visier","h_swat"],"rich":["h_pate","h_silber","h_dame","h_grinsen"]}
const BODIES := {"gang":["b_leder","b_tank","b_mantel","b_weste","b_kutte","b_pelz","b_anzug","b_daune"],"police":["b_swat","b_streife"],"rich":["b_smoking","b_samt"]}
const GEAR := ["x_schlaeger","x_axt","x_macheten","x_kette","x_knochen","x_patronen","x_schal",""]
## Gemeinsame Maske einer Bande und offene Gesichter für den Rest.
const SIGNS := ["h_tuch","h_schaedel","h_haube","h_gas","h_eisen","h_binden"]
const FACES := ["h_klappe","h_stahl","h_irokese","h_zopf","h_moni","h_tuch"]
const WOMEN := ["h_witwe","h_moni","h_dame"]
## Passt nicht zusammen (Kapuze über Pelzkragen und Ähnliches).
const CLASH := {"h_brand":["b_pelz","b_daune"],"h_gas":["b_pelz","b_daune"],"h_kiefer":["b_pelz","b_daune"]}

const MEN := ["Viktor","Dragan","Marek","Igor","Ramon","Rocco","Boris","Kemal","Anton","Lazar","Miro","Dario","Yuri","Silvio","Gregor","Tarek","Branko","Enrico"]
const LADIES := ["Moni","Irina","Carmen","Roxana","Vera","Bianca","Olga","Dunja"]
const LAST := ["Kovac","Brandt","Moretti","Wolkow","Stein","Karadag","Novak","Grimm","Rizzo","Petrow","Falk","Santos","Kruger","Dragic","Vance","Orlow"]
const NICKS := {"h_schaedel":["Totenkopf","Der Schnitter","Knochen"],"h_haube":["Der Stumme","Naht","Kein Gesicht"],"h_stahl":["Stahlzahn","Der Beißer","Amboss"],
	"h_klappe":["Ein-Auge","Der Alte Wolf","Halbmond"],"h_tuch":["Das Tuch","Staub","Der Straßenräuber"],"h_eisen":["Eisenmaske","Der Schweißer","Rostgesicht"],
	"h_brand":["Asche","Brandnarbe","Der Verkohlte"],"h_irokese":["Klinge","Tollwut","Stachel"],"h_gas":["Senfgas","Der Atem","Filter"],"h_zopf":["Goldzahn","Drei Tränen","Der Flechter"],
	"h_witwe":["Die Witwe","Schwarzer Schleier","Die Trauernde"],"h_grinsen":["Das Grinsen","Der Lächler","Schlitzmund"],"h_kiefer":["Kiefer","Schrottmaul","Die Zange"],
	"h_binden":["Die Mumie","Mull","Der Flicken"],"h_moni":["Messer","Naht","Rasierklinge"],"h_swat":["Der Hammer","Schwarzer Trupp"],"h_veteran":["Granate","Graubart"],"h_visier":["Schwarzes Visier","Die Wand"],
	"h_pate":["Der Pate","Kalte Hand"],"h_silber":["Silbergesicht","Der halbe Mann"],"h_dame":["Die Baronin","Perle"]}
const TEMPERS := {
	"gang":{"laut":["WER WAGT ES?! In MEINEM Viertel!","Ihr habt meine Leute umgelegt. Jetzt grabe ich euch ein."],
		"kalt":["Ich zähle bis drei. Zwei hab ich schon.","Du bist nicht der Erste, der hier liegen bleibt."],
		"irre":["Endlich. Ich hab mich so gelangweilt.","Hörst du das? Nein? Ich höre es immer."],
		"alt":["Früher hat man angeklopft, bevor man Leute erschießt.","Ich hab Kriege überlebt. Du bist ein Dienstag."],
		"zange":["Das wird langsam. Ich hab Zeit.","Halt still, dann ist es schneller vorbei. Vielleicht."]},
	"police":{"kalt":["Hier endet die Fahrt.","Kein Bericht heute. Nur du und ich."],"salut":["Zwanzig Dienstjahre. Und dann kommst du.","Zugriff. Keine Gefangenen."]},
	"rich":{"kalt":["Alles hat einen Preis. Deiner ist gerade gefallen.","Räumt das weg."],"showman":["Dieses Viertel gehört mir. Die Luft auch.","Ich kaufe die Polizei. Und danach dich."]},
}
const GUNS := {"gang":[&"heavy_pistol",&"glock_auto",&"pump_shotgun",&"machine_pistol",&"full_rifle",&"lever_rifle",&"sawed_shotgun",&"vector_smg",&"drum_shotgun"],"police":[&"light_carbine",&"pump_shotgun",&"heavy_pistol"],"rich":[&"double_revolver",&"deagle",&"heavy_pistol"]}
const POWERS := {"gang":["grenade","smoke","backup","flash","rush","molotov"],"police":["flash","smoke","backup","rush"],"rich":["backup","grenade","smoke"]}


## Ein Boss aus dem Baukasten: Felder wie in bosses.gd, dazu appearance.
static func boss(kind: String, tint: Color, rng: RandomNumberGenerator, taken_heads: Array) -> Dictionary:
	var pool: Array = HEADS[kind].filter(func(entry): return not entry in taken_heads)
	if pool.is_empty():
		pool = HEADS[kind]
	var head: String = pool[rng.randi_range(0,pool.size()-1)]
	var fits: Array = (["b_dame"] if head=="h_dame" else BODIES[kind]).filter(func(entry): return not entry in CLASH.get(head,[]))
	var body: String = fits[rng.randi_range(0,fits.size()-1)]
	var gear: String = GEAR[rng.randi_range(0,GEAR.size()-1)] if kind=="gang" else ""
	var lady := head in WOMEN
	var names: Array = LADIES if lady else MEN
	var nick: String = NICKS[head][rng.randi_range(0,NICKS[head].size()-1)]
	var tempers: Array = TEMPERS[kind].keys()
	var temper: String = tempers[rng.randi_range(0,tempers.size()-1)]
	return {"head":head,"name":"%s „%s“ %s" % [names[rng.randi_range(0,names.size()-1)],nick,LAST[rng.randi_range(0,LAST.size()-1)]],"nick":nick,
		"temper":temper,"lines":TEMPERS[kind][temper],"gun":GUNS[kind][rng.randi_range(0,GUNS[kind].size()-1)],
		"power":POWERS[kind][rng.randi_range(0,POWERS[kind].size()-1)],"health":rng.randi_range(32,46)*10,
		"appearance":mix([head,body,gear] if gear!="" else [head,body],rng.randi(),tint)}


## Leute eines seltenen Bosses: gleiche Kleidung, eigenes Gesicht.
static func crew(boss: StringName, seed_value: int, tint: Color) -> Dictionary:
	return mix(["m_"+str(boss)],seed_value,tint)


static func mix(sets: Array, seed_value: int, tint: Color) -> Dictionary:
	return {"merchant":&"mix","cut":2,"sets":sets,"tints":{"skin":SKIN[posmod(seed_value,SKIN.size())],"hair":HAIR[posmod(seed_value/7,HAIR.size())],
		"eyes":EYES[posmod(seed_value/41,EYES.size())],"gang":"#"+tint.to_html(false),"dark":"#"+tint.darkened(0.55).to_html(false)}}
