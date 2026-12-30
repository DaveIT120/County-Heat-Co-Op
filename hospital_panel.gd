extends PanelContainer
## Empfang im County Hospital: behandeln lassen, Verbandszeug und Stims kaufen.

signal closed

const Stims := preload("res://stims.gd")
const Icon := preload("res://inventory_icon.gd")
const Valuables := preload("res://city_valuables.gd")
const Bindings := preload("res://keybindings.gd")
var world: Node3D
var _head := Label.new()
var _treat := Button.new()
var _list := GridContainer.new()
var _seen := ""


func setup(owner: Node3D) -> void:
	world = owner
	name = "HospitalPanel"
	hide()
	set_anchors_and_offsets_preset(PRESET_CENTER)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#12232bf5")
	plate.border_color = Color("#5fb8e0")
	plate.border_width_left = 5
	plate.set_corner_radius_all(8)
	plate.set_content_margin_all(16)
	add_theme_stylebox_override("panel",plate)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	add_child(stack)
	_text(stack,"County Hospital",24,Color("#eaf6fb"))
	_head.add_theme_font_size_override("font_size",15)
	_head.add_theme_color_override("font_color",Color("#ffd75e"))
	stack.add_child(_head)
	_treat.focus_mode = FOCUS_NONE
	_treat.pressed.connect(func():
		world.market.hospital_treat()
		_seen = "")
	stack.add_child(_treat)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860,430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	_list.columns = 2
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("h_separation",10)
	_list.add_theme_constant_override("v_separation",7)
	scroll.add_child(_list)
	var done := Button.new()
	done.text = "Schließen"
	done.focus_mode = FOCUS_NONE
	done.pressed.connect(func(): closed.emit())
	stack.add_child(done)


func _text(parent: Node, value: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label


func _process(_delta: float) -> void:
	if not visible or Engine.get_process_frames()%12!=0:
		return
	refresh()


func refresh() -> void:
	var me: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not me:
		return
	var money: int = world.market.account(multiplayer.get_unique_id()).money
	var cost: int = world.market.hospital_price(me)
	var state := str([money,cost,Stims.MEDICINE.map(func(id): return me.gear.inventory.count(id))])
	if state==_seen:
		return
	_seen = state
	_head.text = "$%d dabei   ·   Benutzen mit [%s], halten und Mausrad wechselt die Sorte" % [money,Bindings.display_name(&"use_medicine")]
	_treat.text = "Behandeln lassen · $%d" % cost if cost>0 else "Dir fehlt nichts"
	_treat.disabled = cost<=0 or money<cost
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for item: StringName in Stims.MEDICINE:
		var price: int = world.market.medicine_price(item)
		var card := PanelContainer.new()
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("#1b323c")
		skin.border_color = Color(Stims.STIMS[item][2]) if Stims.STIMS.has(item) else Color("#e8efe9")
		skin.border_width_left = 4
		skin.set_corner_radius_all(5)
		skin.set_content_margin_all(7)
		card.add_theme_stylebox_override("panel",skin)
		card.custom_minimum_size.x = 418
		_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		card.add_child(row)
		var icon := Icon.new()
		icon.item = item
		icon.custom_minimum_size = Vector2(46,38)
		row.add_child(icon)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation",0)
		row.add_child(words)
		var have: int = me.gear.inventory.count(item)
		_text(words,str(Valuables.ITEMS[item][0])+("   (%d dabei)" % have if have>0 else ""),15,Color("#eaf6fb"))
		var note := _text(words,str(Valuables.ITEMS[item][4]),12,Color("#a9c4cf"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = 235
		var buy := Button.new()
		buy.text = "$%d" % price
		buy.focus_mode = FOCUS_NONE
		buy.custom_minimum_size.x = 70
		buy.disabled = money<price
		buy.pressed.connect(func(): world.market.buy_medicine(item))
		row.add_child(buy)
