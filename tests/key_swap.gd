extends SceneTree
## X heilt, Y sieht die Waffe an. Alte Tastenlisten wechseln mit, selbst gewählte Tasten bleiben.
const Keys := preload("res://keybindings.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func key(action: StringName) -> int: return InputMap.action_get_events(action)[0].physical_keycode
func save(version: int, changes: Dictionary) -> void:
	var keys := Keys.new(); keys.apply_defaults(); var config := ConfigFile.new(); config.set_value("layout","version",version)
	for action in Keys.editable_actions(): config.set_value("bindings",action,InputMap.action_get_events(action)[0])
	for action in changes:
		var press := InputEventKey.new(); press.physical_keycode = changes[action]; config.set_value("bindings",action,press)
	config.save(Keys.SAVE_PATH); keys.load_bindings()
func run() -> void:
	var old := FileAccess.get_file_as_bytes(Keys.SAVE_PATH) if FileAccess.file_exists(Keys.SAVE_PATH) else PackedByteArray()
	Keys.new().apply_defaults(); check(key(&"use_medicine")==KEY_X and key(&"inspect_weapon")==KEY_Y,"neu: X heilt, Y sieht an")
	check(Keys.editable_actions().all(func(action): return Keys.conflict_for(action,InputMap.action_get_events(action)[0])==&""),"keine Taste doppelt")
	save(3,{&"inspect_weapon":KEY_X,&"use_medicine":KEY_Y,&"phone":KEY_F6}); check(key(&"use_medicine")==KEY_X and key(&"inspect_weapon")==KEY_Y and key(&"phone")==KEY_F6,"alte Liste: getauscht, der Rest bleibt")
	save(3,{&"inspect_weapon":KEY_X,&"use_medicine":KEY_U}); check(key(&"use_medicine")==KEY_U and key(&"inspect_weapon")==KEY_X,"selbst gewählte Tasten bleiben")
	save(4,{&"inspect_weapon":KEY_X,&"use_medicine":KEY_Y}); check(key(&"use_medicine")==KEY_Y,"wer später zurücktauscht, behält das")
	if old.is_empty(): DirAccess.remove_absolute(Keys.SAVE_PATH)
	else: FileAccess.open(Keys.SAVE_PATH,FileAccess.WRITE).store_buffer(old)
	print("failures: ",failures); quit(failures)
