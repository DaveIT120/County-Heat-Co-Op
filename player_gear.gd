extends Node

const Inventory := preload("res://field_inventory.gd")
const Pistol := preload("res://pistol_spec.gd")
const Rig := preload("res://first_person_rig.gd")
const Sounds := preload("res://field_audio.gd")
const Bindings := preload("res://keybindings.gd")

signal changed

var player: CharacterBody3D
var site: Node3D
var inventory := Inventory.new()
var attachments := {&"sight": false, &"magazine": false, &"barrel": false}
var equipped := false
var customizing := false
var loaded := 0
var rig: Rig
var _seen: Dictionary = {}
var _fire_delay := 0.0
var _take_pressed := false
var _fire_pressed := false
var _focus: StringName
var _message := ""
var _message_time := 0.0
var _camera_was_third := false
var _fov: Tween
var _audio: AudioStreamPlayer
var _prompt: Label


func _ready() -> void:
	rig = Rig.new()
	add_child(rig)
	rig.action_finished.connect(_finish_action)
	rig.animation_cue.connect(_animation_sound)
	_audio = AudioStreamPlayer.new()
	_audio.volume_db = -13.0
	add_child(_audio)
	var overlay := CanvasLayer.new()
	overlay.layer = 3
	add_child(overlay)
	_prompt = Label.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.anchor_left = 0.0
	_prompt.anchor_right = 1.0
	_prompt.offset_top = 30.0
	_prompt.offset_bottom = 60.0
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_shadow_color", Color("#151515"))
	_prompt.add_theme_constant_override("shadow_offset_x", 1)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	overlay.add_child(_prompt)


func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("interact"):
		_take_pressed = true
	elif event.is_action_pressed("fire"):
		_fire_pressed = true
	elif event.is_action_pressed("reload"):
		reload()
	elif event.is_action_pressed("inspect_weapon"):
		inspect()
	elif event.is_action_pressed("holster"):
		set_equipped(not equipped)
	else:
		return false
	return true


func update_gear(delta: float, planar_speed: float, grounded: bool) -> void:
	_fire_delay = maxf(0.0, _fire_delay - delta)
	_message_time = maxf(0.0, _message_time - delta)
	var driving: bool = player.car_pose > 0.03
	var available: bool = player.input_enabled and rig.action == &"" and not customizing
	_focus = site.looked_at(player) if available and site else &""
	if _take_pressed and available:
		_interact()
	if _fire_pressed and available and not driving:
		_fire()
	_take_pressed = false
	_fire_pressed = false
	rig.update_view(delta, (not player.third_person or customizing) and not driving, planar_speed, grounded)
	_prompt.visible = player.input_enabled and not customizing
	_prompt.text = _context_label()


func _interact() -> void:
	if _focus == &"":
		return
	if Inventory.ITEMS.has(_focus) and player.car_pose < 0.03:
		site.take(_focus, self)
	else:
		site.car.request_control(_focus)


func _context_label() -> String:
	if rig.action == &"pickup":
		return "County Pistol"
	if _message_time > 0:
		return _message
	if _focus == &"":
		return ""
	var description := ""
	if Inventory.ITEMS.has(_focus):
		description = "Take %s" % Inventory.ITEMS[_focus].name
	else:
		match _focus:
			&"enter_car": description = "Open driver's door" if site.car.driver_id == 0 else "Driver's seat occupied"
			&"exit_car": description = "Step out" if absf(site.car.speed) < 1.0 else "Stop the car to step out"
			&"car_ignition": description = "Stop engine" if site.car.engine_on else "Start engine"
			&"car_lights": description = "Switch headlights off" if site.car.headlights_on else "Switch headlights on"
			&"car_radio": description = "Next radio station"
	if description.is_empty():
		return ""
	return "[%s]   %s" % [Bindings.display_name(&"interact"), description]


func notice(message: String) -> void:
	_message = message
	_message_time = 1.7


func take_loot(item: StringName, quantity: int) -> int:
	if item == &"pistol" and inventory.count(item) > 0:
		return 0
	var accepted := inventory.add(item, quantity)
	if accepted == 0:
		notice("Inventory full")
		return 0
	if item == &"pistol":
		loaded = Pistol.DEFAULT_CAPACITY
		set_equipped(true)
		if not _seen.has(item):
			_seen[item] = true
			_start_action(&"pickup")
	else:
		notice("%s  +%d" % [Inventory.ITEMS[item].name, accepted])
	_refresh()
	return accepted


func locked() -> bool:
	return rig.action == &"pickup"


func busy() -> bool:
	return rig.action != &""


func set_equipped(value: bool) -> void:
	if busy() or player.car_pose > 0.03 or (value and inventory.count(&"pistol") == 0):
		return
	equipped = value
	rig.set_equipped(equipped)
	if equipped:
		player.hud.active_slot = 1
	_refresh()


func select_slot(index: int) -> void:
	set_equipped(index == 1)
	player.hud.active_slot = index
	player.hud.queue_redraw()


func _fire() -> void:
	if not equipped or _fire_delay > 0:
		return
	_fire_delay = 0.19
	if loaded == 0:
		_play_sound(&"latch")
		notice("Magazine empty")
		return
	loaded -= 1
	var accuracy := 0.009 if attachments.sight else 0.017
	if player.running:
		accuracy *= 1.8
	rig.kick()
	player.camera.rotation.x = minf(player.camera.rotation.x + (0.012 if attachments.barrel else 0.030), player.MAX_PITCH)
	player._sync_cameras()
	site.fire(player, accuracy)
	_refresh()


func magazine_capacity() -> int:
	return Pistol.EXTENDED_CAPACITY if attachments.magazine else Pistol.DEFAULT_CAPACITY


func reload() -> void:
	if not equipped or busy() or player.car_pose > 0.03:
		return
	if loaded >= magazine_capacity():
		notice("Magazine is full")
	elif inventory.count(&"rounds") == 0:
		notice("No spare ammunition")
	else:
		_start_action(&"reload")


func inspect() -> void:
	if equipped and not busy() and player.car_pose < 0.03:
		_start_action(&"inspect")


func _start_action(action: StringName) -> void:
	_camera_was_third = player.third_person
	player._set_third_person(false)
	rig.play_action(action)
	if action == &"pickup":
		player.hud.hide()
		_zoom(60.0, 0.36)


func _finish_action(action: StringName) -> void:
	if action == &"reload":
		loaded += inventory.remove(&"rounds", magazine_capacity() - loaded)
		_refresh()
	if action == &"pickup":
		player.hud.show()
		_zoom(75.0, 0.28)
	player._set_third_person(_camera_was_third)


func _zoom(target: float, time: float) -> void:
	if _fov:
		_fov.kill()
	_fov = create_tween().set_trans(Tween.TRANS_SINE)
	_fov.tween_property(player.camera, "fov", target, time)


func _animation_sound(action: StringName) -> void:
	_play_sound(&"latch" if action == &"reload" else &"confirm")


func _play_sound(id: StringName) -> void:
	_audio.stream = Sounds.track(id)
	_audio.play()


func open_customization() -> bool:
	if not equipped or busy() or player.car_pose > 0.03:
		notice("Hold the pistol to customize it")
		return false
	_camera_was_third = player.third_person
	player._set_third_person(false)
	customizing = true
	player.hud.hide()
	rig.set_customizing(true)
	return true


func close_customization(restore_camera := true) -> void:
	if not customizing:
		return
	customizing = false
	player.hud.show()
	rig.set_customizing(false)
	if restore_camera:
		player._set_third_person(_camera_was_third)


func change_part(slot: StringName) -> String:
	var item: StringName = Pistol.PARTS.get(slot, &"")
	if item == &"" or not customizing:
		return ""
	if attachments[slot]:
		var overflow := maxi(0, loaded - Pistol.DEFAULT_CAPACITY) if slot == &"magazine" else 0
		var trial := Inventory.new()
		trial.slots.assign(inventory.slots.duplicate(true))
		if trial.add(item, 1) != 1 or (overflow > 0 and trial.add(&"rounds", overflow) != overflow):
			return "Make room in your inventory first."
		inventory.slots.assign(trial.slots)
		loaded -= overflow
		attachments[slot] = false
	elif inventory.remove(item, 1) == 1:
		attachments[slot] = true
	else:
		return "Take this part from the table first."
	rig.set_parts(attachments)
	_refresh()
	return ""


func discard(index: int) -> void:
	if index >= 0 and index < inventory.slots.size() and inventory.slots[index].item != &"pistol":
		inventory.slots.remove_at(index)
		_refresh()


func _refresh() -> void:
	if inventory.count(&"pistol") > 0:
		player.set_weapon_slot(1, "County Pistol", loaded, inventory.count(&"rounds"))
	var grenades := inventory.count(&"grenade")
	player.set_throwables("Grenade", grenades)
	changed.emit()
