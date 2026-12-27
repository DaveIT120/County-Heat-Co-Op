extends SceneTree
## Kranichs Goldrevolver: zweite Waffe verschwindet mit der ersten, eigenes Nachladen und Ansehen, Fadenkreuz beim Zielen.
const GOLD := &"gold_revolvers"
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	preload("res://encyclopedia.gd").dry = true
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	var p: CharacterBody3D = w.players.get_node("1")
	p.godmode = true
	await frames(60)
	p.teleport_on_foot(Vector3(3,1.1,28)); p.input_enabled = true
	await frames(60)
	var gear: Node = p.gear
	var rig: Node = gear.rig
	gear.receive_stack(GOLD,1,{"parts":gear.Catalog.factory_parts(GOLD),"loaded":3})
	gear.inventory.add(&"ammo_357",18)
	gear.equip_weapon(GOLD)
	await frames(30)
	check(rig._weapon.visible and rig._twin.visible,"Beide Revolver in der Hand")
	Input.action_press("aim_weapon")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await frames(30)
	check(rig._ads_weight>0.9 and not p.hud._optical_crosshair,"Fadenkreuz bleibt beim Zielen")
	Input.action_release("aim_weapon")
	await frames(30)
	gear.reload()
	check(rig.action==&"reload" and is_equal_approx(rig._action_duration,2.3),"Eigenes Nachladen")
	var opened := false; var flew := false
	while rig.action==&"reload":
		opened = opened or rig._parts.magazine.position.x<rig._mag_rest.x-0.06 and rig._twin_parts.magazine.position.x>0.06
		flew = flew or rig._loaders.size()==2 and rig._loaders[0].visible and rig._loaders[1].visible
		await process_frame
	check(opened and flew,"Beide Trommeln offen, beide Schnelllader zu sehen")
	check(gear.loaded==12 and gear.inventory.count(&"ammo_357")==9,"12 Schuss geladen")
	await frames(3)
	check(not rig._loaders[0].visible and absf(rig._parts.magazine.position.x-rig._mag_rest.x)<0.001,"Danach alles wieder an seinem Platz")
	gear.inspect()
	check(rig.action==&"inspect" and is_equal_approx(rig._action_duration,3.4),"Eigenes Ansehen")
	while rig.action==&"inspect": await process_frame
	# Alles, wofür die Hände frei sein müssen
	rig.update_view(0.016,true,0.0,true,false,false,-1.0,1,Vector3.ZERO,Vector2(0.4,1.0))
	check(not rig._weapon.visible and not rig._twin.visible,"Beim Arbeiten sind beide weg")
	rig.update_view(0.016,true,0.0,true,false,false,-1.0,1,Vector3.ZERO,Vector2(0.4,-25.0))
	check(not rig._twin.visible,"Beim Würgen sind beide weg")
	await frames(10)
	check(rig._twin.visible,"Danach sind beide wieder da")
	gear.inventory.add(&"grenade",1)
	for i in gear.inventory.slots.size():
		if gear.inventory.slots[i].item==&"grenade": gear.hold_slot(i); break
	await frames(10)
	check(not rig._weapon.visible and not rig._twin.visible,"Gegenstand in der Hand: beide weg")
	gear.equip_weapon(GOLD)
	await frames(10)
	check(rig._twin.visible,"Wieder gezogen")
	gear.inventory.add(&"pistol",1); gear._weapons[&"pistol"] = {"parts":gear.Catalog.factory_parts(&"pistol"),"loaded":5}
	gear.equip_weapon(&"pistol")
	await frames(10)
	check(rig._weapon.visible and not is_instance_valid(rig._twin),"Andere Waffe: links nichts mehr")
	print("failures ",failures)
	quit(1 if failures else 0)
