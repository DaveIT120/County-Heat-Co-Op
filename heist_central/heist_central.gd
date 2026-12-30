extends Node3D

const L := preload("res://heist_central/central_layout.gd")
const Fence := preload("res://heist_central/central_fence.gd")
const Building := preload("res://heist_central/central_shell.gd")
const Quest := preload("res://heist_central/heist_quest.gd")
const Security := preload("res://heist_central/central_security.gd")
const Entries := preload("res://heist_central/central_entries.gd")
const Van := preload("res://heist_central/vesper_van.gd")
const Boss := preload("res://heist_central/central_boss.gd")
const Mole := preload("res://heist_central/drill_mole.gd")
const DRILL_PARKED_Z := 8.1
const Work := preload("res://heist_central/golden_work.gd")
const GLINT := preload("res://heist_central/objective_glint.gdshader")
const Cinema := preload("res://heist_central/heist_cinematic.gd")
const P := preload("res://prop_mesh.gd")
const Mat := preload("res://heist_central/central_materials.gd")
const PROFILE_FILE := "user://heist_central.cfg"
## Haltepunkte: a vor dem Lieferantentor (Pförtner), d neben dem Seilrutschen-Gestell (nicht darauf).
const VAN_STOPS := {"a":Vector2(-470,-517),"b":Vector2(-679,-603),"c":Vector2(-644,-635),"d":L.HILL+Vector2(-10,7),"e":Vector2(-628,-515.5)}
const ENTRY_POINTS := {"a":Vector3(37.8,0.93,23.1),"b":Vector3(12.5,0.93,5.2),"c":Vector3(2.9,4.52,12.0),
	"d":Vector3(29.5,22.93,1.9),"e":Vector3(18,0.93,26.75)}
const Voice := preload("res://voice_bank.gd")
const Sounds := preload("res://field_audio.gd")
const PART_NAMES := {"frame":"Bohrrahmen","motor":"Antrieb","cooling":"Kühlkreislauf"}

var world: Node3D
var fences: Node3D
var building: Node3D
var security: Security
var entries: Entries
var van: Van
var boss: Boss
var drill: Mole
var work: Work
var cinema: Cinema
var quest := Quest.new()
var inspection := false
var alarm_level: int:
	get: return quest.alarm
var crew: PackedInt32Array:
	get: return quest.crew
var _tick := 0.0
var _net_tick := 0.0
var _serial := 0
var _scene_seen := 0
var _deployment_token := ""
var _path := PackedVector3Array()
var _path_index := 0
var _moving := false
var _arrival := false
var _parts := {}
var _operations := {}
var _markers := {}
var _card_meshes := {}
## Mögliche Ablageorte der roten Ausweiskarte (lokal zum Gebäude): alle Schreibtische im Saal
## und die Polygonvitrine. Pro Einbruch lost der Host einen Platz aus.
const CARD_SPOTS := [
	Vector3(28.61,4.71,11.38),
	Vector3(10.25,0.20,10.1),Vector3(13.75,0.20,10.6),Vector3(19.75,0.20,10.1),Vector3(23.25,0.20,10.6),
	Vector3(9.75,0.20,13.9),Vector3(13.25,0.20,14.4),Vector3(20.25,0.20,13.9),Vector3(23.75,0.20,14.4),
	Vector3(10.25,0.20,18.1),Vector3(13.75,0.20,18.6),Vector3(19.75,0.20,18.1),Vector3(23.25,0.20,18.6),
]
var _part_nodes := {}
var _next_fault := 34.0
var _key := Node3D.new()
var _key_at := Vector3.ZERO
var _boss_at := Vector3.ZERO
var _boss_stage := 1
var _pending_scene := ""
var _display: Node3D
var _route_camera: Node3D
var _cellar_door := StaticBody3D.new()
var _notice := ""
var _notice_until := 0.0
var _planner: PopupPanel
var _drive_menu_shown := false
var _planner_for_drive := false
var _departure: PopupPanel
var _departure_box: VBoxContainer
var _departure_key := ""
var _fallen := {}
var _lock_popup: PopupPanel
var _lock_panel: Control
var _code_popup: PopupPanel
var _keypad: Control
var _security_hint: Label3D
var _route_info: Label
var _buttons: VBoxContainer
var _hud := CanvasLayer.new()
var _panel: PanelContainer
var _objective: Label
var _boss_panel: VBoxContainer
var _boss_bar: ProgressBar
var _damage_tail: ProgressBar
var _last_target := Vector2.INF
var _resume_checked := false
var _alarm_visual := -1
var _objective_glints: Array[MeshInstance3D] = []


func setup(host: Node3D) -> void:
	world = host
	# Keep the timeline and network clock running while the simulation is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.clock.process_mode = Node.PROCESS_MODE_ALWAYS
	fences = Fence.new()
	fences.name = "SecurityPerimeter"
	add_child(fences)
	fences.build(world.clock)
	building = Building.new()
	building.name = "Zentralamt"
	add_child(building)
	building.position = L.point(L.BUILDING.position,0.74)
	building.build(world.clock)
	building.display_time(world.clock.minutes)
	security = Security.new()
	security.process_mode = Node.PROCESS_MODE_PAUSABLE
	security.name = "Security"
	building.add_child(security)
	security.setup(self)
	entries = Entries.new()
	entries.name = "EntryRoutes"
	add_child(entries)
	entries.build(self)
	preload("res://sim_lod.gd").cap_range(entries,360.0)
	cinema = Cinema.new()
	cinema.name = "Cinematic"
	add_child(cinema)
	cinema.setup(self)
	_build_objects()
	_build_ui()
	_build_locks()
	var glint := QuadMesh.new()
	glint.size = Vector2(0.42,0.42)
	var material := ShaderMaterial.new()
	material.shader = GLINT
	for i in 3:
		var marker := MeshInstance3D.new()
		marker.name = "ObjectiveGlint%d" % i
		marker.mesh = glint
		marker.material_override = material
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.hide()
		add_child(marker)
		_objective_glints.append(marker)


func _build_objects() -> void:
	drill = Mole.new()
	building.add_child(drill)
	drill.position = Vector3(28.8,L.CELLAR,10)
	drill.build()
	work = Work.new()
	building.add_child(work)
	work.build()
	work.position = Vector3(33,L.CELLAR+1.145,10)
	work.hide()
	building.add_child(_key)
	P.box(_key,Vector3(0.074,0.036,0.21),Vector3.ZERO,building.mat.bronze)
	P.cylinder(_key,0.075,0.039,Vector3.BACK*0.12,building.mat.bronze)
	_key.hide()
	_marker("cellar",Vector3(2.52,1.02,6.54),Vector3(2.8,2.1,0.45))
	_marker("tower",Vector3(26.75,8.48,2.06),Vector3(0.33,2.10,1.44))
	_marker("drill",Vector3(28.65,L.CELLAR+1.25,10),Vector3(1.34,1.71,1.35))
	_marker("vault",Vector3(29.19,L.CELLAR+1.80,10),Vector3(0.45,0.81,0.76))
	_marker("key",Vector3.ZERO,Vector3.ONE*0.55)
	_marker("work",work.position+Vector3.UP*0.21,Vector3(0.85,1.19,0.81))
	_marker("roof_exit",L.ROOF_EXIT+Vector3.UP*0.40,Vector3(1.7,0.95,1.5))
	_build_ammo_crate()
	_marker("service",Vector3(36.31,1.16,24.92),Vector3(0.52,1.21,0.5))
	_marker("security_panel",Vector3(1.30,1.0,10.43),Vector3(0.63,0.68,1.24))
	_marker("card_blue",Vector3(1.46,0.87,10.82),Vector3(0.31,0.31,0.36))
	_marker("card_red",Vector3(28.61,4.71,11.38),Vector3(0.33,0.38,0.45))
	for card in ["card_blue","card_red"]:
		_card_meshes[card] = P.box(building,Vector3(0.11,0.022,0.070),_markers[card].position,P.material("#465f9d" if card=="card_blue" else "#993f37"))
	building.add_child(_cellar_door)
	_cellar_door.position = Vector3(2.5,1.06,6.56)
	Mat.solid(_cellar_door,_cellar_door,Vector3(2.75,2.14,0.13),Vector3.ZERO,building.mat.iron)
	P.box(_cellar_door,Vector3(0.15,0.22,0.035),Vector3(1.18,0.10,0.09),building.mat.bronze)
	_security_hint = Label3D.new()
	_security_hint.font_size = 60
	_security_hint.pixel_size = 0.0038
	_security_hint.outline_size = 0
	_security_hint.modulate = Color("#241710")
	building.add_child(_security_hint)
	_security_hint.position = Vector3(1.45,1.56,12.76)
	P.box(building,Vector3(0.57,0.18,0.029),_security_hint.position-Vector3.BACK*0.024,building.mat.trim)


func _marker(action: String,position: Vector3,size: Vector3) -> void:
	var area := P.area(building,size,position,StringName("heist_"+action))
	area.collision_layer = 0
	_markers[action] = area


func _enable(action: String,enabled: bool) -> void:
	_markers[action].collision_layer = 2 if enabled else 0


func _make_van() -> void:
	if is_instance_valid(van):
		return
	van = Van.new()
	van.name = "VespersVan"
	add_child(van)
	van.build()
	preload("res://vehicle_engine_sound.gd").attach(van,Vector3(0,0.9,Van.FRONT+0.6),8.0,-18.0)
	var outside: Vector3 = world.bar.outside
	var land := world.get_node("Landscape")
	var edge: Dictionary = land.roads.travel.start_edge(Vector2(outside.x,outside.z))
	var at := outside+Vector3(4.5,-0.87,1.1)
	if not edge.is_empty() and edge.at.distance_to(Vector2(outside.x,outside.z))<27.0:
		var lane: Vector2 = edge.at+edge.direction.orthogonal()*4.4
		at = Vector3(lane.x,land._ground_y(lane.x,lane.y)+0.085,lane.y)
		van.rotation.y = atan2(-edge.direction.x,-edge.direction.y)
	van.global_position = at
	van.opened = true
	var keys := PART_NAMES.keys()
	for i in keys.size():
		var at_part := Vector3(-0.45+i*0.42,0.88,2.78)
		var area := P.area(van,Vector3(0.30,0.31,0.42),at_part,StringName("heist_part_"+keys[i]))
		var box := P.box(van,Vector3(0.245,0.16,0.22),at_part,building.mat.iron)
		_part_nodes[keys[i]] = {"marker":area,"mesh":box}


func spawn_van_preview(player: Node3D) -> String:
	if not multiplayer.is_server():
		return "Den Missionsvan kann der Host zur Vorschau spawnen."
	var preview := Van.new()
	add_child(preview)
	preview.build()
	preview.global_position = player.global_position-player.global_basis.z*5.0-Vector3.UP*0.90
	for node in preview.get_children():
		if node is Area3D:
			node.collision_layer = 0
	return "Vespers schwarzer Van wurde als Vorschau gespawnt."


func _process(delta: float) -> void:
	_tick += delta
	if _tick>=0.25:
		_tick = 0.0
		building.display_time(world.clock.minutes)
		fences.update_lights(world.clock.seconds())
		_update_objective_glints()
		var nearby := false
		var center: Vector3 = L.point(L.BUILDING.get_center())
		var radius := 180.0 if is_instance_valid(building.interior) else 160.0
		for player in world.players.get_children():
			if player.global_position.distance_squared_to(center)<radius*radius:
				nearby = true
				break
		building.set_detailed(nearby)
		if inspection and nearby and security.deployment.is_empty():
			security.install(world.clock.day_index(),1)
	if multiplayer.is_server():
		if world.in_game and not _resume_checked and _player(multiplayer.get_unique_id()):
			_resume_checked = true
			if quest.phase==Quest.Phase.NONE and _save_data().get("offer_pending",false):
				quest.owner = multiplayer.get_unique_id()
				quest.crew = PackedInt32Array(_session_peers())
				quest.phase = Quest.Phase.OFFERED
				quest.repeat_run = int(_save_data().get("completed_count",0))>0
				_make_van()
				_publish()
		_tick_mission(delta)
		if _tick==0.0 and quest.phase==Quest.Phase.OFFERED and quest.scene.is_empty() and not quest.ready.is_empty():
			_check_departure()
		if is_instance_valid(boss) and quest.roof_reached and quest.scene.is_empty():
			boss.advance(delta)
	elif is_instance_valid(boss) and not boss.remote_coins.is_empty():
		boss.show_coins(boss.remote_coins,world.clock.seconds())
	_update_time_color()
	_pin_riders()
	_pose_minigame()
	_unstick_input(delta)
	_tick_revive(delta)
	_audio_tick()
	_update_carried_work()
	_draw_ui(delta)


## Sicherheitsnetz: Bleibt die Steuerung während der Mission gesperrt, obwohl weder Minispiel,
## Schloss, Zahlenfeld, Cinematic noch ein Menü offen ist, wird sie nach kurzer Zeit freigegeben.
var _stuck_input := 0.0

func _unstick_input(delta: float) -> void:
	var player := _player(multiplayer.get_unique_id())
	if not player or player.input_enabled or player.health<=0 or not quest.active() or multiplayer.get_unique_id() not in crew \
			or controls(player) or world.train_view or player.transit_seat.x>=0 or not _input_free():
		_stuck_input = 0.0
		return
	_stuck_input += delta
	if _stuck_input>0.6:
		_stuck_input = 0.0
		player.input_enabled = true
		_recapture()


# --- Missionsklang ------------------------------------------------------------------------------
# Läuft auf jedem Rechner aus dem synchronisierten Quest-Zustand: Loops (Bohrer, Alarmglocke,
# Turmuhr, Hallenraum) und Einzelklänge bei Zustandswechseln (Gitter ab, Zaun geschnitten, ...).
var _loops := {}
var _heard := {}
var _last_hour := -1


func _loop(id: StringName,at: Vector3,on: bool,reach: float,volume: float) -> void:
	var player: AudioStreamPlayer3D = _loops.get(id)
	if on and not player:
		player = AudioStreamPlayer3D.new()
		player.bus = &"Effects"
		player.stream = Sounds.track(id)
		player.max_distance = reach
		player.unit_size = reach*0.25
		player.volume_db = volume
		add_child(player)
		_loops[id] = player
	if not player:
		return
	player.global_position = at
	if on and not player.playing:
		player.play()
	elif not on and player.playing:
		player.stop()


## Alarmglocken: eine Quelle an jeder roten Rundumleuchte (innen) und an beiden Fassaden, dazu ein
## leiser, ortloser Grundton auf dem ganzen Gelände. Nah an einer Glocke wird es nicht zu laut
## (max_db), weiter weg bleibt der Alarm hörbar, weil immer eine Glocke in der Nähe ist.
const ALARM_FACADES := [Vector3(18,6.5,29.6),Vector3(18,6.5,-1.6),Vector3(-1.6,6.5,14),Vector3(37.6,6.5,20)]
var _alarm_bells: Array[AudioStreamPlayer3D] = []
var _alarm_bed: AudioStreamPlayer


func _alarm_sound(on: bool) -> void:
	if _alarm_bells.is_empty():
		var points: Array[Vector3] = []
		for light in building.alarm_nodes:
			points.append(light.global_position)
		for local in ALARM_FACADES:
			points.append(building.to_global(local))
		for at in points:
			var bell := AudioStreamPlayer3D.new()
			bell.bus = &"Effects"
			bell.stream = Sounds.track(&"heist_alarm")
			bell.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			bell.unit_size = 7.0
			bell.volume_db = -17.0
			bell.max_db = -13.0
			bell.max_distance = 75.0
			bell.panning_strength = 0.6
			add_child(bell)
			bell.global_position = at
			_alarm_bells.append(bell)
		_alarm_bed = AudioStreamPlayer.new()
		_alarm_bed.bus = &"Effects"
		_alarm_bed.stream = Sounds.track(&"heist_alarm")
		_alarm_bed.volume_db = -80.0
		add_child(_alarm_bed)
	var playing := _alarm_bells[0].playing
	if on and not playing:
		# Alle gleichzeitig starten, damit die Glocken im Takt bleiben.
		for bell in _alarm_bells:
			bell.play()
		_alarm_bed.play()
	elif not on and playing:
		for bell in _alarm_bells:
			bell.stop()
		_alarm_bed.stop()
	if on:
		var camera := get_viewport().get_camera_3d()
		var distance := camera.global_position.distance_to(building.to_global(Vector3(18,0,14))) if camera else INF
		# Grundton: auf dem Gelände -31 dB, bis 220 m langsam ausgeblendet.
		_alarm_bed.volume_db = lerpf(-31.0,-60.0,clampf((distance-90.0)/130.0,0.0,1.0))


func _edge(key: String,value: Variant) -> bool:
	var changed: bool = _heard.has(key) and _heard[key]!=value
	_heard[key] = value
	return changed


func _audio_tick() -> void:
	if not is_instance_valid(building):
		return
	var detailed := is_instance_valid(building.interior)
	_loop(&"heist_clock",building.to_global(Vector3(31.5,24.0,4.5)),detailed,22.0,-8.0)
	_loop(&"heist_hall",building.to_global(Vector3(18,2.0,14)),detailed,26.0,-20.0)
	var running: bool = quest.active() and quest.drill_parts.size()==3 and quest.fault.is_empty() and quest.drill_progress<100.0
	if is_instance_valid(drill):
		_loop(&"heist_drill",drill.global_position+Vector3.UP*0.8,running,34.0,-6.0)
		if _edge("drill",running):
			Sounds.play_at(self,&"heist_drill_start" if running else &"heist_drill_stop",drill.global_position,30.0,-6.0)
	var alarm: bool = quest.active() and quest.alarm>=2
	_alarm_sound(alarm)
	if _edge("alarm1",quest.alarm>=1) and quest.alarm>=1 and quest.active():
		Sounds.play_effect(self,&"heist_laser_trip",-8.0)
	# Stundenschlag der Turmuhr, weithin hörbar.
	var hour := int(world.clock.minutes/60.0)
	if _last_hour>=0 and hour!=_last_hour:
		for i in mini(3,1+posmod(hour,12)%3):
			get_tree().create_timer(i*2.4).timeout.connect(func():
				Sounds.play_at(self,&"heist_tower_bell",building.to_global(Vector3(31.5,25.5,4.5)),420.0,-2.0))
	_last_hour = hour
	var opened_count := quest.opened.size()
	if _edge("opened",opened_count) and opened_count>0:
		var latest: String = quest.opened[opened_count-1]
		var sound: StringName = {"drain":&"heist_grate_off","cut_outer":&"heist_wire_cut","cut_inner":&"heist_wire_cut",
			"cellar":&"heist_skill_done","tower":&"heist_keypad_ok","card_blue":&"heist_work","card_red":&"heist_work",
			"service":&"heist_van_slide","slide":&"heist_zipline","charge":&"heist_tower_bell"}.get(latest,&"heist_skill_done")
		var spot: Vector3 = entries.markers[latest].global_position if entries.markers.has(latest) else (_markers[latest].global_position if _markers.has(latest) else building.global_position)
		Sounds.play_at(self,sound,spot,60.0 if sound!=&"heist_tower_bell" else 420.0,-4.0)
	if _edge("work",quest.work_peer) and quest.work_peer!=0 and is_instance_valid(work):
		Sounds.play_at(self,&"heist_work",work.global_position,30.0,-6.0)
	if _edge("fault",quest.fault) and not quest.fault.is_empty() and is_instance_valid(drill):
		Sounds.play_at(self,&"heist_skill_miss",drill.global_position,30.0,-4.0,0.7)


## Einmalklang für alle Spieler (z. B. Boss-Angriffe, die nur der Host berechnet).
func world_sound(id: StringName,at: Vector3,reach := 40.0,volume := -6.0,pitch := 1.0) -> void:
	if multiplayer.get_peers().is_empty():
		_world_sound(id,at,reach,volume,pitch)
	else:
		_world_sound.rpc(id,at,reach,volume,pitch)


@rpc("authority","call_local","unreliable")
func _world_sound(id: StringName,at: Vector3,reach: float,volume: float,pitch: float) -> void:
	Sounds.play_at(self,id,at,reach,volume,pitch)


## Mitfahrer sitzen fest im Van: jedes Bild an den Sitz, auch die Mitspieler-Figuren (kein Nachziehen).
func _pin_riders() -> void:
	if not is_instance_valid(van):
		return
	for i in crew.size():
		var player := _player(crew[i])
		if not player or not controls(player) or quest.entry_pending or _climb>=0.0:
			continue
		var seat: Vector3 = van.seat(i)
		player.global_position = seat
		player.velocity = Vector3.ZERO
		if not player.is_multiplayer_authority():
			player._remote_position = seat
			player._remote_velocity = Vector3.ZERO
			player.rotation.y = seat_heading(i)


func seat_heading(index: int) -> float:
	return van.global_rotation.y+(-PI*0.5 if index%2==0 else PI*0.5)


func _tick_mission(delta: float) -> void:
	var now: float = world.clock.seconds()
	if not quest.scene.is_empty() and now>=quest.scene_ends:
		var ended: String = quest.scene
		quest.scene = ""
		match ended:
			"c3_confirm": _start_drive(VAN_STOPS[quest.route],true)
			"c4a","c4b","c4c","c4d","c4e": _enter_site()
			"c5_vault": _stage_tower_intro()
			"c5": _begin_roof_fight()
			"c8": _place_key()
			"c9": _debrief()
			"c10": _complete()
		_publish()
		if not _pending_scene.is_empty() and quest.scene.is_empty():
			var waiting := _pending_scene
			_pending_scene = ""
			_scene(waiting)
	if _moving:
		_move_van(delta)
	_tick_heat()
	if not quest.active() or not quest.scene.is_empty():
		return
	_tick_ladders(now)
	if _froze_world:
		return
	_tick_roof_ammo(now)
	var alive := 0
	var benched: Array = []
	for peer in crew:
		var player := _player(peer)
		if player and player.health>0 and _fallen.has(peer):
			benched.append(peer)
			continue
		if not player or player.health<=0:
			_fallen[peer] = true
			if quest.key_peer==peer and not quest.key_inserted:
				quest.key_peer = 0
			if quest.work_peer==peer:
				quest.work_peer = 0
				quest.work_dropped = true
				quest.work_at = work.global_position
			if _parts.has(peer):
				_parts.erase(peer)
			continue
		alive += 1
		_tick_drain(peer,player)
		var local := building.to_local(player.global_position)
		if local.y<L.CELLAR+2.0 and L.BUILDING.has_point(Vector2(player.global_position.x,player.global_position.z)):
			quest.shaft_reached = true
		if quest.scene.is_empty() and not quest.entry_pending and not quest.boss_awake and local.y>21.95 and local.x>27.0 and local.z<9.0 and local.z>0.0 and local.x<36.0:
			_start_boss(false)
	for peer in benched:
		_bench(peer)
	if alive==0 and not crew.is_empty():
		_fail()
		return
	_tick_operations(now)
	_tick_downed(now)
	if quest.drill_parts.size()==3 and quest.fault.is_empty() and quest.drill_progress<100.0:
		quest.drill_progress = minf(100.0,quest.drill_progress+delta*100.0/114.0)
		if quest.drill_progress>=_next_fault:
			quest.fault = "Überhitzung" if _next_fault<60.0 else "Bohrkrone blockiert"
			_next_fault = 72.0 if _next_fault<60.0 else INF
			_notice_crew("Vesper: Er klemmt. Kühlmittel, nicht Gebete.")
		if quest.drill_progress>=50.0 and not quest.boss_awake:
			_start_boss(true)
	_update_vault()
	_net_tick += delta
	if _net_tick>=0.25:
		_net_tick = 0.0
		_mask_crew()
		_publish()


## Kanal (Route b): Wer am Ende ankommt, löst die Ausstiegsszene aus. Wer aus der Rinne oder dem
## Kanal herausgefallen ist (unter die Sohle), wird an den Einstieg zurückgesetzt.
func _tick_drain(peer: int,player: CharacterBody3D) -> void:
	if quest.route!="b" or not quest.entry_pending:
		return
	var at := player.global_position
	if entries.in_drain(at,2.0) and at.y<L.FLOOR+entries.DRAIN_DEPTH-1.2:
		_place_peer(peer,entries.start_point("b",0))
		return
	if "drain" in quest.opened and quest.scene.is_empty() and "drain_exit" not in quest.opened and at.distance_to(entries.drain_end())<2.2:
		_finish_entry("drain_exit")


func _start_drive(goal: Vector2,arrival: bool) -> void:
	_path.clear()
	_path.append(van.global_position)
	var land := world.get_node("Landscape")
	var origin := Vector2(van.global_position.x,van.global_position.z)
	for segment in land.roads.travel.route(origin,goal):
		var at: Vector2 = segment.at
		var point := Vector3(at.x,land._ground_y(at.x,at.y)+0.08,at.y)
		if point.distance_squared_to(_path[-1])>1.0:
			_path.append(point)
	# Letztes Stück abseits der Straße: in kurze Schritte auf Geländehöhe teilen, damit der Van
	# über Hügel fährt statt durch die Luft oder durch den Boden.
	var last: Vector3 = _path[-1]
	var stretch := Vector2(last.x,last.z).distance_to(goal)
	var steps := maxi(1,ceili(stretch/3.0))
	for k in range(1,steps+1):
		var at := Vector2(last.x,last.z).lerp(goal,float(k)/steps)
		_path.append(Vector3(at.x,land._ground_y(at.x,at.y)+0.08,at.y))
	_path_index = 1
	_moving = true
	_arrival = arrival
	van.opened = false


func _move_van(delta: float) -> void:
	if _path_index>=_path.size():
		_finish_van_drive()
		return
	var goal := _path[_path_index]
	var old := van.global_position
	if old.distance_squared_to(goal)<0.48:
		_path_index += 1
		return
	var motion := old.direction_to(goal)
	var next := old.move_toward(goal,delta*(18.0 if _path.size()-_path_index>8 else 9.0))
	var land := world.get_node("Landscape")
	next.y = maxf(next.y,land._ground_y(next.x,next.z)+0.08)
	van.global_position = next
	van.rotation.y = lerp_angle(van.rotation.y,atan2(-motion.x,-motion.z),minf(1,delta*4.8))
	van.rotation.x = lerpf(van.rotation.x,clampf(motion.y,-0.14,0.14),minf(1,delta*4))
	if not multiplayer.get_peers().is_empty() and Engine.get_process_frames()%3==0:
		_van_pose.rpc(van.global_position,van.rotation)


# --- Sturm nach dem Boss ---------------------------------------------------------------------------
## Haltepunkt vor dem Haupteingang (Weltkoordinaten): über das Ladehof-Tor, östlich am Hof entlang.
const ENTRANCE_ROUTE := [Vector2(-470,-519),Vector2(-470,-534),Vector2(-487,-546),Vector2(-487,-586),Vector2(-503,-587)]
const ROOF_AMMO := Vector3(9.4,L.ROOF,17.4)
var _heat_locks := {}
var _roof_ammo: Array[StringName] = []
var _next_roof_ammo := 0.0


## Olivgrüne Munitionskiste auf dem Dach (die Packen werden obendrauf abgelegt).
func _build_ammo_crate() -> void:
	var crate := Node3D.new()
	crate.name = "RoofAmmoCrate"
	building.add_child(crate)
	crate.position = ROOF_AMMO
	var olive := P.material("#3f4a2e",0.1,0.75)
	var dark := P.material("#2a3120",0.1,0.8)
	var metal := P.material("#8c8f86",0.7,0.35)
	var stencil := P.material("#d9c46a")
	P.box(crate,Vector3(1.10,0.48,0.62),Vector3(0,0.24,0),olive)
	var body := StaticBody3D.new()
	crate.add_child(body)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.14,0.54,0.66)
	shape.position.y = 0.27
	body.add_child(shape)
	P.box(crate,Vector3(1.14,0.07,0.66),Vector3(0,0.50,0),dark)
	for side in [-1.0,1.0]:
		P.box(crate,Vector3(0.05,0.40,0.64),Vector3(side*0.50,0.24,0),dark)
		P.box(crate,Vector3(0.16,0.04,0.05),Vector3(side*0.36,0.38,-0.33),metal)
		P.box(crate,Vector3(0.05,0.10,0.08),Vector3(side*0.58,0.30,0),metal)
	P.box(crate,Vector3(0.42,0.08,0.006),Vector3(0,0.28,-0.314),stencil)
	var label := Label3D.new()
	label.text = "MUNITION"
	label.font_size = 40
	label.pixel_size = 0.0032
	label.modulate = Color("#e8d27a")
	label.position = Vector3(0,0.15,-0.318)
	label.rotation.y = PI
	crate.add_child(label)


func _begin_assault() -> void:
	quest.assault = true
	# Das SEK bricht das Rolltor am Fluchttunnel auf: zweiter Weg ins Gewölbe (für beide Seiten).
	if "service" not in quest.opened:
		quest.opened.append("service")
	set_alarm(3)
	_notice_crew("Vesper: Wir bekommen Besuch. Kommt zum Eingang und holt die Teile für den Bohrer.")
	_drive_to_entrance()
	security.start_assault(world.clock.seconds())
	_publish()


func _drive_to_entrance() -> void:
	if not is_instance_valid(van):
		return
	_start_drive(ENTRANCE_ROUTE[0],false)
	var land := world.get_node("Landscape")
	for i in range(1,ENTRANCE_ROUTE.size()):
		var at: Vector2 = ENTRANCE_ROUTE[i]
		_path.append(Vector3(at.x,maxf(land._ground_y(at.x,at.y),L.FLOOR+0.06)+0.08,at.y))


## Sterne: während des Einbruchs gibt es keine. Ab dem Schlüssel bleiben es fest 4 (stärkste Einheit:
## SWAT), bis der Van mit dem Werk losfährt. Danach baut sich die Fahndung normal ab.
func _tick_heat() -> void:
	var wanted_level := -1
	if quest.active():
		# Erwischt (Alarm) vor dem Sturm: 1 Stern. Nach dem Schlüssel: fester Sturm mit 4 Sternen.
		wanted_level = 4 if quest.assault else (1 if quest.alarm>=2 else 0)
	for peer in crew:
		if int(_heat_locks.get(peer,-1))!=wanted_level:
			_heat_locks[peer] = wanted_level
			world.crime.set_heist_lock(peer,wanted_level)
	for peer in _heat_locks.keys():
		if peer not in crew:
			world.crime.set_heist_lock(peer,-1)
			_heat_locks.erase(peer)


## Munitionskiste auf dem Dach: alle 30 s zwei Magazine für die Primärwaffe (höchstens zwei Packen liegen).
func _tick_roof_ammo(now: float) -> void:
	if now<_next_roof_ammo:
		return
	_next_roof_ammo = now+30.0
	var site: Node = world.field_site
	_roof_ammo = _roof_ammo.filter(func(action: StringName): return site._pickups.has(action))
	if _roof_ammo.size()>=2:
		return
	var at := building.to_global(ROOF_AMMO+Vector3(-0.26+0.52*_roof_ammo.size(),0.62,0))
	_roof_ammo.append(site.spawn_collectible(&"primary_ammo",2,{},at))
	world_sound(&"heist_ratchet",at,22.0,-10.0)


func _finish_van_drive() -> void:
	_moving = false
	if _arrival and quest.phase==Quest.Phase.DRIVING:
		_arrival = false
		van.opened = true
		if quest.route=="a":
			_scene("c4a")
		else:
			_begin_infiltration()
	elif quest.active():
		van.opened = true
		_publish()


func _can_open_drive_menu() -> bool:
	return quest.phase==Quest.Phase.DRIVING and not quest.route.is_empty() and quest.scene.is_empty()


func _skip_drive() -> void:
	if not _can_open_drive_menu() or not _moving or not _arrival or _path.is_empty() or not is_instance_valid(van):
		return
	var destination := _path[-1]
	for i in range(_path.size()-2,-1,-1):
		var direction := (destination-_path[i]).slide(Vector3.UP)
		if direction.length_squared()>0.01:
			van.rotation = Vector3(0,atan2(-direction.x,-direction.z),0)
			break
	van.global_position = destination
	_path_index = _path.size()
	_finish_van_drive()


@rpc("authority","call_remote","unreliable_ordered")
func _van_pose(at: Vector3,heading: Vector3) -> void:
	if is_instance_valid(van) and not van.opened:
		van.global_position = at
		van.rotation = heading


func _roll_card_spot() -> void:
	if quest.card_spot<0:
		quest.card_spot = randi_range(0,CARD_SPOTS.size()-1)


func _begin_infiltration() -> void:
	_roll_card_spot()
	quest.phase = Quest.Phase.INFILTRATION
	quest.entry_pending = true
	quest.layout_day = world.clock.day_index()
	quest.difficulty = clampi(crew.size(),1,3)
	for i in crew.size():
		_place_peer(crew[i],entries.start_point(quest.route,i))
	_mask_crew()
	_publish()


func _enter_site(regroup := true) -> void:
	_roll_card_spot()
	quest.entry_pending = false
	quest.phase = Quest.Phase.LOUD if quest.route=="e" else Quest.Phase.INFILTRATION
	quest.layout_day = world.clock.day_index()
	quest.difficulty = clampi(crew.size(),1,3)
	var entry: Vector3 = ENTRY_POINTS[quest.route]
	if regroup:
		for i in crew.size():
			_place_peer(crew[i],building.to_global(entry+Vector3.RIGHT*i*0.82))
	_mask_crew()
	if quest.route=="e":
		set_alarm(2)
	elif quest.alarm>=2:
		_move_discovered_van()
	_notice_crew("Vesper: Ich warte hier. Lasst mich nicht zu lange warten, mein Tee wird kalt.")
	_publish()


func controls(player: CharacterBody3D) -> bool:
	if float(quest.ladder_times.get(player.get_multiplayer_authority(),-1.0))>=0.0:
		return true
	if _climb>=0.0 and player.is_multiplayer_authority():
		return true
	if not is_instance_valid(van) or player.get_multiplayer_authority() not in crew:
		return false
	return quest.phase in [Quest.Phase.BOARDING,Quest.Phase.DRIVING,Quest.Phase.EXTRACTED] or (quest.entry_pending and quest.scene in ["c4c","c4d"])


# --- Leiter (Route c): lokal geklettert, Position läuft über die normale Bewegungs-Synchronisation.
var _climb := -1.0
var _climb_step := 0.0


func _start_climb(from_bottom: bool) -> void:
	var player := _player(multiplayer.get_unique_id())
	if not player or _climb>=0.0:
		return
	_climb = 0.0 if from_bottom else 1.0
	player.velocity = Vector3.ZERO
	Sounds.play_effect(self,&"heist_ladder",-8.0)


func _tick_climb(player: CharacterBody3D,delta: float) -> void:
	var path: PackedVector3Array = entries.traversal_points("c")
	if path.size()<4:
		_climb = -1.0
		return
	var input := Input.get_axis("move_back","move_forward") if player.input_enabled else 0.0
	_climb = clampf(_climb+input*delta*0.32,0.0,1.0)
	# 0..0.8 Leiter, 0.8..1 über die Fensterbank.
	var at: Vector3
	if _climb<0.8:
		at = path[0].lerp(path[2],_climb/0.8)
	else:
		at = path[2].lerp(path[3],(_climb-0.8)/0.2)
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation.y = -PI*0.5
	if absf(input)>0.1:
		_climb_step += delta*absf(input)
		if _climb_step>0.42:
			_climb_step = 0.0
			Sounds.play_effect(self,&"heist_ladder",-12.0,randf_range(0.9,1.1))
	player._sync_cameras()
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	# Oben oder unten angekommen und weiter in die Richtung gedrückt: absteigen.
	if (_climb>=1.0 and input>0.1) or (_climb<=0.0 and input<-0.1):
		_climb = -1.0
		player.global_position = at+(Vector3(0.6,0.1,0) if at.distance_to(path[3])<0.1 else Vector3(-0.8,0.1,0))
	elif Input.is_action_just_pressed("jump") and _climb<0.8:
		_climb = -1.0


func tick_player(player: CharacterBody3D,delta := 1.0/60.0) -> void:
	if _climb>=0.0 and player.is_multiplayer_authority():
		_tick_climb(player,delta)
		return
	var index := maxi(0,crew.find(player.get_multiplayer_authority()))
	var climb := float(quest.ladder_times.get(player.get_multiplayer_authority(),-1.0))
	if climb>=0.0 or (quest.entry_pending and quest.scene in ["c4c","c4d"]):
		var path := entries.traversal_points(quest.route)
		if path.size()>1:
			var t: float = clampf((world.clock.seconds()-quest.scene_start-0.8*index)/maxf(0.1,quest.scene_ends-quest.scene_start-2.6),0.0,1.0)
			if climb>=0.0:
				t = clampf((world.clock.seconds()-climb)/(float(Cinema.DURATIONS.c4c)-2.6),0.0,1.0)
			var sample := t*(path.size()-1)
			var first := mini(floori(sample),path.size()-2)
			player.global_position = path[first].lerp(path[first+1],sample-first)
	else:
		player.ride_heist_seat(delta,van.seat(index),seat_heading(index))
		return
	player.velocity = Vector3.ZERO


func phase_is_active() -> bool:
	return quest.active()


func set_alarm(level: int) -> void:
	if not multiplayer.is_server():
		return
	level = clampi(level,0,3)
	if quest.alarm==level or (quest.alarm>=2 and level<quest.alarm):
		return
	quest.alarm = level
	if level>=2 and quest.phase==Quest.Phase.INFILTRATION:
		quest.phase = Quest.Phase.LOUD
	if level>=2:
		_move_discovered_van()
	if level==2:
		_notice_crew("Vesper: Jetzt kennt euch jeder. Holt das Werk und kommt zurück.")
	_publish()


func _move_discovered_van() -> void:
	if quest.route!="d" or quest.entry_pending or quest.assault or _moving or not is_instance_valid(van):
		return
	if Vector2(van.global_position.x,van.global_position.z).distance_to(VAN_STOPS.a)>2.0:
		_start_drive(VAN_STOPS.a,false)


func _session_peers() -> Array:
	var peers := [multiplayer.get_unique_id()]
	peers.append_array(multiplayer.get_peers())
	return peers


func night_required() -> bool:
	return quest.phase>=Quest.Phase.BOARDING and quest.phase<=Quest.Phase.DEBRIEF


func _ready_at_van(peer: int) -> bool:
	var member := _player(peer)
	return quest.ready.has(peer) and is_instance_valid(van) and is_instance_valid(member) and member.health>0 and not member.noclip and member.global_position.distance_to(van.global_position)<=5.0


func ready_count() -> Vector2i:
	var total := _session_peers().size()
	var count := 0
	for peer in _session_peers():
		if _ready_at_van(peer):
			count += 1
	return Vector2i(count,total)


func _check_departure() -> void:
	var counts := ready_count()
	if counts.x>=counts.y:
		_depart_now()


func _depart_now() -> void:
	var counts := ready_count()
	if quest.phase!=Quest.Phase.OFFERED or counts.x!=counts.y or counts.y==0:
		return
	quest.crew = PackedInt32Array(_session_peers())
	if not world.clock.night:
		world.clock.set_period("night")
	quest.ready = {}
	quest.phase = Quest.Phase.BOARDING
	if not multiplayer.get_peers().is_empty():
		_close_departure.rpc()
	_close_departure()
	_scene("c2")
	_publish()


@rpc("authority","call_remote","reliable")
func _open_departure() -> void:
	if _departure.visible:
		_refresh_departure()
		return
	_refresh_departure()
	_departure.popup_centered()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


@rpc("authority","call_remote","reliable")
func _close_departure() -> void:
	if is_instance_valid(_departure) and _departure.visible:
		_departure.hide()


func _refresh_departure() -> void:
	for child in _departure_box.get_children():
		_departure_box.remove_child(child)
		child.queue_free()
	var counts := ready_count()
	var title := Label.new()
	title.text = "DAS UHRWERK · Abfahrt"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_departure_box.add_child(title)
	var state := Label.new()
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state.add_theme_font_size_override("font_size",30)
	state.text = "Bereit  %d / %d" % [counts.x,counts.y]
	_departure_box.add_child(state)
	var names := PackedStringArray()
	for peer in _session_peers():
		var member := _player(peer)
		var name: String = str(member.appearance.get("name","Spieler %d" % peer)) if member and member.get("appearance") is Dictionary else "Spieler %d" % peer
		names.append(("✓ " if _ready_at_van(peer) else "… ")+name)
	var list := Label.new()
	list.text = "\n".join(names)
	list.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_departure_box.add_child(list)
	var mine := _ready_at_van(multiplayer.get_unique_id())
	var start := Button.new()
	start.text = "Bereit melden" if not mine else "Warte auf die anderen …"
	start.disabled = mine
	_departure_box.add_child(start)
	start.pressed.connect(func(): request("board"))
	var cancel := Button.new()
	cancel.text = "Abbrechen"
	_departure_box.add_child(cancel)
	cancel.pressed.connect(func():
		request("unready")
		_departure.hide())


func _player(peer: int) -> CharacterBody3D:
	return world.players.get_node_or_null(str(peer)) as CharacterBody3D


func request_offer(trust: int) -> void:
	var saved := _save_data()
	request("offer",{"trust":trust,"completed":int(saved.get("completed_count",0)),"day":int(saved.get("attempt_day",-1))})


func request(action: String,value: Variant = null) -> void:
	if action.begins_with("ladder_"):
		if is_downed(multiplayer.get_unique_id()):
			return
		_start_climb(action=="ladder_bottom")
		return
	if multiplayer.is_server():
		_handle(multiplayer.get_unique_id(),action,value)
	else:
		_request.rpc_id(1,action,value)


@rpc("any_peer","call_remote","reliable")
func _request(action: String,value: Variant) -> void:
	if multiplayer.is_server():
		_handle(multiplayer.get_remote_sender_id(),action,value)

func _handle(peer: int,action: String,value: Variant) -> void:
	var player := _player(peer)
	if not player or player.health<=0 or player.noclip:
		return
	if action in ["downed","revive_start","revive_cancel","revive_done"]:
		_handle_down(peer,player,action,value)
		return
	if is_downed(peer):
		return
	if action=="offer":
		var cast: Node3D = world.bar.cast
		if not cast or not value is Dictionary or int(value.get("trust",0))<1 or not world.gangs.clock_open() or quest.phase not in [Quest.Phase.NONE,Quest.Phase.COMPLETE,Quest.Phase.FAILED]:
			return
		var vesper: Node3D = cast.members.get("vesper")
		if not is_instance_valid(vesper) or player.global_position.distance_to(vesper.global_position)>cast.TALK_REACH:
			return
		if int(value.get("day",-1))==world.clock.day_index():
			_notice_peer(peer,"Vesper: Heute geht da nichts mehr. Komm morgen wieder.")
			return
		reset_session()
		quest.owner = peer
		quest.crew = PackedInt32Array(_session_peers())
		quest.phase = Quest.Phase.OFFERED
		quest.repeat_run = int(value.get("completed",0))>0
		for member in crew:
			_remember_offer(member,true)
		_make_van()
		_scene("c1")
		return
	if action=="board" and quest.phase==Quest.Phase.OFFERED and quest.scene.is_empty():
		# E am Van: bereit melden. Solo startet sofort, im Koop bei allen Spielern der Sitzung.
		if not is_instance_valid(van) or player.global_position.distance_to(van.global_position)>5.0:
			return
		if peer not in crew and crew.size()<world.MAX_PLAYERS:
			quest.crew.append(peer)
		quest.ready[peer] = true
		_check_departure()
		_publish()
		if quest.phase==Quest.Phase.OFFERED:
			if peer==multiplayer.get_unique_id():
				_open_departure()
			else:
				_open_departure.rpc_id(peer)
		return
	if action=="unready" and quest.phase==Quest.Phase.OFFERED:
		quest.ready.erase(peer)
		_publish()
		return
	if peer not in crew:
		return
	if action=="depart" and quest.phase==Quest.Phase.BOARDING and peer==quest.owner and quest.scene.is_empty():
		quest.phase = Quest.Phase.DRIVING
		_start_drive(Vector2(-684,-463),false)
		_scene("c3")
		return
	if action=="vote" and quest.phase==Quest.Phase.DRIVING and quest.route.is_empty() and Quest.ROUTES.has(value):
		quest.votes[peer] = value
		_publish()
		return
	if action=="confirm" and quest.phase==Quest.Phase.DRIVING and quest.route.is_empty() and peer==quest.owner:
		var selected: String = quest.vote_winner()
		if not selected.is_empty():
			quest.route = selected
			_moving = false
			_scene("c3_confirm")
		return
	if action=="skip_drive" and peer==quest.owner:
		_skip_drive()
		return
	if not quest.active() or not quest.scene.is_empty():
		return
	if float(quest.ladder_times.get(peer,-1.0))>=0.0:
		return
	if action.begins_with("route_"):
		_handle_entry(peer,action.trim_prefix("route_"),player)
		return
	if not quest.entry_pending and action.begins_with("part_"):
		_collect_part(peer,action.trim_prefix("part_"),player)
		return
	if action.begins_with("camera_") or action.begins_with("laser_"):
		if is_inf(float(quest.disabled_devices.get(StringName(action),0.0))):
			return
		var at := security.operation_position(StringName(action))
		if at.is_finite() and player.global_position.distance_to(at)<3.35:
			_start_skill(peer,at,action,"device")
		return
	if action=="cancel":
		_operations.erase(peer)
		_close_lock_peer(peer)
		return
	if action=="lock_tap":
		_lock_input(peer,player)
		return
	if action in ["minigame_done","minigame_noise"]:
		_minigame_result(peer,player,value,action=="minigame_noise")
		return
	if action=="code":
		_code_input(peer,player,value)
		return
	var area: Area3D = _markers.get(action)
	if action=="drop_work" and quest.work_peer==peer:
		quest.work_peer = 0
		quest.work_dropped = true
		var point := player.global_position-player.global_basis.z*0.68
		var query := PhysicsRayQueryParameters3D.create(point,point-Vector3.UP*2.7,1,[player.get_rid()])
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
		quest.work_at = floor_hit.get("position",point-Vector3.UP*0.8)+Vector3.UP*0.045
		_publish()
		return
	var rear := action=="van_rear" and not quest.entry_pending and is_instance_valid(van) and van.opened and player.global_position.distance_to(van.to_global(Vector3(0,1.0,2.8)))<3.6
	if not rear and (not area or area.collision_layer==0 or player.global_position.distance_to(area.global_position)>3.15):
		return
	match action:
		"cellar":
			if quest.entry_pending:
				return
			var lock: String = security.deployment.get("locks",{}).get("cellar","lockpick")
			if lock=="card_blue" and "card_blue" not in quest.opened:
				_notice_peer(peer,"Gewölbe: Die blaue Karte liegt im Sicherheitsraum.")
				return
			if lock=="lockpick":
				_start_lockpick(peer,area.global_position)
			elif lock=="keypad":
				_start_keypad(peer,area.global_position,"cellar")
			else:
				quest.opened.append("cellar")
		"tower":
			# Mit der roten Karte geht die Turmtür direkt auf; ohne Karte hilft nur der Code 1704.
			if "card_red" in quest.opened:
				quest.opened.append("tower")
				_notice_peer(peer,"Turmtür mit der roten Karte entriegelt.")
			else:
				_notice_peer(peer,"Turmtür: Rote Ausweiskarte fehlt – sie liegt irgendwo im Gebäude. Oder Code eingeben.")
				_start_keypad(peer,area.global_position,"tower")
		"card_blue","card_red","service":
			if action not in quest.opened:
				quest.opened.append(action)
				_notice_peer(peer,"Rolltor geöffnet." if action=="service" else "Ausweiskarte aufgenommen.")
		"security_panel":
			_start_skill(peer,area.global_position,"security_panel","security_panel")
		"drill":
			if not quest.fault.is_empty():
				_start_skill(peer,area.global_position,"fix","fix")
			elif _parts.has(peer):
				var part: String = _parts[peer]
				_parts.erase(peer)
				quest.drill_parts.append(part)
				if quest.drill_parts.size()==3:
					quest.phase = Quest.Phase.DRILLING
					set_alarm(2)
					_scene("c6")
			else:
				_notice_peer(peer,"Hol ein Bauteil aus dem Heck des Vans.")
		"key":
			if quest.boss_down and quest.key_peer==0 and not quest.key_inserted:
				quest.key_peer = peer
				if not quest.assault:
					_begin_assault()
		"roof_exit":
			_place_peer(peer,building.to_global(Vector3(21.3,L.CELLAR+0.95,9.65)))
		"vault":
			if quest.key_peer==peer and not quest.key_inserted:
				quest.key_inserted = true
			_update_vault()
		"work":
			if quest.phase in [Quest.Phase.VAULT_OPEN,Quest.Phase.ESCAPE] and quest.work_peer==0:
				quest.work_peer = peer
				quest.work_dropped = false
				quest.phase = Quest.Phase.ESCAPE
				_notice_crew("Vesper: Raus. Jetzt. Ich habe den Motor laufen.")
		"van_rear":
			if quest.phase==Quest.Phase.ESCAPE and quest.work_peer==peer and quest.boss_down:
				_extract()
			elif not _parts.has(peer):
				for part in PART_NAMES:
					if _collect_part(peer,part,player):
						return
				_notice_peer(peer,"Im Heck sind keine freien Bauteile.")
			else:
				_notice_peer(peer,"Bring das Bauteil zum Maulwurf.")
	_publish()


func _handle_entry(peer: int,action: String,player: CharacterBody3D) -> void:
	var marker: Area3D = entries.markers.get(action)
	if not quest.entry_pending or not marker or marker.collision_layer!=2 or player.global_position.distance_to(marker.global_position)>2.8:
		return
	if action=="ladder" and (crew.size()>1 or not quest.ladder_times.is_empty()):
		if not quest.ladder_times.has(peer):
			quest.ladder_times[peer] = world.clock.seconds()
			_publish()
		return
	if _operations.has(peer):
		var running: Dictionary = _operations[peer]
		# Läuft für diesen Einstieg schon ein Minispiel (Fenster wurde beim Spieler geschlossen),
		# wird es einfach neu geöffnet statt die Aktion stumm abzubrechen.
		if running.get("kind")=="skill" and running.get("then")=="entry_"+action:
			running.start = world.clock.seconds()
			running.end = running.start+240.0
			_send_minigame(peer,String(running.skill))
			return
		_operations.erase(peer)
		_notice_peer(peer,"Aktion unterbrochen.")
		return
	if action in ["cut_outer","cut_inner"] and fposmod(world.clock.seconds(),9.0)>3.0:
		_notice_peer(peer,"Warte auf die Dunkelphase des Scheinwerfers.")
		return
	if SKILLS.has(action):
		_start_skill(peer,marker.global_position,"entry_"+action,action)
		return
	var duration: float = {"slide":1.55}.get(action,0.0)
	_operations[peer] = {"kind":"entry_"+action,"end":world.clock.seconds()+duration,"at":marker.global_position}
	_notice_peer(peer,"Vorgang läuft. Bleib beim Einstieg.")


const BLAST_DELAY := 3.4


@rpc("authority","call_local","reliable")
func _gate_blast() -> void:
	fences.blast_gate("main")
	Sounds.play_at(self,&"car_blast",L.point(L.MAIN_GATE,1.5),120.0,-2.0,0.82)


func _tick_ladders(now: float) -> void:
	if not quest.entry_pending or quest.ladder_times.is_empty():
		return
	var changed := false
	var completed := 0
	for peer in crew:
		if not quest.ladder_times.has(peer):
			continue
		var started := float(quest.ladder_times[peer])
		if started>=0.0:
			if now-started<float(Cinema.DURATIONS.c4c):
				continue
			quest.ladder_times[peer] = -1.0
			_place_peer(peer,building.to_global(ENTRY_POINTS.c+Vector3.RIGHT*crew.find(peer)*0.82))
			changed = true
		completed += 1
	if completed==crew.size() and completed>0:
		quest.opened.append("ladder")
		quest.ladder_times.clear()
		_enter_site(false)
	elif changed:
		_publish()


func _finish_entry(action: String) -> void:
	if not quest.entry_pending or action in quest.opened:
		return
	quest.opened.append(action)
	if action in ["ladder","slide","charge","drain_exit"]:
		if action=="charge":
			set_alarm(2)
			# Zündung passend zum Countdown im Cinematic („Drei. Zwei. Glocke.“).
			get_tree().create_timer(BLAST_DELAY).timeout.connect(func():
				if quest.route=="e" and "charge" in quest.opened:
					_gate_blast.rpc())
		_scene("c4"+quest.route)
	else:
		_publish()


func _collect_part(peer: int,part: String,player: CharacterBody3D) -> bool:
	if not quest.assault:
		_notice_peer(peer,"Vesper: Erst der Direktor. Ohne seinen Schlüssel bringt der Bohrer nichts.")
		return false
	if not is_instance_valid(van) or not van.opened or part in quest.drill_parts or part in _parts.values() or _parts.has(peer):
		return false
	var fixture: Dictionary = _part_nodes.get(part,{})
	if fixture.is_empty() or player.global_position.distance_to(fixture.marker.global_position)>=2.9:
		return false
	_parts[peer] = part
	_notice_peer(peer,"%s aufgenommen. Bring das Teil zur Bohrmarkierung im Gewölbe." % PART_NAMES[part])
	_publish()
	return true


func _tick_operations(now: float) -> void:
	for peer in _operations.keys():
		var operation: Dictionary = _operations[peer]
		var player := _player(peer)
		# Minispiele: etwas Spielraum, damit Rückstoß oder Schubsen das offene Fenster nicht abbricht.
		var reach := 4.6 if operation.kind=="skill" else 3.42
		if not player or player.health<=0 or player.global_position.distance_to(operation.at)>reach:
			if operation.kind in ["lockpick","code","skill"]:
				_close_lock_peer(peer)
			_operations.erase(peer)
		elif now>=operation.end:
			if operation.kind in ["lockpick","code","skill"]:
				_close_lock_peer(peer)
				if operation.kind=="skill":
					_notice_peer(peer,"Zu langsam – noch einmal ansetzen.")
			else:
				_complete_operation(peer,String(operation.kind),now)
			_operations.erase(peer)


func _complete_operation(peer: int,kind: String,now: float) -> void:
	if kind=="security_panel":
		for item in security.lasers:
			_disable_device(item,now+180.0)
		for item in security.cameras:
			_disable_device(item,now+120.0)
		_notice_peer(peer,"Kameras und Laser vorübergehend abgeschaltet.")
	elif kind.begins_with("entry_"):
		_finish_entry(kind.trim_prefix("entry_"))
	elif kind=="fix":
		quest.fault = ""
		_notice_peer(peer,"Der Maulwurf läuft weiter.")
	elif kind=="cellar":
		quest.opened.append("cellar")
	else:
		_disable_device(StringName(kind),now+65.0)
		_notice_peer(peer,"Gerät vorübergehend deaktiviert.")


func _disable_device(id: StringName,until: float) -> void:
	quest.disabled_devices[id] = maxf(until,float(quest.disabled_devices.get(id,0.0)))


func damage_camera(id: StringName) -> bool:
	if not multiplayer.is_server() or not security.cameras.has(id):
		return false
	quest.disabled_devices[id] = INF
	if quest.active():
		set_alarm(2)
	_publish()
	return true


func send_awareness(peer: int,data: Array) -> void:
	var values: Array[Dictionary] = []
	# Kamera-/Personen-Meter nur während eines laufenden Einbruchs (oder der Besichtigung).
	if quest.active() or inspection:
		values.assign(data)
	if peer==multiplayer.get_unique_id():
		_world_awareness(values)
	elif multiplayer.get_peers().has(peer):
		_world_awareness.rpc_id(peer,values)


@rpc("authority","call_remote","unreliable_ordered")
func _world_awareness(data: Array[Dictionary]) -> void:
	var player := _player(multiplayer.get_unique_id())
	if player and player.hud:
		player.hud.heist_cues = data
		player.hud.queue_redraw()


func _start_boss(in_vault: bool) -> void:
	if quest.boss_awake:
		return
	quest.boss_awake = true
	quest.boss_max = roundi(2400.0*(0.6+0.4*maxi(1,crew.size())))
	quest.boss_hp = quest.boss_max
	quest.phase = Quest.Phase.BOSS
	if not in_vault:
		_stage_tower_intro()
		return
	_boss_at = Vector3(22.7,L.CELLAR,9.1)
	_build_boss(_boss_at)
	boss.rotation.y = -PI*0.5
	_scene("c5_vault")


func _stage_tower_intro() -> void:
	_boss_at = L.TOWER_DUEL
	_build_boss(_boss_at)
	boss.position = _boss_at
	boss.rotation.y = PI*0.5
	_scene("c5")


func _begin_roof_fight() -> void:
	if not is_instance_valid(boss):
		return
	quest.roof_reached = true
	boss.position = L.ROOF_BOSS
	boss.rotation.y = PI
	_boss_at = boss.position
	for i in crew.size():
		var member := _player(crew[i])
		if member and member.health>0 and not _fallen.has(crew[i]):
			_place_peer(crew[i],building.to_global(L.roof_landing(i)+Vector3.UP*0.95))


func _build_boss(at: Vector3) -> void:
	if not is_instance_valid(boss):
		boss = Boss.new()
		boss.name = "Kranich"
		building.add_child(boss)
		boss.position = at
		boss.setup(self,crew.size())
		if not multiplayer.is_server():
			boss.collision_layer = 0


func boss_changed(actor: Boss) -> void:
	quest.boss_hp = actor.health
	_boss_at = actor.position
	if actor.health<=0:
		quest.boss_down = true
		_key_at = actor.position+Vector3.UP*0.30
		_scene("c8")
	elif actor.combat_phase>_boss_stage:
		_boss_stage = actor.combat_phase
		if quest.scene.is_empty():
			_scene("c5b" if _boss_stage==2 else "c5c")
		else:
			_publish()


func _place_key() -> void:
	if _key_at==Vector3.ZERO:
		_key_at = _boss_at+Vector3.UP*0.30
	_key.position = _key_at
	_markers.key.position = _key.position
	_update_objects()


func _update_vault() -> void:
	if quest.vault_ready() and quest.phase<Quest.Phase.VAULT_OPEN and quest.scene.is_empty():
		quest.phase = Quest.Phase.VAULT_OPEN
		_scene("c7")


func carrying(peer: int) -> bool:
	return quest.work_peer==peer


func _update_carried_work() -> void:
	if quest.work_peer>0:
		var player := _player(quest.work_peer)
		if player:
			if player.is_multiplayer_authority() and player.gear and player.gear.equipped:
				player.gear.set_equipped(false)
			work.global_position = player.global_position-player.global_basis.z*0.62+Vector3.DOWN*0.23
			work.rotation.y = player.rotation.y+PI
	elif quest.work_dropped:
		work.global_position = quest.work_at
	else:
		work.position = Vector3(33,L.CELLAR+1.145,10)
	_markers.work.position = work.position+Vector3.UP*0.20


func _extract() -> void:
	quest.phase = Quest.Phase.EXTRACTED
	quest.work_peer = 0
	quest.work_dropped = false
	var bar_out: Vector3 = world.bar.outside
	_start_drive(Vector2(bar_out.x,bar_out.z),false)
	_scene("c9")


func _debrief() -> void:
	_moving = false
	quest.phase = Quest.Phase.DEBRIEF
	_place_display()
	var main: Node3D = world.bar.rooms.rooms.get("A Bar-Hauptraum")
	for i in crew.size():
		_place_peer(crew[i],main.to_global(Vector3(-0.9+i*0.5,0.94,-2.14)))
	_scene("c10")


func _complete() -> void:
	quest.phase = Quest.Phase.COMPLETE
	var total := 10800 if quest.repeat_run else 18000
	world.world_xp.gain(60,"Hauptquest geschafft")
	for peer in crew:
		var wallet: Dictionary = world.market.account(peer)
		var payout := total/maxi(crew.size(),1)
		wallet.money = int(wallet.get("money",0))+payout
		world.market._publish(peer,wallet)
		if world.bar.cast:
			world.quests.bond(peer,"vesper","heist")
		# Vespers Zylinder: jeder, der dabei war und ihn noch nicht hat, schaltet ihn frei –
		# im Kleidungskatalog (kostenlos nachholbar) und einmal direkt ins Inventar.
		var unlocked: Array = wallet.get("wardrobe",[])
		var first := not &"vespers_hat" in unlocked
		if first:
			unlocked.append(&"vespers_hat")
			wallet.wardrobe = unlocked
			world.market._publish(peer,wallet)
		if peer==multiplayer.get_unique_id():
			_reward_profile(world.clock.day_index(),payout,first)
		elif multiplayer.get_peers().has(peer):
			_reward_profile.rpc_id(peer,world.clock.day_index(),payout,first)
	_place_display()
	_teardown_mission()


## Nach Erfolg oder Scheitern: Wachen, Kameras, Boss, Bohrer-Arbeit und HUD-Anzeigen weg,
## Zeitlupe aufheben. Die Quest-Phase (COMPLETE/FAILED) bleibt für die Zielanzeige stehen.
func _teardown_mission() -> void:
	quest.downed.clear()
	quest.revive.clear()
	quest.ladder_times.clear()
	_moving = false
	_close_lock()
	_parts.clear()
	_operations.clear()
	_pending_scene = ""
	quest.alarm = 0
	quest.work_peer = 0
	quest.work_dropped = false
	quest.boss_awake = false
	_deployment_token = ""
	security.clear()
	for peer in crew:
		send_awareness(peer,[])
		apply_time_effect(peer,1.0,0.0)
		_close_lock_peer(peer)
	if is_instance_valid(boss):
		if is_instance_valid(boss.time_field):
			boss.time_field.queue_free()
		boss.get_parent().remove_child(boss)
		boss.queue_free()
		boss = null


## Gefallenes Crewmitglied ist in der Bar wieder aufgewacht: es ist für diesen Einbruch raus.
func _bench(peer: int) -> void:
	_fallen.erase(peer)
	quest.ladder_times.erase(peer)
	if peer in quest.crew:
		quest.crew.remove_at(quest.crew.find(peer))
	quest.votes.erase(peer)
	if quest.owner==peer and not quest.crew.is_empty():
		quest.owner = quest.crew[0]
	send_awareness(peer,[])
	apply_time_effect(peer,1.0,0.0)
	_notice_peer(peer,"Vesper: Ich habe dich rausgeholt. Für heute bist du raus – die anderen machen weiter.")
	_publish()


func porter_model() -> Node3D:
	return cinema.porter if is_instance_valid(cinema) else null


func mask_allowed(at: Vector3) -> bool:
	return L.SITE.grow(6.0).has_point(Vector2(at.x,at.z))


## Maske gesperrt (nicht abnehmbar): solange der Einbruch läuft und man dabei ist und lebt.
func mask_locked(peer: int) -> bool:
	return quest.active() and peer in crew and not _fallen.has(peer) and not _in_van_ride(peer)


func _in_van_ride(peer: int) -> bool:
	var player := _player(peer)
	return player!=null and controls(player)


## Wer auf dem Gelände ankommt, hat die Maske automatisch auf.
func _mask_crew() -> void:
	for peer in crew:
		var player := _player(peer)
		if player and player.health>0 and not _fallen.has(peer) and not world.crime.masked(peer) and not controls(player):
			world.crime.put_on_mask(peer)


## Wo ein gestorbener Spieler aufwacht: während eines Einbruchs in Vespers Bar, sonst normal.
func respawn_point(player: Node3D) -> Vector3:
	var peer: int = player.get_multiplayer_authority()
	if not quest.active() or peer not in crew:
		return Vector3.INF
	var main: Node3D = world.bar.rooms.rooms.get("A Bar-Hauptraum")
	return main.to_global(Vector3(0.6,0.94,-1.7)) if main else Vector3.INF


func _fail() -> void:
	var main: Node3D = world.bar.rooms.rooms.get("A Bar-Hauptraum")
	for i in crew.size():
		_place_peer(crew[i],main.to_global(Vector3(i*0.44,0.94,-1.7)),true)
	var data := _save_data()
	data.attempt_day = world.clock.day_index()
	data.offer_pending = false
	_set_save(data)
	for member in crew:
		_remember_offer(member,false)
	_moving = false
	quest.phase = Quest.Phase.FAILED
	quest.scene = ""
	if is_instance_valid(cinema):
		cinema.stop()
	_teardown_mission()
	_notice_crew("Vesper: Das war nichts. Ich hole euch raus. Kommt morgen wieder.")
	_publish()


func _profile() -> String:
	var name: String = world.profiles.active_id
	if world.has_method("progress_key"):
		return world.progress_key(name)
	return name if not name.is_empty() else "gast"


func export_progress() -> Dictionary:
	return _save_data()


## Wechsel des Spielstands: Quest zurücksetzen und Fortschritt (Trophäe, Angebot) des neuen Stands zeigen.
func import_progress(data: Dictionary) -> void:
	_set_save(data)
	apply_run_progress()


func apply_run_progress() -> void:
	reset_session(false)
	if is_instance_valid(_display):
		_display.queue_free()
		_display = null
	if int(_save_data().get("completed_count",0))>0:
		_place_display()


func _save_data() -> Dictionary:
	var file := ConfigFile.new()
	file.load(PROFILE_FILE)
	return file.get_value(_profile(),"uhrwerk",{})


func _set_save(data: Dictionary) -> void:
	var file := ConfigFile.new()
	file.load(PROFILE_FILE)
	file.set_value(_profile(),"uhrwerk",data)
	file.save(PROFILE_FILE)


@rpc("authority","call_remote","reliable")
func _reward_profile(day: int,payout: int,first: bool) -> void:
	var data := _save_data()
	data.attempt_day = day
	data.last_completed_day = day
	data.completed_count = int(data.get("completed_count",0))+1
	data.offer_pending = false
	if first:
		data.vespers_hat = true
		preload("res://encyclopedia.gd").find(&"vespers_hat")
		var player := _player(multiplayer.get_unique_id())
		if player and player.gear:
			if player.gear.take_loot(&"vespers_hat",1)==0:
				# Inventar voll: direkt aufsetzen.
				player.gear.outfit[&"headwear"] = &"vespers_hat"
				player.gear._outfit_changed()
		preload("res://unlock_popup.gd").show_unlock(self,&"vespers_hat","Im Inventar · jederzeit gratis im Kleidungskatalog")
	_set_save(data)
	_show_notice("Das Uhrwerk abgeschlossen · $%d · +120 Zuneigung%s" % [payout," · Vespers alter Zylinder im Profil" if first else ""])
	Sounds.play_effect(self,&"heist_payout",-6.0)
	_place_display()


func _remember_offer(peer: int,value: bool) -> void:
	if peer==multiplayer.get_unique_id():
		_local_offer(value)
	elif multiplayer.get_peers().has(peer):
		_local_offer.rpc_id(peer,value)


@rpc("authority","call_remote","reliable")
func _local_offer(value: bool) -> void:
	var data := _save_data()
	data.offer_pending = value
	_set_save(data)


func _place_display() -> void:
	if is_instance_valid(_display):
		return
	var room: Node3D = world.bar.rooms.rooms.get("A Bar-Hauptraum")
	if room:
		_display = Work.new()
		room.add_child(_display)
		_display.position = Vector3(0.33,1.08,-2.96)
		_display.build()


func _place_peer(peer: int,at: Vector3,revive := false) -> void:
	var player := _player(peer)
	if player:
		player.global_position = at
		if not player.is_multiplayer_authority():
			player._remote_position = at
			player._remote_velocity = Vector3.ZERO
	if peer==multiplayer.get_unique_id():
		_local_place(at,revive)
	elif multiplayer.get_peers().has(peer):
		_local_place.rpc_id(peer,at,revive)


@rpc("authority","call_remote","reliable")
func _local_place(at: Vector3,revive: bool) -> void:
	var player := _player(multiplayer.get_unique_id())
	if player:
		if revive:
			player.health = 100
			player._reset_body_health()
			player.hud.health = 100
		player.teleport_on_foot(at)

func _scene(id: String) -> void:
	if not quest.scene.is_empty() and world.clock.seconds()<quest.scene_ends and id in ["c5","c5_vault","c8"]:
		_pending_scene = id
		return
	_serial += 1
	quest.sequence = _serial
	quest.scene = id
	quest.scene_start = world.clock.seconds()
	quest.scene_ends = quest.scene_start+float(Cinema.DURATIONS.get(id,0.0))
	_publish()


func sync_peer(peer: int) -> void:
	if peer not in crew and quest.phase>=Quest.Phase.OFFERED and quest.phase<=Quest.Phase.DEBRIEF:
		quest.crew.append(peer)
		_remember_offer(peer,true)
		var leader := _player(quest.owner)
		if quest.roof_reached and not quest.boss_down:
			_place_peer(peer,building.to_global(L.roof_landing(crew.find(peer))+Vector3.UP*0.95))
		elif quest.entry_pending:
			_place_peer(peer,entries.start_point(quest.route,crew.find(peer)))
		elif leader and quest.active():
			_place_peer(peer,leader.global_position+Vector3.RIGHT*0.8)
		_publish()
	else:
		_receive_snapshot.rpc_id(peer,_snapshot())


func peer_departed(peer: int) -> void:
	if peer not in crew:
		return
	quest.crew.remove_at(crew.find(peer))
	quest.ready.erase(peer)
	quest.votes.erase(peer)
	quest.ladder_times.erase(peer)
	quest.downed.erase(peer)
	quest.revive.erase(peer)
	_operations.erase(peer)
	_parts.erase(peer)
	if quest.owner==peer and not crew.is_empty():
		quest.owner = crew[0]
	if quest.key_peer==peer and not quest.key_inserted:
		quest.key_peer = 0
	if quest.work_peer==peer:
		quest.work_peer = 0
		quest.work_dropped = true
		quest.work_at = work.global_position
	_publish()


func _snapshot() -> Dictionary:
	return {
		"quest":quest.snapshot(),"parts":_parts,"van_at":van.global_position if is_instance_valid(van) else Vector3.INF,
		"van_rotation":van.rotation if is_instance_valid(van) else Vector3.ZERO,"van_open":van.opened if is_instance_valid(van) else false,
		"boss_at":boss.position if is_instance_valid(boss) else _boss_at,
		"boss_yaw":boss.rotation.y if is_instance_valid(boss) else 0.0,"key_at":_key_at,
		"boss_armed":boss.guns_drawn if is_instance_valid(boss) else false,
		"boss_coins":boss.coin_state() if is_instance_valid(boss) else [],
	}


func _publish() -> void:
	_update_objects()
	_consume_scene()
	if not multiplayer.get_peers().is_empty():
		_receive_snapshot.rpc(_snapshot())


@rpc("authority","call_remote","reliable")
func _receive_snapshot(state: Dictionary) -> void:
	if not state.van_at.is_finite():
		_part_nodes.clear()
	_parts = state.parts
	_boss_at = state.boss_at
	_key_at = state.key_at
	if state.van_at.is_finite():
		_make_van()
		van.global_position = state.van_at
		van.rotation = state.van_rotation
		van.opened = state.van_open
	elif is_instance_valid(van):
		remove_child(van)
		van.queue_free()
		van = null
	quest.receive(state.quest)
	var me := multiplayer.get_unique_id()
	if _pending_down_until>=0.0:
		if quest.downed.has(me) or not quest.active() or me not in crew:
			_pending_down_until = -1.0
		else:
			quest.downed[me] = _pending_down_until
	if quest.boss_awake:
		_build_boss(_boss_at)
		boss.position = _boss_at
		boss.rotation.y = state.boss_yaw
		boss.health = quest.boss_hp
		boss.pose(1.0/60.0,Vector3.ZERO,"",quest.boss_down)
		boss.update_revolvers(state.get("boss_armed",false))
		boss.show_coins(state.get("boss_coins",[]),world.clock.seconds())
	elif is_instance_valid(boss):
		if is_instance_valid(boss.time_field):
			boss.time_field.queue_free()
		boss.get_parent().remove_child(boss)
		boss.queue_free()
		boss = null
	if quest.phase in [Quest.Phase.NONE,Quest.Phase.COMPLETE,Quest.Phase.FAILED]:
		security.clear()
		_deployment_token = ""
		_world_awareness([])
	_update_objects()
	_consume_scene()


func _update_objects() -> void:
	var active := quest.active()
	if quest.alarm!=_alarm_visual:
		_alarm_visual = quest.alarm
		building.set_alarm_lights(quest.alarm>=2)
	var allow_entry := inspection or active or quest.phase in [Quest.Phase.EXTRACTED,Quest.Phase.DEBRIEF]
	var inside := active and not quest.entry_pending
	building.arena.set_closed(active and quest.roof_reached and not quest.boss_down)
	_enable("roof_exit",inside and quest.roof_reached and quest.boss_down and quest.scene!="c8")
	# Der Zaun braucht auch bei Abriegelung einen passierbaren Weg zwischen Van und Gewölbe.
	var van_at_service := quest.route=="a" or (quest.route=="d" and quest.alarm>=2)
	fences.set_gate("main",inspection or (inside and not van_at_service) or (active and quest.assault))
	fences.set_blown("main","charge" in quest.opened and (quest.scene!="c4e" or world.clock.seconds()-quest.scene_start>=BLAST_DELAY))
	fences.set_gate("service",(inside and van_at_service) or quest.scene=="c4a" or quest.phase==Quest.Phase.EXTRACTED or (active and quest.assault))
	entries.update(quest.route,quest.opened,quest.entry_pending)
	building.open_ladder_window("cut_inner" in quest.opened)
	building.set_open(allow_entry)
	building.tower.open_entrance(inspection or "tower" in quest.opened or (quest.route=="d" and allow_entry))
	_cellar_door.position.y = 3.32 if inspection or "cellar" in quest.opened else 1.06
	var vault_open := quest.phase>=Quest.Phase.VAULT_OPEN and quest.phase<=Quest.Phase.COMPLETE
	# In der Tresorszene (c7) bewegt die Kamera-Regie Tür und Gitter selbst.
	if quest.scene!="c7":
		building.vault.set_open(vault_open)
	if "service" in quest.opened:
		building.vault.gate.position.y = 3.2
	_enable("tower",inside and "tower" not in quest.opened and quest.route!="d")
	_enable("cellar",inside and "cellar" not in quest.opened)
	_enable("service",inside and "service" not in quest.opened)
	_enable("card_blue",inside and "card_blue" not in quest.opened)
	_enable("card_red",inside and "card_red" not in quest.opened)
	if quest.card_spot>=0 and quest.card_spot<CARD_SPOTS.size():
		var spot: Vector3 = CARD_SPOTS[quest.card_spot]
		_markers.card_red.position = spot+Vector3.UP*0.07
		_card_meshes.card_red.position = spot
		_card_meshes.card_red.rotation.y = float(quest.card_spot)*0.83
	_card_meshes.card_red.visible = "card_red" not in quest.opened
	_card_meshes.card_blue.visible = "card_blue" not in quest.opened
	_enable("security_panel",inside)
	_enable("drill",inside and (quest.drill_parts.size()<3 or not quest.fault.is_empty()))
	_enable("vault",inside and not quest.key_inserted)
	_key.position = _key_at
	_markers.key.position = _key_at
	_key.visible = active and quest.boss_down and quest.key_peer==0 and not quest.key_inserted and quest.scene!="c8"
	_enable("key",_key.visible)
	work.visible = quest.phase in [Quest.Phase.VAULT_OPEN,Quest.Phase.ESCAPE]
	_enable("work",work.visible and quest.work_peer==0 and quest.scene!="c7")
	drill.update_parts(quest.drill_parts,active and quest.fault.is_empty() and quest.drill_progress<100.0)
	# Nach dem Bohren steht der Maulwurf beiseite (in c7 rollt ihn die Szene dorthin).
	if quest.scene!="c7":
		drill.position.z = DRILL_PARKED_Z if quest.phase>=Quest.Phase.VAULT_OPEN and quest.phase<=Quest.Phase.COMPLETE else 10.0
	for id in _part_nodes:
		var available: bool = inside and van.opened and quest.assault and id not in quest.drill_parts and id not in _parts.values()
		_part_nodes[id].marker.collision_layer = 2 if available else 0
		_part_nodes[id].mesh.visible = available
	var deployment_key := "%d:%d" % [quest.layout_day,quest.difficulty]
	if active and deployment_key!=_deployment_token:
		_deployment_token = deployment_key
		security.install(quest.layout_day,quest.difficulty,quest.repeat_run,true)
		_security_hint.text = "Gewölbe %s" % _key_code("cellar")
	for id in quest.disabled_devices:
		security.disable(id,quest.disabled_devices[id])


var _freeze_start := 0.0
var _froze_world := false
var _ladder_seen := -1.0


func _freeze_world(freeze: bool) -> void:
	if freeze and not get_tree().paused:
		_froze_world = true
		_freeze_start = world.clock.seconds()
		world.field_site._police_shots.clear()
		get_tree().paused = true
	elif not freeze and _froze_world:
		_froze_world = false
		get_tree().paused = false
		if multiplayer.is_server():
			var elapsed: float = maxf(0.0,world.clock.seconds()-_freeze_start)
			for peer in quest.downed:
				quest.downed[peer] += elapsed
			for job in quest.revive.values():
				job.start += elapsed


func _exit_tree() -> void:
	_freeze_world(false)


func _consume_scene() -> void:
	var me := multiplayer.get_unique_id()
	var shared := not quest.scene.is_empty()
	var all_watching: bool = world.players.get_child_count()>0
	for member in world.players.get_children():
		var peer: int = member.get_multiplayer_authority()
		if peer not in crew or (not shared and float(quest.ladder_times.get(peer,-1.0))<0.0):
			all_watching = false
			break
	_freeze_world(all_watching)
	var climb := float(quest.ladder_times.get(me,-1.0))
	if not shared:
		if climb>=0.0 and climb!=_ladder_seen:
			_ladder_seen = climb
			cinema.play("c4c",_reference("c4c"),climb,false)
		elif climb<0.0:
			_ladder_seen = -1.0
			cinema.stop()
		return
	if quest.scene.is_empty() or quest.sequence<=_scene_seen or multiplayer.get_unique_id() not in crew:
		return
	_scene_seen = quest.sequence
	var reference := _reference(quest.scene)
	var data := _save_data()
	var skip: bool = multiplayer.get_peers().is_empty() and (quest.scene=="c3" or quest.scene in data.get("cinematics_seen",[]))
	if is_instance_valid(reference):
		_climb = -1.0
		_close_lock()
		_planner.hide()
		cinema.play(quest.scene,reference,quest.scene_start,skip)


func _reference(scene: String) -> Node3D:
	if scene in ["c1","c10"]:
		return world.bar.rooms.rooms.get("A Bar-Hauptraum")
	if scene in ["c2","c3","c3_confirm","c4a","c9"]:
		return van
	if scene=="c6":
		return drill
	if scene.begins_with("c5") or scene=="c8":
		return boss
	if scene=="c4e":
		# Sprengung am Haupttor: Bezugspunkt im Hof direkt hinter dem Tor, Blick (−Z) zum Hauptportal.
		if is_instance_valid(_route_camera):
			_route_camera.queue_free()
		_route_camera = Node3D.new()
		add_child(_route_camera)
		var at := L.point(L.MAIN_GATE+Vector2(0,-4.5))
		var door := building.to_global(Vector3(18,0,31))
		door.y = at.y
		_route_camera.global_transform = Transform3D(Basis.looking_at(door-at,Vector3.UP),at)
		return _route_camera
	if scene.begins_with("c4"):
		if is_instance_valid(_route_camera):
			_route_camera.queue_free()
		_route_camera = Node3D.new()
		building.add_child(_route_camera)
		var entry: Vector3 = ENTRY_POINTS.get(quest.route,Vector3(18,1,25))-Vector3.UP*0.92
		_route_camera.position = entry
		# -Z der Kamera-Basis zeigt in den Raum: Halle bzw. am Turm den freien Gang nach Osten.
		var inward := Vector3(1,0,0) if quest.route=="d" else (Vector3(18,entry.y,14)-entry).normalized()
		_route_camera.basis = Basis.looking_at(inward,Vector3.UP)
		return _route_camera
	if scene=="c7":
		if is_instance_valid(_route_camera):
			_route_camera.queue_free()
		_route_camera = Node3D.new()
		var door: Node3D = building.vault.door
		door.get_parent().add_child(_route_camera)
		_route_camera.position = Vector3(29.72,L.CELLAR+1.81,10)
		_route_camera.rotation = door.rotation
		return _route_camera
	return building


func cinematic_finished(scene: String) -> void:
	if multiplayer.is_server() and multiplayer.get_peers().is_empty() and quest.scene==scene:
		quest.scene_ends = world.clock.seconds()
	var data := _save_data()
	var seen: Array = data.get("cinematics_seen",[])
	if scene not in seen:
		seen.append(scene)
		data.cinematics_seen = seen
		_set_save(data)
	if quest.phase==Quest.Phase.DRIVING and quest.route.is_empty():
		show_planner()


func reset_session(clear_offer := false) -> void:
	_pending_down_until = -1.0
	_freeze_world(false)
	_climb = -1.0
	_ladder_seen = -1.0
	if clear_offer:
		_local_offer(false)
	_resume_checked = clear_offer
	quest = Quest.new()
	if is_instance_valid(cinema):
		cinema.stop()
	inspection = false
	_moving = false
	_arrival = false
	_parts.clear()
	_fallen.clear()
	_operations.clear()
	_part_nodes.clear()
	_pending_scene = ""
	_boss_stage = 1
	_next_fault = 34.0
	_key_at = Vector3.ZERO
	_boss_at = Vector3.ZERO
	_deployment_token = ""
	_last_target = Vector2.INF
	_next_roof_ammo = 0.0
	_roof_ammo.clear()
	for peer in _heat_locks:
		world.crime.set_heist_lock(peer,-1)
	_heat_locks.clear()
	_drive_menu_shown = false
	security.clear()
	_world_awareness([])
	if is_instance_valid(van):
		remove_child(van)
		van.queue_free()
		van = null
	if is_instance_valid(boss):
		if is_instance_valid(boss.time_field):
			boss.time_field.queue_free()
		boss.get_parent().remove_child(boss)
		boss.queue_free()
		boss = null
	building.set_detailed(false)
	_update_objects()
	if is_instance_valid(_planner):
		_planner.hide()
	_close_lock()
	_scene_seen = _serial if multiplayer.is_server() else 0
	if int(_save_data().get("completed_count",0))>0:
		_place_display()


func _set_inspection(enabled: bool) -> void:
	inspection = enabled
	_update_objects()


func _debug_route(route: String,peer: int) -> void:
	reset_session(true)
	if not world.clock.night:
		world.clock.set_period("night")
	quest.owner = peer
	quest.crew = PackedInt32Array(_session_peers())
	quest.route = route
	_make_van()
	var land := world.get_node("Landscape")
	var at: Vector2 = VAN_STOPS[route]
	van.position = Vector3(at.x,land._ground_y(at.x,at.y)+0.08,at.y)
	_enter_site()


func debug(words: PackedStringArray,player: Node3D) -> String:
	if not multiplayer.is_server() or not multiplayer.get_peers().is_empty():
		return "Diese Debugbefehle sind lokal verfügbar."
	if player.car_pose>0.03 or player.transit_seat.x>=0:
		return "Steig zuerst aus dem Fahrzeug aus."
	var action := words[0] if not words.is_empty() else ""
	var sub := words[1] if words.size()>1 else ""
	var peer := multiplayer.get_unique_id()
	match action:
		"go":
			_place_peer(peer,L.point(L.MAIN_GATE+Vector2(0,7),0.95))
			return "Haupttor des Zentralamts."
		"inside":
			_set_inspection(true)
			_place_peer(peer,building.to_global(Vector3(18,0.95,26.75)))
			building.set_detailed(true)
			return "Gebäudebesichtigung."
		"unlock":
			var cast: Node3D = world.bar.cast
			if not cast:
				return "Vesper fehlt."
			cast.affection.load_for(cast._progress_key())
			cast.affection.add("vesper",maxi(0,100-cast.affection.value("vesper")))
			return "Vesper vertraut dir auf Stufe 1."
		"start":
			if Quest.ROUTES.has(sub):
				_debug_route(sub,peer)
				return "Das Uhrwerk · "+Quest.ROUTES[sub][0]
		"stage":
			if sub.to_upper() in Quest.Phase.keys():
				if crew.is_empty(): _debug_route("a",peer)
				if sub=="boss":
					_start_boss(false)
				elif sub=="drilling":
					quest.drill_parts = PackedStringArray(PART_NAMES.keys())
					quest.phase = Quest.Phase.DRILLING
				elif sub=="escape":
					quest.boss_down = true
					quest.key_inserted = true
					quest.drill_progress = 100.0
					quest.phase = Quest.Phase.ESCAPE
					quest.work_peer = peer
				else:
					quest.phase = Quest.Phase.get(sub.to_upper())
				_publish()
				return "Questzustand: "+sub
		"alarm":
			if sub.is_valid_int() and sub.to_int() in [0,1,2,3]:
				quest.alarm = sub.to_int()
				_publish()
				return "Alarmstufe %d" % quest.alarm
		"boss":
			if crew.is_empty(): _debug_route("a",peer)
			_start_boss(false)
			if sub.is_valid_float():
				boss.health = clampi(roundi(boss.maximum*sub.to_float()/100.0),0,boss.maximum)
				boss_changed(boss)
			return "Kranich: %d / %d" % [quest.boss_hp,quest.boss_max]
		"drill":
			if sub.is_valid_float():
				if crew.is_empty(): _debug_route("a",peer)
				quest.drill_parts = PackedStringArray(PART_NAMES.keys())
				quest.drill_progress = clampf(sub.to_float(),0,100)
				_publish()
				return "Maulwurf: %d %%" % quest.drill_progress
		"cine":
			if Cinema.DURATIONS.has(sub):
				if crew.is_empty(): _debug_route("a",peer)
				if sub.begins_with("c5") or sub=="c8":
					var vault := sub=="c5_vault"
					_boss_at = Vector3(22.7,L.CELLAR,9.1) if vault else Vector3(33.6,L.CHAMBER,1.45)
					_build_boss(_boss_at)
					boss.position = _boss_at
					boss.rotation.y = -PI*0.5 if vault else PI*0.5
					# Spieler gegenüber von Kranich hinstellen, damit die Gegenschüsse stimmen.
					_place_peer(peer,building.to_global(_boss_at+(Vector3(-0.9,0.95,-4.6).rotated(Vector3.UP,boss.rotation.y))))
					if _player(peer):
						_player(peer).rotation.y = boss.rotation.y+PI
				if sub.length()==3 and sub.begins_with("c4"):
					quest.route = sub.substr(2)
					# Ausrüstung wie im echten Ablauf sichtbar machen (Leiter, Seil).
					for item in {"c":["cut_outer","cut_inner"],"d":["slide"]}.get(quest.route,[]):
						if item not in quest.opened:
							quest.opened.append(item)
					entries.update(quest.route,quest.opened,true)
				if sub=="c9" and is_instance_valid(van):
					var bar_out: Vector3 = world.bar.outside
					_start_drive(Vector2(bar_out.x,bar_out.z),false)
				_scene(sub)
				return "Cinematic "+sub
		"reset":
			if L.SITE.has_point(Vector2(player.global_position.x,player.global_position.z)):
				_place_peer(peer,L.point(L.MAIN_GATE+Vector2(0,7),0.95))
			reset_session(true)
			return "Das Uhrwerk wurde zurückgesetzt."
	return "/heist go · inside · unlock · start <a–e> · stage · alarm · boss · drill · cine · reset"


func _notice_crew(message: String) -> void:
	for peer in crew:
		_notice_peer(peer,message)


func _notice_peer(peer: int,message: String) -> void:
	if peer==multiplayer.get_unique_id():
		_show_notice(message)
	elif multiplayer.get_peers().has(peer):
		_show_notice.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _show_notice(message: String) -> void:
	_notice = message
	_notice_until = world.clock.seconds()+5.0
	# Vespers Funksprüche (und andere Sprecher) mit Stimme, außer während einer Cinematic.
	if cinema.id.is_empty():
		Voice.say_line(self,message)


# --- Am Boden und Wiederbeleben (Koop) --------------------------------------------------------
## Tödlicher Treffer im Einbruch, solange noch jemand aus der Crew steht: Man geht zu Boden, kriecht
## langsam und kann von einem Teammitglied mit 5 s [E] gehalten (Spritze) wiederbelebt werden.
## Nach BLEED_OUT Sekunden – oder wenn niemand mehr steht – verblutet man (wie bisher: Aufwachen in der Bar).
const BLEED_OUT := 75.0
const REVIVE_TIME := 5.0
## Mit einem Weckruf (stims.gd) in der Tasche.
const REVIVE_FAST := 0.8
const REVIVE_HEALTH := 45
const REVIVE_REACH := 1.9
var _revive_hold := 0.0
var _revive_target := 0
var _revive_wait_release := false
var _bleeding := false
# A guest can receive an older quest snapshot while the reliable down request is in flight.
var _pending_down_until := -1.0
var _down_layer: CanvasLayer
var _down_label: Label
var _down_bar: ProgressBar


func is_downed(peer: int) -> bool:
	return quest.downed.has(peer)


## Auf dem Rechner des Spielers selbst gefragt (apply_damage): Darf er zu Boden gehen statt zu sterben?
func would_down(player: CharacterBody3D) -> bool:
	var peer := player.get_multiplayer_authority()
	if _bleeding or not quest.active() or peer not in crew or is_downed(peer):
		return false
	# Only the host has an up-to-date view of the remaining crew.
	return _standing_mates(peer)>0 if multiplayer.is_server() else crew.size()>1


func _standing_mates(peer: int) -> int:
	var count := 0
	for other in crew:
		if other==peer or is_downed(other) or _fallen.has(other):
			continue
		var mate := _player(other)
		if mate and mate.health>0:
			count += 1
	return count


func go_down(player: CharacterBody3D) -> void:
	var peer := player.get_multiplayer_authority()
	# Sofort lokal (keine Verzögerung bis zur Host-Antwort), der Host bestätigt und verteilt.
	_climb = -1.0
	if not multiplayer.is_server():
		_pending_down_until = world.clock.seconds()+BLEED_OUT
		quest.downed[peer] = _pending_down_until
	request("downed")


func _handle_down(peer: int,player: CharacterBody3D,action: String,value: Variant) -> void:
	var now: float = world.clock.seconds()
	match action:
		"downed":
			if not quest.active() or peer not in crew:
				return
			if quest.downed.has(peer):
				_publish()
				return
			quest.downed[peer] = now+BLEED_OUT
			if float(quest.ladder_times.get(peer,-1.0))>=0.0:
				quest.ladder_times.erase(peer)
				_place_peer(peer,entries.traversal_points("c")[0])
			_operations.erase(peer)
			_close_lock_peer(peer)
			quest.revive.erase(peer)
			if quest.work_peer==peer:
				quest.work_peer = 0
				quest.work_dropped = true
				quest.work_at = player.global_position+Vector3.DOWN*0.8
			if _parts.has(peer):
				_parts.erase(peer)
			_notice_crew("%s ist am Boden! Halte [F] bei der Person, um sie wiederzubeleben." % _crew_name(peer))
		"revive_start":
			var target := int(value) if value is int or value is float else 0
			if is_downed(peer) or not is_downed(target) or target==peer:
				return
			var hurt := _player(target)
			if not hurt or hurt.global_position.distance_to(player.global_position)>REVIVE_REACH+0.4:
				return
			quest.revive[peer] = {"target":target,"start":now}
		"revive_cancel":
			quest.revive.erase(peer)
		"revive_done":
			var job: Dictionary = quest.revive.get(peer,{})
			if job.is_empty() or is_downed(peer):
				return
			var target: int = int(job.target)
			var hurt := _player(target)
			if not is_downed(target) or not hurt or now-float(job.start)<(REVIVE_FAST if world.stims.can_wake(peer) else REVIVE_TIME)-0.3 or hurt.global_position.distance_to(player.global_position)>REVIVE_REACH+0.6:
				return
			quest.revive.erase(peer)
			quest.downed.erase(target)
			for helper in quest.revive.keys():
				if int(quest.revive[helper].target)==target:
					quest.revive.erase(helper)
			_send_revived(target)
			_notice_crew("%s ist wieder auf den Beinen." % _crew_name(target))
	_publish()


func _crew_name(peer: int) -> String:
	var index := Array(crew).find(peer)
	return "Crew %d" % (index+1) if index>=0 else "Ein Crew-Mitglied"


func _send_revived(peer: int) -> void:
	if peer==multiplayer.get_unique_id():
		_revived()
	elif multiplayer.get_peers().has(peer):
		_revived.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _revived() -> void:
	_pending_down_until = -1.0
	var me := _player(multiplayer.get_unique_id())
	quest.downed.erase(multiplayer.get_unique_id())
	if me and me.health>0:
		me.health = maxi(me.health,REVIVE_HEALTH)
		me.hud.health = me.health
		me.hud.queue_redraw()
	Sounds.play_effect(self,&"heist_skill_done",-6.0,1.2)


func _send_bleed_out(peer: int) -> void:
	if peer==multiplayer.get_unique_id():
		_bleed_out()
	elif multiplayer.get_peers().has(peer):
		_bleed_out.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _bleed_out() -> void:
	_pending_down_until = -1.0
	var me := _player(multiplayer.get_unique_id())
	quest.downed.erase(multiplayer.get_unique_id())
	if me and me.health>0:
		_bleeding = true
		me.apply_damage(9999,me.global_position+Vector3.UP,&"",&"head")
		_bleeding = false


## Host: Verbluten, verwaiste Wiederbelebungen aufräumen.
func _tick_downed(now: float) -> void:
	var changed := false
	for peer in quest.downed.keys():
		var player := _player(peer)
		if not player or player.health<=0 or peer not in crew:
			quest.downed.erase(peer)
			changed = true
			continue
		if now>=float(quest.downed[peer]) or _standing_mates(peer)==0:
			quest.downed.erase(peer)
			_send_bleed_out(peer)
			_notice_crew("%s ist verblutet." % _crew_name(peer))
			changed = true
	for helper in quest.revive.keys():
		var job: Dictionary = quest.revive[helper]
		var me := _player(helper)
		var hurt := _player(int(job.target))
		if not me or not hurt or me.health<=0 or is_downed(helper) or not is_downed(int(job.target)) \
				or me.global_position.distance_to(hurt.global_position)>REVIVE_REACH+0.8 or now-float(job.start)>REVIVE_TIME+6.0:
			quest.revive.erase(helper)
			changed = true
	if changed:
		_publish()


func _downed_near(me: CharacterBody3D) -> int:
	var best := 0
	var distance := REVIVE_REACH
	for peer in quest.downed:
		if peer==multiplayer.get_unique_id():
			continue
		var hurt := _player(peer)
		if hurt and hurt.health>0 and hurt.global_position.distance_to(me.global_position)<distance:
			distance = hurt.global_position.distance_to(me.global_position)
			best = peer
	return best


## Lokal: [E] halten beim Kameraden am Boden, Fortschrittsbalken, Hinweise für Liegende.
func _tick_revive(delta: float) -> void:
	var uid := multiplayer.get_unique_id()
	var me := _player(uid)
	var text := ""
	var progress := -1.0
	if me and quest.active() and uid in crew and cinema.id.is_empty():
		if is_downed(uid) and me.health>0:
			var left := maxf(0.0,float(quest.downed[uid])-world.clock.seconds())
			text = "Du bist am Boden – kriech in Deckung. Ein Teammitglied kann dich wiederbeleben. Verbluten in %d s" % ceili(left)
			for helper in quest.revive:
				if int(quest.revive[helper].target)==uid:
					progress = clampf((world.clock.seconds()-float(quest.revive[helper].start))/REVIVE_TIME,0.0,1.0)
					text = "%s belebt dich wieder …" % _crew_name(int(helper))
		elif me.health>0 and me.input_enabled and not is_instance_valid(_game):
			var target := _downed_near(me)
			var holding := target!=0 and Input.is_action_pressed("interact") and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
			if not Input.is_action_pressed("interact"):
				_revive_wait_release = false
			if target!=0:
				text = "[F] halten: %s wiederbeleben" % _crew_name(target)
			if holding and not _revive_wait_release:
				if _revive_target!=target:
					_revive_target = target
					_revive_hold = 0.0
					request("revive_start",target)
				_revive_hold += delta
				var needed := REVIVE_FAST if me.gear.inventory.count(&"stim_revive")>0 else REVIVE_TIME
				progress = clampf(_revive_hold/needed,0.0,1.0)
				text = "Spritze setzen … %s" % _crew_name(target)
				if _revive_hold>=needed:
					if needed==REVIVE_FAST:
						me.gear.inventory.remove(&"stim_revive",1)
						me.gear._refresh()
					request("revive_done",target)
					_revive_target = 0
					_revive_hold = 0.0
					_revive_wait_release = true
			elif _revive_target!=0:
				request("revive_cancel")
				_revive_target = 0
				_revive_hold = 0.0
	elif _revive_target!=0:
		_revive_target = 0
		_revive_hold = 0.0
	_show_down_ui(text,progress)


func _show_down_ui(text: String,progress: float) -> void:
	if text.is_empty():
		if is_instance_valid(_down_layer):
			_down_layer.hide()
		return
	if not is_instance_valid(_down_layer):
		_down_layer = CanvasLayer.new()
		_down_layer.layer = 30
		add_child(_down_layer)
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		box.position = Vector2(-230,-190)
		box.custom_minimum_size = Vector2(460,0)
		_down_layer.add_child(box)
		_down_label = Label.new()
		_down_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_down_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_down_label.add_theme_font_size_override("font_size",18)
		_down_label.add_theme_color_override("font_color",Color("#f3f2e9"))
		_down_label.add_theme_color_override("font_outline_color",Color("#12191e"))
		_down_label.add_theme_constant_override("outline_size",5)
		box.add_child(_down_label)
		_down_bar = ProgressBar.new()
		_down_bar.custom_minimum_size = Vector2(460,14)
		_down_bar.show_percentage = false
		_down_bar.max_value = 1.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#6fd08c")
		fill.set_corner_radius_all(4)
		var back := StyleBoxFlat.new()
		back.bg_color = Color("#12191eef")
		back.set_corner_radius_all(4)
		_down_bar.add_theme_stylebox_override("fill",fill)
		_down_bar.add_theme_stylebox_override("background",back)
		box.add_child(_down_bar)
	var vp := get_viewport().get_visible_rect().size
	(_down_layer.get_child(0) as Control).position = Vector2(vp.x*0.5-230,vp.y-200)
	_down_layer.show()
	_down_label.text = text
	_down_bar.visible = progress>=0.0
	_down_bar.value = maxf(progress,0.0)


## Figur: am Boden liegend kriechen; beim Wiederbeleben kniet der Helfer mit Spritze.
func pose_player(player: CharacterBody3D,delta: float) -> void:
	var peer := player.get_multiplayer_authority()
	var model: Node3D = player.model
	if not is_instance_valid(model):
		return
	if not model.has_meta("stand_transform"):
		model.set_meta("stand_transform",model.transform)
	var stand: Transform3D = model.get_meta("stand_transform")
	if is_downed(peer) and player.health>0:
		var phase: float = float(model.get_meta("crawl_phase",0.0))
		var speed := Vector2(player.velocity.x,player.velocity.z).length() if player.is_multiplayer_authority() else float(model.get_meta("crawl_speed",0.0))
		if not player.is_multiplayer_authority():
			var last: Vector3 = model.get_meta("crawl_last",player.global_position)
			speed = lerpf(speed,(player.global_position-last).slide(Vector3.UP).length()/maxf(delta,0.001),0.2)
			model.set_meta("crawl_last",player.global_position)
			model.set_meta("crawl_speed",speed)
		phase += delta*(1.2+speed*7.0)
		model.set_meta("crawl_phase",phase)
		# Bauchlage: Körperachse zeigt nach vorn, Gesicht zum Boden.
		model.transform = Transform3D(stand.basis*Basis(Vector3.RIGHT,-PI*0.5),stand.origin+Vector3(0,DOWN_LIFT,0)+Vector3(0,0,0.35))
		var fwd := -player.global_basis.z
		var side := player.global_basis.x
		var floor_y := player.global_position.y-0.92
		var stroke := sin(phase)
		for i in 2:
			var sign_value := -1.0 if i==0 else 1.0
			var reach := 0.55+0.28*(stroke*sign_value)
			var hand := player.global_position+fwd*(0.55+reach)+side*sign_value*0.24
			hand.y = floor_y+0.06
			model._reach_hand(i,model._torso.to_local(hand),1.0)
			model._thighs[i].rotation.x = 0.25*stroke*sign_value-0.1
			model._shins[i].rotation.x = 0.35+0.3*maxf(0.0,-stroke*sign_value)
		if "expression" in model:
			model.expression = &"pain"
		model.set_meta("posed",true)
		return
	if model.get_meta("posed",false):
		model.transform = stand
		model.set_meta("posed",false)
	var job: Dictionary = quest.revive.get(peer,{})
	if not job.is_empty():
		var hurt := _player(int(job.target))
		if hurt:
			var chest := hurt.global_position+Vector3.DOWN*0.72
			var t: float = world.clock.seconds()-float(job.start)
			# Knien: Körper absenken, Oberkörper nach vorn, ein Knie am Boden.
			var kneel := clampf(t*3.0,0.0,1.0)
			model.transform = Transform3D(stand.basis,stand.origin+Vector3.DOWN*0.42*kneel)
			model.set_meta("posed",true)
			model._torso.rotation.x -= 0.55*kneel
			model._thighs[0].rotation.x = lerpf(model._thighs[0].rotation.x,-1.45,kneel)
			model._shins[0].rotation.x = lerpf(model._shins[0].rotation.x,1.5,kneel)
			model._thighs[1].rotation.x = lerpf(model._thighs[1].rotation.x,-0.25,kneel)
			model._shins[1].rotation.x = lerpf(model._shins[1].rotation.x,1.85,kneel)
			# Ausholen, ansetzen, drücken – rechte Hand mit der Spritze, linke stützt.
			var press := 0.04*sin(t*6.0)
			model._reach_hand(1,model._torso.to_local(chest+Vector3.UP*(0.12+press)),1.0)
			model._reach_hand(0,model._torso.to_local(chest+player.global_basis.x*-0.25+Vector3.UP*0.08),0.8)
			_syringe(model).visible = true
			return
	if model.has_meta("syringe"):
		(model.get_meta("syringe") as Node3D).visible = false


const DOWN_LIFT := -0.62


func _syringe(model: Node3D) -> Node3D:
	if model.has_meta("syringe") and is_instance_valid(model.get_meta("syringe")):
		return model.get_meta("syringe")
	var holder := P.pivot(model._forearms[1],Vector3(0.0,-0.25,-0.05))
	holder.rotation.x = -1.2
	var glass := P.material("#cfe6ef")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.82,0.92,0.96,0.55)
	P.cylinder(holder,0.016,0.13,Vector3(0,0.03,0),glass)
	P.cylinder(holder,0.010,0.09,Vector3(0,0.02,0),P.material("#d84a3c"))
	P.cylinder(holder,0.004,0.07,Vector3(0,-0.07,0),P.material("#c9c9c9",0.8,0.2))
	P.box(holder,Vector3(0.05,0.008,0.02),Vector3(0,0.10,0),P.material("#e8e8e8"))
	model.set_meta("syringe",holder)
	return holder


## Nahbereich statt Pixeljagd: Trifft der Blickstrahl nichts (Wand, Nachbarfeld, Third-Person-
## Kamera hinter einer Ecke), nimmt die Interaktion das nächste freigeschaltete Heist-Feld, das
## höchstens gut einen Meter entfernt ist, vor dem Spieler liegt und nicht hinter einer Wand steckt.
const NEAR_REACH := 1.25

func _interaction_areas() -> Array:
	var result: Array = []
	result.append_array(_markers.values())
	if is_instance_valid(entries):
		result.append_array(entries.markers.values())
		result.append_array(entries.climb_areas.values())
	for fixture in _part_nodes.values():
		result.append(fixture.marker)
	if is_instance_valid(security):
		for head in security.cameras.values():
			if is_instance_valid(head):
				result.append_array(head.find_children("*","Area3D",false,false))
		for laser in security.lasers.values():
			if is_instance_valid(laser.switch):
				result.append_array(laser.switch.find_children("*","Area3D",false,false))
	if is_instance_valid(van):
		result.append_array(van.find_children("*","Area3D",false,false))
	return result


func nearby_focus(player: CharacterBody3D) -> StringName:
	var view := get_viewport().get_camera_3d()
	if not view or not is_instance_valid(player):
		return &""
	var eye: Vector3 = player.tracer_eye_origin()
	var forward := (-view.global_basis.z).slide(Vector3.UP).normalized()
	var best := &""
	var best_score := INF
	var space := get_world_3d().direct_space_state
	for candidate in _interaction_areas():
		if not is_instance_valid(candidate) or not candidate is Area3D:
			continue
		var area: Area3D = candidate
		if not area.is_inside_tree() or area.collision_layer & 2==0:
			continue
		var shape_node: CollisionShape3D = area.get_child(0) as CollisionShape3D if area.get_child_count()>0 else null
		if not shape_node or not shape_node.shape is BoxShape3D:
			continue
		var half: Vector3 = (shape_node.shape as BoxShape3D).size*0.5
		var local: Vector3 = area.global_transform.affine_inverse()*eye
		var inner := Vector3(clampf(local.x,-half.x,half.x),clampf(local.y,-half.y,half.y),clampf(local.z,-half.z,half.z))
		var closest: Vector3 = area.global_transform*inner
		var distance := eye.distance_to(closest)
		if distance>NEAR_REACH or absf(closest.y-eye.y)>1.7:
			continue
		var flat: Vector3 = (area.global_position-eye).slide(Vector3.UP)
		var facing := 1.0 if flat.length()<0.35 else forward.dot(flat.normalized())
		if facing<0.3:
			continue
		var query := PhysicsRayQueryParameters3D.create(eye,closest,1,[player.get_rid()])
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and hit.position.distance_to(closest)>0.18:
			continue
		var score := distance-facing*0.5
		if score<best_score:
			best_score = score
			best = StringName(area.get_meta("interaction",&""))
	return best


func interaction_prompt(action: String) -> String:
	match action:
		"heist_ladder_bottom": return "Leiter hochklettern"
		"heist_ladder_top": return "Leiter hinunterklettern"
		"heist_board":
			if quest.phase==Quest.Phase.OFFERED:
				var counts := ready_count()
				return "Mission starten" if counts.y<=1 else "Bereit für die Abfahrt (%d/%d)" % [counts.x,counts.y]
			return "In Vespers Van einsteigen"
		"heist_van_rear":
			if quest.phase==Quest.Phase.ESCAPE and carrying(multiplayer.get_unique_id()):
				return "Goldenes Werk verladen"
			return "Bauteil aus dem Laderaum nehmen" if quest.active() and not quest.entry_pending else "Vespers Laderaum"
		"heist_cellar": return "Gewölbetür entriegeln"
		"heist_tower": return "Turmtür · 1704"
		"heist_drill": return "Am Maulwurf arbeiten"
		"heist_card_blue","heist_card_red": return "Ausweiskarte nehmen"
		"heist_vault": return "Chronometer-Schlüssel einsetzen"
		"heist_key": return "Chronometer-Schlüssel nehmen"
		"heist_work": return "Das Goldene Werk tragen"
		"heist_roof_exit": return "Dachluke zum Gewölbe öffnen"
		"heist_service": return "Ladehof-Rolltor öffnen"
		"heist_security_panel": return "Sicherheitstechnik abschalten"
	if action.begins_with("heist_part_"):
		return PART_NAMES.get(action.trim_prefix("heist_part_"),"Bauteil")+" nehmen"
	if action.begins_with("heist_camera_") or action.begins_with("heist_laser_"):
		return "Gerät manipulieren"
	if action.begins_with("heist_route_"):
		return {"drain":"Kanalgitter öffnen","drain_exit":"Schacht verlassen","cut_outer":"Außenzaun schneiden",
			"cut_inner":"Innenzaun schneiden","ladder":"Zur Westgalerie klettern","slide":"Seil zum Uhrturm spannen",
			"charge":"Glockenschlag anbringen"}.get(action.trim_prefix("heist_route_"),"Einstieg")
	return ""


func _build_ui() -> void:
	_hud.layer = 5
	add_child(_hud)
	_panel = PanelContainer.new()
	_hud.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -378
	_panel.offset_top = 250
	_panel.offset_right = -20
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective = Label.new()
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_objective)
	_boss_panel = VBoxContainer.new()
	_hud.add_child(_boss_panel)
	_boss_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -258
	_boss_panel.offset_right = 258
	_boss_panel.offset_top = 54
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.text = "DIREKTOR AUREL KRANICH\nHüter der gezählten Stunden"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_panel.add_child(title)
	var bars := Control.new()
	bars.custom_minimum_size.y = 14
	_boss_panel.add_child(bars)
	_damage_tail = _bar(Color("#ffc46b"),bars)
	_boss_bar = _bar(Color("#c23a2e"),bars)
	for split in [0.33,0.66]:
		var marker := ColorRect.new()
		marker.color = Color("#eed5bb")
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(marker)
		marker.set_anchor(SIDE_LEFT,split)
		marker.set_anchor(SIDE_RIGHT,split)
		marker.set_anchor(SIDE_BOTTOM,1.0)
		marker.offset_right = 1.0
	_planner = PopupPanel.new()
	_planner.name = "HeistPlan"
	add_child(_planner)
	_buttons = VBoxContainer.new()
	_buttons.custom_minimum_size = Vector2(510,330)
	_planner.add_child(_buttons)
	_planner.popup_hide.connect(_recapture)
	_departure = PopupPanel.new()
	_departure.name = "HeistDeparture"
	add_child(_departure)
	_departure_box = VBoxContainer.new()
	_departure_box.custom_minimum_size = Vector2(380,220)
	_departure.add_child(_departure_box)
	_departure.popup_hide.connect(_recapture)
	_panel.hide()
	_boss_panel.hide()


func _bar(fill: Color,parent: Control) -> ProgressBar:
	var result := ProgressBar.new()
	result.show_percentage = false
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(4)
	result.add_theme_stylebox_override("fill",style)
	result.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	return result


func show_planner() -> void:
	if multiplayer.get_unique_id() not in crew or quest.phase not in [Quest.Phase.BOARDING,Quest.Phase.DRIVING]:
		return
	_planner_for_drive = _can_open_drive_menu()
	if not quest.route.is_empty() and not _planner_for_drive:
		return
	var menu_size := Vector2i(380,130) if _planner_for_drive else Vector2i(510,330)
	_buttons.custom_minimum_size = Vector2(menu_size)
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = "DAS UHRWERK · Planungstisch"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_buttons.add_child(title)
	_route_info = Label.new()
	_route_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buttons.add_child(_route_info)
	if _planner_for_drive:
		title.text = "DAS UHRWERK · Fahrt zum Einstieg"
		_route_info.text = Quest.ROUTES[quest.route][0]
		_button("Fahrt überspringen","skip_drive",null,multiplayer.get_unique_id()!=quest.owner)
	elif quest.phase==Quest.Phase.BOARDING:
		_button("Losfahren","depart",null,multiplayer.get_unique_id()!=quest.owner)
	else:
		for id in Quest.ROUTES:
			var route: Array = Quest.ROUTES[id]
			_button("%s · %s — %s" % [id.to_upper(),route[0],route[1]],"vote",id)
		_button("Einstieg bestätigen","confirm",null,multiplayer.get_unique_id()!=quest.owner)
	_button("Weiterfahren" if _planner_for_drive else "Schließen","close",null)
	_update_ballot()
	_planner.popup_centered(menu_size)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _recapture() -> void:
	if bool(world.in_game) and cinema.id.is_empty() and world._active_panel==null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _button(title: String,action: String,value: Variant,disabled := false) -> void:
	var button := Button.new()
	button.text = title
	button.disabled = disabled
	_buttons.add_child(button)
	button.pressed.connect(func():
		if action in ["close","depart","confirm","skip_drive"]: _planner.hide()
		if action!="close": request(action,value))


func _update_ballot() -> void:
	if _planner_for_drive or not is_instance_valid(_route_info):
		return
	if quest.phase==Quest.Phase.BOARDING:
		_route_info.text = "Crew im Fahrzeug: %d / %d" % [crew.size(),world.MAX_PLAYERS]
	else:
		var mine: String = quest.votes.get(multiplayer.get_unique_id(),"")
		var leading := quest.vote_winner()
		_route_info.text = "Deine Wahl: %s · Mehrheit: %s" % [Quest.ROUTES[mine][0] if Quest.ROUTES.has(mine) else "offen",
			Quest.ROUTES[leading][0] if Quest.ROUTES.has(leading) else "offen"]
		if Quest.ROUTES.has(mine):
			_route_info.text += "\nAusrüstung: "+Quest.ROUTES[mine][2]


func _objective_points(peer: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	if not quest.scene.is_empty():
		return points
	if quest.phase==Quest.Phase.OFFERED and is_instance_valid(van):
		points.append(van.to_global(Vector3(1.38,1.35,0.28)))
		return points
	if peer not in crew or not quest.active():
		return points
	if quest.entry_pending:
		if quest.ladder_times.has(peer):
			return points
		for marker: Area3D in entries.markers.values():
			if marker.collision_layer==2:
				points.append(marker.global_position+Vector3.UP*0.34)
		return points
	if quest.phase in [Quest.Phase.VAULT_OPEN,Quest.Phase.ESCAPE]:
		if quest.work_peer==0:
			points.append(work.global_position+Vector3.UP*0.60)
		elif quest.work_peer==peer and is_instance_valid(van) and van.opened:
			points.append(van.to_global(Vector3(0,1.47,3.0)))
		return points
	if _key.visible:
		points.append(_key.global_position+Vector3.UP*0.26)
	elif quest.key_peer==peer and not quest.key_inserted:
		points.append(_markers.vault.global_position+Vector3.LEFT*0.24)
	if _markers.roof_exit.collision_layer==2:
		points.append(_markers.roof_exit.global_position+Vector3.UP*0.32)
	if _parts.has(peer) or not quest.fault.is_empty():
		points.append(_markers.drill.global_position+Vector3.UP*0.75)
	elif quest.assault and quest.drill_parts.size()<3 and is_instance_valid(van) and van.opened:
		points.append(van.to_global(Vector3(0,1.35,3.0)))
	if "cellar" not in quest.opened and not quest.shaft_reached:
		var needs_card: bool = security.deployment.get("locks",{}).get("cellar")=="card_blue" and "card_blue" not in quest.opened
		var target: Area3D = _markers.card_blue if needs_card else _markers.cellar
		var offset := Vector3.UP*0.34 if needs_card else Vector3(1.0,0.27,0.25)
		points.append(target.to_global(offset))
	elif not quest.boss_awake and "tower" not in quest.opened and quest.route!="d":
		var needs_card := "card_red" not in quest.opened
		var target: Area3D = _markers.card_red if needs_card else _markers.tower
		var offset := Vector3.UP*0.34 if needs_card else Vector3(-0.25,0.34,0.0)
		points.append(target.to_global(offset))
	return points


func _update_objective_glints() -> void:
	var points: Array[Vector3] = []
	if world.in_game and cinema.id.is_empty() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		points = _objective_points(multiplayer.get_unique_id())
	for i in _objective_glints.size():
		var marker := _objective_glints[i]
		marker.visible = i<points.size()
		if marker.visible:
			marker.global_position = points[i]


func _draw_ui(delta: float) -> void:
	var show_ui := bool(world.in_game) and cinema.id.is_empty() and multiplayer.get_unique_id() in crew
	_panel.visible = show_ui and quest.phase!=Quest.Phase.NONE
	var show_drive_menu := show_ui and _can_open_drive_menu() and world._active_panel==null
	if _planner.visible:
		if (_planner_for_drive and not show_drive_menu) or (not _planner_for_drive and not quest.route.is_empty()):
			_planner.hide()
		elif not _planner_for_drive:
			_update_ballot()
	if show_drive_menu and not _drive_menu_shown and multiplayer.get_unique_id()==quest.owner:
		_drive_menu_shown = true
		show_planner()
	if quest.phase!=Quest.Phase.DRIVING:
		_drive_menu_shown = false
	if _departure.visible:
		if quest.phase!=Quest.Phase.OFFERED:
			_departure.hide()
		else:
			var key := "%s|%s" % [ready_count(),quest.ready.has(multiplayer.get_unique_id())]
			if key!=_departure_key:
				_departure_key = key
				_refresh_departure()
	_boss_panel.visible = show_ui and quest.boss_awake and not quest.boss_down
	_boss_bar.max_value = maxi(1,quest.boss_max)
	_damage_tail.max_value = _boss_bar.max_value
	_boss_bar.value = quest.boss_hp
	_damage_tail.value = maxf(quest.boss_hp,move_toward(_damage_tail.value,quest.boss_hp,delta*440.0))
	if not _panel.visible:
		return
	var target := Vector3.INF
	var caption := "DAS UHRWERK"
	var objective := ""
	match quest.phase:
		Quest.Phase.OFFERED: objective = "Am Van [F] drücken, um zu starten" if ready_count().y<=1 else "Am Van [F] · bereit %d/%d" % [ready_count().x,ready_count().y]; target = van.global_position if is_instance_valid(van) else world.bar.outside
		Quest.Phase.BOARDING: objective = "Planungstisch öffnen [F]"
		Quest.Phase.DRIVING: objective = "Einstieg abstimmen [F]" if quest.route.is_empty() else "Fahrt zum Einstieg · Planungstisch [F]"
		Quest.Phase.VAULT_OPEN: objective = "Das Goldene Werk aufnehmen"; target = work.global_position
		Quest.Phase.ESCAPE: objective = "Bring das Goldene Werk zum Van"; target = van.global_position if is_instance_valid(van) else world.bar.outside
		Quest.Phase.EXTRACTED: objective = "Flucht"
		Quest.Phase.DEBRIEF: objective = "Zurück im Keller"
		Quest.Phase.COMPLETE: objective = "✓ Das Uhrwerk abgeschlossen"
		Quest.Phase.FAILED: objective = "Versuch beendet. Morgen erneut mit Vesper sprechen."
		_:
			if quest.active():
				var route: Array = Quest.ROUTES.get(quest.route,[])
				if not route.is_empty():
					caption += " · "+route[0]
				if quest.entry_pending:
					objective = {"b":"Öffne den Kanal und krieche zum Ausstieg.","c":"Schneide beide Zaunfelder im Dunkeln und benutze die Leiter.",
						"d":"Befestige das Seil und rutsche zum Uhrturm.","e":"Bringe Glockenschlag am Haupttor an."}.get(quest.route,"Einstieg sichern")
					if quest.ladder_times.has(multiplayer.get_unique_id()):
						objective = "Westgalerie erreicht · Warte auf die Crew"
				elif not quest.shaft_reached:
					objective = "Finde den Weg ins Gewölbe"
					target = building.to_global(Vector3(2.5,0,6.6))
				if quest.drill_parts.size()<3:
					objective += "\nBaue den Maulwurf auf · %d / 3" % quest.drill_parts.size()
				else:
					objective += "\nMaulwurf · %d %%%s" % [int(quest.drill_progress)," · "+quest.fault if not quest.fault.is_empty() else ""]
				objective += "\n✓ Kranich ausgeschaltet" if quest.boss_down else "\nSchalte Direktor Kranich aus"
				objective += "\n✓ Zeitschloss" if quest.key_inserted else "\nSetze den Chronometer-Schlüssel ein"
				objective = objective.strip_edges()
	if target.is_finite() and is_instance_valid(world.waypoints):
		var marker := Vector2(target.x,target.z)
		if marker!=_last_target:
			_last_target = marker
			world.waypoints.place(marker)
	var note := "\n"+_notice if world.clock.seconds()<_notice_until else ""
	_objective.text = "%s\n%s%s%s" % [caption,objective,"\nAlarmstufe %d" % quest.alarm if quest.alarm>0 else "",note]

var _lock_froze := false
var _lock_controls := true


func _build_locks() -> void:
	_lock_popup = PopupPanel.new()
	add_child(_lock_popup)
	_lock_panel = preload("res://county_lock_dialog.gd").new()
	_lock_popup.add_child(_lock_panel)
	_lock_panel.security = self
	_lock_panel.custom_minimum_size = Vector2(335,255)
	_lock_popup.close_requested.connect(cancel_lock)
	# Hat das Popup den Tastaturfokus, landet die Sprungtaste dort statt beim Spiel: ebenfalls auswerten.
	_lock_popup.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("jump"):
			_lock_panel.press())
	_code_popup = PopupPanel.new()
	add_child(_code_popup)
	_keypad = preload("res://bank_keypad.gd").new()
	_code_popup.add_child(_keypad)
	_keypad.custom_minimum_size = Vector2(325,150)
	_keypad.submitted.connect(func(_action,digits): request("code",digits))
	_keypad.closed.connect(cancel_lock)
	_code_popup.close_requested.connect(cancel_lock)


func _key_code(target: String) -> String:
	return "1704" if target=="tower" else "%04d" % (1200+posmod(hash([quest.layout_day,"Gewölbe"]),8700))


func _start_keypad(peer: int,position: Vector3,target: String) -> void:
	_operations[peer] = {"kind":"code","gate":target,"end":world.clock.seconds()+30.0,"at":position}
	if peer==multiplayer.get_unique_id():
		_show_keypad(target)
	elif multiplayer.get_peers().has(peer):
		_show_keypad.rpc_id(peer,target)


@rpc("authority","call_remote","reliable")
func _show_keypad(target: String) -> void:
	_code_popup.popup_centered()
	_keypad.show()
	_keypad.begin(StringName(target))
	# Zahlenfeld bedienbar machen: Maus frei, Figur steht still (sonst tippt man 1-4 in die Hotbar
	# und läuft mit WASD vom Feld weg, was die Eingabe abbricht).
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player := _player(multiplayer.get_unique_id())
	if player and not _lock_froze:
		_lock_froze = true
		_lock_controls = player.input_enabled
		player.input_enabled = false
	_keypad.message.text = "Turm · Code eingeben" if target=="tower" else "Gewölbe · Code eingeben"


func _code_input(peer: int,player: CharacterBody3D,code: Variant) -> void:
	var op: Dictionary = _operations.get(peer,{})
	if op.get("kind")!="code" or not code is String or player.global_position.distance_to(op.at)>3.42:
		return
	if code==_key_code(op.gate):
		quest.opened.append(op.gate)
		_operations.erase(peer)
		_close_lock_peer(peer)
		_publish()
		return
	if peer==multiplayer.get_unique_id():
		_code_error()
	elif multiplayer.get_peers().has(peer):
		_code_error.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _code_error() -> void:
	Sounds.play_effect(self,&"heist_keypad_error",-8.0)
	_keypad.message.text = "Falscher Code. Prüfe den Hinweis."
	_keypad.entry.select_all()


## Geschicklichkeits-Minispiele (gleiches Fenster wie das Schlossknacken: Leertaste im grünen Bereich).
const SKILLS := {
	"drain":["Kanalgitter abschrauben",4],
	"cut_outer":["Außenzaun durchschneiden",3],
	"cut_inner":["Innenzaun durchschneiden",3],
	"charge":["Sprengladung verdrahten",3],
	"device":["Sicherung überbrücken",2],
	"security_panel":["Sicherheitstechnik abschalten",2],
	"fix":["Maulwurf warten",3],
	"slide":["Enterhaken abschießen",3],
}


## Jede Aktion hat ihr eigenes Minispiel (heist_central/minigames/). Der Host merkt sich nur,
## wer gerade woran arbeitet, und nimmt das Ergebnis frühestens nach MIN_TIME an.
const GAMES := {
	"drain":"res://heist_central/minigames/wrench_game.gd",
	"cut_outer":"res://heist_central/minigames/cutter_game.gd",
	"cut_inner":"res://heist_central/minigames/cutter_game.gd",
	"charge":"res://heist_central/minigames/wiring_game.gd",
	"device":"res://heist_central/minigames/tuner_game.gd",
	"security_panel":"res://heist_central/minigames/breaker_game.gd",
	"fix":"res://heist_central/minigames/coolant_game.gd",
	"slide":"res://heist_central/minigames/hook_game.gd",
}
const MIN_TIME := {"drain":5.0,"cut_outer":4.0,"cut_inner":4.0,"charge":4.0,"device":1.5,"security_panel":4.0,"fix":3.0,"slide":2.5}
const GAME_POSE := {"drain":-3.0,"cut_outer":-5.0,"cut_inner":-5.0,"charge":-5.0,"device":-4.0,"security_panel":-4.0,"fix":-3.0,"slide":-4.0}
var _game: Control
var _game_layer: CanvasLayer
var _game_skill := ""
var _game_controls := true


func _start_skill(peer: int,position: Vector3,then: String,skill: String) -> void:
	_operations[peer] = {"kind":"skill","then":then,"skill":skill,"start":world.clock.seconds(),
		"end":world.clock.seconds()+240.0,"at":position}
	_send_minigame(peer,skill)


func _send_minigame(peer: int,skill: String) -> void:
	if peer==multiplayer.get_unique_id():
		_open_minigame(skill)
	elif multiplayer.get_peers().has(peer):
		_open_minigame.rpc_id(peer,skill)


@rpc("authority","call_remote","reliable")
func _open_minigame(skill: String) -> void:
	_close_minigame()
	if not GAMES.has(skill):
		return
	if not is_instance_valid(_game_layer):
		_game_layer = CanvasLayer.new()
		_game_layer.layer = 40
		add_child(_game_layer)
	_game = load(GAMES[skill]).new()
	if skill=="cut_inner":
		_game.setup_inner(true)
	_game_layer.add_child(_game)
	_game.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	_game.position = (get_viewport().get_visible_rect().size-_game.custom_minimum_size)*0.5
	_game_skill = skill
	var game := _game
	var opened_at: float = world.clock.seconds()
	_game.finished.connect(func(success: bool):
		if success:
			var remaining: float = float(MIN_TIME[skill])+0.10-(world.clock.seconds()-opened_at)
			if remaining>0.0:
				await get_tree().create_timer(remaining).timeout
		if not is_instance_valid(game) or _game!=game:
			return
		if success:
			request("minigame_done",skill)
		_close_minigame())
	_game.noise.connect(func(): request("minigame_noise",skill))
	_game.open(self)
	var player := _player(multiplayer.get_unique_id())
	if player:
		_game_controls = player.input_enabled
		player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_minigame() -> void:
	if not is_instance_valid(_game):
		return
	_game.queue_free()
	_game = null
	_game_skill = ""
	var player := _player(multiplayer.get_unique_id())
	if player:
		player.input_enabled = _game_controls or _input_free()
		player.gear.service_pose = Vector2(-1,0)
	_recapture()


## Kein Fenster, keine Szene, kein Menü offen: dann muss der Spieler sich bewegen dürfen.
func _input_free() -> bool:
	return world._active_panel==null and cinema.id.is_empty() and not is_instance_valid(_game) \
		and not (is_instance_valid(_lock_popup) and _lock_popup.visible) and not (is_instance_valid(_code_popup) and _code_popup.visible)


func _pose_minigame() -> void:
	if not is_instance_valid(_game):
		return
	var player := _player(multiplayer.get_unique_id())
	if player:
		player.gear.service_pose = Vector2(clampf(0.15+0.8*_game.meter.value+0.05*sin(_game.time*6.0),0.0,1.0),float(GAME_POSE.get(_game_skill,-4.0)))


func _minigame_result(peer: int,player: CharacterBody3D,skill: Variant,noise: bool) -> void:
	var op: Dictionary = _operations.get(peer,{})
	if op.get("kind")!="skill" or op.get("skill")!=skill or player.global_position.distance_to(op.at)>4.6:
		return
	var now: float = world.clock.seconds()
	if noise:
		if quest.active() and quest.alarm<1:
			set_alarm(1)
		return
	if now-float(op.start)<float(MIN_TIME.get(skill,1.0)):
		return
	_operations.erase(peer)
	_complete_operation(peer,String(op.then),now)
	_publish()


func _start_lockpick(peer: int,position: Vector3) -> void:
	_operations[peer] = {"kind":"lockpick","current":0,"start":world.clock.seconds(),"end":world.clock.seconds()+16.0,"at":position}
	_lock_stage(peer,false)


func lock_phase(now: float,started: float) -> float:
	return 1.0-absf(1.0-fposmod((now-started)*0.85,2.0))


func _lock_stage(peer: int,failed: bool) -> void:
	var op: Dictionary = _operations[peer]
	var center := 0.24+0.52*float(posmod(hash([peer,op.current,quest.layout_day]),71))/70.0
	op.center = center
	op.width = 0.12-0.017*op.current
	var total: int = int(op.get("stages",3))
	var title: String = str(op.get("title","Schloss öffnen"))
	if peer==multiplayer.get_unique_id():
		_show_lockpick(op.current,op.start,center,op.width,failed,total,title)
	elif multiplayer.get_peers().has(peer):
		_show_lockpick.rpc_id(peer,op.current,op.start,center,op.width,failed,total,title)


@rpc("authority","call_remote","reliable")
func _show_lockpick(stage: int,start: float,center: float,width: float,failed: bool,total := 3,title := "Schloss öffnen") -> void:
	if not _lock_popup.visible:
		_lock_popup.popup_centered()
		# Während des Schlossknackens steht die Figur still (sonst springt sie mit der Leertaste
		# z. B. an der Kellertür die Treppe hinunter und bricht den Versuch ab).
		var player := _player(multiplayer.get_unique_id())
		if player and not _lock_froze:
			_lock_froze = true
			_lock_controls = player.input_enabled
			player.input_enabled = false
	_lock_panel.show()
	_lock_panel.begin(stage,total,start,center,width,failed)
	_lock_panel._title.text = title
	if failed:
		Sounds.play_effect(self,&"heist_skill_miss",-9.0)
	elif stage>0:
		var cue: StringName = &"heist_grate_bolt" if title.begins_with("Kanal") else (&"heist_wire_cut" if "zaun" in title else &"heist_skill_hit")
		Sounds.play_effect(self,cue,-7.0,0.95+0.05*stage)


func tap_lock() -> void:
	request("lock_tap")


func cancel_lock() -> void:
	request("cancel")
	_close_lock()


func _lock_input(peer: int,player: CharacterBody3D) -> void:
	var op: Dictionary = _operations.get(peer,{})
	if op.get("kind")!="lockpick" or player.global_position.distance_to(op.at)>3.42:
		return
	var now: float = world.clock.seconds()
	var success := absf(lock_phase(now,op.start)-float(op.center))<=float(op.width)
	op.current += int(success)
	if op.current>=int(op.get("stages",3)):
		_operations.erase(peer)
		_close_lock_peer(peer)
		quest.opened.append("cellar")
		_publish()
	else:
		op.start = now
		op.end = now+16.0
		_lock_stage(peer,not success)


func _close_lock_peer(peer: int) -> void:
	if peer==multiplayer.get_unique_id():
		_close_lock()
	elif multiplayer.get_peers().has(peer):
		_close_lock.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _close_lock() -> void:
	_close_minigame()
	if is_instance_valid(_lock_popup):
		_lock_popup.hide()
	if _lock_froze:
		_lock_froze = false
		var player := _player(multiplayer.get_unique_id())
		if player:
			player.input_enabled = _lock_controls
	if is_instance_valid(_code_popup):
		_code_popup.hide()
	var me := _player(multiplayer.get_unique_id())
	if me and not me.input_enabled and _input_free() and not controls(me):
		me.input_enabled = true
	_recapture()


func lock_input(event: InputEvent) -> bool:
	if is_instance_valid(_game):
		if event.is_action_pressed("pause_menu"):
			cancel_lock()
		else:
			_game.handle(event)
		return true
	if not _lock_popup.visible and not _code_popup.visible:
		return false
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("interact") and _lock_popup.visible:
		cancel_lock()
		return true
	if event.is_action_pressed("jump") and _lock_popup.visible:
		_lock_panel.press()
		return true
	return false

var _time_color: MeshInstance3D


func _update_time_color() -> void:
	var player := _player(multiplayer.get_unique_id())
	var active: bool = is_instance_valid(player) and is_instance_valid(boss) and not quest.boss_down and quest.scene.is_empty() and world.clock.seconds()<player.heist_time_ends and player.heist_time_scale<1.0
	if not active:
		if is_instance_valid(_time_color):
			_time_color.hide()
		return
	if not is_instance_valid(_time_color):
		_time_color = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2,2)
		_time_color.mesh = quad
		_time_color.extra_cull_margin = 16000.0
		_time_color.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = preload("res://heist_central/roof_time.gdshader")
		material.render_priority = -100
		material.set_shader_parameter("compatibility",ProjectSettings.get_setting("rendering/renderer/rendering_method")=="gl_compatibility")
		_time_color.material_override = material
		add_child(_time_color)
	_time_color.show()
	_time_color.material_override.set_shader_parameter("boss_feet",boss.global_position)


@rpc("authority","call_local","reliable")
func roof_coin_burst(at: Vector3,temporal: bool,radius: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_squared_to(at)>65.0*65.0:
		return
	var burst := P.pivot(self,Vector3.ZERO)
	burst.global_position = at
	var hot := Color("#63e3ff") if temporal else Color("#ff9a42")
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = hot
	var ring := TorusMesh.new()
	ring.inner_radius = 0.88
	ring.outer_radius = 1.0
	ring.rings = 24
	ring.ring_segments = 8
	var sweep := P.piece(burst,ring,Vector3.UP*0.08,material)
	sweep.scale = Vector3(0.20,0.07,0.20)
	var flash := OmniLight3D.new()
	flash.light_color = hot
	flash.light_energy = 4.0
	flash.omni_range = radius+1.6
	flash.position = Vector3.UP*0.46
	burst.add_child(flash)
	var tween := burst.create_tween().set_parallel()
	tween.tween_property(sweep,"scale",Vector3(radius,0.13,radius),0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(material,"albedo_color:a",0.0,0.38)
	tween.tween_property(flash,"light_energy",0.0,0.26)
	tween.chain().tween_callback(burst.queue_free)


func apply_time_effect(peer: int,factor: float,seconds: float) -> void:
	if peer==multiplayer.get_unique_id():
		_time_effect(factor,seconds)
	elif multiplayer.get_peers().has(peer):
		_time_effect.rpc_id(peer,factor,seconds)


@rpc("authority","call_remote","reliable")
func _time_effect(factor: float,seconds: float) -> void:
	var player := _player(multiplayer.get_unique_id())
	if player:
		player.heist_time_scale = factor
		player.heist_time_ends = world.clock.seconds()+seconds
