extends VBoxContainer
## Angebot von County Guns: Kacheln mit Bild, Seltenheit und Preis, rechts die Werte der gewählten Ware.

const Catalog := preload("res://weapon_catalog.gd")
const Card := preload("res://item_card.gd")
const Inspect := preload("res://item_inspect.gd")
const Book := preload("res://encyclopedia.gd")
const TABS := ["Waffen","Aufsätze","Munition","Erste Hilfe","Sammlerstücke","Lackieren"]
const Merchants := preload("res://merchants.gd")
static var tab := "Waffen"
static var quote := ""
static var chosen: StringName = &""

var gear: Node
var market: Node
var _grid: HFlowContainer
var _detail: VBoxContainer


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
	var peer := multiplayer.get_unique_id()
	var wallet: Dictionary = market.account(peer)
	_text(self,"$%d   ·   Level %d   ·   %d XP" % [wallet.money,market.level(peer),wallet.xp],16,Color("#ffd75e"))
	_text(self,quote,13,Color("#a9b6b9"))
	var tabs := HBoxContainer.new()
	add_child(tabs)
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
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",14)
	add_child(columns)
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation",7)
	_grid.add_theme_constant_override("v_separation",7)
	columns.add_child(_grid)
	_detail = VBoxContainer.new()
	_detail.custom_minimum_size.x = 236
	columns.add_child(_detail)
	_fill()


func goods() -> Array[StringName]:
	var list: Array[StringName] = []
	match tab:
		"Waffen":
			list.assign(Catalog.WEAPONS.keys().filter(func(id): return not Catalog.COLLECTORS.has(id)))
			list.sort_custom(func(a,b): return market.weapon_level(a)<market.weapon_level(b) if market.weapon_level(a)!=market.weapon_level(b) else market.price(a)<market.price(b))
			list.append_array(Catalog.THROWN.keys().filter(func(id): return id not in Catalog.ANOMAL))
		"Aufsätze": list.assign(Catalog.PARTS.keys())
		"Munition": list.assign(Catalog.AMMO.keys().filter(func(id): return id not in Catalog.UNSOLD))
		"Erste Hilfe": list.assign(market.MEDICINE.keys())
		"Sammlerstücke": list.assign(Catalog.COLLECTORS.keys())
		"Lackieren": list.assign(gear._weapons.keys().filter(func(id): return gear.inventory.count(id)>0))
	return list


func _fill() -> void:
	for box in [_grid,_detail]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var peer := multiplayer.get_unique_id()
	var list := goods()
	if list.is_empty():
		_text(_grid,"Du hast keine Waffe dabei, die sich lackieren lässt.",14,Color("#a9b6b9"))
	for id in list:
		var spec := Catalog.item(id)
		var rarity := int(spec.rarity)
		var card := Card.new()
		var locked := blocked(id)
		var line := "Lackieren · $%d" % market.GUN_PAINT if tab=="Lackieren" else locked if not locked.is_empty() else "$%d%s" % [market.price(id)," · %d Stück" % market.stock_quantity(id) if market.stock_quantity(id)>1 else ""]
		var unseen: bool = Catalog.COLLECTORS.has(id) and not Book.found(id)
		card.build(id,"???" if unseen else str(spec.name),"Sammlerstück" if unseen else Catalog.RARITY_NAMES[rarity-1],Catalog.rarity_color(rarity) if locked.is_empty() or unseen else Catalog.rarity_color(rarity).darkened(0.45),unseen,line)
		if unseen:
			card.riddle()
		card.pressed.connect(func():
			chosen = id
			_show())
		_grid.add_child(card)
	if chosen not in list:
		chosen = list[0] if not list.is_empty() else &""
	_show()


## Grund, warum es (noch) nicht zu haben ist, sonst leer.
func blocked(id: StringName) -> String:
	if tab=="Lackieren":
		return ""
	if Catalog.COLLECTORS.has(id) and not Book.found(id):
		return "Erst finden"
	var required: int = market.weapon_level(id)
	return "Ab Level %d" % required if market.level(multiplayer.get_unique_id())<required else ""


func _show() -> void:
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	if chosen==&"":
		return
	var spec := Catalog.item(chosen)
	var hidden: bool = Catalog.COLLECTORS.has(chosen) and not Book.found(chosen)
	_text(_detail,"???" if hidden else str(spec.name),18,Color("#f0efe6"))
	_text(_detail,Catalog.RARITY_NAMES[int(spec.rarity)-1],14,Catalog.rarity_color(int(spec.rarity)))
	if hidden:
		_text(_detail,"Der Verkäufer hat davon gehört. Wenn du das Stück einmal gefunden hast, besorgt er dir für $%d ein neues." % market.price(chosen),13,Color("#a9b6b9"))
		return
	var action := Button.new()
	action.focus_mode = FOCUS_NONE
	_detail.add_child(action)
	if tab=="Lackieren":
		action.text = "Lackieren · $%d" % market.GUN_PAINT
		action.pressed.connect(func(): market.world.open_gun_paint(chosen))
	else:
		var reason := blocked(chosen)
		var cost: int = market.price(chosen)
		action.text = "Kaufen · $%d" % cost if reason.is_empty() else reason
		action.disabled = not reason.is_empty() or market.account(multiplayer.get_unique_id()).money<cost
		action.pressed.connect(func(): market.purchase(chosen))
	for row in Inspect.facts({"item":chosen,"quantity":market.stock_quantity(chosen),"parts":Catalog.factory_parts(chosen) if Catalog.WEAPONS.has(chosen) else {}}):
		var line := HBoxContainer.new()
		_detail.add_child(line)
		var caption := _text(line,row[0],13,Color("#a9b6b9"))
		caption.size_flags_horizontal = SIZE_EXPAND_FILL
		_text(line,row[1],13,Color("#f0efe6"))
	_text(_detail,str(spec.description),12,Color("#a9b6b9"))


func _text(parent: Node, value: String, size_of: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	if parent==_detail or parent==self:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 230 if parent==_detail else 0
	parent.add_child(label)
	return label
