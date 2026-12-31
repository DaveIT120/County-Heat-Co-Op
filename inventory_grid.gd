extends Control

signal selected(index: int)
signal trashed(index: int)
var trash_target: Control
signal moved
signal held(index: int)
signal dropped(index: int)
## Nur bei transfer_only: im selben Behälter verschoben oder gedreht.
signal rearranged(index: int, cell: Vector2i, turned: bool)

const Inventory := preload("res://field_inventory.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Icon := preload("res://inventory_icon.gd")
## Kleiner bei breiten Kofferräumen, damit alles ins Fenster passt.
var CELL := 47

var transfer_only := false
var inventory: Inventory
var active := -1
var drop_boundary: Control
var _pressed := -1
var _anchor := Vector2i.ZERO
var _drag_cell := Vector2i.ZERO
var _dragging := false
var _strayed := false


func _ready() -> void:
	CELL = mini(47,int(344.0/inventory.width))
	custom_minimum_size = CELL * Vector2(inventory.width, inventory.height)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for index in inventory.slots.size():
		var data := inventory.slots[index]
		if Inventory.belted(data):
			continue
		var tile := Control.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.clip_contents = true
		tile.position = Vector2(data.cell) * CELL + Vector2.ONE * 2.0
		tile.size = Vector2(data.size) * CELL - Vector2.ONE * 4.0
		add_child(tile)
		var icon := Icon.new()
		icon.item = data.item
		icon.custom_minimum_size = Vector2.ZERO
		var wide: Vector2i = Catalog.item(data.item).get("size",Vector2i.ONE)
		var turned: bool = wide.x != wide.y and data.size != wide
		icon.size = Vector2(tile.size.y,tile.size.x) if turned else tile.size
		icon.position = (tile.size-icon.size)*0.5
		if turned:
			icon.pivot_offset = icon.size*0.5
			icon.rotation = PI * 0.5
		tile.add_child(icon)
		if data.has("body"):
			icon.hide()
			var who := Label.new()
			who.text = str(data.get("title","Körper"))
			who.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			who.mouse_filter = MOUSE_FILTER_IGNORE
			who.add_theme_font_size_override("font_size",13)
			tile.add_child(who)
		if data.quantity > 1:
			var badge := Label.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.text = str(data.quantity)
			badge.add_theme_font_size_override("font_size", 11)
			badge.add_theme_color_override("font_outline_color", Color("#151d20"))
			badge.add_theme_constant_override("outline_size", 4)
			badge.position = Vector2(tile.size.x - 22.0, tile.size.y - 17.0)
			badge.size.x = 19.0
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tile.add_child(badge)


func _draw() -> void:
	for row in inventory.height:
		for column in inventory.width:
			var cell := Rect2(Vector2(column, row) * CELL + Vector2.ONE, Vector2.ONE * (CELL - 2))
			draw_rect(cell, Color("#222f35"))
			draw_rect(cell, Color("#3d4d52"), false)
	for index in inventory.slots.size():
		var data := inventory.slots[index]
		if Inventory.belted(data):
			continue
		var tile := Rect2(Vector2(data.cell) * CELL, Vector2(data.size) * CELL).grow(-2.0)
		var color := Color("#405459") if Catalog.WEAPONS.has(data.item) else Color("#34464b")
		var rarity: int = Catalog.item(data.item).rarity
		var rarity_tint := Catalog.rarity_color(rarity)
		if rarity > 1:
			color = color.lerp(rarity_tint, 0.23)
		draw_rect(tile, color)
		draw_rect(tile, Color("#efc78d") if active == index else rarity_tint.darkened(0.20), false, 2.0)
	if _dragging:
		var slot := inventory.slots[_pressed]
		var target := Rect2(Vector2(_drag_cell) * CELL, Vector2(slot.size) * CELL).grow(-2.0)
		var valid := inventory.can_place(_pressed, _drag_cell, false) or inventory.merges(_pressed,_drag_cell+_anchor)
		draw_rect(target, Color("#a3e6bf") if valid else Color("#ee9183"), false, 3.0)


func _gui_input(event: InputEvent) -> void:
	if transfer_only:
		_transfer_input(event)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
		# Doppelklick: in die Hand.
		var index := inventory.index_at(_cell_at(event.position))
		accept_event()
		_pressed = -1
		_dragging = false
		if index >= 0:
			active = index
			selected.emit(index)
			queue_redraw()
			held.emit(index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := _cell_at(event.position)
		if event.pressed:
			_pressed = inventory.index_at(cell)
			if _pressed >= 0:
				_anchor = cell - inventory.slots[_pressed].cell
		elif _pressed >= 0:
			active = _pressed
			var trash := _dragging and is_instance_valid(trash_target) and trash_target.get_global_rect().has_point(get_global_transform()*event.position)
			var drop := _dragging and drop_boundary != null and not drop_boundary.get_global_rect().has_point(get_global_transform() * event.position)
			var changed := _dragging and not trash and not drop and (inventory.move_slot(active, cell - _anchor) or inventory.merge_slot(active,cell))
			_pressed = -1
			_dragging = false
			selected.emit(active)
			if trash:
				trashed.emit(active)
			elif drop:
				dropped.emit(active)
			elif changed:
				moved.emit()
			queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and _pressed >= 0:
		_drag_cell = _cell_at(event.position) - _anchor
		_dragging = _drag_cell != inventory.slots[_pressed].cell
		queue_redraw()


## Kofferraum, Schublade und Ähnliches: Klick räumt um, Ziehen verschiebt, Rechtsklick dreht. Wer etwas auf die andere
## Seite zieht, räumt es ebenfalls um.
func _transfer_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _pressed>=0:
		_drag_cell = _cell_at(event.position)-_anchor
		_dragging = _drag_cell!=inventory.slots[_pressed].cell
		_strayed = _strayed or _dragging
		queue_redraw()
		return
	if not event is InputEventMouseButton:
		return
	var cell := _cell_at(event.position)
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		var index := _pressed if _pressed>=0 else inventory.index_at(cell)
		accept_event()
		if index>=0 and inventory.slots[index].size.x!=inventory.slots[index].size.y:
			var from: Vector2i = inventory.slots[index].cell
			# Passt es gedreht nicht an dieselbe Stelle, dann ein Feld daneben.
			for shift: Vector2i in [Vector2i.ZERO,Vector2i(-1,0),Vector2i(0,-1),Vector2i(-2,0),Vector2i(0,-2)]:
				if inventory.can_place(index,from+shift,true):
					_pressed = -1
					rearranged.emit(index,from+shift,true)
					return
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if event.pressed:
		_pressed = inventory.index_at(cell)
		_strayed = false
		if _pressed>=0:
			_anchor = cell-inventory.slots[_pressed].cell
		return
	var index := _pressed
	var strayed := _strayed
	_pressed = -1
	_dragging = false
	_strayed = false
	queue_redraw()
	if index<0:
		return
	if not strayed or not Rect2(Vector2.ZERO,size).grow(CELL*0.6).has_point(event.position):
		selected.emit(index)
	elif cell-_anchor!=inventory.slots[index].cell and (inventory.can_place(index,cell-_anchor,false) or inventory.merges(index,cell)):
		rearranged.emit(index,cell-_anchor if inventory.can_place(index,cell-_anchor,false) else cell,false)


func _get_tooltip(at: Vector2) -> String:
	var index := inventory.index_at(_cell_at(at))
	if index < 0:
		return ""
	var slot := inventory.slots[index]
	var item := Catalog.item(slot.item)
	var tooltip := "%s\n%s\n%s" % [item.name,Catalog.RARITY_NAMES[int(item.rarity)-1],item.description]
	if slot.has("provenance"):
		tooltip += "\nBeute Lv. %.1f · %s" % [slot.provenance.difficulty,slot.provenance.get("title",slot.provenance.site)]
	return tooltip


## Gegenstand unter dem Mauszeiger, sonst -1.
func hovered() -> int:
	if not is_visible_in_tree() or not get_global_rect().has_point(get_global_mouse_position()):
		return -1
	return inventory.index_at(_cell_at(get_local_mouse_position()))


func _cell_at(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).floor())
