extends SceneTree
## Wegweiser unter der Erde: vom Aufwachen zum Gullideckel, durch die Ebenen bis zu den eigenen Sachen und wieder hinaus.
const Plan := preload("res://canal_plan.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	RenderingServer.render_loop_enabled = false
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; var g: Node3D = w.under_guide; var c: Node3D = w.canals
	for level in [1,2,3]:
		var there: Plan = c.plan(level); var cell: Vector2i = there.rooms[there.rooms.size()/2].get_center() if not there.rooms.is_empty() else there.shafts[there.shafts.size()/3][0]; cell = there._near_floor(cell)
		w.waypoints.clear(); g._mine = Vector2.INF; g._told = false; w.remains.state = 1; w.remains.at = there.place(cell)+Vector3.UP
		p.teleport_on_foot(Vector3(12,1,6)); await frames(40)
		check(w.waypoints.marker.is_finite() and g.hint=="Gullideckel","Ebene %d: Weg oben führt zum Gullideckel (%s)" % [level,g.hint])
		var step := 0; var at := 0
		while step<9:
			step += 1; var here := p.global_position; var next: Array = g.next_step(here,w.remains.at); var l: int = g.floor_of(here)
			if l==0: var s: Array = c.plan(1).shafts.filter(func(x): return x[2].distance_to(next[0])<0.1)[0]; p.teleport_on_foot(c.plan(1).place(s[0])+Vector3.UP*0.95); await frames(20); continue
			var way := PackedVector3Array()
			for i in 900:
				way = g.path(l,here,next[0])
				if not way.is_empty(): break
				await physics_frame
			at += int(way.size()>0 and way[-1].distance_to(next[0])<4.0)
			if l==level: break
			p.teleport_on_foot(c.plan(l+1).place(c.plan(l+1).up[0])+Vector3.UP*0.95); await frames(20)
		await frames(40)
		check(g.floor_of(p.global_position)==level and at==level,"Ebene %d: auf jeder Ebene ein Weg (%d)" % [level,at]); check(g.trail.size()>1 or p.global_position.distance_to(w.remains.at)<5,"Ebene %d: Spur liegt auf dem Boden (%d Felder)" % [level,g.trail.size()])
	w.remains.state = 0; await frames(40); check(not w.waypoints.marker.is_finite() and g.trail.is_empty(),"Sachen geholt: Spur weg")
	w.waypoints.place(Vector2(200,100)); await frames(60); check(g.hint=="Zurück zu Ebene 2" or g.hint.begins_with("Leiter"),"Kartenziel oben: Weg hinaus (%s)" % g.hint)
	print("failures: ",failures); quit(failures)
