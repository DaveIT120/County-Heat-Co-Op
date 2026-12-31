extends RefCounted

const SAVE_PATH := "user://keybindings.cfg"
const SLOT_ACTIONS := [&"select_primary", &"select_secondary", &"select_throwable", &"select_melee", &"select_fists"]
const VEHICLE_MOVEMENT := {&"vehicle_forward":&"move_forward",&"vehicle_reverse":&"move_back",
	&"vehicle_left":&"move_left",&"vehicle_right":&"move_right"}
const SHARED := [&"pause_menu",&"coop_menu",&"command_chat",&"command_chat_alt",&"interact",&"field_inventory",
	&"world_map",&"phone",&"property_info",&"toggle_mask",&"wardrobe",&"customize_weapon",&"toggle_flashlight",&"voice_talk"]
## Neue Standardtasten seit Fassung 2. Wer hier noch die alte Taste gespeichert hat, bekommt die neue.
## Fassung 3: Q lehnt links, E rechts; was vorher dafür gespeichert war, gilt nicht mehr.
## Fassung 4: X heilt, Y sieht die Waffe an (vorher umgekehrt). Wer beide Tasten selbst verändert hat, behält seine.
const LAYOUT := 4
const SWAPPED := {&"inspect_weapon":KEY_X,&"use_medicine":KEY_Y}
const RESET := [&"lean_left",&"lean_right"]
const MOVED := {&"interact":KEY_E,&"inspect_weapon":KEY_F,&"toggle_flashlight":KEY_Q,&"vehicle_brake":KEY_X}
const PLAYER := 1
const VEHICLE := 2
const ACTIONS := {
	&"move_forward": ["Vorwärts", KEY_W],
	&"move_back": ["Rückwärts", KEY_S],
	&"move_left": ["Links", KEY_A],
	&"move_right": ["Rechts", KEY_D],
	&"jump": ["Springen", KEY_SPACE],
	&"toggle_camera": ["Perspektive wechseln", KEY_V],
	&"cycle_camera_view": ["Third-Person-Ansicht wechseln", KEY_B],
	&"select_primary": ["Primärslot", KEY_1],
	&"select_secondary": ["Sekundärslot", KEY_2],
	&"select_throwable": ["Wurfobjekt-Slot", KEY_3],
	&"select_melee": ["Nahkampfwaffe", KEY_4],
	&"select_fists": ["Fäuste", KEY_5],
	&"pause_menu": ["Hauptmenü", KEY_ESCAPE],
	&"coop_menu": ["Koop-Menü", KEY_TAB],
	&"command_chat": ["Befehlschat", KEY_T],
	&"command_chat_alt": ["Befehlschat (zweite Taste)", KEY_SLASH],
	&"crouch": ["Ducken", KEY_C],
	&"fly_down": ["Ducken, halten: Hinlegen / beim Rennen: Rutschen / Sinken", KEY_CTRL],
	&"lean_left": ["Nach links lehnen", KEY_Q],
	&"lean_right": ["Nach rechts lehnen", KEY_E],
	&"lean_far": ["Weiter hinauslehnen (mit Ausfallschritt)", KEY_ALT],
	&"fly_boost": ["Sprinten / Flugschub", KEY_SHIFT],
	&"interact": ["Benutzen / Aufheben / Hinrichten / Einschüchtern / Blut wegwischen", KEY_F],
	&"fire": ["Schießen", MOUSE_BUTTON_LEFT, true],
	&"aim_weapon": ["Waffe anlegen", MOUSE_BUTTON_RIGHT, true],
	&"kick": ["Tritt im Faustkampf, mit der Waffe wegstoßen", MOUSE_BUTTON_MIDDLE, true],
	&"zoom_in": ["Visier stärker zoomen", MOUSE_BUTTON_WHEEL_UP, true],
	&"zoom_out": ["Visier schwächer zoomen", MOUSE_BUTTON_WHEEL_DOWN, true],
	&"reload": ["Nachladen", KEY_R],
	&"inspect_weapon": ["Waffe ansehen", KEY_Y],
	&"customize_weapon": ["Waffe anpassen / im Inventar ablegen", KEY_G],
	&"field_inventory": ["Inventar", KEY_I],
	&"world_map": ["Gesamtkarte", KEY_M],
	&"phone": ["Handy öffnen", KEY_P],
	&"property_info": ["Gebäude und Beute", KEY_L],
	&"toggle_mask": ["Maske aufsetzen oder abnehmen", KEY_N],
	&"wardrobe": ["Kleidung und Ausrüstung", KEY_O],
	&"toggle_flashlight": ["Taschenlampe / Autolicht", KEY_Z],
	&"toss_coin": ["1-Dollar-Münze werfen", KEY_K],
	&"holster": ["Waffe ziehen / wegstecken", KEY_H],
	&"use_medicine": ["Verband oder Erste Hilfe benutzen", KEY_X],
	&"vehicle_forward": ["Beschleunigen", KEY_W],
	&"vehicle_reverse": ["Bremsen / Rückwärtsfahren", KEY_S],
	&"vehicle_left": ["Links lenken", KEY_A],
	&"vehicle_right": ["Rechts lenken", KEY_D],
	&"vehicle_brake": ["Handbremse / Driften", KEY_SPACE],
	&"vehicle_autopilot": ["Auto zum Kartenmarker fahren", KEY_J],
	&"race_challenge": ["Rennfahrer herausfordern (im Auto)", KEY_U],
	&"voice_talk": ["Sprechen (Sprachchat)", KEY_CAPSLOCK],
	&"preview_damage": ["Trefferfeedback testen", KEY_F4],
}


func load_bindings() -> void:
	apply_defaults()
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	var pending := {}
	var version := int(config.get_value("layout","version",1))
	var older := version<2
	for action in editable_actions():
		if not config.has_section_key("bindings", action) or version<3 and RESET.has(action):
			continue
		var saved: Variant = config.get_value("bindings", action)
		if saved is InputEventKey or saved is InputEventMouseButton:
			var clean := normalize(saved)
			if clean != null and not (older and MOVED.has(action) and signature(clean)=="key:%d" % MOVED[action]):
				pending[action] = clean
	if version<4 and SWAPPED.keys().all(func(action): return pending.has(action) and signature(pending[action])=="key:%d" % SWAPPED[action]):
		for action in SWAPPED:
			pending.erase(action)
	# Save files represent the whole layout. Validate together so that swaps
	# between two default keys are restored in either action order.
	var layout := {}
	for action in pending:
		if _taken(layout,action,pending[action]):
			return
		_reserve(layout,action,pending[action])
	for action in editable_actions():
		if pending.has(action):
			continue
		var binding: InputEvent = InputMap.action_get_events(action)[0]
		if VEHICLE_MOVEMENT.has(action):
			binding = pending.get(VEHICLE_MOVEMENT[action],binding)
		if _taken(layout,action,binding):
			binding = InputMap.action_get_events(action)[0]
		if _taken(layout,action,binding):
			binding = _unused_key(layout,action)
		pending[action] = binding
		_reserve(layout,action,binding)
	for action in pending:
		set_binding(action, pending[action])


static func context(action: StringName) -> int:
	if SHARED.has(action):
		return PLAYER | VEHICLE
	return VEHICLE if String(action).begins_with("vehicle_") or action==&"race_challenge" else PLAYER


static func _taken(layout: Dictionary,action: StringName,event: InputEvent) -> bool:
	return (int(layout.get(signature(event),0)) & context(action))!=0


static func _reserve(layout: Dictionary,action: StringName,event: InputEvent) -> void:
	var key := signature(event)
	layout[key] = int(layout.get(key,0)) | context(action)


func _unused_key(layout: Dictionary,action: StringName) -> InputEventKey:
	var binding := InputEventKey.new()
	for code in range(KEY_A,KEY_Z+1)+range(KEY_F1,KEY_F35+1):
		binding.physical_keycode = code
		if not _taken(layout,action,binding):
			break
	return binding


func save_bindings() -> Error:
	var config := ConfigFile.new()
	config.set_value("layout","version",LAYOUT)
	for action in editable_actions():
		config.set_value("bindings", action, InputMap.action_get_events(action)[0])
	return config.save(SAVE_PATH)


func apply_defaults() -> void:
	for action in editable_actions():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if ACTIONS[action].size() == 3:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = ACTIONS[action][1]
			set_binding(action, mouse)
			continue
		var binding := InputEventKey.new()
		if action == &"command_chat_alt":
			binding.keycode = KEY_SLASH
		else:
			binding.physical_keycode = ACTIONS[action][1]
		set_binding(action, binding)


static func editable_actions() -> Array[StringName]:
	var actions: Array[StringName] = []
	for action in ACTIONS:
		if action != &"preview_damage" or OS.is_debug_build():
			actions.append(action)
	return actions


static func normalize(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		if event.physical_keycode == 0:
			var logical := InputEventKey.new()
			logical.keycode = event.keycode
			return logical if logical.keycode != 0 else null
		var binding := InputEventKey.new()
		binding.physical_keycode = event.physical_keycode
		return binding
	if event is InputEventMouseButton and event.button_index in [
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2,
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
	]:
		var binding := InputEventMouseButton.new()
		binding.button_index = event.button_index
		return binding
	return null


static func signature(event: InputEvent) -> String:
	if event is InputEventKey:
		return "key:%s" % (event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	return "mouse:%s" % event.button_index


static func opens_command_chat(event: InputEvent) -> bool:
	if event.is_action_pressed("command_chat") or event.is_action_pressed("command_chat_alt"):
		return true
	# A slash typed with Shift on international layouts may only arrive as Unicode.
	if event is InputEventKey and event.pressed and not event.echo and event.unicode == 47:
		var alternate := InputMap.action_get_events(&"command_chat_alt")[0]
		return alternate is InputEventKey and alternate.keycode == KEY_SLASH and alternate.physical_keycode == 0
	return false


static func conflict_for(action: StringName, event: InputEvent) -> StringName:
	for other in editable_actions():
		if other != action and (context(other) & context(action))!=0 and signature(InputMap.action_get_events(other)[0]) == signature(event):
			return other
	return &""


static func set_binding(action: StringName, event: InputEvent) -> void:
	Input.action_release(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)


static func display_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	var event := events[0]
	if event is InputEventKey:
		if event.physical_keycode == 0:
			return OS.get_keycode_string(event.keycode)
		if DisplayServer.get_name() == "headless":
			return OS.get_keycode_string(event.physical_keycode)
		var current_layout := DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
		return OS.get_keycode_string(current_layout if current_layout != 0 else event.physical_keycode)
	var mouse_names := {
		MOUSE_BUTTON_LEFT: "Linke Maustaste",
		MOUSE_BUTTON_RIGHT: "Rechte Maustaste",
		MOUSE_BUTTON_MIDDLE: "Mittlere Maustaste",
		MOUSE_BUTTON_WHEEL_UP: "Mausrad hoch",
		MOUSE_BUTTON_WHEEL_DOWN: "Mausrad runter",
		MOUSE_BUTTON_XBUTTON1: "Maustaste 4",
		MOUSE_BUTTON_XBUTTON2: "Maustaste 5",
	}
	return mouse_names.get(event.button_index, event.as_text())
