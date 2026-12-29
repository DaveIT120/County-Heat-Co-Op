extends SceneTree
## Packt die Aufnahmen aus make_guns.py je Waffe in eine Datei: assets/audio/shots/<name>.res (AudioStreamRandomizer).
## godot --headless --path . -s res://tools/sounds/pack_guns.gd -- <Ordner mit den WAV-Dateien>
func _init() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute("res://assets/audio/shots")
	var takes := {}
	var files := Array(DirAccess.get_files_at(folder)).filter(func(f): return f.ends_with(".wav"))
	files.sort()
	for file: String in files:
		var name := file.get_basename().rsplit("_",true,1)[0]
		if not takes.has(name): takes[name] = AudioStreamRandomizer.new()
		takes[name].add_stream(-1,AudioStreamWAV.load_from_file(folder.path_join(file),{"compress/mode":2}))
	for name: String in takes:
		ResourceSaver.save(takes[name],"res://assets/audio/shots/%s.res" % name,ResourceSaver.FLAG_COMPRESS)
	print(takes.size()," Waffen gepackt")
	quit()
