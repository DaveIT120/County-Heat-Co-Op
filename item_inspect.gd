extends Control
## Gegenstand genau ansehen, wie in Fallout: das ganze Modell groß vor unscharfem Hintergrund, mit der Maus
## drehbar. Links die Werte, rechts bei Waffen die Anbauteile, unten die Tasten.

signal closed
const Pictures := preload("res://item_pictures.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const Bindings := preload("res://keybindings.gd")
const BLUR := preload("res://customize_blur.gdshader")
const INK := Color("#b9f2c6")
const DIM := Color("#7fae8c")

var gear: Node
var entries: Array[Dictionary] = []
var index := 0
var _view: SubViewport
var _stage: Node3D
var _camera: Camera3D
var _title: Label
var _under: Label
var _stats: VBoxContainer
var _mods: VBoxContainer
var _mods_panel: PanelContainer
var _keys: HBoxContainer
var _turn := Vector2.ZERO
var _zoom := 1.0
var _zoom_goal := 1.0
var _fit := 1.0
var _drag := false
var _idle := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	back.mouse_filter = MOUSE_FILTER_IGNORE
	var blur := ShaderMaterial.new()
	blur.shader = BLUR
	back.material = blur
	add_child(back)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.color = Color(0.02,0.04,0.04,0.62)
	add_child(shade)
	var frame := SubViewportContainer.new()
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.stretch = true
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(frame)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(_view)
	Pictures.light(_view)
	_stage = Node3D.new()
	_view.add_child(_stage)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	_camera.near = 0.02
	_view.add_child(_camera)
	_title = _label(self,34,INK)
	_title.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_title.offset_top = 26
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_under = _label(self,15,DIM)
	_under.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_under.offset_top = 72
	_under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats = _panel(false)
	_mods = _panel(true)
	_mods_panel = _mods.get_parent()
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation",26)
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_keys.offset_top = -48
	_keys.offset_bottom = -18
	_keys.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_keys)
	for hint in [["A","Vorheriges"],["D","Nächstes"],["Mausrad","Zoom"],["Ziehen","Drehen"],[Bindings.display_name(&"interact"),"In die Hand"],[Bindings.display_name(&"inspect_weapon"),"Zurück"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",7)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		_keys.add_child(row)
		var cap := PanelContainer.new()
		cap.mouse_filter = MOUSE_FILTER_IGNORE
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color(0,0,0,0.35)
		edge.border_color = INK
		edge.set_border_width_all(1)
		edge.set_corner_radius_all(4)
		edge.content_margin_left = 8
		edge.content_margin_right = 8
		cap.add_theme_stylebox_override("panel",edge)
		row.add_child(cap)
		_label(cap,14,INK).text = hint[0]
		_label(row,14,INK).text = hint[1]
	show_entry(index)


func _label(parent: Node, size_of: int, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	label.add_theme_color_override("font_outline_color",Color(0,0,0,0.6))
	label.add_theme_constant_override("outline_size",4)
	parent.add_child(label)
	return label


func _panel(right: bool) -> VBoxContainer:
	var box := PanelContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03,0.07,0.06,0.55)
	style.border_color = Color(INK,0.55)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel",style)
	add_child(box)
	box.custom_minimum_size.x = 268
	box.anchor_left = 1.0 if right else 0.0
	box.anchor_right = box.anchor_left
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -298 if right else 30
	box.offset_right = -30 if right else 298
	box.grow_vertical = GROW_DIRECTION_BOTH
	var list := VBoxContainer.new()
	list.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_theme_constant_override("separation",6)
	box.add_child(list)
	return list


func current() -> Dictionary:
	return entries[index] if index>=0 and index<entries.size() else {}


func show_entry(next: int) -> void:
	index = posmod(next,maxi(1,entries.size()))
	var entry := current()
	if entry.is_empty():
		closed.emit()
		return
	var id: StringName = entry.item
	var spec := Catalog.item(id)
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	_stage.rotation = Vector3.ZERO
	var parts: Dictionary = entry.get("parts",{})
	var box := Pictures.stand(_stage,id,parts,entry.get("paint",{}))
	_turn = Pictures.angle(box,id)
	# Ganz im Bild und möglichst neben den Tafeln.
	var screen := get_viewport_rect().size
	var half := tan(deg_to_rad(_camera.fov*0.5))
	var wide := maxf(box.size.x,box.size.z)*0.5
	_fit = maxf(maxf(box.size.length()*0.5,0.02)/sin(deg_to_rad(_camera.fov*0.5))*0.92,wide/(half*(screen.x/screen.y)*maxf(0.45,(screen.x-520.0)/screen.x)))
	_zoom = 1.25
	_zoom_goal = 1.0
	_idle = 0.0
	_place()
	var kinds: Array = entry.get("levels",[])
	_title.text = str(spec.get("name",id)) if kinds.is_empty() else str(VehicleParts.PARTS[VehicleParts.base_id(id)][VehicleParts.NAME])
	var rarity := int(spec.get("rarity",1))
	_under.text = "%s     %d / %d" % [Catalog.RARITY_NAMES[clampi(rarity-1,0,Catalog.RARITY_NAMES.size()-1)],index+1,entries.size()]
	_under.add_theme_color_override("font_color",Catalog.rarity_color(rarity))
	for list in [_stats,_mods]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	for row in facts(entry):
		_row(_stats,row[0],row[1])
	var text := _label(_stats,13,DIM)
	text.text = str(spec.get("description","")) if kinds.is_empty() else str(VehicleParts.PARTS[VehicleParts.base_id(id)][VehicleParts.DESCRIPTION])
	if not kinds.is_empty():
		_quality_rows(VehicleParts.base_id(id),kinds)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 240
	_mods_panel.visible = Catalog.WEAPONS.has(id)
	if _mods_panel.visible:
		_label(_mods,17,INK).text = "Anbauteile"
		for slot in Catalog.SLOT_ORDER:
			var part: StringName = parts.get(slot,&"")
			_row(_mods,{&"sight":"Visier",&"magazine":"Magazin",&"barrel":"Lauf",&"pierce":"Durchschlag",&"light":"Lampe"}[slot],Catalog.item(part).name if part!=&"" else "Standard")
	# Die Tafeln wieder auf ihren Inhalt schrumpfen und mittig setzen.
	for list in [_stats,_mods]:
		var panel: Control = list.get_parent()
		panel.offset_top = 0
		panel.offset_bottom = 0


## Fahrzeugteil aus der Enzyklopädie: Werte je Seltenheit, nicht gefundene bleiben verdeckt.
func _quality_rows(base: StringName, have: Array) -> void:
	var fuel: bool = VehicleParts.PARTS[base][VehicleParts.SYSTEM]==&"fuel"
	_label(_stats,13,DIM).text = "Reserve zum Verschütten" if fuel else "Wartung  ·  Drift  ·  Haltbarkeit"
	for level in range(1,6):
		var data := VehicleParts.item(VehicleParts.id_for(base,level))
		var value := "???"
		if level in have:
			value = "+%d %%" % (15+14*level if fuel else data.service)
			if not fuel:
				value += "  ·  +%d %%  ·  +%d %%" % [roundi(data.drift*100.0),roundi(data.durability*100.0)]
		_row(_stats,Catalog.RARITY_NAMES[level-1],value)
		_stats.get_child(-1).get_child(0).add_theme_color_override("font_color",Catalog.rarity_color(level))


## Werte eines Gegenstands als Zeilen [Name, Wert].
static func facts(entry: Dictionary) -> Array:
	var id: StringName = entry.item
	var spec := Catalog.item(id)
	var rows := []
	if Catalog.WEAPONS.has(id):
		var gun := Catalog.weapon(id)
		var parts: Dictionary = entry.get("parts",{})
		rows.append(["Kaliber",Catalog.AMMO[gun.ammo][0]])
		rows.append(["Magazin","%d / %d" % [int(entry.get("loaded",gun.capacity)),Catalog.capacity(id,parts.get(&"magazine",&""))]])
		rows.append(["Feuerrate","%d / min" % roundi(60.0/float(gun.interval))])
		rows.append(["Genauigkeit","%d %%" % roundi(clampf(1.0-float(gun.spread)*9.0,0.05,1.0)*100.0)])
		rows.append(["Reichweite","%d m" % int(gun.range)])
		var pierce := Catalog.pierce(id,parts.get(&"pierce",&""))
		if pierce>0.0:
			rows.append(["Durchschlag","%s  ·  %d %s%s" % [("%.1f" % pierce).replace(".",","),int(pierce+0.001),"Wand" if int(pierce+0.001)==1 else "Wände",", Decken" if pierce>=Catalog.FLOOR_COST else ""]])
		rows.append(["Nachladen","%.1f s" % float(gun.reload)])
		rows.append(["Feuerart","Automatik" if gun.automatic else "Einzelschuss"])
	elif Outfits.item(id).has("air"):
		rows.append(["Luft","%d min" % (int(Outfits.item(id).air)/60)])
		rows.append(["Tempo","%d %%" % roundi(float(Outfits.item(id).speed)*100.0)])
	elif Outfits.item(id).has("protection"):
		var vest := Outfits.item(id)
		for i in Outfits.AMMO_GROUPS.size():
			rows.append([Outfits.AMMO_GROUPS[i],"%d %%" % roundi(float(vest.protection[i])*100.0)])
		rows.append(["Tempo","%d %%" % roundi(float(vest.speed)*100.0)])
	elif Outfits.item(id).has("slot"):
		rows.append(["Platz",Outfits.SLOTS[Outfits.item(id).slot]])
	rows.append(["Dabei" if entry.get("book",false) else "Anzahl",str(int(entry.get("quantity",1)))])
	if int(spec.get("value",0))>0:
		rows.append(["Wert","$%d" % int(spec.value)])
	var cells: Vector2i = spec.get("size",Vector2i.ONE)
	rows.append(["Größe","%d × %d" % [cells.x,cells.y]])
	return rows


func _row(parent: Node, left: String, right: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var name_label := _label(row,14,DIM)
	name_label.text = left
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(row,14,INK).text = right


func _place() -> void:
	var basis_of := Basis.from_euler(Vector3(-_turn.y,_turn.x,0))
	_camera.transform = Transform3D(basis_of,basis_of.z*_fit*_zoom)


func _process(delta: float) -> void:
	_zoom = lerpf(_zoom,_zoom_goal,1.0-exp(-9.0*delta))
	_idle += delta
	if not _drag and _idle>2.5:
		_turn.x -= delta*0.35*smoothstep(2.5,4.0,_idle)
	_place()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			_drag = event.pressed
			_idle = 0.0
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:
			zoom(-0.14)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			zoom(0.14)
	elif event is InputEventMouseMotion and _drag:
		_idle = 0.0
		_turn.x -= event.relative.x*0.008
		_turn.y = clampf(_turn.y+event.relative.y*0.008,-1.45,1.45)
	accept_event()


func zoom(step: float) -> void:
	_zoom_goal = clampf(_zoom_goal+step,0.42,1.6)


## Tasten, von coop.gd weitergereicht. Alles andere bleibt hier hängen.
func key(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action("move_left"):
		show_entry(index-1)
	elif event.is_action("move_right"):
		show_entry(index+1)
	elif event.is_action("move_forward"):
		zoom(-0.20)
	elif event.is_action("move_back"):
		zoom(0.20)
	elif event.is_action("interact"):
		var slot: int = current().get("slot",-1)
		closed.emit()
		if slot>=0:
			gear.hold_slot(slot)
	elif event.is_action("inspect_weapon") or event.is_action("field_inventory") or event.is_action("pause_menu") or event.is_action("coop_menu"):
		closed.emit()
