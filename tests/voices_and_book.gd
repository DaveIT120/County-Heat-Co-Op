extends SceneTree
## Jede Zeile einmal, Ruhe in Story-Szenen und beim Sterben, Festgenommene hinrichten, Enzyklopädie im Spielstand mit
## Zivilisten, Glasscheibe in der Werkstatt, Hände im Schritt.
const Voices := preload("res://voice_bank.gd")
const Book := preload("res://encyclopedia.gd")
const Beasts := preload("res://bestiary.gd")
const Vision := preload("res://county_vision.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	RenderingServer.render_loop_enabled = true
	for i in 90: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/b_%s.png" % title); RenderingServer.render_loop_enabled = false
func bubble(actor: Node3D) -> String:
	var label := actor.get_node_or_null("Blase") as Label3D
	return label.text if label and label.visible else ""
func run() -> void:
	RenderingServer.render_loop_enabled = false; seed(6)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.villains._tick = INF
	# Zeilen
	Voices.forget_lines(); var said := {}; var lines := ["a","b","c"]
	for i in 3: var l := Voices.fresh_line("x",lines); Voices.first_time("x",l); said[l] = true
	check(said.size()==3 and Voices.fresh_line("x",lines)=="","drei Zeilen, jede einmal, dann Ruhe"); check(Voices.fresh_line("y",lines)!="","ein anderer darf sie noch sagen")
	var S := Vector3(147,0,87); p.teleport_on_foot(S+Vector3.UP); await frames(20)
	var r: Dictionary = w.characters.place(&"tourist",S+Vector3(2,0,0)); await frames(5); Voices._talks.clear()
	w.extras.say(r,"Moin.",0.2); var first := bubble(r.actor); await frames(40); Voices._talks.clear(); w.extras.say(r,"Moin.",0.2); check("Moin" in first and bubble(r.actor)=="","NPC sagt dieselbe Zeile nicht noch einmal"); Voices._talks.clear(); w.extras.say(r,"Tach auch.",0.2); check("Tach" in bubble(r.actor),"eine andere schon")
	# Szene
	Voices._talks.clear(); Voices.speak(r.actor,"mann_1","Moin."); var mouth: AudioStreamPlayer3D = r.actor.get_node("Stimme3D"); check(mouth.playing,"redet"); Voices.set_scene(true); check(not mouth.playing,"Szene beginnt: Passant verstummt")
	Voices.speak(r.actor,"mann_1","Hallo."); check(not mouth.playing and not Voices.may_talk(S,1.0),"und bleibt still"); Voices.staged = true; Voices.speak(r.actor,"mann_1","Hallo."); Voices.staged = false; check(mouth.playing,"die Szene selbst darf reden"); Voices.set_scene(false); mouth.stop()
	check(not w.voice.story(),"gerade keine Szene"); w.intro.phase = "alley"; check(w.voice.story(),"Intro zählt als Szene"); w.intro.phase = ""; w.voice.settings.scenes = false
	# Laute
	var plan: Dictionary = w.cries._plan; check(plan.size()==5 and plan.values().all(func(v): return not v.has("tod") and v.schlag.size()>=5 and v.treffer.size()>=6 and v.feuer.size()>=4),"Ausrufe je Stimme, keiner fürs Sterben")
	var heard := {}
	for i in 60: w.cries._busy.erase(r.actor.get_instance_id()); w.cries._busy[r.actor.get_instance_id()] = [0,-1]; w.cries.cry(r.actor,"treffer"); var last: Array = w.cries._busy[r.actor.get_instance_id()]; heard[last[1]] = int(heard.get(last[1],0))+1
	var takes: Array = plan[w.cries.voice_of(r.actor)].treffer; check(range(takes.size()).all(func(i): return takes[i].size()<3 or int(heard.get(i,0))<=1),"„Ich blute!“ höchstens einmal je Person")
	w.cries._busy.clear(); w.cries.cry(r.actor,"treffer"); await frames(1)
	var loud := func(): return w.cries._sources.any(func(s): return s.playing and s.get_meta("id")==r.actor.get_instance_id())
	check(loud.call(),"getroffen: ruft")
	r.actor.suffer(9999,S,1,0.2); await frames(2); check(r.actor.health==0 and not loud.call(),"tot: sofort still"); w.cries.cry(r.actor,"treffer"); check(not loud.call(),"und bleibt still")
	# Festgenommene
	w.crime.put_on_mask(1); var v: Dictionary = w.characters.place(&"neighbor",S+Vector3(0,0,-1.3)); await frames(3); v.actor.global_position = S+Vector3(0,0.02,-1.0); w.knockout.knock(v.actor,1); await frames(60); v.actor.ko = 2; w.population.publish_actor(v.actor); await frames(60); w.crime._state(1).stars = 0
	p._view_yaw = 0.0; p.teleport_on_foot(v.actor.global_position+Vector3(0,0.95,1.0)); await frames(30); OS.delay_msec(130); await frames(4); p.gear._gather_options(true,false)
	var ids: Array = p.gear._options.map(func(o): return o.id); check(ids.find(&"execute")==1 and p.gear._choice==0,"Hinrichten ist die zweite Möglichkeit: %s" % str(ids))
	p._crouched = true; OS.delay_msec(130); p.gear._gather_options(true,false); ids = p.gear._options.map(func(o): return o.id); check(ids.find(&"execute")==1,"geduckt auch: %s" % str(ids)); p._crouched = false
	w.execution.request(p,&"execute")
	await frames(300); check(v.actor.health<=0 or not is_instance_valid(v.actor),"und sie klappt")
	# Anruf und Faustkampf
	for e in w.extras.all.keys(): w.extras.remove(e)
	w.crime.put_on_mask(1); w.crime._state(1).stars = 0; w.crime._calls.clear()
	for how in ["schlag","kampf","gar nicht"]:
		var t: Dictionary = w.characters.place(&"neighbor",S+Vector3(0,0,-1.2)); await frames(4); w.crime._start_call(1,S,t.actor,true); check(w.crime._calls.has(1),"%s: ruft an" % how)
		if how=="schlag": t.actor.receive_strike(5,S,1,0.5)
		elif how=="kampf": w.brawl.fights[1] = {"foe":t.actor,"held":false,"hp":50.0,"most":50.0,"name":"Test","beat":{"kind":"rest","type":0,"side":1,"since":0.0,"secs":1.0},"guard":"mid","hint":"","turn":1.0,"at":t.actor.global_position}
		w.brawl.set_physics_process(false); await frames(4); check(w.crime._calls.has(1)==(how=="gar nicht"),"%s: %s" % [how,"Anruf läuft weiter" if how=="gar nicht" else "Anruf abgebrochen"])
		if how!="gar nicht": w.crime._start_call(1,S,t.actor,true); check(not w.crime._calls.has(1) and t.actor.call_progress<0.0,"%s: auch kein neuer Anruf" % how)
		w.brawl.fights.clear(); w.crime._calls.clear(); w.extras.remove(t.id); await frames(2)
	w.brawl.set_physics_process(true)
	# Enzyklopädie
	Book.import_state("test",{}); check(Book.export_state()=={"found":{},"beaten":{},"seen":{}},"neuer Spielstand: leer"); Book.find(&"gold_ingot"); Beasts.beat(&"officer"); Beasts.meet(&"granny"); var kept: Dictionary = w.progress_snapshot(); check(kept.book.found.has("gold_ingot") and kept.book.beaten.officer==1 and kept.book.seen.has("granny"),"steht im Spielstand")
	w._new_run("Zweiter"); check(not Book.found(&"gold_ingot") and Beasts.count(&"officer")==0 and not Beasts.seen(&"granny"),"zweiter Spielstand fängt leer an"); w.restore_progress(kept); check(Book.found(&"gold_ingot") and Beasts.count(&"officer")==1 and Beasts.seen(&"granny"),"erster wieder da")
	var file := ConfigFile.new(); file.set_value(w.profiles.active_id if w.profiles.active_id!="" else "gast","found",{"gold_watch":true}); file.save(Book.FILE); w.restore_progress({"uhrwerk":kept.get("uhrwerk",{})}); check(Book.found(&"gold_watch"),"alter Spielstand erbt die bisherige Enzyklopädie"); DirAccess.remove_absolute(ProjectSettings.globalize_path(Book.FILE)); Book.import_state("test",{})
	# Zivilisten
	w.crime._state(1).stars = 0; p.teleport_on_foot(S+Vector3.UP); p._view_yaw = 0.0; p.camera.rotation.x = 0.0
	for e in w.extras.all.keys(): w.extras.remove(e)
	await frames(10); Beasts._seen.clear(); var g: Dictionary = w.characters.place(&"granny",S+Vector3(0,0,6)); await frames(40); check(not Beasts.seen(&"granny"),"hinter dem Rücken zählt nicht"); g.actor.global_position = S+Vector3(0,0.02,-6); for i in 40: g.actor.global_position = S+Vector3(0,0.02,-6); await process_frame; await physics_frame
	check(Beasts.seen(&"granny"),"gesehen: steht in der Enzyklopädie"); var h: Dictionary = w.characters.place(&"hero",S+Vector3(0,0,9)); await frames(3); h.actor.suffer(9999,S,1,0.2); await frames(10); check(Beasts.seen(&"hero"),"umgebracht zählt auch")
	for id in w.characters.KINDS: check(Beasts.CIVILIANS.has(id) or Beasts.people().has(id),"%s hat einen Eintrag" % id) if not (Beasts.CIVILIANS.has(id) or Beasts.people().has(id)) else null
	for id in w.guests.KINDS: check(Beasts.CIVILIANS.has(id),"%s hat einen Eintrag" % id) if not Beasts.CIVILIANS.has(id) else null
	for id in Beasts.CIVILIANS: var m: Node3D = Beasts.model(w,id); if m.find_children("*","MeshInstance3D",true,false).is_empty(): check(false,"Modell %s" % id)
	else: pass
	for id in Beasts.CIVILIANS: Beasts._seen[String(id)] = true
	const Panel_ := preload("res://encyclopedia_panel.gd"); Panel_.tab = "Zivilisten"; w.field_menu.open(p.gear,false); w._show_panel(w.field_menu); w.field_menu.show_encyclopedia(); await frames(10)
	var cards: Array = w.field_menu.find_children("*","",true,false).filter(func(c): return c.has_meta("civilian")); check(cards.size()==Beasts.CIVILIANS.size(),"Reiter Zivilisten zeigt %d Karten" % cards.size()); await shot("zivilisten"); w._show_panel(null); Beasts._seen.clear()
	# Werkstatt
	var shop: Node3D = null
	for b in w.city.buildings:
		if b.get_meta("kind","")=="garage": shop = b; break
	p.teleport_on_foot(shop.to_global(Vector3(-2.64,1.0,2.0))); p._view_yaw = shop.rotation.y; await frames(240)
	var panes := get_nodes_in_group("county_security_glass").filter(func(g): return g.has_meta("counter_glass") and g.global_position.distance_to(shop.global_position)<20); check(not panes.is_empty(),"Glasscheibe in der Werkstatt")
	var keeper: Node3D = null
	for a in get_nodes_in_group("county_actor"):
		if a.profile.has("merchant") and shop.to_local(a.global_position).length()<12: keeper = a
	check(keeper!=null and Vision._sight_ray(shop.to_global(Vector3(-2.64,1.6,0.5)),keeper.global_position+Vector3.UP*1.5,w.get_world_3d().direct_space_state,[]).is_empty(),"Auftraggeber ist von der Halle aus zu sehen"); p.camera.rotation.x = -0.05; await shot("werkstatt")
	var rig: Node3D = keeper.find_children("MerchantRig","",true,false)[0]; Voices.forget_lines(); if rig.has_node("Stimme3D"): rig.get_node("Stimme3D").stop()
	w.market._hear_merchant("deal"); check(not rig.has_node("Stimme3D") or not rig.get_node("Stimme3D").playing,"beim Einbau schweigt er")
	# Hände
	var hand: Node = p.gear.rig; p.gear.set_equipped(false); var worst := 0.0; var opposite := 0; hand._motion = 0.0
	hand.step_phase = -1.0
	var before: Vector3 = hand._left.position
	for i in 240:
		hand.step_phase = fposmod(i/60.0*9.5*PI/2.13,TAU); hand.step_rate = PI/2.13; hand.update_view(1.0/60.0,true,9.5,true,true); if i>2: worst = maxf(worst,before.distance_to(hand._left.position)); before = hand._left.position
		if i>60 and (hand._left.position.y>-0.33)!=(hand._right.position.y>-0.33): opposite += 1
	check(worst<0.095,"Hände springen nicht (%.0f mm je Bild)" % (worst*1000)); check(opposite>120,"Arme schwingen gegengleich (%d von 179)" % opposite)
	print("failures: %d" % failures); quit(failures)
