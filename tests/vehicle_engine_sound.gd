extends SceneTree
## Motorgeräusch der Skript-Fahrzeuge: läuft beim Fahren lauter/höher, geht nach dem Leerlauf aus.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var failures := 0
	var scene := Node3D.new()
	root.add_child(scene)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.make_current()
	var van := Node3D.new()
	scene.add_child(van)
	var engine: AudioStreamPlayer3D = preload("res://vehicle_engine_sound.gd").attach(van,Vector3(0,1,-2),1.0,-18.0)
	if engine.stream==null:
		var tone := AudioStreamWAV.new()
		tone.format = AudioStreamWAV.FORMAT_16_BITS
		tone.data = PackedByteArray(); tone.data.resize(4410*2)
		tone.loop_mode = AudioStreamWAV.LOOP_FORWARD; tone.loop_end = 4410
		engine.stream = tone
	for i in 40:
		van.position.z -= 0.25
		await process_frame
	var driving_pitch := engine.pitch_scale
	var ok := engine.playing and driving_pitch>0.9
	print(("PASS" if ok else "FAIL")+" fährt: spielt=%s Tonhöhe=%.2f" % [engine.playing,driving_pitch])
	failures += int(not ok)
	for i in 90:
		await process_frame
	ok = engine.pitch_scale<driving_pitch
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<1600:
		await process_frame
	ok = ok and not engine.playing
	print(("PASS" if ok else "FAIL")+" Leerlauf, dann aus: spielt=%s" % engine.playing)
	failures += int(not ok)
	van.position = Vector3(0,0,500)
	for i in 5: await process_frame
	ok = not engine.playing
	print(("PASS" if ok else "FAIL")+" weit weg still")
	failures += int(not ok)
	print("vehicle engine checks finished with %d failures" % failures)
	quit(failures)
