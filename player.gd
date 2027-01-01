extends CharacterBody3D

const Play := preload("res://county_play_settings.gd")
const SPEED := 6.0
const RUN_SPEED := 9.5
const CROUCH_SPEED := 3.1
const CROUCH_HEIGHT := 1.22
const POSTURE_DROP := 0.49
## So viel tiefer liegt das Auge im Liegen als im Stehen.
const PRONE_DROP := 1.21
const PRONE_SPEED := 1.15
const PRONE_HOLD := 0.24
const LEAN_REACH := 0.33
const LEAN_FAR := 0.34
const SLIDE_DURATION := 0.72
const JUMP_SPEED := 5.0
const DEATH_TIME: float = preload("res://county_wounds.gd").DEATH_TIME
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := deg_to_rad(85.0)
const HEAD_YAW_LIMIT := deg_to_rad(80.0)
const BODY_TURN_SPEED := deg_to_rad(390.0)
## Dicht über der rechten Schulter, über der linken, weiter hinten; beim Zielen ganz nah.
const CAMERA_OFFSETS := [
	Vector3(0.47, 0.20, 1.95),
	Vector3(-0.47, 0.20, 1.95),
	Vector3(0.36, 0.42, 3.05),
]
const AIM_OFFSET := Vector3(0.50, 0.15, 1.12)
const MODEL_NEAR := 0.62
const CAR_VIEW_DISTANCE := [0.82, 0.66, 1.2]
const SYNC_INTERVAL_MS := 50
const MAX_PREDICTION := 0.10
const ActionBox := preload("res://action_box.gd")
const PlayerHUD := preload("res://hud.gd")
const Bindings := preload("res://keybindings.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Gear := preload("res://player_gear.gd")
const Car := preload("res://field_car.gd")
const Sounds := preload("res://field_audio.gd")

var appearance := {}
var jacket_color := Color("#ce833c")
const CRAWL_SPEED := 0.65
var health := 100
var _respawn_after := 0.0
const BODY_REGIONS := {&"head":"Kopf",&"torso":"Rumpf",&"left_arm":"Linker Arm",&"right_arm":"Rechter Arm",&"left_leg":"Linkes Bein",&"right_leg":"Rechtes Bein"}
var body_health := {}
var _pool: Node3D
var _water_check := 0.0
## Schwimmt gerade frei im Wasser (nicht nur mit den Füßen darin).
var swimming := false
var swim_fast := false
## Der Kopf ist unter Wasser: Luft anhalten (county_diving.gd).
var head_under := false
## Kurz nach dem Hochstemmen am Rand: normaler Sprung statt Wasser.
var _leap := 0.0
## Haltung beim Schwimmen für die Figur, 0 bis 1.
var _swim_pose := 0.0
var heist_time_scale := 1.0
var heist_time_ends := 0.0
var flying := false
var noclip := false
var godmode := false
var _noclip_body_mask := 0
var _noclip_camera_mask := 0
var hud: PlayerHUD
var input_enabled := true
var map_movement := false
var third_person := false
var field_site: Node3D
var gear: Gear
var running := false
var _step_distance := 0.0
var _step_side := false
## Kopf im Gehen: 0 aus, 1 voll. Weich ein- und ausgeblendet, nur Ich-Ansicht.
var _bob := 0.0
var _bob_phase := 0.0
var car_pose := 0.0
var vehicle: Car
var phone_raised := false
var _phone_was_third := false
var leaving_stool := false
var at_terminal := false
var transit_seat := Vector2i(-1, -1)
var taxi_vehicle: Node3D
var _transit_heading := 0.0
var _transit_prompt: ActionBox
var _passenger_seat := 0
var _seat_engaged := false
var _seat_elapsed := 0.0
var _seat_origin: Vector3
var _seat_was_third := false
var _seat_pitch := 0.0
var _car_look_yaw := 0.0
var _posture := Vector2.ZERO
var _wants_crouch := false
## Liegen (0 bis 1) und seitlich lehnen: -1 links bis 1 rechts, mit Ausfallschritt bis 2.
var prone := 0.0
var tilt := 0.0
var _tilted := false
## Neigung des Bildes beim Lehnen. bar_drinks.gd legt den Schwips darüber.
var lean_roll := 0.0
## Ausfallschritt im Faustkampf (county_brawl.gd), klingt von allein ab.
var dash := Vector3.ZERO
var _prone_held := false
var _prone_heading := 0.0
var _duck_time := -1.0
var _duck_was_low := false
var _crawl := 0.0
var _crouched := false
var _slide_remaining := 0.0
var _slide_cooldown := 0.0
var _slide_speed := 0.0
var _slide_heading := Vector3.ZERO
var _shot_facing_time := 0.0
var _camera_view := 0
## Ansicht im Auto: -1 = wie zu Fuß, danach das zuletzt im Auto Gewählte (0 innen, 1 außen).
var _car_view := -1
var _chased: Car
var _chase_heading := 0.0
var _chase_height := 1.5
var _chase_offset := Vector3(0,0.8,5.6)
var _camera_offset: Vector3 = CAMERA_OFFSETS[0]
var _view_yaw := 0.0
var _next_motion_ms := 0
var _last_motion_ms := -1
var _sent_position := Vector3.ZERO
var _received_motion_ms := -1
var _remote_velocity := Vector3.ZERO
var _remote_position: Vector3
var _heist_heading := INF
var _remote_yaw := 0.0
var _remote_head_yaw := 0.0
var _remote_pitch := 0.0
var _remote_motion := Vector2.ZERO
var _remote_grounded := true
var _remote_kit := 0
var _remote_weapon: StringName
var _remote_seat := 0.0
var _remote_outfit := -1
var _remote_action_progress := 0.0
var _action_progress := 0.0
var _remote_throw_charge := -1.0
var _remote_fists := Vector3.ZERO
var _remote_service := Vector2(-1, 0)
var _remote_service_item: StringName
var _remote_posture := Vector2.ZERO
var _remote_low := Vector2.ZERO
var _remote_car_look := 0.0

@onready var camera: Camera3D = $Camera3D
@onready var camera_arm: SpringArm3D = $CameraArm
@onready var third_person_camera: Camera3D = $CameraArm/ThirdPersonCamera
@onready var model: Node3D = $CrewModel
@onready var collider: CollisionShape3D = $Collision
@onready var _eye_offset := camera.position
@onready var _arm_height := camera_arm.position.y
@onready var _standing_capsule: CapsuleShape3D = collider.shape
@onready var _capsule_offset := collider.position
@onready var spawn_transform := global_transform
@onready var spawn_pitch := camera.rotation.x
@onready var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func update_appearance(profile: Dictionary) -> void:
	appearance = profile.duplicate()
	jacket_color = preload("res://county_profiles.gd").color(profile,"skin")
	var replacement := preload("res://crew_model.gd").new()
	replacement.transform = model.transform
	replacement.visible = model.visible
	remove_child(model)
	model.queue_free()
	model = replacement
	add_child(model)
	model.name = "CrewModel"
	model.build(jacket_color,false,"",appearance)
	var world := field_site.get_parent()
	model.set_masked(world.crime.masked(get_multiplayer_authority()))
	if is_multiplayer_authority():
		model.set_outfit(gear.outfit,gear.dyes)
		gear.rig.set_shirt(gear.outfit,jacket_color,int(appearance.get("style",0)),gear.dyes,model)
		gear.rig.set_skin(preload("res://county_profiles.gd").color(profile,"skin"))
	else:
		_remote_outfit = -1


func _ready() -> void:
	_reset_body_health()
	# Steile Treppen in schmalen Häusern (row_house.gd).
	floor_max_angle = deg_to_rad(55.0)
	# Sample the seat after vehicles have moved for this physics tick.
	process_physics_priority = 1
	collision_mask |= 16
	_remote_position = global_position
	_remote_yaw = rotation.y
	_view_yaw = rotation.y
	collider.shape = collider.shape.duplicate()
	model.build(jacket_color,false,"",appearance)
	if is_multiplayer_authority():
		camera_arm.add_excluded_object(get_rid())
		_sync_cameras()
		camera.cull_mask &= ~OWN_LAYER
		camera.make_current()
		model.hide()
		var layer := CanvasLayer.new()
		layer.layer = 3
		add_child(layer)
		hud = PlayerHUD.new()
		hud.player = self
		layer.add_child(hud)
		_transit_prompt = ActionBox.new()
		_transit_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_transit_prompt)
		_transit_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_transit_prompt.offset_left = -240.0
		_transit_prompt.offset_right = 240.0
		_transit_prompt.offset_top = -142.0
		gear = Gear.new()
		gear.player = self
		gear.site = field_site
		add_child(gear)
	else:
		$Collision.disabled = true
		camera_arm.process_mode = Node.PROCESS_MODE_DISABLED


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or not input_enabled or health <= 0 or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if field_site.get_parent().hideout.controls(self):
		field_site.get_parent().hideout.input(event,self)
		return
	if gear.interrupt(event):
		return
	if is_instance_valid(vehicle) and vehicle.driver_id==multiplayer.get_unique_id() and event.is_action_pressed("vehicle_autopilot"):
		field_site.get_parent().waypoints.toggle_drive(self)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_flashlight") and not gear.locked():
		if is_instance_valid(vehicle) and vehicle.driver_id==multiplayer.get_unique_id():
			vehicle.request_control(&"car_lights")
		elif car_pose<=0.03:
			gear.toggle_lamp()
		return
	if tumbling() and event is InputEventMouseMotion:
		_look(event.relative)
	if gear.locked():
		return
	var heist: Node3D = field_site.get_parent().heist
	if heist and heist.controls(self):
		if event.is_action_pressed("interact") and heist.cinema.id.is_empty():
			heist.show_planner()
		elif event is InputEventMouseMotion and heist.cinema.id.is_empty():
			# Im Van frei umschauen (Kopf drehen, Mitspieler ansehen).
			_look(event.relative)
		return
	if heist and heist.is_downed(multiplayer.get_unique_id()) and not event is InputEventMouseMotion:
		return
	if heist and heist.carrying(multiplayer.get_unique_id()) and not event is InputEventMouseMotion:
		if event.is_action("fire") or event.is_action("aim_weapon") or event.is_action("reload") or event.is_action("holster") or _is_heist_slot(event):
			return
	if not is_instance_valid(taxi_vehicle) and transit_seat.x < 0 and (car_pose<=0.03 or event.is_action("interact")) and gear.handle_input(event):
		return
	if lean>0.0 and gear.lean_input(event,_passenger_seat==0):
		return
	if car_pose > 0.03 and _ridden_vehicle() and not phone_raised:
		if event.is_action_pressed("toggle_camera"):
			_set_third_person(not third_person)
			_car_view = int(third_person)
			return
		if third_person and event.is_action_pressed("cycle_camera_view"):
			_cycle_camera_view()
			return
	if car_pose > 0.03 and not event is InputEventMouseMotion:
		return
	if transit_seat.x>=0 and (not event is InputEventMouseMotion or field_site.get_parent().transit.cinematic.boarding()):
		return
	if gear.busy() and gear.drink_index<0 and not event is InputEventMouseMotion:
		return
	if event.is_action_pressed("toggle_camera"):
		_set_third_person(not third_person)
		return
	if third_person and event.is_action_pressed("cycle_camera_view"):
		_cycle_camera_view()
		return
	for slot in Bindings.SLOT_ACTIONS.size():
		if event.is_action_pressed(Bindings.SLOT_ACTIONS[slot]):
			gear.select_slot(slot)
			return
	if OS.is_debug_build() and event.is_action_pressed("preview_damage"):
		apply_damage(10, global_position + global_basis.x * 5.0, gear.test_caliber)
	elif event is InputEventMouseMotion:
		_look(event.relative)


func _look(relative: Vector2) -> void:
	var sensitivity := MOUSE_SENSITIVITY * gear.aim_look_scale()
	if is_instance_valid(vehicle) and vehicle.has_method("look_scale"):
		sensitivity *= vehicle.look_scale()
	if car_pose > 0.03 and is_instance_valid(vehicle):
		var heading: float = vehicle.horizontal_heading()
		_car_look_yaw = clampf(_car_look_yaw - relative.x * sensitivity, -PI, PI)
		_view_yaw = heading + _car_look_yaw
		_seat_pitch = clampf(_seat_pitch-relative.y*sensitivity,-MAX_PITCH,MAX_PITCH)
	else:
		_view_yaw = wrapf(_view_yaw - relative.x * sensitivity, -PI, PI)
		if gear.deploying:
			_view_yaw = wrapf(gear.deployment_heading + clampf(angle_difference(gear.deployment_heading, _view_yaw), -PI / 2.0, PI / 2.0), -PI, PI)
		elif _prone_held or prone>0.4:
			# Im Liegen dreht sich nur der Oberkörper: 90 Grad nach jeder Seite.
			_view_yaw = wrapf(_prone_heading+clampf(angle_difference(_prone_heading,_view_yaw),-PI/2.0,PI/2.0),-PI,PI)
	if not _seat_engaged:
		camera.rotation.x = clampf(camera.rotation.x - relative.y * sensitivity, lerpf(-MAX_PITCH,-0.40,prone), lerpf(MAX_PITCH,0.95,prone))
	_sync_cameras()


func _is_heist_slot(event: InputEvent) -> bool:
	for action in Bindings.SLOT_ACTIONS:
		if event.is_action(action):
			return true
	return false


func _set_third_person(enabled: bool) -> void:
	third_person = enabled
	if enabled:
		third_person_camera.make_current()
	else:
		camera.make_current()
	_show_body()


## In der Ich-Ansicht ist die eigene Figur unsichtbar. Nur auf Zweirädern sieht man ihre Arme am Lenker: Alles
## andere liegt so lange auf dieser Ebene, die die Ich-Kamera nicht zeichnet.
const OWN_LAYER := 1<<18
var _own_tick := 0
var _own_arms := false


func _show_body() -> void:
	var riding: bool = not third_person and is_instance_valid(vehicle) and vehicle.is_in_group("two_wheeler") and car_pose>0.3
	model.visible = camera_arm.get_hit_length()>MODEL_NEAR if third_person else riding and health>0
	if riding==_own_arms and not riding:
		return
	_own_tick -= 1
	if riding==_own_arms and _own_tick>0:
		return
	_own_tick = 15
	_own_arms = riding
	for mesh: VisualInstance3D in model.find_children("*","VisualInstance3D",true,false):
		if mesh is Light3D:
			continue
		if not riding:
			if mesh.has_meta("own_layers"):
				mesh.layers = mesh.get_meta("own_layers")
				mesh.remove_meta("own_layers")
		elif not mesh.has_meta("own_layers") and not model._arms[0].is_ancestor_of(mesh) and not model._arms[1].is_ancestor_of(mesh):
			mesh.set_meta("own_layers",mesh.layers)
			mesh.layers = OWN_LAYER


func _wanted_offset() -> Vector3:
	var offset: Vector3 = CAMERA_OFFSETS[_camera_view]
	return AIM_OFFSET*Vector3(signf(offset.x),1,1) if gear and gear.wants_aim() and car_pose<0.03 else offset


func _cycle_camera_view() -> void:
	_camera_view = (_camera_view + 1) % CAMERA_OFFSETS.size()


## Takt der Schritte an Hände und Kopf weitergeben, damit Bild und Schrittgeräusch zusammenpassen.
func _feel_steps(delta: float) -> void:
	var stride := 2.13 if running else 1.75 if _crouched else 1.88
	var walking := is_on_floor() and _step_distance>0.0
	gear.rig.step_phase = (_step_distance/stride+float(_step_side))*PI if walking else -1.0
	gear.rig.step_rate = PI/stride
	_bob = move_toward(_bob,(1.0 if running else 0.42) if walking and Play.head_bob and not _crouched and not gear.wants_aim() else 0.0,delta*4.0)
	if walking:
		_bob_phase = gear.rig.step_phase


## Neigung nach einem Treffer im Nahkampf (county_brawl.gd).
var punch_roll := 0.0


func _sync_cameras() -> void:
	var drop := _eye_drop(_posture,prone) + (1.05 if is_downed() else 0.0)
	var over_shoulder := smoothstep(0.65, 2.45, absf(_car_look_yaw)) * car_pose
	camera.position = _eye_offset + Vector3(0.23 * over_shoulder, 0.035 * over_shoulder - drop, 0.035 * over_shoulder)
	if _bob>0.001:
		camera.position += Vector3(sin(_bob_phase)*0.012,-absf(cos(_bob_phase))*0.026+0.013,0.0)*_bob
	camera_arm.position.y = _arm_height - drop
	camera.rotation.y = angle_difference(rotation.y, _view_yaw)
	if tilt!=0.0 or _tilted:
		_tilted = tilt!=0.0
		var aside := Basis(Vector3.UP,camera.rotation.y)*_lean_shift(tilt)
		camera.position += aside
		lean_roll = -tilt*lerpf(0.10,0.26,gear.rig.scoped)
		camera.rotation.z = lean_roll
		camera_arm.position = Vector3(aside.x,camera_arm.position.y+aside.y,aside.z)
	if punch_roll!=0.0:
		camera.rotation.z = lean_roll+punch_roll
		if absf(punch_roll)<0.0005:
			punch_roll = 0.0
			camera.rotation.z = lean_roll
	if _seat_engaged and car_pose >= 0.999 and is_instance_valid(vehicle):
		var eyes: Vector3 = vehicle.driver_view_position(_eye_offset,over_shoulder)
		if _passenger_seat>0:
			eyes += vehicle.crew_seat_position(_passenger_seat) - vehicle.driver_position()
		if lean>0.0:
			eyes = eyes.lerp(_lean_eye(),smoothstep(0.0,1.0,lean))
		camera.global_transform = Transform3D(vehicle.global_basis.orthonormalized()*Basis(Vector3.UP,_car_look_yaw)*Basis(Vector3.RIGHT,_seat_pitch),eyes)
	if is_instance_valid(vehicle) and vehicle.has_method("scoping_for") and vehicle.scoping_for(self):
		camera.global_transform = vehicle.sight_transform()
	var ridden := _ridden_vehicle()
	if ridden:
		_sync_chase_camera(ridden)
		return
	_leave_chase_camera()
	var pitch := clampf(camera.rotation.x, deg_to_rad(-65.0), deg_to_rad(50.0))
	var look_basis := Basis.from_euler(Vector3(pitch, camera.rotation.y, 0))
	var arm_offset_basis := Basis.looking_at(-_camera_offset)
	# Cast from the player toward the offset camera so shoulder views also collide.
	camera_arm.basis = look_basis * arm_offset_basis
	camera_arm.spring_length = _camera_offset.length()
	third_person_camera.basis = arm_offset_basis.inverse()


## Auto, Hubschrauber, Jet oder Taxi, in dem der Spieler sitzt oder gerade ein- und aussteigt.
func _ridden_vehicle() -> Car:
	if is_instance_valid(taxi_vehicle):
		return taxi_vehicle as Car
	return vehicle if is_instance_valid(vehicle) and (_seat_engaged or car_pose>0.0) else null


## Außenansicht in einem Fahrzeug: Türgriff und Zündung sind dann nicht anzuschauen (field_site.gd).
func chasing_vehicle() -> bool:
	return third_person and _seat_engaged and is_instance_valid(vehicle)


## Kamera hinter dem Fahrzeug. Beim Ein- und Aussteigen gleitet sie von der Figur zum Auto und zurück.
func _sync_chase_camera(ridden: Car) -> void:
	if _chased!=ridden:
		_chased = ridden
		_chase_heading = ridden.horizontal_heading()
		_measure_vehicle(ridden)
	var heading := _chase_heading+angle_difference(ridden.horizontal_heading(),_view_yaw)
	var pitch := clampf(_seat_pitch if _seat_engaged else camera.rotation.x,deg_to_rad(-65.0),deg_to_rad(30.0))
	var distance: Vector3 = _chase_offset*float(CAR_VIEW_DISTANCE[_camera_view])
	var offset := _camera_offset.lerp(distance,car_pose)
	var arm_offset_basis := Basis.looking_at(-offset)
	var pivot := to_global(Vector3(0,_arm_height,0)).lerp(ridden.global_position+Vector3.UP*_chase_height,car_pose)
	if lean>0.0:
		# Rausgelehnt: dicht über die Schulter am Fenster, und das Fadenkreuz folgt der Maus ohne Nachschwingen.
		var out := smoothstep(0.0,1.0,lean)
		heading = lerp_angle(heading,_view_yaw,out)
		pivot = pivot.lerp(_lean_eye()+Vector3.UP*0.25,out)
		offset = offset.lerp(Vector3(_lean_side()*0.62,0.30,2.7),out)
		arm_offset_basis = Basis.looking_at(-offset)
	camera_arm.global_transform = Transform3D(Basis.from_euler(Vector3(pitch,heading,0))*arm_offset_basis,pivot)
	camera_arm.spring_length = offset.length()
	third_person_camera.basis = arm_offset_basis.inverse()


## Abstand und Höhe richten sich nach der Größe des Fahrzeugs; es selbst darf die Kamera nicht heranziehen.
func _measure_vehicle(ridden: Car) -> void:
	var box := AABB(Vector3(-0.85,0,-1.8),Vector3(1.7,1.45,3.7))
	for part in ridden.get_children():
		if part is CollisionShape3D and part.shape is BoxShape3D:
			box = box.merge(part.transform*AABB(-part.shape.size*0.5,part.shape.size))
	_chase_height = box.end.y+0.1
	_chase_offset = Vector3(0,0.35+box.end.y*0.3,box.end.z+2.9+box.size.length()*0.25)
	camera_arm.clear_excluded_objects()
	camera_arm.add_excluded_object(get_rid())
	camera_arm.add_excluded_object(ridden.get_rid())
	for body in ridden.find_children("*","PhysicsBody3D",true,false):
		camera_arm.add_excluded_object(body.get_rid())


func _follow_vehicle(ridden: Car, delta: float) -> void:
	if _chased==ridden:
		_chase_heading = lerp_angle(_chase_heading,ridden.horizontal_heading(),1.0-exp(-6.0*delta))
	_show_body()


func _leave_chase_camera() -> void:
	if _chased==null:
		return
	_chased = null
	camera_arm.transform = Transform3D(Basis.IDENTITY,Vector3(0,_arm_height,0))
	camera_arm.clear_excluded_objects()
	camera_arm.add_excluded_object(get_rid())


func _head_yaw() -> float:
	return clampf(angle_difference(rotation.y, _view_yaw), -HEAD_YAW_LIMIT, HEAD_YAW_LIMIT)


func facing_heading() -> float:
	return _view_yaw if is_multiplayer_authority() else _remote_yaw + _remote_head_yaw


## Farbe von Händen (Handschuhe oder Haut) und Unterarmen (langer Ärmel oder Haut) am Lenkrad.
func arm_tints() -> Array[Color]:
	var worn: Dictionary = gear.outfit if is_multiplayer_authority() and gear else Outfits.decode(maxi(0,_remote_outfit))
	var skin := preload("res://county_profiles.gd").color(appearance,"skin")
	var shirt := Outfits.item(worn.get(&"shirt",&""))
	var hand := Color(Outfits.item(worn.get(&"gloves",&"")).get("color",skin))
	return [hand,Color(shirt.get("color",jacket_color)) if Outfits.cut(worn,int(appearance.get("style",0)))!=&"tee" else skin]


## Handylicht: ein Kreis um die Figur, ohne dass eine Hand frei sein muss.
func phone_lit() -> bool:
	if not is_multiplayer_authority():
		return (_remote_kit & Catalog.PHONE_KIT)!=0 and health>0
	return gear!=null and gear.phone_switch and health>0 and car_pose<0.03


func lamp_lit() -> bool:
	if phone_lit():
		return true
	if not is_multiplayer_authority():
		return (_remote_kit & Catalog.LIGHT_KIT)!=0 and health>0
	return gear!=null and gear.lamp_switch and gear.has_lamp() and health>0 and car_pose<0.03


func has_drawn_firearm() -> bool:
	if health<=0 or car_pose>=0.03:
		return false
	if is_multiplayer_authority():
		return gear.equipped and gear.held_item==&"" and Catalog.WEAPONS.has(gear.weapon_id)
	return (_remote_kit & 1)!=0 and Catalog.WEAPONS.has(_remote_weapon)


## Wohin das Fadenkreuz zeigt, von den Augen aus. In der Außenansicht steht es neben der Figur: Dann zählt der Punkt,
## auf dem es wirklich liegt, nicht die Blickrichtung der Ich-Ansicht.
func gaze() -> Vector3:
	var eye := camera.global_position
	if not is_multiplayer_authority():
		return view_direction()
	if not third_person or not third_person_camera.is_inside_tree():
		return -camera.global_basis.z
	var from := third_person_camera.global_position
	var ahead := -third_person_camera.global_basis.z
	# Erst ab Höhe der Figur suchen, sonst träfe man, was hinter ihr steht.
	var start := from+ahead*maxf(0.0,(eye-from).dot(ahead)-0.1)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+ahead*9.0,1,[get_rid()]))
	var spot: Vector3 = start+ahead*9.0 if hit.is_empty() else hit.position+ahead*0.02
	return eye.direction_to(spot) if eye.distance_to(spot)>0.15 else ahead


func view_direction() -> Vector3:
	var pitch := camera.rotation.x if is_multiplayer_authority() else _remote_pitch
	return Vector3.FORWARD.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,facing_heading())


## Aus dem Autofenster lehnen: 0 sitzt, 1 ganz draußen. Rechte Maustaste halten.
var lean := 0.0


func _lean_side() -> float:
	return -1.0 if _passenger_seat_of()%2==0 else 1.0


func _passenger_seat_of() -> int:
	return _passenger_seat if is_multiplayer_authority() else maxi(0,vehicle.passenger_seat(get_multiplayer_authority()))


## Augen draußen neben dem Fenster.
func _lean_eye() -> Vector3:
	var seat: Vector3 = vehicle.to_local(vehicle.crew_seat_position(_passenger_seat_of()))
	var cabin: AABB = vehicle.cabin_box()
	return vehicle.to_global(Vector3(_lean_side()*(cabin.end.x+0.27),maxf(seat.y+0.80,cabin.end.y-0.02),seat.z-0.05))


## Wo Kugeln einen Hinausgelehnten treffen.
func lean_point() -> Vector3:
	return _lean_eye()-Vector3.UP*0.22


func _can_lean() -> bool:
	if not _seat_engaged or car_pose<0.999 or not is_instance_valid(vehicle) or vehicle.get("glass")==null or vehicle.is_in_group("player_helicopter") or vehicle.is_in_group("two_wheeler") or vehicle.is_in_group("player_fighter") \
		or not input_enabled or phone_raised or at_terminal or health<=0 or is_downed() or gear.locked() or not Input.is_action_pressed("aim_weapon"):
		return false
	return true


func _update_lean(delta: float) -> void:
	var out := _can_lean()
	if out and lean<=0.0:
		var id: StringName = gear.car_weapon(_passenger_seat==0)
		if id==&"":
			if Input.is_action_just_pressed("aim_weapon"):
				gear.notice("Am Steuer geht nur eine einhändige Waffe." if _passenger_seat==0 else "Du hast keine Waffe dabei.")
			out = false
		else:
			gear.draw_in_car(id)
	if out:
		# Direkt an einer Wand geht das Fenster nicht weit genug auf.
		var ignored: Array[RID] = [vehicle.get_rid()]
		var way := PhysicsRayQueryParameters3D.create(vehicle.crew_seat_position(_passenger_seat)+Vector3.UP*0.7,_lean_eye(),1,ignored)
		out = get_world_3d().direct_space_state.intersect_ray(way).is_empty()
	# In beiden Ansichten: Die Außenkamera rückt dabei neben das Fenster (_sync_chase_camera).
	lean = move_toward(lean,float(out),delta*5.0)


func tracer_eye_origin() -> Vector3:
	if lean>0.5 and is_instance_valid(vehicle):
		return _lean_eye()
	var posture := _posture if is_multiplayer_authority() else _remote_posture
	var low := Vector2(prone,tilt) if is_multiplayer_authority() else _remote_low
	return global_position + Vector3.UP * (0.64 - _eye_drop(posture,low.x)) + Basis(Vector3.UP,facing_heading())*_lean_shift(low.y)


func _eye_drop(posture: Vector2, lying: float) -> float:
	return lerpf(posture.x*POSTURE_DROP+posture.y*0.11,PRONE_DROP,lying)


## Wohin der Kopf beim Lehnen wandert: zur Seite und etwas nach unten.
func _lean_shift(amount: float) -> Vector3:
	var near := clampf(amount,-1.0,1.0)
	var far := amount-near
	return Vector3(near*LEAN_REACH+far*LEAN_FAR,-absf(near)*0.05-absf(far)*0.13,0)


func posture_low() -> bool:
	return (_posture if is_multiplayer_authority() else _remote_posture).x>0.5


func lying() -> bool:
	return (prone if is_multiplayer_authority() else _remote_low.x)>0.5


## Wo eine Kugel den Körper trifft (Host). Liegend ist er flach, beim Lehnen schaut nur Kopf und Schulter vor.
func body_line() -> PackedVector3Array:
	var mine := is_multiplayer_authority()
	var low := Vector2(prone,tilt) if mine else _remote_low
	var ground := global_position+Vector3.DOWN*0.92
	if low.x>0.5:
		var way := Vector3.FORWARD.rotated(Vector3.UP,_prone_heading if mine else _remote_yaw)
		return PackedVector3Array([ground+way*0.18+Vector3.UP*0.22,ground-way*1.15+Vector3.UP*0.14])
	if absf(low.y)>0.25:
		var hip := ground+Vector3.UP*lerpf(0.92,0.55,(_posture if mine else _remote_posture).x)
		return PackedVector3Array([tracer_eye_origin()+Vector3.DOWN*0.04,hip,ground+Vector3.UP*0.2])
	return PackedVector3Array()


## Q und E: Oberkörper zur Seite, mit ALT und Ausfallschritt noch weiter. Vor einer Wand ist Schluss.
func _update_tilt(delta: float) -> void:
	var goal := 0.0
	if _movement_enabled() and heist_time_scale>0.0 and not _prone_held and prone<0.3 and _slide_remaining<=0.0 and is_on_floor() and not running and not flying and not noclip \
		and not gear.locked() and not gear.deploying and not gear.dragging() and not is_downed():
		goal = Input.get_axis("lean_left","lean_right")
		if Input.is_action_pressed("lean_far"):
			goal *= 2.0
	if goal!=0.0:
		var turned := Basis(Vector3.UP,_view_yaw)
		var from := global_position+Vector3.UP*(0.60-_eye_drop(_posture,0.0))
		var shift := turned*_lean_shift(goal)
		var way := PhysicsRayQueryParameters3D.create(from,from+shift+shift.normalized()*0.16,1,[get_rid()])
		var wall := get_world_3d().direct_space_state.intersect_ray(way)
		if not wall.is_empty():
			var room := maxf(0.0,from.distance_to(wall.position)-0.16)
			goal = signf(goal)*minf(absf(goal),room/LEAN_REACH if room<LEAN_REACH else 1.0+(room-LEAN_REACH)/LEAN_FAR)
	tilt = move_toward(tilt,goal,delta*(7.0 if absf(goal)<absf(tilt) else 5.5))


func hold_shooting_heading() -> void:
	_shot_facing_time = 0.28


func shot_pose_active() -> bool:
	return third_person and (_shot_facing_time > 0.0 or gear.wants_shot_pose())


func face_service(target: Vector3) -> void:
	var difference := target - global_position
	if Vector2(difference.x, difference.z).length() > 0.02:
		_view_yaw = atan2(-difference.x, -difference.z)
		rotation.y = _view_yaw
	camera.rotation.x = clampf((target - camera.global_position).normalized().y, -0.75, 0.1)
	_sync_cameras()


func set_noclip(enabled: bool) -> String:
	if enabled == noclip:
		return "Noclip: an" if noclip else "Noclip: aus"
	if enabled:
		if health<=0 or car_pose>0.0 or transit_seat.x>=0 or _seat_engaged or field_site.driven_car(multiplayer.get_unique_id())!=null:
			return "Noclip ist verfügbar, sobald du zu Fuß unterwegs bist."
		_noclip_body_mask = collision_mask
		_noclip_camera_mask = camera_arm.collision_mask
		collision_mask = 0
		camera_arm.collision_mask = 0
		_reset_posture()
	else:
		if not _can_stand(_noclip_body_mask):
			return "Noclip bleibt an. Flieg zum Ausschalten aus der Geometrie heraus."
		collision_mask = _noclip_body_mask
		camera_arm.collision_mask = _noclip_camera_mask
	noclip = enabled
	velocity = Vector3.ZERO
	return "Noclip: an" if noclip else "Noclip: aus"


func teleport_on_foot(destination: Vector3) -> void:
	if gear:
		gear.pack_mount()
	global_position = destination
	velocity = Vector3.ZERO
	running = false
	_reset_posture()
	rotation.y = 0.0
	_view_yaw = rotation.y
	camera.rotation.x = spawn_pitch
	_sync_cameras()
	_next_motion_ms = 0
	_last_motion_ms = -1


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		var blend := 1.0 - exp(-18.0 * delta)
		var age := clampf((Time.get_ticks_msec()-_received_motion_ms)*0.001,0.0,MAX_PREDICTION)
		var target := _remote_position+_remote_velocity*age
		global_position = global_position.lerp(target,blend)
		var previous_yaw := rotation.y
		rotation.y = lerp_angle(rotation.y, _remote_yaw, blend)
		if field_site and _remote_seat >= 0.98:
			var peer := get_multiplayer_authority()
			if not is_instance_valid(vehicle) or not vehicle.has_occupant(peer):
				vehicle = field_site.occupied_car(peer)
			if is_instance_valid(vehicle):
				global_position = vehicle.crew_seat_position(vehicle.passenger_seat(peer)) if vehicle.passenger_seat(peer)>0 else vehicle.driver_position()
				rotation.y = vehicle.horizontal_heading()
		var turn_rate := angle_difference(previous_yaw, rotation.y) / delta
		car_pose = lerpf(car_pose, _remote_seat, blend)
		_posture = _posture.lerp(_remote_posture, blend)
		prone = lerpf(prone,_remote_low.x,blend)
		tilt = lerpf(tilt,_remote_low.y,blend)
		model.prone = prone
		model.tilt = tilt
		_water_surface(delta)
		_pose_swim(delta,_remote_pitch,_remote_velocity)
		_car_look_yaw = lerpf(_car_look_yaw, _remote_car_look, blend)
		lean = move_toward(lean,float((_remote_kit & Catalog.AIM_KIT)!=0 and _remote_seat>0.95 and is_instance_valid(vehicle) and vehicle.get("glass")!=null),delta*5.0)
		_action_progress = lerpf(_action_progress, _remote_action_progress, blend)
		model.relaxed = true
		model.limp = _limp_side()
		model.animate(delta, _remote_motion, _remote_grounded, _remote_pitch, _remote_head_yaw, turn_rate, _remote_kit, car_pose, _remote_weapon, _action_progress, _remote_throw_charge,
			_remote_fists, _remote_service, _remote_service_item, _posture, _pose_lean(_car_look_yaw), lean>0.3)
		_pose_heist_extras(delta)
		if at_terminal or (field_site and field_site.get_parent().casino.lounge.seats.has(get_multiplayer_authority())):
			model.stool_pose()
		elif field_site:
			field_site.get_parent().resting.pose_model(self)
		return
	var bar: Node3D = field_site.get_parent().bar
	if heist_time_ends>0.0 and field_site.get_parent().clock.seconds()>=heist_time_ends:
		heist_time_ends = 0.0
		heist_time_scale = 1.0
	if bar.controls(self):
		bar.tick_player(self,delta)
		return
	if health <= 0:
		# Läuft in echter Zeit ab, siehe wake_clock(); sonst dauerte der Tod bei wenig FPS länger als die Blende.
		if _respawn_after > 0.0:
			return
		# Im Fallen gestorben: Sonst holt ihn die Puppe gleich wieder zu sich zurück.
		field_site.get_parent().tumble.cancel()
		health = 100
		_reset_body_health()
		hud.health = 100
		hud.queue_redraw()
		field_site.get_parent().wounds.clean(self)
		# Bis hierher trug die Leiche alles, was man anhatte.
		var remains: Node3D = field_site.get_parent().remains
		remains.begin()
		gear.drop_worn()
		remains.finish(global_position)
		model.set_masked(false)
		var heist_spot: Vector3 = heist_node().respawn_point(self) if heist_node() else Vector3.INF
		if field_site.get_parent().facility.again.restart(self):
			return
		if heist_spot.is_finite() or not field_site.get_parent().starter.wake(self):
			teleport_on_foot(heist_spot if heist_spot.is_finite() else spawn_transform.origin)

	if health>100:
		_fade_overhealth(delta)
	hud.protected_now = invulnerable()
	if tumbling():
		field_site.get_parent().tumble.drive(self,delta)
		return
	if field_site.get_parent().hideout.controls(self):
		field_site.get_parent().hideout.drive(self,delta)
		return
	var heist: Node3D = field_site.get_parent().heist
	if heist and heist.controls(self):
		heist.tick_player(self,delta)
		return
	if is_finite(_heist_heading):
		_heist_heading = INF
		car_pose = 0.0
	var lounge: Node3D = field_site.get_parent().casino.lounge
	if at_terminal or (lounge.seats.has(multiplayer.get_unique_id()) and lounge.near_seat(self)):
		velocity = Vector3.ZERO
		_sync_cameras()
		_render_and_sync(delta,Vector2.ZERO,true,0.0)
		model.stool_pose()
		return
	var transit: Node3D = field_site.get_parent().transit
	var transit_text: String = transit.prompt(self,multiplayer.get_unique_id()) if input_enabled and not field_site.get_parent().train_view else ""
	if transit_text.is_empty() and input_enabled and not field_site.get_parent().train_view:
		transit_text = field_site.get_parent().taxi.prompt(self,multiplayer.get_unique_id())
	if transit_text.is_empty() and input_enabled and field_site and car_pose<=0.0 and not field_site.get_parent().train_view:
		transit_text = field_site.get_parent().home_use.prompt(self)
		if transit_text.is_empty():
			transit_text = field_site.get_parent().power.prompt(self)
		if transit_text.is_empty():
			transit_text = field_site.get_parent().resting.prompt(self)
	_transit_prompt.show_text("[%s] %s" % [Bindings.display_name(&"interact"), transit_text] if not transit_text.is_empty() else "")
	if is_instance_valid(taxi_vehicle):
		_ride_taxi(delta)
		return
	if field_site and field_site.get_parent().execution.active(multiplayer.get_unique_id()):
		field_site.get_parent().execution.drive(self,delta)
		return
	if field_site and field_site.get_parent().intro.showing():
		velocity = Vector3.ZERO
		_sync_cameras()
		_render_and_sync(delta,Vector2.ZERO,true,0.0)
		model.hide()
		return
	if field_site and field_site.get_parent().resting.busy(multiplayer.get_unique_id()):
		field_site.get_parent().resting.drive(self,delta)
		return
	if field_site and field_site.get_parent().vents.acting(multiplayer.get_unique_id()):
		field_site.get_parent().vents.drive(self,delta)
		return
	if field_site and field_site.get_parent().climbing.acting(multiplayer.get_unique_id()):
		field_site.get_parent().climbing.drive(self,delta)
		return
	if field_site and field_site.get_parent().storage.acting(multiplayer.get_unique_id()):
		field_site.get_parent().storage.drive(self,delta)
		return
	if transit_seat.x >= 0:
		_ride_transit(delta, transit.lines[transit_seat.x].car)
		return

	if field_site and (not is_instance_valid(vehicle) or not vehicle.has_occupant(multiplayer.get_unique_id()) and car_pose <= 0.0 and not _seat_engaged):
		vehicle = field_site.occupied_car(multiplayer.get_unique_id())
	if is_instance_valid(vehicle) and (vehicle.has_occupant(multiplayer.get_unique_id()) or car_pose > 0.0 or _seat_engaged):
		_ride(delta, vehicle)
		return
	var axes := Vector2.ZERO
	var jump := false
	var crouch_pressed := false
	var slide_pressed := false
	if heist_time_scale>0.0 and _movement_enabled() and not gear.locked() and not gear.activity_blocks_movement():
		axes = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		jump = Input.is_action_just_pressed("jump") and not leaving_stool
		leaving_stool = false
		crouch_pressed = Input.is_action_just_pressed("crouch")
		slide_pressed = Input.is_action_just_pressed("fly_down")
	_move_local(delta, axes, jump, crouch_pressed, slide_pressed)


## Uhrwerk: Am-Boden-Kriechen und Wiederbeleben (Spritze) über die Figur legen.
func _pose_heist_extras(delta: float) -> void:
	var mission := heist_node()
	if mission and mission.has_method("pose_player"):
		mission.pose_player(self,delta)


## Am Boden (Uhrwerk): nur kriechen, keine Waffen, keine Aktionen.
func is_downed() -> bool:
	var mission := heist_node()
	return mission!=null and mission.has_method("is_downed") and mission.is_downed(get_multiplayer_authority())


func set_godmode(enabled: bool) -> String:
	godmode = enabled
	hud.infinite_ammo = enabled
	hud.queue_redraw()
	return "Godmode an · Unverwundbar und unbegrenzt Munition" if enabled else "Godmode aus"


func wake_clock(delta: float) -> void:
	# In der Anlage wartet der Tod auf die Wahl: nochmal oder zurück (facility/again.gd).
	if field_site.get_parent().facility.again.holds(self):
		_respawn_after = maxf(_respawn_after-delta,0.05)
		return
	# Ein Mitspieler mit Weckruf ist unterwegs: noch etwas liegen bleiben.
	if _respawn_after>0.0 and _respawn_after-delta<=0.4 and _held_dead<field_site.get_parent().stims.WAIT and field_site.get_parent().stims.help_near(self):
		_held_dead += delta
		return
	_respawn_after -= delta


## Wucht und Ort der letzten Kugel, kurz vor apply_damage gesetzt (melee_world.gd, field_site.gd).
var _hit_power := 0
var _hit_at := Vector3.INF
var _hit_from := Vector3.INF


func take_bullet(power: int, at: Vector3, from: Vector3) -> void:
	_hit_power = power
	_hit_at = at
	_hit_from = from


func _hit_wound() -> int:
	if _hit_power<=0 or not _hit_at.is_finite():
		return 0
	return preload("res://county_wounds.gd").fatal(_hit_power,to_local(_hit_at)+Vector3.UP*0.8,_hit_at.distance_to(_hit_from))


## So lange wartet der Tod schon auf Hilfe.
var _held_dead := 0.0


## Weckruf: an Ort und Stelle zurück, ohne Krankenhaus. Was herausgefallen ist, liegt daneben.
func wake_here(amount: int) -> void:
	_respawn_after = 0.0
	_held_dead = 0.0
	_reset_body_health()
	health = amount
	hud.health = amount
	hud.queue_redraw()
	field_site.get_parent().wounds.clean(self)
	field_site.get_parent().wounds.lift()
	if tumbling():
		field_site.get_parent().tumble.reset_session()


func apply_damage(amount: int, source_position: Vector3, caliber: StringName = &"", region: StringName = &"torso") -> void:
	if not is_multiplayer_authority() or godmode or amount <= 0 or health == 0:
		return
	if invulnerable():
		return
	# Am Boden liegend nimmt man keinen weiteren Schaden (man verblutet nur, siehe heist_central).
	if is_downed():
		return
	if field_site:
		amount = maxi(1,roundi(amount*field_site.get_parent().stims.hurt()))
	var protected := roundi(float(amount) * Outfits.protection(gear.outfit[&"vest"], caliber)) if region == &"torso" else 0
	var worn: StringName = gear.outfit[&"vest"]
	if worn!=&"":
		# Die Weste fängt den Rest ab, solange sie hält. Kopf und Beine deckt sie nicht.
		var caught := mini(armor,amount-protected) if region==&"torso" and caliber!=&"" else 0
		armor -= caught
		protected += caught
		hud.armor = armor
		if armor<=0:
			gear.vest_destroyed()
	var loss := mini(health, amount - protected)
	# Uhrwerk-Koop: tödlicher Treffer, aber ein Teammitglied steht noch – man geht zu Boden statt zu sterben.
	var mission := heist_node()
	if loss>=health and loss>0 and mission and mission.has_method("would_down") and mission.would_down(self):
		health = 1
		body_health[region] = maxi(0, int(body_health.get(region,100))-loss)
		hud.health = health
		hud.show_hit(loss, source_position, protected)
		mission.go_down(self)
		return
	# Tutorialkampf im Intro: Ein Lebenspunkt bleibt immer.
	if field_site and field_site.get_parent().intro.phase=="fight":
		loss = mini(loss,health-1)
	if loss>=health and field_site and field_site.get_parent().stims.save_from_death(self):
		hud.show_hit(1, source_position, protected)
		return
	health -= loss
	body_health[region] = maxi(0, int(body_health.get(region,100))-loss)
	if health == 0:
		_respawn_after = DEATH_TIME
		_held_dead = 0.0
		var remains: Node3D = field_site.get_parent().remains
		remains.begin()
		gear.drop_death_items()
		remains.finish(global_position)
		var population = field_site.get_parent().population
		var push := (global_position-source_position).slide(Vector3.UP).normalized()*2.2
		if multiplayer.is_server():
			population.player_down(multiplayer.get_unique_id(),push,_hit_wound(),_hit_at)
		else:
			population.request_player_down.rpc_id(1,push,_hit_wound(),_hit_at)
		if is_instance_valid(vehicle):
			vehicle.request_control(&"incapacitated")
	hud.health = health
	hud.show_hit(loss, source_position, protected)
	take_bullet(0,Vector3.INF,Vector3.INF)


## Überheilung durch Hinrichtungen: bis limit, hält OVERHEALTH_HOLD Sekunden und schwindet dann.
const OVERHEALTH_HOLD := 12.0
var _overhealth_time := 0.0


## Während einer Hinrichtung und kurz danach kommt kein Schaden durch.
func invulnerable() -> bool:
	return field_site!=null and field_site.get_parent().execution.protects(get_multiplayer_authority())


func gain_overhealth(amount: int, limit: int) -> void:
	if health<=0 or is_downed():
		return
	health = mini(limit,health+amount)
	for region in BODY_REGIONS:
		body_health[region] = mini(100,int(body_health.get(region,100))+amount)
	_overhealth_time = OVERHEALTH_HOLD
	hud.health = health
	hud.queue_redraw()
	gear.notice("+%d Gesundheit" % amount)


func _fade_overhealth(delta: float) -> void:
	_overhealth_time -= delta
	if _overhealth_time<=0.0:
		_overhealth_time = 0.8
		health -= 1
		hud.health = health
		hud.queue_redraw()


## Was die getragene Weste noch aushält (outfit_catalog.gd, armor).
var armor := 0


## Knochenbrüche und ein abgerissener Arm. Heilen nur mit Verband oder Erste-Hilfe-Kasten (player_gear.use_medicine).
var broken := {}
var lost_arm := false
var _stump: Array[Node] = []
var _body_sent := 0


func tumbling() -> bool:
	return field_site!=null and field_site.get_parent().tumble.active(get_multiplayer_authority())


func lost_parts() -> int:
	return preload("res://county_gore.gd").ARM[0] if lost_arm else 0


func _limp_side() -> float:
	return 0.0 if broken.is_empty() or not _limps() else -1.0 if broken.has(&"left_leg") else 1.0 if broken.has(&"right_leg") else 0.0


## Eine Sekunde humpeln, eine Sekunde geht es.
func _limps() -> bool:
	return Time.get_ticks_msec()%2000<1000


func break_bone(part: StringName) -> void:
	if godmode or health<=0 or broken.has(part) or part==&"left_arm" and lost_arm:
		return
	broken[part] = true
	body_health[part] = mini(int(body_health.get(part,100)),20)
	Sounds.play_effect(self,&"heist_wire_cut",-2.0,0.6)
	gear.notice("%s gebrochen! Verband mit [%s]" % [BODY_REGIONS[part],Bindings.display_name(&"use_medicine")])
	_share_body()


func lose_arm(push: Vector3) -> void:
	if godmode or health<=0 or lost_arm:
		return
	broken.erase(&"left_arm")
	body_health[&"left_arm"] = 0
	gear.notice("Dein linker Arm ist ab! Erste-Hilfe-Kasten mit [%s]" % Bindings.display_name(&"use_medicine"))
	_set_body(1<<4 | _body_mask(),push)
	_share_body(push)


func treat(item: StringName) -> void:
	if item==&"first_aid":
		broken.clear()
		_reset_body_health()
		health = maxi(health,100)
		gear.notice("Alles wieder dran.")
	else:
		health = maxi(health,mini(100,health+30))
		for part: StringName in broken.keys():
			broken.erase(part)
			gear.notice("%s wieder heil." % BODY_REGIONS[part])
			break
		for region in BODY_REGIONS:
			if not (region==&"left_arm" and lost_arm):
				body_health[region] = mini(100,int(body_health.get(region,100))+30)
	hud.health = health
	hud.queue_redraw()
	_share_body()


func _body_mask() -> int:
	return int(broken.has(&"left_leg")) | int(broken.has(&"right_leg"))<<1 | int(broken.has(&"left_arm"))<<2 | int(broken.has(&"right_arm"))<<3 | int(lost_arm)<<4


func _share_body(push := Vector3.ZERO) -> void:
	hud.injuries = _body_mask()
	hud.queue_redraw()
	_body_sent = Time.get_ticks_msec()
	if not multiplayer.get_peers().is_empty():
		_receive_body.rpc(_body_mask(),push)


@rpc("authority","call_remote","reliable")
func _receive_body(mask: int, push: Vector3) -> void:
	broken.clear()
	for i in 4:
		if mask&(1<<i):
			broken[[&"left_leg",&"right_leg",&"left_arm",&"right_arm"][i]] = true
	_set_body(mask,push if push.is_finite() else Vector3.ZERO)


## Arm an der Figur entfernen oder wieder ansetzen.
func _set_body(mask: int, push: Vector3) -> void:
	const Gore := preload("res://county_gore.gd")
	var gone := (mask&(1<<4))!=0
	if gone==lost_arm:
		return
	lost_arm = gone
	var arm: Node3D = model._arms[0]
	if gone:
		var gore: Node3D = field_site.get_parent().gore
		gore.fling(arm,push+Vector3.UP*2.0)
		gore.death(to_global(Vector3(-0.27,0.42,0)),push,Gore.ARM[0]|2<<8)
		arm.hide()
		var before: Array = model._torso.get_children()
		Gore.shoulder(model._torso,model._torso,arm.position)
		for node in model._torso.get_children():
			if node not in before:
				_stump.append(node)
	else:
		arm.show()
		for node in _stump:
			if is_instance_valid(node):
				node.queue_free()
		_stump.clear()


## Nach dem Sturz: erst hocken, dann von selbst aufstehen.
func stand_up() -> void:
	_crouched = true
	_wants_crouch = false
	_posture.x = 1.0


func _reset_body_health() -> void:
	if not broken.is_empty() or lost_arm:
		broken.clear()
		_set_body(0,Vector3.ZERO)
		if hud:
			_share_body()
	for region in BODY_REGIONS:
		body_health[region] = 100


func set_weapon_slot(slot: int, item_name: String, loaded: int, spare: int, caliber := "") -> void:
	if hud == null or slot < 0 or slot > 1:
		return
	hud.item_names[slot] = item_name if not item_name.is_empty() else "Leer"
	hud.magazine[slot] = maxi(0, loaded)
	hud.reserve[slot] = maxi(0, spare)
	hud.calibers[slot] = caliber
	hud.queue_redraw()


func set_throwables(item_name: String, count: int) -> void:
	if hud == null:
		return
	hud.item_names[2] = item_name if count > 0 else "Leer"
	hud.throwables = maxi(0, count)
	hud.queue_redraw()


func _movement_enabled() -> bool:
	return map_movement or input_enabled and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED


func _move_local(delta: float, axes: Vector2, jump: bool, crouch_pressed := false, slide_pressed := false) -> void:
	if gear.deploying and (not axes.is_zero_approx() or jump or crouch_pressed or slide_pressed):
		gear.pack_mount()
		axes = Vector2.ZERO
		jump = false
	_shot_facing_time = maxf(0.0, _shot_facing_time - delta)
	var previous_yaw := rotation.y
	var direction := _turn_and_move(delta, axes)
	var fell := swimming
	var flight := flying or noclip
	_water_surface(delta)
	if swimming and not fell and velocity.y<-2.5:
		Sounds.play_effect(self,&"splash",clampf(-14.0-velocity.y*1.3,-12.0,3.0),randf_range(0.92,1.08))
	# Bis zum Bauch im Wasser: kein harter Aufprall, aber langsam.
	var wet: bool = not flight and is_instance_valid(_pool) and global_position.y<_pool.global_position.y+_pool.surface+0.63
	var sprinting := not flight and not axes.is_zero_approx() and Input.is_action_pressed("fly_boost")
	_update_posture(delta, direction, crouch_pressed, slide_pressed, sprinting)
	_update_tilt(delta)
	if prone>0.3 or _prone_held:
		sprinting = false
		jump = false
	var limping := broken.has(&"left_leg") or broken.has(&"right_leg")
	var burdened: bool = gear.dragging()
	var stims: Node = field_site.get_parent().stims
	if stims.on(&"stim_pain"):
		limping = false
	if gear.caring() and gear.service_item in [&"bandage",&"first_aid"]:
		# Beim Verbinden geht man weiter, rennt aber nicht.
		sprinting = false
	if limping and not flight:
		sprinting = false
	if burdened:
		sprinting = false
		jump = false
	if jump and is_on_floor() and not _crouched and not is_downed():
		velocity.y = JUMP_SPEED*stims.leap()
	running = sprinting and not _crouched and not wet
	var pace: float = (CROUCH_SPEED if _crouched else RUN_SPEED if running else SPEED)*(field_site.get_parent().facility.horror.slowed() if field_site else 1.0)
	var movement_speed: float = pace*(Outfits.run_multiplier(gear.outfit[&"vest"]) if running else Outfits.movement_multiplier(gear.outfit[&"vest"]))*heist_time_scale*(0.58 if burdened else 1.0)*(0.5 if limping and _limps() else 1.0)*float(field_site.get_parent().gangs.powers.pace())*float(field_site.get_parent().villains.pace())*stims.pace()
	if gear.equipped:
		movement_speed *= float(gear.Catalog.WEIGHT.get(gear.weapon_id,1.0))
	if tilt!=0.0:
		movement_speed = minf(movement_speed,lerpf(SPEED,1.6,minf(1.0,absf(tilt)*0.75)))
	if field_site.get_parent().brawl.mine():
		running = false
		movement_speed = minf(movement_speed,2.6)
	if prone>0.3 or _prone_held:
		# Kriechen, in Schüben mit den Ellbogen.
		_crawl = fposmod(_crawl+direction.length()*delta*4.2,TAU)
		movement_speed = PRONE_SPEED*(field_site.get_parent().vents.pace() if field_site.get_parent().vents.inside(global_position) else 1.0)*(0.72+0.42*sin(_crawl*2.0))*(1.0 if _prone_held and prone>0.8 else 0.35)*heist_time_scale
	if is_downed():
		movement_speed = CRAWL_SPEED
		running = false
		velocity.y = minf(velocity.y,0.0)
	var motion := _slide_heading * _slide_speed if _slide_remaining > 0.0 else direction * movement_speed
	if dash!=Vector3.ZERO:
		motion += dash
		dash = dash.move_toward(Vector3.ZERO,delta*17.0)
	velocity.x = motion.x
	velocity.z = motion.z
	if flight:
		var lift := 0.0
		if _movement_enabled():
			lift = Input.get_action_strength("jump") - Input.get_action_strength("fly_down")
		velocity = (direction + Vector3.UP * lift).limit_length() * 45.0
		if axes.y < 0 and Input.is_action_pressed("fly_boost"):
			velocity *= 4.0
	elif swimming and _leap<=0.0:
		_swim(delta,axes,jump,burdened)
	else:
		if wet:
			velocity.x *= 0.62
			velocity.z *= 0.62
			if jump and is_on_floor() and not _crouched:
				# Aus dem Becken heraus.
				velocity.y = JUMP_SPEED*1.12
		velocity.y -= gravity * delta
	var impact_speed := -velocity.y
	var airborne := not is_on_floor()
	if not airborne and not flight and not wet and velocity.y<=0.0:
		_step_threshold(velocity.slide(Vector3.UP)*delta)
	move_and_slide()
	if airborne and is_on_floor() and stims.on(&"stim_jump"):
		pass
	elif airborne and is_on_floor() and not flight and not wet and impact_speed > 9.5:
		var damage := roundi(pow(impact_speed - 9.5, 1.37) * 2.2)
		apply_damage(damage / 2,global_position, &"", &"left_leg")
		apply_damage(damage - damage / 2,global_position, &"", &"right_leg")
		if randf()<0.12:
			break_bone([&"left_leg",&"right_leg"].pick_random())
		if randf()<0.55:
			field_site.get_parent().tumble.knock(motion*0.9+Vector3.UP*1.2)
	elif not is_on_floor() and not flight and not wet and impact_speed>11.5 and velocity.y<-11.0:
		# So tief fällt niemand auf die Füße.
		field_site.get_parent().tumble.knock(velocity)
	if is_on_wall():
		_slide_remaining = 0.0
	if tumbling():
		return
	var traveled_velocity := get_real_velocity()
	if is_on_floor() and not flight and not swimming:
		if airborne and impact_speed>2.8:
			Sounds.play_effect(self,&"land",-10.0)
			field_site.get_parent().security.footfall(impact_speed>5.0)
		var planar_speed := Vector2(traveled_velocity.x,traveled_velocity.z).length()
		if planar_speed>0.8:
			_step_distance += planar_speed*delta
			var stride := 2.13 if running else 1.75 if _crouched else 1.88
			if _step_distance>=stride:
				_step_distance -= stride
				_step_side = not _step_side
				var cue := &"run" if running else &"walk"
				if not _step_is_on_pavement():
					cue = &"gravel_run" if running else &"gravel_walk"
				Sounds.play_effect(self,cue,-22.0 if _crouched else -9.0 if running else -13.0,randf_range(0.94,1.05))
				if not _crouched:
					field_site.get_parent().security.footfall(running)
		else:
			_step_distance = 0.0
	_feel_steps(delta)

	_track_safe_spot(delta)
	if _fell_out_of_map():
		# Fallnetz: zurück auf den letzten sicheren Boden statt durch die Welt zu fallen.
		teleport_on_foot(_safe_spot+Vector3.UP*0.35)
		gear.notice("Zurückgesetzt – dort ging es aus der Karte.")
	elif not noclip and _pool==null and global_position.y < -8.0 and not field_site.get_parent().bar.contains(global_position) and not field_site.get_parent().undercity.contains(global_position) and not field_site.get_parent().secret.contains(global_position) and not field_site.get_parent().canals.contains(global_position) and not field_site.get_parent().plots.holds(global_position) and not field_site.get_parent().vents.inside(global_position) and not field_site.get_parent().get_node("Landscape").station.permits_depth(global_position):
		global_transform = spawn_transform
		health = 100
		_reset_body_health()
		hud.health = health
		hud.queue_redraw()
		camera.rotation.x = spawn_pitch
		_view_yaw = rotation.y
		velocity = Vector3.ZERO
		_reset_posture()
		traveled_velocity = Vector3.ZERO
		previous_yaw = rotation.y

	if third_person:
		_camera_offset = _camera_offset.lerp(_wanted_offset(), 1.0 - exp(-12.0 * delta))
	_sync_cameras()
	var body_velocity := transform.basis.inverse() * traveled_velocity
	var planar_motion := Vector2(body_velocity.x, body_velocity.z)
	var turn_rate := angle_difference(previous_yaw, rotation.y) / delta
	_show_body()
	_render_and_sync(delta, planar_motion, is_on_floor(), turn_rate)


func _step_threshold(motion: Vector3) -> void:
	if motion.is_zero_approx():
		return
	var contact := KinematicCollision3D.new()
	if not test_move(global_transform,motion,contact) or contact.get_normal().y>=cos(floor_max_angle):
		return
	if not contact.get_collider() is StaticBody3D:
		return
	var raised := global_transform
	var lift := Vector3.UP*0.25
	if test_move(raised,lift):
		return
	raised.origin += lift
	var probe: Vector3 = motion.normalized()*(motion.length()+collider.shape.radius)
	if test_move(raised,probe):
		return
	raised.origin += probe
	var landing := KinematicCollision3D.new()
	if test_move(raised,-lift,landing) and landing.get_normal().y>=cos(floor_max_angle):
		var rise := lift.y+landing.get_travel().y
		if rise>0.001:
			global_position.y += rise+0.001


func _step_is_on_pavement() -> bool:
	var world := field_site.get_parent()
	var site: Node3D = world.city.nearest_building(global_position,0.6)
	var point := Vector2(global_position.x,global_position.z)
	if site or Rect2(field_site.RANGE_CENTER-field_site.RANGE_SIZE/2,field_site.RANGE_SIZE).has_point(point):
		return true
	var roads: Node = world.get_node("Landscape").roads
	var pixel := Vector2i(point.round())+Vector2i.ONE*int(roads.HALF)
	var border := Vector2i(roads.atlas.get_size())-Vector2i.ONE
	var color: Color = roads.atlas.get_pixelv(pixel.clamp(Vector2i.ZERO,border))
	return color.r>0.45 or color.b>0.45


func _water_surface(delta: float) -> void:
	_leap = maxf(0.0,_leap-delta)
	_water_check -= delta
	if not is_instance_valid(_pool) or not _pool.overlaps(global_position):
		_pool = null
		if _water_check <= 0.0:
			_water_check = 0.10
			for water in get_tree().get_nodes_in_group("swimming_pool"):
				if water.overlaps(global_position):
					_pool = water
					break
	if flying or noclip or not is_instance_valid(_pool) or health<=0:
		swimming = false
		head_under = false
		return
	var top: float = _pool.global_position.y+_pool.surface
	var under := top-global_position.y
	swimming = under>(0.0 if swimming and not (is_multiplayer_authority() and is_on_floor()) else 0.34)
	var eyes := tracer_eye_origin().y if is_multiplayer_authority() else global_position.y+0.6
	head_under = eyes<top-0.06


## Frei im Wasser: vorwärts geht es dahin, wohin man schaut, Leertaste hoch, Strg runter. Ohne Eingabe schwebt man, nahe
## der Oberfläche treibt man nach oben.
func _swim(delta: float, axes: Vector2, jump: bool, burdened: bool) -> void:
	_wants_crouch = false
	_slide_remaining = 0.0
	var under: float = _pool.global_position.y+_pool.surface-global_position.y
	var pitch := camera.rotation.x
	var at_top := under<0.75
	if at_top and pitch>-0.5:
		pitch = 0.0
	var lift := Input.get_action_strength("jump")-Input.get_action_strength("fly_down") if _movement_enabled() else 0.0
	var wish := Basis(Vector3.UP,_view_yaw)*Basis(Vector3.RIGHT,pitch)*Vector3(axes.x,0,axes.y)+Vector3.UP*lift
	swim_fast = _movement_enabled() and Input.is_action_pressed("fly_boost") and wish.length()>0.3
	var goal := wish.limit_length()*(4.4 if swim_fast else 2.8)*(0.5 if burdened or broken.has(&"left_leg") or broken.has(&"right_leg") else 1.0)*heist_time_scale
	var floating := (under-0.45)*2.4+0.10*sin(Time.get_ticks_msec()*0.0021)
	if absf(lift)<0.1 and absf(goal.y)<0.3 and under<1.4:
		goal.y = clampf(floating,-1.0,1.3)
	elif goal.y>0.0:
		goal.y = minf(goal.y,maxf(0.0,(under-0.32)*6.0))
	velocity = velocity.lerp(goal,1.0-exp(-4.2*delta))
	if jump and at_top:
		# Am Rand hochstemmen, sonst nur ein kleiner Satz aus dem Wasser.
		var ahead := Basis(Vector3.UP,_view_yaw)*Vector3.FORWARD*0.55
		var ledge := test_move(global_transform,ahead)
		velocity.y = 6.5 if ledge else 3.2
		_leap = 0.75 if ledge else 0.28
		Sounds.play_effect(self,&"splash",-12.0,1.25)
	if velocity.length()>1.2 and (not at_top or axes!=Vector2.ZERO):
		_stroke += delta*(1.5 if swim_fast else 1.0)
		if _stroke>1.35:
			_stroke = 0.0
			Sounds.play_effect(self,&"stroke",-15.0,randf_range(0.9,1.1))


var _stroke := 0.0


## Figur waagerecht legen, je schneller desto flacher; für eigene und fremde Spieler gleich.
func _pose_swim(delta: float, pitch: float, drift: Vector3) -> void:
	_swim_pose = move_toward(_swim_pose,float(swimming),delta*3.0)
	model.swim = _swim_pose
	if _swim_pose>0.0:
		var flat := drift.slide(Vector3.UP).length()
		var steep := clampf(atan2(drift.y,maxf(flat,0.4)),-1.2,1.2) if drift.length()>0.6 else 0.0
		model.swim_aim = lerpf(model.swim_aim,steep,1.0-exp(-5.0*delta))
		model.swim_speed = lerpf(model.swim_speed,clampf(drift.length()/2.6,0.0,1.5) if flat>0.5 or absf(drift.y)>1.6 else 0.0,1.0-exp(-5.0*delta))


func _update_posture(delta: float, direction: Vector3, crouch_pressed: bool, slide_pressed: bool, sprinting: bool) -> void:
	_slide_remaining = maxf(0.0, _slide_remaining - delta)
	_slide_cooldown = maxf(0.0, _slide_cooldown - delta)
	if flying or noclip:
		_wants_crouch = false
		_slide_remaining = 0.0
	elif sprinting and not _prone_held:
		_wants_crouch = false
	elif crouch_pressed:
		_wants_crouch = not _wants_crouch
	_update_duck(delta,slide_pressed,sprinting)
	if slide_pressed and sprinting and _pool==null and not _prone_held and not (flying or noclip) and _slide_cooldown <= 0.0 and is_on_floor() and not direction.is_zero_approx():
		var horizontal := Vector3(velocity.x, 0.0, velocity.z)
		_slide_heading = horizontal.normalized() if horizontal.length() > 2.0 and horizontal.dot(direction) > 0.0 else direction.normalized()
		_slide_remaining = SLIDE_DURATION
		_slide_cooldown = SLIDE_DURATION + 0.26
		_slide_speed = (11.4 if sprinting else 8.65) * Outfits.movement_multiplier(gear.outfit[&"vest"])
	elif _slide_remaining > 0.0:
		_slide_speed = move_toward(_slide_speed, CROUCH_SPEED, 10.1 * delta)
	var sliding := _slide_remaining > 0.0
	prone = move_toward(prone,float(_prone_held),delta*(3.4 if _prone_held else 3.0))
	if not noclip and (_wants_crouch or sliding or gear.deploying or _prone_held or prone>0.0):
		_set_collider_crouched(true)
	elif _crouched and _can_stand():
		_set_collider_crouched(false)
	_posture.x = move_toward(_posture.x, float(_crouched), 8.0 * delta)
	_posture.y = move_toward(_posture.y, float(sliding), 10.0 * delta)


## Strg: antippen duckt (und richtet wieder auf), halten legt einen hin. Beim Loslassen hockt man wieder.
func _update_duck(delta: float, pressed: bool, sprinting: bool) -> void:
	if field_site.get_parent().vents.inside(global_position):
		field_site.get_parent().vents.hold(self)
		return
	var low := flying or noclip or swimming or is_downed() or gear.dragging() or gear.deploying
	if low or not _movement_enabled():
		_duck_time = -1.0
		_prone_held = false
		return
	if pressed and is_on_floor():
		_duck_time = 0.0
		_duck_was_low = _wants_crouch
		if not sprinting:
			_wants_crouch = true
	if _duck_time<0.0:
		return
	if Input.is_action_pressed("fly_down"):
		_duck_time += delta
		if _duck_time>=PRONE_HOLD and not _prone_held and _slide_remaining<=0.0 and absf(tilt)<0.1 and Input.get_axis("lean_left","lean_right")==0.0 and not Input.is_action_pressed("lean_far") and is_on_floor():
			_prone_held = true
			_wants_crouch = true
			_prone_heading = _view_yaw
			rotation.y = _view_yaw
			Sounds.play_effect(self,&"land",-19.0,0.8)
		return
	if not _prone_held and _duck_was_low and _duck_time<PRONE_HOLD:
		_wants_crouch = false
	_prone_held = false
	_duck_time = -1.0


func _can_stand(mask := -1) -> bool:
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = _standing_capsule
	clearance.collision_mask = collision_mask if mask<0 else mask
	clearance.exclude = [get_rid()]
	clearance.transform = Transform3D(global_basis, to_global(_capsule_offset) + Vector3.UP * 0.035)
	return get_world_3d().direct_space_state.intersect_shape(clearance, 1).is_empty()


func _set_collider_crouched(active: bool) -> void:
	if active == _crouched:
		return
	var capsule := collider.shape as CapsuleShape3D
	capsule.height = CROUCH_HEIGHT if active else _standing_capsule.height
	collider.position = _capsule_offset + Vector3.UP * (capsule.height - _standing_capsule.height) * 0.5
	_crouched = active


## In der Lüftung liegt der Körper flach, sonst stößt der Kopf an die Kante über dem Anfang einer Rampe.
func flatten(active: bool) -> void:
	var capsule := collider.shape as CapsuleShape3D
	var height := capsule.radius*2.0+0.02 if active else CROUCH_HEIGHT if _crouched else _standing_capsule.height
	if is_equal_approx(capsule.height,height):
		return
	capsule.height = height
	collider.position = _capsule_offset+Vector3.UP*(height-_standing_capsule.height)*0.5


func _reset_posture() -> void:
	_wants_crouch = false
	_slide_remaining = 0.0
	_slide_cooldown = 0.0
	_slide_speed = 0.0
	_posture = Vector2.ZERO
	_prone_held = false
	_duck_time = -1.0
	prone = 0.0
	tilt = 0.0
	_set_collider_crouched(false)


## Figur auf den Fensterrahmen setzen. Den halben Blick dreht die Hüfte, den Rest der Oberkörper.
func _pose_lean(look: float) -> float:
	var out := smoothstep(0.0,1.0,lean)
	if out<=0.0 and model.position==Vector3.ZERO:
		return look
	var side := 0.0
	if out>0.0 and is_instance_valid(vehicle):
		side = _lean_side()
		var cabin: AABB = vehicle.cabin_box()
		var seat: Vector3 = vehicle.to_local(vehicle.crew_seat_position(_passenger_seat_of()))
		model.position = Vector3(side*(cabin.end.x-0.43+0.06),maxf(0.0,cabin.position.y+0.10-seat.y+0.18),0)*out
	else:
		model.position = Vector3.ZERO
	model.rotation = Vector3(0,look*0.45*out,-side*0.14*out)
	return look*lerpf(1.0,0.64,out)


func _render_and_sync(delta: float, planar_motion: Vector2, grounded: bool, turn_rate: float) -> void:
	gear.update_gear(delta, planar_motion.length(), grounded)
	var kit := int(gear.equipped and gear.held_item == &"" and (car_pose < 0.03 or lean>0.3))
	match gear.rig.action:
		&"pickup": kit |= 2
		&"reload": kit |= 4
		&"reload_shell": kit |= 4
		&"inspect": kit |= 8
	if gear.wants_aim() or shot_pose_active() or field_site.get_parent().execution.aims(get_multiplayer_authority()):
		kit |= Catalog.AIM_KIT
	if gear.deploying:
		kit |= Catalog.DEPLOY_KIT
	kit |= Catalog.encode_parts(gear.attachments) << 4
	if phone_lit():
		kit |= Catalog.PHONE_KIT
	elif lamp_lit():
		kit |= Catalog.LIGHT_KIT
	if _body_mask()!=0 and Time.get_ticks_msec()-_body_sent>6000:
		_share_body()
	model.relaxed = true
	model.limp = _limp_side()
	_pose_swim(delta,camera.rotation.x,velocity)
	model.prone = prone
	model.tilt = tilt
	var progress := gear.rig.action_progress()
	var interaction: Vector2 = gear.activity_pose()
	var tool: StringName = gear.activity_tool()
	if at_terminal:
		kit = 0
		interaction = Vector2(fposmod(Time.get_ticks_msec()*0.00055,1.0),-4)
		tool = &""
	var paint: Dictionary = gear.finish(gear.weapon_id)
	model.set_finish(paint)
	gear.rig.soak(model.soaked)
	_share_finish(paint)
	model.quick = shot_pose_active()
	model.animate(delta, planar_motion, grounded, camera.rotation.x, _head_yaw(), turn_rate, kit, car_pose, gear.weapon_id, progress, gear.throw_charge,
		gear.fists.pose,interaction,tool,_posture,_pose_lean(_car_look_yaw) if car_pose>0.0 else 0.0,lean>0.3)
	_pose_heist_extras(delta)
	gear.fire_after_pose()
	var targets: PackedInt32Array = field_site.get_parent().motion_targets()
	if targets.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now>=_next_motion_ms:
		_next_motion_ms = now+SYNC_INTERVAL_MS
		var elapsed := (now-_last_motion_ms)*0.001
		var travel := global_position-_sent_position
		var world_velocity := Vector3.ZERO
		if _last_motion_ms>=0 and elapsed<0.25 and travel.length_squared()<16.0:
			world_velocity = travel/elapsed
		_sent_position = global_position
		_last_motion_ms = now
		var connected := multiplayer.get_peers()
		for target_peer in targets:
			if target_peer in connected:
				_receive_motion.rpc_id(target_peer,global_position,world_velocity, rotation.y, camera.rotation.x, _head_yaw(), planar_motion, grounded, kit,
					car_pose, gear.weapon_id, Outfits.encode(gear.outfit), gear.held_item, progress, gear.throw_charge,
					gear.fists.pose,interaction,tool,Vector4(_posture.x,_posture.y,prone,tilt),_car_look_yaw if car_pose>0.0 else 0.0,at_terminal)


var _remote_dyes := {}


## Umgefärbte Kleidung an die anderen schicken, nur wenn sich etwas ändert.
func share_dyes() -> void:
	if not multiplayer.get_peers().is_empty():
		_receive_dyes.rpc(gear.dyes)


@rpc("authority","call_remote","reliable")
func _receive_dyes(colors: Dictionary) -> void:
	_remote_dyes = preload("res://crew_coat.gd").clean(colors)
	if _remote_outfit>=0:
		model.set_outfit(Outfits.decode(_remote_outfit),_remote_dyes)


var _shared_finish := {}
var _finish_sent := -10000


## Die Lackierung der Waffe in der Hand geht nur bei Änderung an die anderen, dazu alle paar Sekunden für Nachzügler.
func _share_finish(paint: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if paint==_shared_finish and (paint.is_empty() or now-_finish_sent<5000):
		return
	_shared_finish = paint
	_finish_sent = now
	if not multiplayer.get_peers().is_empty():
		_receive_finish.rpc(paint)


@rpc("authority","call_remote","reliable")
func _receive_finish(paint: Dictionary) -> void:
	model.set_finish(preload("res://paint_kit.gd").clean(paint,512))


func raise_phone(active: bool) -> void:
	if active==phone_raised:
		return
	phone_raised = active
	if active:
		_phone_was_third = third_person
		_set_third_person(false)
		camera.fov = 52.0
	else:
		camera.fov = Catalog.BASE_FOV
		_set_third_person(_phone_was_third)


func set_taxi_seat(car: Node3D, exit_at: Vector3) -> void:
	taxi_vehicle = car
	collider.set_deferred("disabled",is_instance_valid(car))
	car_pose = 1.0 if is_instance_valid(car) else 0.0
	if is_instance_valid(car):
		gear.pack_mount()
		_reset_posture()
		_transit_heading = INF
	elif exit_at.is_finite():
		teleport_on_foot(exit_at)


func _ride_taxi(delta: float) -> void:
	var previous_yaw := rotation.y
	var heading: float = taxi_vehicle.horizontal_heading()
	if is_finite(_transit_heading):
		_view_yaw += angle_difference(_transit_heading,heading)
	else:
		_view_yaw = heading
	_transit_heading = heading
	rotation.y = heading
	global_position = taxi_vehicle.to_global(Vector3(0.42,0.77,0.85))
	_follow_vehicle(taxi_vehicle, delta)
	velocity = Vector3.ZERO
	running = false
	_shot_facing_time = 0.0
	_sync_cameras()
	_render_and_sync(delta,Vector2.ZERO,true,angle_difference(previous_yaw,rotation.y)/delta)


func set_transit_seat(assignment: Vector2i, exit_at: Vector3) -> void:
	transit_seat = assignment
	collider.set_deferred("disabled", assignment.x >= 0)
	if assignment.x >= 0:
		gear.pack_mount()
		_reset_posture()
		_transit_heading = INF
	elif exit_at.is_finite():
		teleport_on_foot(exit_at)
	car_pose = 1.0 if assignment.x >= 0 else 0.0


var _safe_spot := Vector3.INF
var _safe_timer := 0.0


## Merkt sich regelmäßig eine Stelle mit festem Boden unter den Füßen.
func _track_safe_spot(delta: float) -> void:
	_safe_timer -= delta
	if _safe_timer>0.0 or noclip or flying or not is_on_floor() or car_pose>0.03 or transit_seat.x>=0:
		return
	_safe_timer = 0.4
	var floor_body := get_last_slide_collision().get_collider() if get_slide_collision_count()>0 else null
	if floor_body is RigidBody3D or floor_body is CharacterBody3D:
		return
	_safe_spot = global_position


## Deutlich unter dem Gelände und im freien Fall, außerhalb von Bar und Bahntunnel.
func _fell_out_of_map() -> bool:
	if noclip or flying or _pool!=null or not _safe_spot.is_finite() or velocity.y>-6.0:
		return false
	var world: Node = field_site.get_parent()
	if world.bar.contains(global_position) or world.vents.inside(global_position) or world.plots.holds(global_position):
		return false
	var land: Node = world.get_node("Landscape")
	if land.station.permits_depth(global_position):
		return false
	return global_position.y<land._ground_y(global_position.x,global_position.z)-9.0


func heist_node() -> Node3D:
	var world: Node = field_site.get_parent() if field_site else null
	return world.heist if world and world.get("heist") else null


## Sitz im Missionsvan: Körper folgt dem Van, der Blick bleibt frei (wie in der Bahn).
func ride_heist_seat(delta: float, at: Vector3, heading: float) -> void:
	var previous_yaw := rotation.y
	if is_finite(_heist_heading):
		_view_yaw += angle_difference(_heist_heading, heading)
	else:
		_view_yaw = heading
	_heist_heading = heading
	rotation.y = heading
	car_pose = 1.0
	global_position = at
	velocity = Vector3.ZERO
	running = false
	_shot_facing_time = 0.0
	_sync_cameras()
	_render_and_sync(delta, Vector2.ZERO, true, angle_difference(previous_yaw, rotation.y) / maxf(delta, 0.001))


func _ride_transit(delta: float, car: Node3D) -> void:
	var previous_yaw := rotation.y
	var heading: float = car.seat_heading(transit_seat.y)
	if is_finite(_transit_heading):
		_view_yaw += angle_difference(_transit_heading, heading)
	else:
		_view_yaw = heading
	_transit_heading = heading
	rotation.y = heading
	global_position = car.seat(transit_seat.y)
	velocity = Vector3.ZERO
	running = false
	_shot_facing_time = 0.0
	_sync_cameras()
	_render_and_sync(delta, Vector2.ZERO, true, angle_difference(previous_yaw, rotation.y) / delta)


func _ride(delta: float, car: Car) -> void:
	var seated := car.has_occupant(multiplayer.get_unique_id())
	if seated:
		_passenger_seat = car.passenger_seat(multiplayer.get_unique_id())
	var previous_yaw := rotation.y
	var car_heading := car.horizontal_heading()
	if seated != _seat_engaged:
		_seat_engaged = seated
		_seat_elapsed = 0.0
		_seat_origin = global_position
		if seated:
			_seat_was_third = third_person
			if _car_view>=0:
				_set_third_person(_car_view==1)
			_car_look_yaw = 0.0
			_seat_pitch = spawn_pitch
			_reset_posture()
			collider.disabled = true
	_seat_elapsed = minf(_seat_elapsed + delta / Car.DOOR_TIME, 1.0)
	var blend := smoothstep(0.0, 1.0, _seat_elapsed)
	var endpoint := car.driver_position() if seated else car.exit_position()
	if _passenger_seat>0:
		endpoint = car.crew_seat_position(_passenger_seat) if seated else car.passenger_exit_position(_passenger_seat)
	if _seat_elapsed < 1.0:
		var waypoint := car.passenger_door_position() if _passenger_seat>0 else car.door_position()
		var entering_door := _seat_origin.lerp(waypoint, blend)
		var leaving_door := waypoint.lerp(endpoint, blend)
		global_position = entering_door.lerp(leaving_door, blend)
	else:
		global_position = endpoint
	car_pose = blend if seated else 1.0 - blend
	rotation.y = lerp_angle(rotation.y, car_heading, 1.0 - exp(-10.0 * delta)) if _seat_elapsed < 1.0 else car_heading
	_follow_vehicle(car, delta)
	if seated and _seat_elapsed < 1.0:
		_car_look_yaw = lerpf(_car_look_yaw, 0.0, 1.0 - exp(-7.0 * delta))
		camera.rotation.x = lerpf(camera.rotation.x, spawn_pitch, 1.0 - exp(-6.0 * delta))
	_view_yaw = car_heading + _car_look_yaw
	if seated and _passenger_seat==0:
		var control := Vector3.ZERO
		if _movement_enabled() and _seat_elapsed >= 1.0:
			var axes := Input.get_vector("vehicle_left","vehicle_right","vehicle_forward","vehicle_reverse")
			var vertical := Input.get_axis("fly_down","jump") if car.is_in_group("player_helicopter") else Input.get_action_strength("vehicle_brake")
			control = Vector3(axes.x,-axes.y,vertical)
			if car.is_in_group("player_fighter"):
				var turn := float(Input.is_physical_key_pressed(KEY_L))-float(Input.is_physical_key_pressed(KEY_J))
				var pitch := float(Input.is_physical_key_pressed(KEY_K))-float(Input.is_physical_key_pressed(KEY_I))
				control = Vector3(turn,Input.get_action_strength("vehicle_forward"),pitch)
		if _movement_enabled() and not car.is_in_group("player_helicopter") and not car.is_in_group("player_fighter") and not car.is_in_group("player_tank"):
			control = field_site.get_parent().waypoints.controls(car,control)
		car.submit_controls(control)
	elif not seated and _seat_elapsed >= 1.0:
		camera.rotation = Vector3(_seat_pitch,0,0)
		collider.disabled = false
		_set_third_person(_seat_was_third)
	running = false
	_shot_facing_time = 0.0
	velocity = Vector3.ZERO
	_update_lean(delta)
	_sync_cameras()
	_render_and_sync(delta, Vector2.ZERO, true, angle_difference(previous_yaw, rotation.y) / delta)


func _turn_and_move(delta: float, axes: Vector2) -> Vector3:
	var turn_step := BODY_TURN_SPEED * delta
	var desired := Basis(Vector3.UP, _view_yaw) * Vector3(axes.x, 0.0, axes.y)
	var firing := shot_pose_active()
	if _prone_held or prone>0.35:
		rotation.y = _prone_heading
		return Basis(Vector3.UP,_prone_heading)*Vector3(axes.x*0.6,0.0,axes.y)
	if gear.wants_aim() or firing or gear.dragging() or tilt!=0.0:
		rotation.y = rotate_toward(rotation.y, _view_yaw, turn_step * (3.4 if firing else 2.0))
		return desired
	if axes.is_zero_approx():
		var excess_yaw := angle_difference(rotation.y, _view_yaw) - _head_yaw()
		rotation.y += clampf(excess_yaw, -turn_step, turn_step)
		return Vector3.ZERO

	var heading := atan2(-desired.x, -desired.z)
	var turn_error := absf(angle_difference(rotation.y, heading))
	var eased_step := turn_error * (1.0 - exp(-18.0 * delta))
	rotation.y = rotate_toward(rotation.y, heading, minf(turn_step, eased_step))
	return desired


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_motion(placement: Vector3, world_velocity: Vector3, yaw: float, pitch: float, head_yaw: float, motion: Vector2,
		grounded: bool, kit: int, seat: float, weapon: StringName, outfit: int, carried: StringName, progress: float, charge: float,
		fists: Vector3, service: Vector2, part: StringName, posture: Vector4, car_look: float, seated_at_pc: bool) -> void:
	at_terminal = seated_at_pc
	_received_motion_ms = Time.get_ticks_msec()
	_remote_velocity = world_velocity.limit_length(180.0) if world_velocity.is_finite() else Vector3.ZERO
	_remote_position = placement
	_remote_yaw = yaw
	_remote_pitch = pitch
	_remote_head_yaw = clampf(head_yaw, -HEAD_YAW_LIMIT, HEAD_YAW_LIMIT)
	_remote_motion = motion
	_remote_grounded = grounded
	_remote_action_progress = clampf(progress, 0.0, 1.0)
	if (_remote_kit & 14) != (kit & 14):
		_action_progress = _remote_action_progress
	_remote_kit = kit
	_remote_throw_charge = clampf(charge, -1.0, 1.0)
	_remote_fists = fists.clamp(Vector3(-1, -1, 0), Vector3(1, 3.0, 4)) if fists.is_finite() else Vector3.ZERO
	_remote_service = service.clamp(Vector2(-1, -34), Vector2(1, 6)) if service.is_finite() else Vector2(-1, 0)
	_remote_service_item = part
	posture = posture if posture.is_finite() else Vector4.ZERO
	_remote_posture = Vector2(posture.x,posture.y).clamp(Vector2.ZERO, Vector2.ONE)
	_remote_low = Vector2(clampf(posture.z,0.0,1.0),clampf(posture.w,-2.0,2.0))
	_remote_car_look = clampf(car_look, -PI, PI) if is_finite(car_look) else 0.0
	_remote_weapon = weapon
	_remote_seat = clampf(seat, 0.0, 1.0)
	if _remote_outfit != outfit:
		_remote_outfit = outfit
		model.set_outfit(Outfits.decode(outfit),_remote_dyes)
	model.set_carried_item(carried)
	if global_position.distance_squared_to(placement) > 16.0:
		global_position = placement
		rotation.y = yaw
