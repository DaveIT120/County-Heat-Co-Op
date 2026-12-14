extends RefCounted
## Brunhild – riesige Türsteherin. Nur schwere Aufträge.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "brunhild"
const NAME := "Brunhild"
const TITLE := "Türsteherin"
const ROLE := "dealer"
const SPECIALTY := "hard"
const JACKET := Color("#151317")
const APPEARANCE := {"skin":0,"hair":1,"eyes":0,"pants":1,"shoes":0,"face":2,"cut":2,"build":2,"style":0}
const SCALE := Vector3(1.16,1.14,1.16)
const IDLE := "arms_crossed"
const LINES := {
	"greet":["Schwer. Gefährlich. Gut bezahlt.","Du willst einfach? Geh zu Pip.","Hm."],
	"greet_darling":["Darling. Vesper sagt, ich soll nett sein. Das ist nett.","…Hallo, Darling. Wer dir wehtut, bekommt Besuch."],
	"greet_with_darling":["Du gehörst zu Darling. Also stehst du unter meinem Schutz. Mach mir keine Arbeit."],
	"small_talk":["Die Ketten sind nicht zur Deko.","Ich habe mal eine Tür getragen. Mit Rahmen."],
	"accept":["Gut. Komm lebend zurück."],
	"done":["Respekt. Hier."],
	"busy":["Ein Job nach dem anderen."],
}


static func dress(body: Node3D) -> void:
	var red := Color("#a8322e")
	S.recolor(body, Color("#c98e69"), red)
	S.recolor(body, Color("#c98e69").darkened(0.13), red.darkened(0.15))
	S.recolor(body, Color("#b87656"), red.darkened(0.15))
	S.recolor(body, Color("#242124"), Color("#141114"))
	S.recolor(body, Color("#35333e"), Color("#262329"))
	S.recolor(body, Color("#d2c8a9"), Color("#141114"))
	S.boots(body, "#141114", "#8f8c95")
	var steel := "#8f8c95"
	for i in 7:
		var t := float(i)/6.0
		S.box(body._torso, Vector3(0.045, 0.03, 0.02), Vector3(-0.19+t*0.38, 0.38-t*0.30, -0.136), steel, Vector3(0,0,-0.67+float(i%2)*1.2), 0.1)
	for i in 5:
		S.box(body._hips, Vector3(0.06, 0.025, 0.02), Vector3(-0.15+i*0.075, 0.02+float(i%2)*0.012, -0.125), steel)
	for forearm in body._forearms:
		S.box(forearm, Vector3(0.125, 0.06, 0.13), Vector3(0, -0.16, 0), "#141114")
		for i in 3:
			S.box(forearm, Vector3(0.13, 0.008, 0.135), Vector3(0, -0.14-i*0.02, 0), steel)
	S.ponytail(body._head, "#141114", steel)
	S.box(body._head, Vector3(0.20, 0.03, 0.03), Vector3(0.0, 0.25, -0.112), "#141114")
	S.horns(body._head, "heavy", "#1b1719", "#3d3438")
	S.pointy_ears(body._head, red)
	S.box(body._head, Vector3(0.012, 0.06, 0.008), Vector3(-0.07, 0.19, -0.118), "#e7d6c6")
	S.tail(body._hips, red, "#1b1719")
	S.lashes(body._head, "#141114")
	S.earrings(body._head, "#8f8c95", 0.03)
	for side in [-1.0, 1.0]:
		S.box(body._head, Vector3(0.04, 0.16, 0.05), Vector3(side*0.124, 0.17, -0.06), "#141114")
