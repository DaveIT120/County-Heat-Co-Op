extends VBoxContainer
## Die Enzyklopädie im Inventar. Gefundenes lässt sich anklicken und groß ansehen.

signal inspect_wanted(entries: Array[Dictionary], index: int)

const Book := preload("res://encyclopedia.gd")
const Card := preload("res://item_card.gd")
const Catalog := preload("res://weapon_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
## Der Rahmen zeigt die Seltenheit, das Feld darunter den Stand.
const FILLS := {Book.State.LOCKED:Color("#343c40"),Book.State.BUYABLE:Color("#2fae57"),Book.State.MISSING:Color("#eef1ee"),Book.State.FOUND:Color.TRANSPARENT}
const MEANING := [[Color("#343c40"),"Gesperrt"],[Color("#2fae57"),"Kaufbar"],[Color("#eef1ee"),"Noch zu finden"]]
const Beasts := preload("res://bestiary.gd")
const ENEMIES := "Gegner"
const CIVILIANS := "Zivilisten"
const SCPS := "SCPs"
const TEAMS := "Einheiten"
static var tab := "Sammlerstücke"
var gear: Node
var market: Node
var _grid: HFlowContainer
var _count: Label


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
	# Wer den Zylinder schon vor der Enzyklopädie bekommen hat, hat ihn natürlich auch hier.
	var heist: Node = gear.site.get_parent().heist
	if is_instance_valid(heist) and heist._save_data().get("vespers_hat",false):
		Book.find(&"vespers_hat")
	var tabs := HFlowContainer.new()
	add_child(tabs)
	var group := ButtonGroup.new()
	for title: String in Book.TABS+[ENEMIES,CIVILIANS,SCPS,TEAMS]:
		var button := Button.new()
		var share := Beasts.progress() if title==ENEMIES else Beasts.civil_progress() if title==CIVILIANS else Beasts.scp_progress() if title==SCPS else Beasts.team_progress() if title==TEAMS else Book.progress(title)
		button.text = "%s %d/%d" % ["???" if title in [SCPS,TEAMS] and not Beasts.site_known() else title,share.x,share.y]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = title==tab
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size",13)
		button.pressed.connect(func():
			tab = title
			_fill())
		tabs.add_child(button)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size",13)
	_count.add_theme_color_override("font_color",Color("#a9b6b9"))
	add_child(_count)
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation",12)
	add_child(legend)
	for row in MEANING:
		_key(legend,row[0],false,row[1])
	for level in Catalog.RARITY_NAMES.size():
		_key(legend,Catalog.rarity_color(level+1),true,Catalog.RARITY_NAMES[level])
	_grid = HFlowContainer.new()
	_grid.add_theme_constant_override("h_separation",7)
	_grid.add_theme_constant_override("v_separation",7)
	add_child(_grid)
	_fill()


## Kleines Kästchen mit Text: gefüllt = Stand, nur Rahmen = Seltenheit.
func _key(parent: Node, tint: Color, hollow: bool, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	parent.add_child(row)
	var chip := Panel.new()
	chip.custom_minimum_size = Vector2(12,12)
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	var look := StyleBoxFlat.new()
	look.bg_color = Color.TRANSPARENT if hollow else tint
	look.border_color = tint
	look.set_border_width_all(2)
	chip.add_theme_stylebox_override("panel",look)
	row.add_child(chip)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",11)
	label.add_theme_color_override("font_color",Color("#a9b6b9"))
	row.add_child(label)


static func title_of(id: StringName) -> String:
	return str(VehicleParts.PARTS[id][VehicleParts.NAME]) if VehicleParts.PARTS.has(id) else str(Catalog.item(id).name)


func _fill() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	if tab==ENEMIES:
		_fill_enemies()
		return
	if tab==CIVILIANS:
		_fill_civilians()
		return
	if tab==SCPS:
		_fill_scps()
		return
	if tab==TEAMS:
		_fill_teams()
		return
	var share := Book.progress(tab)
	_count.text = "%d von %d gefunden   ·   Gefundenes anklicken zum Ansehen" % [share.x,share.y]
	for id in Book.entries(tab):
		var info := Book.status(id,market,multiplayer.get_unique_id())
		var level := Book.rarity(id)
		var known: bool = info.state==Book.State.FOUND
		var card := Card.new()
		card.build(id,title_of(id) if known else "???",info.note if not info.note.is_empty() else Catalog.RARITY_NAMES[level-1],Catalog.rarity_color(level),not known,"",FILLS[int(info.state)])
		if known:
			card.pressed.connect(_open.bind(id))
		card.set_meta("state",info.state)
		_grid.add_child(card)


## Besiegte Gegner mit Bild, alle anderen als schwarzer Umriss mit einem Hinweis, wo es sie gibt.
func _fill_enemies() -> void:
	var share := Beasts.progress()
	_count.text = "%d von %d Gegnern besiegt   ·   Besiegte anklicken: ansehen, Werte und mögliche Beute" % [share.x,share.y]
	var people := Beasts.people()
	for id: StringName in people:
		var who: Dictionary = people[id]
		var wins := Beasts.count(id)
		var loot := Beasts.loot(id)
		var card := Card.new()
		card.build(Beasts.picture_id(id),who.name if wins>0 else "???","%d × besiegt" % wins if wins>0 else str(who.where),Catalog.rarity_color(int(who.rarity)),wins==0,
			"Beute %d / %d" % [loot.filter(func(row): return Beasts.had(row[0])).size(),loot.size()] if wins>0 else "",Color.TRANSPARENT if wins>0 else FILLS[Book.State.MISSING])
		if wins>0:
			card.pressed.connect(_open_enemy.bind(id))
		card.set_meta("enemy",id)
		_grid.add_child(card)


## Zivilisten stehen da, sobald man sie zum ersten Mal gesehen hat.
func _fill_civilians() -> void:
	var share := Beasts.civil_progress()
	_count.text = "%d von %d Zivilisten begegnet   ·   Bekannte anklicken zum Ansehen" % [share.x,share.y]
	for id: StringName in Beasts.CIVILIANS:
		var who: Dictionary = Beasts.CIVILIANS[id]
		var known := Beasts.seen(id)
		var card := Card.new()
		card.build(Beasts.picture_id(id),who.name if known else "???","Begegnet" if known else str(who.where),Catalog.rarity_color(int(who.rarity)),not known,"",Color.TRANSPARENT if known else FILLS[Book.State.MISSING])
		if known:
			card.pressed.connect(_open_civilian.bind(id))
		card.set_meta("civilian",id)
		_grid.add_child(card)


## Bis zum ersten Besuch der Anlage verrät die Seite gar nichts, danach füllt sie sich mit jeder Begegnung.
func _fill_scps() -> void:
	var share := Beasts.scp_progress()
	var open := Beasts.site_known()
	_count.text = "%d von %d SCPs begegnet   ·   Bekannte anklicken: Akte lesen" % [share.x,share.y] if open else "???   ·   Diese Seite ist geschwärzt. Irgendwo in County Heat gibt es einen Ort, der sie füllt."
	for id: StringName in Beasts.ANOMALIES:
		var who: Dictionary = Beasts.ANOMALIES[id]
		var known := open and Beasts.seen(id)
		var card := Card.new()
		card.build(Beasts.picture_id(id),who.name if known else "???","Klasse "+str(who["class"]) if known else str(who.where) if open else "GESCHWÄRZT",Catalog.rarity_color(int(who.rarity)) if open else Color("#343c40"),not known,"",Color.TRANSPARENT if known else FILLS[Book.State.MISSING if open else Book.State.LOCKED])
		if not open:
			card.hide_picture()
		if known:
			card.pressed.connect(_open_scp.bind(id))
		card.set_meta("scp",id)
		_grid.add_child(card)


## Wer in der Anlage arbeitet, eingreift oder einbricht. Das Abzeichen verrät eine Einheit schon, bevor man sie getroffen hat.
func _fill_teams() -> void:
	var share := Beasts.team_progress()
	var open := Beasts.site_known()
	_count.text = "%d von %d Einheiten und Gruppen gesehen   ·   Bekannte anklicken zum Ansehen" % [share.x,share.y] if open else "???   ·   Diese Seite ist geschwärzt. Irgendwo in County Heat gibt es einen Ort, der sie füllt."
	var teams := Beasts.teams()
	for id: StringName in teams:
		var who: Dictionary = teams[id]
		var known := open and Beasts.seen(id)
		var card := Card.new()
		card.build(Beasts.picture_id(id),who.name if known else "???",Beasts.GROUPS[int(who.group)] if open else "GESCHWÄRZT",Catalog.rarity_color(int(who.rarity)) if open else Color("#343c40"),not known,"",Color.TRANSPARENT if known else FILLS[Book.State.MISSING if open else Book.State.LOCKED])
		if not open:
			card.hide_picture()
		elif int(who.emblem)>=0:
			card.badge(load("res://facility/kits.gd").emblem(int(who.emblem)),known)
		if known:
			card.pressed.connect(_open_team.bind(id))
		card.set_meta("team",id)
		_grid.add_child(card)


func _open_team(id: StringName) -> void:
	var list: Array[Dictionary] = []
	var at := 0
	for other: StringName in Beasts.teams():
		if Beasts.seen(other):
			if other==id:
				at = list.size()
			list.append({"item":Beasts.picture_id(other),"quantity":0,"slot":-1,"book":true})
	inspect_wanted.emit(list,at)


func _open_scp(id: StringName) -> void:
	var list: Array[Dictionary] = []
	var at := 0
	for other: StringName in Beasts.ANOMALIES:
		if Beasts.seen(other):
			if other==id:
				at = list.size()
			list.append({"item":Beasts.picture_id(other),"quantity":0,"slot":-1,"book":true})
	inspect_wanted.emit(list,at)


func _open_civilian(id: StringName) -> void:
	var list: Array[Dictionary] = []
	var at := 0
	for other: StringName in Beasts.CIVILIANS:
		if Beasts.seen(other):
			if other==id:
				at = list.size()
			list.append({"item":Beasts.picture_id(other),"quantity":0,"slot":-1,"book":true})
	inspect_wanted.emit(list,at)


func _open_enemy(id: StringName) -> void:
	var list: Array[Dictionary] = []
	var at := 0
	for other: StringName in Beasts.people():
		if Beasts.count(other)>0:
			if other==id:
				at = list.size()
			list.append({"item":Beasts.picture_id(other),"quantity":0,"slot":-1,"book":true})
	inspect_wanted.emit(list,at)


func _open(id: StringName) -> void:
	var list: Array[Dictionary] = []
	var at := 0
	for other in Book.entries(tab):
		if Book.known(other):
			if other==id:
				at = list.size()
			var entry := {"item":other,"quantity":gear.inventory.count(other),"slot":-1,"book":true}
			if VehicleParts.PARTS.has(other):
				var have := Book.levels(other)
				entry.item = VehicleParts.id_for(other,have[-1])
				entry["levels"] = have
				entry["quantity"] = 0
				for level in range(1,6):
					entry["quantity"] += gear.inventory.count(VehicleParts.id_for(other,level))
			if gear._weapons.has(other):
				entry["parts"] = gear._weapons[other].parts
				entry["loaded"] = gear._weapons[other].get("loaded",0)
				entry["paint"] = gear.finish(other)
			list.append(entry)
	inspect_wanted.emit(list,at)
