extends SceneTree
## Spieler als Ragdoll: Explosion, Auto, Sturz, Wand, Brüche, Verband. Mit -- shots: Bilder.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var t: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var cam: Camera3D = null
	var before := root.get_camera_3d()
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 2: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); before.make_current()
func rest() -> void:
	for i in 900:
		if not t.active(1): return
		await physics_frame
func fresh(at: Vector3) -> void:
	await rest()
	p.health = 100; p._reset_body_health(); p.hud.health = 100
	p.teleport_on_foot(at); await frames(40)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(11)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); t = w.tumble
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	var r: Vector2 = w.field_site.RANGE_CENTER
	var base := Vector3(r.x,0,r.y)
	var g: Dictionary = w.ordnance._ray(base+Vector3.UP*30,base+Vector3.DOWN*30)
	base.y = g.position.y
	base += Vector3(0,0,-14)
	for target in w.field_site.find_children("*","StaticBody3D",true,false):
		if target.has_meta("target_index"): target.collision_layer = 0
	await fresh(base+Vector3(0,1,8))
	# Explosion
	w.ordnance.explode(p.global_position+Vector3(3.6,-0.6,0),7.0,0,Vector3.UP,1.0,null)
	await frames(3)
	print("nach Knall ",p.health," aktiv ",t.active(1))
	check(p.health>0 and t.active(1) and not p.model.visible,"Explosion wirft den Spieler um")
	var start := p.global_position
	await frames(12); await shot("knall_a"); await frames(20); await shot("knall_b",p.global_position+Vector3(3,1.5,3),p.global_position)
	await rest()
	check(not t.active(1) and p.global_position.x<start.x-0.8 and p.camera.current,"fliegt weg und steht wieder auf (%.1f m, %d Leben)" % [start.distance_to(p.global_position),p.health])
	await frames(40)
	check(p.is_on_floor() and p._posture.x<0.5,"steht wieder auf eigenen Füßen")
	# Auto
	await fresh(base+Vector3(0,1,8))
	var car: Node3D = preload("res://field_car.gd").new()
	car.name = "Rammbock"; w.add_child(car)
	car.set_physics_process(false)
	for i in 90:
		car.global_position = Vector3(p.global_position.x,base.y+0.1,base.z+22-i*0.2) if not t.active(1) else car.global_position-Vector3(0,0,0.2)
		await physics_frame
		if t.active(1) and i%8==0 and i<80: await shot("auto_%d" % i,p.global_position+Vector3(6,1.5,1),p.global_position)
	check(p.health<100,"Auto erwischt den Spieler (%d Leben)" % p.health)
	car.queue_free()
	await rest()
	check(p.global_position.z<base.z+6.0,"Auto wirft ihn nach vorn")
	# Sturz vom Balkon
	await fresh(base+Vector3(0,1,8))
	p.health = 100
	p.global_position = base+Vector3(2,9.5,8); p.velocity = Vector3.ZERO
	var fell := false
	for i in 400:
		await physics_frame
		if t.active(1): fell = true; break
	check(fell,"tiefer Sturz wird zur Ragdoll")
	await frames(10); await shot("sturz",p.global_position+Vector3(4,0,4),p.global_position)
	await rest()
	check(p.health<100 and p.health>0,"Sturz aus 9 m tut weh (%d Leben, Brüche %s)" % [p.health,p.broken])
	# Wand: zerplatzt
	await fresh(base+Vector3(0,1,8))
	var wall := StaticBody3D.new(); var shape := CollisionShape3D.new(); shape.shape = BoxShape3D.new(); shape.shape.size = Vector3(8,5,0.3); wall.add_child(shape)
	var look := MeshInstance3D.new(); look.mesh = BoxMesh.new(); look.mesh.size = Vector3(8,5,0.3); wall.add_child(look)
	w.add_child(wall); wall.global_position = base+Vector3(0,2.5,2)
	await frames(3)
	t.knock(Vector3(0,3,-9)); await rest()
	check(p.health>0,"leichter Aufprall an der Wand überlebbar (%d)" % p.health)
	await fresh(base+Vector3(0,1,8))
	t.knock(Vector3(0,2,-27))
	for i in 120:
		await physics_frame
		if p.health<=0: break
	check(p.health==0 and not t.active(1),"mit Vollgas an die Wand: tot")
	await frames(20); await shot("platsch",base+Vector3(2.5,2.2,7.5),base+Vector3(0,1.4,2)); await frames(50); await shot("platsch_b",base+Vector3(2.5,2.2,7.5),base+Vector3(0,1.0,2))
	for i in 900:
		await physics_frame
		if p.health>0: break
		p.wake_clock(1.0/60.0)
	check(p.health>0 and p.broken.is_empty(),"lebt wieder")
	# Brüche und Verband
	wall.queue_free()
	await fresh(base+Vector3(0,1,8))
	p.break_bone(&"left_leg"); p.break_bone(&"right_arm")
	check(p.hud.injuries==9,"Anzeige kennt die Brüche")
	p.lose_arm(Vector3(2,1,0)); await frames(5)
	check(p.lost_arm and not p.model._arms[0].visible and p.gear.rig.one_handed,"Arm ab")
	p.gear.receive_stack(&"pistol",1,{}); p.gear.equip_weapon(&"pistol"); await frames(30)
	p._set_third_person(true); await frames(10); await shot("arm_ab",p.global_position+Vector3(-1.5,0.6,-2.4),p.global_position+Vector3.UP*0.2)
	p._set_third_person(false); await frames(3); await shot("arm_ab_ich")
	check(not p.gear.use_medicine(),"ohne Verband geht nichts")
	p.gear.receive_stack(&"bandage",2,{}); p.gear.receive_stack(&"first_aid",1,{}); p.health = 50
	check(p.gear.use_medicine(p.gear.inventory.slots.find_custom(func(s): return s.item==&"bandage")),"Verband")
	await frames(60); await shot("verband"); await frames(110)
	check(p.broken.size()==1 and p.health==80 and p.lost_arm,"Verband heilt einen Bruch (%s, %d)" % [p.broken,p.health])
	check(p.gear.use_medicine(),"Kasten"); await frames(270)
	check(p.broken.is_empty() and not p.lost_arm and p.model._arms[0].visible and p.health==100 and p.hud.injuries==0,"Kasten heilt alles")
	print("failures ",failures)
	quit(failures)
