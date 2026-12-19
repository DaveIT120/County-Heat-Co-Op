extends PanelContainer
## Kleines „Freigeschaltet“-Fenster oben in der Mitte: Symbol, Name, wo man es findet. Blendet sich nach
## ein paar Sekunden selbst aus. unlock_popup.gd.show_unlock(ein_Knoten_im_Baum, &"vespers_hat", "…")

const Icon := preload("res://inventory_icon.gd")
const Catalog := preload("res://weapon_catalog.gd")


static func show_unlock(anchor: Node, item: StringName, where: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	anchor.get_tree().root.add_child(layer)
	var popup := preload("res://unlock_popup.gd").new()
	layer.add_child(popup)
	popup._fill(item, where)


func _fill(item: StringName, where: String) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#141c20f2")
	frame.border_color = Color("#dbb773")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6)
	frame.content_margin_left = 16
	frame.content_margin_right = 18
	frame.content_margin_top = 10
	frame.content_margin_bottom = 10
	add_theme_stylebox_override("panel", frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	var icon := Icon.new()
	icon.item = item
	icon.custom_minimum_size = Vector2(49, 32)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	row.add_child(texts)
	var head := Label.new()
	head.text = "FREIGESCHALTET"
	head.add_theme_color_override("font_color", Color("#dbb773"))
	head.add_theme_font_size_override("font_size", 13)
	texts.add_child(head)
	var title := Label.new()
	title.text = String(Catalog.item(item).get("name", item))
	title.add_theme_font_size_override("font_size", 20)
	texts.add_child(title)
	var hint := Label.new()
	hint.text = where
	hint.add_theme_color_override("font_color", Color("#b9c6c4"))
	hint.add_theme_font_size_override("font_size", 13)
	texts.add_child(hint)
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	await get_tree().process_frame
	position = Vector2((get_viewport_rect().size.x - size.x) * 0.5, -size.y)
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "position:y", 96.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 1.0, 0.25)
	tween.tween_interval(4.5)
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(get_parent().queue_free)
