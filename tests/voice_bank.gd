extends SceneTree
## KI-Stimmen: jede Figur hat Aufnahmen, Vorlagenzeilen werden zusammengesetzt, Stimmen unterscheiden sich.
const Voice := preload("res://voice_bank.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1


func _initialize() -> void:
	var cast := preload("res://bar_cast/cast_pack.gd").load_all()
	for character in cast:
		var missing := 0
		var total := 0
		for options in character.LINES.values():
			for line in options:
				if "%s" in line:
					continue
				total += 1
				if Voice.clips(character.NAME,line).is_empty():
					missing += 1
		check(missing==0,"%s: alle %d Zeilen vertont" % [character.NAME,total])
	var news := Voice.clips("Vesper","Heute sitzen Margot, Valerie und Mila in meiner Bar. Sprich sie an, wenn du Arbeit suchst.")
	check(news.size()==6,"Vorlagenzeile mit Namen wird zusammengesetzt (%d Teile)" % news.size())
	check(not Voice.clips("Kranich","Neunzehn Minuten zu spät. Ich habe es notiert.").is_empty(),"Kranich spricht")
	check(not Voice.clips("Pförtner","Lieferung um diese Zeit?").is_empty(),"Pförtner spricht")
	var first: PackedStringArray = Voice.clips("Vesper","Verdammte Deckenhöhe.")
	check(not first.is_empty() and load(Voice.ROOT+first[0]) is AudioStream,"Aufnahme lädt als AudioStream")
	print("FINISH %d" % failures)
	quit(failures)
