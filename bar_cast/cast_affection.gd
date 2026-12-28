extends RefCounted
## Zuneigung der Bar-Figuren zum lokalen Spieler. Gespeichert pro Spielerprofil UND Spielstand
## (Schlüssel "profil@spielstand") auf dem eigenen Rechner; jeder Spielstand beginnt bei null und
## der Stand wird zusätzlich in jeden Speicherpunkt geschrieben, damit Laden ihn exakt zurückholt. 10 Stufen à 100 Punkte; jede Stufe
## 1 bringt ein eigenes Geschenk (friend_rewards.gd).

const FILE := "user://bar_cast_affection.cfg"
const STEP := 100
const LEVELS := 10
const MAX := STEP*LEVELS
## Punkte je Anlass.
const GAIN := {
	"talk": 8,
	"drink": 5,
	"accept": 15,
	"done": 40,
	"deal": 4,
	"heist": 120,
}
const STAGES := ["Fremd", "Bekannt", "Stammgast", "Vertraut", "Verbündet", "Freundschaft",
	"Komplizen", "Vertrauen", "Seelenverwandt", "Unzertrennlich", "Herzblut"]

var profile := "gast"
var points := {}
var talked := {}
## Wen man schon getroffen hat (Ort der letzten Begegnung) und wer sein Geschenk schon übergeben hat.
var met := {}
var gifted := {}
## Erledigte Nebenquests
var stories := {}


func load_for(key: String) -> void:
	profile = key if not key.is_empty() else "gast"
	points = {}
	talked = {}
	met = {}
	gifted = {}
	stories = {}
	var file := ConfigFile.new()
	if file.load(FILE)!=OK:
		return
	var section := profile
	# Alte Spielstände (vor der Trennung) erben einmalig die frühere, profilweite Zuneigung.
	if not file.has_section(section) and profile.ends_with("@alt"):
		section = profile.get_slice("@", 0)
	if not file.has_section(section):
		return
	points = file.get_value(section, "points", {})
	talked = file.get_value(section, "talked", {})
	met = file.get_value(section, "met", {})
	gifted = file.get_value(section, "gifted", {})
	stories = file.get_value(section, "stories", {})


func export_state() -> Dictionary:
	return {"points": points.duplicate(), "talked": talked.duplicate(), "met": met.duplicate(), "gifted": gifted.duplicate(), "stories": stories.duplicate()}


func import_state(key: String, data: Dictionary) -> void:
	profile = key if not key.is_empty() else "gast"
	points = Dictionary(data.get("points", {})).duplicate()
	talked = Dictionary(data.get("talked", {})).duplicate()
	met = Dictionary(data.get("met", {})).duplicate()
	gifted = Dictionary(data.get("gifted", {})).duplicate()
	stories = Dictionary(data.get("stories", {})).duplicate()
	save()


func save() -> void:
	var file := ConfigFile.new()
	file.load(FILE)
	file.set_value(profile, "points", points)
	file.set_value(profile, "talked", talked)
	file.set_value(profile, "met", met)
	file.set_value(profile, "gifted", gifted)
	file.set_value(profile, "stories", stories)
	file.save(FILE)


func value(id: String) -> int:
	return clampi(int(points.get(id, 0)), 0, MAX)


func level(id: String) -> int:
	return value(id)/STEP


## Gibt die neu erreichten Stufen zurück (leer, wenn keine).
func add(id: String, amount: int) -> Array[int]:
	var before := level(id)
	points[id] = clampi(value(id)+amount, 0, MAX)
	save()
	var reached: Array[int] = []
	for step in range(before+1, level(id)+1):
		reached.append(step)
	return reached


## Plaudern zählt einmal pro Spieltag und Figur.
func can_talk(id: String, day: int) -> bool:
	return int(talked.get(id, -1))!=day


func mark_talk(id: String, day: int) -> void:
	talked[id] = day


func hearts(id: String) -> String:
	var full := level(id)
	return "♥".repeat(full)+"♡".repeat(LEVELS-full)


func summary(id: String) -> String:
	var lv := level(id)
	if lv>=LEVELS:
		return "%s  %s · alle Stufen" % [hearts(id), STAGES[lv]]
	return "%s  %s · %d/%d" % [hearts(id), STAGES[lv], value(id)%STEP, STEP]
