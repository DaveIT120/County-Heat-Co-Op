extends RefCounted
## Figurenpaket der Underground Bar.
## Jede Figur ist eine eigene Datei in bar_cast/characters/. Fehlt eine Datei, wird sie
## einfach übersprungen. Wird der ganze Ordner bar_cast/ gelöscht, läuft die Bar ohne Figuren weiter.

const CHARACTERS := [
	"res://bar_cast/characters/vesper.gd",
	"res://bar_cast/characters/valerie.gd",
	"res://bar_cast/characters/mila.gd",
	"res://bar_cast/characters/ronja.gd",
	"res://bar_cast/characters/rosalie.gd",
	"res://bar_cast/characters/margot.gd",
]
## Täglich wechselnde Händler, die gleichzeitig in der Bar sind.
const DEALERS_PER_DAY := 3
## Name, bei dem die Figur mit DARLING = true (Rosalie) den Spieler als „Darling“ behandelt (Groß-/Kleinschreibung egal).
const DARLING_NAME := "dowompi"
## Plätze in Raum-Koordinaten der Bar: [Raum, Position, Blickrichtung (Yaw), sitzend, Hüfthöhe, Ausstiegsweg].
## Der Ausstiegsweg führt vom Platz frei zum Raum (beim Aufstehen geht die Figur zum ersten Punkt).
const OWNER_SPOT := ["A Bar-Hauptraum", Vector3(0,0,-3.62), PI, false, 0.84, []]
const DEALER_SPOTS := [
	["E Lounge", Vector3(-2.28,0,0.30), -PI*0.5, true, 0.70, [Vector3(-1.70,0,0.30), Vector3(-1.70,0,-0.62)]],
	["A Bar-Hauptraum", Vector3(-3.0,0,-1.6), PI, true, 0.94, [Vector3(-3.0,0,-1.05)]],
	["A Bar-Hauptraum", Vector3(4.55,0,1.25), PI*0.5, false, 0.84, []],
]
## Orte, die die Figuren in ihrem Raum besuchen. hub ist der freie Mittelpunkt des Raums,
## via sind Zwischenpunkte vom hub zum Ort (damit niemand durch Hocker oder Tische läuft).
## act ist die bevorzugte Tätigkeit dort: drink, phone, smoke, read, stretch, chat, look.
const POINTS := {
	"A Bar-Hauptraum": {"hub": Vector3(0,0,0.7), "points": [
		{"name":"Theke links", "at": Vector3(-2.4,0,-2.15), "yaw": 0.0, "act": "drink", "via": [Vector3(-2.4,0,-0.5)]},
		{"name":"Theke rechts", "at": Vector3(2.4,0,-2.15), "yaw": 0.0, "act": "drink", "via": [Vector3(2.4,0,-0.5)]},
		{"name":"Grammophon", "at": Vector3(-4.0,0,-2.95), "yaw": 0.25, "act": "look", "via": [Vector3(-4.0,0,-0.3)]},
		{"name":"Bilder links", "at": Vector3(-5.0,0,0.3), "yaw": PI*0.5, "act": "look", "via": []},
		{"name":"Bilder rechts", "at": Vector3(5.0,0,-0.4), "yaw": -PI*0.5, "act": "look", "via": [Vector3(3.6,0,-0.4)]},
		{"name":"Kreidetafeln", "at": Vector3(-1.0,0,3.4), "yaw": PI, "act": "read", "via": []},
		{"name":"Raummitte", "at": Vector3(1.2,0,2.4), "yaw": PI*0.8, "act": "phone", "via": []},
	]},
	"E Lounge": {"hub": Vector3(-0.4,0,-0.62), "points": [
		{"name":"Spinde", "at": Vector3(-1.05,0,-0.95), "yaw": 0.0, "act": "phone", "via": []},
		{"name":"Lampe", "at": Vector3(1.6,0,1.3), "yaw": PI*0.75, "act": "stretch", "via": [Vector3(1.0,0,0.4)]},
		{"name":"Tür", "at": Vector3(2.1,0,-0.9), "yaw": -PI*0.5, "act": "chat", "via": []},
	]},
	"Hinter der Theke": {"hub": Vector3(0,0,-3.62), "points": [
		{"name":"Vitrine links", "at": Vector3(-2.55,0,-3.62), "yaw": 0.0, "act": "look", "via": []},
		{"name":"Vitrine rechts", "at": Vector3(2.55,0,-3.62), "yaw": 0.0, "act": "look", "via": []},
		{"name":"Gläser", "at": Vector3(1.2,0,-3.62), "yaw": PI, "act": "drink", "via": []},
		{"name":"Kasse", "at": Vector3(-1.5,0,-3.62), "yaw": PI, "act": "read", "via": []},
	]},
}
## Wie oft eine Figur pro Zyklus ihren Platz verlässt (0..1), falls die Figurdatei nichts angibt.
const WANDER := 0.55
## Länge eines Tagesablauf-Zyklus in Sekunden.
const CYCLE := 42.0
## Gehgeschwindigkeit in m/s.
const WALK_SPEED := 1.1


static func load_all() -> Array:
	var result := []
	for path in CHARACTERS:
		if ResourceLoader.exists(path):
			result.append(load(path))
	return result
