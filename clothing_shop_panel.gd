extends HBoxContainer
## Kleidungsladen: links die eigene Figur zum Anprobieren, daneben die Ware nach Art, rechts Preis und Farbe.
## Anklicken = anprobieren. Gekauftes kommt ins Inventar oder wird gleich angezogen. Gestalten geht mit allem, was man hat.

const Outfits := preload("res://outfit_catalog.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Card := preload("res://item_card.gd")
const CharacterView := preload("res://character_view.gd")
const TABS := {"Oberteile":[&"shirt"],"Hosen":[&"pants"],"Schuhe":[&"shoes"],"Kopf":[&"headwear"],"Brille & Maske":[&"eyewear",&"mask"],"Handschuhe":[&"gloves"],"Uhren":[&"watch"],"Westen":[&"vest"],"Gestalten":[]}
static var tab := "Oberteile"
static var quote := ""
static var chosen: StringName = &""

var gear: Node
var market: Node
var _view: Control
var _grid: HFlowContainer
var _detail: VBoxContainer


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
	if tab=="Gestalten":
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
		_text(_grid,"Du hast nichts dabei, das sich gestalten lässt.",14,Color("#a9b6b9"))
	for id in list:
		var rarity := int(Outfits.item(id).get("rarity",1))
		var open: bool = market.clothing_unlocked(wallet,id)
		var price: String = "Gestalten · $%d" % market.DYE_PRICE if tab=="Gestalten" else "Erst verdienen" if not open else "gratis" if Outfits.STORE[id]==0 else "$%d" % Outfits.STORE[id]
		var card := Card.new()
		if tab!="Gestalten" and not open:
			# Noch nicht verdient: nichts verraten, weder Name noch Bild.
			card.build(id,"????","????",Color("#5a666a"),true,"Erst freischalten")
			card.riddle()
			card.pressed.connect(func():
				chosen = id
				_show())
			_grid.add_child(card)
			continue
		card.build(id,Outfits.item(id).name,Catalog.RARITY_NAMES[rarity-1],Catalog.rarity_color(rarity) if open or tab=="Gestalten" else Catalog.rarity_color(rarity).darkened(0.45),false,price)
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
		_text(_detail,"Such dir etwas aus. Die Puppe links zieht es sofort an." if tab!="Gestalten" else "Wähle ein Stück, das du trägst oder dabeihast.",13,Color("#a9b6b9"),true)
		return
	if tab!="Gestalten" and not market.clothing_unlocked(market.account(multiplayer.get_unique_id()),chosen):
		_view.wear_trial({},{})
		_text(_detail,"????",18,Color("#8fa3a5"),true)
		_text(_detail,"Dieses Stück musst du dir erst verdienen. Was es ist, siehst du, wenn du es freigeschaltet hast.",13,Color("#a9b6b9"),true)
		return
	var data := Outfits.item(chosen)
	var rarity := int(data.get("rarity",1))
	_view.wear_trial({data.slot:chosen},{})
	_text(_detail,data.name,18,Color("#f0efe6"),true)
	_text(_detail,"%s · %s" % [Outfits.SLOTS[data.slot],Catalog.RARITY_NAMES[rarity-1]],13,Catalog.rarity_color(rarity),true)
	if data.has("air") or data.has("dive"):
		_text(_detail,str(Catalog.item(chosen).description),13,Color("#c8d3cf"),true)
	elif data.slot==&"vest":
		_text(_detail,"+%d Leben, Rennen %d%%" % [Outfits.armor(chosen),roundi(Outfits.run_multiplier(chosen)*100.0)],13,Color("#c8d3cf"),true)
	if tab=="Gestalten":
		_dye_box()
		return
	var wallet: Dictionary = market.account(multiplayer.get_unique_id())
	var cost: int = Outfits.STORE.get(chosen,0)
	var reason := "" if Outfits.STORE.has(chosen) and market.clothing_unlocked(wallet,chosen) else "Erst verdienen"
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
	_text(_detail,"Andere Farbe? Nach dem Kauf unter „Gestalten“.",12,Color("#8fa3a5"),true)


func _dye_box() -> void:
	var world: Node = market.world
	var open := Button.new()
	open.focus_mode = FOCUS_NONE
	open.name = "Gestalten"
	open.text = "Gestalten · $%d" % market.DYE_PRICE
	open.disabled = market.account(multiplayer.get_unique_id()).money<market.DYE_PRICE
	open.pressed.connect(func(): world.open_cloth_paint(chosen))
	_detail.add_child(open)
	_text(_detail,"Jedes Teil einzeln färben, Muster auflegen und Aufkleber anbringen.",12,Color("#8fa3a5"),true)
	if gear.dyes.has(chosen) or gear.dyes.has(preload("res://crew_coat.gd").key(chosen)):
		var reset := Button.new()
		reset.focus_mode = FOCUS_NONE
		reset.text = "Wie ab Werk (gratis)"
		reset.pressed.connect(func():
			gear.style(chosen,"",{})
			_fill())
		_detail.add_child(reset)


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
