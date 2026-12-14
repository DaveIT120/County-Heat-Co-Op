extends RefCounted
## Nox – freche Kurierin. Schnelle Aufträge in der Nähe.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "nox"
const NAME := "Nox"
const TITLE := "Kurierin"
const ROLE := "dealer"
const SPECIALTY := "near"
const JACKET := Color("#232a3d")
const APPEARANCE := {"skin":2,"hair":0,"eyes":1,"pants":1,"shoes":0,"face":2,"cut":2,"build":1,"style":1}
const SCALE := Vector3(0.94,0.95,0.94)
const IDLE := "fidget"
const LINES := {
	"greet":["Yo. Schnell rein, schnell raus, schnell bezahlt. So mag ich das.","Ich hab Adressen gleich um die Ecke. Kein langer Weg, kein langes Gelaber.","Du schuldest mir nichts. Noch nicht."],
	"greet_darling":["Hey, Darling! Vesper hat mich gezwungen, dir die besten Adressen zu geben. Ehrlich, gezwungen.","Darling ist da! Schnell, tu so, als wäre ich beschäftigt."],
	"greet_with_darling":["Du bist mit Darling unterwegs? Cool. Fass bloß Vespers Gläser nicht an."],
	"small_talk":["Die Flügel? Echt. Fliegen? Nicht wirklich.","Die Schleife am Schwanz hat Pip mir umgebunden. Sie geht nicht mehr ab."],
	"accept":["Läuft. Ich zähl die Minuten."],
	"done":["Zack, erledigt. Hier, dein Geld, bevor ich es ausgebe."],
	"busy":["Mach erst deinen anderen Job fertig, dann reden wir."],
}


static func dress(body: Node3D) -> void:
	S.recolor(body, Color("#392a24"), Color("#a48fd0"))
	S.recolor(body, Color("#35333e"), Color("#151218"))
	S.recolor(body, Color("#d2c8a9"), Color("#2c2230"))
	body.dress_dealer(0)
	var patch := "#8e2335"
	var stitch := "#e9dcc8"
	S.box(body._torso, Vector3(0.08, 0.07, 0.012), Vector3(0.12, 0.30, -0.134), patch, Vector3(0,0,0.2))
	S.box(body._torso, Vector3(0.07, 0.06, 0.012), Vector3(-0.10, 0.12, -0.134), "#3d6b6b", Vector3(0,0,-0.15))
	for i in 4:
		S.box(body._torso, Vector3(0.012, 0.012, 0.008), Vector3(0.09+i*0.02, 0.27+i*0.012, -0.142), stitch)
	for arm in body._arms:
		S.box(arm, Vector3(0.05, 0.05, 0.012), Vector3(0, -0.06, -0.077), patch)
	S.skirt(body, "#8e2335", 0.18, 0.06, "#151218")
	for thigh in body._thighs:
		for i in 3:
			S.box(thigh, Vector3(0.012, 0.17, 0.236), Vector3(-0.05+i*0.05, 0.0, 0.0), "#151218")
	S.stockings(body, "#151218", "#8e2335")
	S.boots(body, "#2c2230")
	S.box(body._head, Vector3(0.20, 0.05, 0.03), Vector3(0.02, 0.235, -0.112), "#a48fd0", Vector3(0,0,-0.1))
	S.horns(body._head, "nub", "#1a1620")
	S.wings(body._torso, "#2c2230", "#4a2c3c", 0.55)
	S.tail(body._hips, "#2c2230", "#2c2230", "#e05a8a")
	S.lashes(body._head, "#151218")
