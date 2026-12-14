extends RefCounted
## Rosalie – kleine, quirlige Imp-Schlüsselmeisterin mit Riesenmütze (früheres Pip-Design). Spieler mit dem Namen Dowompi
## (Groß-/Kleinschreibung egal) sind ihr „Darling“.
const S := preload("res://bar_cast/cast_style.gd")
const ID := "rosalie"
const NAME := "Rosalie"
const TITLE := "Schlüsselmeisterin"
const ROLE := "dealer"
const SPECIALTY := "cheap"
const DARLING := true
const JACKET := Color("#18141c")
const APPEARANCE := {"skin":1,"hair":3,"eyes":2,"pants":1,"shoes":0,"face":1,"cut":2,"build":0,"style":1}
const SCALE := Vector3(0.90,0.92,0.90)
## Lieblingstätigkeiten und wie oft sie ihren Platz verlässt (0..1).
const LIKES := ["phone","read","chat"]
const WANDER := 0.65
const IDLE := "sway"
const LINES := {
	"greet":["Hallo! Ich hab Jobs, kleine Jobs, und für jeden gibt's einen Dietrich dazu!","Psst. Willst du einen Schlüssel? Ich hab ganz viele. Keiner davon gehört mir.","Oh, Besuch! Setz dich, aber nicht auf meinen Platz."],
	"greet_darling":["DARLING! Endlich! Ich hab den ganzen Tag zur Tür gesehen!","Da bist du ja, Darling. Komm her, ich hab dir deinen Lieblingsplatz freigehalten.","Darling, Darling! Ich hab dir einen extra schönen Dietrich rausgesucht. Mit Schleife!"],
	"greet_with_darling":["Du bist mit meinem Darling unterwegs? Gut. Pass auf ihn auf. Sonst bin ich traurig. Und dann wird Ronja wütend.","Hallo, du. Du darfst bleiben, weil du Darlings Freund bist. Aber nicht zu nah, ja?"],
	"small_talk":["Die Schleife im Haar ist neu. Gefällt sie dir? Sag ja.","Ich sammle Schlüssel. Und Geschichten zu den Schlüsseln.","Mila sagt, ich rede zu viel. Mila redet zu schnell."],
	"darling_talk":["Mir geht's gut, jetzt wo du da bist! Vorhin war es irgendwie grau hier.","Ehrlich? Ich habe dreimal meine Haare neu gebunden, falls du kommst.","Gut! Und wenn dich da oben jemand ärgert, sag es mir. Ich kenne Leute. Große Leute."],
	"darling_gift":["Für dich, Darling. Nicht ausgeben für Unsinn! …Oder doch, für schönen Unsinn.","Hier, ein kleines Geschenk. Sag Vesper nichts davon."],
	"darling_gift_done":["Heute hast du schon was bekommen, Darling. Morgen wieder, versprochen!"],
	"accept":["Juhu! Hier, ein Dietrich! Nicht verlieren!"],
	"accept_darling":["Für dich, Darling, der schönste Dietrich! Komm heil zurück, ja?"],
	"done":["Du hast's geschafft! Hier, Geld! Glänzendes Geld!"],
	"busy":["Du hast schon einen Job! Ganz viele Jobs auf einmal geht nicht, hab ich probiert."],
}


static func dress(body: Node3D) -> void:
	var lilac := Color("#d6c0e2")
	S.recolor(body, Color("#f3c7a6"), lilac)
	S.recolor(body, Color("#f3c7a6").darkened(0.13), lilac.darkened(0.12))
	S.recolor(body, Color("#784335"), Color("#f08cc0"))
	S.recolor(body, Color("#35333e"), Color("#18141c"))
	S.recolor(body, Color("#d2c8a9"), Color("#efe3cf"))
	S.recolor(body, Color("#272727"), Color("#c42037"))
	var red := "#c42037"
	var cream := "#efe3cf"
	S.female_body(body, "#18141c", "#18141c", 1.0, 0.96)
	S.box(body._torso, Vector3(0.12, 0.26, 0.012), Vector3(0, 0.25, -0.104), cream)
	S.box(body._torso, Vector3(0.36, 0.05, 0.23), Vector3(0, 0.07, 0.0), red)
	for side in [-1.0, 1.0]:
		S.box(body._torso, Vector3(0.014, 0.28, 0.01), Vector3(side*0.068, 0.24, -0.11), "#d8b25a")
	for arm in body._arms:
		S.box(arm, Vector3(0.15, 0.08, 0.16), Vector3(0, -0.02, 0), red)
	for forearm in body._forearms:
		S.box(forearm, Vector3(0.118, 0.04, 0.128), Vector3(0, -0.18, 0), red)
	S.skirt(body, red, 0.16, 0.05, "#18141c")
	for shin in body._shins:
		for i in 5:
			S.box(shin, Vector3(0.11, 0.03, 0.14), Vector3(0, 0.0-i*0.055, 0), cream if i%2==0 else red)
	for thigh in body._thighs:
		S.box(thigh, Vector3(0.12, 0.04, 0.15), Vector3(0, -0.30, 0), red)
	var bag := S.box(body._hips, Vector3(0.16, 0.13, 0.07), Vector3(0.21, -0.04, -0.04), "#6b4630", Vector3(0,0,0.08))
	bag.name = "Schlüsseltasche"
	S.segment(body._torso, Vector3(-0.15,0.40,-0.12), Vector3(0.18,0.02,-0.12), 0.018, "#6b4630")
	for i in 4:
		S.box(body._hips, Vector3(0.018, 0.05, 0.008), Vector3(0.16+i*0.032, -0.13, -0.08), "#d8b25a", Vector3(0,0,0.3*i), 0.3)
	S.long_hair(body._head, "#f08cc0", 0.50, false)
	S.box(body._head, Vector3(0.24, 0.05, 0.03), Vector3(0.0, 0.24, -0.113), "#f08cc0", Vector3(0,0,0.06))
	S.cap(body._head, red, "#18141c", cream)
	S.horns(body._head, "side", "#3a2c46", "#c42037")
	S.pointy_ears(body._head, lilac)
	S.friendly_face(body._head, ["#121014", "#d0303f"], "#2a0e14", "#d64a62")
	S.tail(body._hips, lilac, "#3a2c46", red)
