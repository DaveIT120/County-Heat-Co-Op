extends SceneTree
## Kanal-Dungeon: Karte (nur Betretenes sichtbar, Zoom, Speichern), Schützen, alle Ereignisse, Rausch, Einrichtung. "-- shots" macht Bilder.
const Plan := preload("res://canal_plan.gd")
const People := preload("res://canal_people.gd")
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var c: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_d_%s.png" % title)
	print("   ",title," Aufrufe ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	RenderingServer.render_loop_enabled = false
func clear() -> void:
	for record in c.people.locals(): w.extras.remove(record.id)
	await frames(2)
func stand(at: Vector3) -> void: p.teleport_on_foot(at+Vector3.UP*0.95); await frames(25)
func wheel(button: int, at: Vector2) -> void:
	var e := InputEventMouseButton.new(); e.button_index = button; e.pressed = true; e.position = at; w.world_map._gui_input(e)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280,800); seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(30)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; p.godmode = true; c = w.canals; var chart: RefCounted = c.chart; var ev: Node3D = c.happenings
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.villains._tick = INF; c.people._calm[1] = INF; ev._next = INF
	# Hinunter: Pille, Rausch
	var shaft: Array = c.plan(1).shafts[40]; await stand(shaft[2]); c.act(p,"in"); await frames(60); check(c.trip._swallowed and c.trip._card.text!="","beim Hinuntersteigen wird geschluckt"); await shot("pille"); await until(func(): return not c._moving,9.0); await frames(120); check(c.trip.amount>0.2,"unten wabert das Bild (%.2f)" % c.trip.amount); await shot("ebene1")
	var before: float = c.trip.amount; c.trip.surge(3.0,1.0); await frames(90); check(c.trip.amount>0.9,"Rauschwelle (%.2f)" % c.trip.amount); await shot("welle"); load("res://county_play_settings.gd").trip = 0.0; await frames(3); check(not c.trip._veil.visible,"abschaltbar"); load("res://county_play_settings.gd").trip = 1.0
	c._go(p,1,c.plan(1).shafts[41]); await until(func(): return not c._moving,3.0); check(not c._moving,"beim zweiten Mal ohne Wartezeit")
	# Karte
	c._go(p,5,c.plan(5).up); await until(func(): return not c._moving,4.0); await frames(40)
	var there: Plan = c.plan(5); var known: int = chart.share(5).x; check(known>=1 and known<there.rooms.size(),"%d von %d Räumen entdeckt" % [known,there.rooms.size()])
	for room in there.rooms.slice(0,4): await stand(there.place(there._near_floor(room.get_center()))+Vector3(0.2,0,0))
	check(chart.share(5).x>=4,"betretene Räume erscheinen (%d)" % chart.share(5).x); var corner: Vector2i = there._near_floor(there.rooms[0].position+Vector2i.ONE); check(chart.is_known(5,corner),"der ganze Raum auf einmal")
	var walk := {}; var steps := there._flood(there.up[0]); for cell: Vector2i in steps:
		if not there.rooms.any(func(room): return room.has_point(cell)): walk[cell] = true
	var door := Vector2i.ZERO; var hidden := Rect2i(); for room in there.rooms:
		if chart.is_known(5,there._near_floor(room.get_center())): continue
		for cell: Vector2i in walk:
			if door==Vector2i.ZERO and room.grow(1).has_point(cell): door = cell; hidden = room
	chart.explore(5,there.place(door)); check(door!=Vector2i.ZERO and chart.is_known(5,door),"Gang vor der Tür ist da"); var leak := 0
	for y in range(hidden.position.y,hidden.end.y): for x in range(hidden.position.x,hidden.end.x): leak += int(chart.is_known(5,Vector2i(x,y)))
	check(leak==0,"der Raum dahinter fehlt noch ganz (%d Felder)" % leak)
	chart._tiles.clear(); var picture := 0; var tile: Image = chart._tile(5,Vector2i.ZERO,true).get_image(); for y in there.size.y: for x in there.size.x: picture += int((tile.get_pixel(x,y).a>0.0)!=chart.is_known(5,Vector2i(x,y)))
	check(picture==0,"gezeichnet wird nur Entdecktes")
	w.world_map.show_view(w.world_map.View.CANALS); w._show_panel(w.world_map); await frames(8); check(int(w.world_map._canal.level)==5 and float(w.world_map._canal.span)>=there.size.x,"Karte zeigt die ganze Ebene"); await shot("karte5")
	var middle: Vector2 = w.world_map._square().get_center(); var span: float = w.world_map._canal.span; for i in 4: wheel(MOUSE_BUTTON_WHEEL_UP,middle+Vector2(90,40))
	check(w.world_map._canal.span<span*0.5,"Zoom hinein"); await shot("karte5_nah"); for i in 12: wheel(MOUSE_BUTTON_WHEEL_DOWN,middle)
	check(is_equal_approx(w.world_map._canal.span,maxf(there.size.x,there.size.y)*1.15),"Zoom hinaus, mit Grenze"); wheel(MOUSE_BUTTON_LEFT,chart.level_button(w.world_map._square(),1).get_center()); check(int(w.world_map._canal.level)==1,"andere Ebene wählbar"); check(chart.is_known(1,Vector2i(chart.centre(1))),"Ausschnitt liegt beim Entdeckten"); await shot("karte1"); wheel(MOUSE_BUTTON_LEFT,chart.level_button(w.world_map._square(),7).get_center()); check(int(w.world_map._canal.level)==1,"unbekannte Ebene bleibt zu")
	w._show_panel(null); var saved: Dictionary = str_to_var(var_to_str(chart.export_state())); var count: int = chart.share(5).x; chart.import_state(saved); check(chart.share(5).x==count and chart.visited(1),"Karte im Spielstand (%d Bytes)" % var_to_bytes(saved).size()); chart.import_state({5:PackedByteArray([1,2,3]),99:"x"}); chart.import_state(saved)
	# Einrichtung
	var kinds := {}; var stuck := 0
	for level in range(2,9):
		var deep: Plan = c.plan(level); var way := deep._flood(deep.up[0])
		for spot: Vector2i in deep.scenes: kinds[deep.scenes[spot]] = [level,spot]
		for goal in [deep.ladder]+deep.downs:
			if deep.path(deep.place(deep.up[0]),deep.place(goal[0])).is_empty(): stuck += 1
	check(kinds.size()==8,"acht Einrichtungen verteilt: %s" % str(kinds.keys())); print("   Ziele außerhalb des Wegstücks: ",stuck)
	if shots:
		c.trip.reset_session(); load("res://county_play_settings.gd").trip = 0.0
		for kind in kinds:
			var deep: Plan = c.plan(kinds[kind][0]); var at := deep.place(kinds[kind][1]); await clear(); c.trip._swallowed = true
			p.teleport_on_foot(at+Vector3(2.4,0.95,2.9)); p._view_yaw = atan2(2.4,2.9); p.camera.rotation.x = -0.22; await frames(70); await shot("raum_"+kind)
		load("res://county_play_settings.gd").trip = 1.0
	# Schützen und Neue
	await stand(there.place(there._near_floor(there.rooms[0].get_center()))+Vector3(0.2,0,0)); var hall := p.global_position
	for kind: StringName in [&"kanal_schuetze",&"kanal_tonne",&"kanal_frosch",&"kanal_jaeger",&"kanal_kroete",&"kanal_spore",&"kanal_platzer",&"kanal_fleder"]:
		await clear(); p.teleport_on_foot(hall); p.health = 100; p.godmode = false; var cell := there.somewhere(there.cell_of(hall),2,3); var r: Dictionary = c.people.place(kind,5,there.place(cell)+Vector3.UP*0.03); r.data.calm = false
		var look: Vector3 = r.actor.global_position-p.global_position; p._view_yaw = atan2(-look.x,-look.z); p.camera.rotation.x = 0.0; await frames(35); await shot(str(kind))
		var gun: bool = People.KINDS[kind].has("gun"); var drawn := [false]; var hit := await until(func(): drawn[0] = drawn[0] or is_instance_valid(r.actor) and r.actor.armed; return p.health<100 or p.tumbling(),16.0)
		check(hit and (not gun or drawn[0]),"%s trifft%s (%d Leben übrig)" % [r.look.title," mit der Waffe" if gun else "",p.health]); p.godmode = true; await until(func(): return not p.tumbling(),7.0)
	await clear(); var bang: Dictionary = c.people.place(&"kanal_platzer",5,hall+Vector3(1.6,-0.92,0)); await until(func(): return not is_instance_valid(bang.actor) or bang.actor.health<=0,5.0); check(not is_instance_valid(bang.actor) or bang.actor.health<=0,"Platzer platzt")
	var seen := {}; for i in 60: c.people._recent.clear(); seen[c.people._pick(5,p)] = true
	check(seen.size()>=12,"abwechslungsreich: %d Arten in 60 Würfen" % seen.size())
	# Ereignisse
	p.godmode = true
	for kind: String in ev.KINDS:
		await clear(); p.teleport_on_foot(hall); await frames(5); var ok := false
		for i in 12:
			ok = ev.start(kind,p,5)
			if ok: break
			await frames(5)
		check(ok and ev.state.kind==kind,"Ereignis %s beginnt" % kind); if not ok: continue
		await frames(40); var money: int = w.market.account(1).money
		match kind:
			"horde":
				check(ev._crew.size()>=4,"Welle eins: %d" % ev._crew.size()); await shot("horde")
				for wave in 3:
					await frames(40); for record in ev._crew: if is_instance_valid(record.actor): record.actor.suffer(9999,hall,1)
				await until(func(): return ev.state.is_empty(),6.0); check(ev.state.is_empty() and w.market.account(1).money>money,"drei Wellen überstanden, Belohnung")
			"dark": check(ev.dark(),"Lampen aus"); await frames(90); check(c._environment.ambient_light_energy<0.3,"es wird dunkel (%.2f)" % c._environment.ambient_light_energy); await shot("dunkel")
			"chest","captive":
				await stand(ev.state.at+Vector3(0.9,0,0)); var id: String = "ev/open" if kind=="chest" else "ev/free"; check(c.offers(p).any(func(r): return r.id==id),"%s: Angebot am Ort" % kind); await shot(kind)
				c.act(p,id); check(not ev.state.is_empty(),"erst die Wächter"); for record in ev._crew: if is_instance_valid(record.actor): record.actor.suffer(9999,hall,1)
				await frames(20); money = w.market.account(1).money; await stand(ev.state.at+Vector3(0.9,0,0)); c.act(p,id); await frames(5); check(ev.state.is_empty() and w.market.account(1).money>money,"%s: Belohnung" % kind)
			"trader":
				await stand(ev.state.at+Vector3(1.0,0,0)); var rows: Array = c.offers(p); check(rows.size()>=5 and rows.all(func(r): return "?" not in r.text),"Paule verkauft: %s" % str(rows.map(func(r): return r.text))); w.market.reward(1,5000,0,""); money = w.market.account(1).money; c.act(p,rows[0].id); await frames(5); check(w.market.account(1).money<money,"gekauft"); await shot("paule")
			"war": check(c.people.locals().size()>=6,"zwei Gruppen (%d)" % c.people.locals().size())
			"wave": check(c.trip._wave_power>0.9 and w.extras.of(&"kanal_echo").size()>0,"Trugbilder"); await frames(40); await shot("trugbilder")
		check(ev.marks(5).size()==(1 if not ev.state.is_empty() and kind!="wave" else 0),"%s auf der Karte" % kind); ev._finish(false); await frames(5); check(ev.state.is_empty(),"%s endet" % kind)
	await clear(); c._climb_out(p,shaft[2]+Vector3.UP*0.95,0.0); await until(func(): return not c._moving,5.0); var high: float = c.trip.amount; await frames(240); check(c.trip.amount<high,"oben lässt der Rausch nach (%.2f, %.2f)" % [high,c.trip.amount])
	print("failures: ",failures); quit(failures)
