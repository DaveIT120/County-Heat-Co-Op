extends CanvasLayer
## Angst: Bild (horror.gdshader), Geräusche, Durchsagen, Trugbilder, Schrecksekunden. Alles nur auf dem eigenen Rechner.
## fear steigt mit der Nähe zu Kreaturen, im Dunkeln und mit wenig Leben; danach richtet sich fast alles hier.

const Plan := preload("res://facility/plan.gd")
const Teams := preload("res://facility/teams.gd")
const Response := preload("res://facility/response.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const VOICE := "res://assets/voice/anlage"
const WHISPERS := ["Es hat dich gesehen.","Bleib stehen.","Da war etwas.","Dreh dich nicht um.","Deine Zelle war sicherer.","Es kennt deinen Namen.","Hörst du das auch?","Nicht atmen."]
const DEATHS := ["D-%d · verstorben. Neue D-Klasse angefordert.","D-%d · verstorben. Reinigung in 40 Minuten.","D-%d · Rest nicht auffindbar.","D-%d · verstorben. Akte geschlossen."]

var world: Node3D
var facility: Node3D
var fear := 0.0
## 0..1, wie tief man gerade schläft (990, perils.gd)
var dream := 0.0
var number := 0
var _veil := ColorRect.new()
var _paint := ShaderMaterial.new()
var _black := ColorRect.new()
var _card := Label.new()
var _call := Label.new()
var _clock := Label.new()
var _bar := ProgressBar.new()
var _hiss := Label.new()
var _voice := AudioStreamPlayer.new()
var _drone := AudioStreamPlayer.new()
var _dread := AudioStreamPlayer.new()
var _plan := {}
var _queue: Array = []
var _call_left := 0.0
var _heart := 0.0
var _whisper := 20.0
var _trick := 25.0
var _alarm := 0.0
var _haze := Color(0,0,0,0)
var _flip := 0.0
var _slow := 0.0
var _ghost: Node3D
var _face: Node3D
var _seen := {}
var _puddles: Array = []


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	facility = home
	name = "Angst"
	layer = 0
	_paint.shader = preload("res://facility/horror.gdshader")
	_veil.material = _paint
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.hide()
	add_child(_veil)
	var top := CanvasLayer.new()
	top.layer = 9
	add_child(top)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.color = Color(0,0,0,0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_black)
	for entry: Array in [[_card,26,Color("#e8e4da")],[_call,20,Color("#ffd9c8")],[_clock,17,Color("#ff8a70")],[_hiss,22,Color("#c8b8b0")]]:
		var label: Label = entry[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",entry[1])
		label.add_theme_color_override("font_color",entry[2])
		label.add_theme_color_override("font_outline_color",Color(0,0,0,0.85))
		label.add_theme_constant_override("outline_size",7)
		top.add_child(label)
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place(_call,0.16,0.84,0.115,0.225)
	_place(_clock,0.30,0.70,0.055,0.095)
	_place(_hiss,0.2,0.8,0.60,0.68)
	_place(_bar,0.36,0.64,0.715,0.745)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.hide()
	top.add_child(_bar)
	for player: AudioStreamPlayer in [_voice,_drone,_dread]:
		add_child(player)
	_voice.bus = &"Stimmen" if AudioServer.get_bus_index(&"Stimmen")>=0 else &"Master"
	_drone.bus = &"Effects"
	_dread.bus = &"Effects"
	var file := FileAccess.open(VOICE+".json",FileAccess.READ)
	if file:
		_plan = JSON.parse_string(file.get_as_text())


func _place(box: Control, left: float, right: float, top: float, low: float) -> void:
	box.anchor_left = left
	box.anchor_right = right
	box.anchor_top = top
	box.anchor_bottom = low


func reset_session() -> void:
	fear = 0.0
	_queue.clear()
	_call_left = 0.0
	_haze = Color(0,0,0,0)
	_flip = 0.0
	_seen.clear()
	_black.color = Color(0,0,0,0)
	_quiet()


func _quiet() -> void:
	_veil.hide()
	_card.text = ""
	_call.text = ""
	_clock.text = ""
	_hiss.text = ""
	_bar.hide()
	_drone.stop()
	_dread.stop()
	_voice.stop()
	for node in [_ghost,_face]:
		if is_instance_valid(node):
			node.queue_free()
	for puddle in _puddles:
		if is_instance_valid(puddle):
			puddle.queue_free()
	_puddles.clear()


func changed() -> void:
	pass


# ---------------------------------------------------------------- Festnahme und Aufwachen

## Blendgranate, Schlafgas, schwarz. then läuft, wenn man weg ist.
func knock_out(bang: bool, then: Callable) -> void:
	number = randi_range(1000,9999)
	_veil.show()
	var flow := create_tween()
	if bang:
		Sounds.play_effect(world,&"car_blast",-4.0,1.9)
		_haze = Color.WHITE
		Sounds.play_effect(world,&"facility_ears",0.0)
		flow.tween_property(self,"_haze",Color(1,1,1,0.0),2.6).set_ease(Tween.EASE_IN)
	flow.tween_callback(func(): Sounds.play_effect(world,&"facility_gas",0.0))
	flow.tween_property(self,"_haze",Color(0.42,0.52,0.30,0.55),2.2)
	flow.parallel().tween_property(self,"fear",1.0,2.0)
	flow.tween_property(_black,"color",Color.BLACK,1.6)
	flow.tween_callback(func():
		_haze = Color(0,0,0,0)
		_card.text = "Jemand zieht dich über einen kalten Boden.")
	flow.tween_interval(2.3)
	flow.tween_callback(func(): _card.text = "Deine Sachen kommen in ein Paket. Jemand schreibt deine Adresse drauf.")
	flow.tween_interval(2.6)
	flow.tween_callback(func(): _card.text = "Du bist jetzt D-%d." % number)
	flow.tween_interval(1.6)
	flow.tween_callback(then)


func wake_up() -> void:
	var twists: Array = facility.run.get("twists",[])
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	_seen.clear()
	_whisper = randf_range(18.0,40.0)
	_trick = randf_range(25.0,60.0)
	if player:
		player.input_enabled = false
	Sounds.play_effect(world,&"facility_breath_%d" % randi_range(1,2),2.0)
	_card.text = "\n".join(twists.filter(func(id): return id!="stumm" or true).map(func(id): return facility.TWISTS[id][1])) if not twists.is_empty() else "Es ist still. Zu still."
	var flow := create_tween()
	flow.tween_interval(3.0)
	flow.tween_property(_black,"color",Color(0,0,0,0.25),1.0)
	flow.tween_property(_black,"color",Color(0,0,0,0.95),0.5)
	flow.tween_property(_black,"color",Color(0,0,0,0),1.3)
	flow.parallel().tween_callback(func():
		_card.text = ""
		if player and is_instance_valid(player):
			player.input_enabled = world._active_panel==null
			player.gear.notice("Finde einen Ausgang. Nur was du lebend hinausträgst, gehört dir."))


func lift() -> void:
	Sounds.play_effect(world,&"facility_door",0.0,0.7)
	var flow := create_tween()
	flow.tween_property(_black,"color",Color.BLACK,0.8)
	flow.tween_callback(func(): Sounds.play_effect(world,&"heist_barrier",-6.0,0.6))
	flow.tween_interval(3.2)
	flow.tween_property(_black,"color",Color(0,0,0,0),0.8)


func freedom(how: String) -> void:
	_card.text = {"manhole":"Du kriechst, bis du Regen riechst.","train":"Die Bahn rast ins Schwarze. Hinter dir schreit noch jemand.","gate":"Das Tor. Luft. Berge.","sprengung":"Ein weißer Blitz. Dann ist die Anlage weg, und du stehst noch.","insurgency":"Sie halten Wort. Du bist draußen.","abgefuehrt":"Sie zerren dich in einen Transporter. Vor der ersten Kurve springst du raus. Die Beute hast du noch."}[how]
	var flow := create_tween()
	flow.tween_property(_black,"color",Color.BLACK,0.9)
	flow.tween_interval(2.4)
	flow.tween_callback(func():
		_card.text = "")
	flow.tween_property(_black,"color",Color(0,0,0,0),1.4)
	flow.tween_callback(_quiet)


func lost() -> void:
	_card.text = DEATHS.pick_random() % number
	_black.color = Color.BLACK
	var flow := create_tween()
	flow.tween_interval(3.2)
	flow.tween_callback(func(): _card.text = "")
	flow.tween_property(_black,"color",Color(0,0,0,0),1.6)
	flow.tween_callback(_quiet)


## Aus dem Todesbildschirm zurück in die Stadt: kurz schwarz, dann ist man da.
func home() -> void:
	_quiet()
	_black.color = Color.BLACK
	create_tween().tween_property(_black,"color",Color(0,0,0,0),0.9)


func boom() -> void:
	Sounds.play_effect(world,&"facility_nuke",4.0)
	_haze = Color(1.0,0.95,0.85,1.0)
	create_tween().tween_property(self,"_haze",Color(0.6,0.05,0.0,0.0),5.0)


func progress(share: float, label: String) -> void:
	_bar.visible = share>=0.0
	_bar.value = share
	_hiss.text = label if share>=0.0 else ""


# ---------------------------------------------------------------- Durchsagen

func announce(key: String, data: Dictionary) -> void:
	var text := ""
	var clip := key
	match key:
		"unit":
			var row: Dictionary = Teams.UNITS[data.pick]
			clip = "unit/%s %s" % [row.code,row.name]
			text = "ACHTUNG · Mobile Task Force %s „%s“ hat die Anlage betreten. %s" % [row.code,row.name,row.text]
			if data.get("for","")!="":
				text = "ACHTUNG · Task Force %s „%s“ ist da. Auftrag: %s. %s." % [row.code,row.name,Response.label(data["for"]),Response.expert(data["for"])[4]]
		"group":
			var row: Dictionary = Teams.GROUPS[data.pick]
			clip = "group/%s" % row.name
			text = "EINDRINGLINGE · %s. %s" % [row.name,row.text]
			if data.get("for","")!="":
				text = "EINDRINGLINGE · %s. Sie wollen %s zurückhaben." % [row.name,Response.label(data["for"])]
		"halt": text = "HALT! Hände hoch! Auf den Boden!"
		"breach": text = "ACHTUNG · Mehrere Eindämmungen verletzt. Alle Zellen offen. Personal bleibt, wo es ist."
		"dark": text = "Störung im Hauptstromkreis."
		"gas_soon": text = "Die leichte Zone wird in 60 Sekunden mit Gas gereinigt. Bitte verlassen Sie den Bereich."
		"gas": text = "Reinigung läuft. Danke für Ihre Mitarbeit."
		"nuke": text = "Der Sprengkopf ist scharf. Detonation in 90 Sekunden."+_who(data)
		"nuke_soon": text = "Automatische Selbstzerstörung in 90 Sekunden. Abschalten kann man sie nur unten im Silo."
		"nuke_off": text = "Detonation abgebrochen."+_who(data)
		"power": text = "Versorgungsbahn hat Strom."
		"ai_on": text = "Guten Tag. Hier spricht 079. Ich habe jetzt die Kontrolle über diese Anlage."
		"ai_door": text = "079 · Diese Türen bleiben zu."
		"ai_spot": text = "079 · D-Klasse gesichtet: %s. Wachen, bitte abholen." % data.where
		"ai_free": text = "079 · Ich habe jemanden freigelassen. Er freut sich auf euch."
		"ai_taunt": text = "079 · Ich sehe euch. Lauft ruhig weiter."
		"ai_off": text = "079 · Nein. Nein, nicht der Steck"
		"held": text = "GESICHERT · %s ist wieder eingesperrt. Gute Arbeit, %s." % [Response.label(data.id),data.who]
		"lost": text = "ACHTUNG · Kein Kontakt mehr zum Trupp bei %s. „%s“ rückt nach." % [Response.label(data.id),data.who]
		"rat_tot": text = "Ein Mitglied des Rates ist gefallen. Das ist nie passiert."
	_queue.append([clip,text])


func _who(data: Dictionary) -> String:
	var by: String = data.get("by","")
	return {"rat":" Befehl des O5-Rats.","spieler":"","auto":"","":""}.get(by," Das war: %s." % by)


func _speak(delta: float) -> void:
	_call_left -= delta
	if _call_left>0.0 or _queue.is_empty():
		if _call_left<=0.0:
			_call.text = ""
		return
	var entry: Array = _queue.pop_front()
	_call.text = entry[1]
	Sounds.play_effect(world,&"facility_chime",-6.0)
	var spot: Array = _plan.get(entry[0],[])
	_call_left = 5.0
	if spot.is_empty() or not ResourceLoader.exists(VOICE+".ogg"):
		return
	_call_left = float(spot[1])+2.6
	var flow := create_tween()
	flow.tween_interval(1.3)
	flow.tween_callback(func():
		_voice.stream = load(VOICE+".ogg")
		_voice.volume_db = 1.0
		_voice.play(float(spot[0])))
	flow.tween_interval(float(spot[1])+0.05)
	flow.tween_callback(_voice.stop)


# ---------------------------------------------------------------- Einzelne Schläge

func effect(kind: String, seconds: float) -> void:
	if kind.begins_with("text:"):
		_whisper_text(kind.trim_prefix("text:"),seconds)
		Sounds.play_effect(world,&"facility_flicker",-4.0)
		return
	match kind:
		"schreck":
			fear = 1.0
			Sounds.play_effect(world,&"facility_sting_1",4.0)
		"angestarrt":
			fear = 1.0
			Sounds.play_effect(world,&"facility_sting_2",2.0)
			_whisper_text("Sie hat dich gesehen.",seconds)
		"psi":
			fear = maxf(fear,0.9)
			_haze = Color(0.5,0.1,0.7,0.4)
			create_tween().tween_property(self,"_haze",Color(0.5,0.1,0.7,0.0),seconds)
			Sounds.play_effect(world,&"facility_ears",-6.0,0.7)
		"kaelte":
			_haze = Color(0.7,0.88,1.0,0.38)
			create_tween().tween_property(self,"_haze",Color(0.7,0.88,1.0,0.0),seconds)
			_slow = seconds
		"frost":
			_slow = maxf(_slow,seconds)
			_haze = Color(0.55,0.03,0.06,0.30)
			create_tween().tween_property(self,"_haze",Color(0.55,0.03,0.06,0.0),seconds)
		"fieber":
			fear = maxf(fear,0.5)
			_haze = Color(0.42,0.40,0.08,0.16)
			create_tween().tween_property(self,"_haze",Color(0.42,0.40,0.08,0.0),seconds)
		"kopf":
			_flip = seconds
		"gas":
			_haze = Color(0.45,0.55,0.20,0.32)
			create_tween().tween_property(self,"_haze",Color(0.45,0.55,0.20,0.0),seconds)
		"ertrinken":
			fear = 1.0
			Sounds.play_effect(world,&"facility_gurgle",6.0)
			_haze = Color(0.01,0.03,0.03,0.0)
			var flow := create_tween()
			flow.tween_property(self,"_haze",Color(0.01,0.03,0.03,1.0),0.9)
			flow.tween_interval(0.6)
			flow.tween_property(self,"_haze",Color(0.01,0.03,0.03,0.0),1.0)


func slowed() -> float:
	return 0.55 if _slow>0.0 else 1.0


func _whisper_text(text: String, seconds: float) -> void:
	_hiss.text = text
	_hiss.modulate.a = 0.0
	var flow := _hiss.create_tween()
	flow.tween_property(_hiss,"modulate:a",0.9,0.3)
	flow.tween_interval(maxf(0.5,seconds-0.9))
	flow.tween_property(_hiss,"modulate:a",0.0,0.6)
	flow.tween_callback(func():
		if _hiss.text==text:
			_hiss.text = ""
		_hiss.modulate.a = 1.0)


func puddle(at: Vector3) -> void:
	var spot := MeshInstance3D.new()
	var form := CylinderMesh.new()
	form.top_radius = randf_range(0.35,0.7)
	form.bottom_radius = form.top_radius
	form.height = 0.012
	form.radial_segments = 14
	spot.mesh = form
	spot.material_override = Props.material("#030506",0.1,0.05)
	facility.add_child(spot)
	spot.global_position = at+Vector3.UP*0.012
	_puddles.append(spot)
	if _puddles.size()>18:
		var old: Node = _puddles.pop_front()
		if is_instance_valid(old):
			old.queue_free()


# ---------------------------------------------------------------- Laufend

func _process(delta: float) -> void:
	if not world or not world.in_game:
		return
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not me or facility.here==0:
		if not _queue.is_empty() or _call_left>0.0:
			_speak(delta)
		if _drone.playing and _black.color.a<0.5:
			_quiet()
		if _haze.a>0.0 or _black.color.a>0.0:
			_show_veil()
		return
	_speak(delta)
	_slow = maxf(0.0,_slow-delta)
	_flip = maxf(0.0,_flip-delta)
	if not _drone.playing:
		_drone.stream = Sounds.track(&"facility_drone")
		_drone.volume_db = -9.0
		_drone.play()
		_dread.stream = Sounds.track(&"facility_dread")
		_dread.volume_db = -60.0
		_dread.play()
	var goal := _danger(me)
	fear = move_toward(fear,goal,delta*(1.4 if goal>fear else 0.12))
	_dread.volume_db = lerpf(_dread.volume_db,lerpf(-46.0,-7.0,fear),minf(1.0,delta*2.0))
	_show_veil()
	_timer(me)
	if me.health<=0:
		_last_look(me)
		return
	_heart -= delta
	if fear>0.22 and _heart<=0.0:
		_heart = lerpf(1.25,0.52,fear)
		Sounds.play_effect(world,&"facility_heart",lerpf(-20.0,0.0,fear),lerpf(0.9,1.15,fear))
	_tricks(delta,me)


func _show_veil() -> void:
	_veil.visible = not get_viewport().disable_3d
	_paint.set_shader_parameter("fear",fear)
	_paint.set_shader_parameter("dream",dream)
	_paint.set_shader_parameter("time",Time.get_ticks_msec()*0.001)
	_paint.set_shader_parameter("haze",_haze)
	_paint.set_shader_parameter("flip",1.0 if _flip>0.0 else 0.0)
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	_paint.set_shader_parameter("eye",1.0 if me and facility.here>0 and me.health>0 and facility.eyes_shut(me) else 0.0)


## Wie schlimm es gerade steht, und der Schreck, wenn etwas zum ersten Mal nah vor einem auftaucht.
func _danger(me: CharacterBody3D) -> float:
	var worst := 0.0
	var view := get_viewport().get_camera_3d()
	for record in facility.cast():
		if not is_instance_valid(record.actor) or record.actor.health<=0:
			continue
		var id := str(record.look.meta.get("anlage",""))
		if id=="klein/131" and record.actor.global_position.distance_to(me.global_position)<9.0:
			world.bestiary.meet_scp("131")
		if not id.begins_with("objekt/"):
			var title: String = facility.crew.team_of(id)
			if title!="" and view and not _seen.has(title):
				var face: Vector3 = record.actor.global_position+Vector3.UP*1.4
				if view.global_position.distance_to(face)<24.0 and (-view.global_basis.z).dot(view.global_position.direction_to(face))>0.75 and facility.crew._clear(view.global_position,face):
					_seen[title] = true
					world.bestiary.meet_team(title)
			continue
		var gap: float = record.actor.global_position.distance_to(me.global_position)
		if gap>26.0 or record.label=="weg":
			continue
		if id=="objekt/035" and float(facility.crew._open.get(record.id,[0.0,0.0])[1])<0.5:
			continue
		worst = maxf(worst,1.0-gap/26.0)
		if view and gap<12.0 and not _seen.has(record.id) and is_instance_valid(record.get("beast")) and record.beast.visible:
			var chest: Vector3 = record.actor.global_position+Vector3.UP*1.4
			if (-view.global_basis.z).dot(view.global_position.direction_to(chest))>0.6 and facility.crew._clear(view.global_position,chest):
				_seen[record.id] = true
				world.bestiary.meet_scp("087_1" if id=="objekt/087" else id.get_slice("/",1))
				Sounds.play_effect(world,&"facility_sting_1",0.0)
				fear = 1.0
	if me.health<45:
		worst = maxf(worst,0.45)
	if facility.now()<float(facility.run.get("dark",0.0)) or "dunkel" in facility.run.get("twists",[]):
		worst = maxf(worst,0.28)
	return worst


func _timer(me: CharacterBody3D) -> void:
	var left: float = float(facility.run.get("nuke",INF))-facility.now()
	var since: float = facility.now()-float(facility.run.get("breach",INF))
	_clock.text = "" if since<0.0 else "SPRENGKOPF  %d:%02d" % [int(left)/60,int(left)%60] if left<150.0 and left>0.0 else ""
	if left<90.0 and left>0.0:
		_alarm -= get_process_delta_time()
		if _alarm<=0.0:
			_alarm = 4.0
			Sounds.play_effect(world,&"facility_siren",-8.0)
	elif since>0.0 and since<14.0:
		_alarm -= get_process_delta_time()
		if _alarm<=0.0:
			_alarm = 3.2
			Sounds.play_effect(world,&"facility_alarm",-12.0)


## Kleine Gemeinheiten: Flüstern, Atem im Nacken, Klopfen, Gestalten am Ende des Ganges, Lampe geht kurz aus.
func _tricks(delta: float, me: CharacterBody3D) -> void:
	_whisper -= delta
	if _whisper<=0.0:
		_whisper = randf_range(14.0,46.0)*(1.0-0.5*fear)
		var back := me.global_position-Vector3.FORWARD.rotated(Vector3.UP,me._view_yaw)*randf_range(0.8,2.4)+Vector3(randf_range(-1,1),0.4,randf_range(-1,1))
		var pick := randi()%9
		if pick<4:
			Sounds.play_at(facility,StringName("facility_whisper_%d" % randi_range(1,3)),back,14.0,-2.0,randf_range(0.8,1.1))
			if randf()<0.35:
				_whisper_text(WHISPERS.pick_random(),2.6)
		elif pick<6:
			Sounds.play_at(facility,StringName("facility_breath_%d" % randi_range(1,2)),back,12.0,0.0,randf_range(0.85,1.0))
		elif pick==6:
			Sounds.play_at(facility,&"facility_knock",back*1.0+Vector3(randf_range(-6,6),0,randf_range(-6,6)),30.0,0.0)
		elif pick==7:
			Sounds.play_at(facility,&"facility_groan",back+Vector3(randf_range(-16,16),0,randf_range(-16,16)),44.0,2.0,randf_range(0.8,1.0))
		else:
			Sounds.play_at(facility,&"facility_bang",back+Vector3(randf_range(-20,20),0,randf_range(-20,20)),60.0,0.0,randf_range(0.7,1.0))
	if fear<0.1 and randf()<delta*0.05:
		Sounds.play_at(facility,&"facility_drip",me.global_position+Vector3(randf_range(-7,7),1,randf_range(-7,7)),18.0,-6.0)
	_trick -= delta
	if _trick<=0.0:
		_trick = randf_range(35.0,95.0)
		match randi()%3:
			0: _figure(me)
			1:
				if me.gear.phone_switch:
					me.gear.phone_switch = false
					Sounds.play_effect(world,&"facility_flicker",0.0)
					get_tree().create_timer(randf_range(0.5,1.6)).timeout.connect(func():
						if is_instance_valid(me) and me.health>0 and facility.here>0:
							me.gear.phone_switch = true)
				else:
					_figure(me)
			2: Sounds.play_effect(world,&"facility_laugh",-14.0,randf_range(0.8,1.3))
	if is_instance_valid(_ghost):
		var view := get_viewport().get_camera_3d()
		var gap := _ghost.global_position.distance_to(me.global_position)
		_ghost.set_meta("left",float(_ghost.get_meta("left"))-delta)
		if gap<8.0 or float(_ghost.get_meta("left"))<0.0 or view and facility.my_light() and gap<14.0 and (-view.global_basis.z).dot(view.global_position.direction_to(_ghost.global_position+Vector3.UP))>0.97:
			_ghost.queue_free()
			_ghost = null
			Sounds.play_effect(world,&"facility_static",-10.0)


## Eine schwarze Gestalt, die am Ende des Ganges steht und weg ist, sobald man hingeht.
func _figure(me: CharacterBody3D) -> void:
	if is_instance_valid(_ghost) or facility.here>2:
		return
	var there: Plan = facility.plan(facility.here)
	for attempt in 8:
		var cell := there.somewhere(there.cell_of(me.global_position),4,8)
		if cell.x<0:
			return
		var at := there.place(cell)
		var way := (at-me.global_position).slide(Vector3.UP).normalized()
		if Vector3.FORWARD.rotated(Vector3.UP,me._view_yaw).dot(way)<0.5 or not facility.crew._clear(me.global_position+Vector3.UP*0.5,at+Vector3.UP*1.3):
			continue
		var black := StandardMaterial3D.new()
		black.albedo_color = Color.BLACK
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var body := Node3D.new()
		facility.add_child(body)
		Props.taper(body,0.13,0.21,1.45,0.7,Vector3(0,0.85,0),black)
		Props.ellipsoid(body,Vector3(0.11,0.15,0.12),Vector3(randf_range(-0.08,0.08),1.75,0),black)
		for side: float in [-1.0,1.0]:
			Props.taper(body,0.02,0.045,1.15,1.0,Vector3(side*0.24,0.95,0),black).rotation.z = side*0.05
		body.global_position = at
		body.rotation.y = atan2(-way.x,-way.z)
		body.set_meta("left",randf_range(1.6,4.5))
		_ghost = body
		return


## Etwas springt einem ins Bild, ohne dass man stirbt.
func lunge(id: String) -> void:
	var view := get_viewport().get_camera_3d()
	if not view or is_instance_valid(_face):
		return
	Sounds.play_effect(world,&"facility_scream_2",6.0)
	_face = Node3D.new()
	view.add_child(_face)
	var thing: Node3D = preload("res://facility/beast.gd").new()
	_face.add_child(thing)
	thing.build(id,[0.3,2.3])
	thing.position = Vector3(0,-2.06,0)
	thing.rotation.y = PI
	_face.position = Vector3(0,0,-1.3)
	var flow := _face.create_tween()
	flow.tween_property(_face,"position",Vector3(0,0,-0.42),0.18)
	flow.tween_interval(0.35)
	flow.tween_callback(_face.queue_free)


## Tod: Was einen erwischt hat, füllt das Bild.
func _last_look(me: CharacterBody3D) -> void:
	if is_instance_valid(_face) or me.has_meta("anlage_tod"):
		return
	me.set_meta("anlage_tod",true)
	get_tree().create_timer(6.0).timeout.connect(func():
		if is_instance_valid(me):
			me.remove_meta("anlage_tod"))
	var closest := {}
	var gap := 7.0
	for record in facility.cast():
		if is_instance_valid(record.actor) and str(record.look.meta.get("anlage","")).begins_with("objekt/"):
			var there: float = record.actor.global_position.distance_to(me.global_position)
			if there<gap:
				gap = there
				closest = record
	var view := get_viewport().get_camera_3d()
	if closest.is_empty() or not view or not is_instance_valid(closest.get("beast")):
		Sounds.play_effect(world,&"facility_ears",-4.0)
		return
	Sounds.play_effect(world,&"facility_scream_%d" % randi_range(1,3),8.0)
	Sounds.play_effect(world,&"facility_sting_1",6.0)
	_face = Node3D.new()
	view.add_child(_face)
	var copy: Node3D = closest.beast.get_child(0).duplicate()
	_face.add_child(copy)
	copy.position = Vector3(0,-0.88*float(closest.actor.get_meta("wesen")[1]),0)
	_face.show()
	for part in _face.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 0.0
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffcfb0")
	lamp.light_energy = 2.4
	lamp.omni_range = 1.6
	lamp.position = Vector3(0.1,0.25,0.35)
	_face.add_child(lamp)
	_face.position = Vector3(0.05,-0.12,-1.4)
	_face.rotation = Vector3(0.15,PI,0.12)
	var flow := _face.create_tween()
	flow.tween_property(_face,"position",Vector3(0,-0.02,-0.36),0.16).set_ease(Tween.EASE_IN)
	for i in 9:
		flow.tween_property(_face,"rotation",Vector3(0.15+randf_range(-0.12,0.12),PI+randf_range(-0.12,0.12),randf_range(-0.2,0.2)),0.07)
	flow.tween_property(_black,"color",Color.BLACK,0.05)
	flow.tween_callback(_face.queue_free)
