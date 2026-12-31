extends SceneTree
## SCP-Reiter der Enzyklopädie, /enzyklopädie max, Leichen und Chaos beim Ausbruch.
const Beasts := preload("res://bestiary.gd")
const Book := preload("res://encyclopedia.gd")
var failures := 0
var w
var f
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what); failures += int(not ok)
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(n: String) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	RenderingServer.render_loop_enabled = true
	for i in 90: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_b_%s.png" % n); RenderingServer.render_loop_enabled = false
func cards() -> Array:
	return w.field_menu.find_children("*","",true,false).filter(func(c): return c.has_meta("scp"))
func button() -> Button:
	return w.field_menu.find_children("*","Button",true,false).filter(func(b): return b.text.ends_with("/18"))[0]
func open_book() -> void:
	w._show_panel(null); await frames(2); preload("res://encyclopedia_panel.gd").tab = "SCPs"; w.field_menu.open(w.players.get_node("1").gear,false); w._show_panel(w.field_menu); w.field_menu.show_encyclopedia(); await frames(8)
func run() -> void:
	# Braucht --fixed-fps 60
	RenderingServer.render_loop_enabled = false; root.size = Vector2i(1280,800); seed(11); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	for x in root.find_children("*","Window",true,false): x.hide()
	Book.import_state("test",{}); var p = w.players.get_node("1"); p.map_movement = true; p.godmode = true; f = w.facility
	await open_book(); check(button().text=="??? 0/18","vor dem ersten Besuch: %s" % button().text); check(cards().size()==18,"18 Kacheln"); await shot("zu"); w._show_panel(null)
	f.start_run(77); f._place(p,1,f.plan(1).place(f.plan(1).spots.spawn[0])+Vector3.UP*0.95,0.0); await frames(30); check(Beasts.site_known(),"Besuch schaltet die Seite frei"); w.bestiary.meet_scp("096"); check(Beasts.seen(&"scp_096") and Beasts.scp_progress().x==1,"erste Begegnung zählt")
	await open_book(); check(button().text=="SCPs 1/18","danach: %s" % button().text); await shot("eins"); w._show_panel(null)
	var kept: Dictionary = Book.export_state(); Book.import_state("x",{}); check(not Beasts.site_known(),"anderer Spielstand: wieder ???"); Book.import_state("test",kept); check(Beasts.seen(&"scp_096"),"liegt im Spielstand")
	w.players.get_node("1").gear.site.get_parent(); var chat: Node = root.find_children("*","",true,false).filter(func(n): return n.get_script()!=null and n.get_script().resource_path.ends_with("cheat_chat.gd"))[0]; chat._submit("/enzyklopädie max"); check(Beasts.scp_progress()==Vector2i(18,18) and Beasts.progress().x==Beasts.progress().y and Beasts.civil_progress().x==Beasts.civil_progress().y,"/enzyklopädie max")
	check(Book.TABS.all(func(t): return Book.progress(t).x==Book.progress(t).y),"alle Gegenstände frei")
	for id in Beasts.ANOMALIES: var holder := Node3D.new(); root.add_child(holder); Beasts.model(holder,id); if holder.find_children("*","MeshInstance3D",true,false).is_empty(): check(false,"Modell %s" % id); holder.free()
	await open_book(); await shot("alle"); cards()[0].pressed.emit(); await frames(4); await shot("akte"); w._show_panel(null)
	# Ausbruch
	f._place(p,1,f.plan(1).place(f.plan(1).spots.spawn[0])+Vector3.UP*0.95,0.0); f.run.breach = f.now()+1.0; f._events.sort_custom(func(a,b): return a.at<b.at); var shift: float = f._events.filter(func(e): return e.do=="breach")[0].at-f.now()-1.0
	for e in f._events: e.at -= shift
	var alive: int = f.crew.locals().size(); await frames(60*25); var dead: int = get_nodes_in_group("county_corpses").filter(func(c): return f.contains(c.global_position) or f.contains(c.torso().global_position)).size(); check(dead>=10,"%d Leichen nach 25 s (vorher %d Lebende)" % [dead,alive]); await frames(60*100); print("   nach zwei Minuten: ",get_nodes_in_group("county_corpses").size()," Leichen, ",f.crew.locals().filter(func(r): return r.actor.health>0).size()," leben")
	var t := Time.get_ticks_usec(); await frames(300); print("   Schritt %.1f ms" % ((Time.get_ticks_usec()-t)/300000.0)); print("failures: ",failures); quit(failures)
