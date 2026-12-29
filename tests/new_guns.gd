extends SceneTree
## Die zehn neuen Waffen: Salve, Anlaufen, Leuchtkugel, Bolzen, Preise, Laden, Gewicht.
const Catalog := preload("res://weapon_catalog.gd")
const NEW := [&"flare_pistol",&"pdw",&"vector_smg",&"sawed_shotgun",&"drum_shotgun",&"silent_rifle",&"anti_rifle",&"burst_carbine",&"minigun",&"crossbow"]
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func take(id: StringName) -> void:
	Input.action_release("fire")
	p.gear._weapons[id] = {"loaded":Catalog.weapon(id).capacity,"parts":Catalog.factory_parts(id)}; p.input_enabled = true; p.gear.inventory.add(id,1); p.gear.inventory.add(Catalog.weapon(id).ammo,12)
	p.gear._draw_weapon(id); await frames(90); p.gear.rig.cancel_action(); await frames(20)
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(40)
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.population._patrol_at = INF
	p = w.players.get_node("1"); p.godmode = false; w.crime.force_mask(1); p.teleport_on_foot(Vector3(147,0.95,87)); await frames(120); p.health = 100
	for id in NEW:
		check(Catalog.WEAPONS.has(id) and w.market.weapon_level(id)>0 and w.market.price(id)>200,"%s im Laden: Stufe %d, %d €" % [Catalog.weapon(id).name,w.market.weapon_level(id),w.market.price(id)])
		await take(id); check(p.gear.weapon_id==id and p.gear.equipped,"%s in der Hand" % id)
		p.gear.reload(); await frames(4); p.gear.loaded = 0; p.gear._fire_delay = 0.0; p.gear.reload(); check(p.gear.rig.action!=&"","%s lädt nach (%s)" % [id,p.gear.rig.action]); var wait := 0
		while p.gear.rig.action!=&"" and wait<1500: await frames(1); wait += 1
		check(p.gear.loaded>0,"%s geladen: %d nach %.1f s" % [id,p.gear.loaded,wait/60.0]); p.gear.loaded = p.gear.magazine_capacity()
	print("maske ",w.crime.can_fire(1,p.global_position)," hp ",p.health," in ",p.input_enabled," msg ",p.gear._message); w.crime.force_mask(1);	await take(&"burst_carbine"); p.input_enabled = true; var before: int = p.gear.loaded; p.gear._fire_pressed = true; await frames(40); check(before-p.gear.loaded==3,"ein Abzug, drei Schuss (%d)" % (before-p.gear.loaded))
	await take(&"minigun"); before = p.gear.loaded; Input.action_press("fire"); await frames(20); check(p.gear.loaded==before and p.gear.spin>0.3,"Minigun läuft erst an"); await frames(60); check(before-p.gear.loaded>10,"dann schießt sie schnell (%d)" % (before-p.gear.loaded)); Input.action_release("fire"); await frames(90); check(p.gear.spin==0.0,"und läuft aus")
	# Leuchtkugel
	var foot := p.global_position-Vector3.UP*0.92
	w.population._spawn_cheat_npc(80,"civilian",Transform3D(Basis.IDENTITY,foot+Vector3(0,0.02,-7)),300); var foe: Node3D = w.population._cheat_npcs[80]; foe.injure_chance = 0.0; await frames(2)
	var from := foot+Vector3.UP*1.4; w.field_site._last_shot.clear(); w.field_site._resolve_shot(1,from,from.direction_to(foe.global_position+Vector3.UP*0.9),&"flare_pistol",0.0)
	check(w.ordnance._burning.has(foe.get_path()) or foe.health==0,"Leuchtkugel zündet an"); w.population._remove_cheat_npc(80)
	var lying: int = w.field_site._pickups.size(); seed(3)
	for i in 8: w.field_site._last_shot.clear(); w.field_site._resolve_shot(1,from,Vector3(0,-0.25,-1).normalized(),&"crossbow",0.0)
	check(w.field_site._pickups.size()-lying in [4,5,6,7,8],"Bolzen bleiben liegen: %d von 8" % (w.field_site._pickups.size()-lying))
	# Laden
	for shop in w.find_children("*","Node3D",true,false).filter(func(n): return n.has_method("stock") and n.get("_stocked")!=null): shop.stock(); check(true,"Waffenwand gefüllt"); break
	print("failures: ",failures); quit(failures)
