extends SceneTree
## Totenkopf auf der Karte: weiß, solange die Sachen daliegen, rot, wenn die Polizei sie geholt hat (75 %).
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
	await frames(60)
	var p: CharacterBody3D = w.players.get_node("1")
	var remains: Node3D = w.remains
	var spot := Vector3(150,1.1,60)
	for round_index in 3:
		p.teleport_on_foot(spot); await frames(30)
		if round_index<2:
			p.gear.receive_stack(&"pistol",1,{}); p.gear.receive_stack(&"rounds",24,{})
		p.godmode = false
		var died := p.global_position
		p.apply_damage(500,p.global_position+Vector3(0,0,-2.5))
		p.godmode = true
		if round_index==2:
			check(remains.state==0,"Ohne Sachen kein Totenkopf")
			break
		check(remains.state==1 and remains.at.distance_to(died)<1.0 and remains.tint().g>0.9,"Weißer Totenkopf am Todesort")
		var record: Dictionary = remains._records[1]
		check(record.actions.size()>=2,"%d Gegenstände liegen da" % record.actions.size())
		for i in 900:
			if p.health>0: break
			await physics_frame
		if round_index==0:
			record.due = 0.0
			p.teleport_on_foot(spot+Vector3(5,0,0)); await frames(60)
			check(remains.state==1,"Steht ein Spieler daneben, sammelt niemand ein")
			p.teleport_on_foot(spot+Vector3(0,0,-90)); await frames(60)
			check(remains.state==2 and remains.tint().r>0.9 and remains.tint().g<0.5,"Danach roter Totenkopf")
			check(record.actions.all(func(id): return not w.field_site._pickups.has(id)),"Sachen sind weg")
			w._show_panel(w.county_map) if w.get("county_map") else null
			await frames(10)
			w._show_panel(null)
		else:
			record.due = INF
			for id in record.actions.duplicate(): w.field_site._consume_pickup(id,999,1)
			await frames(60)
			check(remains.state==0,"Alles zurückgeholt: Totenkopf weg")
	var taken := 0
	for i in 4000:
		remains._records.erase(1); remains._open[1] = [&"x"]; remains._finish(1,spot)
		taken += int(is_finite(remains._records[1].due))
	remains.reset_session()
	check(absf(taken/4000.0-0.75)<0.03,"Chance %.0f %%" % (taken/40.0))
	print("failures ",failures)
	quit(1 if failures else 0)
