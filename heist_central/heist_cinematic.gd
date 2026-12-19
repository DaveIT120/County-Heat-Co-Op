extends CanvasLayer

const Pose := preload("res://heist_central/pose_track.gd")
const Props := preload("res://prop_mesh.gd")
const L := preload("res://heist_central/central_layout.gd")
const Sounds := preload("res://field_audio.gd")
const DURATIONS := {"c1":23.5,"c2":14.0,"c3":12.0,"c3_confirm":4.0,"c4a":20.0,"c4b":12.0,"c4c":10.0,
	"c4d":16.0,"c4e":10.5,"c5":31.0,"c5_vault":5.5,"c5b":6.0,"c5c":3.0,"c6":3.0,
	"c7":18.0,"c8":14.0,"c9":22.0,"c10":26.0}
# Timing keys contain the cut, lens, usable camera offsets, target and subtitle.
const SHOTS := {
	"c1":[[0,50,Vector3(2.6,1.7,0.4),Vector3(0,1.42,-3.62),""],
		[3,32,Vector3(0.6,1.75,-2.6),Vector3(0,1.57,-3.62),"Vesper: Du kommst oft genug, um zu wissen, dass ich mehr als Gläser poliere."],
		[6.4,40,Vector3(-0.74,1.57,-1.92),Vector3(0,1.42,-3.62),""],
		[9,28,Vector3(0.2,1.92,-2.88),Vector3(0,1.07,-2.97),"Vesper: Das Zentralamt für Statistik."],
		[12.2,36,Vector3(0.3,1.58,-2.52),Vector3(0,1.53,-3.62),"Vesper: Unter der Uhr liegt das Goldene Werk. Es gehört mir. Seit dreihundert Jahren."],
		[19,45,Vector3(1.34,1.5,-2.11),Vector3(0,1.49,-3.08),"Vesper: Ich fahre. Ihr arbeitet. Der Van steht oben."]],
	"c2":[[0,42,Vector3(-5.2,2.3,-6.4),Vector3(0,1.1,0),"",Vector3(-4.4,2.0,-5.4),40],
		[2.8,30,Vector3(-0.9,1.85,-4.3),Vector3(-0.5,1.52,-1.27),"Vesper: Hinten rein. Und fass nichts an, was tickt.",Vector3(-0.75,1.8,-3.7),28],
		[5,45,Vector3(3.4,1.55,0.6),Vector3(0.6,1.2,0.4),"",Vector3(3.0,1.5,1.2),42],
		[8.6,50,Vector3(0.6,1.7,6.4),Vector3(0,1.3,1.5),"",Vector3(0.3,1.65,4.9),46],
		[10.6,36,Vector3(0.3,1.6,-1.95),Vector3(-0.5,1.52,-1.27),"Vesper: Verdammte Deckenhöhe."],
		[12.4,50,Vector3(4.6,2.6,5.0),Vector3(0,1.0,0),"",Vector3(5.4,3.0,5.6),52]],
	"c3":[[0,42,Vector3(-25,40,22),Vector3.ZERO,""],[3,36,Vector3(3.5,1.30,1.3),Vector3(0,1.2,-1.5),""],
		[6,62,Vector3(0,1.9,2.05),Vector3(0,1.2,-1.2),""],[9,42,Vector3(0.12,2.02,1.11),Vector3(0.12,1.01,0.95),"Vesper: Vier Wege rein. Sucht euch einen aus."]],
	"c3_confirm":[[0,37,Vector3(0.13,1.95,1.6),Vector3(0.0,1.0,0.95),""],
		[1.6,34,Vector3(0.3,1.6,-1.95),Vector3(-0.5,1.52,-1.27),"Vesper: Wir machen es auf eure Art."]],
	"c4a":[[0,45,Vector3(8.0,9.0,10.0),Vector3(0,1,0),"",Vector3(7.0,7.6,8.6),42],
		[3,36,Vector3(-0.95,1.75,-2.6),Vector3(-2.35,1.45,-0.9),"Pförtner: Lieferung um diese Zeit?",Vector3(-1.0,1.72,-2.35),33],
		[6.2,32,Vector3(-1.4,1.8,-3.9),Vector3(-0.5,1.52,-1.27),"Vesper: Lochkarten. Dringend. Sie wissen ja, wie die Statistik ist.",Vector3(-1.1,1.76,-3.4),29],
		[11.8,50,Vector3(0.0,1.8,0.3),Vector3(0,1.2,2.6),""],[17,50,Vector3(5,5,7),Vector3(0,0.73,2),"",Vector3(6,6,8.5),52]],
	# Einstiege b–e: Bezug liegt am Einstieg, -Z zeigt in die Halle bzw. den Turmraum.
	"c4b":[[0,48,Vector3(2.4,3.2,-7.0),Vector3(0,0.6,0),"",Vector3(1.8,2.8,-6.0),45],
		[2.6,34,Vector3(-1.1,1.0,-2.8),Vector3(0,0.4,0),""],
		[5,32,Vector3(0.9,0.35,-5.6),Vector3(0,1.2,-2.0),"",Vector3(0.8,0.4,-5.2),30],
		[8.2,45,Vector3(-1.6,1.7,-7.2),Vector3(0,1.2,-3.0),""],
		[10.2,55,Vector3(0.4,1.75,0.9),Vector3(0,1.4,-8),"",Vector3(0.3,1.7,0.2),55]],
	"c4c":[[0,46,Vector3(3.0,1.36,5.5),Vector3(0,0.76,-0.3),"",Vector3(2.4,1.56,4.6),44,"actor"],
		[2.4,38,Vector3(2.0,0.4,1.3),Vector3(0,0.8,-0.3),"",Vector3(1.8,0.6,1.1),36,"actor"],
		[5,40,Vector3(1.8,-0.6,2.4),Vector3(0,0.6,-0.4),"",Vector3(1.6,-0.5,2.1),38,"actor"],
		[7.6,50,Vector3(0.9,0.86,-2.9),Vector3(0,0.16,0),"",Vector3(0.8,0.76,-2.5),48,"actor"]],
	"c4d":[[0,50,Vector3(3.5,1.36,4.0),Vector3(0,0.56,-2.0),"",Vector3(3.0,1.16,3.4),48,"actor"],
		[3.3,34,Vector3(1.2,0.6,-1.7),Vector3(0,0.9,0),"",Vector3(1.0,0.65,-1.5),32,"actor"],
		[7.1,46,Vector3(3.2,0.56,-1.8),Vector3(0,0.86,0),"",Vector3(2.8,0.76,-1.2),44,"actor"],
		[9.6,50,Vector3(0.9,1.5,3.8),Vector3(0,0.9,-5.0),"",Vector3(0.7,1.3,3.0),46,"actor"],
		[10.4,48,Vector3(1.7,1.06,-2.6),Vector3(0,0.06,0),"",Vector3(1.5,0.96,-2.2),46,"actor"]],
	"c4e":[[0,40,Vector3(3.4,1.55,12.4),Vector3(0,1.3,6.2),"Vesper: Drei. Zwei. Glocke.",Vector3(2.8,1.45,11.6),36],
		[2.6,52,Vector3(-7.5,4.2,-9.5),Vector3(0,1.9,3.0),"",Vector3(-6.6,3.7,-8.4),48],
		[5.4,44,Vector3(-4.4,1.5,-13.0),Vector3(-1.0,1.25,0.5),"",Vector3(-4.0,1.45,-15.0),40],
		[7.8,50,Vector3(0.9,2.0,3.5),Vector3(0,2.6,-45.0),"",Vector3(0.6,1.9,-3.0),46]],
	"c5":[[0,55,Vector3(-0.8,1.75,-6.2),Vector3(0,1.05,0),"",Vector3(-0.5,1.7,-4.6),50],
		[3.2,30,Vector3(-0.30,1.52,-0.82),Vector3(-0.10,1.14,-0.30),"",Vector3(-0.26,1.48,-0.70),26],
		[6,32,Vector3(-0.55,1.62,-1.95),Vector3(0,1.55,0),"",Vector3(-0.45,1.62,-1.7),30],
		[8.6,28,Vector3(0.0,1.66,-1.55),Vector3(0,1.62,0),"Kranich: Neunzehn Minuten zu spät. Ich habe es notiert.",Vector3(0.0,1.66,-3.4),46],
		[12.3,38,Vector3(-0.55,1.85,0.75),Vector3(-0.6,1.25,-6.4),"Kranich: Jede Sekunde in dieser Stadt wird gezählt. Eure sind gleich vorbei."],
		[15,62,Vector3(-0.75,0.32,-1.35),Vector3(0,1.6,0),"",Vector3(-0.55,0.30,-1.6),58],
		[17.4,30,Vector3(-0.65,0.95,-3.6),Vector3(0,1.5,0),"",Vector3(-0.55,1.05,-3.1),27],
		[19.3,58,Vector3(-0.85,3.0,-3.9),Vector3(0,0.9,-1.2),"Direktor Aurel Kranich · Hüter der gezählten Stunden",Vector3(-0.7,2.8,-4.6),52],
		[23.0,41,Vector3(30.0,23.35,6.55),Vector3(32.4,23.05,6.55),"Kranich: Raus aus meiner Uhr.",Vector3(30.25,23.3,6.5),46,"building"],
		[24.35,47,Vector3(35.8,25.0,11.5),Vector3(0,0.85,0),"",Vector3(36.8,20.0,16.0),52,"roof_actor"],
		[26.0,55,Vector3(34.8,13.2,24.0),Vector3(30,11.7,25.2),"",Vector3(33.9,12.9,23.0),47,"building"],
		[28.0,49,Vector3(34.2,14.4,24.6),Vector3(30.0,12.45,17.4),"",Vector3(33.8,13.4,22.0),45,"building"]],
	"c5_vault":[[0,48,Vector3(-1.8,1.7,-5.5),Vector3(0,1.2,0),"",Vector3(-1.2,1.7,-4.2),44],
		[2.15,30,Vector3(0.0,1.65,-1.6),Vector3(0,1.6,0),"Kranich: Meine Uhr wartet.",Vector3(0.0,1.66,-1.4),25]],
	"c5b":[[0,36,Vector3(-0.9,1.52,-2.05),Vector3(0,1.32,0),"",Vector3(-0.62,1.54,-1.8),32],
		[1.2,31,Vector3(0.53,1.7,-1.55),Vector3(-0.23,1.78,-0.43),"Kranich: Zahl. Wie immer."],
		[2.75,30,Vector3(0.15,0.39,-1.00),Vector3(-0.24,0.06,-0.55),"",Vector3(0.10,0.31,-0.87),27],
		[3.65,33,Vector3(-0.5,1.44,-1.65),Vector3(0,1.54,0),"Kranich: Kopf? Verdammt. Das zahlst du mir.",Vector3(-0.35,1.55,-1.52),30],
		[5.1,52,Vector3(0.9,0.75,-2.50),Vector3(0,1.24,0),"",Vector3(1.0,0.91,-2.22),47]],
	"c5c":[[0,30,Vector3(0.7,1.66,-1.05),Vector3(0,1.62,0),"Kranich: Dann eben rückwärts.",Vector3(0.55,1.64,-0.85),26]],
	"c6":[[0,40,Vector3(-2.8,1.6,1.7),Vector3(-0.4,0.9,0),"",Vector3(-2.4,1.5,1.4),38],[1.2,32,Vector3(-2.0,0.6,-1.5),Vector3(-0.3,1.0,0),"",Vector3(-1.7,0.65,-1.2),30]],
	# Bezug: Mittelpunkt der Tresortür (fixiert beim Start, die Tür rollt danach weg). Boden bei y -1.81.
	"c7":[[0,30,Vector3(-1.3,0.2,1.45),Vector3(0,0,0),"",Vector3(-1.1,0.15,1.25),27],
		[2.2,44,Vector3(-3.3,0.35,2.1),Vector3(0.4,-0.2,0),"",Vector3(-2.9,0.25,1.8),40],
		[7.2,40,Vector3(-2.5,-0.35,1.7),Vector3(1.6,-0.3,-0.2),""],
		[10.4,40,Vector3(-1.6,-0.1,0.6),Vector3(2.8,-0.45,0),"",Vector3(-0.4,-0.1,0.3),36],
		[14,40,Vector3(0.7,-0.05,0.25),Vector3(3.3,-0.55,0),"Vesper: Da ist es. Mit beiden Händen.",Vector3(1.7,-0.2,0.12),32]],
	"c8":[[0,40,Vector3(0.9,1.45,-2.0),Vector3(0,1.3,0),"",Vector3(0.8,1.45,-2.4),38],
		[1.6,34,Vector3(-0.85,1.2,-1.7),Vector3(0,1.1,0),""],
		[4.2,30,Vector3(0.45,1.35,-1.5),Vector3(0,1.15,0),"Kranich: Neunzehn Minuten …",Vector3(0.38,1.3,-1.3),27],
		[6.6,34,Vector3(-0.55,0.45,-1.5),Vector3(0,0.85,0),""],
		[8.8,50,Vector3(-0.9,1.6,-2.8),Vector3(0,0.45,0),"",Vector3(-1.0,1.7,-3.2),50],
		[11.4,45,Vector3(0.6,1.4,-1.8),Vector3(0,0.3,0),"",Vector3(0.7,4.2,-2.4),52]],
	"c9":[[0,60,Vector3(0,1.87,1.98),Vector3(0,1.19,0.35),""],
		[2.4,34,Vector3(0.3,1.6,-1.95),Vector3(-0.5,1.52,-1.27),"Vesper: Haltet euch fest. Und das Werk auch."],
		[4.2,34,Vector3(1.9,0.85,-6.8),Vector3(0,1.0,0),"",Vector3(1.6,0.9,-5.6),30],[8.4,50,Vector3(12,21,14),Vector3.ZERO,""],
		[11,62,Vector3(0,1.7,1.89),Vector3(0,1.27,0.28),""],[13.4,38,Vector3(3.61,1.81,3.82),Vector3.UP,"Vesper: Manieren, sagte ich."],
		[18.4,45,Vector3(19,26,19),Vector3.ZERO,""]],
	"c10":[[0,53,Vector3(3.1,1.8,2.7),Vector3(0,1.30,-3.60),""],
		[5.6,40,Vector3(1.38,1.59,-2.05),Vector3(0,1.40,-3.55),""],
		[9,30,Vector3(0.77,1.61,-2.50),Vector3(0,1.49,-3.61),"Vesper: Dreihundert Jahre. Und es läuft noch."],
		[12.6,28,Vector3(0.3,1.78,-2.3),Vector3(0,1.12,-3.0),""],
		[15.6,42,Vector3(1.47,1.52,-2.11),Vector3(0,1.53,-3.12),"Vesper: Der alte. Ich habe einen neuen. Trag ihn mit Würde."],
		[19.8,55,Vector3(2.30,1.62,-0.26),Vector3(0,1.3,-2.97),"Vesper: Auf die Zeit. Sie gehört jetzt wieder uns."],
		[23,57,Vector3(2.66,1.81,1.18),Vector3(0,1.3,-3.10),""]]
}
var manager: Node3D
var camera := Camera3D.new()
var _roof_fill: OmniLight3D
var top := ColorRect.new()
var bottom := ColorRect.new()
var subtitle := Label.new()
var id := ""
var base: Node3D
var start := 0.0
var scene_length := 0.0
var last_cut := -1
var _spoken := ""
var return_camera: Camera3D
var hidden_hud: CanvasItem
var hidden_interface: CanvasLayer
var controls_before := true
var input_before := Input.MOUSE_MODE_CAPTURED
var skip_button := Button.new()
var previous_ui := true
var _folder: Node3D
var _pocket_watch: Node3D
var _heads_coin: Node3D
## Pförtner am Lieferantentor (nur für die Szene c4a): Häuschen, Schranke, Figur.
var porter: Node3D
var _title_card := Control.new()
const Voice := preload("res://voice_bank.gd")
var _local_actor: Node3D
var _bar_volume := 0.0
var _bar_bus := -1
var _player: CharacterBody3D
var _rig_visible := true
var _model_visible := false


func setup(heist: Node3D) -> void:
	manager = heist
	layer = 11
	manager.add_child(camera)
	camera.near = 0.038
	for bar in [top,bottom]:
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	add_child(subtitle)
	add_child(_title_card)
	_title_card.visible = false
	_title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card.draw.connect(_draw_boss_title)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_font_size_override("font_size",19)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skip_button.text = "Überspringen"
	skip_button.position = Vector2(18,18)
	add_child(skip_button)
	skip_button.pressed.connect(_skip)
	hide()


func play(scene: String,reference: Node3D,world_start: float,skip := false) -> void:
	if not DURATIONS.has(scene) or not is_instance_valid(reference):
		return
	stop()
	var player: CharacterBody3D = manager.world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player:
		return
	id = scene
	if not is_instance_valid(_roof_fill):
		_roof_fill = OmniLight3D.new()
		camera.add_child(_roof_fill)
		_roof_fill.light_color = Color("#cddcff")
		_roof_fill.light_energy = 0.62
		_roof_fill.omni_range = 9.0
		_roof_fill.position = Vector3(0.4,0.55,-0.2)
	_roof_fill.visible = id in ["c5","c5b","c5c"]
	base = reference
	camera.environment = manager.world.bar._environment if id in ["c1","c10"] else null
	if id in ["c1","c10"]:
		manager.world.bar.rooms.tick(base.global_position,world_start)
	start = world_start
	scene_length = DURATIONS[id]
	last_cut = -1
	_spoken = ""
	return_camera = get_viewport().get_camera_3d()
	hidden_hud = player.hud
	manager.world._show_panel(null)
	controls_before = player.input_enabled
	input_before = Input.mouse_mode
	player.input_enabled = false
	# Ego-Hände ausblenden, eigene Figur sichtbar (Cinematics zeigen die Figur von außen).
	_player = player
	_rig_visible = player.gear.rig.visible
	_model_visible = player.model.visible
	player.gear.rig.visible = false
	if id.begins_with("c5") or id=="c8":
		player.model.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if skip else Input.MOUSE_MODE_CAPTURED
	hidden_hud.hide()
	hidden_interface = manager.world.get_node("Interface")
	previous_ui = hidden_interface.visible
	hidden_interface.hide()
	_bar_bus = AudioServer.get_bus_index("Musik")
	if _bar_bus>=0:
		_bar_volume = AudioServer.get_bus_volume_db(_bar_bus)
		if id in ["c1","c10"]:
			AudioServer.set_bus_volume_db(_bar_bus,_bar_volume-8.0)
	if id=="c1":
		_spawn_folder()
	_hold_vesper(true)
	if id=="c4a":
		_spawn_porter()
	if id in ["c4b","c4c","c4d","c4e","c5"]:
		_spawn_actors()
	if id=="c5b":
		_spawn_heads_coin()
	if id in ["c5","c5_vault"]:
		_spawn_pocket_watch()
	skip_button.visible = skip
	show()
	camera.make_current()
	_process(0.0)


## Überspringen schneidet auch die Stimme ab; endet die Szene regulär, spricht sie zu Ende.
func _skip() -> void:
	Voice.stop(self)
	stop()


func stop() -> void:
	if id.is_empty():
		return
	var previous_id := id
	id = ""
	_roof_fill.hide()
	hide()
	if is_instance_valid(_folder):
		_folder.queue_free()
		_folder = null
	if is_instance_valid(_pocket_watch):
		_pocket_watch.queue_free()
		_pocket_watch = null
	_hold_vesper(false)
	if is_instance_valid(_heads_coin):
		_heads_coin.queue_free()
		_heads_coin = null
	if previous_id=="c7":
		manager.building.vault.door.rotation.x = 0.0
	if previous_id=="c10" and is_instance_valid(_hat_node):
		_hat_node.transform = _hat_rest
		_hat_node.visible = true
		_hat_node = null
	if previous_id=="c5":
		var south_flap: Node3D = manager.building.tower.flaps.get(0)
		if is_instance_valid(south_flap):
			south_flap.rotation.y = 0.0
	# Nach Szenen mit Kranich: Figur wieder geradeaus auf ihren Körper setzen, sonst schaut sie im
	# Kampf zur Seite, während die Revolver (am Körper des Bosses) auf den Spieler zeigen.
	if previous_id.begins_with("c5") or previous_id=="c8":
		var boss: Node3D = manager.boss
		if is_instance_valid(boss) and is_instance_valid(boss.body):
			boss.body.rotation = Vector3.ZERO
			boss.body.position = Vector3.UP*0.84
		# Tod: direkt nach der Szene kippt er nach vorn um.
		if previous_id=="c8" and is_instance_valid(boss):
			boss.start_death_fall()
	if is_instance_valid(porter):
		porter.get_parent().queue_free()
		porter = null
	_clear_actors()
	if _bar_bus>=0:
		AudioServer.set_bus_volume_db(_bar_bus,_bar_volume)
	var player: CharacterBody3D = manager.world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if is_instance_valid(return_camera):
		return_camera.make_current()
	elif player:
		player._set_third_person(player.third_person)
	if is_instance_valid(hidden_hud):
		hidden_hud.show()
	if is_instance_valid(hidden_interface):
		hidden_interface.visible = previous_ui
	if player:
		player.input_enabled = controls_before or (manager.world._active_panel==null and not manager.controls(player))
	if is_instance_valid(_player):
		_player.gear.rig.visible = _rig_visible
		_player.model.visible = _model_visible
	Input.mouse_mode = input_before
	manager.cinematic_finished(previous_id)


func _process(_delta: float) -> void:
	if id.is_empty():
		return
	var elapsed: float = maxf(0.0,manager.world.clock.seconds()-start)
	if not is_instance_valid(base) or elapsed>=scene_length:
		stop()
		return
	var marks: Array = SHOTS.get(id,SHOTS.c5)
	var index := 0
	for i in marks.size():
		if elapsed>=marks[i][0]:
			index = i
	var mark: Array = marks[index]
	var end: float = marks[index+1][0] if index+1<marks.size() else scene_length
	var t := smoothstep(float(mark[0]),end,elapsed)
	var view: Vector3 = mark[2]
	var aim: Vector3 = mark[3]
	var moving: bool = mark.size()>5 and mark[5] is Vector3
	# Folge-Einstellungen: Koordinaten relativ zum ersten Darsteller statt zum Bezugsort.
	var frame := base
	var shot_space := str(mark[7]) if mark.size()>7 else ""
	if shot_space in ["building","roof_actor"]:
		frame = manager.building
	elif shot_space=="actor" and not _actors.is_empty() and is_instance_valid(_actors[0]):
		frame = _actors[0]
	var point := frame.to_global(view.lerp(mark[5],t) if moving else view.lerp(aim,t*0.12))
	var target := frame.to_global(aim)
	if shot_space=="roof_actor" and not _actors.is_empty():
		target = _actors[0].global_position+Vector3.UP*0.75
	var drift := Vector3(sin(elapsed*1.19),cos(elapsed*1.61),0)*0.021
	camera.global_position = _safe_camera(point+drift,target)
	if camera.global_position.distance_squared_to(target)>0.015:
		camera.look_at(target,Vector3.FORWARD if absf(camera.global_position.direction_to(target).y)>0.98 else Vector3.UP)
	camera.fov = lerpf(float(mark[1]),float(mark[6]),t) if mark.size()>6 else float(mark[1])-t*2.7
	subtitle.text = mark[4]
	# Läuft die Stimme über den Schnitt hinaus, bleibt ihr Untertitel stehen.
	if subtitle.text.is_empty() and not _spoken.is_empty() and Voice.speaking(self):
		subtitle.text = _spoken
	# Boss-Vorstellung: kein Untertitel unten, sondern eine eigene Titelkarte in der Bildmitte.
	var boss_title: bool = id in ["c5","c5_vault"] and " · " in str(mark[4])
	if boss_title:
		subtitle.text = ""
		_title_card.visible = true
		_title_card.set_meta("t",clampf((elapsed-float(mark[0]))/maxf(0.1,end-float(mark[0])),0.0,1.0))
		_title_card.set_meta("time",elapsed)
		_title_card.size = get_viewport().get_visible_rect().size
		_title_card.queue_redraw()
	elif _title_card.visible:
		_title_card.visible = false
		_title_card.remove_meta("rang")
	# Figuren schauen zur Kamera, nicht auf den Zielpunkt (der liegt oft im eigenen Kopf → Zittern).
	_animators(elapsed,camera.global_position)
	var bounds := get_viewport().get_visible_rect().size
	# Balken wie in den übrigen Cinematics (Zug, Bar): 9,8 % der Höhe, höchstens 84 px.
	var border := minf(bounds.y*0.098,84.0)*minf(smoothstep(0,0.32,elapsed),smoothstep(0,0.32,scene_length-elapsed))
	top.size = Vector2(bounds.x,border)
	bottom.size = top.size
	bottom.position = Vector2(0,bounds.y-border)
	subtitle.position = Vector2(bounds.x*0.10,bounds.y-border)
	subtitle.size = Vector2(bounds.x*0.80,border)
	if last_cut!=index:
		last_cut = index
		if ": " in str(mark[4]):
			_spoken = str(mark[4])
			Voice.say_line(self,_spoken,true)
		if id in ["c2","c4a","c4b","c4c","c9","c10"] and index%2==1:
			Sounds.play_effect(camera,&"walk",-19.0)
		if id in ["c6","c7"] and index>0:
			Sounds.play_effect(camera,&"repair",-17.0,0.83+0.07*index)
		if id=="c1" and index in [2,3,5]:
			Sounds.play_effect(camera,&"cloth",-18.0)
		if id=="c8" and index==0:
			Sounds.play_effect(camera,&"object_impact",-9.5,0.68)
		# Akzente: Boss-Vorstellung, Tresortür, Bohrer, Glockenschlag, Bezahlung.
		if id=="c5" and index==7:
			Sounds.play_effect(camera,&"heist_sting_boss",-4.0)
		if id=="c5" and index in [9,10]:
			Sounds.play_effect(camera,&"object_impact",-4.0,0.72 if index==10 else 1.16)
		if id=="c5b" and index in [1,2]:
			Sounds.play_effect(camera,&"heist_skill_hit",-7.0,1.25)
		if id=="c5b" and index==4 or id=="c5_vault" and index==1:
			Sounds.play_effect(camera,&"heist_time_stop",-8.0)
		if id=="c7" and index==1:
			Sounds.play_effect(camera,&"heist_vault_door",-3.0)
		if id=="c7" and index==4:
			Sounds.play_effect(camera,&"heist_sting_reveal",-6.0)
		if id=="c6" and index==0:
			Sounds.play_effect(camera,&"heist_drill_start",-4.0)
		if id=="c4e" and index==1:
			Sounds.play_effect(camera,&"heist_tower_bell",-2.0)
		if id in ["c2","c4a"] and index==0:
			Sounds.play_effect(camera,&"heist_van_slide",-8.0)


func _safe_camera(wanted: Vector3,target: Vector3) -> Vector3:
	var space := camera.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(target+Vector3.UP*0.012,wanted,1)
	# Die Bezugsfigur bzw. der Van selbst darf die Kamera nicht wegschieben (sonst landet sie unter dem Dach).
	var exclude: Array[RID] = []
	if is_instance_valid(base):
		if base is CollisionObject3D:
			exclude.append(base.get_rid())
		for node in base.find_children("*","CollisionObject3D",true,false):
			exclude.append(node.get_rid())
	ray.exclude = exclude
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return wanted
	return hit.position.move_toward(target,0.12)

func _spawn_folder() -> void:
	_folder = Node3D.new()
	base.add_child(_folder)
	var leather := Props.material("#624033")
	var paper := Props.material("#c8d6d7")
	var brass := Props.material("#bea365",0.5)
	Props.box(_folder,Vector3(0.42,0.045,0.28),Vector3.ZERO,leather)
	Props.box(_folder,Vector3(0.38,0.010,0.23),Vector3.UP*0.029,paper)
	Props.box(_folder,Vector3(0.082,0.012,0.058),Vector3(0,0.04,0.13),brass)
	for i in 7:
		Props.box(_folder,Vector3(0.33,0.002,0.006),Vector3(0,0.035,(i-3)*0.024),leather)
	_folder.position = Vector3(0,0.82,-3.14)


## Titelkarte für Direktor Kranich: Messing-Uhrring mit römischen Ziffern, laufender Zeiger,
## doppelte Goldlinien und Name in der Mitte. Blendet ein, hält, blendet aus.
func _draw_boss_title() -> void:
	var c := _title_card
	var t: float = c.get_meta("t",0.0)
	var clock_time: float = c.get_meta("time",0.0)
	var fade := smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.82,1.0,t))
	if fade<=0.0:
		return
	var size := c.size
	var center := size*0.5
	var gold := Color(0.86,0.70,0.36,fade)
	var deep := Color(0.05,0.035,0.03,0.78*fade)
	var grow := lerpf(0.92,1.0,smoothstep(0.0,0.25,t))
	var band := Vector2(size.x*0.62,150.0)*grow
	c.draw_rect(Rect2(center-band*0.5,band),deep)
	for offset: float in [0.0,7.0]:
		var top := center.y-band.y*0.5+offset
		var bottom := center.y+band.y*0.5-offset
		var width := band.x*(0.5-offset*0.004)
		c.draw_line(Vector2(center.x-width,top),Vector2(center.x+width,top),gold,2.0)
		c.draw_line(Vector2(center.x-width,bottom),Vector2(center.x+width,bottom),gold,2.0)
	# Rauten an den Enden.
	for side in [-1,1]:
		var tip := Vector2(center.x+side*band.x*0.5,center.y)
		c.draw_colored_polygon(PackedVector2Array([tip+Vector2(0,-14),tip+Vector2(side*14,0),tip+Vector2(0,14),tip+Vector2(-side*14,0)]),gold)
	# Uhrring links mit Ziffern und Zeiger.
	var ring := Vector2(center.x-band.x*0.36,center.y)
	var radius := 52.0*grow
	c.draw_circle(ring,radius+6,Color(0.12,0.09,0.06,fade))
	c.draw_arc(ring,radius+6,0,TAU,64,gold,3.0)
	c.draw_arc(ring,radius-4,0,TAU,64,Color(gold,0.5*fade),1.0)
	var font := ThemeDB.fallback_font
	var numerals := ["XII","III","VI","IX"]
	for k in 12:
		var a := -PI*0.5+k*TAU/12
		var outer := ring+Vector2(cos(a),sin(a))*(radius-2)
		c.draw_line(outer,ring+Vector2(cos(a),sin(a))*(radius-(10 if k%3==0 else 6)),gold,2.0 if k%3==0 else 1.0)
		if k%3==0:
			var text: String = numerals[k/3]
			var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
			c.draw_string(font,ring+Vector2(cos(a),sin(a))*(radius-22)-Vector2(w*0.5,-4),text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,gold)
	var hand := -PI*0.5+clock_time*1.4
	c.draw_line(ring,ring+Vector2(cos(hand),sin(hand))*(radius-12),gold,3.0)
	c.draw_line(ring,ring+Vector2(cos(hand*0.083),sin(hand*0.083))*(radius-26),gold,4.0)
	c.draw_circle(ring,4,gold)
	# Name und Titel.
	var left := ring.x+radius+30
	c.draw_string(font,Vector2(left,center.y-30),"DIREKTOR",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color(0.85,0.8,0.72,fade))
	c.draw_string(font,Vector2(left,center.y+14),"AUREL KRANICH",HORIZONTAL_ALIGNMENT_LEFT,-1,46,gold)
	c.draw_string(font,Vector2(left,center.y+46),"Hüter der gezählten Stunden",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color(0.9,0.85,0.78,fade))
	var shine := fposmod(clock_time*0.35,1.0)
	var sx := lerpf(left,left+420,shine)
	c.draw_line(Vector2(sx,center.y-20),Vector2(sx+30,center.y+20),Color(1,0.95,0.8,0.35*fade),6.0)


func _spawn_porter() -> void:
	var stage := Node3D.new()
	base.get_parent().add_child(stage)
	stage.global_transform = base.global_transform
	var booth := Props.material("#cfc6b2")
	var roof := Props.material("#5a2a22")
	var glass := Props.material("#9fb7bd",0.2,0.1)
	# Pförtnerhäuschen links neben dem Fahrerfenster, Schranke vor dem Van.
	Props.box(stage,Vector3(1.9,2.4,2.2),Vector3(-3.6,1.2,-0.9),booth)
	Props.box(stage,Vector3(2.1,0.18,2.4),Vector3(-3.6,2.5,-0.9),roof)
	Props.box(stage,Vector3(0.05,0.9,1.6),Vector3(-2.63,1.55,-0.9),glass)
	Props.box(stage,Vector3(0.4,0.06,0.5),Vector3(-2.5,1.05,-0.9),Props.material("#7a5a3a"))
	Props.box(stage,Vector3(0.25,1.0,0.25),Vector3(-1.6,0.5,-4.0),Props.material("#3a3a3a"))
	var arm := Props.box(stage,Vector3(4.2,0.1,0.1),Vector3(0.5,1.0,-4.0),Props.material("#d8432f"))
	arm.name = "Schranke"
	for i in 4:
		Props.box(stage,Vector3(0.42,0.11,0.12),Vector3(-1.2+i*0.9,1.0,-4.0),Props.material("#f2efe6"))
	porter = preload("res://crew_model.gd").new()
	stage.add_child(porter)
	porter.build(Color("#5d5851"),true,"office_porter",{"skin":2,"hair":4,"eyes":1,"face":0,"build":2,"style":1,
		"detail_seed":4411,"face_detail":{"beard":3,"cheer":false}})
	porter.position = Vector3(-2.35,0.84,-0.9)
	porter.rotation.y = -PI*0.5


func _pose_porter(elapsed: float) -> void:
	if not is_instance_valid(porter):
		return
	var delta := get_process_delta_time()
	porter.expression = &"angry" if elapsed<6.0 else &"neutral"
	porter.animate(delta,Vector2.ZERO,true,0.05,0.0,0.0)
	# Klemmbrett hoch, prüfender Blick; nach Vespers Antwort winkt er durch.
	var clip := porter.to_global(Vector3(0.05,0.30,-0.35))
	var lift := Pose.sample([[0,0.0],[2.5,0.9],[9,0.9],[11.5,0.0],[20,0.0]],elapsed)
	Pose.hands(porter,clip+porter.global_basis.x*0.08,clip-porter.global_basis.x*0.08,lift)
	var wave := Pose.sample([[0,0.0],[11.6,0.0],[12.4,1.0],[15,1.0],[16,0.0]],elapsed)
	if wave>0.0:
		var hand := porter.to_global(Vector3(-0.35,0.55+sin(elapsed*7.0)*0.08,-0.25))
		porter._reach_hand(1,porter._torso.to_local(hand),wave)
	var barrier: Node3D = porter.get_parent().get_node_or_null("Schranke")
	if barrier:
		var open := Pose.sample([[0,0.0],[12.5,0.0],[14.5,1.0],[20,1.0]],elapsed)
		barrier.rotation.z = open*1.35
		barrier.position = Vector3(-1.6+2.1*cos(open*1.35),1.0+2.1*sin(open*1.35),-4.0)


## Abschluss (c10): Vesper nimmt den Zylinder ab, reicht ihn über die Theke, der Spieler nimmt ihn,
## dann holt Vesper unter der Theke einen neuen hervor und setzt ihn auf.
var _hat_rest := Transform3D.IDENTITY
var _hat_node: Node3D


func _hat_handover(model: Node3D,elapsed: float) -> void:
	var hat := model._head.get_node_or_null("Zylinder") as Node3D
	if not hat:
		return
	if _hat_node!=hat:
		_hat_node = hat
		_hat_rest = hat.transform
	# Richtung zum Gast: vom Barkeeper zum Bezugspunkt der Szene (vor der Theke).
	var forward: Vector3 = (base.global_position-model.global_position)*Vector3(1,0,1)
	forward = forward.normalized() if forward.length_squared()>0.01 else -model.global_basis.z.normalized()
	var chest: Vector3 = model._torso.global_position+Vector3.UP*0.28
	var head_hat: Transform3D = model._head.global_transform*_hat_rest
	var right: Vector3 = forward.cross(Vector3.UP).normalized()
	var offer: Vector3 = chest+forward*0.45+right*0.22+Vector3.UP*0.12
	var player_side: Vector3 = chest+forward*1.45+Vector3.UP*0.1
	var under: Vector3 = chest+forward*0.25-Vector3.UP*0.62
	# Wo die rechte Hand hin soll und wo der Hut gerade ist (Weltkoordinaten).
	var reach := 0.0
	var hand: Vector3 = head_hat.origin
	var hat_at: Transform3D = head_hat
	var visible := true
	if elapsed<12.6:
		hat.transform = _hat_rest
		hat.visible = true
		return
	elif elapsed<13.3:
		reach = smoothstep(12.6,13.3,elapsed)
		hand = head_hat.origin+Vector3.UP*0.05
	elif elapsed<14.3:
		reach = 1.0
		var t := smoothstep(13.3,14.3,elapsed)
		hand = (head_hat.origin+Vector3.UP*0.05).lerp(offer,t)
		hat_at = Transform3D(head_hat.basis.orthonormalized().slerp(Basis.looking_at(forward,Vector3.UP)*Basis(Vector3.RIGHT,0.35),t),hand-Vector3.UP*0.04)
	elif elapsed<17.0:
		reach = 1.0
		hand = offer+Vector3.UP*sin(elapsed*2.0)*0.01
		hat_at = Transform3D(Basis.looking_at(forward,Vector3.UP)*Basis(Vector3.RIGHT,0.35),hand-Vector3.UP*0.04)
	elif elapsed<17.6:
		# Der Spieler nimmt ihn: der Hut wandert über die Theke, die Hand bleibt noch kurz offen.
		var t := smoothstep(17.0,17.5,elapsed)
		reach = 1.0-smoothstep(17.2,17.6,elapsed)*0.4
		hand = offer
		hat_at = Transform3D(Basis.looking_at(forward,Vector3.UP)*Basis(Vector3.RIGHT,0.35),offer.lerp(player_side,t)-Vector3.UP*0.04)
		visible = t<0.98
	elif elapsed<18.6:
		# Unter die Theke greifen, der neue Zylinder taucht in der Hand auf.
		reach = 1.0
		hand = offer.lerp(under,smoothstep(17.6,18.2,elapsed))
		visible = elapsed>18.2
		hat_at = Transform3D(Basis.looking_at(forward,Vector3.UP),hand-Vector3.UP*0.04)
	elif elapsed<19.6:
		reach = 1.0
		var t := smoothstep(18.6,19.5,elapsed)
		hand = under.lerp(head_hat.origin+Vector3.UP*0.05,t)
		hat_at = Transform3D(Basis.looking_at(forward,Vector3.UP).slerp(head_hat.basis.orthonormalized(),t),hand-Vector3.UP*0.04*(1.0-t)-Vector3.UP*0.05*t)
	else:
		reach = 1.0-smoothstep(19.6,20.3,elapsed)
		hand = head_hat.origin+Vector3.UP*0.05
	if reach>0.0:
		model._reach_hand(1,model._torso.to_local(hand),reach)
		# Der Hut sitzt in der tatsächlichen Hand (der Arm erreicht nicht jedes Ziel ganz).
		if elapsed>=13.3 and elapsed<19.6 and not (elapsed>=17.0 and elapsed<17.6):
			var grip: Vector3 = model._forearms[1].to_global(Vector3(0,-0.25,0))
			var lift := 1.0 if elapsed<18.6 else 1.0-smoothstep(18.6,19.5,elapsed)
			hat_at.origin = hat_at.origin.lerp(grip+Vector3.UP*0.05,lift)
	if elapsed>=19.6:
		hat.transform = _hat_rest
		hat.visible = true
	else:
		hat.global_transform = Transform3D(hat_at.basis.orthonormalized() * Basis.from_scale(head_hat.basis.get_scale()),hat_at.origin)
		hat.visible = visible


## Vesper steht während Bar-Cinematics fest an seinem Platz hinter der Theke.
func _hold_vesper(hold: bool) -> void:
	var bar: Node = manager.world.get("bar")
	if not bar or not bar.get("cast"):
		return
	var vesper: Node3D = bar.cast.members.get("vesper")
	if is_instance_valid(vesper) and "scripted" in vesper:
		vesper.scripted = hold and id in ["c1","c10"]
		if vesper.scripted:
			vesper.tick(0.0,[],0.0)


func _spawn_pocket_watch() -> void:
	_pocket_watch = Node3D.new()
	base.add_child(_pocket_watch)
	var brass := Props.material("#c9a85a",0.45)
	var dial := Props.material("#f3eee0")
	var case := Props.cylinder(_pocket_watch,0.034,0.012,Vector3.ZERO,brass)
	case.rotation.x = PI*0.5
	var face := Props.cylinder(_pocket_watch,0.029,0.004,Vector3(0,0,-0.007),dial)
	face.rotation.x = PI*0.5
	Props.box(_pocket_watch,Vector3(0.002,0.022,0.002),Vector3(0,0.008,-0.01),Props.material("#1d1a17"))
	Props.box(_pocket_watch,Vector3(0.008,0.010,0.008),Vector3(0,0.040,0),brass)
	_pocket_watch.hide()


## Wer gerade spricht, bewegt die Lippen im Takt der Stimme.
func _lip_sync() -> void:
	if not Voice.speaking(self) or _spoken.is_empty():
		return
	var line := _spoken
	var model: Node3D = null
	if line.begins_with("Vesper:"):
		if id in ["c1","c10"]:
			var vesper: Node3D = manager.world.bar.cast.members.get("vesper") if manager.world.bar.cast else null
			model = vesper.body if is_instance_valid(vesper) else null
		elif is_instance_valid(manager.van):
			model = manager.van.driver
	elif line.begins_with("Kranich:") and is_instance_valid(manager.boss):
		model = manager.boss.body
	elif line.begins_with("Pförtner:"):
		model = manager.porter_model()
	if is_instance_valid(model) and is_instance_valid(model.get("face")):
		model.face.talk = Voice.level(self)


# --- Darsteller für die Einstiegs-Szenen -----------------------------------------------------
# Jeder Spieler bekommt für die Szene eine Figur mit seinem Aussehen; die echten Figuren werden
# solange ausgeblendet. So lassen sich Klettern, Rutschen, Kriechen und Rennen sauber spielen.
var _actors: Array[Node3D] = []
var _hidden_models: Array[Node3D] = []
var _scene_props: Node3D


func _spawn_actors() -> void:
	_clear_actors()
	_scene_props = Node3D.new()
	manager.add_child(_scene_props)
	for peer in manager.crew:
		if id=="c4c" and peer!=multiplayer.get_unique_id():
			continue
		var member: Node3D = manager._player(peer)
		if not member:
			continue
		var actor: Node3D = preload("res://crew_model.gd").new()
		_scene_props.add_child(actor)
		actor.build(member.jacket_color,false,"",member.appearance)
		actor.set_meta("peer",peer)
		_actors.append(actor)
		if member.model.visible:
			_hidden_models.append(member.model)
	if _actors.is_empty():
		var actor: Node3D = preload("res://crew_model.gd").new()
		_scene_props.add_child(actor)
		actor.build(Color("#ce833c"),false,"",{"detail_seed":7})
		_actors.append(actor)
	if id=="c4b":
		_hatch()


func _clear_actors() -> void:
	for model in _hidden_models:
		if is_instance_valid(model):
			model.visible = true
	_hidden_models.clear()
	_actors.clear()
	_trolleys.clear()
	if is_instance_valid(manager) and is_instance_valid(manager.building):
		var flap: Node3D = manager.building.tower.flaps.get(2)
		if is_instance_valid(flap):
			flap.rotation.y = 0.0
	if is_instance_valid(_scene_props):
		_scene_props.queue_free()
	_scene_props = null


func _hatch() -> void:
	var iron := Props.material("#2f3231")
	var hatch := Props.pivot(_scene_props,Vector3.ZERO)
	hatch.global_transform = base.global_transform
	Props.box(hatch,Vector3(1.3,0.06,1.3),Vector3(0,0.02,0),Props.material("#141515"))
	var lid := Props.pivot(hatch,Vector3(0.65,0.05,0))
	lid.name = "Deckel"
	for i in 6:
		Props.box(lid,Vector3(1.25,0.05,0.07),Vector3(-0.62,0,-0.55+i*0.22),iron)
	Props.box(lid,Vector3(0.07,0.05,1.25),Vector3(-1.2,0,0),iron)
	Props.box(lid,Vector3(0.07,0.05,1.25),Vector3(-0.05,0,0),iron)


func _act(elapsed: float) -> void:
	if _actors.is_empty():
		return
	for model in _hidden_models:
		if is_instance_valid(model):
			model.visible = false
	var delta := get_process_delta_time()
	for i in _actors.size():
		var actor: Node3D = _actors[i]
		if not is_instance_valid(actor):
			continue
		var t := elapsed-i*0.9
		match id:
			"c4b": _act_canal(actor,t,i,delta)
			"c4c": _act_ladder(actor,t,i,delta)
			"c4d": _act_zipline(actor,t,i,delta)
			"c4e": _act_blast(actor,t,i,delta)
			"c5": _act_roof_fall(actor,elapsed,i,delta)


func _act_roof_fall(actor: Node3D,elapsed: float,index: int,delta: float) -> void:
	var building: Node3D = manager.building
	# Nur auf festem Boden: zwischen Räderwerk (z 5.6) und Treppenauge (ab z 6.98).
	var wait := Vector3(30.35+float(index)*0.5,L.CHAMBER,6.35+float(index%2)*0.3)
	var lip := Vector3(32.0+float(index)*0.45,L.CHAMBER,6.9)
	var fall_start := 23.95+float(index)*0.10
	var approach := smoothstep(21.3,23.2,elapsed)
	var flight := clampf((elapsed-fall_start)/1.82,0.0,1.0)
	var feet := wait.lerp(lip,approach)
	var landing := L.roof_landing(index)
	# Rücken voraus durchs Fenster, flach auf dem Rücken landen, kurz liegen, dann aufstehen.
	var lying := 0.0
	if flight>0.0:
		feet = lip.lerp(landing,flight)
		feet.y = lerpf(lip.y,landing.y,flight*flight)+sin(flight*PI)*1.8
		lying = smoothstep(0.0,0.75,flight)
	var landed := fall_start+1.82
	if elapsed>landed:
		lying = 1.0-smoothstep(landed+1.1,landed+2.3,elapsed)
	var bounce := sin(clampf((elapsed-landed)/0.35,0.0,1.0)*PI)*0.12 if elapsed>landed else 0.0
	actor.global_position = building.to_global(feet+Vector3.UP*(lerpf(0.84,0.17,lying)+bounce))
	# Blick zur Uhr (Süden): so kippt die Figur beim Wurf nach Norden auf den Rücken.
	actor.rotation.y = lerpf(-PI*0.5,0.0,smoothstep(21.3,22.6,elapsed))
	var moving := approach>0.02 and approach<0.98
	actor.expression = &"fear" if flight>0.0 and elapsed<landed+1.0 else &"angry"
	actor.animate(delta,Vector2(0,-0.6) if moving else Vector2.ZERO,flight<=0.0 or elapsed>landed,0.0,0.0,0.0)
	actor.rotation.x = PI*0.5*lying
	actor.rotation.z = 0.0
	if lying>0.0:
		# Arme und Beine leicht vom Körper, wie beim Aufprall.
		for i in 2:
			actor._arms[i].rotation.z += (1.0 if i==1 else -1.0)*0.6*lying
			actor._thighs[i].rotation.x -= 0.35*lying*(1.0 if i==0 else 0.6)


func _spawn_heads_coin() -> void:
	_heads_coin = Props.pivot(manager,Vector3.ZERO)
	var gold := Props.material("#e6bc53",0.58,0.18)
	Props.cylinder(_heads_coin,0.115,0.035,Vector3.ZERO,gold)
	var face := Props.material("#8c581f")
	Props.ellipsoid(_heads_coin,Vector3(0.042,0.006,0.054),Vector3(0,0.021,-0.013),face)
	Props.box(_heads_coin,Vector3(0.030,0.008,0.044),Vector3(0,0.021,0.035),face)
	Props.box(_heads_coin,Vector3(0.085,0.008,0.024),Vector3(-0.005,0.021,0.062),face)
	Props.box(_heads_coin,Vector3(0.021,0.012,0.016),Vector3(0.042,0.023,-0.008),face)
	Props.box(_heads_coin,Vector3(0.012,0.008,0.008),Vector3(0.025,0.028,-0.021),gold)


## Kanal: aus dem Bodenschacht hochstemmen, umschauen, geduckt in die Halle.
func _act_canal(actor: Node3D,t: float,i: int,delta: float) -> void:
	var lid: Node3D = _scene_props.get_child(_actors.size()).get_node_or_null("Deckel") if _scene_props.get_child_count()>_actors.size() else null
	if lid and i==0:
		lid.rotation.z = Pose.sample([[0,0.0],[1.0,0.0],[2.0,1.9],[12,1.9]],t)
	var rise := Pose.sample([[0,-1.7],[1.0,-1.7],[2.6,-0.55],[3.6,0.0],[20,0.0]],t)
	var forward := Pose.sample([[0,0.0],[4.4,0.0],[8.5,3.4+i*0.5],[20,3.4+i*0.5]],t)
	var side := (i-(_actors.size()-1)*0.5)*0.9*smoothstep(4.0,6.0,t)
	actor.global_transform = base.global_transform*Transform3D(Basis.IDENTITY,Vector3(side,rise+0.84,-forward))
	var walking := t>4.4 and t<8.5
	actor.expression = &"fear" if t<4.0 else (&"angry" if walking else &"neutral")
	var look := sin(t*1.4)*0.7 if t>3.6 and t<4.6 else 0.0
	actor.animate(delta,Vector2(0,-1.0) if walking else Vector2.ZERO,true,0.15,look,0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(-1,0),&"",Vector2(0.85 if t<9.0 else 0.3,0))
	if t<3.4:
		# Hände stützen sich auf den Schachtrand.
		var edge := base.to_global(Vector3(0,0.05,0))
		Pose.hands(actor,edge+base.global_basis.x*0.45,edge-base.global_basis.x*0.45,smoothstep(1.2,2.4,t)*(1.0-smoothstep(3.0,3.4,t)))


## Leiter: Sprosse für Sprosse hoch, über die Fensterbank, drinnen geduckt landen.
func _act_ladder(actor: Node3D,t: float,i: int,delta: float) -> void:
	var path: PackedVector3Array = manager.entries.traversal_points("c")
	if path.size()<4:
		return
	var climb := clampf((t-0.6)/5.2,0.0,1.0)
	var over := clampf((t-5.8)/1.6,0.0,1.0)
	var feet: Vector3
	if over<=0.0:
		feet = path[0].lerp(path[2],climb)-Vector3.UP*0.93
	else:
		feet = path[2].lerp(path[3],over)-Vector3.UP*0.93+Vector3.UP*sin(over*PI)*0.35
	var facing := Basis(Vector3.UP,-PI*0.5)
	actor.global_transform = Transform3D(facing,feet+Vector3.UP*0.84+facing*Vector3(0,0,0.32*(1.0-over)))
	actor.expression = &"angry" if climb<1.0 else &"neutral"
	actor.animate(delta,Vector2.ZERO,true,-0.35 if climb<1.0 else 0.1,0.0,0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(-1,0),&"",Vector2(0.6*over,0))
	if climb>0.0 and over<1.0:
		# Wechselschritt: Hände greifen die nächste Sprosse, Knie heben sich gegengleich.
		var cycle := climb*9.0*PI
		var hand_y := 1.35+0.18*sin(cycle)
		var ahead := actor.global_basis*Vector3(0,0,-0.36)
		Pose.hands(actor,feet+Vector3.UP*hand_y+ahead+actor.global_basis.x*0.2,feet+Vector3.UP*(2.7-hand_y)+ahead-actor.global_basis.x*0.2,0.95*(1.0-over))
		for k in actor._thighs.size():
			var phase := sin(cycle+k*PI)
			actor._thighs[k].rotation.x = -0.9*maxf(0.0,phase)-0.2
			actor._shins[k].rotation.x = 1.3*maxf(0.0,phase)+0.2


## Seilrutsche: Rolle einhängen, an der Griffstange hängen, Beine pendeln. Vorn klappt das
## Zifferblatt auf, die Figur gleitet durch die Öffnung und landet auf dem Umgang der Uhrenkammer.
var _trolleys: Array[Node3D] = []


func _trolley(i: int) -> Node3D:
	while _trolleys.size()<=i:
		var rig := Props.pivot(_scene_props,Vector3.ZERO)
		var steel := Props.material("#2c2f31")
		Props.box(rig,Vector3(0.12,0.16,0.26),Vector3(0,0.02,0),Props.material("#b5462f"))
		for side in [-0.2,0.2]:
			Props.box(rig,Vector3(0.025,0.30,0.025),Vector3(side,-0.12,0),steel).rotation.z = -side*0.9
		Props.box(rig,Vector3(0.62,0.04,0.04),Vector3(0,-0.26,0),steel)
		_trolleys.append(rig)
	return _trolleys[i]


func _cable_point(travel: float) -> Vector3:
	var from: Vector3 = manager.entries._hill()+Vector3.UP*1.24
	var to: Vector3 = manager.building.to_global(L.SLIDE_CABLE)
	return from.lerp(to,travel)-Vector3.UP*sin(travel*PI)*4.3


func _act_zipline(actor: Node3D,t: float,i: int,delta: float) -> void:
	var from: Vector3 = _cable_point(0.0)
	var cable_end: Vector3 = _cable_point(1.0)
	var land: Vector3 = manager.building.to_global(L.SLIDE_LAND)
	var travel := smoothstep(3.0,11.6,t)
	var hanging := travel>0.0 and travel<1.0
	var heading := Vector3(cable_end.x-from.x,0,cable_end.z-from.z).normalized()
	var basis := Basis(Vector3.UP,atan2(-heading.x,-heading.z))
	var rig := _trolley(i)
	var cable := _cable_point(travel)
	var swing := sin(t*3.1)*0.25*(1.0 if hanging else 0.0)
	var drop := smoothstep(11.6,12.3,t)
	var feet: Vector3
	if travel<=0.0:
		feet = from-Vector3.UP*1.24+basis*Vector3(0.6*i,0,0.8)
	elif travel<1.0 or drop<=0.0:
		feet = cable
	else:
		# Loslassen: von der Griffhöhe hinab auf den Umgang.
		var hang := cable_end
		feet = hang.lerp(land+basis*Vector3(0.7*i,0,-0.5*i),drop)
	actor.global_transform = Transform3D(basis*Basis(Vector3.RIGHT,swing*0.4),feet+Vector3.UP*0.84)
	actor.expression = &"fear" if hanging else (&"smile" if drop>=1.0 else &"angry")
	var land_crouch := (1.0-smoothstep(12.3,13.6,t))*float(drop>0.0)
	actor.animate(delta,Vector2.ZERO,not hanging,0.25 if hanging else 0.0,0.0,0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(-1,0),&"",Vector2(land_crouch,0))
	# Rolle mit Griffstange: am Hang eingehängt, dann am Seil entlang, nach dem Loslassen bleibt sie am Ende.
	rig.visible = t>1.5
	rig.global_transform = Transform3D(basis,cable if travel>0.0 else from)
	var bar: Vector3 = rig.to_global(Vector3(0,-0.26,0))
	if hanging or (t>2.0 and travel<=0.0) or (travel>=1.0 and drop<=0.0):
		# Körper so tief hängen, dass die gestreckten Arme die Stange genau greifen.
		var shoulder: Vector3 = actor._torso.to_global(actor._arms[1].position)
		var reach: float = absf(actor._forearms[1].position.y)+0.226
		if travel>0.0:
			actor.global_position.y += (bar.y-reach*0.97)-shoulder.y
			actor.global_position += Vector3(bar.x-shoulder.x,0,bar.z-shoulder.z)*0.9
		Pose.hands(actor,bar+basis.x*0.16,bar-basis.x*0.16,1.0)
		if hanging:
			for k in actor._thighs.size():
				actor._thighs[k].rotation.x = -0.35+sin(t*3.1+k)*0.25
				actor._shins[k].rotation.x = 0.4+sin(t*3.1+k+0.6)*0.2
	# Zifferblatt im Norden klappt vor der Ankunft auf und danach wieder zu.
	if i==0:
		var flap: Node3D = manager.building.tower.flaps.get(2)
		if is_instance_valid(flap):
			flap.rotation.y = 1.35*smoothstep(8.6,10.4,t)*(1.0-smoothstep(13.4,15.0,t))


## Haupttor: hinter der Mauer in Deckung, Ohren zu, Knall – dann durch den Rauch hinein.
## Weg E: Die Crew duckt sich vor dem Tor in Deckung (Hände an den Ohren), nach dem Knall stürmt
## sie durch das gesprengte Tor über den Hof Richtung Hauptportal – auf freiem Weg, ohne Möbel.
func _act_blast(actor: Node3D,t: float,i: int,delta: float) -> void:
	var run := clampf((t-3.9)/6.2,0.0,1.0)
	var side := (i-(_actors.size()-1)*0.5)*1.15
	var lane := side*(1.0-0.35*run)
	var depth := 8.6-33.0*run
	# Am Pförtnerhaus (rechts vom Weg, etwa 10 m hinter dem Tor) links vorbei.
	var swerve := -2.9*exp(-pow((depth+9.6)/4.6,2.0))
	actor.global_transform = base.global_transform*Transform3D(Basis.IDENTITY,Vector3(lane+swerve+1.4*(1.0-smoothstep(3.9,5.0,t)),0.84,depth))
	var covering := t<3.9
	actor.expression = &"fear" if covering else &"angry"
	var speed := 5.3 if run>0.0 and run<1.0 else 0.0
	actor.animate(delta,Vector2(0,-1.0)*speed,true,0.1,0.0,0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(-1,0),&"",Vector2(0.9 if covering else 0.0,0))
	if covering:
		var head: Vector3 = actor._head.global_position
		Pose.hands(actor,head+actor.global_basis.x*0.13,head-actor.global_basis.x*0.13,smoothstep(0.5,1.2,t))


var _cue_time := -1.0


## Geräusche, die an Animationen hängen (Sprossen, Deckel, Schranke, Rolle, Knall, Titelkarte).
func _cues(elapsed: float) -> void:
	if elapsed<_cue_time:
		_cue_time = -1.0
	var before := _cue_time
	_cue_time = elapsed
	var cue := func(at: float,sound: StringName,volume := -8.0,pitch := 1.0) -> void:
		if before<at and elapsed>=at:
			Sounds.play_effect(camera,sound,volume,pitch)
	match id:
		"c4a":
			cue.call(12.5,&"heist_barrier",-6.0)
		"c4b":
			cue.call(1.0,&"heist_hatch_open",-5.0)
			cue.call(2.1,&"heist_hatch_slam",-7.0,1.1)
			cue.call(2.6,&"heist_crawl",-9.0)
			cue.call(4.0,&"heist_crawl",-11.0,0.9)
		"c4c":
			for step in 12:
				cue.call(0.7+step*0.42,&"heist_ladder",-11.0,0.9+0.03*(step%4))
			cue.call(6.2,&"heist_crawl",-9.0)
		"c4d":
			cue.call(2.2,&"heist_ratchet",-6.0)
			for roll in 5:
				cue.call(3.0+roll*1.85,&"heist_trolley",-6.0-roll*0.6,1.0+roll*0.05)
			cue.call(8.7,&"heist_hatch_open",-4.0,0.8)
			cue.call(12.3,&"heist_hatch_slam",-8.0,0.8)
			cue.call(13.5,&"heist_barrier",-9.0,1.3)
		"c4e":
			cue.call(3.4,&"heist_debris",-4.0)
			cue.call(3.9,&"heist_debris",-7.0,0.8)
		"c5","c5_vault":
			if _title_card.visible and not _title_card.has_meta("rang"):
				_title_card.set_meta("rang",true)
				Sounds.play_effect(camera,&"heist_title",-3.0)


func _animators(elapsed: float,watch: Vector3) -> void:
	_lip_sync()
	_act(elapsed)
	_cues(elapsed)
	if id=="c4a":
		_pose_porter(elapsed)
	if id in ["c1","c10"]:
		var cast: Node3D = manager.world.bar.cast
		if not is_instance_valid(cast):
			return
		var vesper: Node3D = cast.members.get("vesper")
		if not is_instance_valid(vesper):
			return
		var model: Node3D = vesper.body
		if is_instance_valid(_folder):
			var rise := Pose.sample([[0,0.82],[6.4,0.82],[9,1.16],[18,1.16]],elapsed)
			var transfer := Pose.sample([[0,-3.14],[9.1,-3.01],[17.7,-3.01],[20.0,-2.62]],elapsed)
			_folder.position = Vector3(0,rise,transfer)
			var reach := Pose.sample([[0,0],[6.4,0],[8.7,0.81],[11,0.19],[18.6,0.87],[20.5,0]],elapsed)
			var at := _folder.global_position
			Pose.hands(model,at+Vector3.RIGHT*0.137,at-Vector3.RIGHT*0.12,reach)
		Pose.expression(model,watch,0.8,Pose.sample([[0,-0.14],[3,-0.14],[4.2,0],[9,0.12],[13,0]],elapsed),0.0)
		if id=="c10":
			_hat_handover(model,elapsed)
	elif id in ["c2","c3","c3_confirm","c4a","c9"]:
		if is_instance_valid(manager.van):
			Pose.expression(manager.van.driver,watch,0.73,0.11*sin(elapsed*0.9),0.0)
	elif id.begins_with("c5") or id=="c8":
		_boss_acting(elapsed)
	elif id=="c7":
		_vault_reveal(elapsed)


# Kranich spielt die Szene: Taschenuhr, Blick hoch, Ansprache, Kampfhaltung bzw. Zusammenbruch.
## Tresor: Riegel ziehen zurück, die Rundtür rollt zur Seite (dreht sich dabei wie ein Rad),
## das Gitter fährt hoch und das Goldene Werk steht im Licht. Ohne das bleibt die Tür in der Szene zu.
func _vault_reveal(elapsed: float) -> void:
	var vault: Node3D = manager.building.vault
	var roll := smoothstep(3.0,7.6,elapsed)
	var shake := sin(elapsed*38.0)*0.012*(smoothstep(2.2,3.0,elapsed)-smoothstep(3.0,3.4,elapsed))
	vault.door.position.z = lerpf(10.0,13.88,roll)+shake
	vault.door.rotation.x = -(vault.door.position.z-10.0)/1.82
	vault.gate.position.y = 3.2*smoothstep(5.5,8.5,elapsed)
	# Der Maulwurf rollt zur Seite, damit die Kamera freie Sicht auf Tür und Werk hat.
	if is_instance_valid(manager.drill):
		manager.drill.position.z = lerpf(10.0,manager.DRILL_PARKED_Z,smoothstep(0.0,1.4,elapsed))
	if is_instance_valid(manager.work):
		manager.work.visible = true


## Wo Kranich in der Turmszene zutritt (Gebäudekoordinaten): vor dem Räderwerk, direkt südlich
## der Crew am Rand des Treppenauges, Blick nach Norden zum Fenster.
const KICK_SPOT := Vector3(32.0,L.CHAMBER,6.1)


func _boss_acting(elapsed: float) -> void:
	var boss: Node3D = manager.boss
	if not is_instance_valid(boss):
		return
	if not is_instance_valid(boss.body):
		# Während der Szene läuft advance() nicht – die Detailfigur hier selbst anfordern.
		boss._detail_tick = 0.0
		boss._select_detail(0.0)
		if not is_instance_valid(boss.body):
			return
	var model: Node3D = boss.body
	var delta := get_process_delta_time()
	# pose() läuft nicht – Hüfthöhe wie im Stand selbst setzen.
	model.position = Vector3.UP*0.84
	model.rotation = Vector3.ZERO
	if "nameplate" in boss and is_instance_valid(boss.nameplate):
		boss.nameplate.visible = false
	var eye := boss.to_global(Vector3(0,1.55,-4.0))
	if id=="c8":
		# Getroffen, taumelnd, aber auf den Füßen: Knie nur leicht gebeugt, die Hüfte sinkt genau so weit,
		# dass die Füße auf dem Dach bleiben. Umfallen (nach vorn) kommt direkt nach der Szene.
		var weak := Pose.sample([[0,0],[1.6,0.35],[4.2,0.55],[6.6,0.7],[8.8,0.85],[14,1.0]],elapsed)
		model.expression = &"pain" if elapsed<9.6 else &"dead"
		model.animate(delta,Vector2.ZERO,true,-0.2-weak*0.35,0.0,0.0)
		var bend := 0.32*weak
		for leg in model._thighs:
			leg.rotation.x += bend
		for shin in model._shins:
			shin.rotation.x -= bend*2.0
		model._hips.position.y -= 0.7*(1.0-cos(bend))
		model._torso.rotation.x -= weak*0.38
		model.rotation.z = sin(elapsed*2.1)*0.05*weak
		model.rotation.x = -sin(elapsed*1.3)*0.03*weak
		# Die Hand sucht die Uhr auf dem Rücken, dann sinkt sie.
		Pose.hands(model,boss.to_global(Vector3(0.18,1.12,-0.18)),boss.to_global(Vector3(-0.3,0.7,-0.25)),1.0-weak*0.7)
		boss.follow_back_clock()
		return
	if id=="c5b":
		var hit := 1.0-smoothstep(0.0,1.15,elapsed)
		model.expression = &"pain" if hit>0.15 else &"angry"
		model.animate(delta,Vector2.ZERO,true,-0.38*hit,0.1,0.0)
		model._torso.rotation.x += 0.42*hit
		var toss := clampf((elapsed-1.42)/1.38,0.0,1.0)
		var hand := Vector3(-0.24,1.35+0.22*smoothstep(0.6,1.43,elapsed),-0.43)
		Pose.hands(model,boss.to_global(Vector3(0.20,1.11,-0.18)),boss.to_global(hand),1.0)
		if is_instance_valid(_heads_coin):
			_heads_coin.global_position = boss.to_global(hand.lerp(Vector3(-0.24,0.045,-0.55),toss)+Vector3.UP*sin(toss*PI)*0.99)
			_heads_coin.global_basis = boss.global_basis.orthonormalized()*Basis(Vector3.RIGHT,toss*TAU*4.0)
		boss.update_revolvers(elapsed>=5.1)
		boss.follow_back_clock()
		return
	if id=="c5" and elapsed>=22.2:
		# Kranich geht zur Crew am Rand des Treppenauges, dreht sich zum Nordfenster und tritt
		# geradeaus nach vorn – die Crew fliegt in dieselbe Richtung durchs Fenster aufs Dach.
		var flap: Node3D = manager.building.tower.flaps.get(0)
		if is_instance_valid(flap):
			flap.rotation.y = -1.65*smoothstep(23.6,24.22,elapsed)
		var building: Node3D = manager.building
		var walk := smoothstep(22.2,23.3,elapsed)
		var turn := smoothstep(23.05,23.5,elapsed)
		var kick := sin(clampf((elapsed-23.55)/0.82,0.0,1.0)*PI)
		var spot := building.to_global(KICK_SPOT).lerp(boss.global_position,1.0-walk)
		var north := building.global_basis.z.normalized()
		model.expression = &"angry"
		var walking := walk>0.02 and walk<0.98
		model.animate(delta,Vector2(0,-1.0) if walking else Vector2.ZERO,true,0.0,0.0,0.0)
		model.rotation.y = lerp_angle(0.0,PI-boss.rotation.y,turn)
		model.global_position = spot+north*(0.5*kick)+Vector3(0,0.84+kick*0.08,0)
		model._thighs[0].rotation.x += kick*1.72
		model._shins[0].rotation.x -= kick*0.46
		if elapsed>=27.5:
			model.global_position = building.to_global(L.ROOF_BOSS+Vector3.UP*(0.84+2.2*(1.0-smoothstep(27.5,28.5,elapsed))))
		boss.update_revolvers(false)
		boss.follow_back_clock()
		return
	var vault := id=="c5_vault"
	var look_up := Pose.sample([[0,0],[5.5,0],[7.2,1],[30,1]] if not vault else [[0,0],[2.5,0],[3.5,1],[30,1]],elapsed)
	var ready := Pose.sample([[0,0],[14.6,0],[16.4,1],[30,1]] if not vault else [[0,0],[11,0],[12.5,1],[30,1]],elapsed)
	if id in ["c5b","c5c"]:
		look_up = 1.0
		ready = 1.0
	model.expression = &"angry" if ready>0.5 or (look_up>0.9 and elapsed>(10.0 if not vault else 5.0)) else (&"smile" if look_up>0.5 else &"neutral")
	var pitch := lerpf(0.42,0.0,look_up)
	model.animate(delta,Vector2.ZERO,true,pitch,0.0,0.0)
	boss.update_revolvers(ready>0.82)
	# Taschenuhr vor der Brust, wird beim Aufblicken eingesteckt.
	var watch_hand := Pose.sample([[0,1],[6.6,1],[8.0,0],[30,0]] if not vault else [[0,1],[3,1],[4,0],[30,0]],elapsed)
	if id in ["c5b","c5c"]:
		watch_hand = 0.0
	var watch_at := boss.to_global(Vector3(0.10,1.13,-0.30))
	Pose.hands(model,watch_at+boss.global_basis.x*0.05,watch_at-boss.global_basis.x*0.07,watch_hand*(1.0-ready))
	if is_instance_valid(_pocket_watch):
		_pocket_watch.visible = watch_hand>0.1
		_pocket_watch.global_position = watch_at+Vector3.UP*0.02
		_pocket_watch.global_basis = boss.global_basis*Basis(Vector3.RIGHT,-1.1)
	Pose.expression(model,eye,0.6*look_up,pitch*0.5,0.0)
	boss.follow_back_clock()
