extends Node

const Drinks := preload("res://casino_drinks.gd")
var drink_index := -1
var sips_left := 0
var sip_time := 0.0

const Inventory := preload("res://field_inventory.gd")
const Storm := preload("res://storm_gun.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Play := preload("res://county_play_settings.gd")
const ActionBox := preload("res://action_box.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Pistol := preload("res://pistol_spec.gd")
const Rig := preload("res://first_person_rig.gd")
const Sounds := preload("res://field_audio.gd")
const Bindings := preload("res://keybindings.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const MeleeInput := preload("res://melee_input.gd")
const THROW_CHARGE_TIME := 0.95

signal changed

var player: CharacterBody3D
var site: Node3D
var inventory := Inventory.new()
var outfit := {&"shirt": &"", &"eyewear": &"", &"vest": &"", &"headwear": &"", &"gloves": &"", &"mask": &"", &"pants": &"", &"shoes": &"", &"watch": &""}
## Umgefärbte Kleidungsstücke: Stück -> Farbe.
var dyes := {}
var held_item: StringName
var test_caliber := &"rounds"
var weapon_id: StringName
var _weapons: Dictionary = {}
var _assigned: Array[StringName] = [&"", &""]
## Wurfgeschoss (Platz 3) und Nahkampfwaffe (Platz 4), die man griffbereit trägt; &"" = automatisch, &"-" = keins.
var _picks: Array[StringName] = [&"",&"",&""]
const Stims := preload("res://stims.gd")
var attachments: Dictionary:
	get:
		var parts: Dictionary = _weapons.get(weapon_id, {}).get("parts", {})
		return Catalog.tidy_parts(parts)
var equipped := false
var customizing := false
var lamp_switch := false
var phone_switch := false
var loaded: int:
	get:
		return _weapons.get(weapon_id, {}).get("loaded", 0)
	set(value):
		if _weapons.has(weapon_id):
			_weapons[weapon_id].loaded = value
var rig: Rig
var _seen: Dictionary = {}
var _fire_delay := 0.0
## Schüsse, die von einer Salve noch kommen, und Drehzahl der Minigun (0 bis 1).
var _salvo := 0
var _beats := 0
var spin := 0.0
var _take_pressed := false
var _fire_pressed := false
var _third_shot_queued := false
var _third_shot_ready := false
var _focus: StringName
var _finisher: StringName
var _cleanable := false
var _message := ""
var _message_time := 0.0
var _camera_was_third := false
var _fov: Tween
var _audio: AudioStreamPlayer
var _prompt: ActionBox
## Was hier alles geht, in der Reihenfolge der Dringlichkeit: {id,key,text,sign}. Die gewählte Zeile löst
## die Benutzen-Taste aus, das Mausrad wechselt.
var _options: Array = []
var _partner := ""
var _choice := 0
var _option_ids := ""
var _aiming := false
var _magnification := 1
var _sniper_aim := false
var _held_stack: Dictionary = {}
var throw_charge := -1.0
var _throw_released := false
var fists := MeleeInput.new()
var _laser_zoom := false
var service_pose := Vector2(-1, 0)
var service_item: StringName
var service_wheel := -1
var service_car: Node
var deploying := false
var deployment_heading := 0.0
var deployment_time := 0.0
var _deployed_trigger := false
var _mount_aim_pressed := false
var _small_pickup: StringName
var _pickup_time := 0.0
var _pickup_height := -9.0
const SMALL_PICKUP_TIME := 0.42


func _ready() -> void:
	rig = Rig.new()
	add_child(rig)
	if player.appearance.has("boxers"):
		dress_rags(false)
		player.model.set_outfit(outfit,dyes)
	rig.set_shirt(outfit, player.jacket_color, int(player.appearance.get("style",0)),dyes,player.model)
	if not player.appearance.is_empty():
		rig.set_skin(preload("res://county_profiles.gd").color(player.appearance,"skin"))
	rig.action_finished.connect(_finish_action)
	rig.animation_cue.connect(_animation_sound)
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"Effects"
	_audio.volume_db = -13.0
	add_child(_audio)
	var overlay := CanvasLayer.new()
	overlay.layer = 3
	add_child(overlay)
	_prompt = ActionBox.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.anchor_left = 0.0
	_prompt.anchor_right = 1.0
	_prompt.offset_top = 30.0
	_prompt.offset_bottom = 60.0
	overlay.add_child(_prompt)


func hold_drink(index: int) -> void:
	pack_mount()
	set_equipped(false)
	drink_index = index
	sips_left = Drinks.MENU[index].sips
	sip_time = 0.0


func _tick_drink(delta: float) -> void:
	if sip_time<=0:
		return
	sip_time = maxf(0,sip_time-delta)
	if sip_time>0:
		return
	sips_left -= 1
	if sips_left==0:
		drink_index = -1
		notice("Glas leer.")


func dragging() -> bool:
	return site!=null and site.get_parent().bodies.carrying(player.get_multiplayer_authority())


## Beide Hände werden gebraucht: Waffe und Gegenstand weg.
func empty_hands() -> void:
	pack_mount()
	_cancel_throw()
	equipped = false
	rig.set_equipped(false)
	_set_carried_item(&"")
	_refresh()


## Medizin-Taste: antippen benutzt, halten und Mausrad wechselt.
var _medicine_held := false
var _medicine_turned := false


func handle_input(event: InputEvent) -> bool:
	if _medicine_held and (event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out")):
		_medicine_turned = true
		cycle_medicine(-1 if event.is_action_pressed("zoom_in") else 1)
		return true
	if event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out"):
		if step_option(-1 if event.is_action_pressed("zoom_in") else 1):
			return true
	if dragging():
		if event.is_action_pressed("fire"):
			site.get_parent().bodies.request_release(true)
		elif event.is_action_pressed("interact"):
			_take_pressed = true
		return not event is InputEventMouseMotion and not event.is_action("toggle_camera") and not event.is_action("cycle_camera_view")
	if drink_index>=0:
		if event.is_action_pressed("fire") and sip_time<=0 and not player.phone_raised:
			sip_time = Drinks.MENU[drink_index].duration
		return not event is InputEventMouseMotion and not event.is_action("toggle_camera")
	if site and site.get_parent().brawl.input(event,self):
		return true
	if equipped and event.is_action_pressed("kick") and site and site.get_parent().shove.push(player):
		return true
	if _can_use_fists() and fists.input(event, self):
		return true
	if held_item != &"" and held_item!=&"loot_bag" and event.is_action(&"aim_weapon"):
		if event.is_action_pressed(&"aim_weapon") and not busy() and player.car_pose < 0.03:
			throw_charge = 0.0
			_throw_released = false
		elif event.is_action_released(&"aim_weapon") and throw_charge >= 0.0:
			_throw_released = true
		return true
	elif event.is_action_pressed("interact") and deploying:
		pack_mount()
	elif event.is_action_pressed("interact"):
		_take_pressed = true
	elif event.is_action_pressed("fire"):
		if rig.action==&"reload_shell" and loaded>0:
			rig.cancel_shell_reload()
		_fire_pressed = true
	elif equipped and Catalog.weapon(weapon_id).mounted and event.is_action_pressed("aim_weapon"):
		_mount_aim_pressed = true
	elif event.is_action_pressed("reload"):
		reload()
	elif event.is_action_pressed("inspect_weapon"):
		inspect()
	elif event.is_action_pressed("use_medicine"):
		_medicine_held = true
		_medicine_turned = false
	elif event.is_action_released("use_medicine") and _medicine_held:
		_medicine_held = false
		if not _medicine_turned:
			use_medicine()
	elif event.is_action_pressed("holster"):
		set_equipped(not equipped)
	elif wants_aim() and (event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out")):
		_step_zoom(1 if event.is_action_pressed("zoom_in") else -1)
	else:
		return false
	return true


## Lampe an der gezogenen Waffe oder die Taschenlampe in der Hand.
func has_lamp() -> bool:
	return equipped and held_item==&"" and attachments.get(&"light",&"")==&"weapon_light" or held_item==&"flashlight"


func toggle_phone_light() -> void:
	phone_switch = not phone_switch
	if phone_switch:
		lamp_switch = false
	_play_sound(&"latch")


func toggle_lamp() -> void:
	# Ohne Lampe in der Hand oder an der Waffe leuchtet das Handy.
	if not has_lamp():
		toggle_phone_light()
		return
	phone_switch = false
	lamp_switch = not lamp_switch
	_play_sound(&"latch")


func wants_aim() -> bool:
	return equipped and player.input_enabled and (player.car_pose < 0.03 or player.lean>0.6) and not busy() and not customizing \
		and (not Catalog.weapon(weapon_id).mounted or deploying and deployment_time >= 0.43) and Input.is_action_pressed("aim_weapon")


func wants_shot_pose() -> bool:
	if not equipped or not _has_round_to_fire() or busy() or customizing or not player.input_enabled:
		return false
	return _third_shot_ready or _third_shot_queued or (_fire_delay <= 0.02 and (_fire_pressed or _automatic_fire()))


func _automatic_fire() -> bool:
	return equipped and Catalog.weapon(weapon_id).automatic and Input.is_action_pressed("fire") and (spin>=1.0 or not Catalog.SPIN_UP.has(weapon_id))


## Die Minigun läuft an, solange Feuer oder Zielen gehalten wird, und läuft danach aus.
func _turn_barrels(delta: float) -> void:
	var turning: bool = equipped and Catalog.SPIN_UP.has(weapon_id) and not busy() and player.input_enabled and player.car_pose<0.03
	if turning and (Input.is_action_pressed("fire") or Input.is_action_pressed("aim_weapon")):
		if spin<=0.0:
			_play_sound(&"minigun_spin")
		spin = minf(1.0,spin+delta/float(Catalog.SPIN_UP[weapon_id]))
	else:
		spin = maxf(0.0,spin-delta*0.9)
	rig.spin = spin


func _can_use_fists() -> bool:
	return not equipped and not dragging() and (held_item == &"" or held_item in Catalog.Valuables.MELEE) and player.car_pose < 0.03 and not busy() and not customizing


func current_zoom() -> int:
	var sight: StringName = attachments.get(&"sight", &"")
	var steps := Catalog.zoom_steps(sight)
	var saved: Dictionary = _weapons.get(weapon_id, {}).get("zoom", {})
	var selected: int = saved.get(sight, steps.back())
	return selected if selected in steps else steps.back()


func _step_zoom(direction: int) -> void:
	var sight: StringName = attachments.get(&"sight", &"")
	var steps := Catalog.zoom_steps(sight)
	if steps.size() <= 1:
		return
	var zooms: Dictionary = _weapons[weapon_id].get("zoom", {})
	zooms[sight] = steps[clampi(steps.find(current_zoom()) + direction, 0, steps.size() - 1)]
	_weapons[weapon_id].zoom = zooms


func aim_look_scale() -> float:
	return 0.55 if fists.laser_aim and not player.third_person else 1.0 / float(current_zoom()) if wants_aim() and not player.third_person else 1.0


func update_gear(delta: float, planar_speed: float, grounded: bool) -> void:
	_tick_drink(delta)
	_pickup_time = maxf(0.0,_pickup_time-delta)
	_fire_delay = maxf(0.0, _fire_delay - delta)
	_message_time = maxf(0.0, _message_time - delta)
	_turn_barrels(delta)
	var driving: bool = player.car_pose > 0.03
	var available: bool = player.input_enabled and rig.action==&"" and not customizing and (activity_pose().x<0.0 or dragging()) and not player.is_downed() and not player.tumbling()
	rig.one_handed = player.lost_arm or player.lean>0.0 and player._passenger_seat==0
	rig.armless = player.lost_arm
	_focus = site.looked_at(player) if available and site else &""
	if available and site and _focus==&"" and site.get_parent().get("heist"):
		_focus = site.get_parent().heist.nearby_focus(player)
	_cleanable = available and site and not driving and not dragging() and not carrying_cargo() and site.get_parent().gore.reachable(player)!=0
	_gather_options(available and site!=null and not site.get_parent().hideout.controls(player) and not site.get_parent().brawl.mine(),driving)
	if _take_pressed and available and not _finish_off():
		_interact()
	available = available and not busy()
	_update_mount(delta, available and not driving, grounded)
	var aim := wants_aim()
	if aim!=_aiming:
		_play_sound(&"aim")
	var magnification := current_zoom() if aim else 1
	var sniper: bool = aim and attachments.get(&"sight", &"") in Catalog.SNIPER_OPTICS
	if aim != _aiming or magnification != _magnification or sniper != _sniper_aim:
		_aiming = aim
		_magnification = magnification
		_sniper_aim = sniper
		var target := Catalog.aim_fov(magnification) if sniper else Catalog.BASE_FOV
		if not locked():
			_zoom(target, 0.18)
		player.third_person_camera.fov = clampf(Catalog.aim_fov(magnification), 53.0, 68.0) if aim else Catalog.BASE_FOV
	_third_shot_ready = false
	if _salvo>0 and (not equipped or not available or not _has_round_to_fire()):
		_salvo = 0
	if (_fire_pressed or _salvo>0 and _fire_delay<=0.0 or _third_shot_queued or _automatic_fire()) and available and (not driving or player.lean>0.6) and equipped \
		and (not Catalog.weapon(weapon_id).mounted or deploying and deployment_time >= 0.43):
		_third_shot_queued = false
		if player.third_person and _has_round_to_fire() and _fire_delay <= 0.0:
			# Im Auto dreht sich nur der Oberkörper, da gibt es nichts abzuwarten.
			_third_shot_queued = not driving and absf(angle_difference(player.rotation.y, player.facing_heading())) > 0.16
			_third_shot_ready = not _third_shot_queued
		else:
			_fire()
	else:
		_third_shot_queued = false
	_update_throw(delta, available and not driving)
	var boxing: bool = site!=null and site.get_parent().brawl.mine()
	fists.update(delta, self, available and _can_use_fists() and not boxing)
	if fists.laser_aim!=_laser_zoom:
		_laser_zoom = fists.laser_aim
		if not locked():
			_zoom(42.0 if _laser_zoom else Catalog.BASE_FOV,0.16)
		player.third_person_camera.fov = 53.0 if _laser_zoom else Catalog.BASE_FOV
	rig.haste = site.get_parent().stims.hands() if site else 1.0
	player.hud.set_care(service_pose.x if caring() else -1.0,str(Catalog.item(service_item).name) if caring() else "",caring() and player.health>0)
	rig.hand_drag = Vector3.ZERO
	if boxing:
		fists.pose = site.get_parent().brawl.pose()
		if site.get_parent().brawl.grab>=0:
			rig.hand_drag = Vector3(-1.0 if site.get_parent().brawl.grab==0 else 1.0,site.get_parent().brawl.drag.x,site.get_parent().brawl.drag.y)
	_take_pressed = false
	_fire_pressed = false
	_mount_aim_pressed = false
	var first_person_aim: bool = aim and not player.third_person
	rig.hold_out(site.get_parent().execution.held_body(player) if site and not player.third_person else null,player.camera)
	rig.lean = player.tilt
	rig.redden(player.model.bloody_fists if player.model else 0.0)
	rig.update_view(delta, site.get_parent().gangs._show<0.0 and not site.get_parent().intro.showing() and not site.get_parent().undercity.ring.showing() and not player.at_terminal and not player.swimming and (not player.third_person or customizing) and (not driving or player.phone_raised or player.lean>0.12), planar_speed, grounded, player.running,
		first_person_aim,throw_charge,magnification,fists.pose,activity_pose(),activity_tool(),player._posture,
		smoothstep(0.02,0.43,deployment_time))
	var scope_zoom := magnification if first_person_aim and Catalog.OPTICAL_ZOOM.has(attachments.get(&"sight", &"")) else 0
	var full_scope: bool = first_person_aim and sniper
	# Mit zwei Waffen gibt es kein Visier vor dem Auge, das Fadenkreuz bleibt.
	player.hud.set_aim_display(first_person_aim and not weapon_id in Catalog.PAIRS, scope_zoom, full_scope)
	if site != null:
		site.get_parent().set_scope_only(full_scope)
	player.hud.set_throw_charge(site.get_parent().laser.battery if fists.laser_aim and site else throw_charge,"BATTERIE" if fists.laser_aim else "WURFKRAFT")
	_prompt.visible = player.input_enabled and not customizing and not full_scope and rig.action!=&"pickup" and not fists.laser_aim
	if deploying and _message_time <= 0.0:
		_prompt.show_text("MG wird aufgestellt …" if deployment_time < 0.43 else "[%s] MG abbauen" % Bindings.display_name(&"interact"))
	elif _prompt.visible:
		# Beim Schießen aus dem Fenster steht nichts vor dem Ziel, nur Meldungen.
		var offers: Array = _options if player.lean<0.3 else []
		var lines := offers
		if _message_time>0.0 and not _message.is_empty():
			lines = [{"key":"","text":_message,"sign":"note"}]+offers
		_prompt.show_rows(lines,_choice+lines.size()-offers.size())


func _update_mount(delta: float, available: bool, grounded: bool) -> void:
	if not equipped or not available or not grounded or not Catalog.weapon(weapon_id).mounted:
		if deploying and (not equipped or player.car_pose > 0.03 or not grounded or not Catalog.weapon(weapon_id).mounted):
			pack_mount()
		return
	if not deploying and (_fire_pressed or _mount_aim_pressed):
		if player.flying or player.velocity.length() > 2.3:
			return
		deploying = true
		deployment_heading = player.facing_heading()
		deployment_time = 0.0
		_deployed_trigger = _fire_pressed
		site.set_deployment(player, true)
	if deploying:
		var before := deployment_time
		deployment_time = minf(0.55, deployment_time + delta)
		if before < 0.43 and deployment_time >= 0.43 and _deployed_trigger:
			_fire_pressed = true
			_deployed_trigger = false


func pack_mount() -> void:
	if not deploying:
		return
	deploying = false
	deployment_time = 0.0
	_deployed_trigger = false
	site.set_deployment(player, false)


func fire_after_pose() -> void:
	if _third_shot_ready:
		_third_shot_ready = false
		_fire()


func _update_throw(delta: float, available: bool) -> void:
	if throw_charge < 0.0:
		return
	var index := held_slot()
	if not available or (index < 0 and not carrying_cargo()):
		_cancel_throw()
	elif _throw_released:
		var charge := throw_charge
		_cancel_throw()
		var view := player.get_viewport().get_camera_3d()
		var forward: Vector3 = -view.global_basis.z if view != null else -player.global_basis.z
		if site.drop_item(player, held_item, 1, carried_state(), forward, charge):
			_play_sound(&"throw")
			if index < 0:
				_set_carried_item(&"")
			else:
				inventory.remove_from_slot(index, 1)
				if not inventory.slots.has(_held_stack):
					_set_carried_item(&"")
			_refresh()
	elif Input.is_action_pressed("aim_weapon"):
		throw_charge = minf(1.0, throw_charge + delta / THROW_CHARGE_TIME)
	else:
		_cancel_throw()


func _cancel_throw() -> void:
	throw_charge = -1.0
	_throw_released = false


func _cargo_door() -> bool:
	if not String(_focus).begins_with("interior_door_"):
		return false
	var door := get_tree().get_first_node_in_group(_focus)
	return door and (door.has_meta("casino_entrance") or door.has_meta("casino_stockroom"))


## Hinrichten geht mit gezogener Waffe, Nahkampfwaffe oder leeren Händen.
func can_execute() -> bool:
	return (equipped or held_item==&"" or held_item in Catalog.Valuables.MELEE) and not busy() and not deploying


## Der tödliche Moment auf dem eigenen Bildschirm.
func execution_shot(style: int) -> void:
	if style>1 and style!=12 or not equipped:
		return
	if not player.godmode:
		loaded = maxi(0,loaded-1)
	rig.kick()
	_refresh()


## Benutzen-Taste am Gegner oder an der Leiche. false: Sie macht, was sie sonst macht.
func _finish_off() -> bool:
	if _finisher in [&"execute",&"choke",&"strangle"]:
		site.get_parent().execution.request(player,_finisher)
		return true
	if _finisher==&"quest":
		site.get_parent().quests.spoken_to(player)
		site.get_parent().open_contact(_partner)
		return true
	if String(_finisher).begins_with("under:"):
		site.get_parent().undercity.act(player,String(_finisher).trim_prefix("under:"))
		return true
	if String(_finisher).begins_with("site:"):
		site.get_parent().facility.act(player,String(_finisher).trim_prefix("site:"))
		return true
	if String(_finisher).begins_with("canal:"):
		site.get_parent().canals.act(player,String(_finisher).trim_prefix("canal:"))
		return true
	if String(_finisher).begins_with("kuro:"):
		site.get_parent().kuro.act(player,String(_finisher).trim_prefix("kuro:"))
		return true
	if String(_finisher).begins_with("climb:"):
		site.get_parent().climbing.start(player,String(_finisher).trim_prefix("climb:"))
		return true
	if String(_finisher).begins_with("fuel:"):
		site.get_parent().fuel_stations.act(player,String(_finisher).trim_prefix("fuel:"))
		return true
	if String(_finisher).begins_with("staff:"):
		site.get_parent().staff.act(player,String(_finisher).trim_prefix("staff:"))
		return true
	if String(_finisher).begins_with("plot:"):
		site.get_parent().plots.act(player,String(_finisher).trim_prefix("plot:"))
		return true
	if String(_finisher).begins_with("secret:"):
		site.get_parent().secret.act(player,String(_finisher).trim_prefix("secret:"))
		return true
	if String(_finisher).begins_with("vent:"):
		site.get_parent().vents.perform(player,String(_finisher).trim_prefix("vent:"))
		return true
	if _finisher==&"find":
		site.get_parent().quests.take_find(player)
		return true
	if _finisher==&"event":
		site.get_parent().events.act(player)
		return true
	if _finisher==&"give":
		site.get_parent().alleys.give(player)
		return true
	if _finisher==&"carry_captive":
		site.get_parent().knockout.request_carry(player)
		return true
	if _finisher==&"arrest":
		site.get_parent().knockout.request(player)
		return true
	if _finisher==&"intimidate":
		site.get_parent().security.try_intimidate(player)
		return true
	if _finisher==&"clean":
		site.get_parent().gore.request_clean(site.get_parent().gore.reachable(player))
		return true
	if _finisher in [&"stow_body",&"take_body"]:
		var storage: Node3D = site.get_parent().storage
		var box: Node3D = storage.near(player,_finisher==&"stow_body")
		if box and _finisher==&"take_body":
			storage.request_take(box)
		elif box and storage.full(box):
			notice("%s ist voll." % storage.label(box))
		elif box:
			storage.request_stow(box)
		return true
	if _finisher in [&"stow_boot",&"take_boot"]:
		var car: Node3D = site.get_parent().storage.boot(player,_finisher==&"stow_boot")
		if car and _finisher==&"stow_boot" and site.get_parent().storage.boot_full(car):
			notice("Ein Körper braucht 6 freie Felder im Kofferraum.")
		elif car:
			site.get_parent().storage.request_boot(car,_finisher==&"stow_boot")
		return true
	if _finisher==&"hand_over":
		site.get_parent().tipoff.request_hand_over()
		return true
	if _finisher==&"throw_out":
		site.focused_car.request_control(&"throw_out")
		return true
	if _finisher==&"hide":
		site.get_parent().hideout.request(player)
		return true
	if _finisher==&"drop_body":
		site.get_parent().bodies.request_release(false)
		return true
	if _finisher==&"grab_body":
		site.get_parent().bodies.request_grab(site.get_parent().bodies.reachable(player))
		return true
	return false


func _passage_ahead() -> bool:
	return String(_focus).begins_with("interior_door") or site!=null and not site.travel_label(_focus).is_empty()


func _interact() -> void:
	if dragging() and not _passage_ahead():
		return
	if String(_focus).begins_with("heist_"):
		var heist: Node3D = site.get_parent().heist
		if heist:
			heist.request(String(_focus).trim_prefix("heist_"))
		return
	if String(_focus).begins_with("military_fence_"):
		site.get_parent().military_base.request_cut(_focus)
		return
	if String(_focus).begins_with("shady_dealer"):
		var world = site.get_parent()
		var shady = world.market.shady_dealers.get(_focus)
		if is_instance_valid(shady) and shady.can_trade(player):
			world.field_menu.open_shady(self,shady)
			world._show_panel(world.field_menu)
		return
	if _focus == &"":
		return
	if str(_focus).begins_with("furniture_"):
		site.get_parent().furniture.begin(str(_focus).trim_prefix("furniture_"))
		return
	if str(_focus).begins_with("bar_room_"):
		site.get_parent().bar.use_room(_focus,player)
		return
	if str(_focus).begins_with("bar_cast_"):
		if is_instance_valid(site.get_parent().bar.cast):
			site.get_parent().bar.cast.open(_focus,player)
		return
	if _focus in [&"bar_enter",&"bar_exit"]:
		if not carrying_cargo():
			site.get_parent().bar.use(player,_focus==&"bar_enter")
		return
	if String(_focus).begins_with("LootBag"):
		var bag := get_tree().get_first_node_in_group(_focus)
		if bag and bag.storage.accessible(player):
			var world = site.get_parent()
			world.field_menu.open(self,false,false,bag.storage)
			world._show_panel(world.field_menu)
		return
	if _focus in [&"clothing_shop",&"clothing_mirror"]:
		site.get_parent().open_clothing(_focus==&"clothing_mirror")
		return
	if _focus==&"hospital_desk":
		site.get_parent().hospital_panel.refresh()
		site.get_parent()._show_panel(site.get_parent().hospital_panel)
		return
	if _focus==&"buy_dealer_car":
		site.focused_car.request_control(_focus)
		return
	if String(_focus).begins_with("workshop_"):
		site.get_parent().market.use_workshop(_focus)
		return
	if str(_focus).begins_with("collector_"):
		site.get_parent().collectors.take(_focus,self)
		return
	if _focus in [&"gun_shop",&"gun_paint"] or (str(_focus).begins_with("black_market_") or str(_focus).begins_with("dealer_")):
		site.get_parent().open_market(self,_focus)
		return
	if String(_focus).begins_with("security_cut_"):
		site.get_parent().security.begin_timed(_focus)
		return
	if _focus == &"car_trunk":
		if site.focused_car.trunk.accessible(player):
			site.get_parent().open_trunk(self,site.focused_car)
		return
	if _focus == &"car_glovebox" and site.focused_car.glovebox.accessible(player):
		site.get_parent().open_glovebox(self,site.focused_car)
		return
	if carrying_cargo() and not _cargo_door():
		notice("Set down the cargo or store it in the trunk.")
		return
	if str(_focus).begins_with("interior_"):
		if site.get_parent().casino.entry.enter(_focus,player):
			return
		site.interiors.interact(_focus,self)
		return
	if not site.travel_label(_focus).is_empty():
		if site.use_travel_button(_focus, player):
			_play_sound(&"confirm")
			_fire_pressed = false
		return
	var tire_selected := VehicleParts.base_id(held_item) == &"tires"
	var wheel_focused := String(_focus).begins_with("car_wheel_")
	var hood_focused: bool = _focus == &"car_hood" and site.focused_car.hood_open
	if site.is_loot(_focus) and player.car_pose < 0.03:
		site.take(_focus, self)
	elif (wheel_focused and tire_selected) or (hood_focused and VehicleParts.is_part(held_item) and not tire_selected):
		var wheel := int(String(_focus).get_slice("_", 2)) if wheel_focused else -1
		var error := request_vehicle_service(held_item, wheel)
		if not error.is_empty():
			notice(error)
	else:
		site.focused_car.request_control(_focus)


## Alle Möglichkeiten an dieser Stelle sammeln. Ändert sich, was geht, ist wieder die erste gewählt.
const SNEAK_TEXT := {5:"Lautlos würgen",7:"Lautlos erstechen",8:"Von hinten ausschalten",9:"Von hinten niederschlagen",17:"Lautlos in den Nacken brennen",18:"Lautlos durchbohren"}


func _gather_options(available: bool, driving: bool) -> void:
	var use := Bindings.display_name(&"interact")
	var list: Array = []
	var world: Node3D = site.get_parent() if site else null
	var focus := ActionBox.parse(_focus_label())
	for row in focus:
		row["id"] = &"focus" if row.key==use else &""
	if available and not driving and dragging():
		if _passage_ahead():
			list.append_array(focus)
		var box: Node3D = world.storage.near(player,true)
		if box:
			var name_text: String = world.storage.label(box)
			list.append({"id":&"stow_body","key":use,"text":"%s ist voll" % name_text if world.storage.full(box) else ("Festgenommenen verstecken (%s)" if world.bodies.alive(world.bodies.carried_by(multiplayer.get_unique_id())) else "Leiche verstecken (%s)") % name_text,"sign":"box"})
		var boot: Node3D = world.storage.boot(player,true)
		if boot:
			list.append({"id":&"stow_boot","key":use,"text":"Im Kofferraum ist kein Platz (6 Felder)" if world.storage.boot_full(boot) else "In den Kofferraum legen (%s)" % boot.model_title(),"sign":"box"})
		var pay: String = world.tipoff.station_offer(player)
		if pay!="":
			list.append({"id":&"hand_over","key":use,"text":pay,"sign":"hand"})
		list.append({"id":&"drop_body","key":use,"text":"Ablegen","sign":"down"})
		list.append({"id":&"","key":Bindings.display_name(&"fire"),"text":"Darüber werfen" if world.bodies.railing(player)>0.0 else "Werfen","sign":"throw"})
	elif available and not driving:
		var free: bool = not carrying_cargo() and not busy() and not deploying
		var victim: Node3D = world.execution.target(player) if can_execute() else null
		# Wer schon am Boden liegt, ist nie der erste Vorschlag.
		var bound: bool = victim!=null and victim.ko!=0
		var urgent: bool = victim!=null and not bound and (victim.is_injured() or world.execution.cowed(victim))
		var kill := {"id":&"execute","key":use,"text":"Hinrichten","sign":"skull"}
		if free and world.knockout.target(player):
			list.append({"id":&"arrest","key":use,"text":"Festnehmen","sign":"hand"})
		if free and world.knockout.captive(player):
			list.append({"id":&"carry_captive","key":use,"text":"Festgenommenen tragen","sign":"body"})
		if urgent:
			list.append(kill)
		if free and world.execution.stealth_target(player):
			list.append({"id":&"choke","key":use,"text":SNEAK_TEXT.get(world.execution.stealth_style(player),"Lautlos ausschalten"),"sign":"knife"})
			if Play.both_stealth and world.execution.stealth_style(player)!=world.execution.CHOKE:
				list.append({"id":&"strangle","key":use,"text":"Lautlos würgen","sign":"hand"})
		list.append_array(focus)
		if free and _focus==&"enter_car" and not site.focused_car.wrecked and not site.focused_car.needs_pick() and site.focused_car.has_someone_at_wheel():
			var dead: bool = site.focused_car.has_meta("dead_driver")
			for row in focus:
				row["sign"] = "wheel"
			list.append({"id":&"throw_out","key":use,"text":"Leiche herausziehen" if dead else "Nur Fahrer rauswerfen","sign":"body" if dead else "throw"})
		if world.crime.masked(multiplayer.get_unique_id()) and is_instance_valid(world.security.local_intimidation_target):
			list.append({"id":&"intimidate","key":use,"text":"Einschüchtern","sign":"alert"})
		if victim and not urgent and not bound:
			list.append(kill)
		if free:
			var hidden: Node3D = world.storage.near(player,false)
			if hidden:
				list.append({"id":&"take_body","key":use,"text":("Festgenommenen herausholen (%s)" if world.storage.inside(world.storage.key_of(hidden)).any(world.bodies.alive) else "Leiche herausholen (%s)") % world.storage.label(hidden),"sign":"body"})
			var loaded_car: Node3D = world.storage.boot(player,false)
			if loaded_car:
				list.append({"id":&"take_boot","key":use,"text":"Körper aus dem Kofferraum holen","sign":"body"})
			if world.bodies.reachable(player)!="":
				list.append({"id":&"grab_body","key":use,"text":"Festgenommenen tragen" if world.bodies.alive(world.bodies.reachable(player)) else "Leiche tragen","sign":"body"})
		if free and player.input_enabled:
			_partner = world.quests.partner(player)
			if _partner!="":
				list.append({"id":&"quest","key":use,"text":"Mit %s über Aufträge reden" % world.quests.person(_partner).name,"sign":"note"})
		if free and player.input_enabled:
			var chance: Dictionary = world.events.offer(player)
			if not chance.is_empty():
				list.append({"id":&"event","key":use,"text":chance.text,"sign":chance.sign})
			for row in world.undercity.offers(player):
				list.append({"id":StringName("under:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.facility.offers(player):
				list.append({"id":StringName("site:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.canals.offers(player):
				list.append({"id":StringName("canal:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.kuro.offers(player):
				list.append({"id":StringName("kuro:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.climbing.offers(player):
				list.append({"id":StringName("climb:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.fuel_stations.offers(player):
				list.append({"id":StringName("fuel:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.staff.offers(player):
				list.append({"id":StringName("staff:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.plots.offers(player):
				list.append({"id":StringName("plot:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.secret.offers(player):
				list.append({"id":StringName("secret:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			for row in world.vents.offers(player):
				list.append({"id":StringName("vent:"+str(row.id)),"key":use,"text":row.text,"sign":row.sign})
			if world.quests.findable(player)!="":
				list.append({"id":&"find","key":use,"text":"Fund mitnehmen","sign":"box"})
		if free and player.input_enabled and world.hideout.near(player):
			list.append({"id":&"hide","key":use,"text":"%s: Kein Platz zum Verstecken" % world.hideout.label() if world.hideout.occupied() else "Verstecken (%s)" % world.hideout.label(),"sign":"box"})
		if free and player.input_enabled and world.alleys.beggar(player):
			list.append({"id":&"give","key":use,"text":"$%d geben" % world.alleys.GIFT,"sign":"hand"})
		if _cleanable:
			list.append({"id":&"clean","key":use,"text":"Blut wegwischen","sign":"drop"})
		if bound:
			list.insert(mini(1,list.size()),kill)
	else:
		list = focus
	var ids := ""
	for row in list:
		ids += "%s," % row.id
	if ids!=_option_ids:
		_option_ids = ids
		_choice = _next_option(list,-1,1)
	_options = list
	_choice = clampi(_choice,0,maxi(0,list.size()-1))
	if not list.is_empty() and list[_choice].id not in [&"",&"focus"]:
		# Auf der gewählten Zeile wirkt immer die Benutzen-Taste.
		list[_choice].key = use
	_finisher = list[_choice].id if not list.is_empty() and list[_choice].id!=&"focus" else &""


func _next_option(list: Array, from: int, step: int) -> int:
	var at := from+step
	while at>=0 and at<list.size():
		if list[at].id!=&"":
			return at
		at += step
	return maxi(from,0)


## Mausrad: nächste Möglichkeit. false, wenn es nur eine gibt oder gerade gezielt wird.
func step_option(direction: int) -> bool:
	if _options.filter(func(row): return row.id!=&"").size()<2 or wants_aim() or not player.input_enabled:
		return false
	_choice = _next_option(_options,_choice,direction)
	_play_sound(&"aim")
	return true


func _focus_label() -> String:
	if String(_focus).begins_with("heist_"):
		var heist: Node3D = site.get_parent().heist
		if heist:
			return "[%s] %s" % [Bindings.display_name(&"interact"),heist.interaction_prompt(String(_focus))]
	if String(_focus).begins_with("military_fence_"):
		return "[%s] Zaun schneiden · Bolzenschneider" % Bindings.display_name(&"interact")
	if String(_focus).begins_with("shady_dealer"):
		return "[%s] Mit Händler sprechen" % Bindings.display_name(&"interact")
	if String(_focus).begins_with("LootBag"):
		return "[%s] Beutetasche öffnen" % Bindings.display_name(&"interact")
	if rig.action == &"pickup":
		return Catalog.weapon(weapon_id).name
	if drink_index>=0:
		return "%s   ·   %d Schlucke   ·   [%s] Trinken" % [Drinks.MENU[drink_index].name,sips_left,Bindings.display_name(&"fire")] + site.get_parent().casino.lounge.drink_hint(player)
	if site and site.get_parent().casino:
		var bar_prompt: String = site.get_parent().casino.lounge.prompt(player)
		if not bar_prompt.is_empty():
			return bar_prompt
	if str(_focus).begins_with("collector_"):
		return "[%s] %s" % [Bindings.display_name(&"interact"),site.get_parent().collectors.prompt(_focus)]
	if _focus in [&"gun_shop",&"gun_paint"] or (str(_focus).begins_with("black_market_") or str(_focus).begins_with("dealer_")):
		var title := "Waffe lackieren" if _focus==&"gun_paint" else "Mit dem Verkäufer sprechen" if _focus==&"gun_shop" else "Schwarzmarkt-Kofferraum"
		if str(_focus).begins_with("dealer_"):
			var van: Node3D = site.get_parent().market.dealer_van(_focus)
			if not van or not van.at_driver_window(player):
				return ""
			title = "Mit Händler sprechen"
		return "[%s] %s" % [Bindings.display_name(&"interact"),title]
	if str(_focus).begins_with("bar_room_"):
		return "[%s] Tür" % Bindings.display_name(&"interact")
	if str(_focus).begins_with("bar_cast_"):
		return site.get_parent().bar.cast.prompt(_focus) if is_instance_valid(site.get_parent().bar.cast) else ""
	if _focus in [&"bar_enter",&"bar_exit"]:
		return "[%s] %s" % [Bindings.display_name(&"interact"),"Bar betreten" if _focus==&"bar_enter" else "Bar verlassen"]
	if str(_focus).begins_with("furniture_"):
		return "[%s] Paket aufheben" % Bindings.display_name(&"interact")
	if _focus==&"hospital_desk":
		var cost: int = site.get_parent().market.hospital_price(player)
		return "[%s] %s" % [Bindings.display_name(&"interact"),"Behandlung und Medizin · $%d" % cost if cost>0 else "Medizin und Stims kaufen"]
	if _focus==&"clothing_mirror":
		return "[%s] Kleidung färben" % Bindings.display_name(&"interact")
	if _focus==&"clothing_shop":
		return "[%s] Mit dem Schneider sprechen" % Bindings.display_name(&"interact")
	if _focus==&"buy_dealer_car":
		return "[%s] Kaufen · %s" % [Bindings.display_name(&"interact"),site.focused_car.sale_caption()]
	if String(_focus).begins_with("workshop_"):
		return "[%s] %s" % [Bindings.display_name(&"interact"),site.get_parent().market.workshop_prompt(_focus)]
	if String(_focus).begins_with("security_cut_"):
		return "[%s] %s" % [Bindings.display_name(&"interact"),site.get_parent().security.device_prompt(_focus)]
	if _focus == &"car_trunk":
		return "[%s] Kofferraum öffnen" % Bindings.display_name(&"interact")
	if _focus == &"car_glovebox" and site.focused_car.glovebox.accessible(player):
		return "[%s] Handschuhfach öffnen" % Bindings.display_name(&"interact")
	if carrying_cargo() and not _cargo_door():
		return "%s   ·   [%s] Abstellen" % [Catalog.item(held_item).name,Bindings.display_name(&"customize_weapon")]
	if str(_focus).begins_with("interior_"):
		var prop = get_tree().get_first_node_in_group(_focus)
		if prop and prop.has_meta("casino_stockroom") and not prop.opened and not site.get_parent().crime.masked(multiplayer.get_unique_id()):
			return "Getränkelager · Maske erforderlich"
		if prop and prop.has_meta("casino_entrance"):
			var label := "Casino betreten" if prop.to_local(player.global_position).z > 0.0 else "Casino verlassen"
			return "[%s] %s" % [Bindings.display_name(&"interact"),label]
		return "[%s] %s" % [Bindings.display_name(&"interact"),prop.prompt()] if prop else ""
	if _focus == &"":
		return ""
	var description: String = site.travel_label(_focus)
	if site.is_loot(_focus):
		description = "%s nehmen" % site.loot_label(_focus)
	else:
		match _focus:
			&"enter_car":
				if site.focused_car.wrecked:
					return "Fahrzeug ausgebrannt."
				if site.focused_car.is_in_group("player_helicopter"):
					return "[%s] Hubschrauber besteigen" % Bindings.display_name(&"interact") if site.focused_car.driver_id==0 else "Pilotensitz belegt"
				if site.focused_car.needs_pick():
					return "[%s] Autotür knacken" % Bindings.display_name(&"interact") if inventory.count(&"lockpick") else "Dietrich benötigt"
				description = "Fahrer raus und einsteigen" if is_instance_valid(site.focused_car.traffic_driver) else "Leiche raus und einsteigen" if site.focused_car.has_meta("dead_driver") else "Einsteigen" if site.focused_car.driver_id == 0 else "Fahrersitz belegt"
			&"enter_passenger":
				if not site.focused_car.passenger_available():
					return "Kein freier Mitfahrplatz"
				description = "Hinten rechts einsteigen" if site.focused_car.passenger_id!=0 else "Auf dem Beifahrersitz einsteigen"
			&"exit_passenger":
				description = "Rechts aussteigen" if absf(site.focused_car.speed)<1.0 else "Zum Aussteigen anhalten"
			&"exit_car":
				if site.focused_car.is_in_group("player_helicopter"):
					description = "Aussteigen" if site.focused_car.grounded_for_exit() else "Erst landen"
				else:
					description = "Aussteigen" if absf(site.focused_car.speed)<1.0 else "Zum Aussteigen anhalten"
			&"car_ignition":
				if site.focused_car.engine_on:
					description = "Motor abstellen"
				elif site.focused_car.hood_open:
					return "Motorhaube schließen, um den Motor zu starten."
				elif not site.focused_car._can_run():
					return "Motor startet nicht. Zustand unter der Motorhaube prüfen."
				else:
					description = "Zündung kurzschließen" if site.focused_car.needs_hotwire else "Motor starten"
			&"car_lights": description = "Scheinwerfer aus" if site.focused_car.headlights_on else "Scheinwerfer an"
			&"car_radio": description = "Nächster Radiosender"
			&"car_hood":
				if not site.focused_car.hood_open:
					description = "Motorhaube öffnen"
				elif VehicleParts.is_part(held_item):
					description = "Teil am Auto nutzen"
				else:
					description = "Motorhaube schließen"
		if String(_focus).begins_with("car_wheel_") and VehicleParts.base_id(held_item) == &"tires":
			description = "Reifen wechseln"
	if description.is_empty():
		return ""
	return "[%s]   %s" % [Bindings.display_name(&"interact"), description]


func notice(message: String) -> void:
	_message = message
	_message_time = 1.7


func request_vehicle_service(item: StringName, wheel := -1) -> String:
	if carrying_cargo() or inventory.count(item) <= 0 or busy() or customizing or service_item != &"":
		return "Teil ist gerade nicht verfügbar."
	if VehicleParts.base_id(item) == &"tires" and wheel < 0:
		wheel = site.focused_car.nearest_wheel(player.global_position)
	var error: String = site.focused_car.preview_service(item, wheel)
	if not error.is_empty():
		return error
	service_item = item
	service_wheel = wheel
	service_car = site.focused_car
	service_pose = Vector2(0, VehicleParts.motion_style(item))
	player.face_service(site.focused_car.service_target(item, player.global_position, wheel))
	site.get_parent().open_service_dialog(self, item)
	return ""


## Verband: ein Knochen und etwas Gesundheit. Erste-Hilfe-Kasten: alles, sogar ein neuer Arm.
func use_medicine(index := -1) -> bool:
	var ready := belt_item(4)
	if index<0 and Stims.STIMS.has(ready):
		index = inventory.slots.find_custom(func(slot): return slot.item==ready)
	if index<0:
		var wanted := [&"first_aid",&"bandage"] if player.lost_arm or player.broken.size()>1 else [&"bandage",&"first_aid"]
		for item: StringName in wanted:
			for i in inventory.slots.size():
				if index<0 and inventory.slots[i].item==item:
					index = i
		if index<0:
			notice("Du hast nichts zum Heilen dabei.")
			return false
	if index>=inventory.slots.size() or not inventory.slots[index].item in Stims.MEDICINE:
		return false
	if busy() or activity_pose().x>=0.0 or player.health<=0 or carrying_cargo() or player.tumbling() or player.is_downed() or player.lean>0.0:
		return false
	var item: StringName = inventory.slots[index].item
	if item==&"bandage" and player.lost_arm and player.broken.is_empty() and player.health>=100:
		notice("Ein Verband reicht nicht für einen Arm. Du brauchst einen Erste-Hilfe-Kasten.")
		return false
	var stim := Stims.STIMS.has(item)
	if stim:
		var reason: String = site.get_parent().stims.refuse(item,player)
		if reason!="":
			notice(reason)
			return false
	elif player.health>=100 and player.broken.is_empty() and not player.lost_arm:
		notice("Dir fehlt nichts.")
		return false
	if inventory.remove_from_slot(index,1)!=1:
		return false
	service_pose = Vector2(0,-14)
	service_item = item
	_refresh()
	_play_sound(&"cloth")
	var animation := create_tween()
	_care = animation.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	animation.tween_property(self,"service_pose:x",1.0,Stims.seconds_for(item))
	animation.tween_callback(func():
		end_service_pose()
		if player.health>0:
			if stim:
				site.get_parent().stims.inject(item,player)
			else:
				player.treat(item)
		_refresh())
	return true


## Gerade beim Verbinden oder Spritzen.
func caring() -> bool:
	return service_pose.y==-14.0 and service_pose.x>=0.0 and service_item!=&""


## Mausrad bei gehaltener Taste: nächstes Stück im Medizin-Slot.
func cycle_medicine(step: int) -> void:
	var have := Stims.MEDICINE.filter(func(id): return inventory.count(id)>0)
	if have.is_empty():
		return
	_picks[2] = have[posmod(have.find(belt_item(4))+step,have.size())]
	_play_sound(&"aim")
	_refresh()


func light_blunt(index: int) -> bool:
	if busy() or activity_pose().x>=0.0 or player.health<=0 or player.car_pose>0.03 or carrying_cargo():
		return false
	if index<0 or index>=inventory.slots.size() or inventory.slots[index].item!=&"blunt":
		return false
	if inventory.remove_from_slot(index,1)!=1:
		return false
	service_pose = Vector2(0,-17)
	service_item = &"blunt"
	_refresh()
	var animation := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	animation.tween_property(self,"service_pose:x",1.0,4.0)
	animation.tween_callback(end_service_pose)
	return true


func end_service_pose() -> void:
	service_pose = Vector2(-1, 0)
	service_item = &""
	service_wheel = -1


func reserve_vehicle_part(item: StringName) -> bool:
	if inventory.remove(item, 1) != 1:
		return false
	_refresh()
	return true


func finish_vehicle_service(item: StringName, error: String) -> void:
	if error.is_empty():
		notice("Benutzt: " + VehicleParts.item(item).name)
	else:
		_return_part_or_ammo(item, 1)
		notice(error)
	_refresh()


func carrying_cargo() -> bool:
	return Catalog.Valuables.bulky(held_item)


func carried_state() -> Dictionary:
	var token: Dictionary = _held_stack.get("provenance",{})
	return {"loot_token":token} if not token.is_empty() else {}


func pickup_capacity(item: StringName) -> int:
	if carrying_cargo():
		return 0
	if item==&"primary_ammo":
		return 2
	return 1 if Catalog.Valuables.bulky(item) else inventory.capacity_for(item)


## Primärmunition: jedes Stück ist ein volles Magazin für die Waffe im Primär-Slot (mit Magazin-Aufsatz).
func primary_weapon() -> StringName:
	var id: StringName = _assigned[0]
	return id if id!=&"" and inventory.count(id)>0 else &""


func _take_primary_ammo(quantity: int) -> int:
	var gun := primary_weapon()
	if gun==&"":
		notice("Keine Waffe im Primär-Slot")
		return 0
	var ammo: StringName = Catalog.weapon(gun).ammo
	var parts: Dictionary = _weapons.get(gun,{}).get("parts",Catalog.factory_parts(gun))
	var rounds := quantity*Catalog.capacity(gun,parts.get(&"magazine",&""))
	var accepted := inventory.add(ammo,rounds)
	if accepted==0:
		notice("Inventory full")
		return 0
	_play_sound(&"reload")
	notice("%s  +%d" % [Catalog.item(ammo).name,accepted])
	_refresh()
	return quantity


func drop_cargo() -> void:
	if held_item==&"loot_bag":
		var bag: Node3D = site.held_loot_bag(multiplayer.get_unique_id())
		if bag:
			bag.request(&"drop")
		return
	if carrying_cargo() and site.drop_item(player,held_item,1,carried_state()):
		var index := held_slot()
		if index >= 0:
			inventory.remove_from_slot(index,1)
		_set_carried_item(&"")
		_refresh()


func take_loot(item: StringName, quantity: int, weapon_state := {}, pickup_at := Vector3.INF) -> int:
	if item==&"loot_bag" or carrying_cargo() or quantity<=0:
		return 0
	if item==&"primary_ammo":
		return _take_primary_ammo(quantity)
	var token: Dictionary = weapon_state.get("loot_token",{})
	if Catalog.Valuables.bulky(item):
		if busy() or player.car_pose > 0.03:
			return 0
		equipped = false
		rig.set_equipped(false)
		_set_carried_item(item,{"provenance":token} if not token.is_empty() else {})
		_refresh()
		return 1
	var gun := Catalog.WEAPONS.has(item)
	if gun and inventory.count(item) > 0:
		return 0
	var accepted := inventory.add(item, quantity, token)
	if accepted == 0:
		notice("Inventory full")
		return 0
	_play_sound(&"pickup")
	if gun:
		if not weapon_state.is_empty():
			_weapons[item] = weapon_state.duplicate(true)
		elif not _weapons.has(item):
			_weapons[item] = {"loaded": Catalog.weapon(item).capacity, "parts": Catalog.factory_parts(item)}
		equip_weapon(item)
		if not _seen.has(item):
			_seen[item] = true
			_start_action(&"pickup")
	else:
		if String(item).begins_with("vault_note_"):
			notice(Catalog.item(item).description)
		else:
			notice("%s  +%d" % [Catalog.item(item).name, accepted])
		if Catalog.Valuables.ITEMS.has(item) and Catalog.item(item).size==Vector2i.ONE and item not in Catalog.Valuables.MELEE and player.car_pose<0.03:
			_small_pickup = item
			_pickup_time = SMALL_PICKUP_TIME
			_pickup_height = -9.0 if pickup_at.is_finite() and pickup_at.y>player.global_position.y-0.42 else -10.0
			var value: int = site.get_parent().market.loot_value(item) if token.has("difficulty") else 0
			player.hud.show_pickup(item,accepted,value)
		elif item in Catalog.Valuables.MELEE and not _seen.has(item) and _show_off(item):
			pass
		elif not equipped and not busy() and player.car_pose < 0.03:
			for index in range(inventory.slots.size()-1,-1,-1):
				var entry := inventory.slots[index]
				if entry.item==item and entry.get("provenance",{})==token:
					_set_carried_item(item,entry)
					break
	_refresh()
	return accepted


## Zum ersten Mal eine Nahkampfwaffe: in die Hand nehmen und zeigen, wie bei den Schusswaffen.
func _show_off(item: StringName) -> bool:
	if busy() or player.car_pose>0.03 or player.is_downed() or player.tumbling() or in_weapon_free_zone() or dragging() or deploying \
		or site and site.get_parent().brawl.mine() or not _can_swap(item):
		return false
	_seen[item] = true
	equipped = false
	rig.set_equipped(false)
	_set_carried_item(item)
	_refresh()
	_start_action(&"pickup")
	return true


## Aus Kofferraum, Tasche oder Handschuhfach ins Inventar, ohne Aufhebe-Bewegung. Liefert, wie viel passte.
func receive_stack(item: StringName, quantity: int, state: Dictionary) -> int:
	if item==&"loot_bag" or quantity<=0:
		return 0
	if Catalog.Valuables.bulky(item):
		return take_loot(item,quantity,state) if not carrying_cargo() else 0
	if Catalog.WEAPONS.has(item) and inventory.count(item)>0:
		notice("Diese Waffe hast du schon dabei.")
		return 0
	var amount := inventory.add(item,quantity,state.get("loot_token",{}))
	if amount==0:
		notice("Kein Platz im Inventar.")
		return 0
	if Catalog.WEAPONS.has(item):
		var kept := state.duplicate(true)
		kept.erase("loot_token")
		_weapons[item] = kept if kept.has("parts") else {"loaded":Catalog.weapon(item).capacity,"parts":Catalog.factory_parts(item)}
		_seen[item] = true
		var slot: int = Catalog.weapon(item).slot
		if _assigned[slot]==&"":
			_assigned[slot] = item
	_play_sound(&"pickup")
	_refresh()
	return amount


func locked() -> bool:
	return rig.action == &"pickup" or site != null and (site.get_parent().execution.active(player.get_multiplayer_authority()) or site.get_parent().storage.acting(player.get_multiplayer_authority()) or player.tumbling())


func activity_pose() -> Vector2:
	if player.phone_raised:
		return Vector2(1.0,-11.0)
	if player.transit_seat.x>=0:
		return Vector2(1.0,-12.0)
	if drink_index>=0:
		var phase := 1.0-sip_time/float(Drinks.MENU[drink_index].duration) if sip_time>0 else 0.0
		return Vector2(phase,-19.0)
	var controlled := _controlled_activity_pose()
	if controlled.x>=0.0:
		return controlled
	if dragging():
		return Vector2(0.5,-26.0)
	if _pickup_time>0.0:
		return Vector2(1.0-_pickup_time/SMALL_PICKUP_TIME,_pickup_height)
	return controlled


func activity_blocks_movement() -> bool:
	if caring():
		return false
	return _controlled_activity_pose().x>=0.0


func _controlled_activity_pose() -> Vector2:
	if not site:
		return service_pose
	var world := site.get_parent()
	var finishing: Vector2 = world.execution.pose(player.get_multiplayer_authority())
	if finishing.x>=0.0:
		return finishing
	var stowing: Vector2 = world.storage.pose(player.get_multiplayer_authority())
	if stowing.x>=0.0:
		return stowing
	var wiping: float = world.gore.clean_progress(player.get_multiplayer_authority())
	if wiping>=0.0:
		return Vector2(wiping,6.0)
	var mask: Vector2 = world.crime.mask_pose(player.get_multiplayer_authority())
	if mask.x>=0.0:
		return mask
	if world.lock_dialog.visible and world.lock_dialog.pose.x>=0.0:
		return world.lock_dialog.pose
	return service_pose


func activity_tool() -> StringName:
	var pose := activity_pose()
	if pose.x<0.0 or pose.y<=-20.0 or site and site.get_parent().gore.clean_progress(player.get_multiplayer_authority())>=0.0:
		return &""
	match pose.y:
		-19.0: return StringName("lounge_%d_%d" % [drink_index,sips_left])
		-1.0,-2.0: return outfit[&"mask"] if outfit.get(&"mask",&"")!=&"" else &"face_mask"
		-3.0: return &"lockpick"
		-4.0: return &""
		-5.0: return &"wire_cutters"
		-11.0: return &"county_phone"
		-9.0,-10.0: return _small_pickup if pose.x>0.38 else &""
	return service_item


func busy() -> bool:
	return drink_index>=0 or rig.action != &""


func set_equipped(value: bool) -> void:
	if busy() or player.car_pose > 0.03:
		return
	if value:
		equip_weapon(weapon_id)
		return
	equipped = value
	rig.set_equipped(false)
	_refresh()


## In der Underground Bar dürfen keine Waffen gezogen werden.
func in_weapon_free_zone() -> bool:
	var world: Node = site.get_parent() if site else null
	return world!=null and world.get("bar")!=null and world.bar.contains(player.global_position)


func give_full_kit() -> String:
	if busy() or deploying or customizing or carrying_cargo() or player.health<=0 or player.car_pose>0.03 or player.transit_seat.x>=0:
		return "Das Kit kann gerade nicht ausgerüstet werden."
	var trial := Inventory.new()
	trial.width = inventory.width
	trial.height = inventory.height
	trial.slots.assign(inventory.slots.duplicate(true))
	var rifle := &"full_rifle"
	var revolver := &"double_revolver"
	for item: StringName in [rifle,revolver,&"knife"]:
		if trial.count(item)==0 and trial.add(item,1)==0:
			return "Im Inventar fehlt Platz für das komplette Kit."
	inventory.slots.assign(trial.slots)
	for id: StringName in [rifle,revolver]:
		var spec := Catalog.weapon(id)
		if not _weapons.has(id):
			_weapons[id] = {"parts":Catalog.factory_parts(id)}
		_weapons[id].loaded = Catalog.capacity(id,_weapons[id].parts.get(&"magazine",&""))
		_assigned[spec.slot] = id
		_seen[id] = true
	if in_weapon_free_zone():
		_refresh()
		return "Kit in Slots 1, 2 und 4. In der Bar bleiben die Waffen verstaut."
	equip_weapon(rifle)
	return "Kit ausgerüstet · 1 Gewehr · 2 Revolver · 4 Messer"


## Eigene Lackierung einer Waffe: {Teil: Farbe}, leer = ab Werk.
func finish(id: StringName) -> Dictionary:
	return _weapons.get(id,{}).get("paint",{})


func paint_weapon(id: StringName, paint: Dictionary) -> void:
	if not _weapons.has(id):
		return
	if paint.is_empty():
		_weapons[id].erase("paint")
	else:
		_weapons[id]["paint"] = paint.duplicate()
	if weapon_id==id:
		rig.set_weapon(id,finish(id))
		rig.set_parts(attachments)
	_refresh()


## Womit man aus dem Auto schießen kann: am Steuer nur einhändig, auf den anderen Plätzen alles außer Stativwaffen.
func fits_car(id: StringName, driver: bool) -> bool:
	if not _weapons.has(id) or inventory.count(id)==0:
		return false
	var spec := Catalog.weapon(id)
	return (int(spec.slot)==1 or id==&"machine_pistol") if driver else not spec.mounted


func car_weapon(driver: bool) -> StringName:
	if equipped and fits_car(weapon_id,driver):
		return weapon_id
	for id in ([_assigned[1],_assigned[0]] if driver else [_assigned[0],_assigned[1]])+_weapons.keys():
		if fits_car(id,driver):
			return id
	return &""


func draw_in_car(id: StringName) -> void:
	if equipped and weapon_id==id and held_item==&"":
		return
	_draw_weapon(id)


## Tasten, während man sich aus dem Fenster lehnt.
func lean_input(event: InputEvent, driver: bool) -> bool:
	if event.is_action_pressed("fire"):
		if rig.action==&"reload_shell" and loaded>0:
			rig.cancel_shell_reload()
		_fire_pressed = true
	elif event.is_action_pressed("reload"):
		reload()
	elif not driver and not busy() and event.is_action_pressed(Bindings.SLOT_ACTIONS[0]) and fits_car(_assigned[0],false):
		_draw_weapon(_assigned[0])
	elif not driver and not busy() and event.is_action_pressed(Bindings.SLOT_ACTIONS[1]) and fits_car(_assigned[1],false):
		_draw_weapon(_assigned[1])
	elif wants_aim() and (event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out")):
		_step_zoom(1 if event.is_action_pressed("zoom_in") else -1)
	else:
		return false
	return true


func equip_weapon(id: StringName) -> void:
	if carrying_cargo() or busy() or player.car_pose > 0.03 or not _weapons.has(id) or inventory.count(id) == 0:
		return
	if in_weapon_free_zone():
		notice("In der Bar bleiben Waffen stecken.")
		return
	if not _can_swap(id):
		return
	var fresh := not equipped or weapon_id!=id
	_draw_weapon(id)
	if fresh:
		_flourish()


## Einstellung „Waffe beim Ziehen ansehen“. Wer beim Ziehen schon zielt oder schießt, will nichts vorgeführt bekommen.
func _flourish() -> void:
	if preload("res://county_play_settings.gd").show_draw and player.is_multiplayer_authority() and player.input_enabled \
			and not Input.is_action_pressed("fire") and not Input.is_action_pressed("aim_weapon"):
		inspect()


func _draw_weapon(id: StringName) -> void:
	weapon_id = id
	_set_carried_item(&"")
	equipped = true
	var index: int = Catalog.weapon(id).slot
	_assigned[index] = id
	player.hud.active_slot = index
	rig.set_weapon(id,finish(id))
	rig.set_parts(attachments)
	rig.set_equipped(true)
	_play_sound(&"equip")
	_refresh()


func hold_item(item: StringName) -> void:
	if carrying_cargo() or busy() or player.car_pose > 0.03:
		return
	if item == &"":
		_set_carried_item(&"")
		_refresh()
	else:
		for index in inventory.slots.size():
			if inventory.slots[index].item == item:
				hold_slot(index)
				return


func hold_slot(index: int) -> void:
	if index >= 0 and index < inventory.slots.size() and in_weapon_free_zone():
		var slot_item: StringName = inventory.slots[index].item
		if Catalog.THROWN.has(slot_item) or slot_item in Catalog.Valuables.MELEE:
			notice("In der Bar bleiben Waffen stecken.")
			return
	if carrying_cargo() or busy() or player.car_pose > 0.03 or index < 0 or index >= inventory.slots.size():
		return
	var stack := inventory.slots[index]
	if Catalog.WEAPONS.has(stack.item):
		equip_weapon(stack.item)
	elif _can_swap(stack.item):
		equipped = false
		rig.set_equipped(false)
		_set_carried_item(stack.item, stack)
		_refresh()
		if stack.item in Catalog.Valuables.MELEE:
			_flourish()


func held_slot() -> int:
	return inventory.slots.find(_held_stack) if not _held_stack.is_empty() else -1


func _set_carried_item(item: StringName, stack := {}) -> void:
	if item != held_item or not stack.is_empty() and stack != _held_stack:
		_cancel_throw()
	held_item = item
	_held_stack = stack
	if held_item != &"" and _held_stack.is_empty():
		for entry in inventory.slots:
			if entry.item == held_item:
				_held_stack = entry
				break
	rig.set_carried_item(item)
	player.model.set_carried_item(item)


func wear(item: StringName) -> void:
	var slot: StringName = Outfits.item(item).get("slot", &"")
	if slot == &"" or outfit.get(slot,&"") == item or inventory.remove(item, 1) != 1:
		return
	var previous: StringName = outfit.get(slot,&"")
	outfit[slot] = item
	if previous != &"":
		_return_part_or_ammo(previous, 1)
	_outfit_changed()


## Farbe eines Kleidungsstücks ändern; leer = Farbe ab Werk. Gilt für alle eigenen Stücke dieser Art.
func style(item: StringName, code: String, job: Dictionary) -> void:
	const Coat := preload("res://crew_coat.gd")
	if job.is_empty():
		dyes.erase(Coat.key(item))
	else:
		dyes[Coat.key(item)] = job.duplicate()
	dye(item,code)


func dye(item: StringName, code: String) -> void:
	if code.is_empty():
		dyes.erase(item)
	else:
		dyes[item] = code
	_outfit_changed()


## Ganz ohne alles fängt niemand an: alte Beanie, zerrissener Pullover, zerrissene Jeans, barfuß.
func dress_rags(refresh := true) -> void:
	for slot in Outfits.RAGS:
		if outfit[slot]==&"":
			outfit[slot] = Outfits.RAGS[slot]
	if refresh:
		_outfit_changed()


func remove_outfit_item(slot: StringName) -> void:
	var previous: StringName = outfit.get(slot, &"")
	if previous == &"":
		return
	outfit[slot] = &""
	_return_part_or_ammo(previous, 1)
	_outfit_changed()


## Abgenutzte Westen merken sich ihren Rest; eine zerschossene ist weg, die nächste ist wieder frisch.
var _vest_left := {}
var _armor_of: StringName = &""


func vest_destroyed() -> void:
	var vest: StringName = outfit[&"vest"]
	outfit[&"vest"] = &""
	_outfit_changed()
	_vest_left.erase(vest)
	notice("Deine Weste ist zerfetzt.")


func _outfit_changed() -> void:
	player.model.set_outfit(outfit,dyes)
	player.share_dyes()
	rig.set_shirt(outfit, player.jacket_color, int(player.appearance.get("style",0)),dyes,player.model)
	if is_instance_valid(player.vehicle) and player.vehicle.has_method("dress_hands"):
		player.vehicle.dress_hands()
	var vest: StringName = outfit[&"vest"]
	if vest!=_armor_of:
		_vest_left[_armor_of] = player.armor
		_armor_of = vest
		player.armor = int(_vest_left.get(vest,Outfits.armor(vest))) if vest!=&"" else 0
	player.hud.vest_label = "" if Outfits.item(vest).has("air") else Outfits.item(vest).get("name", "")
	player.hud.armor = player.armor
	player.hud.armor_full = Outfits.armor(vest)
	_refresh()


func select_slot(index: int) -> void:
	if busy() or player.car_pose > 0.03 or customizing:
		return
	if carrying_cargo():
		notice("Große Beute ablegen, werfen oder im Kofferraum verstauen.")
		return
	var previous := held_item
	_set_carried_item(&"")
	if index < _assigned.size() and _assigned[index] != &"":
		equip_weapon(_assigned[index])
	else:
		set_equipped(false)
		if index == 2:
			# Mehrmals drücken wechselt durch alle Wurfgeschosse.
			var bombs: Array = Catalog.THROWN.keys().filter(func(item): return inventory.count(item)>0)
			if not bombs.is_empty():
				var ready := belt_item(2)
				hold_item(ready if previous not in bombs and ready!=&"" else bombs[(bombs.find(previous)+1)%bombs.size()])
		elif index == 3:
			# Mehrmals drücken wechselt durch alle Nahkampfwaffen.
			var owned: Array = Catalog.Valuables.MELEE.filter(func(item): return inventory.count(item)>0 or item==previous)
			if not owned.is_empty():
				# Zuerst die griffbereite, dann der Reihe nach.
				var ready := belt_item(3)
				hold_item(ready if previous not in owned and ready!=&"" else owned[(owned.find(previous)+1)%owned.size()])
	player.hud.active_slot = index
	player.hud.queue_redraw()


func _has_round_to_fire() -> bool:
	return player.godmode or loaded>0


func _fire() -> void:
	if not equipped or _fire_delay > 0 or Catalog.SPIN_UP.has(weapon_id) and spin<1.0:
		return
	if player.swimming:
		_fire_delay = 0.6
		notice("Beim Schwimmen bleiben die Waffen weg.")
		return
	if not site.get_parent().crime.can_fire(player.get_multiplayer_authority(),player.global_position):
		_fire_delay = 0.32
		notice("Maske aufsetzen oder Schießstand benutzen.")
		return
	var spec := Catalog.weapon(weapon_id)
	if spec.mounted and (not deploying or deployment_time < 0.43):
		return
	_fire_delay = spec.interval
	if Catalog.BURSTS.has(weapon_id):
		_salvo = _salvo-1 if _salvo>0 else int(Catalog.BURSTS[weapon_id])-1
		if _salvo==0:
			_fire_delay = 0.30
	if not _has_round_to_fire():
		_play_sound(&"latch")
		notice("Magazine empty")
		return
	if weapon_id==&"arc_thrower":
		# Eine Ladung reicht für viele Stöße
		_beats += 1
		if _beats>=Storm.BEATS:
			_beats = 0
			if not player.godmode:
				loaded -= 1
	elif not player.godmode:
		loaded -= 1
	var accuracy: float = spec.spread * Catalog.sight_accuracy(attachments.sight)
	if _aiming:
		accuracy *= 0.70
	if attachments.barrel == &"choke":
		accuracy *= 0.67
	if player.running:
		accuracy *= 1.8
	if (player.broken.has(&"left_arm") or player.broken.has(&"right_arm")) and not site.get_parent().stims.on(&"stim_pain"):
		accuracy *= 1.7
	accuracy *= site.get_parent().stims.spread()
	if player.lost_arm:
		accuracy *= 1.4 if int(spec.slot)==1 else 2.2
	if player.third_person:
		player.hold_shooting_heading()
	site.fire(player, accuracy, weapon_id, attachments.barrel == &"suppressor")
	rig.kick()
	var kick := 0.0015 if weapon_id==&"arc_thrower" else 0.012 if attachments.barrel == &"brake" else (0.047 if spec.pellets > 1 else 0.030)
	kick *= site.get_parent().stims.spread()
	player.camera.rotation.x = minf(player.camera.rotation.x + kick, player.MAX_PITCH)
	if player.lean>0.0:
		player._seat_pitch = minf(player._seat_pitch+kick,player.MAX_PITCH)
	player._sync_cameras()
	_refresh()


func magazine_capacity() -> int:
	return Catalog.capacity(weapon_id, attachments.get(&"magazine", &""))


func ammo_for_slot(slot: int) -> StringName:
	var id := _assigned[slot]
	if id != &"":
		return Catalog.weapon(id).ammo
	return &"ammo_556" if slot == 0 else &"rounds"


func reload() -> void:
	if not equipped or busy() or player.car_pose > 0.03 and player.lean<0.3:
		return
	if loaded >= magazine_capacity():
		notice("Magazine is full")
	elif inventory.count(Catalog.weapon(weapon_id).ammo) == 0:
		notice("No spare ammunition")
	else:
		# Nur Röhrenmagazine werden Patrone für Patrone geladen; mit Trommel oder anderem Magazin wird gewechselt.
		if Catalog.weapon(weapon_id).style in [&"pump",&"tube"] and attachments.get(&"magazine",&"")==&"":
			rig.play_action(&"reload_shell")
		else:
			rig.fresh = mini(magazine_capacity()-loaded,inventory.count(Catalog.weapon(weapon_id).ammo))
			_start_action(&"reload")


var _care: Tween

## Jede Taste bricht ab, was nur Animation ist: Blut wischen, Waffe ansehen, Verband anlegen.
## true: Die Taste ist damit verbraucht (sonst finge das Wischen gleich wieder an).
func interrupt(event: InputEvent) -> bool:
	var pressed: bool = (event is InputEventKey and not event.echo or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed()
	if not pressed or not site:
		return false
	if rig.action==&"inspect":
		# Beim Ansehen darf man sich frei bewegen, umschauen und die Lampe schalten.
		if _while_moving(event):
			return false
		rig.cancel_action()
		return event.is_action("inspect_weapon")
	if site.get_parent().gore.clean_progress(player.get_multiplayer_authority())>=0.0:
		site.get_parent().gore.request_stop()
		return event.is_action("interact")
	if _care and _care.is_running() and service_pose.y in [-14.0,-17.0]:
		# Beim Heilen bewegt man sich frei. Nur Schießen, Waffe wechseln und Ähnliches bricht ab.
		if _while_moving(event) or event.is_action("voice_talk"):
			return false
		_care.kill()
		if service_pose.y==-14.0 and service_item!=&"":
			inventory.add(service_item,1)
		end_service_pose()
		_refresh()
		return event.is_action("use_medicine")
	return false


static func _while_moving(event: InputEvent) -> bool:
	for free: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"crouch",&"fly_down",&"fly_boost",&"lean_left",&"lean_right",&"lean_far",&"toggle_camera",&"cycle_camera_view",&"toggle_flashlight",&"zoom_in",&"zoom_out",&"property_info"]:
		if event.is_action(free):
			return true
	return false


func inspect() -> void:
	if (equipped or held_item in Catalog.Valuables.MELEE) and not busy() and player.car_pose < 0.03:
		_start_action(&"inspect")


func _start_action(action: StringName) -> void:
	if action==&"reload" and weapon_id in Catalog.PAIRS:
		_play_sound(&"reload")
	if action == &"pickup":
		_camera_was_third = player.third_person
		player._set_third_person(false)
		player.hud.hide()
		_zoom(60.0, 0.36)
	rig.play_action(action)


func _finish_action(action: StringName) -> void:
	if action==&"reload_shell" and equipped:
		var ammo: StringName = Catalog.weapon(weapon_id).ammo
		if loaded<magazine_capacity():
			loaded += inventory.remove(ammo,1)
			_refresh()
		if loaded<magazine_capacity() and inventory.count(ammo)>0 and player.health>0 and (player.car_pose<0.03 or player.lean>0.3) and player.input_enabled:
			rig.play_action(&"reload_shell")
		return
	if action == &"reload":
		loaded += inventory.remove(Catalog.weapon(weapon_id).ammo, magazine_capacity() - loaded)
		_refresh()
	if action == &"pickup":
		player.hud.show()
		_zoom(Catalog.BASE_FOV, 0.28)
		player._set_third_person(_camera_was_third)


func _zoom(target: float, time: float) -> void:
	if _fov:
		_fov.kill()
	_fov = create_tween().set_trans(Tween.TRANS_SINE)
	_fov.tween_property(player.camera, "fov", target, time)


func _animation_sound(action: StringName) -> void:
	if action==&"pair_latch":
		_play_sound(&"latch")
	elif Sounds.CLIPS.has(action) and action not in [&"reload",&"pickup"]:
		_play_sound(action)
	elif action!=&"reload":
		_play_sound(&"cloth" if action==&"inspect" else &"pickup")


func _play_sound(id: StringName) -> void:
	_audio.stream = Sounds.track(id)
	_audio.play()


func open_customization() -> bool:
	if not equipped or busy() or player.car_pose > 0.03:
		notice("Hold a weapon to customize it")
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


func change_part(slot: StringName, next: StringName = &"") -> String:
	if not customizing or not attachments.has(slot):
		return ""
	var previous: StringName = attachments[slot]
	if next == previous:
		return ""
	if next != &"":
		if next not in Catalog.choices(weapon_id, slot) or inventory.remove(next, 1) != 1:
			return "Teil fehlt: am Schießstand, bei County Guns oder als Beute holen."
	attachments[slot] = next
	var dropped := false
	if previous != &"":
		dropped = _return_part_or_ammo(previous, 1)
	var overflow := maxi(0, loaded - magazine_capacity())
	if overflow > 0:
		loaded -= overflow
		dropped = _return_part_or_ammo(Catalog.weapon(weapon_id).ammo, overflow) or dropped
	rig.set_parts(attachments)
	_refresh()
	return "Extra items placed at your feet." if dropped else ""


func _return_part_or_ammo(item: StringName, quantity: int) -> bool:
	var remaining := quantity - inventory.add(item, quantity)
	if remaining > 0:
		site.drop_item(player, item, remaining)
	return remaining > 0


func discard(index: int) -> void:
	if busy() or player.car_pose > 0.03 or index < 0 or index >= inventory.slots.size():
		return
	var entry := inventory.slots[index]
	if not site.drop_item(player, entry.item, entry.quantity, transfer_state(entry)):
		return
	remove_for_transfer(index)


func transfer_state(entry: Dictionary) -> Dictionary:
	var state: Dictionary = _weapons.get(entry.item,{}).duplicate(true)
	if entry.has("provenance"):
		state["loot_token"] = entry.provenance
	return state


func drop_death_items() -> void:
	drink_index = -1
	sip_time = 0.0
	var contents := inventory.slots.duplicate(true)
	for entry in contents:
		var remaining: int = entry.quantity
		while remaining>0:
			var stack := mini(512,remaining)
			site.drop_item(player,entry.item,stack,transfer_state(entry))
			remaining -= stack
	if held_item!=&"" and held_slot()<0:
		site.drop_item(player,held_item,1,carried_state())
	_set_carried_item(&"")
	for index in range(inventory.slots.size()-1,-1,-1):
		remove_for_transfer(index)
	_picks = [&"",&"",&""]


## Erst beim Aufwachen: Bis dahin trägt die Leiche alles, was man anhatte.
func drop_worn() -> void:
	for slot in outfit:
		var worn: StringName = outfit[slot]
		if worn!=&"":
			if not Outfits.item(worn).has("rags"):
				site.drop_item(player,worn,1)
			outfit[slot] = &""
	# Aufgewacht wird nur in Boxershorts.
	_outfit_changed()


func remove_for_transfer(index: int) -> void:
	var entry := inventory.slots[index]
	if Catalog.WEAPONS.has(entry.item):
		if weapon_id == entry.item:
			equipped = false
			rig.set_equipped(false)
			weapon_id = &""
		for slot in _assigned.size():
			if _assigned[slot] == entry.item:
				_assigned[slot] = &""
		_weapons.erase(entry.item)
	inventory.slots.remove_at(index)
	_refresh()


## Was in Platz 1 bis 4 (index 0 bis 3) steckt, sonst &"".
## Was in die Plätze 3 bis 5 passt: Wurfobjekte, Nahkampf, Medizin.
static func _belt_kinds(index: int) -> Array:
	return Catalog.THROWN.keys() if index==2 else Catalog.Valuables.MELEE if index==3 else Stims.MEDICINE


func belt_item(index: int) -> StringName:
	if index<2:
		return _assigned[index]
	var kinds := _belt_kinds(index)
	if held_item in kinds and not carrying_cargo():
		_picks[index-2] = held_item
	var pick := _picks[index-2]
	if pick==&"-":
		return &""
	if pick!=&"" and inventory.count(pick)>0:
		return pick
	for item: StringName in kinds:
		if inventory.count(item)>0:
			return item
	return &""


## Neue Waffe gleich in ihren leeren Platz, auch wenn der Rucksack voll ist?
func _belt_free(item: StringName) -> bool:
	if Catalog.WEAPONS.has(item):
		return _assigned[Catalog.weapon(item).slot]==&"" and inventory.count(item)==0
	for index in 3:
		var kinds := _belt_kinds(index+2)
		if item in kinds:
			return _picks[index]!=&"-" and not kinds.any(func(other): return inventory.count(other)>0)
	return false


## Ausgerüstete Waffen liegen nicht im Raster, sondern in den Plätzen 1 bis 4 neben der Figur.
func _arrange_belt() -> void:
	if not inventory.belt_free.is_valid():
		inventory.belt_free = _belt_free
	var worn: Array[StringName] = []
	for index in 5:
		worn.append(belt_item(index))
	# Je Platz ein Stück. Erst herausnehmen, dann das alte zurücklegen.
	var done := {}
	for slot in inventory.slots:
		if Inventory.belted(slot) and slot.item in worn and not done.has(slot.item):
			done[slot.item] = slot
	for slot in inventory.slots:
		if slot.item in worn and not done.has(slot.item):
			done[slot.item] = slot
	for item: StringName in done:
		done[item]["belt"] = worn.find(item)
	for slot in inventory.slots:
		if Inventory.belted(slot) and not (done.has(slot.item) and is_same(done[slot.item],slot)):
			inventory.unbelt(slot)


## Kommt dieses Stück in seinen Platz, muss das bisherige in den Rucksack passen.
func _can_swap(item: StringName) -> bool:
	var place: int = int(Catalog.weapon(item).slot) if Catalog.WEAPONS.has(item) else 2 if Catalog.THROWN.has(item) else 3 if item in Catalog.Valuables.MELEE else 4 if item in Stims.MEDICINE else -1
	var old := belt_item(place) if place>=0 else &""
	if old==&"" or old==item:
		return true
	var trial := Inventory.new()
	trial.width = inventory.width
	trial.height = inventory.height
	trial.allow_bulky = true
	var skipped := false
	for slot in inventory.slots:
		if slot.item==item and not skipped:
			skipped = true
		else:
			trial.slots.append(slot)
	if trial._find_place(trial._occupied(),Catalog.item(old).get("size",Vector2i.ONE)).size!=Vector2i.ZERO:
		return true
	notice("Im Rucksack ist kein Platz für %s." % Catalog.item(old).name)
	return false


## Aus Platz 1 bis 4 in den Rucksack.
func unequip_slot(index: int) -> void:
	var item := belt_item(index)
	if item==&"" or busy():
		return
	var spec: Vector2i = Catalog.item(item).get("size",Vector2i.ONE)
	if inventory._find_place(inventory._occupied(),spec).size==Vector2i.ZERO:
		notice("Im Rucksack ist kein Platz.")
		return
	if held_item==item:
		_set_carried_item(&"")
	if index<2:
		if weapon_id==item and equipped:
			set_equipped(false)
		_assigned[index] = &""
	else:
		_picks[index-2] = &"-"
	_refresh()


## Alte Farbvarianten werden zum Grundstück in genau dieser Farbe.
func _trade_in() -> void:
	const Coat := preload("res://crew_coat.gd")
	var changed := false
	for slot in inventory.slots:
		var kept := Outfits.kept(slot.item)
		if kept!=slot.item:
			if not dyes.has(kept) and not dyes.has(Coat.key(kept)):
				dyes[kept] = str(dyes.get(slot.item,Outfits.item(slot.item).color)).trim_prefix("#")
			slot.item = kept
	for place: StringName in outfit:
		var kept := Outfits.kept(outfit[place])
		if kept!=outfit[place]:
			if not dyes.has(kept):
				dyes[kept] = str(dyes.get(outfit[place],Outfits.item(outfit[place]).color)).trim_prefix("#")
			outfit[place] = kept
			changed = true
	if changed:
		_outfit_changed.call_deferred()


func _refresh() -> void:
	_trade_in()
	if player.is_multiplayer_authority():
		const Book := preload("res://encyclopedia.gd")
		for entry in inventory.slots:
			# Sammlerstücke vom Mitspieler zählen nicht: Die muss jeder selbst finden (collectors.gd).
			if not Book.found(entry.item) and not Catalog.is_collector(entry.item):
				Book.find(entry.item)
		for worn: StringName in outfit.values()+[held_item]:
			if worn!=&"" and not Book.found(worn) and not Catalog.is_collector(worn) and not Catalog.item(worn).is_empty():
				Book.find(worn)
		var pictures: Node = preload("res://item_pictures.gd").instance(get_tree())
		for id: StringName in _weapons:
			pictures.repaint(id,finish(id))
	if not carrying_cargo() and held_item != &"" and held_slot() < 0:
		_set_carried_item(&"")
	_arrange_belt()
	for index in _assigned.size():
		var id := _assigned[index]
		if id == &"":
			player.set_weapon_slot(index, "", 0, 0)
			continue
		var spec := Catalog.weapon(id)
		var caliber: String = Catalog.AMMO[spec.ammo][0]
		player.set_weapon_slot(index, spec.name, _weapons[id].loaded, inventory.count(spec.ammo), caliber)
	var bomb := belt_item(2)
	if bomb==&"":
		bomb = &"grenade"
	var grenades := inventory.count(bomb)
	var blade := belt_item(3)
	var cure := belt_item(4)
	player.hud.item_names[5] = "Leer" if cure==&"" else "%d× %s" % [inventory.count(cure),str(Stims.STIMS[cure][3]) if Stims.STIMS.has(cure) else "Verband" if cure==&"bandage" else "Erste Hilfe"]
	player.hud.item_names[3] = "Leer" if blade==&"" else str(Catalog.item(blade).name)
	player.set_throwables(Catalog.THROWN[bomb][0], grenades)
	changed.emit()
