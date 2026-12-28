extends HBoxContainer
## Kleidungsladen: links die eigene Figur zum Anprobieren, daneben die Ware nach Art, rechts Preis und Farbe.
## Anklicken = anprobieren. Gekauftes kommt ins Inventar oder wird gleich angezogen. Färben geht mit allem, was man hat.

const Outfits := preload("res://outfit_catalog.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Card := preload("res://item_card.gd")
const CharacterView := preload("res://character_view.gd")
const Kit := preload("res://paint_kit.gd")
const TABS := {"Oberteile":[&"shirt"],"Hosen":[&"pants"],"Schuhe":[&"shoes"],"Kopf":[&"headwear"],"Brille & Maske":[&"eyewear",&"mask"],"Handschuhe":[&"gloves"],"Uhren":[&"watch"],"Westen":[&"vest"],"Färben":[]}
static var tab := "Oberteile"
static var quote := ""
static var chosen: StringName = &""

var gear: Node
var market: Node
var _view: Control
var _grid: HFlowContainer
var _detail: VBoxContainer
var _tint := Color.WHITE
var _hex: LineEdit


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",14)
	_view = CharacterView.new()
	_view.gear = gear
	_view.trying = true
	_view.custom_minimum_size = Vector2(200,400)
	_view.size_flags_horizontal = SIZE_FILL
	_view.size_flags_vertical = SIZE_SHRINK_BEGIN
	add_child(_view)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(middle)
	_text(middle,"$%d   ·   %s" % [market.account(multiplayer.get_unique_id()).money,quote],14,Color("#ffd75e"),true)
	var tabs := HFlowContainer.new()
	middle.add_child(tabs)
	var group := ButtonGroup.new()
	for title: String in TABS:
		var button := Button.new()
		button.text = title
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = title==tab
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(func():
			tab = title
			chosen = &""
			_fill())
		tabs.add_child(button)
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation",7)
	_grid.add_theme_constant_override("v_separation",7)
	middle.add_child(_grid)
	_detail = VBoxContainer.new()
	_detail.custom_minimum_size.x = 200
	add_child(_detail)
	_fill()


func goods() -> Array[StringName]:
	var list: Array[StringName] = []
	if tab=="Färben":
		for slot in Outfits.SLOTS:
			var worn: StringName = gear.outfit.get(slot,&"")
			if worn!=&"":
				list.append(worn)
		for entry in gear.inventory.slots:
			if Outfits.ITEMS.has(entry.item) and entry.item not in list:
				list.append(entry.item)
	else:
		list.assign(Outfits.STORE.keys().filter(func(id): return Outfits.item(id).slot in TABS[tab]))
		list.sort_custom(func(a,b): return Outfits.STORE[a]<Outfits.STORE[b])
	return list


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _fill() -> void:
	_clear(_grid)
	var list := goods()
	var wallet: Dictionary = market.account(multiplayer.get_unique_id())
	if list.is_empty():
		_text(_grid,"Du hast nichts dabei, das sich färben lässt.",14,Color("#a9b6b9"))
	for id in list:
		var rarity := int(Outfits.item(id).get("rarity",1))
		var open: bool = market.clothing_unlocked(wallet,id)
		var price: String = "Färben · $%d" % market.DYE_PRICE if tab=="Färben" else "Erst verdienen" if not open else "gratis" if Outfits.STORE[id]==0 else "$%d" % Outfits.STORE[id]
		var card := Card.new()
		if tab!="Färben" and not open:
			# Noch nicht verdient: nichts verraten, weder Name noch Bild.
			card.build(id,"????","????",Color("#5a666a"),true,"Erst freischalten")
			card.riddle()
			card.pressed.connect(func():
				chosen = id
				_show())
			_grid.add_child(card)
			continue
		card.build(id,Outfits.item(id).name,Catalog.RARITY_NAMES[rarity-1],Catalog.rarity_color(rarity) if open or tab=="Färben" else Catalog.rarity_color(rarity).darkened(0.45),false,price)
		card.pressed.connect(func():
			chosen = id
			_show())
		_grid.add_child(card)
	if chosen not in list:
		chosen = &""
	_show()


func _show() -> void:
	_clear(_detail)
	if chosen==&"":
		_view.wear_trial({},{})
		_text(_detail,"Such dir etwas aus. Die Puppe links zieht es sofort an." if tab!="Färben" else "Wähle ein Stück, das du trägst oder dabeihast.",13,Color("#a9b6b9"),true)
		return
	if tab!="Färben" and not market.clothing_unlocked(market.account(multiplayer.get_unique_id()),chosen):
		_view.wear_trial({},{})
		_text(_detail,"????",18,Color("#8fa3a5"),true)
		_text(_detail,"Dieses Stück musst du dir erst verdienen. Was es ist, siehst du, wenn du es freigeschaltet hast.",13,Color("#a9b6b9"),true)
		return
	var data := Outfits.item(chosen)
	var rarity := int(data.get("rarity",1))
	_tint = Outfits.color(chosen,gear.dyes)
	_view.wear_trial({data.slot:chosen},{})
	_text(_detail,data.name,18,Color("#f0efe6"),true)
	_text(_detail,"%s · %s" % [Outfits.SLOTS[data.slot],Catalog.RARITY_NAMES[rarity-1]],13,Catalog.rarity_color(rarity),true)
	if data.slot==&"vest":
		_text(_detail,"+%d Leben, Rennen %d%%" % [Outfits.armor(chosen),roundi(Outfits.run_multiplier(chosen)*100.0)],13,Color("#c8d3cf"),true)
	if tab=="Färben":
		_dye_box()
		return
	var wallet: Dictionary = market.account(multiplayer.get_unique_id())
	var cost: int = Outfits.STORE[chosen]
	var reason := "" if market.clothing_unlocked(wallet,chosen) else "Erst verdienen"
	if reason.is_empty() and wallet.money<cost:
		reason = "Zu wenig Geld"
	for wear in [true,false]:
		var action := Button.new()
		action.focus_mode = FOCUS_NONE
		action.text = ("Kaufen und anziehen" if wear else "Nur kaufen")+" · $%d" % cost if reason.is_empty() else reason
		action.disabled = not reason.is_empty()
		action.pressed.connect(func(): market.buy_clothing(chosen,wear))
		_detail.add_child(action)
		if not reason.is_empty():
			break
	_text(_detail,"Andere Farbe? Nach dem Kauf unter „Färben“.",12,Color("#8fa3a5"),true)


func _dye_box() -> void:
	var swatches := GridContainer.new()
	swatches.columns = 6
	_detail.add_child(swatches)
	for code: String in Kit.SWATCHES:
		var dot := ColorRect.new()
		dot.color = Color(code)
		dot.custom_minimum_size = Vector2(29,24)
		dot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		dot.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				_try(Color(code)))
		swatches.add_child(dot)
	_hex = LineEdit.new()
	_hex.placeholder_text = "#Farbcode"
	_hex.text_changed.connect(func(text: String):
		var value: Variant = Kit.hex(text)
		if value!=null:
			_try(value,false))
	_detail.add_child(_hex)
	for index in 3:
		var row := HSlider.new()
		row.name = "RGB"[index]
		row.max_value = 255
		row.modulate = [Color("#ff8a80"),Color("#8fe39b"),Color("#8ab4ff")][index]
		row.value_changed.connect(func(value: float):
			var next := _tint
			next[index] = value/255.0
			if not next.is_equal_approx(_tint):
				_try(next))
		_detail.add_child(row)
	_try(_tint)
	var pay := Button.new()
	pay.focus_mode = FOCUS_NONE
	pay.text = "Färben · $%d" % market.DYE_PRICE
	pay.disabled = market.account(multiplayer.get_unique_id()).money<market.DYE_PRICE
	pay.pressed.connect(func(): market.dye_clothing(chosen,_tint))
	_detail.add_child(pay)
	if gear.dyes.has(chosen):
		var reset := Button.new()
		reset.focus_mode = FOCUS_NONE
		reset.text = "Originalfarbe (gratis)"
		reset.pressed.connect(func():
			gear.dye(chosen,"")
			_fill())
		_detail.add_child(reset)


func _try(tint: Color, write := true) -> void:
	_tint = tint
	if write:
		_hex.text = "#"+tint.to_html(false)
	for index in 3:
		(_detail.get_node("RGB"[index]) as HSlider).set_value_no_signal(tint[index]*255.0)
	_view.wear_trial({Outfits.item(chosen).slot:chosen},{chosen:tint.to_html(false)})


func _text(parent: Node, value: String, size_of: int, tint: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 195
	parent.add_child(label)
	return label
