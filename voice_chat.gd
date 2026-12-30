extends Node
## Sprachchat in der Nähe. Jeder Rechner nimmt sein Mikrofon auf, packt es klein (voice_codec.gd) und schickt es den
## anderen; wie laut und dumpf man es hört, rechnet der Zuhörer aus Abstand, Wänden und seinen Einstellungen.
## Ein Laut trägt außerdem seine Reichweite für Bewohner und Geräuschmelder mit, die wertet nur der Host aus.
## Das Mikrofon läuft nur, wenn Mitspieler da sind, im Test oder auf Wunsch auch allein.

signal changed()

const Codec := preload("res://voice_codec.gd")
const Vision := preload("res://county_vision.gd")
const Voices := preload("res://voice_bank.gd")
const FILE := "user://county_voice.cfg"
const MIC := &"Mikrofon"
const OUT := &"Sprachchat"
const DUCKED: Array[StringName] = [&"Effects",&"Musik",&"Sirens",&"Stimmen"]
const HEAD_HIGH := Vector3(0,0.65,0)
const LIMIT := 1000

enum {TALK_HOLD,TALK_AUTO,TALK_TOGGLE,TALK_OPEN}

## Alle Einstellungen: Vorgabe, Abschnitt, Beschriftung, dann Art und Grenzen. voice_menu.gd baut daraus das Menü.
const OPTIONS := {
	"on":[true,"Mikrofon","Sprachchat an","bool"],
	"mode":[TALK_HOLD,"Mikrofon","Sprechen","pick",["Taste halten","Automatisch, wenn ich rede","Taste schaltet an und aus","Immer offen"]],
	"device":["Default","Mikrofon","Mikrofon","device"],
	"gain":[100.0,"Mikrofon","Mikrofon verstärken","range",0.0,400.0,5.0,"%"],
	"open_db":[-42.0,"Mikrofon","Automatik springt an ab","range",-70.0,-10.0,1.0,"dB"],
	"hold":[0.5,"Mikrofon","Nach dem Reden offen bleiben","range",0.0,2.0,0.05,"s"],
	"level":[true,"Mikrofon","Lautstärke automatisch ausgleichen","bool"],
	"rumble":[true,"Mikrofon","Brummen und Rumpeln filtern","bool"],
	"quality":[1,"Mikrofon","Klang","pick",["Sparsam (6 KB/s)","Normal (8 KB/s)","Gut (12 KB/s)"]],
	"effect":[0,"Mikrofon","Stimme verstellen","pick",["Aus","Tief","Sehr tief","Helium","Roboter","Funkgerät","Megafon"]],
	"mask":[true,"Mikrofon","Unter der Maske klinge ich dumpfer","bool"],
	"solo":[false,"Mikrofon","Mikrofon auch allein im Spiel (nur für Geräusche)","bool"],
	"volume":[100.0,"Hören","Lautstärke aller Mitspieler","range",0.0,300.0,5.0,"%"],
	"near":[3.0,"Hören","Volle Lautstärke bis","range",0.5,30.0,0.5,"m"],
	"reach":[28.0,"Hören","Zu hören bis","range",4.0,150.0,1.0,"m"],
	"curve":[1.4,"Hören","Leiser werden mit dem Abstand (klein: erst spät, groß: sofort)","range",0.3,4.0,0.1,""],
	"shout":[true,"Hören","Rufen trägt weiter, Flüstern kürzer","bool"],
	"everywhere":[false,"Hören","Immer hören, egal wie weit weg","bool"],
	"walls":[70.0,"Hören","Wände dämpfen","range",0.0,100.0,5.0,"%"],
	"side":[80.0,"Hören","Richtung hörbar (links und rechts)","range",0.0,100.0,5.0,"%"],
	"scenes":[false,"Hören","Mitspieler auch in Story-Szenen hören","bool"],
	"buffer":[100.0,"Hören","Puffer gegen Aussetzer","range",40.0,400.0,10.0,"ms"],
	"duck":[30.0,"Hören","Spiel leiser, wenn jemand redet","range",0.0,100.0,5.0,"%"],
	"noise":[true,"Schleichen","Bewohner und Geräuschmelder hören mich","bool"],
	"noise_db":[-26.0,"Schleichen","Zu laut ab","range",-55.0,-5.0,1.0,"dB"],
	"noise_reach":[13.0,"Schleichen","Schreien ist zu hören bis","range",3.0,30.0,1.0,"m"],
	"meter":[1,"Anzeige","Pegel anzeigen","pick",["Nie","Beim Schleichen","Immer beim Reden"]],
	"names":[true,"Anzeige","Zeigen, wer gerade redet","bool"],
	"heads":[true,"Anzeige","Zeichen über dem Kopf","bool"],
}
## Fertige Mischungen. Nicht genannte Werte bleiben, wie sie sind.
const PRESETS := {
	"Normal":{"near":3.0,"reach":28.0,"curve":1.4,"shout":true,"everywhere":false,"walls":70.0,"side":80.0},
	"Realistisch":{"near":1.0,"reach":18.0,"curve":2.2,"shout":true,"everywhere":false,"walls":100.0,"side":100.0},
	"Weit":{"near":8.0,"reach":70.0,"curve":1.0,"shout":true,"everywhere":false,"walls":35.0,"side":70.0},
	"Wie am Telefon":{"everywhere":true,"walls":0.0,"side":0.0},
}

var world: Node3D
var settings := {}
## Je Mitspieler (Profil): {"volume": 0 bis 300, "mute": bool}
var people := {}
## Redet das Mikrofon gerade hinaus?
var talking := false
var toggled := false
## Eigener Pegel in dB und wie weit der letzte Laut im Haus trägt (0 = niemand hört ihn).
var level_db := -100.0
var heard := 0.0
## Mikrofontest im Menü: sich selbst hören.
var testing := false
var speakers := {}
## Nur für Tests: gilt als gedrückte Sprechtaste.
var force_key := false
var _capture: AudioEffectCapture
var _mic: AudioStreamPlayer
var _codec := {"value":0,"index":0}
var _agc := 1.0
var _sequence := 0
var _open_until := 0.0
var _masked := false
var _duck := {}
var _ducking := 0.0
var _noise_next := {}
var _saved := ConfigFile.new()


func setup(owner: Node3D) -> void:
	world = owner
	name = "VoiceChat"
	_saved.load(FILE)
	for key in OPTIONS:
		settings[key] = _clean(key,_saved.get_value("voice",key,OPTIONS[key][0]))
	for id in _saved.get_section_keys("people") if _saved.has_section("people") else []:
		var entry: Variant = _saved.get_value("people",id)
		if entry is Dictionary:
			people[id] = {"volume":clampf(float(entry.get("volume",100.0)),0.0,300.0),"mute":bool(entry.get("mute",false))}
	_bus(OUT)
	_bus(MIC)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MIC),true)
	_build_mic()
	_apply_out()


static func _bus(id: StringName, send := &"Master") -> int:
	var index := AudioServer.get_bus_index(id)
	if index<0:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index,id)
		AudioServer.set_bus_send(index,send)
	return index


## Gespeicherte Werte können beschädigt sein: nur passende Art und erlaubter Bereich.
static func _clean(key: String, value: Variant) -> Variant:
	var row: Array = OPTIONS[key]
	match row[3]:
		"bool":
			return value if value is bool else row[0]
		"pick":
			return clampi(int(value),0,row[4].size()-1) if value is int or value is float else row[0]
		"range":
			return clampf(float(value),row[4],row[5]) if (value is int or value is float) and is_finite(float(value)) else row[0]
	return value if value is String else row[0]


func set_option(key: String, value: Variant) -> void:
	settings[key] = _clean(key,value)
	_saved.set_value("voice",key,settings[key])
	_saved.save(FILE)
	if key in ["device","rumble","gain","quality","effect","mask"]:
		_build_mic()
	if key=="volume":
		_apply_out()
	if key in ["on","mode"]:
		toggled = false
		talking = false
	changed.emit()


func use_preset(title: String) -> void:
	for key in PRESETS[title]:
		set_option(key,PRESETS[title][key])


func reset_options() -> void:
	for key in OPTIONS:
		settings[key] = OPTIONS[key][0]
		_saved.set_value("voice",key,settings[key])
	_saved.save(FILE)
	toggled = false
	_build_mic()
	_apply_out()
	changed.emit()


func person(peer: int) -> Dictionary:
	return people.get(_identity(peer),{"volume":100.0,"mute":false})


func set_person(peer: int, volume: float, mute: bool) -> void:
	var id := _identity(peer)
	people[id] = {"volume":clampf(volume,0.0,300.0),"mute":mute}
	_saved.set_value("people",id,people[id])
	_saved.save(FILE)


func _identity(peer: int) -> String:
	var body := _body(peer)
	var id := str(body.appearance.get("id","")) if body else ""
	return id if id.is_valid_identifier() or id.is_valid_hex_number() else "peer%d" % peer


func display_name(peer: int) -> String:
	var body := _body(peer)
	var title := str(body.appearance.get("name","")) if body else ""
	return title if title!="" else "Mitspieler"


func _body(peer: int) -> CharacterBody3D:
	return world.players.get_node_or_null(str(peer)) as CharacterBody3D


## Ganz tot, nicht nur am Boden: Dann ist sofort Ruhe, bis er wieder aufsteht. Wer nur am Boden liegt, kann um Hilfe rufen.
func silenced(peer: int) -> bool:
	var body := _body(peer)
	return world.in_game and body!=null and body.health<=0 and not body.is_downed()


# ---------------------------------------------------------------- Aufnahme

## Die Kette am Mikrofon läuft komplett in der Engine: Rumpelfilter, Verstärkung, Stimmeffekt, Tiefpass, Abgriff.
func _build_mic() -> void:
	var bus := AudioServer.get_bus_index(MIC)
	while AudioServer.get_bus_effect_count(bus)>0:
		AudioServer.remove_bus_effect(bus,0)
	var chain: Array[AudioEffect] = []
	if settings.rumble:
		var high := AudioEffectHighPassFilter.new()
		high.cutoff_hz = 110.0
		chain.append(high)
	var gain := AudioEffectAmplify.new()
	gain.volume_db = linear_to_db(maxf(settings.gain/100.0,0.0001))
	chain.append(gain)
	match int(settings.effect):
		1,2,3:
			var pitch := AudioEffectPitchShift.new()
			pitch.pitch_scale = [1.0,0.8,0.62,1.55][int(settings.effect)]
			pitch.oversampling = 4
			pitch.fft_size = AudioEffectPitchShift.FFT_SIZE_1024
			chain.append(pitch)
		4:
			var pitch := AudioEffectPitchShift.new()
			pitch.pitch_scale = 0.9
			pitch.fft_size = AudioEffectPitchShift.FFT_SIZE_512
			chain.append(pitch)
			# Sehr kurzes Echo mit viel Rückkopplung: klingt nach Blechdose.
			var tin := AudioEffectDelay.new()
			tin.dry = 0.6
			tin.tap1_delay_ms = 9.0
			tin.tap1_level_db = -3.0
			tin.tap1_pan = 0.0
			tin.tap2_delay_ms = 18.0
			tin.tap2_level_db = -6.0
			tin.tap2_pan = 0.0
			tin.feedback_active = true
			tin.feedback_delay_ms = 9.0
			tin.feedback_level_db = -5.0
			chain.append(tin)
		5,6:
			var low := AudioEffectHighPassFilter.new()
			low.cutoff_hz = 480.0
			chain.append(low)
			var rough := AudioEffectDistortion.new()
			rough.mode = AudioEffectDistortion.MODE_LOFI if settings.effect==5 else AudioEffectDistortion.MODE_OVERDRIVE
			rough.drive = 0.35 if settings.effect==5 else 0.55
			rough.post_gain = -4.0
			chain.append(rough)
	var top := AudioEffectLowPassFilter.new()
	top.cutoff_hz = Codec.RATES[settings.quality]*0.42
	if _masked and settings.mask:
		top.cutoff_hz = 1700.0
	if settings.effect==5:
		top.cutoff_hz = minf(top.cutoff_hz,2900.0)
	top.db = AudioEffectFilter.FILTER_24DB
	chain.append(top)
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 0.5
	chain.append(_capture)
	for effect in chain:
		AudioServer.add_bus_effect(bus,effect)
	var names := AudioServer.get_input_device_list()
	var wanted: String = settings.device if settings.device in names else "Default"
	if AudioServer.input_device!=wanted:
		AudioServer.input_device = wanted


## Läuft vor dem eigenen Spieler gerade eine Story-Szene?
func story() -> bool:
	return world.intro.showing() or not world.workshop.watching.is_empty() or world.undercity.ring.showing() or world.gangs._show>=0.0 or world.heist!=null and not world.heist.cinema.id.is_empty()


## Soll das Mikrofon überhaupt laufen?
func listening() -> bool:
	if not settings.on:
		return false
	return testing or not multiplayer.get_peers().is_empty() or settings.solo and settings.noise and world.in_game


func _run_mic(on: bool) -> void:
	if on==(_mic!=null):
		return
	if on:
		_mic = AudioStreamPlayer.new()
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = MIC
		add_child(_mic)
		_mic.play()
		_capture.clear_buffer()
	else:
		_mic.stop()
		_mic.queue_free()
		_mic = null
		talking = false
		toggled = false
		level_db = -100.0
		heard = 0.0


func _key(just := false) -> bool:
	if force_key:
		return true
	var focus := get_viewport().gui_get_focus_owner()
	if world.chat.visible or focus is LineEdit or focus is TextEdit or world.binding_menu.is_listening():
		return false
	return Input.is_action_just_pressed(&"voice_talk") if just else Input.is_action_pressed(&"voice_talk")


func _process(delta: float) -> void:
	if not world:
		return
	Voices.set_scene(world.in_game and story())
	_run_mic(listening())
	var now := Time.get_ticks_msec()*0.001
	if settings.mode==TALK_TOGGLE and _mic and _key(true):
		toggled = not toggled
	var me := _body(multiplayer.get_unique_id())
	var masked: bool = me!=null and world.crime.masked(multiplayer.get_unique_id())
	if masked!=_masked:
		_masked = masked
		if settings.mask and _mic:
			_build_mic()
	if _mic:
		var need := int(AudioServer.get_mix_rate()*Codec.BLOCK)
		var rounds := 0
		while _capture.get_frames_available()>=need and rounds<4:
			rounds += 1
			feed(Codec.squeeze(_capture.get_buffer(need),int(Codec.RATES[settings.quality]*Codec.BLOCK)),now)
		if _capture.get_frames_available()>need*3:
			# Nach einem Ruckler nicht hinterherhinken.
			_capture.clear_buffer()
	heard = maxf(0.0,heard-delta*18.0)
	_place(delta,now)


## Ein Block Sprache vom Mikrofon (40 ms).
func feed(samples: PackedFloat32Array, now: float) -> void:
	level_db = Codec.loudness(samples)
	match int(settings.mode):
		TALK_HOLD:
			if _key():
				_open_until = now+minf(settings.hold,0.35)
		TALK_AUTO:
			if level_db>settings.open_db:
				_open_until = now+settings.hold+0.05
		TALK_TOGGLE:
			_open_until = now+0.1 if toggled else 0.0
		TALK_OPEN:
			_open_until = now+0.1
	talking = now<_open_until or testing
	if not testing and silenced(multiplayer.get_unique_id()):
		talking = false
		toggled = false
		_open_until = 0.0
	if not talking:
		_agc = lerpf(_agc,1.0,0.02)
		return
	var before := _agc
	if settings.level and level_db>settings.open_db-6.0:
		_agc = lerpf(_agc,clampf(db_to_linear(-20.0-level_db),0.4,5.0),0.18)
	elif not settings.level:
		_agc = 1.0
	var packet := Codec.encode(samples,before,_agc,_codec)
	_sequence = (_sequence+1)&255
	var carry := noise_radius(level_db)
	packet[0] = int(settings.quality)
	packet[1] = clampi(int(level_db*2.0)+200,0,255)
	packet[2] = clampi(int(carry*8.0),0,255)
	packet[3] = _sequence
	if testing:
		_play(0,packet,now)
		return
	if carry>0.0:
		heard = maxf(heard,carry)
	if multiplayer.is_server():
		_disturb(multiplayer.get_unique_id(),carry,now)
	if not multiplayer.get_peers().is_empty():
		_voice.rpc(packet)


## Wie weit ein Laut im Haus trägt: unter der Grenze gar nicht, 20 dB darüber so weit wie eingestellt.
func noise_radius(db: float) -> float:
	if not settings.noise or db<settings.noise_db:
		return 0.0
	return lerpf(minf(3.0,settings.noise_reach),settings.noise_reach,clampf((db-settings.noise_db)/20.0,0.0,1.0))


## Host: Bewohner drehen sich um, suchen, und Geräuschmelder schlagen aus. Nur Maskierte, wie bei Schritten.
func _disturb(peer: int, radius: float, now: float) -> void:
	if radius<=0.0:
		return
	var last: Dictionary = _noise_next.get(peer,{"at":0.0,"most":0.0})
	last.most = maxf(last.most,radius)
	if now>=float(last.at):
		var body := _body(peer)
		if body and body.health>0 and world.crime.masked(peer):
			world.security.hear(world.vents.whereabouts(body),minf(last.most,30.0),peer)
		last.at = now+0.4
		last.most = 0.0
	_noise_next[peer] = last


# ---------------------------------------------------------------- Empfang

@rpc("any_peer","call_remote","unreliable_ordered",2)
func _voice(packet: PackedByteArray) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if packet.size()<=Codec.HEAD or packet.size()>LIMIT or packet[0]>=Codec.RATES.size() or not _body(peer):
		return
	if silenced(peer):
		return
	var now := Time.get_ticks_msec()*0.001
	if multiplayer.is_server():
		_disturb(peer,packet[2]/8.0,now)
	if settings.on:
		_play(peer,packet,now)


func _play(peer: int, packet: PackedByteArray, now: float) -> void:
	if peer!=0 and person(peer).mute:
		return
	var rate: int = Codec.RATES[packet[0]]
	var speaker: Dictionary = speakers.get(peer,{})
	if speaker.is_empty() or speaker.rate!=rate:
		speaker = _speaker(peer,rate,speaker)
	var queued: int = speaker.room-speaker.feed.get_frames_available()
	var fresh: bool = now-float(speaker.last)>0.3 or queued<=0
	speaker.last = now
	speaker.db = (packet[1]-200)*0.5
	speaker.got += 1
	if fresh:
		var quiet := PackedVector2Array()
		quiet.resize(mini(int(rate*settings.buffer/1000.0),speaker.feed.get_frames_available()))
		speaker.feed.push_buffer(quiet)
	elif queued>rate*(settings.buffer/1000.0+0.22):
		# Zu viel aufgestaut: ein Paket weglassen, sonst redet er mit Verzögerung.
		return
	var sound := Codec.decode(packet)
	if speaker.feed.can_push_buffer(sound.size()):
		speaker.feed.push_buffer(sound)


func _speaker(peer: int, rate: int, old: Dictionary) -> Dictionary:
	var slot: int = old.get("slot",-1)
	if old.has("node"):
		old.node.queue_free()
	if slot<0:
		slot = 0
		while speakers.values().any(func(other): return other.slot==slot):
			slot += 1
	var label := StringName("Sprecher%d" % slot)
	var fresh := AudioServer.get_bus_index(label)<0
	var bus := _bus(label,OUT)
	if fresh:
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = 20000.0
		filter.resonance = 0.3
		AudioServer.add_bus_effect(bus,filter)
		AudioServer.add_bus_effect(bus,AudioEffectPanner.new())
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = rate
	stream.buffer_length = 0.8
	var node := AudioStreamPlayer.new()
	node.stream = stream
	node.bus = label
	add_child(node)
	node.play()
	var playback: AudioStreamGeneratorPlayback = node.get_stream_playback()
	speakers[peer] = {"node":node,"feed":playback,"room":playback.get_frames_available(),"rate":rate,"slot":slot,"bus":label,"last":-10.0,"db":-100.0,"got":0,"wall":0.0,"goal":0.0,"look":0.0,"volume":0.0}
	return speakers[peer]


func speaking(peer: int) -> bool:
	return speakers.has(peer) and Time.get_ticks_msec()*0.001-float(speakers[peer].last)<0.25


## Lautstärke nach Abstand, 0 bis 1.
func falloff(distance: float, db := -20.0) -> float:
	if settings.everywhere:
		return 1.0
	# Geflüstert (-45 dB) trägt es halb so weit, gebrüllt (-8 dB) anderthalbmal.
	var carry: float = lerpf(0.5,1.5,clampf((db+45.0)/37.0,0.0,1.0)) if settings.shout else 1.0
	var near: float = settings.near
	var far: float = maxf(settings.reach*carry,near+0.5)
	return pow(1.0-clampf((distance-near)/(far-near),0.0,1.0),settings.curve)


func _place(delta: float, now: float) -> void:
	var me := _body(multiplayer.get_unique_id())
	var camera := get_viewport().get_camera_3d()
	var anyone := false
	for peer in speakers.keys():
		var speaker: Dictionary = speakers[peer]
		var body := _body(peer) if peer!=0 else null
		if peer!=0 and not body or now-float(speaker.last)>20.0:
			speaker.node.queue_free()
			speakers.erase(peer)
			continue
		if now-float(speaker.last)>2.0:
			continue
		var bus := AudioServer.get_bus_index(speaker.bus)
		var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus,0)
		var pan: AudioEffectPanner = AudioServer.get_bus_effect(bus,1)
		var volume := 1.0
		if peer!=0 and me and camera:
			# Schächte liegen tief unter der Karte, deshalb zählt der Ort im Haus darüber.
			var ear: Vector3 = world.vents.whereabouts(me)+HEAD_HIGH
			var mouth: Vector3 = world.vents.whereabouts(body)+HEAD_HIGH
			var way := mouth-ear
			volume = falloff(way.length(),speaker.db)
			if now>=float(speaker.look):
				speaker.look = now+0.15
				speaker.goal = 0.0
				if settings.walls>0.0 and volume>0.0 and not settings.everywhere:
					var hidden: bool = world.vents.inside(me.global_position)!=world.vents.inside(body.global_position)
					if hidden or not Vision._sight_ray(ear,mouth,world.get_world_3d().direct_space_state,[me.get_rid(),body.get_rid()]).is_empty():
						speaker.goal = settings.walls/100.0
			speaker.wall = move_toward(speaker.wall,speaker.goal,delta*4.0)
			var aside := camera.global_basis.x.dot(way.normalized()) if way.length()>0.6 else 0.0
			pan.pan = lerpf(pan.pan,clampf(aside*settings.side/100.0,-1.0,1.0)*0.9,minf(1.0,delta*12.0))
			volume *= person(peer).volume/100.0
		else:
			speaker.wall = 0.0
			pan.pan = 0.0
		volume *= 1.0-speaker.wall*0.5
		if Voices.scene and not settings.scenes and peer!=0:
			volume = 0.0
		if peer!=0 and silenced(peer):
			# Mitten im Wort abgeschnitten, auch was noch in der Leitung ist.
			volume = 0.0
			speaker.last = minf(speaker.last,now-0.5)
		speaker.volume = volume
		filter.cutoff_hz = 18000.0*pow(650.0/18000.0,speaker.wall)
		AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(volume,0.0001)))
		anyone = anyone or peer!=0 and volume>0.05 and now-float(speaker.last)<0.4
	_lower_game(delta,anyone)


## Das Spiel tritt kurz zurück, solange jemand redet.
func _lower_game(delta: float, anyone: bool) -> void:
	var goal: float = settings.duck/100.0 if anyone else 0.0
	if _ducking==goal:
		return
	_ducking = move_toward(_ducking,goal,delta*(4.0 if goal>_ducking else 1.2))
	for id in DUCKED:
		if not _duck.has(id):
			var bus := AudioServer.get_bus_index(id)
			if bus<0:
				continue
			_duck[id] = AudioEffectAmplify.new()
			AudioServer.add_bus_effect(bus,_duck[id])
		_duck[id].volume_db = linear_to_db(maxf(1.0-_ducking,0.02))


func _apply_out() -> void:
	var bus := AudioServer.get_bus_index(OUT)
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(settings.volume/100.0,0.0001)))
	AudioServer.set_bus_mute(bus,settings.volume<=0.0)


func set_testing(on: bool) -> void:
	testing = on
	if not on and speakers.has(0):
		speakers[0].node.queue_free()
		speakers.erase(0)


## Schleicht der Spieler gerade? Maske auf, noch keine Sterne.
func sneaking() -> bool:
	var peer := multiplayer.get_unique_id()
	return world.in_game and world.crime.masked(peer) and world.crime.wanted(peer)<=0


func _exit_tree() -> void:
	for id in _duck:
		_duck[id].volume_db = 0.0
