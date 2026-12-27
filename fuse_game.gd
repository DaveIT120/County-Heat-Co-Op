extends "res://heist_central/minigames/breaker_game.gd"
## Sicherungskasten am Haus: gleiche Technik wie im Uhrwerk (Reihenfolge merken, Schalter umlegen), aber ohne Vesper.

func _init() -> void:
	super()
	title = "Sicherungskasten kurzschließen"
	plate = "HAUSANSCHLUSS · 230 V · NICHT ANFASSEN"


func say(line: String) -> void:
	radio.text = "Merk dir, welche Lampen blinken, und leg die Schalter in dieser Reihenfolge um." if line.begins_with("Vesper") else line
