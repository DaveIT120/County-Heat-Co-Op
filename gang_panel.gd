extends PanelContainer
## Karte „Banden": wer ein Viertel führt. Vorschau des Bosses mit ruhiger Bewegung. Bewaffnung und Panzerung
## verrät sie nicht.

const Crew := preload("res://crew_model.gd")
const Gangs := preload("res://county_gangs.gd")
var world: Node3D
var area := -1
var _body: Node3D
var _time := 0.0
var _column := VBoxContainer.new()


func _ready() -> void:
	custom_minimum_size = Vector2(250,0)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#121b20f4")
	plate.border_color = Color("#526668")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(9)
	plate.set_content_margin_all(12)
	add_theme_stylebox_override("panel",plate)
	add_child(_column)
	mouse_filter = MOUSE_FILTER_STOP
	hide()


func show_area(index: int) -> void:
	area = index
	_body = null
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	var data: Dictionary = world.gangs.areas[index]
	var tint := Color(data.color)
	(get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(Gangs.RARE_GOLD) if data.boss.has("id") and data.phase!="free" else tint
	_text(data.name,14,Color("#a9bab8"))
	if data.phase=="free":
		_text("Niemandsland",22,Color("#d5ddd8"))
		_text("Hier hat gerade keiner das Sagen. Lange bleibt das nicht so.",13,Color("#a9bab8"))
		show()
		return
	_text(data.title,22,tint)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(226,230)
	frame.stretch = true
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	_column.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	frame.add_child(view)
	_body = Crew.new()
	view.add_child(_body)
	var boss: Dictionary = data.boss
	var looks: Dictionary = boss.appearance if boss.has("appearance") else preload("res://county_profiles.gd").appearance(int(boss.seed))
	_body.build(Color("#354e75") if boss.get("police",false) and str(boss.get("uniform",""))=="" else preload("res://county_profiles.gd").color(looks,"shirt"),bool(boss.get("police",false)) and str(boss.get("uniform",""))=="" and not boss.has("appearance"),str(boss.get("uniform","")),looks)
	if not boss.get("outfit",{}).is_empty():
		_body.set_outfit(boss.outfit,{})
	_body.rotation.y = 0.0
	for spec in [[Vector3(-35,155,0),1.0],[Vector3(15,-153,0),0.62],[Vector3(-10,20,0),0.4]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		view.add_child(light)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.9
	camera.look_at_from_position(Vector3(0,0.10,-3.6),Vector3(0,0.10,0))
	camera.make_current()
	_text(boss.name,18,Color("#f0efe6"))
	_text(boss.title,13,Color(Gangs.RARE_GOLD) if boss.has("id") else Color("#a9bab8"))
	if data.kind=="uhrwerk":
		_text("Sein Reich ist das Zentralamt. Frag Vesper nach einem besonderen Auftrag.",12,Color("#a9bab8"))
	else:
		_text("Leute: %d von %d" % [data.alive,data.total],14,Color("#f0efe6"))
	_text("Bewaffnung: ???",12,Color("#8b9a9a"))
	_text("Panzerung: ???",12,Color("#8b9a9a"))
	if data.has("foe") and float(data.get("foe_until",0.0))>world.clock.seconds():
		_text("Im Krieg mit: %s" % data.foe,13,Color("#ff8a6a"))
	show()


func _text(value: String, size: int, tint: Color) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",tint)
	_column.add_child(label)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_body):
		return
	_time += delta
	_body.animate(delta,Vector2.ZERO,true,sin(_time*0.5)*0.05,sin(_time*0.33)*0.3,0.0)
	Gangs.perform(_body,str(world.gangs.areas[area].boss.get("temper","kalt")),fposmod(_time,6.0)+0.4)
