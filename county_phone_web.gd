extends VBoxContainer

const CountyMap := preload("res://county_map.gd")
const KIND_NAMES := {"house":"Einfamilienhaus", "terrace":"Reihenhaus", "villa":"Villa", "stash":"Stash-Haus", "apartment":"Wohnung","plot":"Grundstück"}

var world: Node3D
var _tabs := TabContainer.new()
var _map: CountyMap
var _list := OptionButton.new()
var _details := Label.new()
var _buy := Button.new()
var _selected := ""
var _listing_keys: Array[String] = []
var _editor := ScrollContainer.new()
var _title := LineEdit.new()
var _plant := VBoxContainer.new()
var _stats := Label.new()
var _grow := Button.new()
var _lab := Button.new()
var _supplies := Button.new()
var _steal := Button.new()
var _deliver := Button.new()
var _courier := Button.new()
var _risk := Label.new()
var _cancel := Button.new()
var _editing := false
var _phone: Control


func setup(host: Node3D, phone: Control) -> void:
	world = host
	_phone = phone
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_tabs)
	var start := _tab("Start")
	_heading(start,"County Web")
	_link(start,"County Estates",func(): _tabs.current_tab = 1)
	_link(start,"Dienste",func(): _tabs.current_tab = 2)
	var estates := _tab("County Estates")
	_map = CountyMap.new()
	_map.world = world
	_map.configure_estates()
	_map.custom_minimum_size.y = 175
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.estate_picked.connect(_select)
	estates.add_child(_map)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(index): _select(str(_list.get_item_metadata(index))))
	estates.add_child(_list)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.custom_minimum_size.y = 36
	estates.add_child(_details)
	_buy.text = "Haus kaufen"
	_buy.pressed.connect(_choose)
	estates.add_child(_buy)
	_build_editor(estates)
	var guide := _tab("Dienste")
	_heading(guide,"County Dienste")
	_link(guide,"Karten und Fahrpläne",phone._show_app)
	_link(guide,"Kontakte",phone._show_contacts)
	_link(guide,"Möbel und Lieferung",phone._show_store)
	_tabs.tab_changed.connect(func(index):
		if index == 1:
			refresh()
	)
	refresh()


func open() -> void:
	_editing = false
	_tabs.current_tab = 0


func open_estates() -> void:
	_tabs.current_tab = 1
	refresh()


func _choose() -> void:
	if not world.property_owners.has(_selected):
		world.purchase_home(_selected)
	elif world.furniture.can_order(multiplayer.get_unique_id(),_selected):
		_editing = true
		_title.text = _address(_selected)
		_editor.scroll_vertical = 0
		refresh()


func _address(key: String) -> String:
	return world.property_owners.get(key,{}).get("title",world.city.estate_listings[key].profile.title)


func _build_editor(parent: Control) -> void:
	parent.add_child(_editor)
	_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	_editor.add_child(content)
	var row := HBoxContainer.new()
	content.add_child(row)
	_title.max_length = 28
	_title.placeholder_text = "Name der Immobilie"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_title)
	_link(row,"Speichern",func():world.business.request(_selected,"rename",_title.text))
	_link(content,"Möbel bestellen",func():_phone._show_store(_selected))
	content.add_child(_plant)
	_plant.add_theme_constant_override("separation",7)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats.add_theme_color_override("font_color",Color("#aee7dc"))
	_plant.add_child(_stats)
	var equipment := HBoxContainer.new()
	_plant.add_child(equipment)
	for button in [_grow,_lab]:
		equipment.add_child(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 36
	_grow.pressed.connect(func():world.business.request(_selected,"install","grow"))
	_lab.pressed.connect(func():world.business.request(_selected,"install","lab"))
	for button in [_supplies,_steal,_deliver,_courier,_cancel]:
		button.custom_minimum_size.y = 36
		_plant.add_child(button)
	_risk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_risk.add_theme_color_override("font_color",Color("#ffcf88"))
	_plant.add_child(_risk)
	_courier.pressed.connect(func():world.business.request(_selected,"courier"))
	_supplies.pressed.connect(func():world.business.request(_selected,"buy"))
	_steal.text = "Vorräte stehlen · %d Min." % world.business.RESUPPLY_MINUTES
	_steal.pressed.connect(func():world.business.request(_selected,"steal"))
	_deliver.pressed.connect(func():world.business.request(_selected,"deliver"))
	_cancel.text = "Auftrag abbrechen"
	_cancel.pressed.connect(func():world.business.request(_selected,"cancel"))
	_link(content,"Zurück zur Übersicht",go_back)


func _refresh_editor(peer: int, site: Node3D, balance: int) -> void:
	_details.text = "%s   ·   $%d" % [_address(_selected),balance]
	_plant.visible = site.has_meta("stash_tier")
	if not _plant.visible:
		return
	var owner: Dictionary = world.property_owners[_selected]
	var equipment: Array = owner.get("equipment",[])
	var stats: Dictionary = world.business.status(owner)
	var job: Dictionary = world.business.jobs.get(peer,{})
	var tier: int = site.get_meta("stash_tier")
	var names := PackedStringArray()
	for id in equipment:
		names.append(world.business.Equipment[id][0])
	var info := "Anlage bestellen, dann Vorräte kaufen oder stehlen."
	if not job.is_empty():
		info = world.business.countdown(job)+" · "+str(job.label)+" · "+_address(job.key)
	elif owner.has("courier"):
		info = "Kurier gebucht · Abrechnung nach Ankunft."
	elif stats.stock>=100:
		info = "Kurier buchen oder im Lagerhaus selbst liefern."
	elif not equipment.is_empty() and stats.active==0:
		info = "Produktion pausiert · Personal am Lager-PC zuweisen."
	elif not equipment.is_empty():
		info = "Vorräte fehlen" if stats.supplies==0 else "Produktion läuft · %d Einheiten/min" % (10*stats.active)
	_stats.text = "Produktion   %d/%d   %s\nWare  %d %%   ·   Vorräte  %d %%\n%s" % [equipment.size(),tier," + ".join(names),stats.stock,stats.supplies,info]
	for kind in ["grow","lab"]:
		var button := _grow if kind=="grow" else _lab
		var spec: Array = world.business.Equipment[kind]
		button.text = "%s · $%d" % [spec[0],spec[1]]
		button.tooltip_text = "Pro Arbeitskraft 10 Einheiten/min (max. 3) · $%d pro Einheit" % spec[2]
		button.disabled = not job.is_empty() or equipment.size()>=tier or balance<spec[1]
	var cost: int = (100-stats.supplies)*world.business.SUPPLY_COST
	_supplies.text = "Vorräte auffüllen · $%d" % cost
	_steal.disabled = equipment.is_empty() or cost==0 or not job.is_empty()
	_supplies.disabled = _steal.disabled or balance<cost
	_deliver.text = "Lieferung starten · %d Min. · $%d" % [world.business.DELIVERY_MINUTES,stats.value]
	_courier.text = world.business.courier_label(owner)
	_risk.text = world.business.courier_info(owner)
	_courier.disabled = stats.stock<world.business.CAPACITY or not job.is_empty() or owner.has("courier")
	_deliver.disabled = _courier.disabled or world.furniture.home_for(peer)!=_selected
	_cancel.visible = job.get("key","")==_selected


func go_back() -> bool:
	if _editing and _tabs.current_tab==1:
		_editing = false
		refresh()
		return true
	if _tabs.current_tab == 0:
		return false
	_tabs.current_tab = 0
	return true


func refresh() -> void:
	var peer := multiplayer.get_unique_id()
	var available: Array[String] = []
	for key in world.property_owners:
		if world.city.estate_listings.has(key) and world.furniture.can_order(peer,key):
			available.append(key)
	for key: String in world.city.estate_listings:
		if not world.property_owners.has(key):
			available.append(key)
	if available != _listing_keys or _list.item_count == 0:
		_listing_keys = available
		_list.clear()
		_list.add_item("Haus auf der Karte oder in der Liste auswählen")
		_list.set_item_metadata(0,"")
		for key in _listing_keys:
			_list.add_item("")
			_list.set_item_metadata(_list.item_count - 1,key)
	if _editing and not world.furniture.can_order(peer,_selected):
		_editing = false
	if _selected not in available:
		_selected = ""
		_editing = false
	for i in available.size():
		var key := available[i]
		var site: Node3D = world.city.estate_listings[key]
		var prefix := "Eigentum" if world.property_owners.has(key) else "Stash" if site.has_meta("stash_tier") else "Bauland" if site.has_meta("plot") else "Haus"
		var text := "%s · %s" % [prefix,_address(key)]
		if not world.property_owners.has(key):
			text += " · $%d" % world._property_price(site)
		if site.has_meta("stash_tier"):
			text += " · Nr. %02d" % (world.city.stash_sites.find(site)+1)
		_list.set_item_text(i+1,text)
	_map.visible = not _editing
	_list.visible = not _editing
	_buy.visible = not _editing
	_editor.visible = _editing
	if _editing:
		_refresh_editor(peer,world.city.estate_listings[_selected],world.market.account(peer).money)
		return
	_list.select(0)
	if _selected in _listing_keys:
		_list.select(_listing_keys.find(_selected) + 1)
	_map.selected_estate = _selected
	_buy.disabled = true
	_buy.text = "Haus kaufen"
	if _selected.is_empty():
		_details.text = "Grün · Häuser     Violett · Stash-Häuser     Gold · Eigentum"
		return
	if world.property_owners.has(_selected):
		_details.text = "%s · Dein Eigentum" % _address(_selected)
		_buy.text = "Bearbeiten"
		_buy.tooltip_text = ""
		_buy.disabled = false
		return
	var house: Node3D = world.city.estate_listings.get(_selected)
	if not is_instance_valid(house):
		return
	var player: Node3D = world.players.get_node_or_null(str(peer))
	var price: int = world._property_price(house)
	var balance: int = world.market.account(peer).money
	var eligible: bool = is_instance_valid(player) and player.health > 0 and not player.appearance.is_empty() and not world.crime.masked(peer) and world.crime.wanted(peer) == 0
	_details.text = "%s · %s · %d m² Grundfläche\nGuthaben: $%d" % [house.profile.title,
		KIND_NAMES[house.get_meta("kind")],roundi(house.footprint.x * house.footprint.y),balance]
	if house.has_meta("stash_tier"):
		_details.text += " · %d Anlagenplätze · Übergabe leer" % house.get_meta("stash_tier")
	_buy.text = "Kaufen · $%d" % price
	_buy.disabled = not eligible or balance < price
	if not eligible:
		_buy.tooltip_text = "Du brauchst ein Profil, darfst keine Maske tragen und darfst nicht gesucht werden."
	elif balance < price:
		_buy.tooltip_text = "Nicht genug Guthaben."
	else:
		_buy.tooltip_text = ""


func _select(key: String) -> void:
	_editing = false
	_selected = key
	refresh()


func _tab(label: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = label
	page.add_theme_constant_override("separation",8)
	_tabs.add_child(page)
	return page


func _heading(parent: Control, heading: String) -> void:
	var label := Label.new()
	label.text = heading
	label.add_theme_font_size_override("font_size",24)
	parent.add_child(label)


func _link(parent: Control, label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 36
	button.pressed.connect(action)
	parent.add_child(button)
