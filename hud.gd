extends Control

const Bindings := preload("res://keybindings.gd")

const PANEL := Color("#12191eef")
const TEXT := Color("#f3f2e9")
const MUTED := Color("#acb9bb")
const ACCENT := Color("#ffc46b")
const HIT := Color("#ff655b")
const SLOT_NAMES := ["Primär", "Sekundär", "Wurfobjekt"]
const HIT_DURATION := 1.1

var health := 100
var active_slot := 0
var item_names := PackedStringArray(["Leer", "Leer", "Leer"])
var magazine := PackedInt32Array([0, 0])
var reserve := PackedInt32Array([0, 0])
var throwables := 0
var hit_time := 0.0
var damage_amount := 0
var hit_origin := Vector3.ZERO
var player: Node3D
var reticle_visible := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_hit(amount: int, origin: Vector3) -> void:
	damage_amount = amount
	hit_origin = origin
	hit_time = HIT_DURATION
	queue_redraw()


func _process(delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured != reticle_visible or hit_time > 0.0:
		reticle_visible = captured
		hit_time = maxf(0.0, hit_time - delta)
		queue_redraw()


func _label(pos: Vector2, value: String, pixels: int, color: Color, width := -1.0) -> void:
	draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels, color)


func _draw() -> void:
	var scale_factor := clampf(minf(size.x / 800.0, size.y / 450.0), 0.4, 1.25)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
	var area := size / scale_factor
	var center := area * 0.5
	if reticle_visible:
		draw_circle(center, 3.0, PANEL)
		draw_circle(center, 1.6, TEXT)
	var hp := Vector2(18, area.y - 78)
	draw_rect(Rect2(hp, Vector2(174, 60)), PANEL)
	_label(hp + Vector2(12, 21), "GESUNDHEIT", 12, MUTED)
	_label(hp + Vector2(125, 22), str(health), 18, TEXT)
	draw_rect(Rect2(hp + Vector2(12, 35), Vector2(150, 9)), Color("#404b50"))
	draw_rect(Rect2(hp + Vector2(12, 35), Vector2(1.5 * health, 9)), HIT if health <= 30 else Color("#81dcaf"))

	var slots := Vector2(area.x - 332, area.y - 78)
	for i in SLOT_NAMES.size():
		var pos := slots + Vector2(i * 106, 0)
		draw_rect(Rect2(pos, Vector2(102, 60)), PANEL)
		if i == active_slot:
			draw_rect(Rect2(pos, Vector2(102, 3)), ACCENT)
		_label(pos + Vector2(8, 24), SLOT_NAMES[i], 13, ACCENT if i == active_slot else MUTED)
		var shortcut := Bindings.display_name(Bindings.SLOT_ACTIONS[i])
		if shortcut.length() <= 3:
			_label(pos + Vector2(76, 24), shortcut, 13, MUTED, 24)
		_label(pos + Vector2(8, 47), item_names[i], 15, TEXT, 86)
	var detail := "Wurfobjekte  × %d" % throwables
	if active_slot < 2:
		detail = "Munition   %d / %d" % [magazine[active_slot], reserve[active_slot]]
	draw_rect(Rect2(slots + Vector2(154, -31), Vector2(160, 28)), PANEL)
	_label(slots + Vector2(164, -11), detail, 15, TEXT)

	if hit_time <= 0.0:
		return
	var fade := minf(1.0, hit_time * 2.5)
	var local_source := player.to_local(hit_origin)
	var bearing := Vector2(local_source.x, local_source.z)
	if bearing.length_squared() > 0.001:
		var angle := bearing.angle()
		draw_arc(center, 62, angle - 0.33, angle + 0.33, 22, Color(HIT, fade), 6, true)
	draw_rect(Rect2(Vector2.ZERO, area), Color(HIT, 0.22 * maxf(0, (hit_time - 0.75) / 0.35)))
	_label(center + Vector2(-16, 95), "−%d" % damage_amount, 20, Color(HIT, fade))
