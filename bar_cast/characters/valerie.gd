extends RefCounted
## Valerie – elegante Villen-Spezialistin im roten Blazer, mit Zigarettenspitze.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "valerie"
const NAME := "Valerie"
const TITLE := "Villen-Spezialistin"
const ROLE := "dealer"
const SPECIALTY := "villa"
const DARLING := false
const JACKET := Color("#b3192f")
const APPEARANCE := {"skin":1,"hair":1,"eyes":0,"pants":1,"shoes":0,"face":1,"cut":2,"build":0,"style":2}
const SCALE := Vector3(0.95,1.03,0.95)
## Lieblingstätigkeiten und wie oft sie ihren Platz verlässt (0..1).
const LIKES := ["smoke","drink","look"]
const WANDER := 0.5
const IDLE := "smoke"
const LINES := {
	"greet":["Villen, Liebes. Dicke Teppiche, dünne Alarmanlagen.","Du willst Geld? Dann hör auf, in Wohnzimmern einzubrechen.","Rauch stört dich hoffentlich nicht. Mich stört nur schlechter Geschmack."],
	"greet_with_darling":["Rosalies Darling, wie charmant. Sie hat dich mir schon dreimal beschrieben. Heute allein."],
	"small_talk":["Ich trage nie dasselbe Rot zweimal in dieselbe Villa.","Der Trick ist, so auszusehen, als würde einem das Haus schon gehören.","Margot sagt, Rauchen sei ungesund. Für Dämonen. Ich frage mich, woher sie das weiß."],
	"accept":["Gute Wahl. Bring mir etwas mit Glanz."],
	"done":["Hübsch. Hier ist dein Anteil, ohne Rauchgeruch."],
	"busy":["Du hast doch schon einen Auftrag. Erst fertig machen, dann flirten."],
}


static func dress(body: Node3D) -> void:
	S.recolor(body, Color("#242124"), Color("#141016"))
	S.recolor(body, Color("#35333e"), Color("#141016"))
	S.recolor(body, Color("#d2c8a9"), Color("#b3192f"))
	S.recolor(body, Color("#272727"), Color("#b3192f"))
	var red := "#b3192f"
	S.female_body(body, red, "#141016", 1.05, 0.97)
	S.box(body._torso, Vector3(0.10, 0.13, 0.012), Vector3(0, 0.35, -0.120), "#f4ece6", Vector3(0,0,0))
	for side in [-1.0, 1.0]:
		S.box(body._torso, Vector3(0.035, 0.16, 0.014), Vector3(side*0.06, 0.33, -0.122), "#7d1020", Vector3(0,0,side*0.35))
	S.box(body._torso, Vector3(0.29, 0.035, 0.21), Vector3(0, 0.16, 0), "#141016")
	S.box(body._torso, Vector3(0.03, 0.03, 0.01), Vector3(0, 0.16, -0.107), "#d8b25a", Vector3.ZERO, 0.4)
	S.skirt(body, "#141016", 0.34, 0.0)
	S.stockings(body, "#231a22")
	S.long_hair(body._head, "#141016", 0.46)
	S.box(body._head, Vector3(0.10, 0.06, 0.035), Vector3(0.06, 0.245, -0.114), "#141016", Vector3(0,0,-0.35))
	S.horns(body._head, "curled", "#151217", "#a3162c")
	S.pointy_ears(body._head, Color("#f3c7a6"))
	S.friendly_face(body._head, "#8a1e2e", "#141016", "#b3192f", false, "smirk")
	S.earrings(body._head, "#d8b25a", 0.05)
	S.tail(body._hips, "#141016", "#b3192f")
