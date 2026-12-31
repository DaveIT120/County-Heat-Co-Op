extends CharacterBody3D

const Resident := preload("res://city_resident.gd")

const Props := preload("res://prop_mesh.gd")
const SimLod := preload("res://sim_lod.gd")
const Sounds := preload("res://field_audio.gd")
const Items := preload("res://item_models.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const DamageEffect := preload("res://car_damage_effect.gd")
const Wheel := preload("res://car_wheel.gd")
const WHEEL_NAMES := ["Vorne links", "Hinten links", "Vorne rechts", "Hinten rechts"]
const DOOR_TIME := 0.88
const STATIONS := ["RADIO OFF", "88.4 · MEADOW FM", "97.1 · NIGHT DRIVE"]
const MAX_SPEED := 22.0
const REVERSE_SPEED := 6.0
const GRAVITY := 16.0
const WHEEL_HEIGHT := 0.35
const TRACTION_LIMIT := deg_to_rad(38.0)
const STEP_HEIGHT := 0.30

var trunk := preload("res://car_trunk.gd").new()
var glovebox := preload("res://car_trunk.gd").new()
## Ausbaustufe von Kofferraum (x) und Handschuhfach (y), 1 bis 5.
var storage_level := Vector2i.ONE
var driver_id := 0
var passenger_id := 0
var rear_id := 0
var _passenger_door_time := 0.0
var _passenger_door: Node3D
var engine_on := false
var headlights_on := false
var station := 0
var speed := 0.0
var brake_lights := false
var hood_open := false
var fuel := 100.0
# Body, engine, ignition, fuel line.
var condition := Vector4(100, 100, 100, 100):
	set(value):
		# Im Straßenrennen geht nichts kaputt, egal woher der Schaden kommt.
		condition = condition.max(value) if race_safe else value
## Fährt gerade ein Straßenrennen mit (street_race.gd), auf jedem Rechner gesetzt.
var race_safe := false
var tire_health: float:
	get:
		var total := 0.0
		for wheel in wheel_entities:
			total += wheel.health
		return total / 4.0
var wheel_entities: Array[Wheel] = []
var installed_parts := VehicleParts.DEFAULTS.duplicate()
var burning := false
var wrecked := false
var despawned := false
var _wreck_serial := 0
var _drift_bonus := 0.0
var _durability := 0.0
var _burn_sync := 0.0
var _damage_fx: DamageEffect
var _paint: StandardMaterial3D
var body_color := Color("#466256")
## Eigene Farben einzelner Bereiche: {Bereich: Farbe}, siehe paint_kit.gd.
var paint_job := {}
var _zone_skins := {}
## Anbauteile aus der Mod-Garage: {Platz: Teil}, siehe car_mods.gd.
var mods := {}
const Mods := preload("res://car_mods.gd")
var _mod_rig: Node3D
## Ein Mechaniker arbeitet gerade am Wagen (workshop_service.gd): niemand steigt ein.
var in_service := false
var civilian_style := ""
const CivilianBody := preload("res://civilian_car_body.gd")
const Kit := preload("res://paint_kit.gd")
var _civilian_shell: MeshInstance3D
var _engine_display: Node3D
var _faded_paint: StandardMaterial3D
var traffic_mode := false
var traffic_driver: Node3D
var player_owned := false
var needs_hotwire := false
var _controls := Vector3.ZERO
var _control_age := 1.0
var _door_time := 0.0
var _network_tick := 0.0
var _remote_transform: Transform3D
var _initial_transform: Transform3D
var _heading := 0.0
var _ground_normal := Vector3.UP
var _contact_count := 0
var _suspension := Vector4.ZERO
var _suspension_target := Vector4.ZERO
var _side_speed := 0.0
## Driftwinkel im Bogenmaß, auf allen Rechnern gleich. Rauch, Spuren und Quietschen kommen daraus.
var slip := 0.0
var _drifting := false
## Am Start eines Rennens: Der Wagen bleibt stehen, bis es losgeht.
var race_hold := false
## Drehung nach einem PIT-Manöver (police_moves.gd), Bogenmaß je Sekunde. Gegenlenken baut sie schneller ab.
var pit_spin := 0.0
var _rebound_time := 0.0
var _hood: Node3D
var _condition_display: Label3D
var _service_pending: StringName
var _driver_door: Node3D
var _steering: Node3D
var _driver_hands: Node3D
var _driver_arms: Node3D
var _hand_skin: StandardMaterial3D
var _arm_skin: StandardMaterial3D
var _driver_figure: Node3D
var _display: Label3D
var _instruments: Label3D
var _wheels: Array[Node3D] = []
var _head_skins: Array[StandardMaterial3D] = []
var _tail_skins: Array[StandardMaterial3D] = []
var _radio: AudioStreamPlayer3D
var _engine: AudioStreamPlayer3D
var _last_audio_position := Vector3.INF
var _traffic_audio_speed := 0.0
var _latch: AudioStreamPlayer3D
var _blast_audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("county_vehicle")
	collision_mask |= 16
	trunk.name = "Trunk"
	add_child(trunk)
	glovebox.name = "Glovebox"
	glovebox.cabin = true
	add_child(glovebox)
	Props.area(self, Vector3(0.57, 0.27, 0.25), Vector3(0.43, 0.98, -0.44), &"car_glovebox")
	Props.area(self,Vector3(1.65,0.65,0.69),cargo_position(),&"car_trunk")
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(58.0)
	_initial_transform = global_transform
	_remote_transform = global_transform
	_heading = horizontal_heading()
	_build()
	_damage_fx = DamageEffect.new()
	_damage_fx.position = Vector3(0, 0.93, -1.32)
	add_child(_damage_fx)
	_refresh_dashboard()


func _build() -> void:
	var paint := Props.material(body_color.to_html(), 0.40, 0.29)
	_paint = paint
	var faded_paint := Props.material(body_color.lightened(0.13).to_html(), 0.32, 0.42)
	_faded_paint = faded_paint
	var hood_paint := _zone_skin(Kit.Zone.HOOD,paint)
	var hood_faded := _zone_skin(Kit.Zone.HOOD,faded_paint)
	var roof_paint := _zone_skin(Kit.Zone.ROOF,paint)
	var rubber := Props.material("#202226")
	var trim := Props.material("#232d30", 0.23)
	var steel := Props.material("#92978d", 0.66, 0.36)
	var supercar := civilian_style=="supercar"
	var low_cockpit := supercar or civilian_style=="sport"
	var large := civilian_style=="bigvan"
	var vinyl := Props.material("#333338" if supercar else "#615b4d")
	Props.box(self, Vector3(0.52, 0.19, 0.028), Vector3(0.43, 0.98, -0.425), trim)
	Props.box(self, Vector3(0.12, 0.023, 0.022), Vector3(0.43, 1.025, -0.40), steel)
	if large:
		Props.solid_box(self,Vector3(2.20,0.69,5.17),Vector3(0,0.68,0.38))
		Props.solid_box(self,Vector3(2.19,1.51,2.53),Vector3(0,1.76,1.66))
		Props.solid_box(self,Vector3(1.98,1.05,1.52),Vector3(0,1.55,-0.54))
	else:
		Props.solid_box(self,Vector3(1.70,0.47,3.65),Vector3(0,0.47,0))
	Props.solid_box(self, Vector3(1.71, 0.14, 2.85), Vector3(0, 0.07, 0))
	if civilian_style.is_empty():
		_shell_skin = Props.material("#ffffff",0.40,0.29)
		_shell_skin.vertex_color_use_as_albedo = true
		_shell_skin.vertex_color_is_srgb = true
		_civilian_shell = Props.piece(self,CivilianBody.mesh_for("",body_color),Vector3.ZERO,_shell_skin)
		_civilian_shell.name = "CivilianBody"
	else:
		_civilian_shell = Props.piece(self,CivilianBody.mesh_for(civilian_style,body_color),Vector3.ZERO,CivilianBody.material())
		_civilian_shell.name = "CivilianBody"
		var windows := Props.piece(self,CivilianBody.glass_mesh_for(civilian_style),Vector3.ZERO,CivilianBody.glass_material())
		windows.name = "CivilianGlass"
		windows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Props.box(self,Vector3(1.58,0.09,1.78),Vector3(0,0.61,0.30),trim)
		Props.box(self,Vector3(1.55,0.27,0.13),Vector3(0,0.74,-0.59),trim)
		var dashboard := Props.box(self,Vector3(1.52,0.18,0.28),Vector3(0,0.87 if low_cockpit else 0.95,-0.57),trim)
		dashboard.rotation.x = -0.10
		for side in [-1,1]:
			Props.box(self,Vector3(0.13,0.24,0.26),Vector3(side*0.81,0.75,-0.67),trim)
		if civilian_style=="supercar":
			Props.box(self,Vector3(1.54,0.29,0.10),Vector3(0,0.78,0.64),trim)
	if CivilianBody.NOSES.has(civilian_style):
		_hood = Props.pivot(self,CivilianBody.hood_hinge(civilian_style))
		Props.piece(_hood,CivilianBody.hood_mesh(civilian_style),Vector3.ZERO,hood_paint)
	else:
		_hood = Props.pivot(self,Vector3(0,0.86,-0.69))
		var hood_panel := Props.box(_hood,Vector3(1.76,0.06,1.25),Vector3(0,0,-0.62),hood_faded)
		if not civilian_style.is_empty():
			hood_panel.position.y = 0.03
			hood_panel.rotation.x = -0.10
	_engine_display = Props.pivot(self,Vector3.ZERO)
	_engine_display.visible = not CivilianBody.NOSES.has(civilian_style)
	var engine := Props.pivot(_engine_display, Vector3(0.0, 0.62, -1.26))
	engine.scale = Vector3.ONE * 1.4
	Items.build(engine, &"engine_block")
	var hose := Props.pivot(_engine_display, Vector3(-0.49, 0.73, -1.37))
	Items.build(hose, &"fuel_line")
	var spark := Props.pivot(_engine_display, Vector3(0.47, 0.73, -1.29))
	Items.build(spark, &"spark_plug")
	Props.area(self, Vector3(1.32, 0.32, 1.0), Vector3(0, 0.97, -1.38), &"car_hood")
	_condition_display = _dashboard_label(Vector3(0, 2.19, -1.48), 32)
	_condition_display.pixel_size = 0.0030
	_condition_display.outline_size = 5
	_condition_display.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_condition_display.visible = false
	var clear := Props.material("#6eafbd36", 0.12, 0.16)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if civilian_style.is_empty():
		var bumper := _zone_skin(Kit.Zone.TRIM,steel)
		Props.box(self, Vector3(1.87, 0.12, 0.13), Vector3(0, 0.48, -1.99), bumper)
		Props.box(self, Vector3(1.87, 0.12, 0.13), Vector3(0, 0.48, 1.99), bumper)
		Props.box(self, Vector3(0.72, 0.23, 0.031), Vector3(0, 0.73, -1.949), trim)
		for bar in range(5):
			Props.box(self, Vector3(0.69, 0.013, 0.018), Vector3(0, 0.65 + bar * 0.04, -1.966), steel)
		Props.box(self, Vector3(1.56, 0.13, 0.31), Vector3(0, 1.13, -0.65), trim)
		Props.box(self, Vector3(1.58, 0.13, 0.22), Vector3(0, 1.10, 1.26), trim)
		var windshield := Props.box(self, Vector3(1.44, 0.50, 0.017), Vector3(0, 1.37, -0.631), clear)
		windshield.rotation.x = -0.33
		var rear_window := Props.box(self, Vector3(1.43, 0.49, 0.02), Vector3(0, 1.36, 1.24), clear)
		rear_window.rotation.x = 0.25
	var tire_skin := _zone_skin(Kit.Zone.TIRES,rubber)
	var rim_skin := _zone_skin(Kit.Zone.RIMS,trim if supercar else steel)
	_zone_material(Kit.Zone.CABIN,trim)
	_zone_material(Kit.Zone.SEATS,vinyl)
	_zone_material(Kit.Zone.GLASS,clear)
	glass = preload("res://car_glass.gd").new()
	add_child(glass)
	glass.setup(self)
	var rear_seat := Props.pivot(self, Vector3.ZERO)
	rear_seat.visible = civilian_style not in ["pickup","van","supercar","bigvan"]
	if civilian_style=="sport":
		rear_seat.position.y = -0.20
	rear_seat.name = "RearSeat"
	var rear_vinyl := Props.material("#867a61")
	_zone_material(Kit.Zone.SEATS,rear_vinyl)
	Props.box(rear_seat, Vector3(1.37, 0.13, 0.47), Vector3(0, 0.76, 0.86), rear_vinyl)
	var rear_back := Props.box(rear_seat, Vector3(1.37, 0.40, 0.13), Vector3(0, 0.97, 1.06), rear_vinyl)
	rear_back.rotation.x = 0.12
	for side in [-1, 1]:
		if civilian_style.is_empty():
			var pillar := Props.box(self, Vector3(0.073, 0.55, 0.073), Vector3(side * 0.758, 1.37, -0.625), roof_paint)
			pillar.rotation.x = -0.33
			Props.box(self, Vector3(0.022, 0.40, 0.63), Vector3(side * 0.759, 1.38, 0.86), clear)
		Props.box(rear_seat, Vector3(0.21, 0.11, 0.12), Vector3(side * 0.46, 1.16, 1.07), vinyl)
		Props.box(rear_seat, Vector3(0.075, 0.043, 0.09), Vector3(side * 0.23, 0.837, 0.96), trim)
		Props.box(self, Vector3(0.55, 0.15, 0.53), Vector3(side * 0.44, 0.77, 0.17), vinyl)
		var low_seat := low_cockpit
		var seatback := Props.box(self,Vector3(0.54,0.43 if low_seat else 0.53,0.15),Vector3(side*0.44,0.96 if low_seat else 1.00,0.39),vinyl)
		seatback.rotation.x = -0.15
		Props.box(self,Vector3(0.25,0.14 if low_seat else 0.17,0.15),Vector3(side*0.44,1.18 if low_seat else 1.30,0.42),vinyl)
		for z in ([-1.43,1.95] if large else [-1.25,1.24]):
			var wheel := Props.pivot(self,Vector3(side*(1.04 if large else 0.88),WHEEL_HEIGHT,z))
			var tire := Props.cylinder(wheel, 0.34, 0.23, Vector3.ZERO, tire_skin)
			tire.rotation.z = PI * 0.5
			var hub := Props.cylinder(wheel,0.182,0.24,Vector3.ZERO,rim_skin)
			hub.rotation.z = PI * 0.5
			_wheels.append(wheel)
			var target := Wheel.new()
			target.index = wheel_entities.size()
			target.name = "Wheel%d" % target.index
			target.collision_layer = Wheel.SHOT_LAYER
			target.collision_mask = 0
			target.rubber = tire
			add_child(target)
			target.position = wheel.position
			var shape := CollisionShape3D.new()
			var contact := CylinderShape3D.new()
			contact.radius = 0.34
			contact.height = 0.25
			shape.shape = contact
			target.add_child(shape)
			shape.rotation.z = PI * 0.5
			wheel_entities.append(target)
			Props.area(target, Vector3(0.38, 0.58, 0.58), Vector3(side * 0.13, 0, 0), StringName("car_wheel_%d" % target.index))

		var lamp := Props.material("#b6c4ac")
		lamp.emission_enabled = true
		lamp.emission = Color("#fff1c4")
		_head_skins.append(lamp)
		if civilian_style=="sport":
			var bezel := Props.cylinder(self,0.145,0.064,Vector3(side*0.72,0.746,-1.58),trim)
			bezel.rotation.x = -0.76
			var lens := Props.cylinder(self,0.128,0.032,Vector3(side*0.72,0.777,-1.61),lamp)
			lens.rotation.x = -0.76
		elif civilian_style=="supercar":
			Props.piece(self,CivilianBody.supercar_lamp(side,true),Vector3.ZERO,lamp)
		elif large:
			Props.box(self,Vector3(0.38,0.18,0.053),Vector3(side*0.76,0.79,-2.27),lamp)
		elif civilian_style in ["hatchback","wagon","muscle"]:
			Props.box(self,Vector3(0.25,0.12,0.05),CivilianBody.road_lamp_position(civilian_style,side,true),lamp)
		else:
			Props.box(self, Vector3(0.31, 0.19, 0.053), Vector3(side * 0.66, 0.76, -1.949), lamp)
		var tail := Props.material("#743633")
		tail.emission_enabled = true
		tail.emission = Color("#f14828")
		_tail_skins.append(tail)
		if civilian_style=="sport":
			Props.box(self,Vector3(0.30,0.065,0.038),Vector3(side*0.53,0.62,1.985),tail)
		elif civilian_style=="supercar":
			Props.piece(self,CivilianBody.supercar_lamp(side,false),Vector3.ZERO,tail)
		elif large:
			Props.box(self,Vector3(0.19,0.34,0.055),Vector3(side*0.95,0.96,3.03),tail)
		elif civilian_style in ["hatchback","wagon","muscle"]:
			Props.box(self,Vector3(0.23,0.13,0.05),CivilianBody.road_lamp_position(civilian_style,side,false),tail)
		else:
			Props.box(self, Vector3(0.30, 0.15, 0.053), Vector3(side * 0.66, 0.76, 1.949), tail)

	var door_width := 1.08 if large else 0.88
	_driver_door = Props.pivot(self,Vector3(-door_width,0.83,-0.57))
	var door_height := 0.29 if low_cockpit else 0.47
	var door_drop := -0.10 if low_cockpit else 0.0
	Props.box(_driver_door,Vector3(0.065,door_height,1.14),Vector3(0,door_drop,0.56),_zone_skin(Kit.Zone.DOOR_LEFT,paint))
	Props.box(_driver_door, Vector3(0.045, 0.055, 0.23), Vector3(-0.045,0.12+door_drop,0.83), steel)
	Props.box(_driver_door, Vector3(0.04, 0.06, 0.19), Vector3(0.067, 0.15, 0.49), steel)
	_passenger_door = Props.pivot(self,Vector3(door_width,.83,-.57))
	Props.box(_passenger_door,Vector3(0.065,door_height,1.14),Vector3(0,door_drop,.56),_zone_skin(Kit.Zone.DOOR_RIGHT,paint))
	Props.box(_passenger_door,Vector3(.045,.055,.23),Vector3(.065,.12+door_drop,.83),steel)
	Props.box(_passenger_door,Vector3(.04,.06,.19),Vector3(-.067,.15,.49),steel)
	Props.area(_passenger_door,Vector3(.24,.55,.97),Vector3(.13,.06,.57),&"enter_passenger")
	Props.area(_passenger_door,Vector3(.16,.19,.34),Vector3(-.12,.15,.49),&"exit_passenger")
	Props.area(self,Vector3(.18,.50,.66),Vector3(door_width-.08,.94,.98),&"exit_passenger")
	Props.area(_driver_door, Vector3(0.24, 0.55, 0.97), Vector3(-0.13, 0.06, 0.57), &"enter_car")
	Props.area(_driver_door, Vector3(0.16, 0.19, 0.34), Vector3(0.12, 0.15, 0.49), &"exit_car")
	_steering = Props.pivot(self,Vector3(-0.43,0.96 if low_cockpit else 1.17,-0.39 if low_cockpit else -0.46))
	if low_cockpit:
		_steering.scale = Vector3.ONE*0.76
	var rim := TorusMesh.new()
	rim.inner_radius = 0.127
	rim.outer_radius = 0.168
	rim.rings = 16
	rim.ring_segments = 8
	var steering_rim := Props.piece(_steering, rim, Vector3.ZERO, rubber)
	steering_rim.rotation.x = PI * 0.5
	Props.box(_steering, Vector3(0.26, 0.025, 0.035), Vector3.ZERO, steel)
	Props.box(_steering, Vector3(0.085, 0.06, 0.041), Vector3.ZERO, trim)
	_driver_hands = Props.pivot(_steering, Vector3.ZERO)
	_hand_skin = StandardMaterial3D.new()
	_arm_skin = StandardMaterial3D.new()
	_driver_arms = Props.pivot(_driver_hands, Vector3.ZERO)
	for side in [-1, 1]:
		var hand := Props.box(_driver_hands, Vector3(0.067, 0.069, 0.083), Vector3(side * 0.13, 0.077, 0.016), _hand_skin)
		hand.rotation.z = side * -0.5
		# Unterarme nur für den Fahrer selbst; alle anderen sehen seine ganze Figur.
		var arm := Props.box(_driver_arms, Vector3(0.074, 0.070, 0.30), Vector3(side * 0.165, 0.045, 0.185), _arm_skin)
		arm.rotation = Vector3(0.22, side * 0.24, 0)
	_driver_hands.hide()
	var controls := Props.pivot(self,Vector3(0,-0.15,0) if low_cockpit else Vector3.ZERO)
	controls.name = "DashboardControls"
	Props.box(controls,Vector3(0.36,0.10 if low_cockpit else 0.14,0.10),Vector3(0.06,1.11,-0.487),trim)
	_display = _dashboard_label(controls.position+Vector3(0.06,1.133,-0.426),28)
	if low_cockpit:
		_display.pixel_size *= 0.76
	for x in [-0.08, 0.19]:
		var knob := Props.cylinder(controls,0.020 if low_cockpit else 0.029,0.029,Vector3(x,1.081 if low_cockpit else 1.069,-0.418),steel)
		knob.rotation.x = PI * 0.5
	Props.area(controls,Vector3(0.36,0.15,0.15),Vector3(0.06,1.11,-0.414),&"car_radio")
	Props.box(controls,Vector3(0.073,0.045,0.045) if low_cockpit else Vector3(0.112,0.085,0.084),Vector3(-0.70,1.074,-0.46),steel)
	Props.area(controls,Vector3(0.15,0.15,0.13),Vector3(-0.71,1.074,-0.42),&"car_lights")
	var ignition := Props.material("#b5793f")
	Props.box(controls,Vector3(0.046,0.046,0.047) if low_cockpit else Vector3(0.076,0.066,0.079),Vector3(-0.19,1.075,-0.463),ignition)
	Props.area(controls,Vector3(0.120,0.13,0.13),Vector3(-0.198,1.075,-0.411),&"car_ignition")
	_instruments = _dashboard_label(Vector3(-0.43,1.09 if low_cockpit else 1.263,-0.482 if low_cockpit else -0.468),26)
	if low_cockpit:
		_instruments.pixel_size *= 0.78
	_radio = _source(Vector3(0.08, 1.09, -0.41), -17.0, 5.0)
	_engine = _source(Vector3(0, 0.67, -1.21), -20.0, 16.0)
	_engine.stream = Sounds.track(&"engine")
	_latch = _source(Vector3(-0.73, 0.9, 0), -11.0, 9.0)
	_latch.stream = Sounds.track(&"latch")
	_blast_audio = _source(Vector3(0, 0.9, -1.32), -5.0, 38.0)
	_blast_audio.stream = Sounds.track(&"car_blast")


func _dashboard_label(at: Vector3, pixels: int) -> Label3D:
	var label := Label3D.new()
	label.font_size = pixels
	label.pixel_size = 0.00087
	label.outline_size = 0
	label.modulate = Color("#e6bc74")
	add_child(label)
	label.position = at
	return label


func _source(at: Vector3, level: float, distance_limit: float) -> AudioStreamPlayer3D:
	var result := AudioStreamPlayer3D.new()
	result.bus = &"Effects"
	result.volume_db = level
	result.max_distance = distance_limit
	result.unit_size = 3.0
	add_child(result)
	result.position = at
	return result


## Wer im Wagen sitzt, hört das Radio überall gleich, auch mit der Kamera hinter dem Wagen.
func _tune_radio() -> void:
	var inside: bool = multiplayer.has_multiplayer_peer() and has_occupant(multiplayer.get_unique_id())
	if inside==(_radio.attenuation_model==AudioStreamPlayer3D.ATTENUATION_DISABLED):
		return
	_radio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED if inside else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_radio.max_distance = 0.0 if inside else 5.0
	_radio.panning_strength = 0.0 if inside else 1.0
	_radio.volume_db = -2.0 if inside else -17.0


func driver_position() -> Vector3:
	return to_global(Vector3(-0.43, 0.69, 0.13))


func driver_view_position(eye_offset: Vector3, over_shoulder := 0.0) -> Vector3:
	if civilian_style=="sport":
		# Shift toward the gap between the seats when looking through the rear glass.
		eye_offset += Vector3(0.43*over_shoulder,-0.15,lerpf(-0.12,0.22,over_shoulder))
	else:
		eye_offset += Vector3(0.23,0.035,0.035)*over_shoulder
		if civilian_style=="supercar":
			eye_offset.y -= 0.20
			eye_offset.z -= 0.17
	return driver_position()+global_basis*eye_offset


## Scheiben: car_glass.gd
var glass: Node3D


func cabin_box() -> AABB:
	var large := civilian_style=="bigvan"
	var low := civilian_style in ["sport","supercar"]
	var roof := 2.08 if large else 1.49 if low else 1.69
	var bottom := 1.03 if large else 0.91
	var half_width := 1.02 if large else 0.86
	var front := -1.32 if large else -0.85
	var back := 0.57 if large else 1.35
	return AABB(Vector3(-half_width,bottom,front),Vector3(half_width*2.0,roof-bottom,back-front))


func cabin_allows_shot(from: Vector3,to: Vector3) -> bool:
	var start := to_local(from)
	var end := to_local(to)
	var cabin := cabin_box()
	if cabin.has_point(start):
		return true
	var entry: Variant = cabin.intersects_segment(start,end)
	if entry==null:
		return false
	var pane: Vector3 = entry
	return pane.y>cabin.position.y+0.035 and pane.y<cabin.end.y-0.045 and not (glass and glass.blocks(from,to))


func crew_seat_position(index: int) -> Vector3:
	return to_global(Vector3(-0.43 if index%2==0 else 0.43,0.69,0.13+float(index/2)*0.82))


func horizontal_heading() -> float:
	var back := global_basis.z
	return atan2(back.x, back.z)


func cargo_position() -> Vector3:
	return Vector3(0,0.83,2.99 if civilian_style=="bigvan" else 1.80)


func door_position() -> Vector3:
	return to_global(Vector3(-1.25 if civilian_style=="bigvan" else -1.06,0.75,0.15))


func exit_position() -> Vector3:
	return to_global(Vector3(-1.86 if civilian_style=="bigvan" else -1.66,0.91,0.12))


func passenger_door_position() -> Vector3:
	return to_global(Vector3(1.25 if civilian_style=="bigvan" else 1.06,0.75,0.15))


func passenger_exit_position(seat := 1) -> Vector3:
	return to_global(Vector3(1.86 if civilian_style=="bigvan" else 1.66,0.91,1.10 if seat==3 else 0.12))


func top_speed() -> float:
	match civilian_style:
		"sport", "supercar": return MAX_SPEED*1.27
		"offroad", "pickup": return MAX_SPEED*0.91
		"van": return MAX_SPEED*0.80
		"bigvan": return MAX_SPEED*0.65
	return MAX_SPEED


func needs_pick() -> bool:
	return false


func passenger_seat(peer: int) -> int:
	if peer>0 and rear_id==peer:
		return 3
	return 1 if peer>0 and passenger_id==peer else 0


func has_passengers() -> bool:
	return passenger_id!=0 or rear_id!=0


func has_occupant(peer: int) -> bool:
	return peer>0 and (peer==driver_id or passenger_seat(peer)>0)


func passenger_available() -> bool:
	return is_instance_valid(_passenger_door) and not has_meta("county_taxi") and not wrecked and (passenger_id==0 or rear_id==0) and not needs_pick() and (driver_id!=0 or not traffic_mode) and not is_instance_valid(traffic_driver)


## Fahrer oder dessen Leiche.
func has_someone_at_wheel() -> bool:
	return is_instance_valid(traffic_driver) or has_meta("dead_driver")


func request_control(action: StringName) -> void:
	var player := _peer_player(multiplayer.get_unique_id())
	var pick: bool = action==&"enter_car" and player and player.gear and player.gear.inventory.count(&"lockpick")>0
	if multiplayer.is_server():
		_use_control(multiplayer.get_unique_id(), action,pick)
	else:
		_request_control.rpc_id(1, action,pick)


@rpc("any_peer", "call_remote", "reliable")
func _request_control(action: StringName,pick: bool) -> void:
	if multiplayer.is_server():
		_use_control(multiplayer.get_remote_sender_id(), action,pick)


func _use_control(peer: int, action: StringName,pick := false) -> void:
	if has_meta("county_taxi") or in_service and action!=&"exit_car" and action!=&"incapacitated":
		return
	var player := _peer_player(peer)
	if player == null:
		return
	if action in [&"enter_passenger",&"enter_car"] and (player.health<=0 or world_site().occupied_car(peer)!=null):
		return
	if action==&"enter_passenger":
		if passenger_available() and _passenger_door_time<=0 and absf(speed)<=0.8 and player.global_position.distance_to(passenger_door_position())<=3.2:
			_set_passenger(peer)
		return
	if passenger_seat(peer)>0:
		if action==&"incapacitated" or (action==&"exit_passenger" and _passenger_door_time<=0 and absf(speed)<1.0):
			_set_passenger(0,peer)
		return
	if action in [&"enter_car",&"throw_out"] and not wrecked and driver_id == 0 and _door_time <= 0.0:
		var occupied := has_someone_at_wheel()
		if action==&"throw_out" and not occupied:
			return
		if absf(speed) <= (3.2 if occupied else 0.8) and player.global_position.distance_to(door_position()) <= 3.2:
			if needs_pick():
				if pick:
					world_site().get_parent().security.begin_car(peer,self,false)
				return
			if occupied:
				var population = world_site().get_parent().population
				if action==&"throw_out":
					population.throw_out(self,peer)
					return
				population.eject_driver(self,peer)
			take_driver_seat(peer)
		return
	if action == &"car_hood" and _can_service(player):
		hood_open = not hood_open
		if hood_open and engine_on:
			engine_on = false
			_refresh_dashboard()
			_publish_state()
		_publish_condition()
		return
	if action == &"incapacitated" and driver_id == peer:
		_set_driver(0)
		return
	if driver_id != peer or _door_time > 0.0:
		return
	match action:
		&"exit_car":
			if absf(speed) < 1.0:
				_set_driver(0)
		&"car_ignition":
			if needs_hotwire and not engine_on and not hood_open and _can_run():
				world_site().get_parent().security.begin_car(peer,self,true)
				return
			engine_on = not engine_on and not hood_open and _can_run()
			headlights_on = engine_on and _after_dark()
		&"car_lights":
			headlights_on = not headlights_on
		&"car_radio":
			station = (station + 1) % STATIONS.size()
	_refresh_dashboard()
	_publish_state()


## level: Tankstand, den man im Minispiel erreicht hat.
func request_service(item: StringName, wheel := -1, level := -1.0) -> String:
	var player := _peer_player(multiplayer.get_unique_id())
	if wheel < 0 and player != null and VehicleParts.base_id(item) == &"tires":
		wheel = nearest_wheel(player.global_position)
	var error := _service_error(player, item, wheel)
	if not error.is_empty():
		return error
	if _service_pending != &"" or not player.gear.reserve_vehicle_part(item):
		return "Teil ist gerade nicht verfügbar."
	_service_pending = item
	if multiplayer.is_server():
		_apply_service(item, wheel, level)
		_finish_service(item, "")
	else:
		_request_service.rpc_id(1, item, wheel, level)
	return ""


func preview_service(item: StringName, wheel := -1) -> String:
	return _service_error(_peer_player(multiplayer.get_unique_id()), item, wheel)


func service_target(item: StringName, from: Vector3, wheel := -1) -> Vector3:
	if VehicleParts.base_id(item) == &"tires":
		var index := wheel if wheel >= 0 and wheel < wheel_entities.size() else nearest_wheel(from)
		return wheel_entities[index].global_position
	return to_global(Vector3(0, 0.86, -1.5))


func nearest_wheel(from: Vector3) -> int:
	var best := 0
	var distance := INF
	for wheel in wheel_entities:
		var candidate := wheel.global_position.distance_squared_to(from)
		if candidate < distance:
			distance = candidate
			best = wheel.index
	return best


func _peer_player(peer: int) -> CharacterBody3D:
	var site := world_site()
	return site._pickup_player(peer) if site else null


func world_site() -> Node:
	return get_tree().get_first_node_in_group("county_field_site")


func _traffic_end() -> void:
	traffic_driver = null
	speed = 0.0
	velocity = Vector3.ZERO
	_heading = horizontal_heading()
	_remote_transform = global_transform


func _can_service(player: Node3D) -> bool:
	return player != null and driver_id == 0 and absf(speed) < 0.6 and player.global_position.distance_to(to_global(Vector3(0, 0.5, -1.7))) < 3.1


func _service_error(player: Node3D, item: StringName, wheel := -1) -> String:
	var part := VehicleParts.item(item)
	if wrecked:
		return "Das Fahrzeug ist ausgebrannt."
	if part.is_empty() or player == null:
		return "Das Bauteil passt hier nicht."
	if part.system == &"tires":
		if wheel < 0:
			wheel = nearest_wheel(player.global_position)
		if wheel >= wheel_entities.size() or driver_id != 0 or absf(speed) >= 0.6 or player.global_position.distance_to(wheel_entities[wheel].global_position) > 2.1:
			return "Stell dich an ein Rad des abgestellten Autos."
		if wheel_entities[wheel].health >= 99.95 and int(part.rarity) <= VehicleParts.level_of(wheel_entities[wheel].part):
			return "Dieser Reifen braucht gerade keine Wartung."
		return ""
	elif part.system in [&"windshield",&"windows"]:
		if driver_id!=0 or absf(speed)>=0.6 or player.global_position.distance_to(global_position)>3.6:
			return "Stell dich neben den abgestellten Wagen."
	elif not hood_open or not _can_service(player):
		return "Am abgestellten Auto zuerst die Motorhaube öffnen."
	var current: Dictionary = VehicleParts.item(installed_parts.get(part.system, &""))
	if _service_value(part.system) >= 99.95 and int(part.rarity) <= int(current.get("rarity", 5)):
		return "Dieses Bauteil braucht gerade keine Wartung."
	return ""


func _service_value(system: StringName) -> float:
	match system:
		&"body": return condition.x
		&"engine": return condition.y
		&"ignition": return condition.z
		&"line": return condition.w
		&"tires": return tire_health
		&"windshield": return 100.0-glass.hurt.x*100.0 if glass else 100.0
		&"windows": return 100.0-maxf(glass.hurt.y,maxf(glass.hurt.z,glass.hurt.w))*100.0 if glass else 100.0
	return fuel


@rpc("any_peer", "call_remote", "reliable")
func _request_service(item: StringName, wheel: int, level: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	var player := _peer_player(peer)
	if wheel < 0 and player != null and VehicleParts.base_id(item) == &"tires":
		wheel = nearest_wheel(player.global_position)
	var error := _service_error(player, item, wheel)
	if error.is_empty():
		_apply_service(item, wheel, level)
	_finish_service.rpc_id(peer, item, error)


func set_storage_level(value: Vector2i) -> void:
	storage_level = value
	trunk.measure()
	glovebox.measure()


## Stufe, auf die dieser Umbau bringt (&"trunk_l3", &"glove_l2"), sonst 0.
static func storage_target(service: StringName) -> int:
	return String(service).right(1).to_int() if String(service).begins_with("trunk_l") or String(service).begins_with("glove_l") else 0


## Warum die Werkstatt gerade nichts tun kann, sonst "".
func workshop_error(service: StringName, wheel := -1) -> String:
	var target := storage_target(service)
	if target>0:
		if get("pedal")!=null:
			return "Ein Zweirad hat keinen Laderaum."
		var now_at := storage_level.x if String(service).begins_with("trunk") else storage_level.y
		return "" if target==now_at+1 else "Das ist schon ausgebaut." if target<=now_at else "Erst die Stufe davor einbauen."
	match service:
		&"repair":
			return "Der Wagen ist in Ordnung." if condition==Vector4(100,100,100,100) and (not glass or glass.hurt==Vector4.ZERO) and _wheel_health()==Vector4(100,100,100,100) else ""
		&"tune":
			for system: StringName in [&"engine",&"ignition",&"line"]:
				if VehicleParts.level_of(installed_parts.get(system,VehicleParts.DEFAULTS[system]))<3:
					return ""
			return "" if wheel_entities.any(func(entry): return VehicleParts.level_of(entry.part)<3) else "Hier ist schon alles auf Stufe 3 oder besser."
	var part := VehicleParts.item(service)
	if part.is_empty():
		return "Das Teil passt hier nicht."
	if part.system==&"tires":
		if wheel<0 or wheel>=wheel_entities.size():
			return "Welches Rad?"
		return "Dieser Reifen ist noch gut." if wheel_entities[wheel].health>=99.95 and int(part.rarity)<=VehicleParts.level_of(wheel_entities[wheel].part) else ""
	var now := VehicleParts.level_of(installed_parts.get(part.system,&"fasteners")) if part.system!=&"fuel" else 5
	return "Der Tank ist voll." if part.system==&"fuel" and fuel>=99.95 else "Das ist noch gut." if _service_value(part.system)>=99.95 and int(part.rarity)<=now else ""


func apply_workshop_service(service: StringName, wheel := -1) -> bool:
	if not workshop_error(service,wheel).is_empty():
		return false
	if storage_target(service)>0:
		set_storage_level(storage_level+(Vector2i.RIGHT if String(service).begins_with("trunk") else Vector2i.DOWN))
		_publish_condition()
		return true
	match service:
		&"repair":
			condition = Vector4(100,100,100,100)
			for entry in wheel_entities:
				entry.set_health(100.0)
			burning = false
			if glass:
				glass.repair([0,1,2,3])
			_refresh_damage_effect()
		&"tune":
			for system: StringName in [&"engine",&"ignition",&"line"]:
				if VehicleParts.level_of(installed_parts.get(system,VehicleParts.DEFAULTS[system]))<3:
					installed_parts[system] = VehicleParts.id_for(VehicleParts.DEFAULTS[system],3)
			for entry in wheel_entities:
				if VehicleParts.level_of(entry.part)<3:
					entry.part = VehicleParts.id_for(&"tires",3)
			_update_part_bonuses()
		_:
			# Ein besseres Teil, das schon drin ist, bleibt drin und wird nur überholt.
			var system: StringName = VehicleParts.item(service).system
			var before: StringName = wheel_entities[wheel].part if system==&"tires" else installed_parts.get(system,&"")
			_apply_service(service,wheel)
			if before!=&"" and VehicleParts.level_of(before)>VehicleParts.level_of(service):
				if system==&"tires":
					wheel_entities[wheel].part = before
				else:
					installed_parts[system] = before
				_update_part_bonuses()
	_publish_condition()
	return true


var _shell_skin: StandardMaterial3D


## Neu lackieren: Grundfarbe für alles, die Einzelfarben fallen weg.
func set_body_paint(color: Color) -> void:
	body_color = color
	paint_job = {}
	_refresh_damage_effect()
	_coat()


func set_mods(value: Dictionary) -> void:
	mods = Mods.clean(value)
	if mods.is_empty() and not is_instance_valid(_mod_rig):
		return
	if not is_instance_valid(_mod_rig):
		_mod_rig = preload("res://car_mod_rig.gd").new()
		_mod_rig.name = "Anbauteile"
		add_child(_mod_rig)
	_mod_rig.refresh(self,mods)
	_refresh_damage_effect()
	_coat()


func set_paint_job(job: Dictionary) -> void:
	paint_job = Kit.clean(job,Kit.ZONES.size())
	_refresh_damage_effect()
	_coat()


var _coated := false


## Muster und Aufkleber als Überzug auf Karosserie und Anbauten (paint_kit.gd).
func _coat() -> void:
	var fancy := Kit.fancy(paint_job) and not wrecked
	if not fancy and not _coated:
		return
	_coated = fancy
	var prints: Array = Kit.stickers(paint_job).map(func(key): return [paint_job[key],1])
	var shell: Array = Kit.stickers(paint_job).map(func(key): return [paint_job[key],(1<<18)-1])
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if not part.mesh or part.mesh is ImmediateMesh or part.has_meta("vehicle_distance_model") or part.name=="CivilianGlass":
			continue
		if part==_civilian_shell:
			var looks := {}
			for zone in Kit.ZONES.size()-1:
				if paint_job.has(Kit.PATTERN+zone):
					looks[zone] = [null,paint_job[Kit.PATTERN+zone]]
			part.material_overlay = Kit.overlay(looks,shell,Kit.rest_of(part,self),part.mesh.get_aabb(),2,Vector2(0.45,0.0)) if fancy else null
			continue
		var zone := paint_zone(part)
		if zone<0 or zone==Kit.Zone.GLASS:
			continue
		if not part.has_meta("coat_rest"):
			part.set_meta("coat_rest",Kit.rest_of(part,self))
		part.material_overlay = Kit.overlay({0:[null,paint_job.get(Kit.PATTERN+zone)]},prints if zone not in [Kit.Zone.TIRES,Kit.Zone.SEATS,Kit.Zone.CABIN] else [],part.get_meta("coat_rest"),part.mesh.get_aabb(),0,Vector2(0.45,0.0)) if fancy else null


## Eigenes Material für einen Bereich, damit er sich einzeln umfärben lässt.
func _zone_skin(zone: int, source: StandardMaterial3D) -> StandardMaterial3D:
	var copy := source.duplicate() as StandardMaterial3D
	if source in [_paint,_faded_paint]:
		copy.set_meta("body",0.13 if source==_faded_paint else 0.0)
	_zone_material(zone,copy)
	return copy


func _zone_material(zone: int, skin: StandardMaterial3D) -> void:
	skin.set_meta("stock",skin.albedo_color)
	skin.set_meta("zone",zone)
	if not _zone_skins.has(zone):
		_zone_skins[zone] = []
	_zone_skins[zone].append(skin)


func _color_zones() -> void:
	var burnt := Color("#292d2f")
	var base := burnt if wrecked else body_color
	_paint.albedo_color = base
	for zone: int in _zone_skins:
		for skin: StandardMaterial3D in _zone_skins[zone]:
			var stock: Color = skin.get_meta("stock")
			if skin.has_meta("body"):
				stock = base.lightened(float(skin.get_meta("body")))
			var shade: Color = paint_job[zone] if paint_job.has(zone) and not wrecked else stock
			if zone==Kit.Zone.GLASS and paint_job.has(zone) and not wrecked:
				shade.a = 0.46
			skin.albedo_color = shade
	if is_instance_valid(_civilian_shell):
		_civilian_shell.mesh = CivilianBody.mesh_for(civilian_style,base,false,{} if wrecked else paint_job)
	var windows := get_node_or_null("CivilianGlass") as MeshInstance3D
	if windows:
		var tinted: bool = paint_job.has(Kit.Zone.GLASS) and not wrecked
		if tinted:
			var pane := CivilianBody.glass_material().duplicate() as StandardMaterial3D
			pane.albedo_color = Color(paint_job[Kit.Zone.GLASS],0.46)
			windows.material_override = pane
		else:
			windows.material_override = CivilianBody.glass_material()
	if glass:
		glass._shown = ""
		glass.refresh()


## Bereich, zu dem ein Teil des Modells gehört, sonst -1. face: Dreieck der Karosserie.
func paint_zone(part: MeshInstance3D, face := -1) -> int:
	if part==_civilian_shell:
		var zones: PackedInt32Array = CivilianBody.shape(civilian_style).zones
		return zones[face] if face>=0 and face<zones.size() else -1
	if part.name=="CivilianGlass":
		return Kit.Zone.GLASS
	return int(part.material_override.get_meta("zone",-1)) if part.material_override else -1


## Farbe eines Bereichs, wie er gerade aussieht.
func zone_color(zone: int) -> Color:
	if paint_job.has(zone):
		return paint_job[zone]
	if zone in Kit.BODY or zone==Kit.Zone.MODS:
		return body_color
	if _zone_skins.has(zone):
		return Color(_zone_skins[zone][0].get_meta("stock"),1.0)
	return Color("#222a2e") if zone==Kit.Zone.TRIM else Color("#9fc6d1")


func _apply_service(item: StringName, wheel := -1, level := -1.0) -> void:
	var part := VehicleParts.item(item)
	if part.system == &"tires":
		wheel_entities[wheel].part = item
		wheel_entities[wheel].set_health(100.0)
		_update_part_bonuses()
		_publish_condition()
		return
	var restored := minf(100.0, _service_value(part.system) + part.service)
	match part.system:
		&"body": condition.x = restored
		&"engine": condition.y = restored
		&"ignition": condition.z = restored
		&"line": condition.w = restored
		&"windshield": glass.repair([0])
		&"windows": glass.repair([1,2,3])
		&"fuel":
			# Selbst getankt zählt, was getroffen hat; der Mechaniker macht voll.
			fuel = maxf(fuel,clampf(level,0.0,100.0)) if level>=0.0 and is_finite(level) else 100.0
	if part.system != &"fuel":
		installed_parts[part.system] = item
		_update_part_bonuses()
	if burning and condition.x > 10.0:
		burning = false
		_refresh_damage_effect()
	_publish_condition()


@rpc("authority", "call_remote", "reliable")
func _finish_service(item: StringName, error: String) -> void:
	if item != _service_pending:
		return
	_service_pending = &""
	var player := _peer_player(multiplayer.get_unique_id())
	if player != null:
		player.gear.finish_vehicle_service(item, error)


func _can_run() -> bool:
	return not wrecked and condition.x > 0.0 and condition.y > 0.0 and condition.z > 0.0 and condition.w > 0.0 and fuel > 0.0


func condition_text() -> String:
	return "Karosserie %d%%  ·  Motor %d%%  ·  Reifen %d%%\nZündung %d%%  ·  Leitung %d%%  ·  Tank %d%%" % [ceilf(condition.x), ceilf(condition.y), ceilf(tire_health), ceilf(condition.z), ceilf(condition.w), ceilf(fuel)]


## Nachts gehen die Scheinwerfer beim Losfahren von selbst an.
func _after_dark() -> bool:
	var site := world_site()
	var host: Node = site.get_parent() if site else null
	return host!=null and host.get("clock")!=null and host.clock.night


## Hände am Lenkrad in Haut- oder Handschuhfarbe, Unterarme mit Ärmel.
func dress_hands() -> void:
	if not _hand_skin:
		return
	var site := world_site()
	var host: Node = site.get_parent() if site else null
	_driver_figure = host.players.get_node_or_null(str(driver_id)) if host and host.get("players") else null
	var tints: Array[Color] = [Color("#373b3a"),Color("#373b3a")]
	if _driver_figure:
		tints = _driver_figure.arm_tints()
	_hand_skin.albedo_color = tints[0]
	_arm_skin.albedo_color = tints[1]


func take_driver_seat(peer: int) -> void:
	if engine_on and _after_dark():
		headlights_on = true
		_refresh_dashboard()
	player_owned = player_owned or traffic_mode
	traffic_mode = false
	_traffic_end()
	_set_driver(peer)


func _set_driver(peer: int) -> void:
	if peer==0 and headlights_on:
		headlights_on = false
		_refresh_dashboard()
	driver_id = peer
	_controls = Vector3.ZERO
	_door_time = DOOR_TIME
	_latch.play()
	_publish_state()


func _set_passenger(peer: int, leaving := 0) -> void:
	if (peer!=0 and passenger_id!=0) or (leaving!=0 and leaving==rear_id):
		rear_id = peer
	else:
		passenger_id = peer
	_passenger_door_time = DOOR_TIME
	_latch.play()
	_publish_state()


func release_peer(peer: int) -> void:
	glovebox.release(peer)
	if multiplayer.is_server() and driver_id == peer:
		_set_driver(0)
	elif multiplayer.is_server() and passenger_seat(peer)>0:
		_set_passenger(0,peer)


func reset_session() -> void:
	_wreck_serial += 1
	despawned = false
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	if not is_in_group("county_vehicle"):
		add_to_group("county_vehicle")
	storage_level = Vector2i.ONE
	trunk.snapshot([],0)
	glovebox.snapshot([],0)
	driver_id = 0
	passenger_id = 0
	rear_id = 0
	_passenger_door_time = 0.0
	traffic_driver = null
	player_owned = false
	needs_hotwire = false
	engine_on = false
	headlights_on = false
	brake_lights = false
	station = 0
	speed = 0.0
	velocity = Vector3.ZERO
	_controls = Vector3.ZERO
	_control_age = 1.0
	_door_time = 0.0
	global_transform = _initial_transform
	_remote_transform = _initial_transform
	_heading = horizontal_heading()
	_ground_normal = Vector3.UP
	_contact_count = 0
	_suspension = Vector4.ZERO
	_suspension_target = Vector4.ZERO
	_side_speed = 0.0
	_rebound_time = 0.0
	hood_open = false
	condition = Vector4(100, 100, 100, 100)
	for wheel in wheel_entities:
		wheel.part = &"tires"
		wheel.set_health(100.0)
	installed_parts = VehicleParts.DEFAULTS.duplicate()
	if glass:
		glass.set_hurt(Vector4.ZERO)
	_update_part_bonuses()
	burning = false
	wrecked = false
	_burn_sync = 0.0
	_refresh_damage_effect()
	fuel = 100.0
	_service_pending = &""
	in_service = false
	set_mods({})
	_refresh_dashboard()


func sync_peer(peer: int) -> void:
	if multiplayer.is_server():
		trunk.snapshot.rpc_id(peer,trunk.inventory.slots,trunk.revision)
		glovebox.snapshot.rpc_id(peer,glovebox.inventory.slots,glovebox.revision)
		_receive_state.rpc_id(peer, driver_id, engine_on, headlights_on, station, _door_time,needs_hotwire,player_owned,passenger_id,_passenger_door_time,rear_id)
		if glass and glass.hurt!=Vector4.ZERO:
			glass._receive.rpc_id(peer,glass.hurt)
		_receive_condition.rpc_id(peer, condition, fuel, hood_open, _wheel_health(), _wheel_parts(), installed_parts, burning, wrecked, despawned, body_color, paint_job, mods, storage_level)
		_receive_motion.rpc_id(peer, global_transform, speed, brake_lights, _controls.x, _suspension_target, fuel, slip)


func submit_controls(control: Vector3) -> void:
	if driver_id != multiplayer.get_unique_id():
		return
	if multiplayer.is_server():
		_set_controls(control)
	else:
		_set_controls(control)
		_receive_controls.rpc_id(1, control)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_controls(control: Vector3) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == driver_id:
		_set_controls(control)


func _set_controls(control: Vector3) -> void:
	if control.is_finite():
		_controls = Vector3(0, 0, 1) if race_hold else control.clamp(Vector3(-1, -1, 0), Vector3.ONE)
		_control_age = 0.0


## true, wenn dieser Physikschritt wegen der Simulationsweite ausgelassen wurde (für Unterklassen).
var lod_skipped := false


## Abgestellt und seit einer Sekunde unverändert: Dann prüft der Wagen nur noch fünfmal je Sekunde, ob der Boden noch da ist.
## Jede Änderung (Einsteigen, Treffer, Anschieben, Haube, Tür) weckt ihn sofort.
var _still := 0.0
var _rest_pose := Transform3D()
var _rest_condition := Vector4.ZERO
var _rest_flags := 0
var _rest_beat := 0


func _resting(delta: float) -> bool:
	if traffic_mode or passenger_id!=0 or engine_on or speed!=0.0 or _side_speed!=0.0 or pit_spin!=0.0 or _door_time>0.0 or _passenger_door_time>0.0 \
		or _rebound_time>0.0 or _radio.playing or not multiplayer.is_server():
		_still = 0.0
		return false
	var flags := int(hood_open)|int(wrecked)<<1|int(headlights_on)<<2|int(despawned)<<3
	if flags!=_rest_flags or condition!=_rest_condition or not global_transform.is_equal_approx(_rest_pose):
		_rest_flags = flags
		_rest_condition = condition
		_rest_pose = global_transform
		_still = 0.0
		return false
	_still += delta
	if _still<1.0:
		return false
	_rest_beat += 1
	return _rest_beat%12!=0


func _physics_process(delta: float) -> void:
	# Ohne Spieler am Steuer rechnen weit entfernte Fahrzeuge seltener (sim_lod.gd).
	lod_skipped = false
	if driver_id == 0 and not burning:
		delta = SimLod.step(self, delta)
		if delta <= 0.0:
			lod_skipped = true
			return
		if _resting(delta):
			lod_skipped = true
			return
	_door_time = maxf(0.0, _door_time - delta)
	if traffic_mode and driver_id==0:
		var camera := get_viewport().get_camera_3d()
		var nearby := camera!=null and camera.global_position.distance_squared_to(global_position)<55.0*55.0
		var ground_speed := 0.0
		if _last_audio_position.is_finite() and delta>0.0:
			var movement := global_position-_last_audio_position
			if movement.length_squared()<9.0:
				ground_speed = Vector2(movement.x,movement.z).length()/delta
		_last_audio_position = global_position
		_traffic_audio_speed = lerpf(_traffic_audio_speed,ground_speed,1.0-exp(-8.0*delta))
		var moving := nearby and not wrecked and _traffic_audio_speed>0.45
		_engine.pitch_scale = 0.72+minf(_traffic_audio_speed,21.0)*0.035
		_engine.max_distance = 55.0
		_engine.volume_db = -23.0
		if moving and not _engine.playing:
			_engine.play()
		elif not moving and _engine.playing:
			_engine.stop()
	if traffic_mode and driver_id == 0 and not is_instance_valid(traffic_driver) and not burning:
		return
	if multiplayer.is_server():
		_update_damage_state(delta)
		if not traffic_mode or driver_id != 0:
			_drive(delta)
		if (not traffic_mode or driver_id != 0) and not multiplayer.get_peers().is_empty():
			_network_tick += delta
			if _network_tick >= 0.05:
				_network_tick = 0.0
				_receive_motion.rpc(global_transform, speed, brake_lights, _controls.x, _suspension_target, fuel, slip)
	elif not traffic_mode or driver_id != 0:
		global_transform = global_transform.interpolate_with(_remote_transform, 1.0 - exp(-14.0 * delta))

	if _radio.playing:
		_tune_radio()
	var opening := sin(PI * _door_time / DOOR_TIME) * 1.12
	_driver_door.rotation.y = -opening
	_passenger_door_time = maxf(0.0,_passenger_door_time-delta)
	if is_instance_valid(_passenger_door):
		_passenger_door.rotation.y = sin(PI*_passenger_door_time/DOOR_TIME)*1.12
	var hood_angle := 1.12 if wrecked else 0.86 if hood_open else 0.0
	_hood.rotation.x = lerpf(_hood.rotation.x, hood_angle, 1.0 - exp(-10.0 * delta))
	if CivilianBody.NOSES.has(civilian_style):
		_engine_display.visible = absf(_hood.rotation.x)>0.26
	_condition_display.visible = hood_open and not wrecked
	if hood_open:
		_condition_display.text = condition_text()
	_suspension = _suspension.lerp(_suspension_target, 1.0 - exp(-14.0 * delta))
	for index in _wheels.size():
		var wheel := _wheels[index]
		wheel.position.y = WHEEL_HEIGHT + _suspension[index]
		wheel_entities[index].position = wheel.position
		wheel.rotation.x -= speed * delta / 0.34
		if wheel.position.z < 0.0:
			wheel.rotation.y = lerpf(wheel.rotation.y, clampf(_controls.x * -0.29 - slip * 0.9, -0.62, 0.62), 1.0 - exp(-14.0 * delta))
	_steering.rotation.z = lerpf(_steering.rotation.z, _controls.x * -0.48, 1.0 - exp(-10.0 * delta))
	var gripping := driver_id != 0 and _door_time < 0.45
	if gripping!=_driver_hands.visible:
		_driver_hands.visible = gripping
		if gripping:
			dress_hands()
	if gripping and _driver_arms:
		_driver_arms.visible = is_instance_valid(_driver_figure) and _driver_figure.is_multiplayer_authority() and not _driver_figure.third_person
	_instruments.text = "%02d km/h   %s\nKAR %d%%  TANK %d%%" % [roundi(absf(speed) * 3.6), "RUN" if engine_on else "OFF", ceilf(condition.x), ceilf(fuel)]
	if not traffic_mode or driver_id!=0:
		_engine.pitch_scale = 0.65 + absf(speed) * 0.047
	for tail in _tail_skins:
		tail.emission_energy_multiplier = 1.3 if brake_lights else 0.26 if headlights_on else 0.0


func _drive(delta: float) -> void:
	_control_age += delta
	_rebound_time = maxf(0.0, _rebound_time - delta)
	_sample_ground()
	var grounded := _contact_count >= 2 or is_on_floor()
	var normal := _ground_normal if grounded else Vector3.UP
	var angle := normal.angle_to(Vector3.UP)
	var slope_grip := 0.48 if civilian_style=="offroad" else 0.25
	var grip := lerpf(1.0, slope_grip, smoothstep(deg_to_rad(16.0), TRACTION_LIMIT, angle))
	# Schaden macht den Wagen nicht langsamer; platte Reifen lenken nur schlechter.
	var steer_grip := grip * lerpf(0.6, 1.0, tire_health / 100.0)
	var driver_controls := driver_id != 0 and _door_time <= 0.0 and _control_age < 0.35
	var active := engine_on and driver_controls
	var throttle := _controls.y if active else 0.0
	if engine_on:
		fuel = maxf(0.0, fuel - (0.045 + absf(throttle) * 0.44 + (1.0 - condition.w / 100.0) * 0.22) * delta)
		if not _can_run():
			_stop_engine()
			throttle = 0.0
	var braking := driver_controls and _controls.z > 0.5
	# Mit der Handbremse bricht das Heck aus. Danach hält Gas den Drift, Gegenlenken fängt ihn wieder ein.
	var angle_now := atan2(_side_speed, maxf(0.1, absf(speed)))
	if not grounded or not driver_controls or tire_health <= 0.0 or speed < 5.0:
		_drifting = false
	elif braking and absf(_controls.x) > 0.20 and speed > 6.5:
		_drifting = true
	elif _drifting and (throttle < 0.1 or absf(angle_now) < 0.10 and absf(_controls.x) < 0.3 and not braking):
		_drifting = false
	var drift := _drifting
	var service_brake := braking and not drift
	brake_lights = braking or (absf(speed) > 0.5 and throttle * speed < 0)
	if grounded and driver_controls and absf(speed) > 0.15:
		var steer := 1.0
		if drift:
			steer = (1.45 if braking else 1.12) + _drift_bonus
			# Je weiter er quer steht, desto weniger dreht er noch ein. So gibt es keinen Dreher.
			if _controls.x * angle_now < 0.0:
				steer *= 1.0 - smoothstep(0.55, 0.95, absf(angle_now))
		var turned := -_controls.x * signf(speed) * minf(absf(speed) * 0.8, 1.65) * steer_grip * delta * steer
		_heading += turned
		if drift:
			# Der Schwung bleibt, wo er hinzeigte, nur die Nase dreht sich.
			var pushed := Vector2(speed, _side_speed).rotated(turned)
			speed = pushed.x
			_side_speed = pushed.y
	if pit_spin != 0.0:
		if grounded and absf(speed) + absf(_side_speed) > 2.0:
			var push := pit_spin * delta
			_heading += push
			var thrown := Vector2(speed, _side_speed).rotated(push)
			speed = thrown.x * (1.0 - 0.35 * delta)
			_side_speed = thrown.y
		# Nase dreht nach links (positiv): rechts gegenlenken hilft.
		var saved := maxf(0.0, _controls.x * signf(pit_spin)) if driver_controls else 0.0
		pit_spin = move_toward(pit_spin, 0.0, (1.7 + saved * 4.5) * delta)
	var facing := Vector3.FORWARD.rotated(Vector3.UP, _heading)
	var forward_on_ground := facing.slide(normal).normalized()
	var right_on_ground := forward_on_ground.cross(normal).normalized()
	var slope_pull := (Vector3.DOWN * GRAVITY).slide(normal)
	var travel := Vector3.ZERO
	if grounded:
		var parked := driver_id == 0 and absf(speed) < 0.65 and angle < TRACTION_LIMIT
		if service_brake or parked:
			speed = move_toward(speed, 0.0, (20.0 if service_brake else 10.0) * delta)
			_side_speed = move_toward(_side_speed, 0.0, 12.0 * delta)
		elif pit_spin != 0.0:
			_side_speed *= exp(-0.8 * delta)
		elif drift:
			var before := Vector2(speed, _side_speed).length()
			_side_speed *= exp(-(0.55 if braking else 1.45) * delta)
			# Was seitlich verloren geht, schiebt zum größten Teil wieder nach vorn.
			var kept := lerpf(before, Vector2(speed, _side_speed).length(), 0.35)
			speed = sqrt(maxf(0.0, kept * kept - _side_speed * _side_speed))
			var loss := lerpf(4.0, 2.2, clampf(_drift_bonus * 2.0, 0, 1)) if braking else 0.0
			speed = move_toward(speed, 0.0, loss * delta) if braking else move_toward(speed, top_speed() * 0.94, throttle * 5.5 * cos(angle_now) * delta)
			for wheel in wheel_entities:
				wheel.set_health(wheel.health - delta * (0.16 - _durability * 0.12))
		elif _rebound_time <= 0.0:
			var target := (top_speed() if throttle >= 0 else REVERSE_SPEED) * throttle
			var accel := 9.5 * grip if not is_zero_approx(throttle) else 4.2
			speed = move_toward(speed, target, accel * delta)
			var grade_pull := slope_pull.dot(forward_on_ground)
			if grade_pull * throttle < 0.0:
				grade_pull *= 1.0 - clampf(absf(throttle) * grip * 1.6, 0.0, 0.9)
			speed = clampf(speed + grade_pull * delta, -REVERSE_SPEED * 1.35, top_speed() if is_in_group("county_emergency_car") else maxf(MAX_SPEED * 1.15, top_speed()))
			_side_speed = lerpf(_side_speed, slope_pull.dot(right_on_ground) * (1.0 - grip) * 0.75, 1.0 - exp(-5.0 * delta))
		travel = forward_on_ground * speed + right_on_ground * _side_speed
		var sideways := atan2(_side_speed, absf(speed)) if absf(speed) > 3.0 or absf(_side_speed) > 2.0 else 0.0
		slip = sideways if drift or pit_spin != 0.0 or absf(sideways) > 0.25 else 0.0
		if service_brake and absf(speed) > 7.0:
			slip = 0.16
		velocity = travel
	else:
		slip = 0.0

	var chassis_up := global_basis.y.lerp(normal, 1.0 - exp(-8.0 * delta)).normalized()
	global_basis = Basis.looking_at(facing.slide(chassis_up).normalized(), chassis_up)
	if grounded and _rebound_time <= 0.0:
		_step_over_low_obstacle(travel * delta)
	velocity.y -= GRAVITY * delta
	var incoming := velocity
	move_and_slide()
	_resolve_impacts(incoming, forward_on_ground, right_on_ground)
	if global_position.y < -15.0:
		global_transform = _initial_transform
		_heading = horizontal_heading()
		speed = 0.0
		velocity = Vector3.ZERO
		_side_speed = 0.0


func _step_over_low_obstacle(motion: Vector3) -> void:
	if motion.length_squared() < 0.000004:
		return
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, motion, hit) or hit.get_normal().y > 0.4:
		return
	var collider: Object = hit.get_collider()
	if collider is Node and (collider.is_in_group("county_actor") or collider.is_in_group("county_vehicle") or collider.has_method("knock_down") or collider.has_meta("saplings")):
		return
	var raised := global_transform
	var lift := Vector3.UP * STEP_HEIGHT
	if test_move(raised, lift):
		return
	raised.origin += lift
	if test_move(raised, motion):
		return
	raised.origin += motion
	var landing := KinematicCollision3D.new()
	if test_move(raised, -lift * 1.15, landing) and landing.get_normal().y > 0.60:
		var rise := STEP_HEIGHT + landing.get_travel().y
		if rise > 0.012:
			global_position.y += rise + 0.005


func _resolve_impacts(incoming: Vector3, forward: Vector3, right: Vector3) -> void:
	for index in get_slide_collision_count():
		var hit := get_slide_collision(index)
		if hit.get_normal().y > cos(floor_max_angle):
			continue
		var normal := Vector3(hit.get_normal().x, 0, hit.get_normal().z).normalized()
		var approach := -incoming.dot(normal)
		if approach <= 0.12:
			continue
		var direction := Vector3(incoming.x, 0, incoming.z).normalized()
		var other = hit.get_collider()
		if other is Resident and approach >= 1.5:
			if other.hit_by_vehicle(self,direction,approach):
				speed *= lerpf(0.90,0.97,clampf(approach/20.0,0,1))
				return
		if approach >= 3.6 and other is CharacterBody3D and other.is_in_group("county_vehicle"):
			other._damage(approach * 0.67,0.2)
			world_site().get_parent().population.traffic_collision(self,other,approach)
		if approach >= 1.8 and world_site().knock_vehicle_obstacle(hit, direction):
			speed *= 0.85
			condition.x = maxf(0.0, condition.x - approach * 0.07)
			if not _can_run():
				_stop_engine()
			_publish_condition()
			return
		var lateral := Vector3(incoming.x, 0, incoming.z)
		var bounce := lateral.slide(normal) * 0.67 + normal * approach * (0.31 if approach >= 1.1 else 0.03)
		speed = bounce.dot(forward)
		_side_speed = bounce.dot(right)
		_drifting = false
		_rebound_time = 0.24 if approach >= 1.1 else 0.035
		if approach >= 2.7:
			_damage(approach, maxf(0.0, forward.dot(-normal)))
		return


const TOUGHNESS := 0.30


func _damage(impact: float, front: float) -> void:
	if wrecked or race_safe:
		return
	# Autos stecken viel mehr weg als früher: Bei einem Rennen oder einer Verfolgung hält man durch.
	var resistance := (1.0 - clampf(_durability, 0.0, 0.59)) * TOUGHNESS
	condition.x = maxf(0.0, condition.x - maxf(0.0, impact - 2.0) * (0.73 + impact * 0.078) * resistance)
	condition.y = maxf(0.0, condition.y - maxf(0.0, impact - 4.0) * 2.3 * front * resistance)
	condition.z = maxf(0.0, condition.z - maxf(0.0, impact - 6.0) * 3.4 * front * resistance)
	condition.w = maxf(0.0, condition.w - maxf(0.0, impact - 4.0) * (1.6 - front * 0.53) * resistance)
	for wheel in wheel_entities:
		wheel.set_health(wheel.health - maxf(0.0, impact - 3.0) * 0.63 * resistance)
	if not _can_run():
		_stop_engine()
	_publish_condition()


func _update_part_bonuses() -> void:
	_drift_bonus = 0.0
	_durability = 0.0
	if glass:
		glass.refresh()
	for id in installed_parts.values():
		var part := VehicleParts.item(id)
		_drift_bonus += part.get("drift", 0.0)
		_durability += part.get("durability", 0.0)
	for wheel in wheel_entities:
		var part := VehicleParts.item(wheel.part)
		_drift_bonus += float(part.drift) * 0.25
		_durability += float(part.durability) * 0.25


func _wheel_health() -> Vector4:
	var values := Vector4.ZERO
	for wheel in wheel_entities:
		values[wheel.index] = wheel.health
	return values


func _wheel_parts() -> Array[StringName]:
	var values: Array[StringName] = []
	for wheel in wheel_entities:
		values.append(wheel.part)
	return values


## Name des Modells für Anzeigen.
func model_title() -> String:
	return preload("res://citizen_car.gd").MODEL_NAMES.get(civilian_style,"Limousine")


func receive_bullet_damage(body_hits: int, wheels: Array[int], weapon: StringName) -> void:
	if not multiplayer.is_server() or wrecked or race_safe:
		return
	var style: StringName = preload("res://weapon_catalog.gd").weapon(weapon).style
	var pellet := style in [&"pump", &"tube", &"break"]
	var resistance := 1.0 - clampf(_durability, 0.0, 0.59)
	condition.x = maxf(0.0, condition.x - body_hits * (2.1 if pellet else 34.0 if weapon==&"anti_rifle" else 6.8) * resistance)
	for index in wheels:
		var wheel := wheel_entities[index]
		var armor: float = VehicleParts.item(wheel.part).durability
		wheel.set_health(wheel.health - (26.0 if pellet else 58.0) * (1.0 - armor))
	if condition.x <= 10.0:
		_update_damage_state(0.0)
	_publish_condition()


func _update_damage_state(delta: float) -> void:
	if wrecked:
		return
	if condition.x <= 0.0:
		_explode()
		return
	if not burning and condition.x <= 10.0:
		burning = true
		_refresh_damage_effect()
		_publish_condition()
	if not burning:
		return
	condition.x = maxf(0.0, condition.x - 0.86 * delta)
	if condition.x == 0.0:
		_explode()
	else:
		_burn_sync += delta
		if _burn_sync > 0.26:
			_burn_sync = 0.0
			_publish_condition()


func _explode() -> void:
	if multiplayer.is_server():
		var center := global_position+Vector3.UP*0.76
		var blame := int(get_meta("blame",driver_id))
		var ordnance: Node = world_site().get_parent().get("ordnance") if world_site() else null
		for actor in get_tree().get_nodes_in_group("county_actor"):
			if actor.health>0 and actor.global_position.distance_squared_to(center)<8.0*8.0:
				actor.receive_blast(center,8.0,blame)
				if ordnance:
					ordnance._count(actor,blame)
		if ordnance:
			# Oft brennt das Wrack weiter, dann muss die Feuerwehr kommen.
			if randf()<0.55:
				world_site().get_parent().fires.start(global_position+Vector3.UP*0.2,blame,0.5)
			ordnance._all(ordnance.car_blast,[center,[driver_id,passenger_id,rear_id].filter(func(peer): return peer>0)])
	wrecked = true
	burning = false
	hood_open = false
	speed = 0.0
	_side_speed = 0.0
	velocity = Vector3.ZERO
	headlights_on = false
	station = 0
	_stop_engine()
	passenger_id = 0
	rear_id = 0
	if driver_id != 0:
		_set_driver(0)
	else:
		_publish_state()
	_refresh_dashboard()
	_refresh_damage_effect()
	_play_blast()
	if not multiplayer.get_peers().is_empty():
		_play_blast.rpc()
	_publish_condition()
	_retire_wreck(_wreck_serial)


func _retire_wreck(serial: int) -> void:
	await get_tree().create_timer(10.0).timeout
	if serial==_wreck_serial and wrecked and not despawned:
		_hide_wreck()
		_publish_condition()


func _hide_wreck() -> void:
	despawned = true
	hide()
	if is_in_group("county_vehicle"):
		remove_from_group("county_vehicle")
	set_deferred("process_mode",Node.PROCESS_MODE_DISABLED)


@rpc("authority", "call_remote", "reliable")
func _play_blast() -> void:
	_damage_fx.blast()
	_blast_audio.play()


func _refresh_damage_effect() -> void:
	_damage_fx.set_state(burning, wrecked)
	_color_zones()
	if wrecked and _coated:
		_coat()


func _stop_engine() -> void:
	if engine_on:
		engine_on = false
		_refresh_dashboard()
		_publish_state()


func _sample_ground() -> void:
	_contact_count = 0
	var normal_sum := Vector3.ZERO
	var ignored: Array[RID] = [get_rid()]
	var space := get_world_3d().direct_space_state
	for index in _wheels.size():
		var wheel := _wheels[index]
		var contact := to_global(Vector3(wheel.position.x, 0.0, wheel.position.z))
		var query := PhysicsRayQueryParameters3D.create(contact + Vector3.UP * 0.76, contact - Vector3.UP * 0.39, collision_mask & ~16, ignored)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit.normal.y < 0.30:
			_suspension_target[index] = -0.17
			continue
		_contact_count += 1
		normal_sum += hit.normal
		_suspension_target[index] = clampf(hit.position.y - contact.y, -0.17, 0.16)
	if _contact_count > 0 and not normal_sum.is_zero_approx():
		_ground_normal = normal_sum.normalized()
	else:
		_ground_normal = get_floor_normal() if is_on_floor() else Vector3.UP


func _publish_state() -> void:
	if not multiplayer.get_peers().is_empty():
		_receive_state.rpc(driver_id, engine_on, headlights_on, station, _door_time,needs_hotwire,player_owned,passenger_id,_passenger_door_time,rear_id)


func _publish_condition() -> void:
	if not multiplayer.get_peers().is_empty():
		_receive_condition.rpc(condition, fuel, hood_open, _wheel_health(), _wheel_parts(), installed_parts, burning, wrecked, despawned, body_color, paint_job, mods, storage_level)


@rpc("authority", "call_remote", "reliable")
func _receive_condition(parts: Vector4, fuel_value: float, opened: bool, tires: Vector4, tire_parts: Array, upgrades: Dictionary, fire: bool, wreck: bool, vanished := false, paint_color := Color.TRANSPARENT, job: Variant = null, extras: Variant = null, room := Vector2i.ONE) -> void:
	set_storage_level(room)
	condition = parts
	fuel = fuel_value
	hood_open = opened
	for wheel in wheel_entities:
		wheel.part = tire_parts[wheel.index]
		wheel.set_health(tires[wheel.index])
	installed_parts = upgrades
	_update_part_bonuses()
	burning = fire
	wrecked = wreck
	var recolor: bool = job is Dictionary and job!=paint_job
	if paint_color.a>0.0 and paint_color!=body_color:
		var kept := paint_job
		set_body_paint(paint_color)
		paint_job = kept if not job is Dictionary else {}
		recolor = true
	if recolor:
		set_paint_job(job if job is Dictionary else paint_job)
	else:
		_refresh_damage_effect()
	if extras is Dictionary and extras!=mods:
		set_mods(extras)
	if vanished and not despawned:
		_hide_wreck()


@rpc("authority", "call_remote", "reliable")
func _receive_state(peer: int, running: bool, lamps: bool, radio_station: int, door_timer: float, hotwire := false, owned := false, passenger := 0, passenger_timer := 0.0, rear := 0) -> void:
	if passenger_id!=passenger or rear_id!=rear:
		_latch.play()
	passenger_id = passenger
	rear_id = rear
	_passenger_door_time = passenger_timer
	needs_hotwire = hotwire
	if owned:
		player_owned = true
	if (peer != 0 or owned) and traffic_mode:
		player_owned = true
		traffic_mode = false
		_traffic_end()
	if driver_id != peer:
		_latch.play()
	driver_id = peer
	engine_on = running
	headlights_on = lamps
	station = radio_station
	_door_time = door_timer
	_refresh_dashboard()


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_motion(pose: Transform3D, speed_value: float, braking: bool, steering: float, spring: Vector4, fuel_value: float, sliding := 0.0) -> void:
	_remote_transform = pose
	if global_position.distance_squared_to(pose.origin) > 64.0:
		global_transform = pose
	speed = speed_value
	brake_lights = braking
	_controls.x = steering
	_suspension_target = spring
	fuel = fuel_value
	slip = sliding


func _refresh_dashboard() -> void:
	_display.text = STATIONS[station]
	if not traffic_mode:
		_engine.max_distance = 16.0
		_engine.volume_db = -20.0
	if engine_on and not _engine.playing:
		_engine.play()
	elif not engine_on:
		_engine.stop()
	var frequency := &"radio_a" if station == 1 else &"radio_b"
	if station == 0:
		_radio.stop()
	elif _radio.stream != Sounds.track(frequency) or not _radio.playing:
		_radio.stream = Sounds.track(frequency)
		_radio.play()
	for skin in _head_skins:
		skin.emission_energy_multiplier = 1.4 if headlights_on else 0.0
