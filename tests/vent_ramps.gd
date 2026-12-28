extends SceneTree
## Jede Rampe lässt sich hinauf- und hinunterkriechen, auch wenn man schräg oder am Rand hineinkommt.
var failures := 0
var w: Node3D
var p: CharacterBody3D
const Plan := preload("res://vent_plan.gd")
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func crawl(from: Vector3, to: Vector3, off: float, skew: float) -> bool:
	var way := (to-from).slide(Vector3.UP).normalized(); var across := way.cross(Vector3.UP)
	p.teleport_on_foot(from+across*off); await frames(3); Input.action_press("move_forward"); var ok := false
	for i in 60*9:
		var gap := (to-p.global_position).slide(Vector3.UP)
		if gap.dot(way)<0.15: ok = absf(p.global_position.y-to.y)<0.35; break
		# Ein Mensch schaut nur ungefähr in Richtung Rampe und lenkt nicht jede Sekunde nach.
		p._view_yaw = atan2(-way.x,-way.z)+skew; await physics_frame
	Input.action_release("move_forward"); return ok
func run() -> void:
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.vents._flank = INF; w.fbi._wait = INF
	w.city.set_physics_process(false)
	var v: Node3D = w.vents; var list: Array = w.city.buildings.filter(func(s): return Plan.has(s) and s.storeys>0); var some := []
	for i in range(0,list.size(),maxi(1,list.size()/14)): some.append(list[i])
	var town: Node3D = w.city.infill
	for i in range(0,town.houses.size(),town.houses.size()/40):
		var row: Node3D = town.open(w.city,i,w.clock.layout_epoch())
		if Plan.has(row) and row.storeys>0: some.append(row)
	var tried := 0; var stuck := 0; var steep := 0.0
	for site: Node3D in some:
		for level in mini(site.storeys,2):
			var up: Dictionary = Plan.ramp(site,level)
			if up.is_empty(): continue
			var a: Vector3 = v.point(site,level,up.foot)+Vector3.UP*0.92; var b: Vector3 = v.point(site,level+1,up.top)+Vector3.UP*0.92
			steep = maxf(steep,rad_to_deg(atan2(Plan.RISE,a.distance_to(b*Vector3(1,0,1)+Vector3.UP*a.y)-Plan.WIDE)))
			p.teleport_on_foot(a); await frames(6)
			for pass_by in [[a,b,0.0,0.0],[b,a,0.0,0.0],[a,b,0.12,0.30],[b,a,-0.12,-0.30]]:
				tried += 1
				if not await crawl(pass_by[0],pass_by[1],pass_by[2],pass_by[3]):
					stuck += 1
					if stuck<8: print("  hängt ",site.name," ",site.footprint," Etage ",level," hinauf" if pass_by[1]==b else " hinunter"," schräg " if pass_by[2]!=0.0 else " ",p.global_position-a," Ziel ",b-a)
	print("PASS " if stuck==0 else "FAIL ","%d Fahrten über Rampen in %d Häusern, %d hängen, steilste %.0f Grad" % [tried,some.size(),stuck,steep]); quit(int(stuck>0))
