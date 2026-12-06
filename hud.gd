extends Control

const Bindings := preload("res://keybindings.gd")

const PANEL := Color("#12191eef")
const TEXT := Color("#f3f2e9")
const MUTED := Color("#acb9bb")
const ACCENT := Color("#ffc46b")
const HIT := Color("#ff655b")
const SLOT_NAMES := ["Primär", "Sekundär", "Wurfobjekt", "Nahkampf", "Fäuste"]
const HIT_DURATION := 1.1
const INCOMING_DURATION := 1.15

var health := 100
var active_slot := 0
var item_names := PackedStringArray(["Leer", "Leer", "Leer", "Leer", "Bereit"])
var magazine := PackedInt32Array([0, 0])
var reserve := PackedInt32Array([0, 0])
var calibers := PackedStringArray(["", ""])
var throwables := 0
var hit_time := 0.0
var damage_amount := 0
var armor_blocked := 0
var vest_label := ""
var hit_origin := Vector3.ZERO
var incoming_time := 0.0
var incoming_origin := Vector3.ZERO
var player: Node3D
var reticle_visible := false
var _optical_crosshair := false
var _scope_zoom := 0
var _throw_charge := -1.0
var _scope_only := false
var _marker_time := 0.0
var _marker_kind: StringName
var county_time := ""
var property_label := ""
var property_difficulty := ""
var county_visible := true
var _masked := false
var _wanted := 0
var _mask_meter := -1.0
var _report_meter := -1.0
var _mask_available := false


func crime_display(masked: bool, stars: int, progress: float, report: float) -> void:
	if _masked == masked and _wanted == stars and _mask_meter == progress and _report_meter == report:
		return
	_masked = masked
	_wanted = stars
	_mask_meter = progress
	_report_meter = report
	queue_redraw()


func update_county(time: String, property_name: String, difficulty: String, show_county := true, mask_available := false) -> void:
	if time == county_time and property_name == property_label and difficulty == property_difficulty and county_visible == show_county and _mask_available == mask_available:
		return
	county_time = time
	property_label = property_name
	property_difficulty = difficulty
	county_visible = show_county
	_mask_available = mask_available
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_hit(amount: int, origin: Vector3, blocked := 0) -> void:
	damage_amount = amount
	armor_blocked = blocked
	hit_origin = origin
	hit_time = HIT_DURATION
	queue_redraw()


func show_incoming_fire(origin: Vector3) -> void:
	incoming_origin = origin
	incoming_time = INCOMING_DURATION
	queue_redraw()


func set_aim_display(optical_crosshair: bool, magnification: int, scope_only := false) -> void:
	if optical_crosshair == _optical_crosshair and magnification == _scope_zoom and scope_only == _scope_only:
		return
	_optical_crosshair = optical_crosshair
	_scope_zoom = magnification
	_scope_only = scope_only
	queue_redraw()


func set_throw_charge(value: float) -> void:
	if not is_equal_approx(value, _throw_charge):
		_throw_charge = value
		queue_redraw()


func confirm_hit(kind: StringName) -> void:
	_marker_kind = kind
	_marker_time = 0.52 if kind in [&"parry", &"parried", &"blocked"] else 0.23
	queue_redraw()


func _process(delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured != reticle_visible or hit_time > 0.0 or incoming_time > 0.0 or _marker_time > 0.0:
		reticle_visible = captured
		hit_time = maxf(0.0, hit_time - delta)
		incoming_time = maxf(0.0, incoming_time - delta)
		_marker_time = maxf(0.0, _marker_time - delta)
		queue_redraw()


func _label(pos: Vector2, value: String, pixels: int, color: Color, width := -1.0) -> void:
	draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels, color)


func _bearing(origin: Vector3) -> Vector2:
	var view := get_viewport().get_camera_3d()
	var forward := -view.global_basis.z if view else -player.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var offset := origin - player.global_position
	return Vector2(offset.dot(forward.cross(Vector3.UP)), -offset.dot(forward))


func _draw_incoming(center: Vector2) -> void:
	var bearing := _bearing(incoming_origin)
	if bearing.length_squared() < 0.001:
		return
	var angle := bearing.angle()
	var outward := bearing.normalized()
	var side := outward.orthogonal()
	var fade := minf(1.0, incoming_time * 2.8)
	draw_arc(center, 95, angle - 0.235, angle + 0.235, 22, Color(PANEL, fade), 9, true)
	draw_arc(center, 95, angle - 0.235, angle + 0.235, 22, Color(ACCENT, fade), 4, true)
	var arrow := PackedVector2Array([center + outward * 113, center + outward * 103 + side * 6, center + outward * 103 - side * 6])
	draw_colored_polygon(arrow, Color(ACCENT, fade))


func _draw() -> void:
	var scale_factor := clampf(minf(size.x / 800.0, size.y / 450.0), 0.4, 1.25)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
	var area := size / scale_factor
	var center := area * 0.5
	if reticle_visible and not _optical_crosshair:
		draw_circle(center, 3.0, PANEL)
		draw_circle(center, 1.6, TEXT)
	if reticle_visible and _scope_zoom > 0:
		var zoom_pos := Vector2(center.x - 24, center.y + 42 if _scope_only else area.y - 61)
		if not _scope_only:
			draw_rect(Rect2(zoom_pos, Vector2(48, 25)), PANEL)
		draw_string(ThemeDB.fallback_font, zoom_pos + Vector2(0, 18), "%d×" % _scope_zoom, HORIZONTAL_ALIGNMENT_CENTER, 48, 15, ACCENT)
	if _marker_time > 0.0:
		_draw_marker(center)
	if _scope_only:
		return
	if county_visible and not county_time.is_empty():
		draw_rect(Rect2(Vector2(18,34),Vector2(120,26)), PANEL)
		_label(Vector2(28,52),county_time,14,ACCENT,107)
	if county_visible and not property_label.is_empty():
		draw_rect(Rect2(Vector2(18,65),Vector2(330,45)), PANEL)
		_label(Vector2(28,83),property_label,14,TEXT,280)
		var actions := "[%s] Beute" % Bindings.display_name(&"property_info")
		if _mask_available:
			actions += "  ·  [%s] Maske" % Bindings.display_name(&"toggle_mask")
		_label(Vector2(28,102),"%s  ·  %s" % [property_difficulty,actions],12,MUTED,311)
	if county_visible and (_masked or _wanted>0):
		var line := Vector2(area.x/2-76.0,48)
		draw_rect(Rect2(line,Vector2(152,29)),PANEL)
		for i in 5:
			_label(line+Vector2(18+i*24,21),"★" if i<_wanted else "☆",19,ACCENT if i<_wanted else MUTED)
	if _mask_meter >= 0.0:
		_action_meter(center+Vector2(-87,64),"Maske abnehmen" if _masked else "Maske aufsetzen",_mask_meter,ACCENT)
	if _report_meter >= 0.0:
		_action_meter(center+Vector2(-87,97),"Notruf wird aufgebaut",_report_meter,HIT)
	if _throw_charge >= 0.0:
		var power_pos := center + Vector2(-60, 59)
		draw_rect(Rect2(power_pos, Vector2(120, 26)), PANEL)
		draw_string(ThemeDB.fallback_font, power_pos + Vector2(0, 14), "WURFKRAFT", HORIZONTAL_ALIGNMENT_CENTER, 120, 11, TEXT)
		draw_rect(Rect2(power_pos + Vector2(4, 18), Vector2(112, 4)), MUTED)
		draw_rect(Rect2(power_pos + Vector2(4, 18), Vector2(112 * _throw_charge, 4)), ACCENT)
	var hp := Vector2(18, area.y - 78)
	draw_rect(Rect2(hp, Vector2(174, 60)), PANEL)
	_label(hp + Vector2(12, 21), "GESUNDHEIT", 12, MUTED)
	_label(hp + Vector2(125, 22), str(health), 18, TEXT)
	draw_rect(Rect2(hp + Vector2(12, 35), Vector2(150, 9)), Color("#404b50"))
	draw_rect(Rect2(hp + Vector2(12, 35), Vector2(1.5 * health, 9)), HIT if health <= 30 else Color("#81dcaf"))
	if not vest_label.is_empty():
		draw_rect(Rect2(hp + Vector2(0, -28), Vector2(174, 24)), PANEL)
		_label(hp + Vector2(12, -11), vest_label, 13, ACCENT, 150)

	var slots := Vector2(area.x - 544, area.y - 78)
	for i in SLOT_NAMES.size():
		var pos := slots + Vector2(i * 106, 0)
		draw_rect(Rect2(pos, Vector2(102, 60)), PANEL)
		if i == active_slot:
			draw_rect(Rect2(pos, Vector2(102, 3)), ACCENT)
		_label(pos + Vector2(8, 24), SLOT_NAMES[i], 12, ACCENT if i == active_slot else MUTED,74)
		var shortcut := Bindings.display_name(Bindings.SLOT_ACTIONS[i])
		if shortcut.length() <= 3:
			_label(pos + Vector2(84, 24), shortcut, 12, MUTED, 16)
		_label(pos + Vector2(8, 47), item_names[i], 15, TEXT, 86)
	var detail := "Wurfobjekte  × %d" % throwables
	if active_slot >= 3:
		detail = item_names[active_slot]
	if active_slot < 2:
		var title := calibers[active_slot] if not calibers[active_slot].is_empty() else "Munition"
		detail = "%s  ·  %d / %d" % [title, magazine[active_slot], reserve[active_slot]]
	draw_rect(Rect2(slots + Vector2(270, -31), Vector2(256, 28)), PANEL)
	_label(slots + Vector2(280, -11), detail, 15, TEXT, 238)

	if incoming_time > 0.0:
		_draw_incoming(center)
	if hit_time <= 0.0:
		return
	var fade := minf(1.0, hit_time * 2.5)
	var bearing := _bearing(hit_origin)
	if bearing.length_squared() > 0.001:
		var angle := bearing.angle()
		draw_arc(center, 62, angle - 0.33, angle + 0.33, 22, Color(HIT, fade), 6, true)
	draw_rect(Rect2(Vector2.ZERO, area), Color(HIT, 0.22 * maxf(0, (hit_time - 0.75) / 0.35)))
	_label(center + Vector2(-16, 95), "−%d" % damage_amount, 20, Color(HIT, fade))
	if armor_blocked > 0:
		_label(center + Vector2(-58, 117), "Weste −%d Schaden" % armor_blocked, 14, Color(ACCENT, fade))


func _action_meter(at: Vector2, title: String, progress: float, tint: Color) -> void:
	draw_rect(Rect2(at,Vector2(174,27)),PANEL)
	_label(at+Vector2(9,15),title,12,TEXT,156)
	draw_rect(Rect2(at+Vector2(8,19),Vector2(158,4)),MUTED)
	draw_rect(Rect2(at+Vector2(8,19),Vector2(158*progress,4)),tint)


func _draw_marker(center: Vector2) -> void:
	var label := ""
	var color := TEXT
	match _marker_kind:
		&"parry":
			label = "PARIERT"
			color = Color("#82e9f2")
		&"parried":
			label = "ABGEWEHRT"
			color = HIT
		&"blocked", &"guard":
			color = ACCENT
			if _marker_kind == &"blocked":
				label = "GEBLOCKT"
	var fade := clampf(_marker_time * 7.0, 0.0, 1.0)
	for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		draw_line(center + direction * 5, center + direction * 11, Color(PANEL, fade), 4.0, true)
		draw_line(center + direction * 5, center + direction * 11, Color(color, fade), 2.0, true)
	if not label.is_empty():
		draw_string(ThemeDB.fallback_font, center + Vector2(-65, -22), label, HORIZONTAL_ALIGNMENT_CENTER, 130, 13, Color(color, fade))
