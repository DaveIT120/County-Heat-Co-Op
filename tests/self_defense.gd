extends SceneTree
## Notwehr: Wer eine Schlägerei anfängt, darf auch mit der Waffe sterben, ohne dass es Sterne gibt. Unbeteiligte zählen weiter.
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func person(slot: int, at: Vector3, kind := "civilian", yaw := 0.0) -> Node3D:
	w.population._spawn_cheat_npc(slot,kind,Transform3D(Basis(Vector3.UP,yaw),at),100); return w.population._cheat_npcs[slot]
func shoot(man: Node3D) -> void:
	w.population.gunshot(p.global_position,1)
	for i in 6:
		if man.health<=0: break
		man._spared_until = -1.0; man.lost_arms = 0; man.receive_shot(200,p.global_position,1,1.0,man.global_position+Vector3.UP*1.55)
	w.crime.killed(1,man.uniform,man.global_position+Vector3.UP)
func run() -> void:
	seed(4); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.population._patrol_at = INF; w.population._event_at = INF; w.alleys._tick = INF; w.events._wait = INF; w.kuro._raid = INF
	const S := Vector3(3,0.1,14); p.teleport_on_foot(S+Vector3(0,0.95,0)); w.crime.force_mask(1); await frames(10)
	# Notwehr vor Zeugen
	var thug := person(71,S+Vector3(0,0,-1.6),"civilian",PI); var witness := person(72,S+Vector3(-3,0,-4.0),"civilian",PI-0.6); await frames(10)
	w.brawl._begin(1,w.get_path_to(thug),0.0,-1.0,false,true); check(thug.has_meta("struck_first") and w.crime.defended(p.global_position),"er fängt an"); await frames(20)
	shoot(thug); check(thug.health<=0,"erschossen"); w.crime.evidence(1,p.global_position,witness,false,true)
	check(witness.call_progress<0.0,"Zeuge ruft nicht an"); await frames(60*22)
	check(w.crime.wanted(1)==0 and w.gore._scenes.is_empty(),"keine Sterne, kein Tatort (%d)" % w.crime.wanted(1))
	# Unbeteiligter in derselben Lage: zählt
	var innocent := person(73,S+Vector3(1.0,0,-2.4)); var other := person(74,S+Vector3(3,0,-4.0),"civilian",PI+0.6); await frames(10); shoot(innocent); w.crime.evidence(1,p.global_position,other,false,true)
	check(w.gore._scenes.size()>=1 and other.call_progress>=0.0,"Unbeteiligter tot: Tatort und Anruf (%d, %.1f, tot %s, gesehen %s)" % [w.gore._scenes.size(),other.call_progress,innocent.health<=0,w.crime._saw_murder(1,other)])
	w.crime.reset_session(); w.gore._scenes.clear(); w.crime.force_mask(1); await frames(5)
	# Wer sich nur wehrt, hat nicht angefangen; Polizisten nie
	var victim := person(75,S+Vector3(0,0,-1.6),"civilian",PI); await frames(5); victim.last_attacker = 1; w.brawl._end(1,""); w.brawl._begin(1,w.get_path_to(victim),0.0,-1.0,false,true); check(not victim.has_meta("struck_first"),"wehrt sich nur: zählt als Mord")
	var cop := person(76,S+Vector3(0.6,0,-1.6),"police",PI); await frames(5); w.brawl._end(1,""); w.brawl._begin(1,w.get_path_to(cop),0.0,-1.0,false,true); check(not cop.has_meta("struck_first"),"Polizisten zählen immer")
	print("failures: ",failures); quit(failures)
