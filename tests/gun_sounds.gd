extends SceneTree
## Jede Waffe hat eigene Schüsse in drei Aufnahmen, dazu leise und ferne; alle enden in Stille.
const Sounds := preload("res://field_audio.gd")
const Catalog := preload("res://weapon_catalog.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func run() -> void:
	var owner_of := {}; var cues := [&"shot_rocket",&"shot_tank",&"shot_flame"]
	for id: StringName in Catalog.WEAPONS:
		if Catalog.weapon(id).style in [&"launcher",&"flamethrower"]: continue
		var own := Sounds.shot(id,false); check(own==&"crossbow" or own==StringName("shot_"+str(id)),"%s: eigener Schuss" % id)
		for cue in [own,Sounds.shot(id,true),Sounds.shot(id,false,true)]:
			if cue not in cues: cues.append(cue)
	for cue: StringName in cues:
		var takes := {}
		for i in 12:
			var clip := Sounds.track(cue)
			if clip: takes[hash(clip.data)] = clip
		var fine := takes.size()>=(1 if cue==&"crossbow" else 2 if cue in [&"shot_rocket",&"shot_tank",&"shot_flame"] else 3)
		for path in takes:
			var clip: AudioStreamWAV = takes[path]; var id := hash(clip.data)
			fine = fine and clip.get_length()>0.3 and clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and not owner_of.has(id); owner_of[id] = cue
			if clip.format==AudioStreamWAV.FORMAT_16_BITS: fine = fine and absi(clip.data.decode_s16(clip.data.size()-2))<40
		check(fine,"%s: %d Aufnahmen, keine doppelt" % [cue,takes.size()])
	var shots := func(name: String) -> Array: var box: AudioStreamRandomizer = load("res://assets/audio/shots/%s.res" % name); return range(box.streams_count).map(func(i): return box.get_stream(i))
	var stage := Node3D.new(); root.add_child(stage); var ear := Camera3D.new(); stage.add_child(ear); ear.make_current(); await process_frame
	for i in 60:
		Sounds.play_shot(stage,&"minigun",Vector3(0,0,-3),false)
		OS.delay_msec(50); await process_frame
	var voices: Array = stage.get_meta("world_sound_players",[]); print("  Stimmen bei Dauerfeuer: ",voices.size()); check(voices.size()<20,"Dauerfeuer verschluckt nichts")
	Sounds.play_shot(stage,&"anti_rifle",Vector3(0,0,-90),false); check(voices.any(func(v): return v.stream in shots.call("far_big")),"weit weg klingt es fern")
	Sounds.play_shot(stage,&"pistol",Vector3(0,0,-3),true); check(voices.any(func(v): return v.stream in shots.call("quiet_pistol")),"mit Schalldämpfer leise")
	print("failures: ",failures); quit(failures)
