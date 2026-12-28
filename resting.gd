extends Node3D
## Sitzen auf allem, was eine Sitzfläche hat, Schlafen im Bett mit Stundenwahl, Duschen und Baden als kleine Szene.
## Wer gerade was tut, steht für alle in `active` (Host verteilt es). Szenen spielt jeder Rechner selbst mit einer
## Ersatzfigur, die eigene Figur ist so lange unsichtbar; nur der Spieler selbst sieht die Kamerafahrt.

const Crew := preload("res://crew_model.gd")
const Props := preload("res://prop_mesh.gd")
const Pickup := preload("res://field_pickup.gd")
const Fixture := preload("res://city_fixture.gd")
const Bindings := preload("res://keybindings.gd")
const Sounds := preload("res://field_audio.gd")
const REACH := 2.4
const SEATS := {"chair":0.50,"office_chair":0.50,"stool":0.76,"sofa":0.45,"corner_sofa":0.45,"armchair":0.45,"ottoman":0.45,"bench":0.51}
const LENGTHS := {&"shower":15.0,&"bath":16.0,&"sleep":10.0}
const LINES := {&"sit":"Hinsetzen",&"sleep":"Schlafen",&"shower":"Duschen",&"bath":"Baden"}

var world: Node3D
## Peer -> {kind, pose, since, hours, top, body, …}
var active := {}
var _target := {}
var _tick := 0.0
var _camera := Camera3D.new()
var _bars: CanvasLayer
var _shade: ColorRect
var _clock_label: Label
var _picker: PanelContainer
var _hours: HSlider
var _picker_text: Label
var _pending := {}
static var _drops: ShaderMaterial


func setup(owner: Node3D) -> void:
	world = owner
	name = "Resting"
	_camera.fov = 48.0
	add_child(_camera)
	_bars = CanvasLayer.new()
	_bars.layer = 30
	add_child(_bars)
	_shade = ColorRect.new()
	_shade.color = Color(0,0,0,0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for top in [true,false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		_bars.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			bar.offset_bottom = 58
		else:
			bar.offset_top = -58
	_clock_label = Label.new()
	_clock_label.add_theme_font_size_override("font_size",54)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bars.add_child(_clock_label)
	_clock_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_clock_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var hint := Label.new()
	hint.text = "[Leertaste] Überspringen"
	hint.add_theme_font_size_override("font_size",15)
	hint.add_theme_color_override("font_color",Color("#9aa7ac"))
	_bars.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.offset_top = -42
	hint.offset_right = -24
	_bars.hide()


## Stundenwahl, hängt an der Oberfläche der Welt (world._show_panel kümmert sich um Maus und Pause).
func build_picker(parent: Node) -> Control:
	_picker = PanelContainer.new()
	parent.add_child(_picker)
	_picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_picker.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_picker.grow_vertical = Control.GROW_DIRECTION_BOTH
	_picker.custom_minimum_size.x = 420
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",12)
	_picker.add_child(rows)
	_picker_text = Label.new()
	_picker_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_picker_text.add_theme_font_size_override("font_size",21)
	rows.add_child(_picker_text)
	_hours = HSlider.new()
	_hours.min_value = 1
	_hours.max_value = 14
	_hours.step = 1
	_hours.value = 8
	_hours.custom_minimum_size.y = 30
	_hours.value_changed.connect(func(_value): _write_picker())
	rows.add_child(_hours)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(buttons)
	for entry in [["Schlafen legen",_lie_down],["Doch nicht",func(): world._show_panel(null)]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(170,42)
		button.pressed.connect(entry[1])
		buttons.add_child(button)
	_picker.hide()
	return _picker


func _write_picker() -> void:
	var wake := fposmod(world.clock.minutes+_hours.value*60.0,1440.0)
	_picker_text.text = "Wie lange schlafen?\n%d %s  ·  Aufwachen um %02d:%02d" % [int(_hours.value),"Stunde" if _hours.value==1 else "Stunden",int(wake)/60,int(wake)%60]


func reset_session() -> void:
	for peer in active.keys():
		_leave(peer)
	active.clear()
	_target = {}
	_pending = {}


# ---------------------------------------------------------------- Womit geht was?

func busy(peer: int) -> bool:
	return active.has(peer)


## Läuft gerade die eigene Szene?
func filming() -> bool:
	return _bars.visible


func prompt(player: CharacterBody3D) -> String:
	if active.has(player.get_multiplayer_authority()):
		return ""
	_tick -= get_physics_process_delta_time()
	if _tick<=0.0:
		_tick = 0.15
		_target = {} if player.gear._focus!=&"" or player.gear.busy() or player.gear.carrying_cargo() or world.furniture.placing() or absf(player.velocity.y)>0.6 else find(player)
	return "" if _target.is_empty() else str(LINES[_target.kind])


## Was liegt vor dem Spieler? {kind, pose (Fuß der Sitzfläche, Blick nach -Z), top, item}
func find(player: CharacterBody3D) -> Dictionary:
	var from: Vector3 = player.camera.global_position
	var way: Vector3 = -player.camera.global_basis.z
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from,from+way*REACH,1,[player.get_rid()])
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or not hit.collider is Node3D or hit.collider is CharacterBody3D or hit.collider is RigidBody3D:
		return {}
	var prop: Node3D = hit.collider
	if prop.has_meta("furniture_item"):
		if world.home_use.find_entry(str(prop.get_meta("furniture_key","")),int(prop.get_meta("furniture_id"))).get("raw",false):
			return {}
		var place := _furniture(prop,str(prop.get_meta("furniture_item")),hit.position)
		return {} if not place.is_empty() and place.kind==&"sit" and taken(place,space,player) else place
	for bed: Node3D in get_tree().get_nodes_in_group("house_bed"):
		var local := bed.to_local(hit.position)
		if absf(local.x)<1.05 and absf(local.z)<1.45 and local.y>-0.3 and local.y<1.7:
			return {"kind":&"sleep","pose":bed.global_transform,"top":float(bed.get_meta("rest_top"))}
	var seat := _any_seat(player,hit,space)
	return {} if not seat.is_empty() and taken(seat,space,player) else seat


## Liegt etwas auf der Sitzfläche? Dann erst aufheben, vorher setzt sich niemand darauf.
func taken(place: Dictionary, space: PhysicsDirectSpaceState3D, player: CharacterBody3D) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(0.40,0.30,0.40)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D((place.pose as Transform3D).basis.orthonormalized(),(place.pose as Transform3D).origin+Vector3.UP*(float(place.top)+0.19))
	query.collision_mask = 2 | 4
	query.collide_with_areas = true
	query.exclude = [player.get_rid()]
	for touch in space.intersect_shape(query,12):
		var node: Node = touch.collider
		if node is Pickup or node.get_parent() is Pickup or node.get_parent() is Fixture and node.get_parent().kind=="loose" and not node.get_parent().opened:
			return true
	return false


func _furniture(prop: Node3D, item: String, at: Vector3) -> Dictionary:
	var pose := prop.global_transform
	if item in ["single_bed","double_bed","bunk_bed"]:
		return {"kind":&"sleep","pose":pose,"top":0.58}
	if item=="shower" or item=="bath":
		return {"kind":StringName(item),"pose":pose,"top":0.12}
	if not SEATS.has(item):
		return {}
	var local := prop.to_local(at)
	var width: float = world.furniture.STOCK[item][2].x
	# Auf dem Sofa dorthin, wo man hinschaut.
	var x := clampf(local.x,-width*0.5+0.42,width*0.5-0.42) if width>1.2 else 0.0
	pose.origin = prop.to_global(Vector3(x,0,-0.04))
	return {"kind":&"sit","pose":pose,"top":float(SEATS[item])}


## Alles andere, was wie ein Sitz geformt ist: Fläche in Sitzhöhe, darüber frei, ringsum niedriger oder eine Lehne.
func _any_seat(player: CharacterBody3D, hit: Dictionary, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var floor_y: float = player.global_position.y-0.85
	var spot: Vector3 = hit.position-(hit.normal*Vector3(1,0,1)).normalized()*0.22 if hit.normal.y<0.7 else hit.position
	var ray := PhysicsRayQueryParameters3D.create(Vector3(spot.x,floor_y+0.86,spot.z),Vector3(spot.x,floor_y+0.25,spot.z),1,[player.get_rid()])
	var top := space.intersect_ray(ray)
	if top.is_empty() or top.normal.y<0.9 or top.collider!=hit.collider and not top.collider is StaticBody3D:
		return {}
	var height: float = top.position.y-floor_y
	if height<0.33 or height>0.84:
		return {}
	# Mitte der Fläche: in beide Richtungen bis zur Kante tasten.
	var center: Vector3 = top.position
	var extent := Vector2.ZERO
	var basis := Basis.IDENTITY
	if hit.normal.y<0.7:
		basis = Basis.looking_at((hit.normal*Vector3(1,0,1)).normalized(),Vector3.UP)
	elif top.collider is Node3D:
		basis = Basis(Vector3.UP,(top.collider as Node3D).global_rotation.y)
	var back := Vector3.ZERO
	for axis in 2:
		var direction: Vector3 = basis.x if axis==0 else basis.z
		var ends := [0.0,0.0]
		for side in 2:
			for step in range(1,9):
				var probe: Vector3 = top.position+direction*(step*0.12)*(1.0 if side==0 else -1.0)
				ray.from = probe+Vector3.UP*0.5
				ray.to = probe-Vector3.UP*0.12
				ray.hit_from_inside = true
				var found := space.intersect_ray(ray)
				if found.is_empty() or absf(found.position.y-top.position.y)>0.06:
					if not found.is_empty() and found.position.y>top.position.y+0.06 and back==Vector3.ZERO:
						back = direction*(1.0 if side==0 else -1.0)
					break
				ends[side] = step*0.12
		extent[axis] = ends[0]+ends[1]
		if extent[axis]<1.0:
			center += direction*(ends[0]-ends[1])*0.5
	ray.hit_from_inside = false
	if minf(extent.x,extent.y)<0.2 or minf(extent.x,extent.y)>0.95 or height>0.62 and maxf(extent.x,extent.y)>0.6:
		return {}
	ray.from = center+Vector3.UP*0.06
	ray.to = center+Vector3.UP*0.95
	if not space.intersect_ray(ray).is_empty():
		return {}
	var facing := -back if back!=Vector3.ZERO else ((player.global_position-center)*Vector3(1,0,1)).normalized()
	return {"kind":&"sit","pose":Transform3D(Basis.looking_at(facing,Vector3.UP),Vector3(center.x,floor_y,center.z)+facing*0.03),"top":height}


# ---------------------------------------------------------------- Anfangen und aufhören

## E gedrückt. true = verbraucht.
func use(player: CharacterBody3D) -> bool:
	var peer: int = player.get_multiplayer_authority()
	if active.has(peer) or _target.is_empty():
		return false
	if _target.kind==&"sleep":
		if world.crime.wanted(peer)>0:
			player.gear.notice("Mit der Polizei auf den Fersen kannst du nicht schlafen.")
			return true
		_pending = _target
		_write_picker()
		world._show_panel(_picker)
		return true
	if _target.kind!=&"sit" and world.crime.wanted(peer)>0:
		player.gear.notice("Dafür ist gerade keine Zeit.")
		return true
	_ask_for(_target.kind,_target.pose,_target.top,0)
	return true


func _lie_down() -> void:
	world._show_panel(null)
	if not _pending.is_empty():
		_ask_for(_pending.kind,_pending.pose,_pending.top,int(_hours.value))
	_pending = {}


func _ask_for(kind: StringName, pose: Transform3D, top: float, hours: int) -> void:
	if multiplayer.is_server():
		_begin(multiplayer.get_unique_id(),kind,pose,top,hours)
	else:
		_request.rpc_id(1,kind,pose,top,hours)


@rpc("any_peer","call_remote","reliable")
func _request(kind: StringName, pose: Transform3D, top: float, hours: int) -> void:
	if multiplayer.is_server():
		_begin(multiplayer.get_remote_sender_id(),kind,pose,top,hours)


func _begin(peer: int, kind: StringName, pose: Transform3D, top: float, hours: int) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	if not player or player.health<=0 or active.has(peer) or not LINES.has(kind) or not pose.is_finite() or pose.origin.distance_to(player.global_position)>5.0:
		return
	if active.values().any(func(other): return other.pose.origin.distance_to(pose.origin)<(0.45 if kind==&"sit" else 0.9)):
		world.traffic_stops._tell(peer,"Da ist schon jemand.")
		return
	_receive(peer,{"kind":kind,"pose":pose,"top":clampf(top,0.0,1.2),"hours":clampi(hours,0,14)})
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(peer,{"kind":kind,"pose":pose,"top":clampf(top,0.0,1.2),"hours":clampi(hours,0,14)})


@rpc("authority","call_remote","reliable")
func _receive(peer: int, state: Dictionary) -> void:
	if state.is_empty():
		_leave(peer)
		return
	state.time = 0.0
	state.minutes = world.clock.minutes
	active[peer] = state
	var player: CharacterBody3D = world.players.get_node_or_null(str(peer))
	if not player:
		return
	if state.kind==&"sit":
		if peer==multiplayer.get_unique_id():
			state.back = player.global_position
			player.gear.notice("[%s] Aufstehen" % Bindings.display_name(&"jump"))
		return
	_build_scene(peer,player,state)


func _stop(peer: int) -> void:
	if not multiplayer.is_server():
		_request_stop.rpc_id(1)
		return
	_receive(peer,{})
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(peer,{})


@rpc("any_peer","call_remote","reliable")
func _request_stop() -> void:
	if multiplayer.is_server():
		_stop(multiplayer.get_remote_sender_id())


func _leave(peer: int) -> void:
	var state: Dictionary = active.get(peer,{})
	active.erase(peer)
	if state.is_empty():
		return
	if is_instance_valid(state.get("stage")):
		state.stage.queue_free()
	var player: CharacterBody3D = world.players.get_node_or_null(str(peer))
	if not player:
		return
	if state.kind in [&"shower",&"bath"]:
		world.wounds.clean(player)
	if player.is_multiplayer_authority():
		player.model.rotation.y = 0.0
		if state.kind==&"sit":
			player.global_position = _way_out(state)
			player.leaving_stool = Input.is_action_pressed("jump")
		else:
			_end_view(player)
			if state.kind==&"sleep":
				player.health = maxi(player.health,100)
				player.hud.health = player.health
				player.hud.queue_redraw()
	else:
		player.model.show()


## Vor den Sitz stellen; ist dort kein Platz, dorthin, wo man herkam.
func _way_out(state: Dictionary) -> Vector3:
	var goal: Vector3 = state.pose.origin-state.pose.basis.z*0.72+Vector3.UP*0.92
	var from: Vector3 = state.pose.origin+Vector3.UP*(float(state.top)+0.45)
	var query := PhysicsRayQueryParameters3D.create(from,goal-state.pose.basis.z*0.3,1)
	return goal if get_world_3d().direct_space_state.intersect_ray(query).is_empty() else state.get("back",goal)


# ---------------------------------------------------------------- Je Bild

## Ersetzt die normale Bewegung des eigenen Spielers (player.gd).
func drive(player: CharacterBody3D, delta: float) -> void:
	var peer: int = player.get_multiplayer_authority()
	var state: Dictionary = active[peer]
	player.velocity = Vector3.ZERO
	if state.kind==&"sit":
		var yaw: float = state.pose.basis.get_euler().y
		player.global_position = player.global_position.move_toward(state.pose.origin+Vector3.UP*(float(state.top)+0.125),delta*4.5)
		if state.time<0.35:
			player._view_yaw = lerp_angle(player._view_yaw,yaw,1.0-exp(-14.0*delta))
		player._view_yaw = yaw+clampf(angle_difference(yaw,player._view_yaw),-1.35,1.35)
		player.rotation.y = player._view_yaw
		player._sync_cameras()
		player._render_and_sync(delta,Vector2.ZERO,true,0.0)
		pose_model(player)
		if state.time>0.4 and player._movement_enabled() and (Input.is_action_just_pressed("jump") or Input.get_vector("move_left","move_right","move_forward","move_back").length()>0.5):
			_stop(peer)
		return
	player._sync_cameras()
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)


## Sitzhaltung über die fertige Animation legen, für eigene und fremde Figuren.
func pose_model(player: CharacterBody3D) -> void:
	var state: Dictionary = active.get(player.get_multiplayer_authority(),{})
	if state.is_empty():
		return
	if state.kind!=&"sit":
		player.model.hide()
		return
	var turn := angle_difference(state.pose.basis.get_euler().y,player.rotation.y)
	player.model.rotation.y = -turn
	player.model._head.rotation.y = clampf(turn,-1.2,1.2)
	player.model.stool_pose()


func _process(delta: float) -> void:
	for peer: int in active.keys():
		var state: Dictionary = active[peer]
		state.time += delta
		var player: CharacterBody3D = world.players.get_node_or_null(str(peer))
		if not player or player.health<=0 or not world.in_game:
			_leave(peer)
			continue
		if state.kind==&"sit":
			continue
		if not is_instance_valid(state.get("body")):
			_leave(peer)
			continue
		var length: float = LENGTHS[state.kind]
		_act(state,minf(state.time,length),delta)
		if peer==multiplayer.get_unique_id():
			_film(state,state.time/length)
			player.gear.rig._surface.hide()
		if state.kind==&"sleep" and multiplayer.is_server():
			_pass_time(state)
		if state.time>=length and multiplayer.is_server():
			_stop(peer)


func handle(event: InputEvent) -> bool:
	var peer := multiplayer.get_unique_id()
	if not active.has(peer) or active[peer].kind==&"sit":
		return false
	if event.is_action_pressed("jump") and active[peer].time>1.0:
		if active[peer].kind==&"sleep":
			active[peer].time = maxf(active[peer].time,8.2)
			_hurry.rpc_id(1) if not multiplayer.is_server() else null
		else:
			_stop(peer)
	return event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton


@rpc("any_peer","call_remote","reliable")
func _hurry() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and active.has(peer) and active[peer].kind==&"sleep":
		active[peer].time = maxf(active[peer].time,8.2)


## Die Uhr läuft im Zeitraffer bis zum Aufwachen (nur Host).
func _pass_time(state: Dictionary) -> void:
	var share := smoothstep(3.2,8.2,state.time)
	var goal: float = state.minutes+float(state.hours)*60.0*share
	if goal<=world.clock.minutes+0.5:
		return
	world.clock.minutes = goal
	if state.time>float(state.get("sent",0.0)):
		state.sent = state.time+0.25
		world.clock.sync_clock(goal,world.clock.seconds())
		if not multiplayer.get_peers().is_empty():
			world.clock.sync_clock.rpc(goal,world.clock.seconds())


# ---------------------------------------------------------------- Bühne

func _build_scene(peer: int, player: CharacterBody3D, state: Dictionary) -> void:
	var stage := Node3D.new()
	add_child(stage)
	stage.global_transform = state.pose
	state.stage = stage
	var body := Crew.new()
	stage.add_child(body)
	body.build(player.jacket_color,false,"",player.appearance)
	body.set_outfit(player.gear.outfit if player.is_multiplayer_authority() else preload("res://outfit_catalog.gd").decode(maxi(0,player._remote_outfit)),player.gear.dyes if player.is_multiplayer_authority() else player._remote_dyes)
	state.body = body
	state.blood = _blood_of(player.model)
	body.batter(player.model.gash,player.model.bruise,player.model.bloody_fists)
	_bleed(body,state.blood)
	if state.kind==&"sleep":
		body.undress(true)
	player.model.hide()
	if state.kind in [&"shower",&"bath"]:
		_build_water(state)
	if peer==multiplayer.get_unique_id():
		_frame(state)
		var usual: Camera3D = player.third_person_camera
		_camera.cull_mask = usual.cull_mask
		_camera.far = usual.far
		_camera.environment = usual.environment
		_camera.near = 0.04
		_camera.make_current()
		_bars.show()
		_clock_label.text = ""
		_shade.color = Color.BLACK
		player.hud.hide()
		world.minimap.hide()
		world.hint.hide()
		player._transit_prompt.show_text("")
		world.set_scope_only(true)


func _end_view(player: CharacterBody3D) -> void:
	_bars.hide()
	player.hud.show()
	world.minimap.visible = world._active_panel==null and not world._local_in_bar()
	world.hint.visible = world._active_panel==null
	world.set_scope_only(false)
	player._set_third_person(player.third_person)
	player.gear.rig._surface.show()


static func _blood_of(model: Node3D) -> float:
	for key in ["crew_body","crew_body_female"]:
		if model.has_meta(key):
			var value: Variant = model.get_meta(key).get_shader_parameter("blood")
			return float(value) if value!=null else 0.0
	return 0.0


static func _bleed(model: Node3D, amount: float) -> void:
	for key in ["crew_body","crew_body_female"]:
		if model.has_meta(key):
			model.get_meta(key).set_shader_parameter("blood",amount)
	if amount<=0.02 and model.has_method("wipe_face"):
		model.wipe_face(false)


## Freie Stelle für die Kamera rund um die Szene.
func _frame(state: Dictionary) -> void:
	var middle: Vector3 = state.pose*Vector3(0,1.05 if state.kind==&"shower" else 0.75,0)
	var space := get_world_3d().direct_space_state
	var best := -1.0
	state.spot = middle+state.pose.basis*Vector3(0.6,0.5,-1.6)
	for angle: float in [155.0,-155.0,180.0,125.0,-125.0,90.0,-90.0]:
		for distance: float in [2.7,2.1,1.5]:
			for height: float in [0.35,0.85]:
				var goal: Vector3 = middle+state.pose.basis*(Vector3.BACK.rotated(Vector3.UP,deg_to_rad(angle))*distance)+Vector3.UP*height
				var start: Vector3 = middle+Vector3.UP*0.5+(goal-middle).normalized()*0.95
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,goal+(goal-middle).normalized()*0.2,1))
				if not hit.is_empty():
					continue
				var score := distance*3.0-absf(absf(angle)-(180.0 if state.kind==&"shower" else 155.0))*(0.05 if state.kind==&"shower" else 0.02)-(height if state.kind==&"shower" else -height)
				if score>best:
					best = score
					state.spot = goal
	state.middle = middle


func _film(state: Dictionary, share: float) -> void:
	var middle: Vector3 = state.middle
	var offset: Vector3 = state.spot-middle
	var turned := offset.rotated(Vector3.UP,lerpf(-0.10,0.16,share))*lerpf(1.0,0.86,share)
	_camera.look_at_from_position(middle+turned,middle+Vector3.UP*0.05)
	_camera.fov = lerpf(52.0,45.0,share)
	var length: float = LENGTHS[state.kind]
	var time: float = state.time
	var dark := 1.0-smoothstep(0.0,0.45,time)
	dark = maxf(dark,smoothstep(length-0.5,length,time))
	if state.kind==&"sleep":
		dark = maxf(dark,smoothstep(2.4,3.2,time)*(1.0-smoothstep(8.3,9.0,time))*0.86)
		var now := fposmod(world.clock.minutes,1440.0)
		_clock_label.text = "%02d:%02d" % [int(now)/60,int(now)%60] if time>3.0 and time<9.0 else ""
	else:
		# Umziehen passiert im Schwarzen.
		for cut: float in [2.5,length-2.6]:
			dark = maxf(dark,1.0-smoothstep(0.0,0.32,absf(time-cut)))
	_shade.color = Color(0,0,0,dark)


func _act(state: Dictionary, time: float, delta: float) -> void:
	var body: Node3D = state.body
	match state.kind:
		&"sleep":
			# Kopf Richtung -Z auf das Kissen, atmet ruhig.
			var breath := sin(time*1.7)*0.006
			body.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
			body.transform = Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,PI*0.5),Vector3(0,float(state.top)+0.15+breath,-0.06))
			if is_instance_valid(body.face):
				body.face.set_mood(&"sleep")
		&"shower": _wash(state,time,delta,false)
		&"bath": _wash(state,time,delta,true)


func _wash(state: Dictionary, time: float, delta: float, bath: bool) -> void:
	var body: Node3D = state.body
	var length: float = LENGTHS[state.kind]
	var inside: bool = time>2.5 and time<length-2.6
	if inside!=state.get("bare",false):
		state.bare = inside
		body.undress(inside)
		_bleed(body,state.blood if inside else 0.0)
	state.water.visible = inside
	var floor_y := 0.86
	if not inside:
		# Davor: Hände an den Saum und das Oberteil über den Kopf; danach steht er sauber da.
		body.transform = Transform3D(Basis.IDENTITY,Vector3(0,floor_y,-1.02) if not bath else Vector3(-0.95,floor_y,0))
		body.rotation.y = 0.0 if not bath else PI*0.5
		body.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
		if time<2.6:
			var lift := smoothstep(0.7,2.2,time)
			for i in 2:
				var side := -1.0 if i==0 else 1.0
				body._reach_hand(i,Vector3(-side*0.10,0.06,-0.20).lerp(Vector3(side*0.13,0.78,-0.08),lift),smoothstep(0.25,0.7,time))
			body._torso.rotation.x = -0.12*sin(lift*PI)
		return
	var washed := smoothstep(3.0,length-3.2,time)
	_bleed(body,state.blood*(1.0-washed))
	var scrub := time*5.2
	if bath:
		body.transform = Transform3D(Basis.IDENTITY,Vector3(0,0.40,0.18))
		body.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
		body._hips.rotation.x = 0.42
		body._torso.rotation.x = 0.10+sin(time*0.8)*0.02
		for leg in 2:
			body._thighs[leg].rotation.x = 1.42+(0.24 if leg==0 else 0.0)*sin(time*0.7)
			body._shins[leg].rotation.x = -0.72-(0.34 if leg==0 else 0.0)*sin(time*0.7)
	else:
		body.transform = Transform3D(Basis(Vector3.UP,sin(time*0.55)*0.7),Vector3(0,floor_y+0.05,0.02))
		body.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
		body._head.rotation.x = 0.16+sin(time*1.1)*0.10
	# Nacheinander: Haare, Brust, Arme.
	var part := int(time/2.6)%3
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var goal := Vector3(side*0.11+sin(scrub+i*PI)*0.035,0.74+cos(scrub+i)*0.03,-0.02)
		if part==1:
			goal = Vector3(-side*0.08+sin(scrub+i*1.6)*0.07,0.26+cos(scrub*0.7+i)*0.10,-0.19)
		elif part==2:
			goal = Vector3(-side*0.20,0.16+sin(scrub*0.8+i)*0.12,-0.13) if i==0 else Vector3(side*0.25,0.05,-0.25)
		body._reach_hand(i,goal,1.0)


## Wasserstrahlen, Dampf und bei der Wanne Wasser mit Schaum: drei kleine Meshes, bewegt vom Shader.
func _build_water(state: Dictionary) -> void:
	var root := Node3D.new()
	state.stage.add_child(root)
	root.hide()
	state.water = root
	var audio := AudioStreamPlayer3D.new()
	audio.stream = _hiss()
	audio.max_distance = 14.0
	audio.volume_db = -13.0 if state.kind==&"shower" else -22.0
	audio.bus = &"Effects"
	state.stage.add_child(audio)
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(audio):
			audio.play())
	if state.kind==&"shower":
		if not _drops:
			_drops = ShaderMaterial.new()
			_drops.shader = Shader.new()
			_drops.shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void vertex() {
	float drop = fract(COLOR.r+TIME*(1.5+COLOR.g*0.6));
	VERTEX.y += mix(2.0,0.10,drop*drop*0.4+drop*0.6);
	VERTEX.xz += (COLOR.ba-0.5)*(0.10+drop*0.42);
}
void fragment() { ALBEDO = vec3(0.80,0.92,1.0); ALPHA = 0.42; }"""
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 130:
			tool.set_color(Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
			var across := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*PI)*0.0045
			for corner in [[-1,0],[1,0],[1,1],[-1,0],[1,1],[-1,1]]:
				tool.add_vertex(across*corner[0]+Vector3.UP*corner[1]*0.13)
		var rain := MeshInstance3D.new()
		rain.mesh = tool.commit()
		rain.material_override = _drops
		rain.custom_aabb = AABB(Vector3(-0.5,0,-0.5),Vector3(1,2.2,1))
		rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rain)
		Props.cylinder(root,0.10,0.025,Vector3(0,2.02,0.02),Props.material("#c3cbd0",0.8,0.25))
		Props.box(root,Vector3(0.03,0.03,0.42),Vector3(0,2.04,0.22),Props.material("#c3cbd0",0.8,0.25))
	else:
		var water := StandardMaterial3D.new()
		water.albedo_color = Color(0.45,0.72,0.80,0.62)
		water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water.roughness = 0.08
		var surface := MeshInstance3D.new()
		surface.mesh = PlaneMesh.new()
		surface.mesh.size = Vector2(0.62,1.56)
		surface.material_override = water
		surface.position.y = 0.46
		root.add_child(surface)
		var foam := Props.material("#f4f8fa")
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 60:
			var size := rng.randf_range(0.03,0.075)
			Props.ellipsoid(root,Vector3(size,size*0.55,size),Vector3(rng.randf_range(-0.25,0.25),0.47,rng.randf_range(-0.70,0.62)),foam)


static var _noise: AudioStreamWAV
static func _hiss() -> AudioStreamWAV:
	if not _noise:
		var pcm := PackedByteArray()
		pcm.resize(44100)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var low := 0.0
		for i in 22050:
			low = lerpf(low,rng.randf_range(-1,1),0.42)
			pcm.encode_s16(i*2,roundi(low*11000.0))
		_noise = AudioStreamWAV.new()
		_noise.format = AudioStreamWAV.FORMAT_16_BITS
		_noise.mix_rate = 22050
		_noise.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_noise.loop_end = 22050
		_noise.data = pcm
	return _noise


func sync_peer(peer: int) -> void:
	for id in active:
		var state: Dictionary = active[id]
		_receive.rpc_id(peer,id,{"kind":state.kind,"pose":state.pose,"top":state.top,"hours":state.hours})
