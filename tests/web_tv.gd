extends SceneTree
## YouTube-Fernseher: Adressen, Host-Regeln, Takt, Fernbedienung. Mit GDCEF_DIR (Ordner mit linux/) und "-- shots" läuft der echte Browser gegen einen nachgebauten Player.
const Mock := preload("res://tests/web_tv_mock.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(condition: Callable, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:
		if condition.call(): return true
		await process_frame
	return false
func shot(title: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func run() -> void:
	var real := "shots" in OS.get_cmdline_user_args()
	if real: RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	p.appearance["id"] = "probe"
	var tv: Node3D = w.web_tv
	for c in root.find_children("*","Control",true,false):
		if c.get("saved") is Signal and c.has_method("open") and c.visible and c is not PanelContainer: c.hide()
	# Adressen
	const V := "aaaaaaaaaaa"
	check(tv.parse("https://www.youtube.com/watch?v=%s" % V)=={"list":"","video":V},"Video-Adresse")
	check(tv.parse("https://www.youtube.com/watch?v=%s&list=PLabc_-123&index=4" % V)=={"list":"PLabc_-123","video":V},"Video in Playlist")
	check(tv.parse(" https://youtube.com/playlist?list=PLabc_-123&si=xx ")=={"list":"PLabc_-123","video":""},"Playlist-Adresse")
	check(tv.parse("https://youtu.be/%s?si=abc" % V).video==V and tv.parse("m.youtube.com/shorts/%s" % V).video==V,"Kurzform und Shorts")
	check(tv.parse("https://music.youtube.com/playlist?list=OLAK5uy_x").list=="OLAK5uy_x","YouTube Music")
	for bad: String in ["","https://evil.example/watch?v=%s" % V,"https://youtube.com.evil.example/watch?v=%s" % V,"javascript:alert(1)","https://youtube.com/","https://www.youtube.com/watch?v=abc\"</script>"]:
		check(tv.parse(bad).is_empty(),"abgelehnt: %s" % bad)
	# Haus und Fernseher
	var key := ""
	for name_of in w.city.estate_listings:
		var house: Node3D = w.city.get_node(NodePath(name_of))
		if house.get_meta("kind","") in ["house","villa"] and not house.has_meta("stash_tier"): key = name_of; break
	var site: Node3D = w.city.get_node(NodePath(key))
	w._receive_property_owners({key:{"id":"probe","name":"Test","color":Color.RED}})
	p.teleport_on_foot(site.front_door.to_global(Vector3(0,1,3))); await frames(60)
	var spot := Vector3.INF
	for x in range(-4,5):
		for z in range(-4,5):
			var at: Vector3 = site.to_global(Vector3(x*0.8,0.10,z*0.8))
			if spot==Vector3.INF and w.furniture._clear(p,key,"sofa",at,0.0) and w.furniture._clear(p,key,"sofa",at-site.global_basis.z*1.5,0.0) and w.furniture._clear(p,key,"sofa",at-site.global_basis.z*0.8,0.0): spot = at
	var entry := {"item":"tv","at":spot,"yaw":0.0,"built":-9.0,"id":77}
	w.property_owners[key].furniture = [entry]
	p.teleport_on_foot(spot-site.global_basis.z*1.7+Vector3.UP); await frames(20)
	w.furniture._sync(); w.furniture._stream_objects(); await frames(40)
	# Host-Regeln
	tv.order(key,77,"set",{"list":"PLabc","video":""})
	check(entry.get("on",false) and entry.tube.list=="PLabc" and entry.tube.index==0 and entry.tube.play,"Playlist eingestellt")
	tv.order(key,77,"set",{"list":"x'); boese(","video":"zu kurz"})
	check(entry.tube.list=="PLabc","kaputte Angaben ändern nichts")
	var turn := int(entry.tube.round)
	tv._heard(1,key,77,turn,{"video":V,"index":1,"pos":12.0,"state":1,"title":"Lied"})
	check(entry.tube.video==V and entry.tube.index==1 and entry.tube.title=="Lied" and tv.place(entry.tube)>=12.0,"Taktgeber setzt Stelle")
	tv._heard(1,key,77,turn-1,{"video":"bbbbbbbbbbb","index":2,"pos":50.0,"state":1})
	check(entry.tube.video==V,"alte Meldungen zählen nicht")
	tv._heard(1,key,77,turn,{"video":V,"index":"x","pos":NAN,"state":1,"title":5})
	check(is_finite(entry.tube.pos),"kaputte Meldung schadet nicht")
	entry.tube.pos = 12.0; entry.tube.stamp = w.clock.seconds()-600.0
	check(is_equal_approx(tv.place(entry.tube),18.0),"ohne Zuschauer bleibt es stehen")
	# Ohne Zusatz: im eigenen Browser, bei allen zur selben Zeit
	check(tv.address({"video":V,"list":"PLabc"},0.0)=="https://www.youtube.com/watch?v=%s&list=PLabc" % V and tv.address({"video":"","list":"PLabc"},9.0)=="https://www.youtube.com/playlist?list=PLabc" and tv.address({"video":V,"list":""},12.7).ends_with("&t=12s"),"Adresse für den Browser")
	if not real:
		var opened := []; tv.opener = func(url): opened.append(url)
		tv.order(key,77,"set",{"list":"","video":V}); var begun: float = w.clock.seconds(); await frames(60); check(opened.is_empty(),"kurz warten, damit alle gleichzeitig starten")
		for i in 300: if opened.is_empty(): await physics_frame
		check(opened.size()==1 and opened[0]=="https://www.youtube.com/watch?v=%s" % V and absf(w.clock.seconds()-begun-3.0)<0.6,"öffnet nach drei Sekunden: %s" % str(opened)); await frames(120); check(opened.size()==1,"nur einmal")
	tv.order(key,77,"pause"); check(not entry.tube.play,"Pause")
	tv.order(key,77,"play"); check(entry.tube.play,"weiter")
	var saved: Dictionary = str_to_var(var_to_str(entry)); check(saved.tube==entry.tube,"lässt sich speichern")
	var back := p.global_position
	p.global_position += Vector3(0,0,60); tv.order(key,77,"off"); check(entry.on,"aus der Ferne geht nichts"); p.global_position = back
	# Fernbedienung ohne Erweiterung
	w.tv_panel.open(key,77,spot); await frames(3)
	check(w.tv_panel.visible and w._active_panel==w.tv_panel and not p.input_enabled,"Fernbedienung offen")
	if not real:
		check(not w.tv_panel._load.visible and not is_instance_valid(tv.view) and "Hauptmenü" in w.tv_panel._hint.text,"ohne Zusatz: Hinweis aufs Hauptmenü, kein Browser im Spiel")
		var card: Node = w.home.find_children("*","PanelContainer",true,false).filter(func(n): return n.get_script()==load("res://addon_card.gd"))[0]
		check(card._go.text=="Installieren","Knopf im Hauptmenü"); card._go.pressed.emit(); check(tv.addon().state==tv.Addon.MISSING and "980" in card._text.text and card._go.text=="Jetzt herunterladen","erst nachfragen, dann laden")
	w.tv_panel.link.text = "https://www.youtube.com/watch?v=ccccccccccc"; w.tv_panel._choose_link()
	check(entry.tube.video=="ccccccccccc" and entry.tube.list=="","Adresse aus der Fernbedienung")
	tv.order(key,77,"normal"); await frames(30)
	check(entry.on and not entry.has("tube"),"normales Programm")
	w._show_panel(null)
	if real:
		tv.Addon.keep("gpu",false); Mock.arm(tv)
		var player_in := p; player_in._view_yaw = site.global_rotation.y+PI
		p.camera.rotation.x = -0.35; p._sync_cameras()
		tv.order(key,77,"set",{"list":"PLabc","video":""})
		check(await until(func(): return tv.page.get("state",-1)==1 and tv.page.get("pos",0.0)>1.0,40.0),"Player spielt: %s %s" % [tv.page,tv.trouble])
		check(await until(func(): return tv.leading(),5.0) and entry.tube.video==V,"gibt den Takt an")
		var loud := [-80.0]; await until(func(): loud[0] = maxf(loud[0],AudioServer.get_bus_peak_volume_left_db(tv._speaker.get_bus_index() if tv._speaker.has_method("get_bus_index") else AudioServer.get_bus_index(tv._speaker.bus),0)); return loud[0]>-50.0,5.0)
		check(loud[0]>-50.0,"Ton aus dem Fernseher (%.0f dB)" % loud[0])
		await shot("tube_raum")
		w.tv_panel.open(key,77,spot); await create_timer(0.5).timeout; await shot("tube_panel"); w._show_panel(null)
		tv.order(key,77,"next")
		check(await until(func(): return entry.tube.video=="bbbbbbbbbbb",8.0),"nächstes Video")
		tv.order(key,77,"pause"); check(await until(func(): return tv.page.state==2,5.0),"hält an")
		tv.order(key,77,"play"); check(await until(func(): return tv.page.state==1,5.0),"läuft weiter")
		p.global_position += Vector3(0,0,30); check(await until(func(): return tv.page.state==2,6.0),"weggehen hält an")
		var stand: float = tv.page.pos
		await create_timer(3.0).timeout; p.global_position = back
		check(await until(func(): return tv.page.state==1,6.0) and absf(tv.page.pos-stand)<9.0,"zurück: läuft an derselben Stelle weiter")
		tv.order(key,77,"off"); check(await until(func(): return not is_instance_valid(tv.view),4.0),"ausschalten schließt den Browser")
		await shot("tube_aus")
		tv.order(key,77,"set",{"list":"","video":"ccccccccccc"})
		check(await until(func(): return tv.page.get("state",-1)==1 and tv.page.video=="ccccccccccc",20.0),"zweites Einschalten")
		tv.reset_session(); await create_timer(1.0).timeout
	print("failures: ",failures)
	w.queue_free(); await frames(5); quit(1 if failures else 0)
