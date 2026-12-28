extends SceneTree
## Gassen: Szenen entstehen rund um den Spieler, jede anders, Leute reden, Kleingeld, Flucht vor der Waffe, Welt-XP.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label, "" if w==null or w.crime.wanted(1)==0 else "   [gesucht: %d]" % w.crime.wanted(1))
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call(): return true
		await physics_frame
	return cond.call()
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); before.make_current()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF
	var spots: Array = w.city.infill.spots
	check(spots.size()>1000 and w.alleys.talk.size()>=35,"%d Plätze, %d Szenen" % [spots.size(),w.alleys.talk.size()])
	var themes := {}
	for s in spots: themes[s[4]] = true
	check(themes.size()==14,"14 Themen")
	# Von allein: rund um den Spieler, nie vor seinen Augen, immer andere
	var spot: Array = spots.filter(func(s): return s[4]=="bunt" and s[3]>3.0)[6]
	p.teleport_on_foot(w.population._ground(Vector2(spot[0]+sin(spot[2])*1.5,spot[1]+cos(spot[2])*1.5))+Vector3.UP*0.95)
	check(await until(func(): return w.alleys.scenes.size()>=3,1500),"von allein kommen Leute (%d Szenen)" % w.alleys.scenes.size())
	var keys: Array = w.alleys.scenes.values().map(func(s): return s.key)
	var unique := {}
	for k in keys: unique[k] = true
	check(unique.size()==keys.size(),"alle verschieden: %s" % ", ".join(keys))
	await frames(600)
	check(w.extras.of(&"alley").size()<=16,"nicht zu viele auf einmal (%d)" % w.extras.of(&"alley").size())
	w.alleys._tick = INF
	for id in w.alleys.scenes.keys(): w.alleys.remove(id)
	# Alle Szenen einmal aufbauen
	var broken := []
	var at := Vector3(spot[0],0,spot[1]); var turn := Basis(Vector3.UP,spot[2])
	for key in w.alleys.talk:
		var id: int = w.alleys.stage(key,spot); await frames(3)
		if w.alleys.scenes[id].ids.is_empty(): broken.append(key)
		if key in ["pause_bau","obdach_nett","trinker","clique","sprayer","rentner","obdach_gruppe","obdach_schlaeft","nachbarn","karten","haendler","paar"]:
			await frames(120 if shots else 2); await shot("g_"+key,at+turn*Vector3(1.6,1.75,4.3),at+turn*Vector3(0,0.75,0.6))
		w.alleys.remove(id); await frames(1)
	check(broken.is_empty(),"alle Szenen lassen sich aufbauen %s" % [broken])
	# Gespräch, Kleingeld
	var talkers: int = w.alleys.stage("nachbarn",spot)
	check(await until(func(): return w.extras.of(&"alley").any(func(r): return r.actor.has_node("Blase") and r.actor.get_node("Blase").visible),900),"sie unterhalten sich")
	w.alleys.remove(talkers); await frames(3)
	var poor: int = w.alleys.stage("obdach_nett",spot); await frames(10)
	var man: Dictionary = w.extras.all[w.alleys.scenes[poor].ids[0]]
	p.teleport_on_foot(man.actor.global_position+turn*Vector3(0,0.95,1.5)); p._view_yaw = spot[2]; await frames(10)
	check(w.alleys.beggar(p)==man.actor,"Kleingeld geben wird angeboten")
	w.market.reward(1,100,0,"Test"); var purse: int = w.market.account(1).money; var before: int = w.world_xp.points
	w.alleys.give(p); await frames(5)
	check(w.market.account(1).money==purse-5 and w.world_xp.points==before+2 and w.alleys.beggar(p)==null,"$5 weg, Dank, Welt-XP")
	w.alleys.remove(poor); await frames(3)
	# Bewaffnet und maskiert: alle laufen weg
	var crowd: int = w.alleys.stage("deal",spot); await frames(5)
	w.crime.force_mask(1); p.gear._weapons[&"pistol"] = {"loaded":7,"parts":{},"zoom":{}}; p.gear.equip_weapon(&"pistol")
	await frames(5)
	if w.characters.armed(p):
		check(await until(func(): return w.extras.of(&"alley").all(func(r): return r.data.phase!="calm"),200),"vor der Waffe laufen sie weg")
	else: print("DBG keine Waffe")
	w.alleys.remove(crowd)
	# Welt-XP: Stufe, Leiste, Speichern
	w.world_xp.points = 0; w.world_xp.gain(130,"Test"); await frames(2)
	check(w.world_xp.level()==1 and w.world_xp.unlocked("Unterstadt") and not w.world_xp.unlocked("Schmugglerkai") and w.world_xp.bar().share<0.1,"Stufe 1 öffnet die Unterstadt")
	var saved: Dictionary = preload("res://county_checkpoint.gd").county(w)
	check(saved.world_xp==130,"steht im Spielstand")
	print("failures: %d" % failures); quit(1 if failures else 0)
