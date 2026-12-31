extends SceneTree
## Überfall und Wachen auf einem Grundstück mit Villa.
const Kits := preload("res://plot_kits.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds*12.0):
		if done.call(): return true
		await frames(5)
	return done.call()
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	p = w.players.get_node("1"); p.godmode = true; p.input_enabled = true; p.map_movement = true
	p.appearance = load("res://county_profiles.gd").sanitize({"id":"a".repeat(32),"name":"Test"})
	w.market.refund(1,60000000); w.purchase_home("plot_04"); await frames(4)
	var key := "plot_04"; var site: Node3D = w.plots.sites[key]
	p.teleport_on_foot(site.to_global(Vector3(0,1.2,site.half-3))); await frames(30)
	w.plots.editor.enter(key); w.plots.editor.raise(Kits.make("villa",90)); await until(func(): return site.ready_to_walk(),30.0); w.plots.editor.leave()
	check(await until(func(): return site.has_paths(),60.0),"Wege berechnet")
	var st: Node = w.staff; var raids: Node = w.raids
	var inside: Vector3 = site.walkable(site.to_global(Vector3(-4,0.3,-14))); print("Zimmer ",site.to_local(inside))
	st.ask("hire",key,0,{"role":"guard"}); st.ask("hire",key,0,{"role":"mercenary"}); await frames(90)
	check(w.extras.of(&"staff").size()==2,"zwei Wachen auf dem Grundstück")
	st.ask("point",key,st.of(key)[0].id,{"at":site.walkable(site.to_global(Vector3(0,0.3,14))),"turn":0.0}); st.ask("point",key,st.of(key)[0].id,{"at":inside,"turn":0.0})
	var seen := {}
	await until(func():
		for i in 2:
			if st.actor_of(st.of(key)[0]).global_position.distance_to(st.of(key)[0].points[i])<1.4: seen[i] = true
		return seen.size()==2,90.0)
	check(seen.size()==2,"Wache läuft durch Tür und Garten (%s)" % [seen.keys()])
	w.property_owners[key].furniture = [{"item":"safe","at":inside,"yaw":0.0,"built":-100.0,"id":55,"slots":[{"item":&"gold_ingot","quantity":1,"cell":Vector2i(0,0),"size":Vector2i(1,1)}]}]; w.furniture._sync(); await frames(30)
	p.teleport_on_foot(inside+Vector3(1.5,1.0,0)); await frames(20)
	check(raids.start(key,"gang",3) and raids.active[key].door>=6.0,"Überfall, Tür hält %.0f s" % raids.active[key].door)
	check(await until(func(): return raids.active.get(key,{}).get("alarm",false),120.0),"Alarm"); check(await until(func(): return not raids.active.has(key),200.0),"Überfall vorbei, Leute: %s" % [st.of(key).map(func(m): return st.state_of(m))])
	for one in st.of(key).duplicate(): st.ask("fire",key,one.id)
	p.teleport_on_foot(site.to_global(Vector3(site.half+30,1.2,site.half+20))); await frames(30); var money: int = w.market.account(1).money
	raids.start(key,"thief",2); var ways := {}
	check(await until(func():
		for r in raids.members(key): ways[r.data.stage] = site.to_local(r.actor.global_position).round()
		return int(w.market.account(1).money)<money,160.0),"Diebe kommen ins Haus und nehmen Geld %s" % [ways])
	check(await until(func(): return not raids.active.has(key),200.0),"und hauen ab")
	print("plot_raid failures=",failures); quit(failures)
