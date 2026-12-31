extends SceneTree
## Neue Kampfbewegungen: jede Waffe, jeder Schlag, jede Deckung ohne Sprünge und Fehlwerte; Blocken mit der Klinge verletzt den Angreifer.
const Motion := preload("res://fight_motion.gd")
const Arms := preload("res://melee_arms.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
var b: Node
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func fresh(serial: int, kind := "civilian") -> Node3D:
	w.population._spawn_cheat_npc(serial,kind,Transform3D(Basis.IDENTITY,Vector3(3,0.1,14)),100); await frames(8)
	var foe: Node3D = w.population._cheat_npcs[serial]; foe.global_position = Vector3(3,0.1,14); p.teleport_on_foot(Vector3(3,1.05,15.3)); await frames(3); return foe
func run() -> void:
	# Bewegungen
	var items: Array = [&""]+Arms.ARMS.keys(); var wrong := 0; var jump := 0.0; var still := []
	for item: StringName in items:
		for kind in [0.4,0.6,0.8,1.0]:
			for side in [-1.0,1.0]:
				for back in [0.0,0.3]:
					var last := []; var far := 0.0
					for i in 101:
						var pose: Array = Motion.sample(item,Vector3(kind*side,2.0+i*0.01,back),1.0)
						for k in [1,3]:
							if pose[k].is_finite():
								if pose[k].length()>1.3: wrong += 1
								if not last.is_empty() and last[k].is_finite(): jump = maxf(jump,pose[k].distance_to(last[k])); far += pose[k].distance_to(last[k])
							elif k==1: wrong += 1
						for k in [2,4]:
							if pose[k].is_finite() and pose[k].length()<0.05: wrong += 1
						last = pose
					if far<0.5: still.append("%s %.1f" % [item,kind*side])
		for x in [-1.0,-0.5,0.0,0.5,1.0]:
			for y in [-1.0,0.0,1.0]:
				var pose: Array = Motion.sample(item,Vector3(x,0.0,3.0+y),1.0)
				if not pose[1].is_finite() or pose[2].is_finite() and absf(pose[2].length()-1.0)>0.02: wrong += 1
	check(wrong==0,"%d Waffen: alle Haltungen gültig (%d Fehler)" % [items.size(),wrong])
	check(jump<0.12,"keine Sprünge, größter Schritt %.3f m je Hundertstel" % jump)
	check(still.is_empty(),"jeder Schlag bewegt etwas %s" % str(still))
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(40)
	p = w.players.get_node("1"); b = w.brawl; b.set_meta("test",true); w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.population._patrol_at = INF
	var serial := 300
	for item: StringName in [&"katana",&"katanas",&"combat_knife",&"knife",&"baton",&"bat"]:
		serial += 1; var foe := await fresh(serial); p.health = 100
		p.gear.inventory.add(item,1); p.gear.hold_item(item); await frames(3)
		check(p.gear.held_item==item,"%s in der Hand" % item)
		b._begin(1,w.get_path_to(foe)); await frames(10); var e: Dictionary = b.fights[1]; e.skill = 0.0; e.hp = 100.0; e.most = 100.0
		b._set_guard(true); b.aim = Vector2(-1,0); await frames(20)
		b._set_beat(1,"wind",b.HOOK,-1,0.4); await frames(30)
		var health: int = p.health
		check(health==100,"%s: Haken geblockt" % item)
		check(e.hp<96.0 if Arms.blade(item) else e.hp==100.0,"%s: Angreifer %s (%.0f)" % [item,"schneidet sich" if Arms.blade(item) else "bleibt heil",e.hp])
		b._set_guard(false); var before: float = e.hp; b._set_beat(1,"wind",b.HOOK,-1,0.3); await frames(26); check(p.health<100 and e.hp==before,"%s: ohne Block trifft er mich" % item)
		if item==&"katana":
			p.health = 100; e.hp = 3.0; b._set_guard(true); b.aim = Vector2(-1,0); await frames(3); b._set_beat(1,"wind",b.HOOK,-1,0.3); await frames(26)
			check(not b.fights.has(1) and foe.health<=1,"an der Klinge verblutet, Kampf vorbei (%s, %d, %d, %.2f)" % [b.fights.get(1,{}).get("hp"),foe.health,p.health,foe.global_position.distance_to(p.global_position)]); b._set_guard(false)
		if b.fights.has(1):
			b._wait = 0.0; b._swing = {}; b.throw(b.OVER,1,1.4); var seen := 0.0; var low := INF
			for i in 30: await physics_frame; var tip: float = (p.gear.rig._carried.transform*Vector3(0,0,-0.3)).y; seen = maxf(seen,tip); low = minf(low,tip)
			check(seen-low>0.25,"%s: Schlag von oben geht weit (%.2f)" % [item,seen-low])
			b._end(1,"")
		w.population._remove_cheat_npc(serial); p.gear.hold_item(&"")
		for i in 200: if p.gear.rig._duel_weight>0.0: await physics_frame
		check(p.gear.rig._trails.is_empty() and p.gear.rig._duel_weight==0.0 and absf(p.camera.h_offset)<0.001,"%s: danach alles zurück (%d Schweife, %.2f, %.4f)" % [item,p.gear.rig._trails.size(),p.gear.rig._duel_weight,p.camera.h_offset])
	# Er weicht aus wie der Spieler mit Q und E
	serial += 1; var quick := await fresh(serial); p.health = 100; b._begin(1,w.get_path_to(quick)); await frames(40); var q: Dictionary = b.fights[1]; q.hp = 100.0; q.most = 100.0; q.skill = 1.0
	b._set_beat(1,"slip",0,1,0.46); await frames(4); b._land(1,b.HOOK,0,1.0); check(q.hp==100.0,"Haken von links geht ins Leere"); var tilted: float = quick.peek; b._land(1,b.HOOK,1,1.0); check(q.hp<92.0,"in den rechten Haken weicht er hinein (%.0f)" % q.hp); check(absf(tilted)>0.1,"er lehnt sich weg (%.2f)" % tilted)
	var slips := 0; var shifts := 0
	for i in 60:
		q.hp = 100.0; q.tilt = 0.0; q.slip_next = 0.0; b._set_beat(1,"rest",0,0,9.0,"mid"); q.cover_next = INF; q.hint = "left"; q.seen = ""; b._watch_hands(1,q); q.react_at = 0.0; b._watch_hands(1,q); if q.beat.kind=="slip": slips += 1
		else: shifts += 1
	check(slips>20 and shifts>10,"Könner: %d mal ausgewichen, %d mal geblockt" % [slips,shifts]); q.hint = ""; b._end(1,""); w.population._remove_cheat_npc(serial); await frames(5)
	# Außerhalb des Kampfmodus geblockt
	serial += 1; var other := await fresh(serial); p.gear.hold_item(&"katana"); p.health = 100; await frames(3); b._begin(1,w.get_path_to(other),0.0,0.0,false,true); await frames(4)
	check(b.fights.has(1) and not b.mine(),"er greift an, ich bin frei"); p.gear.fists._guard = true; Input.action_press(&"aim_weapon"); var had: float = b.fights[1].hp; b._set_beat(1,"wind",b.HOOK,1,0.3); await frames(26)
	check(p.health==100 and (not b.fights.has(1) or b.fights[1].hp<had),"rechte Maustaste: Klinge blockt und schneidet ihn")
	print("failures: ",failures); quit(failures)
