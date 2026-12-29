extends HBoxContainer
## Kleidung: links die eigene Figur (live), in der Mitte die Ausrüstungsplätze, rechts der Kleiderschrank
## (alle Kleidungsstücke aus dem Inventar). Ein Stück in seinen Platz ziehen = anziehen, einen Platz zurück
## in den Schrank ziehen = ausziehen. Doppelklick geht auch. Unter allem trägt man nur Boxershorts, z. B.
## „Oberteil · Nackt“; angezogen steht dort z. B. „Oberteil · Hawaii-Hemd“.

signal changed

const Outfits := preload("res://outfit_catalog.gd")
const Icon := preload("res://inventory_icon.gd")
const CharacterView := preload("res://character_view.gd")
const EMPTY := {&"shirt": "Nackt", &"eyewear": "Keine", &"vest": "Keine", &"headwear": "Keine", &"gloves": "Keine", &"mask": "Standardmaske", &"pants": "Boxershorts", &"shoes": "Barfuß", &"watch": "Keine"}

var gear: Node


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	var view := CharacterView.new()
	view.gear = gear
	view.custom_minimum_size = Vector2(240, 360)
	add_child(view)
	var slots := VBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	slots.custom_minimum_size.x = 250
	add_child(slots)
	_heading(slots, "Getragen")
	for slot in Outfits.SLOTS:
		var box := SlotBox.new()
		box.panel = self
		box.slot = slot
		slots.add_child(box)
	var vest: StringName = gear.outfit.get(&"vest", &"")
	if vest != &"":
		var data := Outfits.item(vest)
		var info := Label.new()
		info.add_theme_font_size_override("font_size", 12)
		info.add_theme_color_override("font_color", Color("#a9bcbe"))
		var lines := PackedStringArray()
		for index in Outfits.AMMO_GROUPS.size():
			lines.append("%s %d%%" % [Outfits.AMMO_GROUPS[index], roundi(data.protection[index] * 100.0)])
		info.text = "Schutz: " + " · ".join(lines) + "\nTempo %d%%" % roundi(data.speed * 100.0)
		if data.has("air"):
			info.text = "Luft: %d Minuten unter Wasser\nTempo %d%%" % [int(data.air)/60,roundi(data.speed*100.0)]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size.x = 240
		slots.add_child(info)
	var closet := ClosetBox.new()
	closet.panel = self
	closet.custom_minimum_size = Vector2(250, 300)
	add_child(closet)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	closet.add_child(list)
	_heading(list, "Kleiderschrank")
	var any := false
	for entry in gear.inventory.slots:
		var slot: StringName = Outfits.item(entry.item).get("slot", &"")
		if slot == &"":
			continue
		any = true
		var card := ItemCard.new()
		card.panel = self
		card.item = entry.item
		card.text = "%s  ·  %s%s" % [Outfits.item(entry.item).name, Outfits.SLOTS[slot], "  ×%d" % entry.quantity if entry.quantity > 1 else ""]
		list.add_child(card)
	if not any:
		var none := Label.new()
		none.text = "Keine Kleidung im Inventar.\nIm Laden kaufen oder ausziehen,\nindem du einen Platz hierher ziehst."
		none.add_theme_color_override("font_color", Color("#8fa3a5"))
		none.add_theme_font_size_override("font_size", 13)
		list.add_child(none)
	var tip := Label.new()
	tip.text = "Ziehen: Schrank → Platz = anziehen · Platz → Schrank = ausziehen · Doppelklick geht auch"
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color("#8fa3a5"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 240
	list.add_child(tip)


func wear(item: StringName) -> void:
	if gear.busy():
		return
	gear.wear(item)
	changed.emit()


func take_off(slot: StringName) -> void:
	if gear.busy():
		return
	gear.remove_outfit_item(slot)
	changed.emit()


static func _heading(parent: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color("#e4d6b0"))
	parent.add_child(label)


## Ein Ausrüstungsplatz: zeigt „Platz · Stück“ (oder „Nackt“), nimmt passende Stücke an und lässt
## sich zurück in den Schrank ziehen.
class SlotBox extends PanelContainer:
	var panel: Node
	var slot: StringName
	var _style := StyleBoxFlat.new()

	func _ready() -> void:
		custom_minimum_size = Vector2(240, 40)
		mouse_filter = MOUSE_FILTER_STOP
		_style.bg_color = Color("#1f2a2d")
		_style.border_color = Color("#3f5254")
		_style.set_border_width_all(2)
		_style.set_corner_radius_all(6)
		_style.content_margin_left = 8
		_style.content_margin_right = 8
		add_theme_stylebox_override("panel", _style)
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		add_child(row)
		var item: StringName = panel.gear.outfit.get(slot, &"")
		var icon := Icon.new()
		icon.item = item
		icon.self_modulate = Color(1, 1, 1, 1.0 if item != &"" else 0.0)
		row.add_child(icon)
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 14)
		var name: String = Outfits.item(item).name if item != &"" else EMPTY[slot]
		label.text = "%s  ·  %s" % [Outfits.SLOTS[slot], name]
		label.add_theme_color_override("font_color", Color("#f0ead8") if item != &"" else Color("#93a5a7"))
		row.add_child(label)
		tooltip_text = "Zum Ausziehen in den Kleiderschrank ziehen oder doppelklicken." if item != &"" else "Passendes Kleidungsstück hierher ziehen."

	func _get_drag_data(_at: Vector2) -> Variant:
		var item: StringName = panel.gear.outfit.get(slot, &"")
		if item == &"":
			return null
		set_drag_preview(Preview.make(item))
		return {"kind": "worn", "slot": slot, "item": item}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		var ok: bool = data is Dictionary and data.get("kind") == "closet" and Outfits.item(data.item).get("slot") == slot
		_style.border_color = Color("#7fd49a") if ok else Color("#3f5254")
		return ok

	func _drop_data(_at: Vector2, data: Variant) -> void:
		_style.border_color = Color("#3f5254")
		panel.wear(data.item)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_DRAG_END:
			_style.border_color = Color("#3f5254")

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			panel.take_off(slot)


## Ein Kleidungsstück im Schrank: ziehbar, Doppelklick zieht es an.
class ItemCard extends PanelContainer:
	var panel: Node
	var item: StringName
	var text := ""

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		mouse_default_cursor_shape = CURSOR_DRAG
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#263235")
		style.set_corner_radius_all(5)
		style.content_margin_left = 6
		style.content_margin_right = 6
		add_theme_stylebox_override("panel", style)
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(row)
		var icon := Icon.new()
		icon.item = item
		row.add_child(icon)
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.text = text
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		tooltip_text = "In den passenden Platz ziehen oder doppelklicken zum Anziehen."

	func _get_drag_data(_at: Vector2) -> Variant:
		set_drag_preview(Preview.make(item))
		return {"kind": "closet", "item": item}

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			panel.wear(item)


## Der Schrank nimmt getragene Stücke zurück (ausziehen).
class ClosetBox extends PanelContainer:
	var panel: Node

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#182124")
		style.set_corner_radius_all(6)
		style.set_content_margin_all(8)
		add_theme_stylebox_override("panel", style)

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("kind") == "worn"

	func _drop_data(_at: Vector2, data: Variant) -> void:
		panel.take_off(data.slot)


class Preview:
	static func make(item: StringName) -> Control:
		var box := PanelContainer.new()
		var row := HBoxContainer.new()
		box.add_child(row)
		var icon := Icon.new()
		icon.item = item
		row.add_child(icon)
		var label := Label.new()
		label.text = Outfits.item(item).name
		row.add_child(label)
		box.modulate = Color(1, 1, 1, 0.85)
		return box
