extends RefCounted
## Margot – reife, elegante Tresor-Expertin. Aufträge mit Tresor-Bonus.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "margot"
const NAME := "Margot"
const TITLE := "Tresor-Expertin"
const ROLE := "dealer"
const SPECIALTY := "safe"
const DARLING := false
const JACKET := Color("#8f1426")
const APPEARANCE := {"skin":2,"hair":0,"eyes":3,"pants":1,"shoes":0,"face":1,"cut":2,"build":0,"style":1}
const SCALE := Vector3(0.96,1.02,0.96)
## Lieblingstätigkeiten und wie oft sie ihren Platz verlässt (0..1).
const LIKES := ["read","drink","look"]
const WANDER := 0.4
const IDLE := "watch"
const LINES := {
	"greet":["Tresore sind wie Männer. Man muss ihnen zuhören, dann öffnen sie sich.","Setz dich, Schätzchen. Wir reden über Zahlenschlösser.","Ich zahle extra für Tresore. Und für gute Manieren."],
	"greet_with_darling":["Rosalies Darling. Das Mädchen ist ganz närrisch deinetwegen. Gefällt mir. Enttäusch sie nicht."],
	"small_talk":["Die Uhr geht seit dreihundert Jahren falsch. Ich nicht.","Ronja war früher so klein wie Mila. Glaub mir das ruhig.","Eine Dame trägt immer Rot. Und eine Uhr."],
	"accept":["Gut. Und vergiss den Tresor nicht, dafür zahle ich extra."],
	"done":["Ordentlich. Mit Tresor-Bonus, wie versprochen."],
	"busy":["Eins nach dem anderen, Schätzchen."],
}


static func dress(body: Node3D) -> void:
	S.recolor(body, Color("#392a24"), Color("#2a1712"))
	S.recolor(body, Color("#35333e"), Color("#141016"))
	S.recolor(body, Color("#d2c8a9"), Color("#141016"))
	var red := "#8f1426"
	S.female_body(body, red, "#141016", 1.15, 1.02)
	S.box(body._torso, Vector3(0.11, 0.06, 0.012), Vector3(0, 0.39, -0.120), "#e9dccf")
	S.box(body._torso, Vector3(0.29, 0.05, 0.21), Vector3(0, 0.17, 0), "#141016")
	for i in 3:
		S.box(body._torso, Vector3(0.018, 0.018, 0.01), Vector3(0, 0.25+i*0.04, -0.118), "#d8b25a", Vector3.ZERO, 0.3)
	S.chain(body._torso, [Vector3(0.03,0.17,-0.108), Vector3(0.09,0.12,-0.11), Vector3(0.13,0.15,-0.11)], 0.008, 0.008, "#d8b25a")
	S.box(body._torso, Vector3(0.045, 0.045, 0.02), Vector3(0.14, 0.13, -0.115), "#d8b25a", Vector3.ZERO, 0.3)
	S.skirt(body, "#141016", 0.46, 0.03, "#8f1426")
	S.stockings(body, "#231a22")
	S.bun(body._head, "#2a1712", Vector3(0, 0.33, 0.09))
	for side in [-1.0, 1.0]:
		S.box(body._head, Vector3(0.035, 0.15, 0.05), Vector3(side*0.124, 0.18, -0.06), "#2a1712")
	S.box(body._head, Vector3(0.20, 0.04, 0.03), Vector3(0.02, 0.255, -0.113), "#2a1712", Vector3(0,0,-0.1))
	S.horns(body._head, "goat", "#e8dcc6", "#b9a888")
	S.pointy_ears(body._head, Color("#b98460"))
	S.friendly_face(body._head, "#5a2a1c", "#1a0e12", "#6e1020", false, "serious")
	S.round_glasses(body._head, "#d8b25a", Color(0.75,0.82,0.85,0.45))
	S.earrings(body._head, "#d8b25a", 0.04)
	S.tail(body._hips, "#b98460", "#8f1426")
