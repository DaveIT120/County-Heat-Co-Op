extends Node3D

const HEIST_PATH := "res://heist_central/heist_central.gd"
const PORT := 7000
const MAX_PLAYERS := 3
const PLAYER := preload("res://player.tscn")
const Bindings := preload("res://keybindings.gd")
const ServiceDialog := preload("res://vehicle_service_dialog.gd")
const CountyMap := preload("res://county_map.gd")
const CountyClock := preload("res://county_clock.gd")
const Population := preload("res://county_population.gd")
const CountyCrime := preload("res://county_crime.gd")
const CountySecurity := preload("res://county_security.gd")
const CountyLockDialog := preload("res://county_lock_dialog.gd")
const CountyMarket := preload("res://county_market.gd")

const Checkpoint := preload("res://county_checkpoint.gd")
const Profiles := preload("res://county_profiles.gd")
var profiles := Profiles.new()
var _guest_profiles := {}
var _guest_slots := {}
var _guest_keys := {}
var _pending_saves := {}
var _guest_saves := {}
var home := preload("res://county_start_menu.gd").new()
var keypad := preload("res://bank_keypad.gd").new()
var cables := preload("res://cable_dialog.gd").new()
var in_game := false
var lobby_start := Button.new()
var lobby_back := Button.new()
var lobby_save := OptionButton.new()
var local_ips := Label.new()
var save_status := Label.new()
var save_request := 0
var saving := false
var _ready_peers := {}
var _motion_targets := PackedInt32Array()
var motion_peer := 0
var _link_started_ms := -1
var _last_rtt_ms := 0
## Aktueller Spielstand (Kampagne). Zuneigung und Heist-Fortschritt gehören zu ihm, nicht zum Rechner.
var run_id := ""
var run_name := ""
## Hat der Spieler seinem Spielstand schon einen Namen gegeben? Sonst fragt das erste Speichern danach.
var run_named := false
## Letzter manuell gespeicherter Punkt. Seine automatische Kopie wird alle 15 Minuten überschrieben (county_checkpoint.gd: auto_file).
var save_base := ""
const AUTOSAVE_SECONDS := 900.0
var _auto_left := AUTOSAVE_SECONDS
var _saving_auto := false
var save_list := preload("res://county_save_list.gd").new()
var online := preload("res://online_rooms.gd").new()
var lobby_box := preload("res://online_lobby.gd").new()
const Version := preload("res://game_version.gd")
var _refused := ""


var _active_panel: Control
var service_dialog: ServiceDialog
## Große Lackierung für Autos und Waffen.
var paint_view: Control
var _paint_done := false
var mod_garage: Node3D
var workshop: Node3D
var collectors: Node3D
## Fallen gelassene Sachen nach dem Tod und der Totenkopf auf der Karte.
var remains: Node3D
const Book := preload("res://encyclopedia.gd")
var bestiary := preload("res://county_bestiary.gd").new()
var cries := preload("res://county_cries.gd").new()
var diving := preload("res://county_diving.gd").new()
var minimap: CountyMap
var world_map: CountyMap
var clock: CountyClock
var population: Population
var crime: CountyCrime
var security: CountySecurity
var market: CountyMarket
var waypoints: Node3D
var transit: Node3D
var train_view := false
var phone: Control
var military_base: Node3D
var heist: Node3D
var groups := preload("res://county_groups.gd").new()
var casino: Node
var taxi: Node3D
var lighting: Node3D
var loadouts: Node
var fires: Node3D
var gore: Node3D
var traffic_stops: Node3D
var races: Node3D
var police_moves: Node3D
var resting: Node3D
var home_use: Node3D
var ordnance: Node3D
var laser: Node3D
var locks: Node3D
var secret: Node3D
## Besondere Figuren (county_extras.gd) und Aufträge mit Kontakten (county_quests.gd)
var extras: Node3D
var quests: Node3D
## Viertel und wem sie gehören: county_gangs.gd
var gangs: Node3D
## Zivilisten mit Eigenheiten: county_characters.gd
var villains: Node3D
var guests: Node3D
var characters: Node3D
## Spieler als Ragdoll: county_tumble.gd
var tumble: Node3D
var tanks: Node3D
var plan_editor: PanelContainer
var power: Node3D
var voice: Node
var voice_menu: Control
var stims: Node
var hideout: Node3D
var hospital_panel: Control
var sleep_picker: Control
var wounds: Node3D
var storage: Node3D
var execution: Node3D
var cover: Node
var world_xp: Node
var alleys: Node3D
var events: Node3D
var vents: Node3D
var fbi: Node3D
var undercity: Node3D
var canals: Node3D
var facility: Node3D
var kuro: Node3D
var plots: Node3D
var staff: Node3D
var fuel_stations: Node3D
var raids: Node3D
var home_tech: Node3D
var home_panel: PanelContainer
var web_tv: Node3D
var shove: Node3D
var tv_panel: PanelContainer
var climbing: Node3D
var under_guide: Node3D
var knockout: Node
var tipoff: Node
var brawl: Node
var starter: Node3D
var intro: Node3D
var street_cops: Node
var bodies: Node3D
var lock_dialog: CountyLockDialog
var property_panel: PanelContainer
var _property_text: Label
var _buy_property := Button.new()
var furniture := preload("res://county_furniture.gd").new()
var _selected_property: Node3D
var property_owners := {}
var terminal := preload("res://stash_terminal.gd").new()
var business := preload("res://county_business.gd").new()
var bar := preload("res://county_underground_bar.gd").new()
var car_manager: Control
var _property_from_map := false
var _hud_tick := 0.0
var city: Node3D

@onready var players: Node3D = $Players
@onready var menu: Control = $Interface/Menu
@onready var chat := $Interface/CheatChat
@onready var address: LineEdit = $Interface/Menu/Fields/Address
@onready var status: Label = $Interface/Menu/Fields/Status
@onready var host_button: Button = $Interface/Menu/Fields/Actions/Host
@onready var join_button: Button = $Interface/Menu/Fields/Actions/Join
@onready var leave_button: Button = $Interface/Menu/Fields/Actions/Leave
@onready var pause_menu: Control = $Interface/Pause
@onready var settings_menu: Control = $Interface/Settings
@onready var binding_menu: Control = $Interface/Bindings
@onready var hint: Label = $Interface/Hint
@onready var field_site: Node3D = $FieldSite
@onready var field_menu: Control = $Interface/FieldMenu


func _ready() -> void:
	profiles.load_profiles()
	preload("res://county_audio_settings.gd").setup($Interface/Settings/Fields)
	preload("res://county_display_settings.gd").setup($Interface/Settings/Fields)
	preload("res://county_play_settings.gd").setup($Interface/Settings/Fields)
	city = $Landscape.get_node("City")
	bar.name = "UndergroundBar"
	add_child(bar)
	bar.build(self)
	add_child(furniture)
	loadouts = preload("res://loadouts.gd").new()
	loadouts.setup(self)
	add_child(loadouts)
	furniture.world = self
	business.name = "CountyBusiness"
	business.world = self
	add_child(business)
	clock = CountyClock.new()
	clock.name = "CountyClock"
	clock.add_to_group("county_clock")
	add_child(clock)
	clock.sunlight.light_cull_mask &= ~preload("res://underground_bar_config.gd").LIGHT_LAYER
	$Landscape/StreetFurniture.clock = clock
	population = Population.new()
	population.name = "CountyPopulation"
	add_child(population)
	population.build(self,$Landscape,city,clock)
	crime = CountyCrime.new()
	crime.name = "CountyCrime"
	crime.world = self
	add_child(crime)
	security = CountySecurity.new()
	security.name = "CountySecurity"
	security.world = self
	add_child(security)
	lighting = preload("res://county_lighting.gd").new()
	lighting.name = "Lighting"
	add_child(lighting)
	lighting.setup(self)
	gore = preload("res://county_gore.gd").new()
	gore.name = "Gore"
	add_child(gore)
	gore.setup(self)
	execution = preload("res://county_execution.gd").new()
	execution.name = "Execution"
	add_child(execution)
	execution.setup(self)
	cover = preload("res://county_cover.gd").new()
	cover.name = "Cover"
	add_child(cover)
	cover.setup(self)
	knockout = preload("res://county_knockout.gd").new()
	knockout.name = "Knockout"
	add_child(knockout)
	knockout.setup(self)
	tipoff = preload("res://county_tipoff.gd").new()
	tipoff.name = "Tipoff"
	add_child(tipoff)
	tipoff.setup(self)
	brawl = preload("res://county_brawl.gd").new()
	brawl.name = "Brawl"
	add_child(brawl)
	brawl.setup(self)
	starter = preload("res://county_starter.gd").new()
	add_child(starter)
	starter.setup(self)
	intro = preload("res://county_intro.gd").new()
	add_child(intro)
	intro.setup(self)
	street_cops = preload("res://street_cops.gd").new()
	street_cops.name = "StreetCops"
	add_child(street_cops)
	bodies = preload("res://county_bodies.gd").new()
	bodies.name = "Bodies"
	add_child(bodies)
	bodies.setup(self)
	wounds = preload("res://county_wounds.gd").new()
	wounds.name = "Wounds"
	add_child(wounds)
	wounds.setup(self)
	traffic_stops = preload("res://county_traffic_stop.gd").new()
	traffic_stops.name = "TrafficStops"
	add_child(traffic_stops)
	traffic_stops.setup(self)
	stims = preload("res://stims.gd").new()
	add_child(stims)
	stims.setup(self)
	hideout = preload("res://hideout.gd").new()
	add_child(hideout)
	hideout.setup(self)
	voice = preload("res://voice_chat.gd").new()
	add_child(voice)
	power = preload("res://county_power.gd").new()
	add_child(power)
	power.setup(self)
	extras = preload("res://county_extras.gd").new()
	add_child(extras)
	extras.setup(self)
	characters = preload("res://county_characters.gd").new()
	add_child(characters)
	characters.setup(self)
	villains = preload("res://county_villains.gd").new()
	add_child(villains)
	villains.setup(self)
	guests = preload("res://house_guests.gd").new()
	add_child(guests)
	guests.setup(self)
	gangs = preload("res://county_gangs.gd").new()
	add_child(gangs)
	street_cops.setup(self)
	gangs.setup(self)
	quests = preload("res://county_quests.gd").new()
	add_child(quests)
	quests.setup(self)
	world_xp = preload("res://county_world_xp.gd").new()
	add_child(world_xp)
	world_xp.setup(self)
	alleys = preload("res://county_alleys.gd").new()
	add_child(alleys)
	alleys.setup(self)
	events = preload("res://county_events.gd").new()
	add_child(events)
	events.setup(self)
	undercity = preload("res://county_undercity.gd").new()
	add_child(undercity)
	undercity.setup(self)
	canals = preload("res://county_canals.gd").new()
	add_child(canals)
	canals.setup(self)
	facility = preload("res://facility/facility.gd").new()
	add_child(facility)
	facility.setup(self)
	kuro = preload("res://kuro_life.gd").new()
	add_child(kuro)
	kuro.setup(self)
	plots = preload("res://plots.gd").new()
	add_child(plots)
	plots.setup(self)
	fuel_stations = preload("res://fuel_stations.gd").new()
	add_child(fuel_stations)
	fuel_stations.setup(self)
	home_tech = preload("res://home_tech.gd").new()
	add_child(home_tech)
	home_tech.setup(self)
	staff = preload("res://home_staff.gd").new()
	add_child(staff)
	staff.setup(self)
	raids = preload("res://home_raids.gd").new()
	add_child(raids)
	raids.setup(self)
	home_panel = preload("res://home_panel.gd").new()
	$Interface.add_child(home_panel)
	home_panel.setup(self,$Interface)
	shove = preload("res://gun_shove.gd").new()
	add_child(shove)
	shove.setup(self)
	web_tv = preload("res://web_tv.gd").new()
	add_child(web_tv)
	web_tv.setup(self)
	tv_panel = preload("res://tv_panel.gd").new()
	$Interface.add_child(tv_panel)
	tv_panel.setup(self)
	climbing = preload("res://climbing.gd").new()
	add_child(climbing)
	climbing.setup(self)
	under_guide = preload("res://under_guide.gd").new()
	add_child(under_guide)
	under_guide.setup(self)
	vents = preload("res://county_vents.gd").new()
	add_child(vents)
	vents.setup(self)
	fbi = preload("res://county_fbi.gd").new()
	add_child(fbi)
	fbi.setup(self)
	tumble = preload("res://county_tumble.gd").new()
	add_child(tumble)
	tumble.setup(self)
	fires = preload("res://county_fires.gd").new()
	fires.setup(self)
	add_child(fires)
	ordnance = preload("res://county_ordnance.gd").new()
	add_child(ordnance)
	ordnance.setup(self)
	laser = preload("res://laser_beam.gd").new()
	add_child(laser)
	laser.setup(self)
	locks = preload("res://county_locks.gd").new()
	add_child(locks)
	locks.setup(self)
	secret = preload("res://secret_agent.gd").new()
	add_child(secret)
	secret.setup(self)
	tanks = preload("res://county_tanks.gd").new()
	add_child(tanks)
	tanks.setup(self)
	home_use = preload("res://home_use.gd").new()
	add_child(home_use)
	home_use.setup(self)
	plan_editor = preload("res://plan_editor.gd").new()
	$Interface.add_child(plan_editor)
	plan_editor.set_anchors_preset(Control.PRESET_CENTER)
	plan_editor.hide()
	plan_editor.close_requested.connect(func(): _show_panel(null))
	resting = preload("res://resting.gd").new()
	add_child(resting)
	resting.setup(self)
	sleep_picker = resting.build_picker($Interface)
	police_moves = preload("res://police_moves.gd").new()
	add_child(police_moves)
	police_moves.setup(self)
	races = preload("res://street_race.gd").new()
	add_child(races)
	races.setup(self)
	storage = preload("res://county_body_storage.gd").new()
	storage.name = "BodyStorage"
	add_child(storage)
	storage.setup(self)
	market = CountyMarket.new()
	market.name = "CountyMarket"
	add_child(market)
	market.setup(self)
	mod_garage = preload("res://mod_garage.gd").new()
	mod_garage.name = "ModGarage"
	add_child(mod_garage)
	mod_garage.setup(self)
	workshop = preload("res://workshop_service.gd").new()
	workshop.name = "Workshop"
	add_child(workshop)
	workshop.setup(self)
	collectors = preload("res://collectors.gd").new()
	collectors.name = "Collectors"
	add_child(collectors)
	collectors.setup(self)
	cries.name = "Cries"
	add_child(cries)
	cries.setup(self)
	diving.name = "Diving"
	add_child(diving)
	diving.setup(self)
	bestiary.name = "Bestiary"
	add_child(bestiary)
	bestiary.setup(self)
	remains = preload("res://county_remains.gd").new()
	remains.name = "Remains"
	add_child(remains)
	remains.setup(self)
	military_base = preload("res://county_military_base.gd").new()
	military_base.name = "MilitaryBase"
	add_child(military_base)
	military_base.setup(self)
	if ResourceLoader.exists(HEIST_PATH):
		heist = load(HEIST_PATH).new()
		heist.name = "HeistCentral"
		add_child(heist)
		heist.setup(self)
	var chase := preload("res://chase_music.gd").new()
	chase.name = "ChaseMusic"
	add_child(chase)
	chase.setup(self)
	casino = preload("res://county_casino.gd").new()
	casino.name = "CountyCasino"
	add_child(casino)
	casino.setup(self,$Interface)
	taxi = preload("res://county_taxi.gd").new()
	taxi.name = "CountyTaxi"
	add_child(taxi)
	taxi.setup(self,$Interface)
	transit = preload("res://county_transit.gd").new()
	transit.name = "CountyTransit"
	add_child(transit)
	transit.setup(self)
	terminal.world = self
	$Interface.add_child(terminal)
	phone = preload("res://county_phone.gd").new()
	phone.world = self
	$Interface.add_child(phone)
	phone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	waypoints = preload("res://county_waypoints.gd").new()
	waypoints.world = self
	add_child(waypoints)
	lock_dialog = CountyLockDialog.new()
	lock_dialog.security = security
	$Interface.add_child(lock_dialog)
	_create_property_panel()
	service_dialog = ServiceDialog.new()
	$Interface.add_child(service_dialog)
	service_dialog.completed.connect(_finish_service_dialog)
	service_dialog.cancelled.connect(_show_panel.bind(null))
	service_dialog.stopped_early.connect(func(item: StringName, level: float):
		var gear: Node = service_dialog.gear
		if is_instance_valid(gear) and is_instance_valid(gear.service_car):
			gear.service_car.request_service(item,-1,level))
	paint_view = preload("res://paint_view.gd").new()
	$Interface.add_child(paint_view)
	paint_view.closed.connect(_show_panel.bind(null))
	paint_view.finished.connect(_paint_finished)
	paint_view.styled.connect(func(id: StringName, base: String, job: Dictionary):
		_paint_done = true
		_show_panel(null)
		market.style_clothing(id,base,job))
	minimap = CountyMap.new()
	minimap.world = self
	$Interface.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -212.0
	minimap.offset_right = -20.0
	minimap.offset_top = 18.0
	minimap.offset_bottom = 210.0
	world_map = CountyMap.new()
	world_map.world = self
	world_map.expanded = true
	$Interface.add_child(world_map)
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$Interface.move_child(property_panel,-1)
	# Simulationsweite: weit entfernte Figuren und Fahrzeuge rechnen seltener (sim_lod.gd).
	add_child(preload("res://sim_lod.gd").new())
	add_child(preload("res://tire_marks.gd").new())
	var fps_counter := preload("res://fps_counter.gd").new()
	fps_counter.name = "FPSCounter"
	$Interface.add_child(fps_counter)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.peer_connected.connect(_configure_link)
	multiplayer.server_disconnected.connect(_server_disconnected)
	# Vor dem ersten Funkspruch tauschen beide Seiten ihre Version aus (game_version.gd).
	var api := multiplayer as SceneMultiplayer
	api.auth_callback = _check_version
	api.auth_timeout = 10.0
	api.peer_authenticating.connect(func(id: int): api.send_auth(id,JSON.stringify(Version.card()).to_utf8_buffer()))
	api.peer_authentication_failed.connect(_version_silent)
	online.setup(self)
	add_child(online)
	host_button.pressed.connect(func(): _host())
	join_button.pressed.connect(func(): _join())
	leave_button.pressed.connect(_leave)
	$Interface/Menu/Fields/Actions/Resume.pressed.connect(_exit_lobby)
	car_manager = preload("res://car_manager.gd").new()
	$Interface.add_child(car_manager)
	car_manager.setup(self)
	$Interface/Settings/Fields/Keybindings.pressed.connect(_show_panel.bind(binding_menu))
	voice.setup(self)
	var voice_hud := preload("res://voice_hud.gd").new()
	voice_hud.chat = voice
	$Interface.add_child(voice_hud)
	$Interface.move_child(voice_hud,0)
	hospital_panel = preload("res://hospital_panel.gd").new()
	$Interface.add_child(hospital_panel)
	hospital_panel.setup(self)
	hospital_panel.closed.connect(_show_panel.bind(null))
	voice_menu = preload("res://voice_menu.gd").new()
	$Interface.add_child(voice_menu)
	voice_menu.setup(voice)
	voice_menu.back_requested.connect(_show_panel.bind(settings_menu))
	var voice_button := Button.new()
	voice_button.text = "Sprachchat"
	voice_button.pressed.connect(_show_panel.bind(voice_menu))
	$Interface/Settings/Fields.add_child(voice_button)
	$Interface/Settings/Fields.move_child(voice_button,$Interface/Settings/Fields/Keybindings.get_index()+1)
	$Interface/Settings/Fields/Back.pressed.connect(_settings_back)
	binding_menu.back_requested.connect(_show_panel.bind(settings_menu))
	binding_menu.bindings_changed.connect(_refresh_hint)
	field_menu.close_requested.connect(_show_panel.bind(null))
	$Interface.add_child(keypad)
	keypad.closed.connect(func(): _show_panel(null))
	keypad.submitted.connect(security.submit_vault)
	$Interface.add_child(cables)
	cables.linked.connect(security.connect_wire)
	cables.cancelled.connect(security.cancel_lock)
	$Interface.add_child(home)
	home.build(self)
	$Interface.add_child(save_list)
	save_list.setup(self)
	_setup_frontend()
	_show_panel(home)
	_refresh_hint()


## /home: vor die eigene Haustür, sonst zum Unterschlupf der Bar.
func go_home(player: CharacterBody3D) -> String:
	if player.health<=0:
		return "Tote gehen nirgendwo hin."
	if crime.wanted(multiplayer.get_unique_id())>0:
		return "Nicht mit der Polizei im Nacken."
	if player.car_pose>0.03:
		return "Steig erst aus."
	# Das gekaufte Haus geht vor der ersten Bude.
	var keys: Array = property_owners.keys().filter(func(key): return furniture.can_order(multiplayer.get_unique_id(),key))
	keys.sort_custom(func(a,b): return int(property_owners[a].get("starter",false))<int(property_owners[b].get("starter",false)))
	for key in keys:
		var site := city.get_node_or_null(NodePath(key)) as Node3D
		if site and is_instance_valid(site.front_door):
			player.teleport_on_foot(site.front_door.to_global(Vector3(0,1.0,1.7)))
			return "Willkommen zu Hause."
	return "Du hast noch kein Haus. Im Handy unter Immobilien gibt es welche."


func open_clothing(dyeing := false) -> void:
	quests.spoken_to(players.get_node(str(multiplayer.get_unique_id())))
	const Boutique := preload("res://clothing_shop_panel.gd")
	var player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player:
		return
	if not market.tailor_alive():
		player.gear.notice("Hier bedient dich niemand mehr.")
		return
	Boutique.quote = market.tailor_quote()
	if dyeing:
		Boutique.tab = "Gestalten"
	elif Boutique.tab=="Gestalten":
		Boutique.tab = "Oberteile"
	field_menu.open(player.gear,false,false,null,true)
	field_menu.boutique = true
	field_menu.offset_right = minf(1180,field_menu.get_viewport_rect().size.x-20)
	field_menu._populate()
	_show_panel(field_menu)


func _setup_frontend() -> void:
	groups.setup(self)
	var fields := $Interface/Menu/Fields
	lobby_box.setup(self,fields)
	fields.add_child(local_ips)
	fields.move_child(local_ips,2)
	local_ips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fields.add_child(lobby_save)
	fields.add_child(lobby_start)
	lobby_start.text = "Koop-Spiel starten"
	lobby_start.pressed.connect(_start_coop)
	fields.add_child(lobby_back)
	lobby_back.text = "Zurück"
	lobby_back.pressed.connect(_exit_lobby)
	_build_pause_menu()


## Menü während des Spiels: mittig, sortiert nach dem, was man am häufigsten braucht. Verlassen steht ganz unten.
func _build_pause_menu() -> void:
	const Big := preload("res://menu_button.gd")
	var fields: VBoxContainer = $Interface/Pause/Fields
	for old in fields.get_children():
		fields.remove_child(old)
		old.queue_free()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#10181bee")
	plate.border_color = Color("#ff9a3c")
	plate.border_width_top = 5
	plate.set_corner_radius_all(12)
	plate.set_content_margin_all(14)
	plate.shadow_color = Color(0,0,0,0.55)
	plate.shadow_size = 60
	pause_menu.add_theme_stylebox_override("panel",plate)
	fields.add_theme_constant_override("separation",7)
	var title := Label.new()
	title.text = "Pause"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",30)
	title.add_theme_color_override("font_color",Color("#ffe3b0"))
	fields.add_child(title)
	for row in [
		[&"play","Weiterspielen","",_show_panel.bind(null),false],
		[&"save","Spielstand speichern","",request_save,false],
		[&"save","Spielstände","Laden, umbenennen, löschen",func(): save_list.open(),false],
		[&"car","Meine Garage","Eigene Autos ansehen, rufen und verkaufen",func(): car_manager.open(),false],
		[&"person","Charakter anpassen","",home.edit_profile.bind(true),false],
		[&"crew","Koop","Online mit Raumcode oder lokal über IP",open_lobby,false],
		[&"gear","Einstellungen","Grafik, Ton und Tasten",_show_panel.bind(settings_menu),false],
		[&"home","Zum Hauptmenü","",_return_home,false],
		[&"exit","Spiel beenden","",get_tree().quit,true],
	]:
		var button := Big.make(row[0],row[1],row[2],row[3],row[4])
		button.custom_minimum_size.y = 46
		fields.add_child(button)
		if row[1]=="Spielstand speichern":
			save_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			save_status.add_theme_font_size_override("font_size",13)
			save_status.visible = false
			fields.add_child(save_status)
	pause_menu.set_anchors_preset(Control.PRESET_CENTER)
	pause_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_menu.offset_left = 0
	pause_menu.offset_top = 0
	pause_menu.offset_right = 0
	pause_menu.offset_bottom = 0


func new_checkpoint() -> void:
	if profiles.current().is_empty():
		home.edit_profile()
		return
	if _return_to_active_lobby():
		return
	_start_solo("Lokales Spiel")
	in_game = true
	_new_run()
	_first_day()


func continue_checkpoint() -> void:
	if _return_to_active_lobby():
		return
	var data := Checkpoint.read(home.selected_file())
	if data.is_empty():
		home.message.text = "Spielstand konnte nicht geladen werden."
		return
	_start_solo("Lokales Spiel")
	in_game = true
	Checkpoint.restore_county(self,data.world)
	Checkpoint.restore_character(players.get_node("1"),data.host)
	_enter_run(data,home.selected_file())
	starter.grant(1)
	_show_panel(null)


## Neues Spiel: eigene Bude, dann das Intro (county_intro.gd). Gespeichert wird schon das Aufwachen danach.
func _first_day() -> void:
	_show_panel(null)
	starter.grant(1)
	starter.wake(players.get_node("1"))
	save_checkpoint(true)
	intro.start()


## --- Spielstände -------------------------------------------------------------------------------

func progress_key(profile_id: String) -> String:
	var who := profile_id if not profile_id.is_empty() else "gast"
	return who+"@"+(run_id if not run_id.is_empty() else "ohne")


func _new_run(name := "") -> void:
	run_id = "%d%05d" % [int(Time.get_unix_time_from_system()),randi()%100000]
	run_named = not name.is_empty()
	save_base = ""
	_auto_left = AUTOSAVE_SECONDS
	run_name = name if not name.is_empty() else "Spielstand vom "+Time.get_datetime_string_from_system(false,true).replace("T"," ")
	restore_progress({})


func _enter_run(data: Dictionary,file := "") -> void:
	_guest_saves = data.get("guests",{}).duplicate(true)
	var legacy: Dictionary = data.get("guest",{})
	if not legacy.is_empty():
		_guest_saves[str(legacy.get("profile",""))] = legacy
	# Ältere Speicherpunkte ohne Kennung teilen sich den Stand "alt" (erbt einmal die alte Zuneigung).
	run_id = str(data.get("run","alt"))
	run_name = str(data.get("run_name","Älterer Spielstand"))
	_auto_left = AUTOSAVE_SECONDS
	if file!="":
		var top := Checkpoint.head(file)
		run_named = top.get("named",false)
		save_base = str(top.get("base","")) if top.get("auto",false) else file
	var progress: Dictionary = data.get("host",{}).get("progress",{})
	if progress.is_empty() and run_id=="alt":
		if bar.cast:
			bar.cast.affection.load_for(progress_key(profiles.active_id))
		if heist:
			heist.apply_run_progress()
		Book.import_state(profiles.active_id,Book.legacy(profiles.active_id))
		return
	restore_progress(progress)


func progress_snapshot() -> Dictionary:
	var data := {}
	if bar.cast:
		if bar.cast.affection.profile!=progress_key(profiles.active_id):
			bar.cast.affection.load_for(progress_key(profiles.active_id))
		data.affection = bar.cast.affection.export_state()
	if heist:
		data.uhrwerk = heist.export_progress()
	data.book = Book.export_state()
	return data


func restore_progress(progress: Dictionary) -> void:
	var key := progress_key(profiles.active_id)
	if bar.cast:
		bar.cast.affection.import_state(key,progress.get("affection",{}))
	if heist:
		heist.import_progress(progress.get("uhrwerk",{}))
	# Neuer Spielstand: leer. Alter Spielstand ohne eigene Enzyklopädie: die bisherige des Profils.
	Book.import_state(profiles.active_id,progress.book if progress.get("book") is Dictionary else {} if progress.is_empty() else Book.legacy(profiles.active_id))


## /spielstand [liste|speichern [name]|laden <nr>|neu [name]|name <name>|löschen <nr>]
func save_command(words: PackedStringArray,raw: String) -> String:
	var action := words[0] if not words.is_empty() else ""
	if action=="loeschen":
		action = "löschen"
	var parts := raw.strip_edges().split(" ",false)
	var rest := " ".join(parts.slice(2)) if parts.size()>2 else ""
	var files := Checkpoint.files(profiles.active_id)
	match action:
		"":
			var level := ""
			if bar.cast:
				level = " · Vesper "+bar.cast.affection.summary("vesper")
			return "Aktiv: %s%s · %d Speicherpunkte" % [run_name if not run_name.is_empty() else "kein Spielstand",level,files.size()]
		"liste":
			if files.is_empty():
				return "Noch keine Speicherpunkte."
			var lines := PackedStringArray()
			for i in mini(files.size(),8):
				lines.append("%d) %s" % [i+1,save_label(files[i])])
			return "  ·  ".join(lines)
		"speichern":
			if not multiplayer.is_server():
				return "Nur der Host speichert."
			if not rest.is_empty():
				run_name = rest.left(40)
				run_named = true
			save_checkpoint()
			return "Speichere „%s“ …" % run_name
		"name":
			if rest.is_empty():
				return "/spielstand name <neuer Name>"
			rename_run(rest)
			return "Spielstand heißt jetzt „%s“." % run_name
		"neu":
			if not multiplayer.get_peers().is_empty():
				return "Neuer Spielstand nur ohne Mitspieler."
			_begin_new_run.call_deferred(rest)
			return "Neuer Spielstand%s · Zuneigung und Heist-Fortschritt beginnen bei null." % ("" if rest.is_empty() else " „%s“" % rest)
		"laden","löschen":
			var index := (words[1].to_int() if words.size()>1 and words[1].is_valid_int() else 0)-1
			if index<0 or index>=files.size():
				return "Nummer aus /spielstand liste angeben."
			if action=="löschen":
				var label := save_label(files[index])
				Checkpoint.remove(files[index])
				home.refresh()
				return "Gelöscht: "+label
			if not multiplayer.get_peers().is_empty():
				return "Laden nur ohne Mitspieler (Koop: über die Lobby)."
			if Checkpoint.read(files[index]).is_empty():
				return "Spielstand konnte nicht geladen werden."
			_load_run_file.call_deferred(files[index])
			return "Lade: "+save_label(files[index])
	return "/spielstand [liste | speichern [Name] | laden <Nr> | neu [Name] | name <Name> | löschen <Nr>]"


func _begin_new_run(name: String) -> void:
	_start_solo("Lokales Spiel")
	in_game = true
	_new_run(name)
	_first_day()


func _load_run_file(file: String) -> void:
	var data := Checkpoint.read(file)
	if data.is_empty():
		return
	_start_solo("Lokales Spiel")
	in_game = true
	Checkpoint.restore_county(self,data.world)
	Checkpoint.restore_character(players.get_node("1"),data.host)
	_enter_run(data,file)
	starter.grant(1)
	_show_panel(null)
	_save_notice("Geladen: "+save_label(file))


static func save_label(file: String) -> String:
	var top := Checkpoint.head(file)
	var stamp := str(top.get("at",file)).get_slice("_",0)
	var day := stamp.get_slice("T",0).split("-")
	if day.size()==3:
		stamp = "%s.%s.%s %s" % [day[2],day[1],day[0],stamp.get_slice("T",1).left(5).replace("-",":")]
	return "%s · %s%s" % [str(top.get("run_name","Älterer Spielstand")),stamp," · automatisch" if top.get("auto",false) else ""]


## Menü „Spielstand speichern“: Beim ersten Mal einen Namen geben lassen.
func request_save() -> void:
	if not in_game or saving:
		return
	if multiplayer.is_server() and not run_named:
		save_list.ask_name("Spielstand benennen","Mein Spielstand",func(title: String):
			run_name = title
			run_named = true
			save_checkpoint())
		return
	save_checkpoint()


## Neuer Name für das laufende Spiel samt letztem Speicherpunkt und automatischer Kopie.
func rename_run(title: String) -> void:
	if title.strip_edges().is_empty():
		return
	run_name = title.strip_edges().left(40)
	run_named = true
	if save_base!="":
		Checkpoint.rename(save_base,run_name)
	else:
		Checkpoint.rename(Checkpoint.auto_file("",run_id),run_name)


func _tick_autosave(delta: float) -> void:
	if not in_game or not multiplayer.is_server():
		return
	_auto_left -= delta
	if _auto_left>0.0:
		return
	var player := players.get_node_or_null("1")
	# Nicht mitten in Tod, Intro oder einer laufenden Speicherung: kurz danach noch einmal.
	if saving or intro.phase!="" or not player or player.health<=0:
		_auto_left = 10.0
		return
	_auto_left = AUTOSAVE_SECONDS
	save_checkpoint(true)


func _settings_back() -> void:
	_show_panel(pause_menu if in_game else home)


func _return_home() -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	_start_solo("")
	_clear_players()
	in_game = false
	online.leave()
	run_id = ""
	run_name = ""
	run_named = false
	save_base = ""
	saving = false
	home.refresh()
	home.message.text = ""
	_show_panel(home)


## auto: überschreibt die automatische Kopie des letzten Speicherpunkts, statt einen neuen anzulegen.
func save_checkpoint(auto := false) -> void:
	if not in_game or saving:
		return
	if not multiplayer.is_server():
		_ask_save.rpc_id(1)
		return
	save_request += 1
	_saving_auto = auto
	var peers := _ready_peers.keys()
	if peers.is_empty():
		_write_checkpoint()
		return
	saving = true
	_pending_saves.clear()
	for peer in peers:
		_pending_saves[peer] = true
		_collect_guest.rpc_id(peer,save_request)
	var token := save_request
	await get_tree().create_timer(5.0).timeout
	if saving and save_request==token:
		saving = false
		_pending_saves.clear()
		if auto:
			_auto_left = 60.0
		else:
			_save_notice("Speichern fehlgeschlagen: Mitspieler antwortet nicht.")


@rpc("any_peer","call_remote","reliable")
func _ask_save() -> void:
	if multiplayer.is_server():
		save_checkpoint()


@rpc("authority","call_remote","reliable")
func _collect_guest(token: int) -> void:
	var local := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local and local.gear:
		var data := Checkpoint.character(local)
		data.progress = progress_snapshot()
		_guest_data.rpc_id(1,token,data)


@rpc("any_peer","call_remote","reliable")
func _guest_data(token: int,data: Dictionary) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not saving or token!=save_request or not _pending_saves.has(peer):
		return
	data.profile = str(_guest_profiles[peer].get("id",""))
	data.wallet = market.account(peer).duplicate(true)
	data.crime = crime._state(peer).duplicate(true)
	_pending_saves[peer] = data
	for reply in _pending_saves.values():
		if not reply is Dictionary:
			return
	for id in _pending_saves:
		_guest_saves[_save_key(id)] = _pending_saves[id]
	_pending_saves.clear()
	saving = false
	_write_checkpoint()


func _save_key(peer: int) -> String:
	return _guest_keys[peer]


func _write_checkpoint() -> void:
	if run_id.is_empty():
		_new_run()
	var host := Checkpoint.character(players.get_node("1"))
	host.progress = progress_snapshot()
	var data := {"version":1,"host":host,"guests":_guest_saves,"world":Checkpoint.county(self),
		"run":run_id,"run_name":run_name,"named":run_named,"game":Version.number()}
	var old_copy := Checkpoint.auto_file(save_base,run_id)
	if _saving_auto:
		data.auto = true
		data.base = save_base
		if Checkpoint.write(data,old_copy)!=OK:
			_save_notice("Automatisches Speichern fehlgeschlagen.")
		elif intro.phase=="" and is_instance_valid(players.get_node("1").gear):
			players.get_node("1").gear.notice("Automatisch gespeichert.")
		_saving_auto = false
		return
	var result := Checkpoint.write(data)
	if result==OK:
		# Der neue Punkt enthält alles aus der alten Kopie. Ab jetzt läuft eine frische Kopie zu ihm.
		Checkpoint.remove(old_copy)
		save_base = Checkpoint.last_file
		_auto_left = AUTOSAVE_SECONDS
	var notice := "Gespeichert: "+run_name if result==OK else "Speichern fehlgeschlagen: "+error_string(result)
	_save_notice(notice)
	if not multiplayer.get_peers().is_empty():
		_save_notice.rpc(notice)


@rpc("authority","call_remote","reliable")
func _save_notice(message: String) -> void:
	save_status.text = message
	save_status.show()
	var player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.gear:
		player.gear.notice(message)


## on: "online" oder "lokal", leer = wie zuletzt.
func open_lobby(on := "") -> void:
	lobby_box.show_mode(on)
	groups.open_button.visible = in_game
	var ips := PackedStringArray()
	for ip in IP.get_local_addresses():
		if "." in ip and not ":" in ip and not ip.begins_with("127."):
			ips.append(ip)
	local_ips.text = "Lokale IP: %s   ·   UDP %d" % [", ".join(ips),PORT]
	lobby_save.clear()
	lobby_save.add_item("Neues Spiel")
	for file in Checkpoint.files(profiles.active_id):
		lobby_save.add_item(save_label(file))
		lobby_save.set_item_metadata(lobby_save.item_count-1,file)
	_set_session_active(not multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	_show_panel(menu)


func _exit_lobby() -> void:
	if in_game:
		_show_panel(null)
		return
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		home.message.text = "Die Sitzung bleibt verbunden. Öffne Koop, um zur Lobby zurückzukehren."
	_show_panel(home)


func _return_to_active_lobby() -> bool:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return false
	open_lobby()
	return true


func _process(delta: float) -> void:
	_tick_autosave(delta)
	_hud_tick -= delta
	if _hud_tick > 0.0:
		return
	_hud_tick = 0.20
	if motion_peer!=0 and motion_peer in multiplayer.get_peers():
		var transport := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if transport:
			var link := transport.get_peer(motion_peer)
			if link:
				_last_rtt_ms = roundi(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	var player := players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	if player == null:
		return
	var building: Node3D = city.nearest_building(player.global_position,12.0)
	var title: String = building.profile.title if building else ""
	var owned: Dictionary = property_owners.get(str(building.name),{}) if building else {}
	var difficulty: String = "Schwierigkeit %.1f / 10" % building.profile.difficulty if building and owned.is_empty() else ""
	if not owned.is_empty():
		title = owned.get("title",title)
		difficulty = "Eigentum von "+str(owned.get("name","Unbekannt"))
	elif building and crime.remaining(building)>0.0:
		difficulty = crime.timer_text(building)
	var previous_status: Dictionary = player.hud.business_status
	var previous_objective: String = player.hud.business_objective
	player.hud.business_status = {}
	if building and building.has_meta("stash_tier") and not owned.is_empty() and furniture.home_for(multiplayer.get_unique_id())==String(building.name):
		player.hud.business_status = business.status(owned)
	player.hud.business_objective = business.objective(multiplayer.get_unique_id(),player)
	if not player.hud.business_status.is_empty() and business.at_desk(multiplayer.get_unique_id(),str(building.name)):
		player.hud.business_objective = "[%s] Lager-PC   %s" % [Bindings.display_name(&"interact"),player.hud.business_objective]
	if previous_status!=player.hud.business_status or previous_objective!=player.hud.business_objective:
		player.hud.queue_redraw()
	player.hud.county_money = market.account(multiplayer.get_unique_id()).money
	player.hud.county_xp = int(market.account(multiplayer.get_unique_id()).xp)
	player.hud.world_progress = world_xp.bar()
	player.hud.update_county(clock.label(),title,difficulty,_active_panel == null,crime.can_change_mask(multiplayer.get_unique_id(),player))
	var raiding: bool = crime.viable(building) and building.has_method("_load_upper_room") and building.pursuit_contains(player.global_position)
	if raiding:
		crime.loot_manifest(building)
	player.hud.raid_progress = crime.raid_details(building).progress if raiding else -1.0
	player.hud.queue_redraw()


func _create_property_panel() -> void:
	property_panel = PanelContainer.new()
	property_panel.offset_left = 22
	property_panel.offset_top = 125
	property_panel.offset_right = 470
	property_panel.hide()
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#19262c")
	surface.border_color = Color("#a18c63")
	surface.border_width_left = 3
	surface.set_corner_radius_all(7)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		surface.set_content_margin(side,16.0)
	property_panel.add_theme_stylebox_override("panel",surface)
	$Interface.add_child(property_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 13)
	property_panel.add_child(layout)
	_property_text = Label.new()
	_property_text.custom_minimum_size.x = 385
	_property_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_property_text)
	_buy_property.pressed.connect(_purchase_selected_property)
	layout.add_child(_buy_property)
	var close := Button.new()
	close.text = "Schließen"
	close.pressed.connect(_close_property)
	layout.add_child(close)


func _open_property(building: Node3D, from_map: bool) -> void:
	if building == null:
		return
	_property_from_map = from_map
	_selected_property = building
	var info: Dictionary = building.profile
	_property_text.text = "%s\nSchwierigkeit %.1f / 10\n\nBeutepool\n%s" % [info.title,info.difficulty,building.loot_pool() if not building.has_meta("plot") else ""]
	if building.has_meta("plot"):
		_property_text.text = "%s\n%d × %d m Bauland\n\nHier baust du, was du willst: Wände, Etagen, Tiefgarage, Aufzug, Pool. Der Kaufpreis ist nur der Boden." % [info.title,building.plot.size,building.plot.size]
	elif crime.remaining(building)>0.0:
		_property_text.text += "\n\n"+crime.timer_text(building)
	var owner: Dictionary = property_owners.get(str(building.name),{})
	if not owner.is_empty():
		_property_text.text = "%s\nOwned by %s" % [owner.get("title",info.title),owner.name]
	var peer := multiplayer.get_unique_id()
	_buy_property.visible = not from_map and owner.is_empty() and _property_price(building)>0 and not crime.masked(peer) and crime.wanted(peer)==0
	_buy_property.text = ("Grundstück" if building.has_meta("plot") else "Haus")+" kaufen · $%d" % _property_price(building)
	_show_panel(property_panel)


func _property_price(building: Node3D) -> int:
	if city.estate_listings.get(String(building.name)) != building:
		return 0
	if building.has_meta("plot"):
		return int(building.plot.price)
	if building.has_meta("stash_tier"):
		return [350000,650000,950000][int(building.get_meta("stash_tier"))-1]
	var footprint: Vector2 = building.footprint
	var area := footprint.x * footprint.y
	var large: bool = building.get_meta("kind") == "villa" or area >= 340.0
	if large:
		return 1000000 + roundi(maxf(area - 340.0,0.0) * 0.4) * 10000
	return roundi(lerpf(500000.0,700000.0,clampf(inverse_lerp(190.0,340.0,area),0.0,1.0)) / 5000.0) * 5000


func _purchase_selected_property() -> void:
	if not is_instance_valid(_selected_property):
		return
	purchase_home(String(_selected_property.name))


func purchase_home(key: String) -> void:
	if multiplayer.is_server():
		_buy_home(multiplayer.get_unique_id(),key)
	else:
		_request_home.rpc_id(1,key)


@rpc("any_peer","call_remote","reliable")
func _request_home(key: String) -> void:
	_buy_home(multiplayer.get_remote_sender_id(),key)


func _buy_home(peer: int,key: String) -> void:
	if not multiplayer.is_server() or not in_game or property_owners.has(key) or crime.masked(peer) or crime.wanted(peer)>0:
		return
	var player := players.get_node_or_null(str(peer)) as Node3D
	var site: Node3D = city.estate_listings.get(key)
	if not player or player.health <= 0 or not is_instance_valid(site):
		return
	var price := _property_price(site)
	var profile: Dictionary = player.appearance
	var wallet: Dictionary = market.account(peer)
	if price<=0 or profile.is_empty() or wallet.money<price:
		market._workshop_feedback(peer,"Hauskauf erfordert ein Profil und ausreichend Guthaben.")
		return
	wallet.money -= price
	market._publish(peer,wallet)
	_receive_property_owners(property_owners.merged({key:{"id":profile.id,"name":profile.name,"color":Profiles.badge(profile)}}))
	if not multiplayer.get_peers().is_empty():
		_receive_property_owners.rpc(property_owners)


@rpc("authority","call_remote","reliable")
func _receive_property_owners(owners: Dictionary) -> void:
	if owners.is_empty():
		business.reset()
	var keys: Array = owners.keys()
	for key in property_owners:
		if not owners.has(key):
			keys.append(key)
	property_owners = owners
	for key in keys:
		starter.hold(key,owners.has(key))
		var site := city.get_node_or_null(NodePath(key)) as Node3D
		if not site or not site.has_method("set_owned_layout"):
			continue
		var owned := owners.has(key)
		var changed: bool = site.player_owned_layout!=owned
		site.set_meta("private_property",owned)
		var record: Dictionary = owners.get(key,{})
		if owned and site.has_meta("stash_tier"):
			business.migrate_staff(record)
		site.set_owned_layout(owned,record.get("equipment",[]),record.get("workers",[]))
		if site.has_method("set_custom_plan"):
			site.set_custom_plan(record.get("plan",{}))
		if owned and changed:
			population.vacate_home(site)
			security.vacate_home(site)
	if is_instance_valid(phone):
		phone.refresh_estates()
	if _active_panel==property_panel and is_instance_valid(_selected_property):
		_open_property(_selected_property,_property_from_map)


func _close_property() -> void:
	_show_panel(world_map if _property_from_map else null)


func _input(event: InputEvent) -> void:
	if heist and heist.lock_input(event):
		get_viewport().set_input_as_handled()
		return
	if heist and not heist.cinema.id.is_empty() and not event is InputEventMouseButton and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		return
	if _active_panel in [menu,groups] and (event.is_action_pressed("pause_menu") or event.is_action_pressed("coop_menu")):
		_exit_lobby()
		get_viewport().set_input_as_handled()
		return
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if casino.entry.transitioning():
		if event.is_action_pressed("pause_menu"):
			casino.entry.finish(true)
		get_viewport().set_input_as_handled()
		return
	if not in_game:
		if event.is_action_pressed("pause_menu"):
			if _active_panel==binding_menu:
				_show_panel(settings_menu)
			else:
				_show_panel(home)
			get_viewport().set_input_as_handled()
		if not (_active_panel==binding_menu and binding_menu.is_listening()):
			return
	# Wer gerade tippt, dem gehören alle Tasten. Nur Escape beendet das Schreiben.
	var typing := get_viewport().gui_get_focus_owner()
	if event is InputEventKey and not chat.visible and (typing is LineEdit and typing.is_editing() or typing is TextEdit) and typing.is_visible_in_tree():
		if event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE:
			if event.pressed:
				typing.release_focus()
			get_viewport().set_input_as_handled()
		return
	if _active_panel == tv_panel:
		tv_panel.handle(event)
		if event.is_action_pressed("pause_menu"):
			get_viewport().set_input_as_handled()
		return
	if _active_panel == home_panel:
		if event.is_action_pressed("pause_menu"):
			if home_panel.editor.visible:
				home_panel.editor.hide()
				home_panel.editor.closed.emit()
			else:
				_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if furniture.placing():
		if _active_panel!=null:
			furniture.cancel()
		elif furniture.handle(event):
			get_viewport().set_input_as_handled()
			return
	if bar.transitioning() or transit.cinematic.transitioning() and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		return
	var local_gear: Node = local_player.get("gear") if local_player else null
	if event.is_action_released("toggle_mask") or _active_panel == null and local_gear and not local_gear.busy() and event.is_action_pressed("toggle_mask"):
		crime.send_mask_input(event.is_action_pressed("toggle_mask"))
		get_viewport().set_input_as_handled()
		return
	if local_gear and local_gear.locked():
		return
	if _active_panel == binding_menu and binding_menu.is_listening():
		if binding_menu.capture(event):
			get_viewport().set_input_as_handled()
		return
	if chat.visible:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
		elif not (event is InputEventKey and event.pressed and not event.echo and chat.handle_key(event.keycode)):
			return
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(bar.cast) and _active_panel == bar.cast.dialog:
		if event.is_action_pressed("pause_menu") or event.is_action_pressed("interact"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == paint_view:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == car_manager:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == service_dialog:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == keypad:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == cables:
		if event.is_action_pressed("pause_menu"):
			security.cancel_lock()
			get_viewport().set_input_as_handled()
		return
	if _active_panel == lock_dialog:
		if not lock_dialog._timed and event.is_action_pressed("jump"):
			lock_dialog.press()
			get_viewport().set_input_as_handled()
		elif _cancels_activity(event):
			security.cancel_lock()
			get_viewport().set_input_as_handled()
		return
	if _active_panel == transit.wagon_dialog:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == taxi.dialog:
		if event.is_action_pressed("pause_menu"):
			taxi.leave()
			get_viewport().set_input_as_handled()
		return
	if _active_panel in [casino.dialog,casino.lounge.dialog]:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == terminal:
		if event.is_action_pressed("pause_menu") or event.is_action_pressed("interact") or event.is_action_pressed("jump"):
			_show_panel(null)
		elif event is InputEventMouse:
			terminal.forward_mouse(event)
		get_viewport().set_input_as_handled()
		return
	if _active_panel == phone:
		if event.is_action_pressed("phone"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("pause_menu"):
			phone.go_back()
			get_viewport().set_input_as_handled()
		return
	if _active_panel == world_map:
		if event.is_action_pressed("coop_menu"):
			world_map.next_view()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("property_info"):
			_open_property(world_map.pointed_property(),true)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("world_map") or event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == property_panel:
		if event.is_action_pressed("property_info") or event.is_action_pressed("pause_menu"):
			_close_property()
			get_viewport().set_input_as_handled()
		return
	if _active_panel == field_menu:
		if field_menu.inspecting():
			if not event is InputEventMouse:
				field_menu._inspect.key(event)
				get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("inspect_weapon") and field_menu.inspect():
			get_viewport().set_input_as_handled()
			return
		if local_gear and not field_menu.customizing:
			for slot in Bindings.SLOT_ACTIONS.size():
				if event.is_action_pressed(Bindings.SLOT_ACTIONS[slot]):
					local_gear.select_slot(slot)
					get_viewport().set_input_as_handled()
					return
		if field_menu.trunk or field_menu.dealer or field_menu.shady:
			if event.is_action_pressed("pause_menu") or event.is_action_pressed("field_inventory") or (field_menu.dealer and event.is_action_pressed("interact")):
				_show_panel(null)
				get_viewport().set_input_as_handled()
			return
		if not field_menu.customizing and not field_menu.wardrobe and event.is_action_pressed("customize_weapon"):
			field_menu.drop_selected()
			get_viewport().set_input_as_handled()
			return
		if not field_menu.customizing and event.is_action_pressed("wardrobe"):
			if field_menu.wardrobe:
				_show_panel(null)
			else:
				field_menu.show_wardrobe(true)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("pause_menu") or event.is_action_pressed("customize_weapon" if field_menu.customizing else "field_inventory"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == null and _opens_flight_blocked_panel(event) and _piloting_fighter():
		get_viewport().set_input_as_handled()
		return

	if _active_panel == null and local_gear:
		var lounge: Node3D = casino.lounge
		if lounge.seats.has(multiplayer.get_unique_id()):
			if event.is_action_pressed("jump"):
				lounge.change_seat(-1)
				get_viewport().set_input_as_handled()
				return
		elif local_gear.drink_index>=0 and event.is_action_pressed("interact"):
			var stool: int = lounge._available(local_player)
			if stool>=0:
				lounge.change_seat(stool)
				get_viewport().set_input_as_handled()
				return
	if _active_panel == null and local_gear and security.gadgets.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and power.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and plots.editor.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and kuro.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and home_use.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and resting.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and races.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and traffic_stops.answer(event):
		get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and not local_gear.busy():
		if event.is_action_pressed("phone"):
			_show_panel(phone)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact"):
			var address: String = furniture.home_for(multiplayer.get_unique_id())
			if not address.is_empty() and business.at_desk(multiplayer.get_unique_id(),address):
				terminal.open(address)
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("interact") and business.try_collect(local_player):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and home_use.use(local_player):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and power.use(local_player):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and resting.use(local_player):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and taxi.board(local_player):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and casino.try_open(local_player):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and not transit.prompt(local_player,multiplayer.get_unique_id()).is_empty():
			transit.interact()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("toss_coin") and local_player.car_pose<0.03 and not local_gear.carrying_cargo():
			market.toss_coin(-get_viewport().get_camera_3d().global_basis.z)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("property_info"):
			_open_property(city.nearest_building(local_player.global_position,12.0),false)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("world_map"):
			if undercity.contains(local_player.global_position) or canals.contains(local_player.global_position):
				world_map.show_view(world_map.View.CANALS if canals.contains(local_player.global_position) else world_map.View.UNDER)
			elif world_map.view in [world_map.View.UNDER,world_map.View.CANALS]:
				world_map.show_view(world_map.View.COUNTY)
				world_map.show_county_view = false
			_show_panel(world_map)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("field_inventory") or event.is_action_pressed("wardrobe"):
			var vehicle = local_player.get("vehicle")
			if event.is_action_pressed("field_inventory") and is_instance_valid(vehicle) and vehicle.glovebox.accessible(local_player):
				open_glovebox(local_gear,vehicle)
			else:
				field_menu.open(local_gear, false, event.is_action_pressed("wardrobe"))
			_show_panel(field_menu)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("customize_weapon"):
			if heist and heist.carrying(multiplayer.get_unique_id()):
				heist.request("drop_work")
			elif local_gear.carrying_cargo():
				local_gear.drop_cargo()
			elif local_gear.open_customization():
				field_menu.open(local_gear, true)
				_show_panel(field_menu)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause_menu"):
		if _active_panel in [binding_menu,voice_menu]:
			_show_panel(settings_menu)
		elif _active_panel == settings_menu:
			_show_panel(pause_menu)
		elif _active_panel == save_list:
			_settings_back()
		else:
			_show_panel(null if _active_panel == pause_menu else pause_menu)
		get_viewport().set_input_as_handled()
	elif _active_panel == null and event.is_action_pressed("coop_menu"):
		open_lobby()
		get_viewport().set_input_as_handled()
	elif _active_panel == null and Bindings.opens_command_chat(event):
		if local_player:
			_show_panel(chat)
			chat.open_for(local_player)
			get_viewport().set_input_as_handled()


func _opens_flight_blocked_panel(event: InputEvent) -> bool:
	for action in [&"field_inventory", &"wardrobe", &"customize_weapon", &"phone",
			&"world_map", &"property_info", &"coop_menu"]:
		if event.is_action_pressed(action):
			return true
	return Bindings.opens_command_chat(event)


func _piloting_fighter() -> bool:
	var vehicle = field_site.driven_car(multiplayer.get_unique_id())
	return is_instance_valid(vehicle) and vehicle.is_in_group("player_fighter")


func _cancels_activity(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	for action in [&"move_forward",&"move_back",&"move_left",&"move_right",&"fly_boost"]:
		if event.is_action(action):
			return false
	return true


func _show_panel(panel: Control) -> void:
	if panel in [field_menu, phone, property_panel, world_map, chat, service_dialog] and _piloting_fighter():
		return

	if _active_panel == terminal and panel != terminal:
		terminal.leave()
	if _active_panel == casino.dialog and panel != casino.dialog:
		casino.closed()
	casino.dialog.visible = panel == casino.dialog
	casino.lounge.dialog.visible = panel == casino.lounge.dialog
	taxi.dialog.visible = panel == taxi.dialog
	if _active_panel == field_menu and panel != field_menu:
		field_menu.close()
	if _active_panel == service_dialog and panel != service_dialog:
		service_dialog.close()
	if _active_panel == paint_view and panel != paint_view:
		var car_job := is_instance_valid(paint_view.car)
		paint_view.leave()
		if car_job and not _paint_done:
			mod_garage.cancel()
		_paint_done = false
	_active_panel = panel
	paint_view.visible = panel == paint_view
	sleep_picker.visible = panel == sleep_picker
	plan_editor.visible = panel == plan_editor
	home_panel.visible = panel == home_panel
	tv_panel.visible = panel == tv_panel
	home.visible = panel==home
	keypad.visible = panel==keypad
	cables.visible = panel==cables
	facility.again.visible = panel==facility.again
	groups.visible = panel == groups
	save_list.visible = panel == save_list
	menu.visible = panel == menu
	pause_menu.visible = panel == pause_menu
	settings_menu.visible = panel == settings_menu
	binding_menu.visible = panel == binding_menu
	voice_menu.visible = panel == voice_menu
	hospital_panel.visible = panel == hospital_panel
	field_menu.visible = panel == field_menu
	service_dialog.visible = panel == service_dialog
	car_manager.visible = panel == car_manager
	lock_dialog.visible = panel == lock_dialog
	if is_instance_valid(bar.cast):
		bar.cast.dialog.visible = panel == bar.cast.dialog
	world_map.visible = panel == world_map or panel == property_panel and _property_from_map
	get_viewport().disable_3d = world_map.visible or panel == taxi.dialog
	world_map.mouse_filter = Control.MOUSE_FILTER_STOP if panel == world_map else Control.MOUSE_FILTER_IGNORE
	property_panel.visible = panel == property_panel
	terminal.visible = panel == terminal
	phone.visible = panel == phone
	transit.wagon_dialog.visible = panel == transit.wagon_dialog
	minimap.visible = panel == null and not furniture.placing() and not train_view and not _local_in_bar() and not undercity.ring.showing()
	if panel != chat:
		chat.hide()
		chat.player = null
	hint.visible = panel == null and not furniture.placing() and not train_view
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if panel == null else Input.MOUSE_MODE_VISIBLE
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player:
		local_player.hud.visible = not world_map.visible and not train_view and panel != casino.dialog and panel != terminal and panel != paint_view
		local_player.raise_phone(panel==phone)
		local_player.set("input_enabled", panel == null)
		local_player.map_movement = panel==world_map


func _local_in_bar() -> bool:
	var player := players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	return player!=null and bar.contains(player.global_position)


func set_scope_only(active: bool) -> void:
	active = active or resting!=null and resting.filming()
	hint.visible = _active_panel == null and not active and not train_view
	minimap.visible = _active_panel == null and not active and not train_view and not _local_in_bar() and not undercity.ring.showing()


func set_train_view(active: bool) -> void:
	train_view = active
	$Interface/FPSCounter.visible = not active
	set_scope_only(false)
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player:
		local_player.hud.visible = not active and not world_map.visible
		local_player._transit_prompt.visible = not active


func open_trunk(gear: Node, vehicle: Node = null) -> void:
	var selected: Node = vehicle if is_instance_valid(vehicle) else field_site.car
	field_menu.open(gear,false,false,selected.trunk)
	_show_panel(field_menu)


func open_glovebox(gear: Node, vehicle: Node = null) -> void:
	var selected: Node = vehicle if is_instance_valid(vehicle) else field_site.car
	field_menu.open(gear, false, false, selected.glovebox)
	_show_panel(field_menu)


## Werkstatt: Fahrzeugansicht mit den Preisen des Mechanikers.
func open_workshop(gear: Node, action: StringName) -> void:
	quests.spoken_to(gear.player)
	field_menu.open(gear,false)
	field_menu.show_vehicle(null,action)
	_show_panel(field_menu)


func open_market(gear: Node, action: StringName) -> void:
	quests.spoken_to(gear.player)
	if action in [&"gun_shop",&"gun_paint"]:
		if not market.keeper_alive():
			gear.notice("Hier bedient dich niemand mehr.")
			return
		const Shop := preload("res://gun_shop_panel.gd")
		Shop.quote = market.keeper_quote()
		if action==&"gun_paint":
			Shop.tab = "Lackieren"
		elif Shop.tab=="Lackieren":
			Shop.tab = "Waffen"
		field_menu.open(gear,false,false,null,true)
	elif String(action).begins_with("dealer_"):
		var van: Node3D = market.dealer_van(action)
		if not van or not van.at_driver_window(gear.player):
			return
		field_menu.open(gear,false,false,null,false,van)
	else:
		var van: Node3D = market.vans.get(action)
		if not van or not van.trunk.accessible(gear.player):
			return
		field_menu.open(gear,false,false,van.trunk)
	_show_panel(field_menu)


func open_contact(id: String) -> void:
	_show_panel(phone)
	phone.open_person(id)


## Angeheuerte Leute und Sicherheit (home_panel.gd).
func open_people(key := "", man := 0) -> void:
	_show_panel(home_panel)
	home_panel.open(key,man)


func open_remodel(key: String) -> void:
	var view := get_viewport().get_visible_rect().size
	_show_panel(plan_editor)
	plan_editor.size = Vector2(minf(1040,view.x-30),minf(690,view.y-30))
	plan_editor.position = (view-plan_editor.size)*0.5
	plan_editor.open(self,key)


func open_car_paint(car: Node3D, price: int) -> void:
	_show_panel(paint_view)
	if not paint_view.buy_wanted.is_connected(_buy_car):
		paint_view.buy_wanted.connect(_buy_car)
	paint_view.open_car(car,price,players.get_node(str(multiplayer.get_unique_id())).gear,mod_garage.MOUNT)
	var cost: int = mod_garage.price_for(car)
	paint_view._buy.visible = cost>0
	paint_view._buy.text = "Wagen kaufen · $%d" % cost


func _buy_car() -> void:
	# Erst die Ansicht zu (Vorschau zurücknehmen), dann kaufen. Die Garage bleibt so lange belegt.
	_paint_done = true
	_show_panel(null)
	mod_garage.buy()


func open_gun_paint(id: StringName) -> void:
	var player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player or not player.gear._weapons.has(id):
		return
	var parts: Dictionary = player.gear._weapons[id].parts
	var paint: Dictionary = player.gear.finish(id)
	_show_panel(paint_view)
	paint_view.open_gun(id,parts,paint,market.GUN_PAINT)


## Kleidung im Laden gestalten: Farbe je Teil, Muster, Aufkleber.
func open_cloth_paint(id: StringName) -> void:
	var player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		_show_panel(paint_view)
		paint_view.open_cloth(id,player,market.DYE_PRICE)


func _paint_finished(job: Dictionary) -> void:
	var car_job := is_instance_valid(paint_view.car)
	var gun: StringName = paint_view.weapon
	var before: Dictionary = paint_view._start.duplicate()
	var extras: Dictionary = paint_view.mods.duplicate()
	_paint_done = true
	_show_panel(null)
	if car_job:
		mod_garage.finish(job,extras)
	elif job!=before:
		market.paint_gun(gun,job)


func open_service_dialog(gear: Node, item: StringName) -> void:
	service_dialog.begin(gear, item)
	_show_panel(service_dialog)


func _finish_service_dialog(item: StringName) -> void:
	var gear := service_dialog.gear
	var wheel: int = gear.service_wheel if is_instance_valid(gear) else -1
	var vehicle: Node = gear.service_car if is_instance_valid(gear) else null
	var level: float = service_dialog.fuel_level()
	_show_panel(null)
	if is_instance_valid(gear) and is_instance_valid(vehicle):
		var error: String = vehicle.request_service(item, wheel, level)
		if not error.is_empty():
			gear.notice(error)



func _refresh_hint() -> void:
	hint.text = "%s  Menü" % Bindings.display_name(&"pause_menu")
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player and local_player.get("hud"):
		local_player.hud.queue_redraw()


func apply_current_appearance() -> void:
	var profile := profiles.current()
	var peer := multiplayer.get_unique_id()
	var player := players.get_node_or_null(str(peer))
	if not in_game or not player or profile.is_empty():
		return
	if multiplayer.is_server():
		_change_appearance(peer,profile)
	else:
		_request_appearance.rpc_id(1,profile)


@rpc("any_peer","call_remote","reliable")
func _request_appearance(profile: Dictionary) -> void:
	if multiplayer.is_server():
		_change_appearance(multiplayer.get_remote_sender_id(),profile)


func _change_appearance(peer: int,raw: Dictionary) -> void:
	var profile := Profiles.sanitize(raw)
	var player := players.get_node_or_null(str(peer))
	if not in_game or not player or profile.is_empty():
		return
	if not player.appearance.is_empty() and str(player.appearance.get("id",""))!=profile.id:
		return
	if peer!=multiplayer.get_unique_id():
		_guest_profiles[peer] = profile
	_receive_appearance(peer,profile)
	var property_changed := false
	for owner in property_owners.values():
		if owner.id==profile.id:
			owner.name = profile.name
			owner.color = Profiles.badge(profile)
			property_changed = true
	if not multiplayer.get_peers().is_empty():
		_receive_appearance.rpc(peer,profile)
		if property_changed:
			_receive_property_owners.rpc(property_owners)


@rpc("authority","call_remote","reliable")
func _receive_appearance(peer: int,profile: Dictionary) -> void:
	var player := players.get_node_or_null(str(peer))
	if player:
		player.update_appearance(profile)


func _make_player(peer_id: int) -> Node:
	var player := PLAYER.instantiate()
	player.name = str(peer_id)
	player.set_multiplayer_authority(peer_id)
	player.set("input_enabled", _active_panel == null)
	player.set("map_movement",_active_panel==world_map)
	player.set("field_site", field_site)
	var slot: int = _guest_slots.get(peer_id,0 if peer_id==1 else 1)
	player.position = Vector3(-47.5+slot*2.1,1.0,15.6)
	if peer_id != 1:
		player.set("jacket_color", Color("#44a6ae" if slot==1 else "#9774d2"))
	var is_local := peer_id==multiplayer.get_unique_id()
	var appearance: Dictionary = profiles.current() if is_local else _guest_profiles.get(peer_id,{})
	if not appearance.is_empty():
		player.appearance = appearance.duplicate()
		player.jacket_color = Profiles.color(appearance,"skin")
	return player


func _clear_players() -> void:
	groups.reset()
	taxi.reset()
	casino.reset()
	if bar.transitioning():
		bar.cancel_session()
	if is_instance_valid(bar.cast):
		bar.cast.reset()
	motion_peer = 0
	_motion_targets.clear()
	_ready_peers.clear()
	_guest_profiles.clear()
	_guest_slots.clear()
	_guest_keys.clear()
	_guest_saves.clear()
	_pending_saves.clear()
	saving = false
	if _active_panel == field_menu:
		_show_panel(null)
	for player in players.get_children():
		players.remove_child(player)
		player.queue_free()


func _set_session_active(active: bool) -> void:
	host_button.disabled = active
	join_button.disabled = active
	leave_button.disabled = not active
	address.editable = not active
	lobby_start.visible = active and multiplayer.is_server() and not in_game
	lobby_start.disabled = _guest_profiles.is_empty()
	lobby_save.visible = not active or multiplayer.is_server() and not in_game
	lobby_back.visible = not in_game
	$Interface/Menu/Fields/Actions/Resume.visible = in_game
	lobby_box.refresh()


func _start_solo(message: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_clear_players()
	field_site.reset_session()
	population.reset_session()
	crime.reset_session()
	market.reset_session()
	_receive_property_owners({})
	security.reset_session()
	gore.reset_session()
	traffic_stops.reset_session()
	races.reset_session()
	police_moves.reset_session()
	resting.reset_session()
	home_use.reset_session()
	web_tv.reset_session()
	shove.reset_session()
	ordnance.reset_session()
	locks.reset_session()
	secret.reset_session()
	tumble.reset_session()
	characters.reset_session()
	villains.reset_session()
	guests.reset_session()
	gangs.reset_session()
	extras.reset_session()
	quests.reset_session()
	alleys.reset_session()
	events.reset_session()
	undercity.reset_session()
	canals.reset_session()
	facility.reset_session()
	kuro.reset_session()
	plots.reset_session()
	home_tech.reset_session()
	fuel_stations.reset_session()
	staff.reset_session()
	raids.reset_session()
	climbing.reset_session()
	under_guide.reset_session()
	diving.reset_session()
	cries.reset_session()
	vents.reset_session()
	stims.reset_session()
	hideout.reset_session()
	fbi.reset_session()
	world_xp.reset_session()
	tanks.reset_session()
	power.reset_session()
	wounds.reset_session()
	remains.reset_session()
	mod_garage.reset_session()
	workshop.reset_session()
	storage.reset_session()
	execution.reset_session()
	knockout.reset_session()
	tipoff.reset_session()
	brawl.reset_session()
	intro.reset_session()
	cover.reset_session()
	street_cops.reset_session()
	bodies.reset_session()
	transit.reset_session()
	military_base.reset_session()
	if heist:
		heist.reset_session()
	clock.sync_clock(CountyClock.START)
	players.add_child(_make_player(1))
	_set_session_active(false)
	status.text = message


## Ohne Angabe die lokale Sitzung auf PORT. online_rooms.gd bringt seine fertige Verbindung mit.
func _host(peer: ENetMultiplayerPeer = null) -> void:
	if not peer:
		peer = ENetMultiplayerPeer.new()
		var result := peer.create_server(PORT, MAX_PLAYERS-1, 2)
		if result != OK:
			status.text = "Host konnte UDP-Port %s nicht öffnen (%s)." % [PORT, error_string(result)]
			return
	if in_game and multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		# Das laufende Spiel bleibt, wie es ist, und wird nur für Mitspieler geöffnet.
		multiplayer.multiplayer_peer = peer
		_set_session_active(true)
		status.text = "Dein Spiel ist offen. Mitspieler steigen direkt ein."
		return
	_clear_players()
	field_site.reset_session()
	population.reset_session()
	crime.reset_session()
	market.reset_session()
	_receive_property_owners({})
	security.reset_session()
	gore.reset_session()
	traffic_stops.reset_session()
	races.reset_session()
	police_moves.reset_session()
	resting.reset_session()
	home_use.reset_session()
	web_tv.reset_session()
	shove.reset_session()
	ordnance.reset_session()
	locks.reset_session()
	secret.reset_session()
	tumble.reset_session()
	characters.reset_session()
	villains.reset_session()
	guests.reset_session()
	gangs.reset_session()
	extras.reset_session()
	quests.reset_session()
	alleys.reset_session()
	events.reset_session()
	undercity.reset_session()
	canals.reset_session()
	facility.reset_session()
	kuro.reset_session()
	plots.reset_session()
	home_tech.reset_session()
	fuel_stations.reset_session()
	staff.reset_session()
	raids.reset_session()
	climbing.reset_session()
	under_guide.reset_session()
	diving.reset_session()
	cries.reset_session()
	vents.reset_session()
	stims.reset_session()
	hideout.reset_session()
	fbi.reset_session()
	world_xp.reset_session()
	tanks.reset_session()
	power.reset_session()
	wounds.reset_session()
	remains.reset_session()
	mod_garage.reset_session()
	workshop.reset_session()
	storage.reset_session()
	execution.reset_session()
	knockout.reset_session()
	tipoff.reset_session()
	brawl.reset_session()
	intro.reset_session()
	cover.reset_session()
	street_cops.reset_session()
	bodies.reset_session()
	transit.reset_session()
	military_base.reset_session()
	if heist:
		heist.reset_session()
	clock.sync_clock(CountyClock.START)
	multiplayer.multiplayer_peer = peer
	in_game = false
	_set_session_active(true)
	status.text = "Crew: 1 / %d   ·   Warte auf Mitspieler." % MAX_PLAYERS


func _join(peer: ENetMultiplayerPeer = null, target := "") -> void:
	if not peer:
		target = address.text.strip_edges()
		if target.is_empty():
			status.text = "Gib die IP-Adresse des Hosts ein."
			return
		peer = ENetMultiplayerPeer.new()
		var result := peer.create_client(target, PORT, 2)
		if result != OK:
			status.text = "Verbindung konnte nicht gestartet werden (%s)." % error_string(result)
			return
	_refused = ""
	if in_game and multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		save_checkpoint(true)
	_clear_players()
	field_site.reset_session()
	population.reset_session()
	crime.reset_session()
	market.reset_session()
	_receive_property_owners({})
	security.reset_session()
	gore.reset_session()
	traffic_stops.reset_session()
	races.reset_session()
	police_moves.reset_session()
	resting.reset_session()
	home_use.reset_session()
	web_tv.reset_session()
	shove.reset_session()
	ordnance.reset_session()
	locks.reset_session()
	secret.reset_session()
	tumble.reset_session()
	characters.reset_session()
	villains.reset_session()
	guests.reset_session()
	gangs.reset_session()
	extras.reset_session()
	quests.reset_session()
	alleys.reset_session()
	events.reset_session()
	undercity.reset_session()
	canals.reset_session()
	facility.reset_session()
	kuro.reset_session()
	plots.reset_session()
	home_tech.reset_session()
	fuel_stations.reset_session()
	staff.reset_session()
	raids.reset_session()
	climbing.reset_session()
	under_guide.reset_session()
	diving.reset_session()
	cries.reset_session()
	vents.reset_session()
	stims.reset_session()
	hideout.reset_session()
	fbi.reset_session()
	world_xp.reset_session()
	tanks.reset_session()
	power.reset_session()
	wounds.reset_session()
	remains.reset_session()
	mod_garage.reset_session()
	workshop.reset_session()
	storage.reset_session()
	execution.reset_session()
	knockout.reset_session()
	tipoff.reset_session()
	brawl.reset_session()
	intro.reset_session()
	cover.reset_session()
	street_cops.reset_session()
	bodies.reset_session()
	transit.reset_session()
	military_base.reset_session()
	if heist:
		heist.reset_session()
	multiplayer.multiplayer_peer = peer
	in_game = false
	_set_session_active(true)
	status.text = "Verbinde mit %s …" % target


func _leave() -> void:
	if online.state!=online.IDLE and not multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		# Raumsuche abgebrochen, bevor etwas verbunden war: Das eigene Spiel läuft einfach weiter.
		online.leave()
		open_lobby()
		status.text = ""
		return
	_return_home()
	open_lobby()


func _configure_link(peer_id: int) -> void:
	if not multiplayer.is_server() and peer_id!=1:
		return
	var transport := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if transport:
		var link := transport.get_peer(peer_id)
		if link:
			# Allow a stalled frame or a VPN retransmission without ending the session.
			link.set_timeout(32,30000,90000)
			link.ping_interval(500)
			_link_started_ms = Time.get_ticks_msec()
			_last_rtt_ms = 0


func _connected() -> void:
	online.connected()
	status.text = "Verbunden. Warte auf den Host."
	_ready_for_lobby.rpc_id(1,profiles.current())


@rpc("any_peer","call_remote","reliable")
func _ready_for_lobby(appearance := {}) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or peer not in multiplayer.get_peers() or _guest_profiles.has(peer):
		return
	var slot := 2 if 1 in _guest_slots.values() else 1
	_guest_slots[peer] = slot
	_guest_profiles[peer] = Profiles.sanitize(appearance)
	var key := str(_guest_profiles[peer].get("id","slot_%d" % slot))
	# Two local test windows may be using the same profile.
	_guest_keys[peer] = key+"#2" if key in _guest_keys.values() else key
	if in_game:
		_spawn_guests()
	_refresh_crew()


func _refresh_crew() -> void:
	lobby_start.disabled = _guest_profiles.is_empty()
	var message := "Crew: %d / %d" % [1+_guest_profiles.size(),MAX_PLAYERS]
	status.text = message + ("   ·   Sitzung kann starten." if not in_game and not lobby_start.disabled else "")
	if _drift!="":
		status.text += "\n"+_drift
	for peer in _guest_profiles:
		if peer in multiplayer.get_peers():
			_crew_status.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _crew_status(message: String) -> void:
	status.text = message + ("   ·   Warte auf den Host." if not in_game else "")


func _connection_failed() -> void:
	if online.still_trying():
		return
	_leave()
	status.text = _refused if _refused!="" else "Verbindung fehlgeschlagen. Prüfe IP und UDP-Port %s." % PORT


## Karte der Gegenseite: Nur bei gleicher Versionsnummer geht es weiter. Läuft noch vor allen anderen Nachrichten.
func _check_version(peer: int,raw: PackedByteArray) -> void:
	var api := multiplayer as SceneMultiplayer
	var other = JSON.parse_string(raw.get_string_from_utf8()) if raw.size()<400 else null
	var clash := Version.clash(other if other is Dictionary else {})
	if clash!="":
		_refused = clash
		if multiplayer.is_server():
			status.text = "Mitspieler abgewiesen. "+clash
			# Etwas warten, damit unsere Karte noch ankommt und drüben dieselbe Meldung steht.
			await get_tree().create_timer(1.5).timeout
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer and peer in api.get_authenticating_peers():
				api.disconnect_peer(peer)
		else:
			_give_up_join.call_deferred(clash)
		return
	var drift := Version.drift(other)
	if drift!="":
		push_warning(drift)
		_drift = drift
	api.complete_auth(peer)


var _drift := ""


func _give_up_join(reason: String) -> void:
	online.state = online.IDLE
	_leave()
	status.text = reason


## Die Gegenseite hat keine Versionskarte geschickt: Sie hat einen Stand von vor der Versionsprüfung.
func _version_silent(_peer: int) -> void:
	if _refused!="":
		return
	var text := "Die andere Seite hat eine ältere Spielversion ohne Versionsprüfung. Hier läuft %s." % Version.number()
	if multiplayer.is_server():
		status.text = "Mitspieler abgewiesen. "+text
	else:
		_refused = text
		_give_up_join.call_deferred(text)


func _log_disconnect(peer_id: int) -> void:
	if _link_started_ms<0:
		return
	var now := Time.get_ticks_msec()
	var actor := players.get_node_or_null(str(peer_id))
	var gap := -1
	if actor and actor._received_motion_ms>=0:
		gap = now-int(actor._received_motion_ms)
	print("Co-op disconnect: peer=%d session_ms=%d last_rtt_ms=%d last_motion_age_ms=%d" % [
		peer_id,now-_link_started_ms,_last_rtt_ms,gap])
	_link_started_ms = -1


func _server_disconnected() -> void:
	_log_disconnect(1)
	_leave()
	status.text = _refused if _refused!="" else "Verbindung zum Host getrennt."


func _start_coop() -> void:
	if not multiplayer.is_server() or _guest_profiles.is_empty() or in_game:
		return
	var data := {}
	if lobby_save.selected>0:
		data = Checkpoint.read(lobby_save.get_item_metadata(lobby_save.selected))
		if data.is_empty():
			status.text = "Spielstand konnte nicht geladen werden."
			return
	in_game = true
	players.add_child(_make_player(1))
	if not data.is_empty():
		Checkpoint.restore_county(self,data.world)
		Checkpoint.restore_character(players.get_node("1"),data.host)
		_enter_run(data,lobby_save.get_item_metadata(lobby_save.selected))
		starter.grant(1)
	else:
		_new_run()
		starter.grant(1)
		starter.wake(players.get_node("1"))
	_spawn_guests()
	_show_panel(null)


func _spawn_guests() -> void:
	for peer in _guest_profiles:
		if not players.has_node(str(peer)):
			players.add_child(_make_player(peer))
	for peer in _guest_profiles:
		_prepare_roster.rpc_id(peer,profiles.current(),_guest_profiles,_guest_slots)


@rpc("authority","call_remote","reliable")
func _prepare_roster(host_profile: Dictionary, guests: Dictionary, slots: Dictionary) -> void:
	_guest_slots = slots
	_guest_profiles = guests
	for id in [1]+guests.keys():
		if not players.has_node(str(id)):
			var player := _make_player(id)
			if id==1 and not host_profile.is_empty():
				player.appearance = Profiles.sanitize(host_profile)
				player.jacket_color = Profiles.color(player.appearance,"skin")
			players.add_child(player)
	_roster_ready.rpc_id(1,guests.keys())


func motion_targets() -> PackedInt32Array:
	if _motion_targets.is_empty() and motion_peer!=0:
		return PackedInt32Array([motion_peer])
	return _motion_targets


@rpc("authority","call_remote","reliable")
func _set_motion_targets(ids: PackedInt32Array) -> void:
	_motion_targets = ids
	motion_peer = ids[0] if not ids.is_empty() else 0


func _sync_motion_targets() -> void:
	# Only send movement after the receiver has created that player's RPC node.
	_set_motion_targets(PackedInt32Array(_ready_peers.keys()))
	for peer in _ready_peers:
		var ids := PackedInt32Array([1])
		for other in _ready_peers:
			if other!=peer and peer in _ready_peers[other]:
				ids.append(other)
		_set_motion_targets.rpc_id(peer,ids)


@rpc("any_peer","call_remote","reliable")
func _roster_ready(roster: Array) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and in_game and _guest_profiles.has(peer_id) and players.has_node(str(peer_id)):
		var initial := not _ready_peers.has(peer_id)
		_ready_peers[peer_id] = roster
		_sync_motion_targets()
		if not initial:
			return
		var guest_key := _save_key(peer_id)
		if _guest_slots[peer_id]==1 and _guest_saves.has("") and not _guest_saves.has(guest_key):
			_guest_saves[guest_key] = _guest_saves[""]
			_guest_saves.erase("")
		var guest_checkpoint: Dictionary = _guest_saves.get(guest_key,{}).duplicate(true)
		if guest_checkpoint.has("crime"):
			crime.states[peer_id] = guest_checkpoint.crime
		if guest_checkpoint.has("wallet"):
			market._set_account(peer_id,guest_checkpoint.wallet)
		city.sync_layouts(peer_id)
		starter.grant(peer_id)
		_receive_property_owners.rpc_id(peer_id,property_owners)
		business.sync_peer(peer_id)
		field_site.sync_peer(peer_id)
		crime.sync_peer(peer_id)
		market.sync_peer(peer_id)
		if is_instance_valid(bar.cast):
			bar.cast.sync_peer(peer_id)
		extras.sync_peer(peer_id)
		quests.sync_peer(peer_id)
		world_xp.sync_peer(peer_id)
		events.sync_peer(peer_id)
		undercity.sync_peer(peer_id)
		canals.sync_peer(peer_id)
		facility.sync_peer(peer_id)
		kuro.sync_peer(peer_id)
		plots.sync_peer(peer_id)
		raids.sync_peer(peer_id)
		gangs.sync_peer(peer_id)
		races._share_heirs.rpc_id(peer_id,races.heirs)
		military_base.sync_peer(peer_id)
		taxi.sync_peer(peer_id)
		security.sync_test_sites(peer_id)
		security.gadgets.sync_peer(peer_id)
		vents.sync_peer(peer_id)
		stims.sync_peer(peer_id)
		hideout.sync_peer(peer_id)
		casino.lounge.sync(peer_id)
		population.sync_response(peer_id)
		clock.sync_clock.rpc_id(peer_id,clock.minutes,clock.seconds())
		var stock := {}
		for key in field_site._loot:
			if field_site._loot[key].quantity!=field_site._loot[key].initial:
				stock[key] = field_site._loot[key].quantity
		var sent := guest_checkpoint.duplicate()
		sent.run = run_id
		sent.run_name = run_name
		_begin_guest.rpc_id(peer_id,sent,stock,security._opened)
		# Guest restoration resets the quest and position. Send live state afterwards.
		if heist:
			heist.sync_peer(peer_id)
		mod_garage.sync_peer(peer_id)
		resting.sync_peer(peer_id)
		tanks.sync_peer(peer_id)
		power.sync_peer(peer_id)
		groups.sync()
		_refresh_crew()


@rpc("authority","call_remote","reliable")
func _begin_guest(data: Dictionary,stock: Dictionary,locks: Dictionary) -> void:
	var peer := multiplayer.get_unique_id()
	if not players.has_node("1") or not players.has_node(str(peer)):
		return
	in_game = true
	security._opened = locks
	for key in stock:
		if field_site._loot.has(key):
			field_site._loot[key].quantity = stock[key]
			field_site._set_loot_visible(field_site._loot[key],stock[key]>0)
	run_id = str(data.get("run",""))
	run_name = str(data.get("run_name",""))
	if data.has("position"):
		Checkpoint.restore_character(players.get_node(str(peer)),data)
	else:
		starter.wake(players.get_node(str(peer)))
	restore_progress(data.get("progress",{}))
	status.text = "Crew: %d / %d" % [players.get_child_count(),MAX_PLAYERS]
	_show_panel(null)


func _peer_disconnected(peer_id: int) -> void:
	if peer_id==1:
		return
	_guest_profiles.erase(peer_id)
	_guest_slots.erase(peer_id)
	_guest_keys.erase(peer_id)
	_ready_peers.erase(peer_id)
	if multiplayer.is_server():
		business.finish(peer_id)
		_log_disconnect(peer_id)
		security._locks.erase(peer_id)
		if _pending_saves.has(peer_id):
			_pending_saves.clear()
			saving = false
			if _saving_auto:
				_auto_left = 15.0
			else:
				_save_notice("Speichern abgebrochen. Mitspieler getrennt.")
		for vehicle in get_tree().get_nodes_in_group("county_vehicle"):
			vehicle.release_peer(peer_id)
		field_site.release_pickup_claims(peer_id)
		_sync_motion_targets()
		_refresh_crew()
	var player := players.get_node_or_null(str(peer_id))
	if player:
		players.remove_child(player)
		player.queue_free()
	if multiplayer.is_server() and in_game:
		groups.depart(peer_id)
		if heist:
			heist.peer_departed(peer_id)
