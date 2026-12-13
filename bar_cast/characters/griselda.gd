extends RefCounted
## Griselda – alte Veteranin. Aufträge mit Tresor-Bonus.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "griselda"
const NAME := "Griselda"
const TITLE := "Tresor-Veteranin"
const ROLE := "dealer"
const SPECIALTY := "safe"
const JACKET := Color("#efe5d4")
const APPEARANCE := {"skin":2,"hair":4,"eyes":3,"pants":3,"shoes":2,"face":2,"cut":2,"build":2,"style":1}
const SCALE := Vector3(1.0,0.96,1.0)
const IDLE := "watch"
const LINES := {
	"greet":["Tresore sind wie alte Leute. Man muss ihnen zuhören.","Zu meiner Zeit hat man noch mit dem Ohr geknackt. Heute mit Krach.","Setz dich. Oder steh. Mir egal, solange du zuhörst."],
	"greet_darling":["Ah, Vespers Darling. Der Junge ist ganz närrisch deinetwegen. Gefällt mir.","Darling, Kind. Iss genug, bevor du einsteigst. Tresore knackt man nicht mit leerem Magen."],
	"greet_with_darling":["Du bist mit Darling hier? Dann halt die Augen offen. Vesper verzeiht nichts."],
	"small_talk":["Die Uhr geht seit dreihundert Jahren falsch. Ich auch.","Brunhild war früher mal so klein wie Pip. Glaub mir das ruhig."],
	"accept":["Gut. Und vergiss den Tresor nicht, dafür zahle ich extra."],
	"done":["Ordentlich. Mit Tresor-Bonus, wie versprochen."],
	"busy":["Eins nach dem anderen, Kind."],
}


static func dress(body: Node3D) -> void:
	S.recolor(body, Color("#b7adb1"), Color("#c9c3c6"))
	S.recolor(body, Color("#323d36"), Color("#2e3f32"))
	S.box(body._torso, Vector3(0.452, 0.33, 0.265), Vector3(0, 0.20, 0.002), "#6b4a34")
	S.box(body._torso, Vector3(0.09, 0.30, 0.012), Vector3(0, 0.23, -0.136), "#efe5d4")
	for i in 3:
		S.box(body._torso, Vector3(0.02, 0.02, 0.01), Vector3(0.06, 0.10+i*0.07, -0.140), "#c9a45a", Vector3.ZERO, 0.2)
	S.chain(body._torso, [Vector3(0.06,0.17,-0.142), Vector3(0.12,0.12,-0.142), Vector3(0.16,0.15,-0.142)], 0.008, 0.008, "#c9a45a")
	S.box(body._torso, Vector3(0.045, 0.045, 0.02), Vector3(0.17, 0.13, -0.145), "#c9a45a", Vector3.ZERO, 0.3)
	S.skirt(body, "#2e3f32", 0.44, 0.04, "#1f2a22")
	S.braids(body._head, "#c9c3c6", "#6b4a34")
	S.horns(body._head, "goat", "#e2d6bf", "#b9a888")
	S.pointy_ears(body._head, Color("#b98460"))
	S.round_glasses(body._head, "#c9a45a", Color(0.75,0.82,0.85,0.5))
	S.tail(body._hips, "#b98460", "#6b4a34")
	S.lashes(body._head, "#6b6265")
	S.earrings(body._head, "#c9a45a", 0.03)
