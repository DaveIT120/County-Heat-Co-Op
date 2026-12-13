extends RefCounted
## Cinder – elegante Villen-Spezialistin mit Zigarettenspitze.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "cinder"
const NAME := "Cinder"
const TITLE := "Villen-Spezialistin"
const ROLE := "dealer"
const SPECIALTY := "villa"
const JACKET := Color("#4a4850")
const APPEARANCE := {"skin":1,"hair":3,"eyes":2,"pants":1,"shoes":0,"face":1,"cut":2,"build":1,"style":2}
const SCALE := Vector3(0.96,1.0,0.96)
const IDLE := "smoke"
const LINES := {
	"greet":["Villen, Liebes. Dicke Teppiche, dünne Alarmanlagen.","Du willst Geld? Dann hör auf, in Wohnzimmern einzubrechen, und fang mit Villen an.","Rauch stört dich hoffentlich nicht. Mich stört nur Armut."],
	"greet_darling":["Vespers kleiner Liebling. Keine Sorge, ich verrate ihm nicht, wie oft du zu mir kommst.","Darling persönlich. Für dich suche ich die Villen mit den schönsten Tresoren aus."],
	"greet_with_darling":["Du kommst mit Vespers Liebling? Dann halt dich gerade, er sieht alles."],
	"small_talk":["Ich trage nie dasselbe Kostüm zweimal in dieselbe Villa.","Der Trick ist, so auszusehen, als würde einem das Haus schon gehören."],
	"accept":["Gute Wahl. Bring mir etwas mit Glanz."],
	"done":["Hübsch. Hier ist dein Anteil, ohne Rauchgeruch."],
	"busy":["Du hast doch schon einen Auftrag. Erst fertig machen, dann flirten."],
}


static func dress(body: Node3D) -> void:
	S.recolor(body, Color("#784335"), Color("#b5532b"))
	S.recolor(body, Color("#35333e"), Color("#18161c"))
	S.recolor(body, Color("#d2c8a9"), Color("#18161c"))
	var suit := "#4a4850"
	S.box(body._torso, Vector3(0.18, 0.08, 0.012), Vector3(0, 0.39, -0.134), "#f0e8e2")
	S.box(body._torso, Vector3(0.40, 0.05, 0.27), Vector3(0, 0.09, 0), "#1c1b20")
	S.box(body._torso, Vector3(0.03, 0.03, 0.01), Vector3(0, 0.09, -0.137), "#c9a45a", Vector3.ZERO, 0.3)
	S.skirt(body, "#1c1b20", 0.30, 0.02)
	S.stockings(body, "#2a2530")
	S.long_hair(body._head, "#b5532b", 0.44)
	S.box(body._head, Vector3(0.09, 0.30, 0.10), Vector3(0.12, 0.08, -0.04), "#b5532b")
	S.horns(body._head, "curled", "#151217", "#3a2e33")
	S.pointy_ears(body._head, Color("#f3c7a6"))
	S.lashes(body._head, "#1a1418")
	S.earrings(body._head, "#c9a45a", 0.05)
	S.tail(body._hips, suit, "#1c1b20")
