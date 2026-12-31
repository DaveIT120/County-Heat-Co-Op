extends PanelContainer

signal close_requested

const DealerPreview := preload("res://dealer_preview.gd")
const Inventory := preload("res://field_inventory.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Icon := preload("res://inventory_icon.gd")
const Grid := preload("res://inventory_grid.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const Bindings := preload("res://keybindings.gd")
const PlayerOverview := preload("res://player_overview.gd")
const CharacterView := preload("res://character_view.gd")
const Inspect := preload("res://item_inspect.gd")
const WardrobePanel := preload("res://wardrobe_panel.gd")
const BuildPanel := preload("res://build_panel.gd")
const CarPanel := preload("res://car_panel.gd")
const BookPanel := preload("res://encyclopedia_panel.gd")
const ShopPanel := preload("res://gun_shop_panel.gd")
const Merchants := preload("res://merchants.gd")
var encyclopedia := false
## Fahrzeugansicht: Wagen und Werkstatt-Tafel (&"" = nur ansehen).
var vehicle_view := false
var building_view := false
var _vehicle: Node3D
var _workshop: StringName
var _quoted := {}

var trunk: Node
var _gun_shop := false
## Wie der Waffenladen, nur mit Kleidung.
var boutique := false
var dealer: Node3D
var shady: Node3D
var _shady_selling := false
var _dealer_preview: DealerPreview
var _sale_receipt := {}
var _deal_button: Button
var gear: Node
var customizing := false
var wardrobe := false
var _title: Label
var _tabs: HBoxContainer
var _content: VBoxContainer
var _error: Label
var _selection := -1
var _details: VBoxContainer
var _grids: Array[Control] = []
var _inspect: Inspect


func _ready() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#152123f7")
	panel.border_color = Color("#827451")
	panel.border_width_left = 2
	panel.corner_radius_top_right = 7
	panel.corner_radius_bottom_right = 7
	add_theme_stylebox_override("panel", panel)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 15)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	_title = _label(layout, "", 24)
	_tabs = HBoxContainer.new()
	layout.add_child(_tabs)
	_button(_tabs, "Inventar", show_wardrobe.bind(false))
	_button(_tabs, "Kleidung & Ausrüstung", show_wardrobe.bind(true))
	_button(_tabs, "Enzyklopädie", show_encyclopedia)
	_button(_tabs, "Fahrzeug", show_vehicle)
	_button(_tabs, "Bauen", show_building)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 7)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	_error = _label(layout, "", 13)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var back := Button.new()
	back.text = "Schließen"
	back.pressed.connect(func(): close_requested.emit())
	layout.add_child(back)


func open(next_gear: Node, weapon_mode: bool, clothing_mode := false, storage: Node = null, shop := false, seller: Node3D = null) -> void:
	_quoted.clear()
	if is_instance_valid(gear):
		close()
	dealer = seller
	trunk = storage
	_gun_shop = shop
	offset_right = 370 if dealer else minf(1010 if trunk else 826, get_viewport_rect().size.x - 20) if not weapon_mode or trunk else 370
	if trunk:
		trunk.changed.connect(_populate)
	gear = next_gear
	customizing = weapon_mode
	wardrobe = clothing_mode
	boutique = false
	encyclopedia = false
	vehicle_view = false
	building_view = false
	_workshop = &""
	_selection = -1
	gear.changed.connect(_populate)
	_populate()


## Gegenstand groß ansehen: der unter der Maus, sonst der ausgewählte, sonst der in der Hand.
func inspect() -> bool:
	if customizing or dealer or shady or _gun_shop or encyclopedia or vehicle_view or building_view or not is_instance_valid(gear):
		return false
	var source: Inventory = gear.inventory
	var at := -1
	for grid in _grids:
		if is_instance_valid(grid) and grid.hovered()>=0:
			source = grid.inventory
			at = grid.hovered()
	var own: bool = source.slots==gear.inventory.slots
	if at<0:
		at = _selection if _selection>=0 else gear.held_slot()
	if at<0 and gear.equipped:
		for i in source.slots.size():
			if source.slots[i].item==gear.weapon_id:
				at = i
	if source.slots.is_empty():
		return false
	var list: Array[Dictionary] = []
	for i in source.slots.size():
		var slot: Dictionary = source.slots[i]
		var entry := {"item":slot.item,"quantity":slot.quantity,"slot":i if own else -1}
		var state: Dictionary = gear._weapons.get(slot.item,{}) if own else slot.get("weapon_state",{})
		if state.has("parts"):
			entry["parts"] = state.parts
			entry["loaded"] = state.get("loaded",0)
		entry["paint"] = state.get("paint",{})
		if own and gear.equipped and slot.item==gear.weapon_id:
			entry["parts"] = gear.attachments
			entry["loaded"] = gear.loaded
		list.append(entry)
	_show_large(list,maxi(0,at))
	return true


func _show_large(list: Array[Dictionary], at: int) -> void:
	var enemy: bool = not list.is_empty() and preload("res://bestiary.gd").is_enemy(list[0].item)
	_inspect = preload("res://enemy_inspect.gd").new() if enemy else Inspect.new()
	_inspect.gear = gear
	_inspect.entries = list
	_inspect.index = at
	_inspect.closed.connect(stop_inspecting)
	get_parent().add_child(_inspect)
	hide()


func inspecting() -> bool:
	return is_instance_valid(_inspect) and not _inspect.is_queued_for_deletion()


func stop_inspecting() -> void:
	if inspecting():
		_inspect.queue_free()
		_inspect = null
		show()


func close() -> void:
	stop_inspecting()
	if shady:
		shady.request(&"leave")
		shady = null
	if trunk:
		if trunk.changed.is_connected(_populate):
			trunk.changed.disconnect(_populate)
		trunk = null
	offset_right = 370
	if is_instance_valid(gear) and gear.changed.is_connected(_populate):
		gear.changed.disconnect(_populate)
	if is_instance_valid(gear) and customizing:
		gear.close_customization()
	gear = null
	customizing = false
	dealer = null
	_dealer_preview = null
	_sale_receipt.clear()
	_deal_button = null
	wardrobe = false
	_gun_shop = false


func complete_trade(van: Node3D,receipt: Dictionary) -> void:
	if dealer!=van or not is_instance_valid(_dealer_preview):
		return
	_sale_receipt = receipt.duplicate(true)
	_populate()
	_dealer_preview.finish(receipt.money)
	if is_instance_valid(_deal_button):
		_deal_button.disabled = true
		_deal_button.text = "Deal abgeschlossen"


func _take_loot_bag(bag: Node3D, action: StringName, path: NodePath) -> void:
	bag.request(action,path)
	close_requested.emit()


func _show_sale_receipt(receipt: Dictionary) -> void:
	_label(_content,"Verkaufsabrechnung",18)
	for row in receipt.rows:
		var item := _label(_content,"%d × %s · $%d" % [row.count,row.name,row.gross],13)
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(_content,"Warenwert  $%d\nHändlergebühr  −$%d" % [receipt.gross,receipt.fee],15)
	_label(_content,"Auszahlung  $%d · +%d XP" % [receipt.money,receipt.xp],17)


func show_encyclopedia() -> void:
	encyclopedia = true
	vehicle_view = false
	building_view = false
	wardrobe = false
	_populate()


## Der Wagen mit allem, was verbaut ist. action: Tafel einer Werkstatt.
func show_vehicle(car: Node3D = null, action := &"") -> void:
	encyclopedia = false
	wardrobe = false
	vehicle_view = true
	building_view = false
	_vehicle = car
	_workshop = action
	_populate()


## Baulager des eigenen Hauses: das, in dem man steht, sonst das erste mit Möbeln.
func show_building() -> void:
	encyclopedia = false
	wardrobe = false
	vehicle_view = false
	building_view = true
	_populate()


func _build_home() -> String:
	var world: Node3D = gear.site.get_parent()
	var peer := multiplayer.get_unique_id()
	var here: String = world.furniture.home_for(peer)
	if not here.is_empty():
		return here
	var first := ""
	for key in world.property_owners:
		if world.furniture.can_order(peer,key):
			if not world.furniture.stock_of(key).is_empty():
				return key
			first = key if first.is_empty() else first
	return first


func _build_choice(item: String) -> void:
	if item.is_empty():
		_populate.call_deferred()
	elif gear.site.get_parent().furniture.start_building("" if item=="*" else item):
		close_requested.emit()


func _car_notice(text: String, reload: bool) -> void:
	if reload:
		if _workshop==&"":
			_vehicle = null
		_populate.call_deferred()
	else:
		_error.text = text


func show_wardrobe(value: bool) -> void:
	encyclopedia = false
	vehicle_view = false
	building_view = false
	_workshop = &""
	wardrobe = value
	_populate()


func open_shady(next_gear: Node, vendor: Node3D) -> void:
	open(next_gear,false)
	shady = vendor
	_shady_selling = false
	shady.request(&"open")
	get_tree().current_scene.quests.spoken_to(gear.player)
	_populate()


## Ein Spruch je Besuch, sonst wechselt er bei jedem Klick.
func _quote(who: StringName) -> String:
	if not _quoted.has(who):
		_quoted[who] = Merchants.line(who,"greet")
	return _quoted[who]


func _show_shady(selling: bool) -> void:
	_shady_selling = selling
	_populate()


func _sell_drug(item: StringName) -> void:
	for i in gear.inventory.slots.size():
		if gear.inventory.slots[i].item==item:
			if gear.site.drop_item(gear.player,item,1,{"shady_sale":shady.action}):
				gear.inventory.remove_from_slot(i,1)
				gear._refresh()
				_populate()
			return


func _populate() -> void:
	# Kommt auch verzögert an, wenn das Menü schon wieder zu ist.
	if not is_instance_valid(gear):
		return
	_grids.clear()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_tabs.visible = not customizing
	_tabs.get_child(0).disabled = not wardrobe and not encyclopedia and not vehicle_view and not building_view
	_tabs.get_child(1).disabled = wardrobe
	_tabs.get_child(2).disabled = encyclopedia
	_tabs.get_child(3).disabled = vehicle_view
	# Im Auto steht der Wagen schon neben dem Inventar.
	_tabs.get_child(3).visible = trunk==null
	_tabs.get_child(4).disabled = building_view
	_title.text = "Weapon customization" if customizing else "Enzyklopädie" if encyclopedia else "Werkstatt" if vehicle_view and _workshop!=&"" else "Fahrzeug" if vehicle_view else "Baulager" if building_view else "Kleidung & Ausrüstung" if wardrobe else "Inventar"
	_error.text = ""
	if shady:
		_tabs.hide()
		var seller: StringName = shady.actor.profile.get("merchant",&"")
		_title.text = str(shady.actor.profile.owner)
		_label(_content,_quote(seller),14)
		if not shady.hours_open or shady.pursued:
			_label(_content,"Der Händler ist fort.",15)
			return
		var peer := multiplayer.get_unique_id()
		var remaining: int = shady.SELL_LIMIT-int(shady.sales.get(peer,0)) if _shady_selling else shady.BUY_LIMIT-int(shady.purchases.get(peer,0))
		var buttons := HBoxContainer.new()
		_content.add_child(buttons)
		_button(buttons,"Kaufen",_show_shady.bind(false))
		_button(buttons,"Verkaufen",_show_shady.bind(true))
		_label(_content,"Heute noch %d Stück" % remaining,14)
		for item in shady.offers:
			if _shady_selling and shady.offers[item].y<=0:
				continue
			var price: int = shady.offers[item].y if _shady_selling else shady.offers[item].x
			var callback: Callable = _sell_drug.bind(item) if _shady_selling else shady.request.bind(&"buy",item)
			_button(_content,"%s · $%d" % [Catalog.item(item).name,price],callback)
			_content.get_child(-1).disabled = remaining<=0 or (gear.inventory.count(item)==0 if _shady_selling else shady.world.market.account(peer).money<price)
		return
	if dealer:
		_tabs.hide()
		_title.text = "Schwarzmarkt · Händler"
		_dealer_preview = DealerPreview.new()
		_dealer_preview.merchant = dealer.merchant
		_title.text = "Schwarzmarkt · "+Merchants.person(dealer.merchant).name
		_content.add_child(_dealer_preview)
		_label(_content,_quote(dealer.merchant),14)
		if not _sale_receipt.is_empty():
			_show_sale_receipt(_sale_receipt)
			return
		var offer: Dictionary = dealer.market.quote(dealer,multiplayer.get_unique_id())
		if offer.count>0:
			var fee := roundi(100.0*(1.0-float(offer.money)/maxi(1,offer.gross)))
			_label(_content,"%d Stück · $%d + %d XP · %d %% Gebühr" % [offer.count,offer.money,offer.xp,fee],15)
			_button(_content,"Deal abschließen",dealer.market.deal.bind(dealer.action))
			_deal_button = _content.get_child(-1) as Button
		else:
			_label(_content,"Der Laderaum enthält keine Beute von dir.",14)
	elif _gun_shop:
		_tabs.hide()
		_title.text = "County Clothing" if boutique else "County Guns"
		var counter: Container = preload("res://clothing_shop_panel.gd").new() if boutique else ShopPanel.new()
		counter.gear = gear
		counter.market = gear.site.get_parent().market
		_content.add_child(counter)
	elif trunk and not wardrobe and not encyclopedia and not building_view and not vehicle_view:
		var van := trunk.get_parent()
		var trade: bool = trunk.is_black_market()
		var home := van.is_in_group("home_box")
		var bag_storage := van.is_in_group("loot_bags") or home
		var own_car: bool = not bag_storage and not trade
		_tabs.visible = own_car
		_title.text = van.title if home else "Beutetasche" if bag_storage else "Schwarzmarkt · Kofferraum" if trade else "Inventar & Fahrzeug"
		var columns: BoxContainer = HBoxContainer.new() if get_viewport_rect().size.x >= 715 else VBoxContainer.new()
		columns.add_theme_constant_override("separation", 20)
		_content.add_child(columns)
		var storage := VBoxContainer.new()
		columns.add_child(storage)
		var site = gear.site
		var held: Node3D = site.held_loot_bag(multiplayer.get_unique_id())
		if bag_storage and not home and not gear.carrying_cargo():
			_button(storage,"Tasche aufnehmen",_take_loot_bag.bind(van,&"take",NodePath()))
		elif not bag_storage and not trade and not trunk.cabin and not gear.carrying_cargo():
			var stowed: Node3D = site.stowed_loot_bag(van.get_path())
			if stowed:
				_button(storage,"Beutetasche herausnehmen",_take_loot_bag.bind(stowed,&"retrieve",van.get_path()))
		if held and trade:
			_button(storage,"Tasche beim Händler leeren",held.request.bind(&"deposit",van.get_path()))
		if held and not bag_storage and not trade and not trunk.cabin and not site.stowed_loot_bag(van.get_path()):
			_button(storage,"Beutetasche verstauen",held.request.bind(&"stow",van.get_path()))
		elif gear.carrying_cargo() and gear.held_item!=&"loot_bag":
			_button(storage, "Verstauen " + Catalog.item(gear.held_item).name, trunk.deposit.bind(gear,-1))
		trunk.measure()
		var help := _label(storage,"Klick räumt um · Ziehen verschiebt · Rechtsklick dreht",12)
		help.modulate = Color("#a9b7b4")
		_storage_grid(storage, "Inventar · Stapel zum Verstauen anklicken", gear.inventory, false)
		if range(5).any(func(place): return _belt_index(place)>=0):
			_belt_slots(storage,true)
		_storage_grid(storage, "%s · Anklicken zum Einstecken" % van.title if home else "Tasche · Anklicken zum Einstecken" if bag_storage else "Handschuhfach · Anklicken zum Einstecken" if trunk.cabin else "Kofferraum · Anklicken zum Einstecken", trunk.inventory, true)
		if trade:
			_label(storage,"Zum Verkaufen mit dem Händler am Fahrerfenster sprechen.",14)
		elif own_car:
			# Rechts daneben gleich der Wagen mit allem, was verbaut ist.
			storage.custom_minimum_size.x = 330
			var panel := CarPanel.new()
			panel.gear = gear
			panel.car = van
			panel.compact = true
			panel.notice = _car_notice
			columns.add_child(panel)
	elif customizing:
		var spec := Catalog.weapon(gear.weapon_id)
		_label(_content, "%s   ·   %d / %d" % [spec.name, gear.loaded, gear.magazine_capacity()], 14)
		_label(_content, Catalog.AMMO[spec.ammo][0], 13)
		for slot in Catalog.SLOT_NAMES:
			_part(slot)
	elif encyclopedia:
		var book := BookPanel.new()
		book.gear = gear
		book.market = gear.site.get_parent().market
		book.inspect_wanted.connect(_show_large)
		_content.add_child(book)
	elif building_view:
		var world: Node3D = gear.site.get_parent()
		var panel := BuildPanel.new()
		panel.furniture = world.furniture
		panel.key = _build_home()
		panel.inside = not panel.key.is_empty() and world.furniture.home_for(multiplayer.get_unique_id())==panel.key
		panel.started = _build_choice
		var house := world.city.get_node_or_null(NodePath(panel.key)) as Node3D if not panel.key.is_empty() else null
		if panel.inside and house and house.has_method("can_remodel") and house.can_remodel():
			panel.remodel = world.open_remodel.bind(panel.key)
		_content.add_child(panel)
	elif vehicle_view:
		var market: Node = gear.site.get_parent().market
		if _workshop!=&"":
			_vehicle = market.workshop_car(_workshop)
		elif not is_instance_valid(_vehicle):
			_vehicle = CarPanel.nearest(gear.player)
		var panel := CarPanel.new()
		panel.gear = gear
		panel.car = _vehicle
		panel.shop = _workshop
		panel.notice = _car_notice
		_content.add_child(panel)
	elif wardrobe:
		var panel := WardrobePanel.new()
		panel.gear = gear
		panel.changed.connect(_populate, CONNECT_DEFERRED)
		_content.add_child(panel)
		if OS.is_debug_build():
			_debug_caliber()
	else:
		var columns: BoxContainer = HBoxContainer.new() if get_viewport_rect().size.x >= 715 else VBoxContainer.new()
		columns.add_theme_constant_override("separation",18)
		_content.add_child(columns)
		var supplies := VBoxContainer.new()
		columns.add_child(supplies)
		_label(supplies, "%d / %d Felder belegt" % [gear.inventory.used_cells(), Inventory.CAPACITY], 14)
		var grid := Grid.new()
		grid.inventory = gear.inventory
		grid.drop_boundary = self
		grid.active = _selection
		grid.selected.connect(_select_item)
		grid.moved.connect(_populate)
		grid.held.connect(gear.hold_slot)
		grid.dropped.connect(_drop_slot)
		supplies.add_child(grid)
		_grids.append(grid)
		var trash := _label(supplies,"Papierkorb · Stapel zum Löschen hierher ziehen",14)
		trash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		trash.custom_minimum_size.y = 36
		trash.add_theme_color_override("font_color",Color("#eea498"))
		grid.trash_target = trash
		grid.trashed.connect(func(index):
			if not gear.busy() and index>=0 and index<gear.inventory.slots.size():
				_selection = -1
				gear.remove_for_transfer(index))
		_details = VBoxContainer.new()
		supplies.add_child(_details)
		_select_item(_selection)
		var profile := VBoxContainer.new()
		profile.size_flags_horizontal = SIZE_EXPAND_FILL
		columns.add_child(profile)
		var figure := HBoxContainer.new()
		figure.add_theme_constant_override("separation",10)
		profile.add_child(figure)
		var preview := CharacterView.new()
		preview.gear = gear
		figure.add_child(preview)
		_belt_slots(figure)
		for slot in Outfits.SLOTS:
			var equipped: StringName = gear.outfit.get(slot,&"")
			var title: String = Outfits.item(equipped).name if equipped != &"" else WardrobePanel.EMPTY[slot]
			_label(profile,"%s · %s" % [Outfits.SLOTS[slot],title],14)
		var health := _label(profile,"Gesundheit · %d" % int(gear.player.health),14)
		health.add_theme_color_override("font_color",Color("#6fe09e") if gear.player.health>30 else Color("#ff6658"))


const BELT := ["Primär","Sekundär","Wurfobjekt","Nahkampf","Medizin"]
const Stims := preload("res://stims.gd")


static func _place_key(place: int) -> String:
	return Bindings.display_name(&"use_medicine") if place==4 else str(place+1)


func _belt_index(place: int) -> int:
	var item: StringName = gear.belt_item(place)
	for index in gear.inventory.slots.size():
		if gear.inventory.slots[index].item==item and Inventory.belted(gear.inventory.slots[index]):
			return index
	return -1


## Plätze 1 bis 4 rechts neben der Figur. Klick zeigt die Waffe unten an, Doppelklick nimmt sie in die Hand.
func _belt_slots(parent: Container, to_trunk := false) -> void:
	var column: Container = HBoxContainer.new() if to_trunk else VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	parent.add_child(column)
	for place in 5:
		var index := _belt_index(place)
		var item: StringName = gear.inventory.slots[index].item if index>=0 else &""
		var spec := Catalog.item(item) if item!=&"" else {}
		var tint: Color = Catalog.rarity_color(int(spec.rarity)) if index>=0 else Color("#3f5254")
		var box := PanelContainer.new()
		box.name = "Platz%d" % (place+1)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#2b3a3d") if index>=0 and index==_selection and not to_trunk else Color("#1f2a2d")
		style.border_color = tint
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		style.set_content_margin_all(6)
		box.add_theme_stylebox_override("panel",style)
		box.custom_minimum_size = Vector2(80,54) if to_trunk else Vector2(168,64)
		column.add_child(box)
		var row: Container = VBoxContainer.new() if to_trunk else HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(row)
		var icon := preload("res://inventory_icon.gd").new()
		icon.item = item
		icon.custom_minimum_size = Vector2(56,36)
		icon.self_modulate.a = 1.0 if index>=0 else 0.0
		row.add_child(icon)
		if to_trunk:
			box.tooltip_text = "%s · %s" % [_place_key(place),str(spec.get("name","leer"))]
		else:
			var words := VBoxContainer.new()
			words.mouse_filter = MOUSE_FILTER_IGNORE
			words.size_flags_horizontal = SIZE_EXPAND_FILL
			words.add_theme_constant_override("separation",0)
			row.add_child(words)
			_label(words,"%s · %s" % [_place_key(place),BELT[place]],11).add_theme_color_override("font_color",Color("#93a5a7"))
			var count: int = gear.inventory.count(item) if index>=0 else 0
			var title := _label(words,str(spec.get("name","leer"))+(" ×%d" % count if count>1 else ""),12)
			title.add_theme_color_override("font_color",tint if index>=0 else Color("#6f8082"))
			title.clip_text = true
			if place<2 and index>=0:
				_label(words,"%d / %d" % [int(gear._weapons[item].get("loaded",0)),gear.inventory.count(Catalog.weapon(item).ammo)],11)
		if index<0:
			continue
		box.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		box.gui_input.connect(func(event: InputEvent):
			if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
				return
			if to_trunk:
				trunk.deposit(gear,index)
			elif event.double_click:
				if place==4:
					if gear.use_medicine(index): close_requested.emit()
				else:
					gear.hold_slot(index)
			else:
				_selection = index
				_populate.call_deferred())
	# Was gerade nirgends hinpasst, darf nicht unsichtbar werden.
	for index in gear.inventory.slots.size():
		var slot: Dictionary = gear.inventory.slots[index]
		if Inventory.belted(slot) and not range(5).any(func(place): return _belt_index(place)==index):
			_button(column,"%s · kein Platz" % Catalog.item(slot.item).name,(func(): trunk.deposit(gear,index)) if to_trunk else _drop_slot.bind(index))


func _storage_grid(parent: Container, title: String,source: Inventory,from_trunk: bool) -> void:
	_label(parent,title,14)
	var grid := Grid.new()
	grid.inventory = Inventory.new()
	grid.inventory.width = source.width
	grid.inventory.height = source.height
	grid.inventory.slots.assign(source.slots.duplicate(true))
	grid.transfer_only = true
	var version: int = trunk.revision
	grid.selected.connect(func(index):
		if from_trunk:
			trunk.unload(grid.inventory.slots[index].cell,version)
		else:
			trunk.deposit(gear,index))
	grid.rearranged.connect(func(index, cell, turned):
		if from_trunk:
			trunk.arrange(grid.inventory.slots[index].cell,cell,turned,version)
		elif gear.inventory.move_slot(index,cell,turned) or not turned and gear.inventory.merge_slot(index,cell):
			gear._refresh()
			_populate())
	parent.add_child(grid)
	_grids.append(grid)


func _process(_delta: float) -> void:
	if visible and trunk and is_instance_valid(gear) and not trunk.accessible(gear.player):
		close_requested.emit()


func _select_item(index: int) -> void:
	_selection = index
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	if index < 0 or index >= gear.inventory.slots.size():
		_label(_details, "Doppelklick: in die Hand · %s: ansehen · %s: ablegen" % [Bindings.display_name(&"inspect_weapon"),Bindings.display_name(&"customize_weapon")], 13)
		return
	var data: Dictionary = gear.inventory.slots[index]
	var item: StringName = data.item
	var spec := Catalog.item(item)
	_label(_details, "%s  ×%d" % [spec.name, data.quantity], 14)
	if data.has("provenance"):
		_label(_details,"Beute Lv. %.1f · %s" % [data.provenance.difficulty,data.provenance.get("title",data.provenance.site)],13)
	var rarity: int = spec.rarity
	var quality := _label(_details, Catalog.RARITY_NAMES[rarity - 1], 12)
	quality.add_theme_color_override("font_color", Catalog.rarity_color(rarity))
	var description := _label(_details, spec.description, 12)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	_details.add_child(row)
	if Catalog.WEAPONS.has(item):
		if gear.equipped and gear.weapon_id == item:
			_button(row, "Wegstecken", gear.set_equipped.bind(false))
		else:
			_button(row, "Ausrüsten", gear.equip_weapon.bind(item))
	else:
		if gear.held_slot() == index:
			_button(row, "Wegstecken", gear.hold_item.bind(&""))
		else:
			_button(row, "Hand", gear.hold_slot.bind(index))
		if VehicleParts.is_part(item):
			_button(row, "Am Auto nutzen", _use_vehicle_part.bind(item))
		if item in Stims.MEDICINE and gear.belt_item(4)!=item:
			_button(row,"Auf Taste %s legen" % Bindings.display_name(&"use_medicine"),func():
				gear._picks[2] = item
				gear._refresh())
		if item in Stims.MEDICINE:
			_button(row,"Benutzen",func():
				if gear.use_medicine(index): close_requested.emit())
		if item==&"blunt":
			_button(row,"Anzünden",_light_blunt.bind(index))
	_button(row, "Ansehen (%s)" % Bindings.display_name(&"inspect_weapon"), inspect)
	_button(row, "Ablegen (%s)" % Bindings.display_name(&"customize_weapon"), drop_selected)
	if Inventory.belted(data):
		_button(row,"In den Rucksack",gear.unequip_slot.bind(int(data.belt)))
	elif data.size.x != data.size.y:
		_button(row, "Drehen", _rotate_selected)


func _light_blunt(index: int) -> void:
	if gear.light_blunt(index):
		close_requested.emit()


func drop_selected() -> void:
	var index: int = _selection if _selection >= 0 else gear.held_slot()
	_drop_slot(index)


func _drop_slot(index: int) -> void:
	if index < 0:
		return
	_selection = -1
	gear.discard(index)


func _rotate_selected() -> void:
	var data: Dictionary = gear.inventory.slots[_selection]
	if gear.inventory.move_slot(_selection, data.cell, true):
		_populate()
	else:
		_error.text = "Hier fehlt Platz zum Drehen."


func _use_vehicle_part(item: StringName) -> void:
	_error.text = gear.request_vehicle_service(item)


func _outfit_rows() -> void:
	for slot in Outfits.SLOTS:
		_label(_content, Outfits.SLOTS[slot], 17)
		var item: StringName = gear.outfit.get(slot,&"")
		if item != &"":
			var equipped := HBoxContainer.new()
			_content.add_child(equipped)
			_add_icon(equipped, item)
			_expand_label(_label(equipped, Outfits.item(item).name, 15))
			_button(equipped, "Ausziehen", gear.remove_outfit_item.bind(slot))
		else:
			_label(_content, "Nackt" if slot == &"shirt" else "Leer", 14)
		for entry in gear.inventory.slots:
			if Outfits.item(entry.item).get("slot") != slot:
				continue
			var row := HBoxContainer.new()
			_content.add_child(row)
			_add_icon(row, entry.item)
			_expand_label(_label(row, Outfits.item(entry.item).name, 15))
			_button(row, "Anziehen", gear.wear.bind(entry.item))
	var vest: StringName = gear.outfit[&"vest"]
	if vest != &"" and not Outfits.item(vest).has("air"):
		var data := Outfits.item(vest)
		_label(_content, "Schutz der getragenen Weste", 16)
		for index in Outfits.AMMO_GROUPS.size():
			_label(_content, "%s  ·  %d%%" % [Outfits.AMMO_GROUPS[index], roundi(data.protection[index] * 100.0)], 14)
		_label(_content, "Bewegungstempo  ·  %d%%" % roundi(data.speed * 100.0), 14)
	if OS.is_debug_build():
		_label(_content, "Testkaliber für F4", 14)
		var select := OptionButton.new()
		var calibers := Catalog.AMMO.keys()
		for index in calibers.size():
			select.add_item(Catalog.AMMO[calibers[index]][0])
			if calibers[index] == gear.test_caliber:
				select.select(index)
		select.item_selected.connect(func(index: int): gear.test_caliber = calibers[index])
		_content.add_child(select)


func _debug_caliber() -> void:
	_label(_content, "Testkaliber für F4", 14)
	var select := OptionButton.new()
	var calibers := Catalog.AMMO.keys()
	for index in calibers.size():
		select.add_item(Catalog.AMMO[calibers[index]][0])
		if calibers[index] == gear.test_caliber:
			select.select(index)
	select.item_selected.connect(func(index: int): gear.test_caliber = calibers[index])
	_content.add_child(select)


func _add_icon(row: Container, item: StringName) -> void:
	var icon := Icon.new()
	icon.item = item
	row.add_child(icon)


func _expand_label(label: Label) -> void:
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = label.text


func _button(parent: Container, caption: String, on_press: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(on_press)
	parent.add_child(button)


func _part(id: StringName) -> void:
	var row := VBoxContainer.new()
	_content.add_child(row)
	_label(row, Catalog.SLOT_NAMES[id], 17)
	var installed: StringName = gear.attachments[id]
	var options := Catalog.choices(gear.weapon_id, id)
	if options.is_empty():
		_label(row, "Fixed", 13)
		return
	if installed != &"":
		var remove := Button.new()
		remove.text = "Remove " + Catalog.item(installed).name
		remove.pressed.connect(_change_part.bind(id, &""))
		row.add_child(remove)
	for choice in options:
		if choice == installed:
			continue
		var button := Button.new()
		var available: bool = gear.inventory.count(choice) > 0
		button.text = ("Install " if available else "Missing: ") + Catalog.item(choice).name
		button.tooltip_text = Catalog.part_description(choice)
		button.disabled = not available
		button.pressed.connect(_change_part.bind(id, choice))
		row.add_child(button)


func _change_part(id: StringName, part: StringName) -> void:
	var message: String = gear.change_part(id, part)
	_error.text = message


func _label(parent: Container, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
