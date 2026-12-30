extends RefCounted

const FILE := "user://county_profiles.cfg"
const PALETTES := {
	"skin": ["#c98e69","#f3c7a6","#b98460","#926047","#653d2f"],
	"hair": ["#392a24","#242124","#ab7745","#784335","#b7adb1"],
	"eyes": ["#493529","#3d6187","#55704f","#836e49"],
	"shirt": ["#ce833c","#38485d","#eee4db","#3f6b59","#992d43","#343033"],
	"pants": ["#355880","#35333e","#6c655e","#323d36"],
	"shoes": ["#272727","#ebe2da","#51362a"],
}
## Nur für Spieler: Man ist nackt bis auf diese Boxershorts, alles andere muss man sich besorgen.
const BOXERS := [["Blau","#2f6fb0","#f1efe8",""],["Weiß mit Herzchen","#efe9e4","#c8323f","heart"],["Rot kariert","#a8323a","#f1e2c8","check"],
	["Schwarz","#1e1f23","#c9c9cc",""],["Gelb gepunktet","#e2b93a","#3a2f1c","dots"],["Rosa","#e07aa8","#fff2f8",""],["Tarnfarben","#5a6240","#2f3524","dots"],["Grün gestreift","#3f7d52","#e8f0e4","stripes"]]
## Was man an sich selbst einstellen kann. Kleidung gehört nicht dazu.
const EDITABLE := ["skin","hair","eyes","face","cut","build"]
const CHOICES := {
	"skin": ["Warm","Hell","Goldbraun","Braun","Dunkelbraun"],
	"hair": ["Braun","Schwarz","Blond","Rot","Grau"],
	"eyes": ["Braun","Blau","Grün","Hasel"],
	"shirt": ["Ocker","Marine","Creme","Grün","Weinrot","Anthrazit"],
	"pants": ["Jeans","Schwarz","Grau","Oliv"],
	"shoes": ["Schwarz","Weiß","Braun"],
	"face": ["Markant","Schmal","Breit"],
	"cut": ["Seitenscheitel","Kurz","Kahl"],
	"build": ["Normal","Schmal","Kräftig"],
	"style": ["T-Shirt","Langarmshirt","Anzug","Hemd"],
}
var active_id := ""
var entries := {}


func load_profiles() -> void:
	var file := ConfigFile.new()
	if file.load(FILE)!=OK:
		return
	entries = file.get_value("profiles","entries",{})
	active_id = str(file.get_value("profiles","active",""))
	if not entries.has(active_id):
		active_id = ""


func current() -> Dictionary:
	return entries.get(active_id,{})


func create(display_name: String, choices: Dictionary) -> Error:
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	entries[id] = sanitize(choices.merged({"id":id,"name":display_name},true))
	var result := activate(id)
	if result!=OK:
		entries.erase(id)
	return result


func revise(display_name: String, choices: Dictionary) -> Error:
	var profile := sanitize(choices.merged({"id":active_id,"name":display_name},true))
	if profile.is_empty() or not entries.has(active_id):
		return ERR_INVALID_PARAMETER
	var old: Dictionary = entries[active_id]
	entries[active_id] = profile
	var result := activate(active_id)
	if result!=OK:
		entries[active_id] = old
	return result


func activate(id: String) -> Error:
	if not entries.has(id):
		return ERR_INVALID_PARAMETER
	var file := ConfigFile.new()
	file.set_value("profiles","entries",entries)
	file.set_value("profiles","active",id)
	var result := file.save(FILE)
	if result==OK:
		active_id = id
	return result


static func sanitize(raw: Dictionary) -> Dictionary:
	var id := str(raw.get("id","")).to_lower()
	if id.length()!=32 or not id.is_valid_hex_number(false):
		return {}
	var display_name := str(raw.get("name","")).strip_edges().left(28)
	if display_name.is_empty():
		return {}
	var result := {"id":id,"name":display_name}
	for key in CHOICES:
		result[key] = clampi(int(raw.get(key,0)),0,CHOICES[key].size()-1) if key in EDITABLE else 0
	result.merge(preload("res://looks.gd").clean(raw),true)
	result.boxers = clampi(int(raw.get("boxers",0)),0,BOXERS.size()-1)
	return result


## Farbe des Spielers auf der Karte und an seinen Häusern.
static func badge(choices: Dictionary) -> Color:
	return Color(BOXERS[clampi(int(choices.get("boxers",0)),0,BOXERS.size()-1)][1])


static func color(choices: Dictionary, category: String) -> Color:
	var own := str(choices.get(category+"_c",""))
	if own.is_valid_html_color():
		return Color(own)
	var colors: Array = PALETTES[category]
	return Color(colors[clampi(int(choices.get(category,0)),0,colors.size()-1)])


static func appearance(seed_value: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var choices := {}
	for key in CHOICES:
		choices[key] = random.randi_range(0,CHOICES[key].size()-1)
	return choices
