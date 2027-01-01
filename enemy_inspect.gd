extends "res://item_inspect.gd"
## Gegner aus der Enzyklopädie groß ansehen: links Steckbrief, rechts alles, was er bei sich haben kann. Was man selbst
## noch nie hatte, bleibt schwarz mit ???.

const Beasts := preload("res://bestiary.gd")
const Card := preload("res://item_card.gd")


func _ready() -> void:
	super()
	# In die Hand nehmen geht mit einem Gegner nicht.
	_keys.get_child(4).hide()


func show_entry(next: int) -> void:
	index = posmod(next,maxi(1,entries.size()))
	var entry := current()
	if entry.is_empty():
		closed.emit()
		return
	var id: StringName = entry.item
	var who := Beasts.entry(id)
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	_stage.rotation = Vector3.ZERO
	var box := Pictures.stand(_stage,id,{})
	_turn = Pictures.angle(box,id)
	_fit = maxf(box.size.y,0.5)*0.5/tan(deg_to_rad(_camera.fov*0.5))*1.42
	_zoom = 1.25
	_zoom_goal = 1.0
	_idle = 0.0
	_place()
	_title.text = str(who.name)
	_under.text = "%s     %d / %d" % [Beasts.GROUPS[int(who.group)],index+1,entries.size()]
	_under.add_theme_color_override("font_color",Catalog.rarity_color(int(who.rarity)))
	for list in [_stats,_mods]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	var civil: bool = int(who.group)>=6
	if int(who.get("emblem",-1))>=0:
		var mark := TextureRect.new()
		mark.texture = load("res://facility/kits.gd").emblem(int(who.emblem))
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size = Vector2(112,112)
		_stats.add_child(mark)
	if not civil:
		_row(_stats,"Besiegt","%d ×" % Beasts.count(id))
	if who.has("class"):
		_row(_stats,"Klasse",str(who["class"]))
	if int(who.life)>0:
		_row(_stats,"Leben",str(int(who.life)))
	for line in [str(who.text),"Wo:  "+str(who.where)]:
		var text := _label(_stats,13,DIM)
		text.text = line
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 240
	_mods_panel.visible = not civil
	var pool := Beasts.loot(id)
	var have := pool.filter(func(row): return Beasts.had(row[0])).size()
	_label(_mods,17,INK).text = "Mögliche Beute  %d / %d" % [have,pool.size()]
	for row in pool:
		_loot_row(row[0],int(row[1]))
	for list in [_stats,_mods]:
		var panel: Control = list.get_parent()
		panel.offset_top = 0
		panel.offset_bottom = 0


func _loot_row(item: StringName, chance: int) -> void:
	var known := Beasts.had(item)
	var shown := item
	if item==&"watch":
		var all := Beasts.watches()
		var mine := all.filter(func(id): return preload("res://encyclopedia.gd").found(id))
		shown = mine[0] if not mine.is_empty() else all[0]
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",9)
	_mods.add_child(row)
	var plate := Panel.new()
	plate.custom_minimum_size = Vector2(66,40)
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	var look := StyleBoxFlat.new()
	look.bg_color = Color("#46565c") if not known else Color("#1b272b")
	look.border_color = Catalog.rarity_color(int(Catalog.item(shown).get("rarity",1))) if known else Color("#59696f")
	look.set_border_width_all(2)
	look.set_corner_radius_all(4)
	plate.add_theme_stylebox_override("panel",look)
	row.add_child(plate)
	var picture := TextureRect.new()
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,3)
	picture.modulate = Color.WHITE if known else Color.BLACK
	var studio: Node = Pictures.instance(get_tree())
	picture.texture = studio.picture(shown)
	if picture.texture==null:
		var fill := func(id: StringName):
			if id==shown and is_instance_valid(picture):
				picture.texture = studio.picture(shown)
		studio.ready_for.connect(fill)
		picture.tree_exiting.connect(func(): studio.ready_for.disconnect(fill))
	var name_label := _label(row,13,INK if known else DIM)
	name_label.text = ("Armbanduhr" if item==&"watch" else str(Catalog.item(item).name)) if known else "???"
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.size_flags_vertical = SIZE_SHRINK_CENTER
	var odds := _label(row,13,DIM)
	odds.text = "%d %%" % chance if chance<100 else "immer"
	odds.size_flags_vertical = SIZE_SHRINK_CENTER
