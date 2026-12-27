extends SceneTree
## Aus dem Auto schießen, Autoscheiben mit fünf Stufen. Mit -- shots: Bilder.
const Parts := preload("res://vehicle_parts.gd")
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var cam: Camera3D = null
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.fov = 50; cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); p.camera.make_current()
func bullet(car: Node3D, from: Vector3, to: Vector3, weapon: StringName, peer := 1) -> void:
	w.field_site._last_shot.clear()
	p.global_position = from-Vector3.UP*0.6
	w.field_site._resolve_shot(peer,from,from.direction_to(to),weapon,0.0,true)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	var r: Vector2 = w.field_site.RANGE_CENTER
	var base := Vector3(r.x,0,r.y)
	var g: Dictionary = w.ordnance._ray(base+Vector3.UP*30,base+Vector3.DOWN*30)
	base.y = g.position.y if not g.is_empty() else 0.0
	var i := 0
	for style in ["","wagon","van","sport","pickup","supercar","bigvan"]:
		var car: Node3D = preload("res://field_car.gd").new()
		car.civilian_style = style
		car.name = "Test%d" % i
		w.add_child(car)
		car.global_position = base+Vector3(-9.0+i*3.0,0.35,0)
		await frames(20)
		p.set_physics_process(false)
		var eye: Vector3 = car.cabin_box().get_center()
		eye.y = car.cabin_box().end.y-0.16
		var inside: Vector3 = car.to_global(eye)
		var front: Vector3 = car.to_global(eye+Vector3(0.2,0.25,-4.5))
		var side: Vector3 = car.to_global(eye+Vector3(-3.0,0.0,0.0))
		check(car.glass.pane_for(front,inside)==0 and car.glass.pane_for(side,inside)==2,"%s: Scheiben erkannt" % style)
		var body: float = car.condition.x
		bullet(car,front,inside,&"pistol")
		check(car.glass.broken(0) and car.condition.x==body,"%s: Stufe 1 zerspringt sofort (%s)" % [style,car.glass.hurt])
		car.installed_parts[&"windshield"] = Parts.id_for(&"windshield",3)
		car.installed_parts[&"windows"] = Parts.id_for(&"windows",5)
		car.glass.repair([0,1,2,3]); car._update_part_bonuses()
		for n in 5: bullet(car,front,inside,&"pistol")
		check(not car.glass.broken(0) and car.glass.hurt.x>0.3 and not car.cabin_allows_shot(front,inside),"%s: Stufe 3 hält und schützt" % style)
		for n in 40: bullet(car,side,inside,&"pistol")
		check(not car.glass.broken(2) and not car.cabin_allows_shot(side,inside),"%s: Stufe 5 ist kugelsicher" % style)
		check(car.glass._labels.size()==(1 if style=="van" else 4),"%s: Schilder %d" % [style,car.glass._labels.size()])
		await shot("glas_%s" % style,car.to_global(Vector3(-2.1,1.7,-3.2)),car.to_global(Vector3(0,1.0,0)))
		var saved: Vector4 = car.glass.hurt
		car.glass.blast(1.0)
		check(car.glass.broken(0) and car.glass.broken(2) ,"%s: Explosion räumt alles ab" % style)
		if style=="wagon": await shot("glas_weg",car.to_global(Vector3(-2.1,1.7,-3.2)),car.to_global(Vector3(0,1.0,0)))
		check(car.workshop_error(&"windshield")=="" and car.apply_workshop_service(&"windshield") and car.glass.hurt.x==0.0 and Parts.level_of(car.installed_parts[&"windshield"])==3,"%s: Werkstatt setzt neue Scheibe ein" % style)
		check(car.apply_workshop_service(&"repair") and car.glass.hurt==Vector4.ZERO,"%s: Reparatur macht alle Scheiben heil" % style)
		# hinauslehnen
		p.set_physics_process(true)
		p.gear.receive_stack(&"pistol",1,{}); p.gear.receive_stack(&"light_carbine",1,{})
		car.driver_id = 1; car.traffic_mode = false; p.vehicle = car
		await frames(60)
		check(p._seat_engaged and p.car_pose>0.99,"%s: sitzt" % style)
		Input.action_press("aim_weapon"); await frames(30)
		check(p.lean>0.99 and p.gear.wants_aim() and int(preload("res://weapon_catalog.gd").weapon(p.gear.weapon_id).slot)==1,"%s: lehnt sich einhändig hinaus (%s)" % [style,p.gear.weapon_id])
		p._car_look_yaw = 0.5
		var before: int = p.gear.loaded
		var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true
		p.godmode = false; p.gear.lean_input(press,true); await frames(3); p.godmode = true
		check(p.gear.loaded==before-1 and car.condition.x>=99.9,"%s: schießt, ohne den eigenen Wagen zu treffen (%d>%d)" % [style,before,p.gear.loaded])
		if style in ["","wagon","van"]:
			await shot("lehnen_%s" % style)
			p.model.visible = true
			await shot("aussen_%s" % style,car.to_global(Vector3(-4.0,2.0,-3.0)),car.to_global(Vector3(-0.5,1.1,0)))
			p._car_look_yaw = 2.7; await frames(4); p.model.visible = true
			await shot("hinten_%s" % style)
			await shot("aussenh_%s" % style,car.to_global(Vector3(-4.0,2.0,-3.0)),car.to_global(Vector3(-0.5,1.1,0)))
		# Beifahrer mit langer Waffe
		car.driver_id = 0; car.passenger_id = 1; await frames(3)
		Input.action_release("aim_weapon"); await frames(20)
		check(p.lean==0.0 and p.model.position==Vector3.ZERO,"%s: sitzt wieder" % style)
		if style=="wagon":
			p.gear.equipped = false; p.gear._assigned[0] = &"light_carbine"
			Input.action_press("aim_weapon"); await frames(30)
			check(p.lean>0.99 and p.gear.weapon_id==&"light_carbine" and not p.gear.rig.one_handed,"Beifahrer nimmt die lange Waffe (%s, Sitz %d)" % [p.gear.weapon_id,p._passenger_seat])
			p._car_look_yaw = -0.6; await frames(4)
			await shot("beifahrer")
			p.model.visible = true
			await shot("beifahrer_aussen",car.to_global(Vector3(4.0,2.0,-3.0)),car.to_global(Vector3(0.5,1.1,0)))
			# Kugel trifft den Hinausgelehnten
			var at: Vector3 = p.lean_point()
			check(w.field_site._player_bullet_impact(p,at+Vector3(0,0.1,-8),at).is_finite(),"Hinausgelehnt kann man getroffen werden")
			Input.action_release("aim_weapon"); await frames(20)
			var face: Vector3 = car.to_global(car.to_local(p.global_position)+Vector3(0,0.42,0))
			check(not w.field_site._player_bullet_impact(p,front,car.to_global(eye+Vector3(0.3,0,-1.1))).is_finite(),"heile Scheibe schützt den Spieler")
			car.glass.set_hurt(Vector4(1,1,1,1))
			check(w.field_site._player_bullet_impact(p,face+car.global_basis*Vector3(0.0,0.6,-6),face-car.global_basis*Vector3(0,0.05,-0.6)).is_finite(),"kaputte Scheibe schützt nicht mehr")
		car.passenger_id = 0; await frames(70)
		p.vehicle = null
		i += 1
	print("failures ",failures)
	quit(failures)
