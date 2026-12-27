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
	for title: String in Book.TABS:
		var button := Button.new()
		var share := Book.progress(title)
		button.text = "%s %d/%d" % [title,share.x,share.y]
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
