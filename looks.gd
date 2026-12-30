extends RefCounted
## Aussehen zum Zusammenstellen: Frisuren, Bärte, Nasen, Narben, Tattoos, Schminke und Schmuck aus models/looks.glb,
## dazu feinere Gesichter und eigene Farben. Gilt für Spieler (county_profiles.gd) und angeheuerte Leute (staff.gd).

const Rig := preload("res://merchant_rig.gd")
const FILE := "res://models/looks.glb"
const SHEET := "res://textures/look_icons.png"
const ICON := 96
const COLUMNS := 14
## Feld -> [Überschrift, [[Name, Stück] …]]. Die Nummer in der Liste ist der gespeicherte Wert, also nur hinten anhängen.
const FIELDS := {
	"cut":["Frisur",[["Seitenscheitel","alt_0"],["Kurz","alt_1"],["Glatze","alt_2"],["Stoppelschnitt","haar_stoppel"],["Undercut","haar_undercut"],["Nach hinten gelackt","haar_gelackt"],["Tolle","haar_tolle"],
		["Irokese","haar_iro"],["Stacheln","haar_stachel"],["Afro","haar_afro"],["Dreads","haar_dreads"],["Cornrows","haar_cornrows"],["Männerdutt","haar_knoten"],["Samuraizopf","haar_samurai"],
		["Mittelscheitel","haar_scheitel"],["Lang und glatt","haar_lang"],["Lange Wellen","haar_wellen"],["Pferdeschwanz","haar_pferd"],["Zwei Zöpfe","haar_zoepfe"],["Dutt","haar_dutt"],["Bob","haar_bob"],
		["Hime-Schnitt","haar_hime"],["Vokuhila","haar_vokuhila"],["Wuschelkopf","haar_wuschel"],["Dauerwelle","haar_dauerwelle"],["Halb rasiert","haar_rasur"],["Haarkranz","haar_kranz"],["Locken","haar_locken"],
		["Doppeldutt","haar_doppeldutt"],["Langer Pony","haar_emo"]]],
	"beard":["Bart",[["Glatt rasiert",""],["Stoppeln","bart_stoppel"],["Schnurrbart","bart_schnurr"],["Zwirbelbart","bart_zwirbel"],["Hufeisen","bart_hufeisen"],["Ziegenbart","bart_ziege"],["Kinnbart","bart_kinn"],
		["Vollbart","bart_voll"],["Langer Bart","bart_lang"],["Gabelbart","bart_gabel"],["Walross","bart_wal"],["Koteletten","bart_kotelett"],["Geflochten","bart_zopf"]]],
	"nose":["Nase",[["Normal",""],["Groß","nase_gross"],["Haken","nase_haken"],["Boxernase","nase_boxer"],["Spitz","nase_spitz"]]],
	"mark":["Narben",[["Keine",""],["Über dem Auge","narbe_auge"],["Genähte Wange","narbe_wange"],["Kreuz","narbe_kreuz"],["Stirn","narbe_stirn"],["Glasgow-Lächeln","narbe_mund"],["Verbrannt","narbe_brand"],
		["Krallen","narbe_krallen"],["Pflaster","pflaster"]]],
	"tattoo":["Tattoo im Gesicht",[["Keins",""],["Drei Tränen","tat_traenen"],["Tribal","tat_stamm"],["Streifen","tat_streifen"],["Maori","tat_maori"],["Drache","tat_drache"],["Spinnennetz","tat_spinne"]]],
	"ink":["Tattoo am Körper",[["Keins",""],["Irezumi Drache","iro_drache"],["Irezumi Tiger","iro_tiger"],["Irezumi Koi","iro_koi"],["Irezumi Hannya","iro_hannya"]]],
	"makeup":["Schminke",[["Keine",""],["Lidstrich","schminke_lidstrich"],["Rote Lippen","schminke_rot"],["Schwarze Lippen","schminke_schwarz"],["Glamour","schminke_glamour"],["Kriegsbemalung","schminke_kriegsbemalung"],
		["Oni","schminke_oni"],["Totenkopf","schminke_totenkopf"]]],
	"jewel":["Schmuck",[["Keiner",""],["Ohrringe","schmuck_ringe"],["Perlen","schmuck_perlen"],["Septum","schmuck_septum"],["Piercings","schmuck_piercing"],["Goldzähne","schmuck_goldzahn"],["Goldkette","schmuck_kette"],
		["Blume im Haar","schmuck_blume"],["Funkhörer","schmuck_funk"]]],
	"extra":["Kleinkram",[["Nichts",""],["Augenklappe","schmuck_klappe"],["Monokel","schmuck_monokel"],["Zigarre","schmuck_zigarre"],["Zahnstocher","schmuck_zahnstocher"],["Stirnband","schmuck_stirnband"],
		["Hachimaki","schmuck_hachimaki"],["Kopfhörer","schmuck_kopfhoerer"],["Brille","schmuck_brille"]]],
}
const SHAPES := {
	"face":["Kopfform",["Markant","Schmal","Breit","Länglich","Rund","Kantig"]],
	"eye":["Augenform",["Normal","Schmal","Groß","Müde","Eng","Weit"]],
	"brow":["Augenbrauen",["Normal","Dünn","Buschig","Böse","Traurig"]],
	"mouth":["Mund",["Normal","Schmal","Breit","Lächelnd"]],
	"skinmark":["Haut",["Rein","Sommersprossen","Muttermal","Rote Wangen"]],
	"build":["Körperbau",["Normal","Schmal","Kräftig","Muskelberg","Rund","Zierlich"]],
}
const HEAD_SCALE := [Vector3(1,1,1),Vector3(0.9,1,1),Vector3(1.08,1,1),Vector3(0.94,1.07,1),Vector3(1.07,0.95,1.03),Vector3(1.04,1.02,1)]
const TORSO := [Vector3(1,1,1),Vector3(0.89,1,1),Vector3(1.13,1,1),Vector3(1.24,1.02,1.16),Vector3(1.15,1,1.34),Vector3(0.80,0.97,0.88)]
const ARMS := [1.0,1.0,1.04,1.22,1.08,0.86]
const COLORS := {
	"skin":["Hautfarbe",["#f7d9c4","#f3c7a6","#e4b48f","#d8a27a","#c98e69","#b98460","#a5714e","#926047","#7a4c35","#653d2f","#4e2e23","#38211a","#b9c7a0","#9fb4d8"]],
	"hair":["Haarfarbe",["#17130f","#242124","#392a24","#5a3a26","#784335","#8f4a22","#ab7745","#d1a45f","#f0dca0","#b7adb1","#efebe4","#a3212b","#e0559a","#7a3fb0","#2f6fd0","#1fa39a","#3f9a48","#ff7a1f"]],
	"hair2":["Strähnen",["#392a24","#17130f","#f0dca0","#efebe4","#d02027","#e0559a","#7a3fb0","#2f6fd0","#25c2c7","#8ce04a","#ff7a1f","#f9c22e"]],
	"eyes":["Augenfarbe",["#493529","#7a5233","#836e49","#55704f","#2f9e44","#3d6187","#6aa6ff","#8f9aa0","#c9a030","#b03a22","#9b4de0","#f4f4f0"]],
}
## Hoch gebaute Frisuren verschwinden unter Hüten.
const TALL := ["haar_undercut","haar_tolle","haar_iro","haar_stachel","haar_afro","haar_knoten","haar_samurai","haar_dutt","haar_doppeldutt","haar_wuschel","haar_locken","haar_dauerwelle"]
## Ganze Köpfe, Körper und Ausrüstung für angeheuerte Leute (gangs.glb, merchants.glb, bosses.glb).
const HEADS := ["h_klappe","h_stahl","h_irokese","h_zopf","h_moni","h_dame","h_pate","h_silber","h_grinsen","h_veteran","h_tuch","h_schaedel","h_haube","h_eisen","h_brand","h_gas","h_kiefer","h_binden","h_witwe","h_swat","h_visier",
	"m_shogun","m_disko","m_splitter","m_treibjagd","m_contessa","m_schrott","m_ratten","m_frost","m_puppe","m_beton","m_zahnarzt","m_napalm","m_bulldogge","m_metzger","m_tornado","m_taucher","m_imkerin","m_blattgold"]
const HEAD_NAMES := {"h_klappe":"Augenklappe","h_stahl":"Stahlgebiss","h_irokese":"Irokese","h_zopf":"Goldzahn","h_moni":"Moni","h_dame":"Dame","h_pate":"Pate","h_silber":"Silbergesicht","h_grinsen":"Grinser","h_veteran":"Veteran","h_tuch":"Halstuch",
	"h_schaedel":"Totenkopftuch","h_haube":"Sturmhaube","h_eisen":"Eisenmaske","h_brand":"Verbrannt","h_gas":"Gasmaske","h_kiefer":"Kiefer","h_binden":"Bandagen","h_witwe":"Witwe","h_swat":"Spezialeinheit","h_visier":"Visierhelm",
	"m_shogun":"Fußsoldat","m_disko":"Disko","m_splitter":"Butler","m_treibjagd":"Jäger","m_contessa":"Türsteher","m_schrott":"Schrauber","m_ratten":"Ratte","m_frost":"Eis","m_puppe":"Puppe","m_beton":"Bauarbeiter","m_zahnarzt":"OP-Haube",
	"m_napalm":"Schutzbrille","m_bulldogge":"Bulldogge","m_metzger":"Schwein","m_tornado":"Luchador","m_taucher":"Taucher","m_imkerin":"Imker","m_blattgold":"Goldbrille"}
const BODIES := {"":"Eigene Kleidung","b_anzug":"Anzug","b_smoking":"Smoking","b_samt":"Samtjacke","b_dame":"Abendkleid","b_leder":"Lederjacke","b_kutte":"Kutte","b_tank":"Tanktop","b_weste":"Weste","b_mantel":"Mantel","b_pelz":"Pelz","b_daune":"Daunenjacke","b_swat":"Einsatzweste","b_streife":"Streifenuniform"}
const GEARS := {"":"Nichts","x_schlaeger":"Schläger auf dem Rücken","x_axt":"Axt","x_macheten":"Macheten","x_kette":"Kette","x_knochen":"Knochen","x_patronen":"Patronengurt","x_schal":"Schal"}

static var _raw := {}
static var _made := {}


static func piece(field: String, value: int) -> String:
	var list: Array = FIELDS[field][1]
	return str(list[value][1]) if value>=0 and value<list.size() else ""


## Neue Felder eines Profils, geprüft. Alte Profile bekommen überall die 0.
static func clean(raw: Dictionary) -> Dictionary:
	var result := {}
	for field: String in FIELDS:
		result[field] = clampi(_whole(raw.get(field,0)),0,FIELDS[field][1].size()-1)
	for field: String in SHAPES:
		result[field] = clampi(_whole(raw.get(field,0)),0,SHAPES[field][1].size()-1)
	for field: String in COLORS:
		var code: Variant = raw.get(field+"_c","")
		if code is String and (code as String).is_valid_html_color():
			result[field+"_c"] = "#"+Color(code as String).to_html(false)
	return result


static func _whole(value: Variant) -> int:
	return int(value) if (value is int or value is float) and is_finite(value) else 0


## Trägt dieses Aussehen etwas aus dem neuen Baukasten?
static func fancy(appearance: Dictionary) -> bool:
	return appearance.has("beard") or int(appearance.get("cut",0))>2


static func hue(appearance: Dictionary, field: String, fallback: Color) -> Color:
	var code := str(appearance.get(field+"_c",""))
	return Color(code) if code.is_valid_html_color() else fallback


## Einzelheiten fürs Gesicht (crew_face.gd), ohne Zufall.
static func detail(appearance: Dictionary) -> Dictionary:
	var eye := int(appearance.get("eye",0))
	var brow := int(appearance.get("brow",0))
	var mouth := int(appearance.get("mouth",0))
	var skin := int(appearance.get("skinmark",0))
	return {"beard":0,"eye_height":[1.0,0.66,1.36,0.80,1.0,1.05][eye],"eye_gap":[0.0,0.0,0.001,0.0,-0.006,0.007][eye],"nose":1.0,"mouth":[1.0,0.76,1.28,1.08][mouth],
		"brow":[1.2,0.8,2.1,1.7,1.2][brow],"brow_tilt":[0.0,0.0,0.0,0.26,-0.22][brow],"freckles":skin==1,"mole":skin==2,"blush":skin==3,"cheer":mouth==3}


static func _fetch() -> void:
	if _raw.is_empty() and Rig.available() and ResourceLoader.exists(FILE):
		Rig._open(FILE,func(label: String, mesh: Mesh, at: Transform3D): _raw[label] = [mesh,at])


## Mehrere Stücke eines Gelenks als ein Mesh mit einer Oberfläche.
static func merged(pieces: Array, joint: String, tints: Dictionary) -> ArrayMesh:
	_fetch()
	var list := pieces.filter(func(name_of): return _raw.has("%s_%s" % [name_of,joint]))
	if list.is_empty():
		return null
	var key := "%s|%s|%s%s%s" % [joint,",".join(PackedStringArray(list)),tints.skin,tints.hair,tints.gang]
	if _made.has(key):
		return _made[key]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for name_of: String in list:
		var entry: Array = _raw["%s_%s" % [name_of,joint]]
		var part := Rig._bake(entry[0],entry[1],tints).surface_get_arrays(0)
		var first := points.size()
		points.append_array(part[Mesh.ARRAY_VERTEX])
		normals.append_array(part[Mesh.ARRAY_NORMAL])
		colors.append_array(part[Mesh.ARRAY_COLOR])
		for index: int in part[Mesh.ARRAY_INDEX]:
			order.append(first+index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,Rig._skin)
	if _made.size()>260:
		_made.clear()
	_made[key] = mesh
	return mesh


## Von crew_model.build() nach dem Gesicht: alles Zusätzliche anhängen.
static func dress(model: Node3D, appearance: Dictionary, skin: Color, hair: Color) -> void:
	var tints := {"skin":"#"+skin.to_html(false),"hair":"#"+hair.to_html(false),"gang":"#"+hue(appearance,"hair2",hair.lightened(0.22)).to_html(false),"dark":"#"+hair.lerp(skin,0.42).to_html(false)}
	var hairdo := piece("cut",int(appearance.get("cut",0)))
	var plain := []
	for field in ["beard","nose","mark","tattoo","makeup","jewel","extra","ink"]:
		var name_of := piece(field,int(appearance.get(field,0)))
		if name_of!="":
			plain.append(name_of)
	var joints := {"Kopf":model._head,"Rumpf":model._torso,"OberarmL":model._arms[0],"OberarmR":model._arms[1],"UnterarmL":model._forearms[0],"UnterarmR":model._forearms[1]}
	var ink := []
	for joint: String in joints:
		var part := _hang(model,merged(plain,joint,tints),joints[joint],"Aussehen"+joint)
		if part and joint!="Kopf" and int(appearance.get("ink",0))>0:
			ink.append(part)
	if hairdo.begins_with("haar_"):
		var full := _hang(model,merged([hairdo],"Kopf",tints),model._head,"Frisur")
		if hairdo in TALL:
			var low := _hang(model,merged(["haar_stoppel"],"Kopf",tints),model._head,"FrisurFlach")
			if low:
				low.hide()
				model.set_meta("tall_hair",[full,low])
	if not ink.is_empty():
		model.set_meta("body_ink",ink)


static func _hang(model: Node3D, mesh: ArrayMesh, parent: Node3D, label: String) -> MeshInstance3D:
	if not mesh:
		return null
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.set_meta("keep_live",true)
	if model.npc_render:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 160.0
	parent.add_child(part)
	return part


## Hut auf oder ab, Oberteil an oder aus.
static func cover(model: Node3D, hat: bool, shirt: bool, sleeves: bool) -> void:
	if model.has_meta("tall_hair"):
		var pair: Array = model.get_meta("tall_hair")
		pair[0].visible = not hat
		pair[1].visible = hat
	for part: MeshInstance3D in model.get_meta("body_ink",[]):
		part.visible = not (sleeves if String(part.name).contains("Unterarm") else shirt)


## Bildchen fürs Menü (textures/look_icons.png, gerendert von tests/make_look_icons.gd).
static func order() -> Array:
	var list := []
	for field: String in FIELDS:
		for entry: Array in FIELDS[field][1]:
			if entry[1]!="":
				list.append(entry[1])
	return list+HEADS


static func icon(name_of: String) -> Texture2D:
	var index := order().find(name_of)
	if index<0 or not ResourceLoader.exists(SHEET):
		return null
	var picture := AtlasTexture.new()
	picture.atlas = load(SHEET)
	picture.region = Rect2((index%COLUMNS)*ICON,int(index/COLUMNS)*ICON,ICON,ICON)
	return picture


## Zufälliges Aussehen. woman: eher lange Haare, kein Bart.
static func random(woman := false) -> Dictionary:
	var long := [15,16,17,18,19,20,21,28,29]
	var result := {"cut":long.pick_random() if woman else [0,1,2,3,4,5,6,7,9,10,11,12,13,14,22,23,24,25,26,27].pick_random(),"beard":0 if woman or randf()<0.45 else randi_range(1,12),"nose":randi_range(0,4) if randf()<0.5 else 0,
		"mark":randi_range(1,8) if randf()<0.25 else 0,"tattoo":randi_range(1,6) if randf()<0.18 else 0,"ink":randi_range(1,4) if randf()<0.12 else 0,"makeup":([1,2,4].pick_random() if randf()<0.6 else 0) if woman else 0,
		"jewel":randi_range(1,8) if randf()<0.3 else 0,"extra":randi_range(1,8) if randf()<0.2 else 0}
	for field in SHAPES:
		result[field] = randi_range(0,SHAPES[field][1].size()-1)
	if woman:
		result.build = [1,5,0].pick_random()
	for field in COLORS:
		var list: Array = COLORS[field][1]
		result[field+"_c"] = list[randi_range(0,(11 if field=="skin" else 10 if field=="hair" else list.size()-1))]
	return clean(result)
