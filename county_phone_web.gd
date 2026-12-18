extends VBoxContainer

const CountyMap := preload("res://county_map.gd")
const KIND_NAMES := {"house":"Einfamilienhaus", "terrace":"Reihenhaus", "villa":"Villa"}

var world: Node3D
var _tabs := TabContainer.new()
var _map: CountyMap
var _list := OptionButton.new()
var _details := Label.new()
var _buy := Button.new()
var _selected := ""
var _listing_keys: Array[String] = []


func setup(host: Node3D, phone: Control) -> void:
	world = host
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
	_buy.pressed.connect(func(): world.purchase_home(_selected))
	estates.add_child(_buy)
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
	_tabs.current_tab = 0


func go_back() -> bool:
	if _tabs.current_tab == 0:
		return false
	_tabs.current_tab = 0
	return true


func refresh() -> void:
	var available: Array[String] = []
	for key: String in world.city.estate_listings:
		if not world.property_owners.has(key):
			available.append(key)
	if available != _listing_keys or _list.item_count == 0:
		_listing_keys = available
		_list.clear()
		_list.add_item("Haus auf der Karte oder in der Liste auswählen")
		_list.set_item_metadata(0,"")
		for key in _listing_keys:
			var site: Node3D = world.city.estate_listings[key]
			_list.add_item("%s · $%d" % [site.profile.title,world._property_price(site)])
			_list.set_item_metadata(_list.item_count - 1,key)
	_list.select(0)
	if _selected in _listing_keys:
		_list.select(_listing_keys.find(_selected) + 1)
	_map.selected_estate = _selected
	_buy.disabled = true
	_buy.text = "Haus kaufen"
	if _selected.is_empty():
		_details.text = "%d Häuser verfügbar" % _listing_keys.size()
		return
	if world.property_owners.has(_selected):
		_details.text = "Verkauft an %s" % world.property_owners[_selected].name
		return
	var house: Node3D = world.city.estate_listings.get(_selected)
	if not is_instance_valid(house):
		return
	var peer := multiplayer.get_unique_id()
	var player: Node3D = world.players.get_node_or_null(str(peer))
	var price: int = world._property_price(house)
	var balance: int = world.market.account(peer).money
	var eligible: bool = is_instance_valid(player) and player.health > 0 and not player.appearance.is_empty() and not world.crime.masked(peer) and world.crime.wanted(peer) == 0
	_details.text = "%s · %s · %d m² Grundfläche\nGuthaben: $%d" % [house.profile.title,
		KIND_NAMES[house.get_meta("kind")],roundi(house.footprint.x * house.footprint.y),balance]
	_buy.text = "Haus kaufen · $%d" % price
	_buy.disabled = not eligible or balance < price
	if not eligible:
		_buy.tooltip_text = "Du brauchst ein Profil, darfst keine Maske tragen und darfst nicht gesucht werden."
	elif balance < price:
		_buy.tooltip_text = "Nicht genug Guthaben."
	else:
		_buy.tooltip_text = ""


func _select(key: String) -> void:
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
