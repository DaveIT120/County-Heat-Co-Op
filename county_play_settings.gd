extends RefCounted
## Spielweise im Einstellungsmenü, gespeichert in user://county_play.cfg.

const Voices := preload("res://voice_bank.gd")
const FILE := "user://county_play.cfg"
const STEALTH := ["Waffe ersetzt das Würgen","Beides zur Wahl (Mausrad)"]
## Lautlos töten mit Nahkampfwaffe in der Hand: nur die Art der Waffe, oder zusätzlich mit bloßen Händen.
static var both_stealth := false
## Mit leeren Händen: Die Nahkampfwaffe aus Platz 4 wird für die Hinrichtung gezogen, statt die Fäuste zu nehmen.
static var tool_finishes := true
## Der Blick federt beim Gehen und Rennen leicht mit.
static var head_bob := true
## Rausch in den Kanälen (canal_trip.gd): 1 voll, 0.4 schwach, 0 aus.
static var trip := 1.0
const TRIP := [["Voll",1.0],["Schwach",0.4],["Aus",0.0]]
## Beim Ziehen einer Waffe läuft gleich die Ansehen-Animation (player_gear.gd _flourish).
static var show_draw := false
const FINISH := ["Nahkampfwaffe ersetzt die Fäuste","Mit den Fäusten"]


static func setup(fields: VBoxContainer) -> void:
	var saved := ConfigFile.new()
	saved.load(FILE)
	both_stealth = bool(saved.get_value("play","both_stealth",false))
	var title := Label.new()
	title.text = "Lautlos töten mit Nahkampfwaffe"
	fields.add_child(title)
	fields.move_child(title,3)
	var choice := OptionButton.new()
	for text in STEALTH:
		choice.add_item(text)
	choice.select(int(both_stealth))
	choice.custom_minimum_size = Vector2(220,0)
	fields.add_child(choice)
	fields.move_child(choice,4)
	Voices.chatter = bool(saved.get_value("play","chatter",true))
	var talk := CheckButton.new()
	talk.text = "Gerede der Leute auf der Straße"
	talk.button_pressed = Voices.chatter
	fields.add_child(talk)
	fields.move_child(talk,5)
	talk.toggled.connect(func(on: bool) -> void:
		Voices.chatter = on
		saved.set_value("play","chatter",on)
		saved.save(FILE))
	trip = float(saved.get_value("play","trip",1.0))
	var haze_title := Label.new()
	haze_title.text = "Rausch in den Kanälen (Bild wabert)"
	fields.add_child(haze_title)
	fields.move_child(haze_title,6)
	var haze := OptionButton.new()
	for row in TRIP:
		haze.add_item(row[0])
		if is_equal_approx(row[1],trip):
			haze.select(haze.item_count-1)
	haze.custom_minimum_size = Vector2(220,0)
	fields.add_child(haze)
	fields.move_child(haze,7)
	haze.item_selected.connect(func(index: int) -> void:
		trip = TRIP[index][1]
		saved.set_value("play","trip",trip)
		saved.save(FILE))
	head_bob = bool(saved.get_value("play","head_bob",true))
	var bob := CheckButton.new()
	bob.text = "Kopf wippt beim Laufen"
	bob.button_pressed = head_bob
	fields.add_child(bob)
	fields.move_child(bob,6)
	bob.toggled.connect(func(on: bool) -> void:
		head_bob = on
		saved.set_value("play","head_bob",on)
		saved.save(FILE))
	show_draw = bool(saved.get_value("play","show_draw",false))
	var show := CheckButton.new()
	show.text = "Waffe beim Ziehen ansehen"
	show.tooltip_text = "Spielt die Ansehen-Animation bei jedem Ziehen. Schießen, Zielen und Nachladen brechen sie sofort ab, Laufen nicht."
	show.button_pressed = show_draw
	fields.add_child(show)
	fields.move_child(show,7)
	show.toggled.connect(func(on: bool) -> void:
		show_draw = on
		saved.set_value("play","show_draw",on)
		saved.save(FILE))
	tool_finishes = bool(saved.get_value("play","tool_finishes",true))
	var heading := Label.new()
	heading.text = "Hinrichten mit leeren Händen"
	fields.add_child(heading)
	fields.move_child(heading,5)
	var finish := OptionButton.new()
	for text in FINISH:
		finish.add_item(text)
	finish.select(int(not tool_finishes))
	finish.custom_minimum_size = Vector2(220,0)
	fields.add_child(finish)
	fields.move_child(finish,6)
	finish.item_selected.connect(func(index: int) -> void:
		tool_finishes = index==0
		saved.set_value("play","tool_finishes",tool_finishes)
		saved.save(FILE))
	choice.item_selected.connect(func(index: int) -> void:
		both_stealth = index==1
		saved.set_value("play","both_stealth",both_stealth)
		saved.save(FILE))
