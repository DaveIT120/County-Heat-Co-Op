extends Node
## Browser im Spiel (gdCEF von Quentin Quadrat, MIT): holt die Erweiterung auf Wunsch von ihrer GitHub-Seite, prüft sie und
## lädt sie erst, wenn der Fernseher YouTube zeigen soll. Sie liegt in user://fernseher, nicht im Projekt (1,5 GB).
## Ohne sie läuft alles wie bisher. Ein Browser je Programmlauf, darum hängt dieser Knoten an der Wurzel und bleibt.

const VERSION := "0.20.0"
const SOURCE := "https://github.com/Lecrapouille/gdcef/releases/download/v0.20.0-godot4/gdcef-0.20.0_godot-4.5.zip"
const SHA := "797a9df00cd35b1b0a37f280c399b2c8cfcd88f591dfe5aaa1a08872e7d9bfd7"
const BYTES := 979323247
const FOLDER := "user://fernseher"
const FILE := "user://fernseher/einstellungen.cfg"
enum {MISSING,FETCH,CHECK,UNPACK,READY,FAILED}

static var _one: Node
var state := MISSING
var note := ""
var share := 0.0
var core: Node
var _http: HTTPRequest
var _thread: Thread
var _calm := 0.0


static func get_one(tree: SceneTree) -> Node:
	if not is_instance_valid(_one):
		_one = new()
		_one.name = "FernsehKern"
		_one.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(_one)
		_one._look()
	return _one


static func system() -> String:
	return "windows" if OS.get_name()=="Windows" else "linux" if OS.get_name()=="Linux" else ""


func _home() -> String:
	var own := OS.get_environment("GDCEF_DIR")
	return own if own!="" else FOLDER.path_join(VERSION)


func _library() -> String:
	return _home().path_join("%s/%s" % [system(),"libgdcef.dll" if system()=="windows" else "libgdcef.so"])


func _look() -> void:
	state = READY if system()!="" and FileAccess.file_exists(_library()) and FileAccess.file_exists(_library().get_base_dir().path_join("libcef.dll" if system()=="windows" else "libcef.so")) else MISSING


# ---------------------------------------------------------------- Holen

func fetch() -> void:
	if state in [FETCH,CHECK,UNPACK,READY] or system()=="":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var room := DirAccess.open(FOLDER).get_space_left()
	if room<3_200_000_000:
		_fail("Zu wenig Platz: 3,2 GB müssen frei sein, es sind %.1f GB." % (room/1.0e9))
		return
	state = FETCH
	share = 0.0
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_chunk_size = 1<<20
	_http.max_redirects = 8
	_http.download_file = FOLDER.path_join("paket.zip")
	add_child(_http)
	_http.request_completed.connect(_fetched)
	if _http.request(SOURCE)!=OK:
		_fail("Der Download ließ sich nicht starten.")


func cancel() -> void:
	if state==FETCH:
		_http.cancel_request()
		_drop()
		state = MISSING


func _drop() -> void:
	if is_instance_valid(_http):
		_http.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER.path_join("paket.zip")))


func _fail(text: String) -> void:
	state = FAILED
	note = text


func _fetched(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		_drop()
		_fail("Download abgebrochen (%d/%d). Prüfe das Internet und versuch es noch einmal." % [result,code])
		return
	_http.queue_free()
	state = CHECK
	share = 0.0
	_thread = Thread.new()
	_thread.start(_unpack.bind(ProjectSettings.globalize_path(FOLDER.path_join("paket.zip")),ProjectSettings.globalize_path(FOLDER),system()))


## Eigener Faden: erst die Prüfsumme, dann nur den Ordner für dieses System auspacken.
func _unpack(zip: String, folder: String, which: String) -> void:
	var file := FileAccess.open(zip,FileAccess.READ)
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_SHA256)
	while file and file.get_position()<file.get_length():
		sum.update(file.get_buffer(1<<22))
		share = float(file.get_position())/file.get_length()
	if not file or sum.finish().hex_encode()!=SHA:
		_done.call_deferred("Die Datei ist beschädigt oder verändert. Ich habe sie gelöscht, versuch es noch einmal.")
		return
	file.close()
	state = UNPACK
	share = 0.0
	var raw := folder.path_join("roh")
	DirAccess.make_dir_recursive_absolute(raw)
	var inner := "gdcef/cef_artifacts/%s" % which
	var tries := [["tar",["-xf",zip,"-C",raw,inner]]] if which=="windows" else [["unzip",["-qo",zip,inner+"/*","-d",raw]],["python3",["-I","-c","import sys,zipfile\nz=zipfile.ZipFile(sys.argv[1])\n[z.extract(n,sys.argv[2]) for n in z.namelist() if n.startswith(sys.argv[3]+'/')]",zip,raw,inner]]]
	var good := false
	for row: Array in tries:
		if OS.execute(row[0],row[1])==0 and FileAccess.file_exists(raw.path_join(inner).path_join("libcef.dll" if which=="windows" else "libcef.so")):
			good = true
			break
	if not good:
		good = _unpack_here(zip,raw,inner)
	if good and which=="linux":
		for name: String in ["gdCefRenderProcess","libcef.so","libgdcef.so"]:
			FileAccess.set_unix_permissions(raw.path_join(inner).path_join(name),0x1ed)
	if good:
		var goal := folder.path_join(VERSION)
		DirAccess.make_dir_recursive_absolute(goal)
		good = DirAccess.rename_absolute(raw.path_join(inner),goal.path_join(which))==OK
	_done.call_deferred("" if good else "Auspacken hat nicht geklappt. Ist genug Platz frei?")


## Notlösung ohne Hilfsprogramm; braucht kurz viel Arbeitsspeicher.
func _unpack_here(zip: String, raw: String, inner: String) -> bool:
	var reader := ZIPReader.new()
	if reader.open(zip)!=OK:
		return false
	var names := Array(reader.get_files()).filter(func(name): return name.begins_with(inner+"/") and not name.ends_with("/") and not ".." in name)
	for i in names.size():
		share = float(i)/names.size()
		DirAccess.make_dir_recursive_absolute(raw.path_join(names[i]).get_base_dir())
		var out := FileAccess.open(raw.path_join(names[i]),FileAccess.WRITE)
		if not out or not out.store_buffer(reader.read_file(names[i])):
			return false
	return not names.is_empty()


func _done(problem: String) -> void:
	_thread.wait_to_finish()
	_thread = null
	_drop()
	if problem=="":
		_look()
	if state!=READY:
		_fail(problem if problem!="" else "Die Erweiterung fehlt nach dem Auspacken.")


## Zusatz wieder löschen: nur der eigene Ordner in user://fernseher, und nur solange kein Browser läuft.
func remove() -> void:
	if state!=READY or is_instance_valid(core) or OS.get_environment("GDCEF_DIR")!="":
		return
	_wipe(FOLDER.path_join(VERSION))
	_look()


func _wipe(folder: String) -> void:
	var here := DirAccess.open(folder)
	if not here:
		return
	here.include_hidden = true
	for file in here.get_files():
		here.remove(file)
	for sub in here.get_directories():
		if not here.is_link(sub):
			_wipe(folder.path_join(sub))
		here.remove(sub)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))


func progress() -> float:
	if state==FETCH and is_instance_valid(_http):
		return clampf(float(_http.get_downloaded_bytes())/BYTES,0.0,1.0)
	return share


# ---------------------------------------------------------------- Browser

static func setting(name: String, fallback: Variant) -> Variant:
	var file := ConfigFile.new()
	file.load(FILE)
	return file.get_value("tv",name,fallback)


static func keep(name: String, value: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var file := ConfigFile.new()
	file.load(FILE)
	file.set_value("tv",name,value)
	file.save(FILE)


## Ist das Spiel beim letzten Mal gleich nach dem Einschalten abgestürzt? Dann erst wieder nach Knopfdruck.
func distrusted() -> bool:
	return bool(setting("startet",false)) and not is_instance_valid(core)


func start() -> bool:
	if is_instance_valid(core):
		return true
	if state!=READY or DisplayServer.get_name()=="headless" and OS.get_environment("GDCEF_DIR")=="":
		return false
	keep("startet",true)
	if not ClassDB.class_exists(&"GdCEF"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
		var card := FOLDER.path_join("gdcef.gdextension")
		var library := ProjectSettings.globalize_path(_library())
		var file := FileAccess.open(card,FileAccess.WRITE)
		file.store_string("[configuration]\nentry_symbol = \"gdcef_library_init\"\ncompatibility_minimum = 4.2\n[libraries]\n%s.x86_64 = \"%s\"\n" % [system(),library])
		file.close()
		if GDExtensionManager.load_extension(card)!=GDExtensionManager.LOAD_STATUS_OK or not ClassDB.class_exists(&"GdCEF"):
			keep("startet",false)
			_fail("Die Erweiterung lässt sich auf diesem Rechner nicht laden.")
			return false
	core = ClassDB.instantiate(&"GdCEF")
	add_child(core)
	var cache := ProjectSettings.globalize_path(FOLDER.path_join("speicher"))
	DirAccess.make_dir_recursive_absolute(cache)
	# Fernwartung aus, Werbeblocker aus (YouTubes Regeln), Video darf ohne Klick starten.
	if not core.initialize({"cache_path":cache,"root_cache_path":cache,"log_file":cache.path_join("protokoll.txt"),"log_severity":"error","remote_debugging_port":0,
		"user_gesture_required":false,"locale":"de","use_gpu":bool(setting("gpu",true)),"enable_media_stream":false}):
		note = str(core.get_error())
		core.queue_free()
		core = null
		keep("startet",false)
		_fail("Der Browser startet nicht: %s" % note)
		return false
	_calm = 8.0
	return true


func browser(url: String, face: TextureRect) -> Node:
	if not start():
		return null
	var view: Node = core.create_browser(url,face,{"frame_rate":30,"enable_ad_block":false,"allow_downloads":false,"javascript_close_windows":false})
	if view:
		view.enable_ad_block(false)
		view.allow_downloads(false)
	core.set_process(true)
	return view


## Kein Browser offen: Der Kern soll nichts kosten.
func rest() -> void:
	if is_instance_valid(core):
		get_tree().create_timer(2.0).timeout.connect(func():
			if is_instance_valid(core) and core.get_child_count()==0:
				core.set_process(false))


func _process(delta: float) -> void:
	if _calm>0.0:
		_calm -= delta
		if _calm<=0.0:
			keep("startet",false)


func _exit_tree() -> void:
	if _thread:
		_thread.wait_to_finish()
	if is_instance_valid(core):
		keep("startet",false)
		core.shutdown()
