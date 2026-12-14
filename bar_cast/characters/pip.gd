extends RefCounted
## Pip – winzige Imp mit riesiger Mütze und einer Tasche voller Schlüssel.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "pip"
const NAME := "Pip"
const TITLE := "Schlüsselkind"
const ROLE := "dealer"
const SPECIALTY := "cheap"
const JACKET := Color("#c07a2c")
const APPEARANCE := {"skin":1,"hair":2,"eyes":2,"pants":1,"shoes":0,"face":2,"cut":2,"build":1,"style":1}
const SCALE := Vector3(0.80,0.78,0.80)
const IDLE := "fidget"
const LINES := {
	"greet":["Hallo hallo hallo! Ich hab Jobs! Kleine Jobs! Billige Jobs! Aber dafür gibt's einen Dietrich dazu!","Psst. Willst du einen Schlüssel? Ich hab ganz viele. Keiner davon gehört mir.","Ich bin nicht klein, die Bar ist nur groß!"],
	"greet_darling":["DARLING! Vesper hat gesagt, wenn ich dich nerve, krieg ich keine Kirschen mehr. Ich nerve nicht, oder?","Darling, Darling! Ich hab dir einen extra schönen Dietrich rausgesucht!"],
	"greet_with_darling":["Du bist Darlings Freund? Dann bist du jetzt auch mein Freund! Das sind die Regeln!"],
	"small_talk":["Die Mütze war mal von Brunhild. Pssst.","Ich hab Nox eine Schleife an den Schwanz gemacht. Sie hat's noch nicht gemerkt."],
	"accept":["Juhu! Hier, ein Dietrich! Nicht verlieren!"],
	"done":["Du hast's geschafft! Hier, Geld! Glänzendes Geld!"],
	"busy":["Du hast schon einen Job! Ganz viele Jobs auf einmal geht nicht, hab ich probiert."],
}


static func dress(body: Node3D) -> void:
	var lilac := Color("#b7a4d8")
	S.recolor(body, Color("#f3c7a6"), lilac)
	S.recolor(body, Color("#f3c7a6").darkened(0.13), lilac.darkened(0.14))
	S.recolor(body, Color("#ab7745"), Color("#6fcaa8"))
	S.recolor(body, Color("#35333e"), Color("#2e2a38"))
	body.dress_dealer(1)
	S.bob(body._head, "#6fcaa8")
	S.box(body._head, Vector3(0.30, 0.10, 0.30), Vector3(0, 0.30, 0.0), "#3d7d7a")
	S.box(body._head, Vector3(0.26, 0.025, 0.20), Vector3(0, 0.255, -0.20), "#2f6462")
	S.horns(body._head, "nub", "#3a2c46")
	S.pointy_ears(body._head, lilac)
	for shin in body._shins:
		for i in 4:
			S.box(shin, Vector3(0.13, 0.03, 0.165), Vector3(0, -0.02-i*0.06, 0), "#e8dcc6" if i%2==0 else "#3d7d7a")
	var bag := S.box(body._torso, Vector3(0.20, 0.15, 0.08), Vector3(0.20, 0.00, -0.06), "#6b4630", Vector3(0,0,0.1))
	bag.name = "Schlüsseltasche"
	S.segment(body._torso, Vector3(-0.18,0.40,-0.13), Vector3(0.20,0.06,-0.10), 0.02, "#6b4630")
	for i in 4:
		S.box(body._torso, Vector3(0.018, 0.05, 0.008), Vector3(0.14+i*0.035, -0.08, -0.10), "#c9a45a", Vector3(0,0,0.3*i), 0.3)
	S.tail(body._hips, lilac, "#3a2c46")
	S.lashes(body._head, "#2e2a38")
