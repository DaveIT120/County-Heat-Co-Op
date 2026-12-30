extends SceneTree
## Sprachchat: Kompression, Aufnahmekette, Sprechtaste, Reichweite, Pegel beim Schleichen, Einstellungen und Menü.
var failures := 0
const Codec := preload("res://voice_codec.gd")
const Keys := preload("res://keybindings.gd")
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
## Der Ton läuft in echter Zeit, das Spiel im Test schneller.
func real(seconds: float) -> void:
	var end := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end: await process_frame
func speech(rate: int, loud: float, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in int(rate*seconds):
		var t := float(i)/rate; out.append(loud*(0.5*sin(TAU*140*t)+0.3*sin(TAU*700*t+1)+0.15*sin(TAU*1900*t))*(0.6+0.4*sin(TAU*4*t)))
	return out
func shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/v_%s.png" % name); RenderingServer.render_loop_enabled = false
func run() -> void:
	RenderingServer.render_loop_enabled = false; seed(4)
	var shots := "shots" in OS.get_cmdline_user_args()
	# Kompression
	for rate in Codec.RATES:
		var raw := speech(rate,0.5,2.0); var n := int(rate*Codec.BLOCK); var state := {"value":0,"index":0}; var noise := 0.0; var power := 0.0; var used := 0; var spent := 0; var back := 0
		for b in raw.size()/n:
			var part := raw.slice(b*n,b*n+n); var a := Time.get_ticks_usec(); var packed := Codec.encode(part,1.0,1.0,state); var m := Time.get_ticks_usec(); var out := Codec.decode(packed); back += Time.get_ticks_usec()-m; spent += m-a; used += packed.size()
			if out.size()!=n: check(false,"Länge %d statt %d" % [out.size(),n])
			if b>2:
				for i in n: noise += pow(out[i].x-part[i],2); power += part[i]*part[i]
		print("  %d Hz: %.1f KB/s, packen %.2f ms/s, auspacken %.2f ms/s" % [rate,used/2048.0,spent/2000.0,back/2000.0]); check(10*log(power/noise)/log(10)>20.0,"%d Hz: Abstand zum Rauschen %.0f dB" % [rate,10*log(power/noise)/log(10)])
	var frames48 := PackedVector2Array(); for v in speech(48000,0.5,0.04): frames48.append(Vector2(v,v))
	var t0 := Time.get_ticks_usec(); for i in 25: Codec.squeeze(frames48,640)
	print("  verkleinern %.2f ms/s" % ((Time.get_ticks_usec()-t0)/1000.0)); check(Codec.squeeze(frames48,640).size()==640 and absf(Codec.loudness(Codec.squeeze(frames48,640))-Codec.loudness(speech(48000,0.5,0.04)))<0.5,"verkleinert bleibt gleich laut")
	# Welt
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	var p: CharacterBody3D = w.players.get_node("1"); p.map_movement = true; p.godmode = true; var c: Node = w.voice
	w.population.set_physics_process(false); w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	c.reset_options(); await frames(5)
	check(c._mic==null and not c.listening(),"allein bleibt das Mikrofon aus")
	check(Keys.ACTIONS.has(&"voice_talk") and InputMap.has_action(&"voice_talk") and Keys.context(&"voice_talk")==3,"Sprechtaste belegt, zu Fuß und im Auto")
	# Reichweite
	check(c.falloff(2.0)==1.0 and c.falloff(12.0)<c.falloff(6.0) and c.falloff(60.0)==0.0,"leiser mit dem Abstand"); check(c.falloff(30.0,-8.0)>0.0 and c.falloff(20.0,-45.0)==0.0,"Rufen trägt weiter als Flüstern")
	c.use_preset("Wie am Telefon"); check(c.falloff(500.0)==1.0,"wie am Telefon"); c.reset_options()
	# Kette am Mikrofon mit einer echten Tonspur
	c.set_option("solo",true); await frames(5); check(c._mic!=null,"auf Wunsch auch allein")
	var tone := AudioStreamWAV.new(); tone.format = AudioStreamWAV.FORMAT_16_BITS; tone.mix_rate = 24000; var data := PackedByteArray(); data.resize(24000*2*4); var raw2 := speech(24000,0.4,4.0)
	for i in raw2.size(): data.encode_s16(i*2,int(raw2[i]*32767)); 
	tone.data = data; tone.loop_mode = AudioStreamWAV.LOOP_FORWARD; tone.loop_end = raw2.size()
	for effect in 7:
		c.set_option("effect",effect); c._mic.stream = tone; c._mic.play(); var most := -100.0
		for i in 60: await real(0.01); most = maxf(most,c.level_db)
		check(most>-45.0 and most<0.0,"Stimme „%s“ kommt an: %.0f dB" % [c.OPTIONS.effect[4][effect],most])
	c.set_option("effect",0); check(not c.talking,"ohne Taste geht nichts hinaus"); c.force_key = true; await real(0.3); check(c.talking,"Taste gedrückt: es geht hinaus"); c.force_key = false; await real(0.8); check(not c.talking,"losgelassen: wieder zu")
	c.set_option("mode",1); await real(0.3); check(c.talking,"Automatik hört, dass jemand redet"); c.set_option("gain",0.0); await real(1.2); check(not c.talking,"und schließt bei Stille"); c.set_option("gain",100.0)
	# Selbsttest
	c.set_testing(true); await real(0.6); check(c.speakers.has(0) and c.speakers[0].got>5,"Test: man hört sich selbst"); c.set_testing(false); await frames(3); check(not c.speakers.has(0),"Test aus")
	if c._mic: c._mic.stop()
	# Wand dazwischen
	var other: CharacterBody3D = w._make_player(2); w.players.add_child(other); other.set_process(false); other.set_physics_process(false); var house: Node3D = null
	for b in w.city.buildings:
		if b.has_method("uses_generated_rooms"): house = b; break
	var side: float = house.footprint.x*0.5; var spots := [[house.to_global(Vector3(side+2,1.0,0)),house.to_global(Vector3(side+2,1.0,3)),0.0],[house.to_global(Vector3(side+2,1.0,0)),house.to_global(Vector3(-side-2,1.0,0)),0.7]]
	c.set_option("reach",150.0)
	for spot in spots:
		p.global_position = spot[0]; other.global_position = spot[1]; await frames(3)
		for i in 20: c._play(2,Codec.encode(speech(16000,0.4,0.04),1.0,1.0,{"value":0,"index":0}) if i%2==0 else PackedByteArray([1,150,0,0,0,0,0,0,0]),Time.get_ticks_msec()*0.001); p.global_position = spot[0]; other.global_position = spot[1]; await real(0.05)
		check(absf(c.speakers[2].wall-spot[2])<0.1,"%s: Dämpfung %.1f" % ["Haus dazwischen" if spot[2]>0 else "freie Sicht",c.speakers[2].wall])
	other.queue_free(); c.reset_options(); c.set_option("solo",true); await frames(5)
	if c._mic: c._mic.stop()
	# Pegel beim Schleichen
	check(c.noise_radius(-40.0)==0.0 and c.noise_radius(-25.0)>2.9 and is_equal_approx(c.noise_radius(-5.0),13.0),"leise unhörbar, laut bis 13 m")
	var s: Node3D = w.security; var g: Node3D = s.gadgets; g.only = [&"microphone"]; var site: Node3D = null
	for b in w.city.buildings:
		if b.has_method("uses_generated_rooms") and b.uses_generated_rooms() and b.profile.difficulty>=6.0 and w.crime.viable(b) and g.choose(b,0,b.generated_floor(0)).size()==1: site = b; break
	p.teleport_on_foot(site.to_global(Vector3(0,1,site.footprint.y*0.5+4))); await frames(180)
	for a in s._staff.values(): a.global_position.y -= 200; a.set_process(false); a.set_physics_process(false)
	for cam in s._installed[site][0].cameras: s._disabled[cam.get_meta("action")] = INF
	if s._installed[site][0].laser: s._disabled[s._installed[site][0].laser.get_meta("action")] = INF
	var d: Dictionary = s._installed[site][0].gadgets[0]; p.teleport_on_foot(d.node.to_global(Vector3(0,0.95,-1.5))); w.crime.put_on_mask(1); await frames(10); c.set_option("mode",3)
	var clock := 100000.0
	for step in [[0.04,true,false,"flüstern merkt niemand"],[0.9,false,false,"abgeschaltet: auch Schreien nicht"],[0.9,true,true,"laut reden löst den Geräuschmelder aus"]]:
		c.set_option("noise",step[1]); w.crime._state(1).stars = 0; s._suspicion.clear(); c._noise_next.clear(); s._alarms.clear()
		for i in 60: clock += 0.04; c.feed(speech(16000,step[0],0.04),clock); await create_timer(0.04).timeout
		check((w.crime.wanted(1)>0)==step[2],step[3])
	w.crime._state(1).stars = 0; w.crime.put_on_mask(1)
	if shots:
		c._mic.stop(); p.teleport_on_foot(site.to_global(Vector3(0,1,site.footprint.y*0.5+4)))
		for loud in [0.05,0.9]:
			for i in 12: c.feed(speech(16000,loud,0.04),Time.get_ticks_msec()*0.001); await process_frame
			await shot("pegel_%d" % int(loud*100))
	# Einstellungen
	c.set_option("reach",9999.0); check(c.settings.reach==150.0,"Werte bleiben im Rahmen"); check(c._clean("walls","kaputt")==70.0 and c._clean("mode",77)==3 and c._clean("on",3)==true,"kaputte Datei schadet nicht")
	var again: Node = load("res://voice_chat.gd").new(); again.setup(w); check(again.settings.reach==150.0 and again.settings.mode==3,"Einstellungen werden gespeichert"); again.free(); c.reset_options()
	w._show_panel(w.settings_menu); await process_frame; check(w.settings_menu.get_node("Fields").get_children().any(func(n): return n is Button and n.text=="Sprachchat"),"Knopf im Einstellungsmenü"); w._show_panel(w.voice_menu); await process_frame; await process_frame
	check(w.voice_menu.visible and w.voice_menu._fields.size()==c.OPTIONS.size(),"Menü zeigt alle %d Einstellungen" % c.OPTIONS.size()); w.voice_menu._fields.reach.slider.value = 44; check(c.settings.reach==44.0 and "44" in w.voice_menu._fields.reach.label.text,"Regler wirkt sofort")
	if shots:
		await shot("menue"); var scroll: ScrollContainer = w.voice_menu.find_children("*","ScrollContainer",true,false)[0]; scroll.scroll_vertical = 640; await shot("menue2"); w._show_panel(w.settings_menu); await shot("einst")
	c.reset_options(); w._show_panel(null); await process_frame; check(not w.voice_menu.visible,"Menü schließt")
	print("failures: %d" % failures); quit(failures)
