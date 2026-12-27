extends SceneTree
## Westen: Zusatzleben, Schutz je Kaliber, Tempo beim Rennen, Verschleiß.
const Outfits := preload("res://outfit_catalog.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Armor"); w.in_game = true; w._show_panel(null)
	for i in 60: await physics_frame
	var p: CharacterBody3D = w.players.get_node("1")
	var last := 1.0
	for entry in [[&"light_vest",25],[&"patrol_vest",50],[&"heavy_vest",100]]:
		p.gear.outfit[&"vest"] = &""; p.gear._outfit_changed(); p.gear._vest_left.clear()
		p.health = 100
		p.gear.receive_stack(entry[0],1,{})
		p.gear.wear(entry[0])
		check(p.armor==entry[1] and p.hud.armor_full==entry[1],"%s: +%d" % [Outfits.item(entry[0]).name,p.armor])
		var run_speed := Outfits.run_multiplier(entry[0])
		check(run_speed<last,"rennt langsamer (%.2f)" % run_speed); last = run_speed
		var hits := 0
		while p.gear.outfit[&"vest"]!=&"" and hits<60:
			p.apply_damage(20,p.global_position+Vector3.FORWARD*5,&"rounds",&"torso"); hits += 1
			if p.health<100 and p.gear.outfit[&"vest"]!=&"": break
			await physics_frame
		check(p.gear.outfit[&"vest"]==&"","hält %d Pistolentreffer, dann ist sie zerfetzt (Leben %d)" % [hits,p.health])
	check(Outfits.protection(&"heavy_vest",&"ammo_308")>Outfits.protection(&"light_vest",&"ammo_308"),"Schwere hält großes Kaliber besser")
	p.gear.receive_stack(&"heavy_vest",1,{}); p.gear.wear(&"heavy_vest")
	check(p.armor==100,"neue Weste ist frisch")
	p.health = 100
	p.apply_damage(30,p.global_position+Vector3.FORWARD,&"rounds",&"head")
	check(p.health==70 and p.armor==100,"Kopf ist ungeschützt")
	print("failures: ",failures)
	quit(failures)
