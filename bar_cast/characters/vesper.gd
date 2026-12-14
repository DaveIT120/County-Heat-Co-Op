extends RefCounted
## Vesper – Besitzer der Bar, immer hinter der Theke. Gotischer Dämon mit Zylinder und langem Mantel.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "vesper"
const NAME := "Vesper"
const TITLE := "Besitzer der Bar"
const ROLE := "owner"
const SPECIALTY := ""
const DARLING := false
const JACKET := Color("#15121a")
const APPEARANCE := {"skin":1,"hair":1,"eyes":0,"pants":1,"shoes":0,"face":1,"cut":2,"build":0,"style":1}
const SCALE := Vector3(1.0,1.07,1.0)
## Lieblingstätigkeiten und wie oft sie ihren Platz verlässt (0..1).
const LIKES := ["drink","read","look"]
const WANDER := 0.45
const IDLE := "counter"
const LINES := {
	"greet":["Willkommen in meinem Keller. Hut ab, Mantel an, Manieren mit.","Noch ein Gesicht aus der Oberwelt. Was darf es sein?","Leise bitte. Das Grammophon mag keine Unruhe.","Die Kerzen brennen für dich. Bild dir nichts darauf ein."],
	"greet_with_darling":["Du bist also Rosalies Darling. Sie redet von nichts anderem. Benimm dich, sie hat Freunde hier.","Ah, Rosalies Liebling. Sie hat mir verboten, dir Wasser auszuschenken. Nur das Beste, sagt sie."],
	"small_talk":["Der Zylinder? Ein Geschenk. Von wem, bleibt mein Geheimnis.","Jeder Gast lässt etwas hier. Die meisten nur Geld.","Wer an meiner Theke streitet, trinkt danach Wasser. Für immer.","Ich poliere Gläser, die niemand benutzt. Es beruhigt."],
	"news":["Heute sitzen %s in meiner Bar. Sprich sie an, wenn du Arbeit suchst.","Ich höre viel hinter dieser Theke. Heute sind %s im Haus."],
	"drink":["Ein Glas Höllenkirsch. Zwanzig Dollar, und kein Wort zu den Gläsern.","Hier. Langsam trinken, es beißt zurück.","Mit Kirsche obendrauf. Ich bin heute großzügig."],
	"no_money":["Ohne Geld kein Höllenkirsch. Auch nicht mit traurigem Blick."],
	"done":["Saubere Arbeit. Ich zahle für meine Damen, wenn sie gerade nicht da sind."],
}


static func dress(body: Node3D) -> void:
	var pale := Color("#e6d3cf")
	S.recolor(body, Color("#f3c7a6"), pale)
	S.recolor(body, Color("#f3c7a6").darkened(0.13), pale.darkened(0.12))
	S.recolor(body, Color("#242124"), Color("#121016"))
	S.recolor(body, Color("#d2c8a9"), Color("#121016"))
	var coat := "#15121a"
	var red := "#a3162c"
	var silver := "#c9c6d4"
	S.coat_tails(body, coat, red, 0.58)
	S.box(body._torso, Vector3(0.20, 0.30, 0.012), Vector3(0, 0.25, -0.134), red)
	for i in 4:
		S.box(body._torso, Vector3(0.02, 0.02, 0.01), Vector3(-0.06, 0.15+i*0.065, -0.142), silver, Vector3.ZERO, 0.2)
	S.high_collar(body._torso, coat, red)
	S.box(body._torso, Vector3(0.07, 0.09, 0.03), Vector3(0, 0.38, -0.145), red, Vector3(0,0,0.0))
	S.box(body._torso, Vector3(0.035, 0.035, 0.016), Vector3(0, 0.39, -0.165), "#ff2d4b", Vector3(0,0,0.785), 1.2)
	S.chain(body._torso, [Vector3(-0.15,0.33,-0.135), Vector3(-0.08,0.25,-0.14), Vector3(0.0,0.23,-0.142)], 0.008, 0.008, silver)
	for arm in body._arms:
		S.box(arm, Vector3(0.15, 0.07, 0.16), Vector3(0, 0.005, 0), coat)
	for forearm in body._forearms:
		S.box(forearm, Vector3(0.122, 0.05, 0.13), Vector3(0, -0.19, 0), red)
		S.box(forearm, Vector3(0.118, 0.10, 0.125), Vector3(0, -0.226, -0.005), "#1c1820")
	var hair := "#121016"
	S.long_hair(body._head, hair, 0.24, false)
	S.box(body._head, Vector3(0.13, 0.05, 0.03), Vector3(-0.06, 0.245, -0.112), hair, Vector3(0,0,0.25))
	S.box(body._head, Vector3(0.05, 0.10, 0.03), Vector3(-0.10, 0.20, -0.112), hair)
	S.top_hat(body._head, "#141117", red)
	S.horns(body._head, "side", "#16121a", silver)
	S.pointy_ears(body._head, pale)
	S.earrings(body._head, silver, 0.035)
	for brow in S._find_box(body._head, Vector3(0.049, 0.009, 0.009)):
		brow.rotation.z = 0.05 if brow.position.x>0 else -0.05
	for iris in S._find_box(body._head, Vector3(0.016, 0.019, 0.007)):
		iris.material_override = S.mat("#e0223f", 0.8)
	S.wings(body._torso, "#16121a", "#5e0f1e", 0.95)
	S.boots(body, "#121016", silver)
