extends SceneTree
## Minispiele der Sicherheitsgeräte: Ein Automat spielt jedes mehrfach auf jeder Stufe durch, drei Fehler lassen es
## scheitern, danach das Ganze am echten Kasten im Haus. Mit "-- shots" entstehen Bilder.
const GAMES := ["camera","laser","tripwire","microphone","motion","plate","dome","siren","blinker","fogger","shock","shutter","drone","gas","turret"]
var failures := 0
var shots := false
var result := []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func key(g: Control, code: Key, down := true) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.pressed = down; g.handle(e)
func tap(g: Control, code: Key) -> void: key(g,code); key(g,code,false)
var held := {}
func hold(g: Control, code: Key, down: bool) -> void:
	if bool(held.get(code,false))!=down: held[code] = down; key(g,code,down)
## Ein Bild lang vernünftig spielen, etwa so wie ein Mensch: nicht jedes Bild ein Tastendruck.
func play(g: Control, name: String, frame: int) -> void:
	match name:
		"camera": hold(g,KEY_SPACE,not g.walkers.any(func(m): return m.x>105 and m.x<495 and (m.x-300)*m.way<160))
		"laser":
			if frame%20==0:
				for c in g.answer:
					if g.mirrors[c]!=g.answer[c]: g.turn(c); break
		"tripwire":
			var aim: float = g.pull+g.speed*0.6; hold(g,KEY_A,aim>0.08); hold(g,KEY_D,aim<-0.08)
		"microphone": if g.loudness(g.NOW)>0.75 and frame%8==0: tap(g,KEY_SPACE)
		"motion": hold(g,KEY_SPACE,not g.watching and not g.warning() and g.eye<0.5)
		"plate":
			if frame%15==0:
				for mask in 1<<g.weights.size():
					var sum := 0
					for i in g.weights.size(): sum += g.weights[i] if mask&(1<<i) else 0
					if sum==g.target:
						for i in g.weights.size():
							if mask&(1<<i) and not g.placed[i]: tap(g,KEY_1+i); return
		"dome": if frame%6==0 and not g.covered[g.field()] and fposmod(g.angle/TAU*g.FIELDS,1.0)>0.25 and fposmod(g.angle/TAU*g.FIELDS,1.0)<0.75: tap(g,KEY_SPACE)
		"siren": if frame%60==59 and g.snipped<0: tap(g,KEY_1+g.order[g.hot])
		"blinker": if g.beats.any(func(b): return not b.hit and absf(b.x-g.LINE)<9): tap(g,KEY_SPACE)
		"fogger": hold(g,KEY_SPACE,g.pressure<g.band)
		"shock":
			if frame%8==0 and not g.live():
				for at in g.answer:
					if g.tiles[at]!=g.answer[at]: g.turn(at); return
		"shutter": if frame%8==0: tap(g,KEY_SPACE if g.stuck else KEY_A if g.last>0 else KEY_D)
		"drone":
			var want: float = clampf((g.pad-g.at.x)*0.9,-90,90); hold(g,KEY_D,g.speed.x<want-6); hold(g,KEY_A,g.speed.x>want+6)
			hold(g,KEY_SPACE,g.speed.y>(65.0 if absf(g.pad-g.at.x)<g.half()*0.7 else 0.0 if g.at.y>140 else 20.0))
		"gas": if frame%30==29: tap(g,KEY_1+g.highest())
		"turret": if frame%35==34: tap(g,KEY_A if g.friend() else KEY_D)
## Mit Absicht falsch spielen.
func spoil(g: Control, name: String, frame: int) -> void:
	match name:
		"camera","motion": hold(g,KEY_SPACE,frame%4<3)
		"laser":
			g.end = g.diodes[0] if not g.diodes.is_empty() else g.end
		"tripwire": hold(g,KEY_D,true)
		"microphone": if g.loudness(g.NOW)<0.4 and frame%30==0: tap(g,KEY_SPACE)
		"plate":
			if frame%5==0:
				for i in g.weights.size():
					if not g.placed[i] and g.total()+g.weights[i]!=g.target: tap(g,KEY_1+i); return
				for i in g.weights.size():
					if g.placed[i]: tap(g,KEY_1+i); return
		"dome": if g.covered[g.field()] or true not in g.covered: tap(g,KEY_SPACE)
		"siren": tap(g,KEY_1+(g.order[g.hot]+1)%g.count())
		"fogger": hold(g,KEY_SPACE,true)
		"shock": if g.live() and frame%20==0: tap(g,KEY_SPACE)
		"shutter": if not g.stuck and frame%10==0: tap(g,KEY_SPACE)
		"gas": tap(g,KEY_1+((g.highest()+1)%5 if not g.bottles[(g.highest()+1)%5].shut else (g.highest()+2)%5))
func make(name: String, level: float) -> Control:
	var g: Control = load("res://security_games/%s_game.gd" % name).new(); g.level = level; root.add_child(g); g.position = Vector2(300,120); held.clear(); result = []
	g.finished.connect(func(ok): result.append(ok)); g.open(root); g.set_process(false); return g
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args(); RenderingServer.render_loop_enabled = false; seed(11)
	if not "world" in OS.get_cmdline_user_args():
		for name in GAMES:
			var line := []; var slips := 0; var worst := 0.0; var fine := true
			for level in [0.0,0.5,1.0]:
				for round in 6:
					var g := make(name,level); var t := 0.0; var frame := 0
					while not g.done and t<60.0: play(g,name,frame); g._process(1.0/60.0); t += 1.0/60.0; frame += 1
					fine = fine and g.done and g.mistakes<3; slips += g.mistakes; worst = maxf(worst,t); line.append(t); g.queue_free()
			line.sort(); check(fine and slips<=3 and worst<30.0 and line[9]>0.3,"%s lösbar: Mitte %.1f s, höchstens %.1f s, %d Fehler in 18 Spielen" % [name,line[9],worst,slips])
			var g := make(name,0.6); var t := 0.0; var frame := 0
			while not g.done and t<60.0: spoil(g,name,frame); g._process(1.0/60.0); t += 1.0/60.0; frame += 1
			check(g.done and g.mistakes==3,"%s: drei Fehler, vorbei (%.1f s)" % [name,t]); g.queue_free()
			if shots:
				g = make(name,0.6); t = 0.0; frame = 0
				while not g.done and t<2.6: play(g,name,frame); g._process(1.0/60.0); t += 1.0/60.0; frame += 1
				RenderingServer.render_loop_enabled = true
				for i in 4: await process_frame
				root.get_texture().get_image().get_region(Rect2i(300,120,640,500)).save_png("/tmp/perf/m_%s.png" % name); RenderingServer.render_loop_enabled = false; g.queue_free(); await process_frame
	# Am Kasten im Haus
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	for i in 60: await physics_frame
	var p: CharacterBody3D = w.players.get_node("1"); p.map_movement = true; p.godmode = true; var s: Node3D = w.security; var d: Node3D = s.gadgets
	w.population.set_physics_process(false); w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	d.only = [&"plate",&"shock"]; var site: Node3D = null
	for c in w.city.buildings:
		if c.has_method("uses_generated_rooms") and c.uses_generated_rooms() and c.profile.difficulty>=6.0 and w.crime.viable(c) and d.choose(c,0,c.generated_floor(0)).size()==2: site = c; break
	p.teleport_on_foot(site.to_global(Vector3(0,1.0,site.footprint.y*0.5+4.0)))
	for i in 180: await physics_frame
	for a in s._staff.values(): a.global_position.y -= 200.0; a.set_process(false); a.set_physics_process(false)
	w.crime.put_on_mask(1); var floor: Dictionary = s._installed[site][0]
	var list := [["camera",floor.cameras[0].get_meta("action")],["laser",floor.laser.get_meta("action")]]
	for x in floor.gadgets: list.append([str(x.kind),x.action])
	for entry in list:
		var a: StringName = entry[1]; var box: Vector3 = s._devices[a].cable.global_position
		p.teleport_on_foot(Vector3(box.x,site.global_position.y+1.0,box.z).move_toward(site.to_global(Vector3(0,1,0)),1.2)); await physics_frame; await physics_frame
		w.crime._state(1).stars = 0
		s.begin_timed(a); check(is_instance_valid(d.game) and d.game.title!="" and not p.input_enabled,"%s: Kasten öffnet „%s“" % [entry[0],d.game.title if is_instance_valid(d.game) else ""])
		d._finish_game(a,false,0,true); check(not is_instance_valid(d.game) and p.input_enabled and not s._operations.has(1) and s._device_active(s._devices[a].equipment) and w.crime.wanted(1)==0,"%s: Escape bricht ohne Folgen ab" % entry[0])
		s.begin_timed(a); for i in 70: await physics_frame
		p.health = 100; p.godmode = false; d._finish_game(a,false,3,false); await physics_frame; await physics_frame
		check((p.health<100 if entry[0]=="shock" else w.crime.wanted(1)>0) and s._device_active(s._devices[a].equipment),"%s: verpatzt hat Folgen" % entry[0]); p.godmode = true; w.crime._state(1).stars = 0
		for i in 240: await physics_frame
		w.crime._state(1).stars = 0; w.crime.put_on_mask(1); p.teleport_on_foot(Vector3(box.x,site.global_position.y+1.0,box.z).move_toward(site.to_global(Vector3(0,1,0)),1.2)); await physics_frame
		s.begin_timed(a); for i in 70: await physics_frame
		d._finish_game(a,true,0,false); await physics_frame; var left: float = float(s._disabled.get(a,0.0))-w.clock.seconds()
		check(left>85.0 and p.input_enabled,"%s: fehlerfrei ist es %.0f s aus" % [entry[0],left]); s._disabled.erase(a)
	print("failures: %d" % failures); quit(failures)
