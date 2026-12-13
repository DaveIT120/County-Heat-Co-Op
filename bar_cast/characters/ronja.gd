extends RefCounted
## Ronja – große Punk-Türsteherin mit Lederjacke und Undercut. Nur schwere Aufträge.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "ronja"
const NAME := "Ronja"
const TITLE := "Leibwächterin"
const ROLE := "dealer"
const SPECIALTY := "hard"
const DARLING := false
const JACKET := Color("#a3162c")
const APPEARANCE := {"skin":3,"hair":0,"eyes":0,"pants":1,"shoes":0,"face":1,"cut":2,"build":0,"style":0}
const SCALE := Vector3(1.04,1.09,1.04)
## Lieblingstätigkeiten und wie oft sie ihren Platz verlässt (0..1).
const LIKES := ["stretch","drink","chat"]
const WANDER := 0.45
const IDLE := "arms_crossed"
const LINES := {
	"greet":["Schwere Jobs. Gefährlich. Gut bezahlt. Interesse?","Du willst es einfach? Dann geh zu Mila.","Ich passe auf diese Bar auf. Und heute vielleicht auf dich."],
	"greet_with_darling":["Du gehörst zu Rosalie. Also stehst du unter meinem Schutz. Mach mir keine Arbeit."],
	"small_talk":["Die Hörner sind echt. Die Muskeln auch.","Ich habe mal eine Tür getragen. Mit Rahmen. Und Vermieter.","Vesper bezahlt mich in Kirschen. Und Geld. Hauptsächlich Kirschen."],
	"accept":["Gut. Komm lebend zurück, das ist eine Anweisung."],
	"done":["Respekt. Hier, hast du dir verdient."],
	"busy":["Ein Job nach dem anderen."],
}


static func dress(body: Node3D) -> void:
	S.recolor(body, Color("#392a24"), Color("#e2551f"))
	S.recolor(body, Color("#35333e"), Color("#3a3a42"))
	S.recolor(body, Color("#d2c8a9"), Color("#141016"))
	var red := "#a3162c"
	var leather := "#141016"
	var gold := "#d8b25a"
	S.female_body(body, red, "#3a3a42", 1.1, 1.05)
	# Kurze Lederjacke mit Schulterpolstern, offen über dem roten Top.
	S.box(body._torso, Vector3(0.38, 0.17, 0.24), Vector3(0, 0.34, 0.012), leather)
	for side in [-1.0, 1.0]:
		S.box(body._torso, Vector3(0.06, 0.20, 0.02), Vector3(side*0.13, 0.30, -0.12), leather, Vector3(0,0,side*0.1))
		S.box(body._torso, Vector3(0.13, 0.05, 0.19), Vector3(side*0.22, 0.43, 0.0), leather)
	for arm in body._arms:
		S.box(arm, Vector3(0.15, 0.17, 0.16), Vector3(0, -0.06, 0), leather)
	S.box(body._torso, Vector3(0.12, 0.03, 0.12), Vector3(0, 0.445, -0.005), leather)
	for i in 5:
		S.box(body._torso, Vector3(0.012, 0.02, 0.012), Vector3(-0.05+i*0.025, 0.43, -0.068), "#c9c6d4", Vector3(0,0,0.785))
	for i in 6:
		S.box(body._hips, Vector3(0.05, 0.022, 0.02), Vector3(-0.16+i*0.065, 0.03+float(i%2)*0.012, -0.13), "#c9c6d4")
	for thigh in body._thighs:
		S.box(thigh, Vector3(0.06, 0.04, 0.01), Vector3(0.02, -0.20, -0.088), "#5a5a64")
	S.boots(body, leather, gold)
	# Undercut: eine Seite kurz, oben lang und zur Seite gekämmt.
	S.box(body._head, Vector3(0.20, 0.08, 0.26), Vector3(0.03, 0.29, 0.0), "#e2551f")
	S.box(body._head, Vector3(0.14, 0.05, 0.05), Vector3(0.07, 0.245, -0.11), "#e2551f", Vector3(0,0,-0.35))
	S.box(body._head, Vector3(0.04, 0.20, 0.20), Vector3(0.125, 0.17, 0.02), "#e2551f")
	S.box(body._head, Vector3(0.24, 0.16, 0.04), Vector3(0, 0.19, 0.118), "#e2551f")
	S.box(body._head, Vector3(0.006, 0.09, 0.18), Vector3(-0.122, 0.20, 0.02), "#3a2018")
	S.horns(body._head, "heavy", "#141016", "#3a3a42")
	for side in [-1.0, 1.0]:
		S.box(body._head, Vector3(0.05, 0.05, 0.05), Vector3(side*0.20, 0.30, 0.01), gold, Vector3.ZERO, 0.3)
	S.pointy_ears(body._head, Color("#926047"))
	S.friendly_face(body._head, "#e0a030", "#1a0e12", "#7a2a2a", false, "smirk")
	for side in [-1.0, 1.0]:
		S.box(body._head, Vector3(0.008, 0.045, 0.045), Vector3(side*0.13, 0.08, 0.01), gold, Vector3.ZERO, 0.3)
	S.wings(body._torso, "#141016", "#3a0f1c", 0.95)
	S.tail(body._hips, "#141016", red)
