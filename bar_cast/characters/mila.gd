extends RefCounted
## Mila – freche Kurierin im Kapuzenpulli mit Flicken (früheres Nox-Design). Schnelle Aufträge in der Nähe.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "mila"
const NAME := "Mila"
const TITLE := "Kurierin"
const ROLE := "dealer"
const SPECIALTY := "near"
const DARLING := false
const JACKET := Color("#1c1a22")
const APPEARANCE := {"skin":2,"hair":3,"eyes":1,"pants":1,"shoes":0,"face":1,"cut":2,"build":0,"style":1}
const SCALE := Vector3(0.92,0.95,0.92)
## Lieblingstätigkeiten und wie oft sie ihren Platz verlässt (0..1).
const LIKES := ["phone","chat","stretch"]
const WANDER := 0.75
const IDLE := "fidget"
const LINES := {
	"greet":["Hiii! Schnell rein, schnell raus, schnell bezahlt. So mag ich das!","Ich hab Adressen gleich um die Ecke. Kein langer Weg, versprochen!","Du siehst aus wie jemand, der rennen kann. Perfekt."],
	"greet_with_darling":["Oh! Du bist Rosalies Darling, oder? Sie hat gequietscht, als du reingekommen bist. Ehrlich."],
	"small_talk":["Die Flügel? Echt. Fliegen? Nur bergab.","Die Schleife am Schwanz hat Rosalie mir umgebunden. Sie geht nicht mehr ab.","Ronja hat mir mal das Leben gerettet. Und dann meinen Kuchen gegessen."],
	"accept":["Läuft! Ich zähl die Minuten."],
	"done":["Zack, erledigt! Hier, dein Geld, bevor ich es für Süßes ausgebe."],
	"busy":["Mach erst deinen anderen Job fertig, dann reden wir!"],
}


static func dress(body: Node3D) -> void:
	S.recolor(body, Color("#35333e"), Color("#141016"))
	S.recolor(body, Color("#d2c8a9"), Color("#2a1c22"))
	var hoodie := "#1c1a22"
	var red := "#c42037"
	var cream := "#efe3cf"
	S.female_body(body, hoodie, "#141016", 0.9, 0.94)
	S.box(body._torso, Vector3(0.26, 0.10, 0.05), Vector3(0, 0.15, -0.105), hoodie)
	S.box(body._torso, Vector3(0.24, 0.012, 0.01), Vector3(0, 0.20, -0.131), red)
	S.box(body._torso, Vector3(0.09, 0.08, 0.012), Vector3(0.10, 0.34, -0.19), red, Vector3(0.18,0,0.2))
	S.box(body._torso, Vector3(0.07, 0.06, 0.012), Vector3(-0.09, 0.12, -0.112), "#3f7f7a", Vector3(0,0,-0.15))
	for i in 4:
		S.box(body._torso, Vector3(0.010, 0.010, 0.008), Vector3(0.065+i*0.022, 0.31+i*0.014, -0.198), cream)
		S.box(body._torso, Vector3(0.010, 0.010, 0.008), Vector3(-0.115+i*0.02, 0.10+i*0.01, -0.12), cream)
	for arm in body._arms:
		S.box(arm, Vector3(0.05, 0.05, 0.012), Vector3(0, -0.06, -0.077), red)
	for forearm in body._forearms:
		S.box(forearm, Vector3(0.115, 0.04, 0.125), Vector3(0, -0.17, 0), red)
	S.skirt(body, red, 0.18, 0.07, "#141016")
	for thigh in body._thighs:
		for i in 3:
			S.box(thigh, Vector3(0.012, 0.17, 0.236), Vector3(-0.05+i*0.05, 0.0, 0.0), "#7d1020")
	S.stockings(body, "#141016", red)
	S.boots(body, "#2a1c22", "#c9c6d4")
	S.box(body._head, Vector3(0.24, 0.06, 0.03), Vector3(0.01, 0.245, -0.113), "#c9a46a", Vector3(0,0,-0.08))
	for side in [-1.0, 1.0]:
		S.box(body._head, Vector3(0.035, 0.13, 0.04), Vector3(side*0.115, 0.17, -0.10), "#c9a46a")
	S.hood(body._head, hoodie, red)
	S.horns(body._head, "side", red, "#5e0f1e")
	S.friendly_face(body._head, "#d03a55", "#1a0e12", "#c23a54", true, "smirk")
	S.wings(body._torso, "#141016", "#8c1c2c", 0.55)
	S.tail(body._hips, "#141016", "#141016", cream)
