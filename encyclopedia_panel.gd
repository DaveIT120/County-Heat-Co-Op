extends VBoxContainer
## Die Enzyklopädie im Inventar. Gefundenes lässt sich anklicken und groß ansehen.

signal inspect_wanted(entries: Array[Dictionary], index: int)

const Book := preload("res://encyclopedia.gd")
const Card := preload("res://item_card.gd")
const Catalog := preload("res://weapon_catalog.gd")
static var tab := "Sammlerstücke"
var gear: Node
var market: Node
var _grid: HFlowContainer
var _count: Label


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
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
	_grid = HFlowContainer.new()
	_grid.add_theme_constant_override("h_separation",7)
	_grid.add_theme_constant_override("v_separation",7)
	add_child(_grid)
	_fill()


func _fill() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var share := Book.progress(tab)
	_count.text = "%d von %d gefunden   ·   Gefundenes anklicken zum Ansehen" % [share.x,share.y]
	for id in Book.entries(tab):
		var info := Book.status(id,market,multiplayer.get_unique_id())
		var spec := Catalog.item(id)
		var rarity := int(spec.get("rarity",1))
		var card := Card.new()
		match int(info.state):
			Book.State.FOUND:
				card.build(id,str(spec.name),Catalog.RARITY_NAMES[rarity-1],Catalog.rarity_color(rarity))
				card.pressed.connect(_open.bind(id))
			Book.State.LOCKED:
				card.build(id,"???",info.note,Color("#4a5458"),true)
			Book.State.BUYABLE:
				card.build(id,"???",info.note,Color("#6fae8a"),true)
			_:
				card.build(id,"???",info.note,Color("#ffd75e") if Catalog.COLLECTORS.has(id) else Color.WHITE,true)
		card.set_meta("state",info.state)
		_grid.add_child(card)


func _open(id: StringName) -> void:
	var list: Array[Dictionary] = []
	var at := 0
	for other in Book.entries(tab):
		if Book.found(other):
			if other==id:
				at = list.size()
			var entry := {"item":other,"quantity":gear.inventory.count(other),"slot":-1,"book":true}
			if gear._weapons.has(other):
				entry["parts"] = gear._weapons[other].parts
				entry["loaded"] = gear._weapons[other].get("loaded",0)
				entry["paint"] = gear.finish(other)
			list.append(entry)
	inspect_wanted.emit(list,at)
