extends Control

const Office := preload("res://stash_interior.gd")
const RESOLUTION := Vector2i(1024,576)

var world: Node3D
var key := ""
var heading := Label.new()
var summary := Label.new()
var hire := Button.new()
var orders := {}
var rows := []
var supplies := Button.new()
var raid := Button.new()
var delivery := Button.new()
var courier := Button.new()
var risk := Label.new()
var cancel := Button.new()
var mission := Label.new()
var screen := SubViewport.new()
var display := MeshInstance3D.new()
var view := Camera3D.new()
var _refresh := 0.0
var _roster := []
var _player: CharacterBody3D
var _return_at: Vector3
var _third := false
var _start_view: Transform3D
var _start_fov := 70.0
var _elapsed := 0.0


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.size = RESOLUTION
	screen.disable_3d = true
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	screen.handle_input_locally = true
	add_child(screen)
	var quad := QuadMesh.new()
	quad.size = Office.SCREEN_SIZE
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = screen.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	quad.material = material
	display.mesh = quad
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.hide()
	add_child(display)
	add_child(view)
	var panel := PanelContainer.new()
	screen.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0c1a23")
	style.set_content_margin_all(24)
	style.border_width_top = 5
	style.border_color = Color("#64e3c3")
	panel.add_theme_stylebox_override("panel",style)
	var body := VBoxContainer.new()
	panel.add_child(body)
	body.add_theme_constant_override("separation",12)
	var header := HBoxContainer.new()
	body.add_child(header)
	header.add_child(heading)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	heading.add_theme_font_size_override("font_size",25)
	heading.add_theme_color_override("font_color",style.border_color)
	var close := Button.new()
	_button(header,close,"  Abmelden   [Esc]  ",func():world._show_panel(null))
	body.add_child(summary)
	summary.add_theme_font_size_override("font_size",19)
	body.add_child(HSeparator.new())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",24)
	body.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 560
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	for side in [left,right]:
		side.add_theme_constant_override("separation",10)
		var title := Label.new()
		title.text = "ANLAGEN  /  PERSONAL" if side==left else "VORRÄTE  /  LIEFERUNG"
		title.add_theme_color_override("font_color",style.border_color)
		side.add_child(title)
	var purchases := HBoxContainer.new()
	left.add_child(purchases)
	for kind in ["grow","lab"]:
		var button := Button.new()
		orders[kind] = button
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(purchases,button,"",_request.bind("install",kind))
	_button(left,hire,"",_request.bind("hire"))
	var guide := Label.new()
	guide.text = "Je 10 Einheiten/min   ·   Max. 3 pro Anlage"
	guide.add_theme_color_override("font_color",Color("#a1bbca"))
	left.add_child(guide)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 193
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var roster := VBoxContainer.new()
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(roster)
	for i in world.business.WORKERS.size():
		var row := HBoxContainer.new()
		roster.add_child(row)
		rows.append(row)
		var worker := Label.new()
		worker.text = world.business.WORKERS[i]
		worker.custom_minimum_size.x = 70
		row.add_child(worker)
		for slot in range(-1,3):
			var target := Button.new()
			target.toggle_mode = true
			target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_button(row,target,"Frei",_request.bind("assign","%d,%d" % [i,slot]))
	_button(right,supplies,"",_request.bind("buy"))
	_button(right,raid,"Vorräte stehlen  ·  %d Min." % world.business.RESUPPLY_MINUTES,_request.bind("steal"))
	_button(right,delivery,"",_request.bind("deliver"))
	_button(right,courier,"",_request.bind("courier"))
	right.add_child(risk)
	risk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	risk.add_theme_color_override("font_color",Color("#ffcf88"))
	right.add_child(mission)
	mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission.add_theme_color_override("font_color",Color("#a1bbca"))
	_button(right,cancel,"Auftrag abbrechen",_request.bind("cancel"))


func _button(parent: Control, button: Button, title: String, action: Callable) -> void:
	parent.add_child(button)
	button.text = title
	button.custom_minimum_size.y = 40
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed","disabled","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(5)
		style.bg_color = Color("#1c3544")
		if state=="disabled":
			style.bg_color = Color("#142630")
		elif state=="hover":
			style.bg_color = Color("#346078")
		elif state!="normal":
			style.bg_color = Color("#137a69")
		button.add_theme_stylebox_override(state,style)
	button.pressed.connect(action)


func _request(action: String, argument := "") -> void:
	world.business.request(key,action,argument)
	_roster.clear()
	refresh()


func open(address: String) -> void:
	var peer := multiplayer.get_unique_id()
	if visible or not world.business.at_desk(peer,address):
		return
	key = address
	_roster.clear()
	var site: Node3D = world.city.estate_listings[key]
	var desk := Office.desk(site.footprint)
	_player = world.players.get_node(str(peer))
	_return_at = _player.global_position
	_third = _player.third_person
	var camera := get_viewport().get_camera_3d()
	_start_view = camera.global_transform
	_start_fov = camera.fov
	_elapsed = 0.0
	world._show_panel(self)
	_player.at_terminal = true
	_player._set_third_person(false)
	_player.teleport_on_foot(site.to_global(desk+Office.SEAT))
	display.global_transform = Transform3D(site.global_basis.orthonormalized(),site.to_global(desk+Office.DISPLAY))
	_player.face_service(display.global_position)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	display.show()
	view.make_current()
	_position_camera()
	refresh()


func leave() -> void:
	display.hide()
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.clear_current(false)
	if is_instance_valid(_player):
		_player.at_terminal = false
		if _player.health>0 and _player.global_position.distance_to(display.global_position)<2.5:
			_player.teleport_on_foot(_return_at)
			_player.face_service(display.global_position)
		_player.leaving_stool = Input.is_action_pressed("jump")
		_player._set_third_person(_third)
	_player = null
	key = ""


func _position_camera() -> void:
	var size := get_viewport_rect().size
	var distance := 0.98
	var height := maxf(Office.SCREEN_SIZE.y,Office.SCREEN_SIZE.x*size.y/size.x)/0.79
	var target := display.global_transform.translated_local(Vector3.BACK*distance)
	var blend := smoothstep(0.0,0.42,_elapsed)
	view.global_transform = _start_view.interpolate_with(target,blend)
	view.fov = lerpf(_start_fov,rad_to_deg(2*atan(height/(2*distance))),blend)


func forward_mouse(event: InputEventMouse) -> void:
	if _elapsed<0.42:
		return
	var corner := Vector3(-Office.SCREEN_SIZE.x,Office.SCREEN_SIZE.y,0)*0.5
	var start := view.unproject_position(display.to_global(corner))
	var end := view.unproject_position(display.to_global(-corner))
	var scale := Vector2(RESOLUTION)/(end-start)
	var mapped := event.duplicate() as InputEventMouse
	mapped.position = (event.position-start)*scale
	mapped.global_position = mapped.position
	if mapped is InputEventMouseMotion:
		mapped.relative *= scale
	screen.push_input(mapped,true)


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	_position_camera()
	_refresh -= delta
	if _refresh<=0:
		refresh()


func refresh() -> void:
	_refresh = 0.25
	var peer := multiplayer.get_unique_id()
	if not world.business.at_desk(peer,key):
		world._show_panel(null)
		return
	var owner: Dictionary = world.property_owners[key]
	var site: Node3D = world.city.estate_listings[key]
	var tier: int = site.get_meta("stash_tier")
	var limit: int = tier*world.business.STAFF_PER_SLOT
	var equipment: Array = owner.get("equipment",[])
	var workers: Array = owner.workers
	var stats: Dictionary = world.business.status(owner)
	var balance: int = world.market.account(peer).money
	var busy: bool = world.business.jobs.has(peer)
	heading.text = "COUNTY   /   "+owner.get("title",site.profile.title)
	var rate: int = 0 if stats.stock>=100 or stats.supplies==0 else stats.active*10
	summary.text = "Guthaben  $%d    ·    Anlagen  %d/%d    ·    Personal aktiv  %d\nWare  %d %%    ·    Vorräte  %d %%    ·    %d Einheiten/min" % [balance,equipment.size(),tier,stats.active,stats.stock,stats.supplies,rate]
	for kind in orders:
		var spec: Array = world.business.Equipment[kind]
		orders[kind].text = "%s kaufen · $%d" % [spec[0],spec[1]]
		orders[kind].disabled = busy or equipment.size()>=tier or balance<spec[1]
	hire.text = "Personal einstellen · $%d     (%d/%d)" % [world.business.HIRE_COST,workers.size(),limit]
	hire.disabled = busy or workers.size()>=limit or balance<world.business.HIRE_COST
	var job: Dictionary = world.business.jobs.get(peer,{})
	var cost: int = (world.business.CAPACITY-stats.supplies)*world.business.SUPPLY_COST
	supplies.text = "Vorräte auffüllen  ·  $%d" % cost
	raid.disabled = busy or equipment.is_empty() or cost==0
	supplies.disabled = raid.disabled or balance<cost
	delivery.text = "Liefern  ·  $%d  ·  %d Min." % [stats.value,world.business.DELIVERY_MINUTES]
	delivery.disabled = busy or stats.stock<world.business.CAPACITY or owner.has("courier")
	courier.disabled = delivery.disabled
	courier.text = world.business.courier_label(owner)
	risk.text = world.business.courier_info(owner)
	cancel.visible = job.get("key","")==key
	if busy:
		mission.text = world.business.objective(peer,_player)+"\n\nAbmelden, um den Auftrag fortzusetzen."
	elif owner.has("courier"):
		mission.text = "Abrechnung nach Ankunft. Die Produktion kann weiterlaufen."
	elif equipment.is_empty():
		mission.text = "Kaufe eine Anlage und weise ihr Personal zu."
	elif stats.stock>=world.business.CAPACITY:
		mission.text = "Lager voll. Selbst liefern oder Kurier buchen."
	else:
		mission.text = "Kaufe Vorräte oder erbeute eine Kiste. Lieferungen sind ab 100 % Lagerbestand verfügbar."
	if _roster==[workers,equipment,busy]:
		return
	_roster = [workers.duplicate(),equipment.duplicate(),busy]
	for i in rows.size():
		var row: HBoxContainer = rows[i]
		row.visible = i<workers.size()
		if not row.visible:
			continue
		for slot in range(-1,3):
			var button := row.get_child(slot+2) as Button
			button.visible = slot<equipment.size()
			if not button.visible:
				continue
			var assigned: bool = workers[i]==slot
			button.set_pressed_no_signal(assigned)
			button.disabled = busy or (slot>=0 and not assigned and workers.count(slot)>=world.business.STAFF_PER_SLOT)
			if slot>=0:
				button.text = "%d · %s %d/3" % [slot+1,"Anbau" if equipment[slot]=="grow" else "Labor",workers.count(slot)]
