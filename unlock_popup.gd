extends PanelContainer
## „Freigeschaltet“-Fenster oben in der Mitte: Symbol, Name, wo man es findet. Blendet sich nach ein paar Sekunden
## selbst aus. unlock_popup.gd.show_unlock(ein_Knoten_im_Baum, &"vespers_hat", "…")
## Je seltener das Stück, desto größer, länger und lauter. Mehrere kommen nacheinander.

const Icon := preload("res://inventory_icon.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Sounds := preload("res://field_audio.gd")
## Größe, Sekunden, Lautstärke je Seltenheit 1 bis 5; Sammlerstücke darüber.
const LOOKS := [[0.85,2.6,-17.0],[0.92,3.0,-15.0],[1.0,3.4,-13.0],[1.12,4.0,-10.0],[1.25,4.6,-7.5],[1.4,5.2,-5.0]]
const GROUP := &"unlock_popup"


## 0 bis 5: Platz in LOOKS.
static func rank(item: StringName) -> int:
	if Catalog.KEEPSAKES.has(item) or Catalog.is_collector(item):
		return 5
	return clampi(int(Catalog.item(item).get("rarity",1))-1,0,4)


static func show_unlock(anchor: Node, item: StringName, where: String) -> void:
	var tree := anchor.get_tree()
	var ahead := tree.get_nodes_in_group(GROUP)
	var layer := CanvasLayer.new()
	layer.layer = 50
	tree.root.add_child(layer)
	var popup := preload("res://unlock_popup.gd").new()
	popup.hide()
	popup.add_to_group(GROUP)
	layer.add_child(popup)
	popup._fill(item, where, anchor, ahead.back() if not ahead.is_empty() else null)


func _fill(item: StringName, where: String, anchor: Node, before: Node) -> void:
	var look: Array = LOOKS[rank(item)]
	var much: float = look[0]
	var gold := Color("#dbb773") if rank(item)==5 else Catalog.rarity_color(rank(item)+1)
	mouse_filter = MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#141c20f2")
	frame.border_color = gold
	frame.set_border_width_all(2 if rank(item)<4 else 3)
	frame.set_corner_radius_all(6)
	frame.content_margin_left = 16*much
	frame.content_margin_right = 18*much
	frame.content_margin_top = 10*much
	frame.content_margin_bottom = 10*much
	add_theme_stylebox_override("panel", frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(14*much))
	add_child(row)
	var icon := Icon.new()
	icon.item = item
	icon.custom_minimum_size = Vector2(49, 32)*much
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	row.add_child(texts)
	for line in [["FREIGESCHALTET",13,gold],[String(Catalog.item(item).get("name", item)),20,Color.WHITE],[where,13,Color("#b9c6c4")]]:
		var label := Label.new()
		label.text = line[0]
		label.add_theme_color_override("font_color", line[2])
		label.add_theme_font_size_override("font_size", roundi(line[1]*much))
		texts.add_child(label)
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	if is_instance_valid(before):
		await before.tree_exited
	if not is_inside_tree():
		return
	await get_tree().process_frame
	show()
	position = Vector2((get_viewport_rect().size.x - size.x) * 0.5, -size.y)
	modulate.a = 0.0
	if is_instance_valid(anchor) and anchor.is_inside_tree():
		Sounds.play_effect(anchor, &"unlock_big" if rank(item)>=3 else &"unlock", look[2], 1.0)
	var tween := create_tween()
	tween.tween_property(self, "position:y", 96.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 1.0, 0.25)
	tween.tween_interval(float(look[1]))
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(get_parent().queue_free)
