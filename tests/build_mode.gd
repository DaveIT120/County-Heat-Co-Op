extends SceneTree
## Möbel lassen sich nur im Baumodus anfassen: außerhalb gibt es kein Versetzen, drinnen greifen, umstellen, einlagern.
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame; await process_frame
func face(at: Vector3) -> void:
	var way: Vector3 = at-p.camera.global_position
	p._view_yaw = atan2(-way.x,-way.z); p.camera.rotation.x = atan2(way.y,Vector2(way.x,way.z).length()); await frames(12)
func run() -> void:
	preload("res://encyclopedia.gd").dry = true
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true; await frames(40)
	for x in root.find_children("*","Window",true,false): x.hide()
	p.appearance = preload("res://county_profiles.gd").sanitize({"id":"a".repeat(32),"name":"Test"}); w.starter.grant(1); w.starter.wake(p); await frames(40)
	var key: String = w.starter.key_for(str(p.appearance.id)); var f: Node3D = w.furniture
	check(f.home_for(1)==key,"in der eigenen Wohnung")
	var list: Array = w.property_owners[key].furniture; var bed: Dictionary = list.filter(func(e): return e.item=="nightstand")[0]
	var prop: Node3D = f._prop(int(bed.id)); check(prop!=null,"Nachttisch steht da")
	await face(prop.global_position+Vector3.UP*0.25); await frames(20)
	var offers: Array = p.gear.get("_options") if p.gear.get("_options")!=null else []
	check(not str(offers).contains("versetzen") and not f.placing(),"außerhalb des Baumodus kein Versetzen")
	check(f.start_building(""),"Baumodus mit leeren Händen"); await frames(5)
	bed = list.filter(func(e): return int(e.id)==f._build_mode.target)[0]; prop = f._prop(int(bed.id)); var kind: String = bed.item
	check(f.placing() and f._marked==int(bed.id),"angeschautes Möbel ist markiert (%s)" % kind)
	f.place(); await frames(3)
	check(f._build_mode.has("move") and not prop.visible,"anfassen")
	f._step_back(); await frames(3)
	check(f.placing() and not f._build_mode.has("move") and prop.visible,"Rechtsklick: bleibt stehen, Baumodus läuft weiter")
	f.place(); await frames(3)
	var room := Vector3.INF
	for i in 24:
		p._view_yaw += TAU/24; p.camera.rotation.x = -0.75; await frames(3)
		if f._build_mode.ok: room = f._build_mode.at; break
	check(room.is_finite(),"freie Stelle gefunden"); await frames(3); room = f._build_mode.at; var fits: bool = f._build_mode.ok; f.place(); await frames(5)
	var after: Dictionary = w.property_owners[key].furniture.filter(func(e): return int(e.id)==int(bed.id))[0]
	check(not fits or after.at.distance_to(room)<0.05,"steht am neuen Platz"); check(f.placing() and not f._build_mode.has("move"),"Baumodus läuft weiter")
	var before: int = w.property_owners[key].furniture.size()
	f._build_mode.target = int(bed.id); f.pack(); await frames(5)
	check(w.property_owners[key].furniture.size()<before and int(f.stock_of(key).get(kind,0))==1,"eingelagert")
	f._next_item(); check(f._build_mode.item!="","Tab holt etwas aus dem Lager"); f.cancel(); check(not f.placing(),"beendet")
	print("failures: %d" % failures); quit(failures)
