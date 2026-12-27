extends PanelContainer
## Umbau des eigenen Hauses auf dem Grundriss: Wände ziehen, einreißen und neu setzen, Türen, Böden, Treppe.

signal close_requested

const Plan := preload("res://house_plan.gd")
const Layout := preload("res://county_room_layout.gd")
const TOOLS := [["move","Wand schieben","Wand anfassen und ziehen"],["cycle","Tür & Durchgang","Wand anklicken: Wand → Tür → Durchgang → offen"],
	["split","Neue Wand","Ins Zimmer klicken. [R] oder Mausrad dreht die Wand"],["merge","Wand einreißen","Wand anklicken, aus zwei Zimmern wird eins"],["floor","Boden & Zimmer","Zimmer anklicken, der gewählte Boden wird verlegt"]]
const USES := ["lounge","bedroom","kitchen","dining","washroom","study","stock","server","manager","workshop","reception","archive"]

var world: Node3D
var site: Node3D
var key := ""
var plans := {}
var side := 1
var level := 0
var tool := "move"
var use := "lounge"
var _axis := 0
var _undo: Array = []
var _line := {}
var _canvas := Control.new()
var _info := Label.new()
var _build := Button.new()
var _floors := HBoxContainer.new()
var _tools := VBoxContainer.new()
var _uses := GridContainer.new()
var _turned := false


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101a1ef5")
	style.border_color = Color("#6fe09e")
	style.border_width_top = 5
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",style)


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 210
	left.add_theme_constant_override("separation",5)
	row.add_child(left)
	var title := Label.new()
	title.text = "Haus umbauen"
	title.add_theme_font_size_override("font_size",23)
	title.add_theme_color_override("font_color",Color("#e4d6b0"))
	left.add_child(title)
	left.add_child(_floors)
	left.add_child(_tools)
	_uses.columns = 2
	left.add_child(_uses)
	for entry in [["Treppe auf die andere Seite",_swap_stairs],["Rückgängig",undo]]:
		var button := Button.new()
		button.text = entry[0]
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(entry[1])
		left.add_child(button)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(right)
	_canvas.custom_minimum_size = Vector2(520,430)
	_canvas.size_flags_vertical = SIZE_EXPAND_FILL
	_canvas.size_flags_horizontal = SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.draw.connect(_paint)
	_canvas.gui_input.connect(_input_plan)
	right.add_child(_canvas)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size",14)
	right.add_child(_info)
	var foot := HBoxContainer.new()
	right.add_child(foot)
	_build.size_flags_horizontal = SIZE_EXPAND_FILL
	_build.custom_minimum_size.y = 38
	_build.focus_mode = FOCUS_NONE
	_build.pressed.connect(_apply)
	foot.add_child(_build)
	var back := Button.new()
	back.text = "Abbrechen"
	back.focus_mode = FOCUS_NONE
	back.pressed.connect(func(): close_requested.emit())
	foot.add_child(back)


func open(host: Node3D, house: String) -> void:
	world = host
	key = house
	site = world.city.get_node(NodePath(house))
	side = site.stair_side
	plans.clear()
	_undo.clear()
	for index in site.storeys+1:
		plans[index] = Plan.copy(site.generated_floor(index))
		_rewall(index)
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	level = clampi(site.floor_for(player.global_position),0,site.storeys) if player else 0
	_refresh()


func _rewall(index: int) -> void:
	Plan.rewall(plans[index],site.footprint,site.STAIR_WIDTH if site.storeys>0 else 0.0,site.stair_run(),side)


func _remember() -> void:
	_undo.append([plans.duplicate(true),side])
	if _undo.size()>30:
		_undo.pop_front()


func undo() -> void:
	if not _undo.is_empty():
		var last: Array = _undo.pop_back()
		plans = last[0]
		side = last[1]
		_refresh()


func _swap_stairs() -> void:
	if site.storeys<=0:
		return
	_remember()
	side = -side
	for index in plans:
		plans[index] = Plan.mirror(plans[index])
		_rewall(index)
	_refresh()


func _refresh() -> void:
	for box in [_floors,_tools,_uses]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for index in plans:
		_choice(_floors,"EG" if index==0 else "%d. OG" % index,index==level,func(): level = index; _refresh())
	for entry in TOOLS:
		_choice(_tools,entry[1],entry[0]==tool,func(): tool = entry[0]; _refresh())
	_uses.visible = tool=="floor"
	if tool=="floor":
		for id in USES:
			_choice(_uses,Layout.LABELS[id],id==use,func(): use = id; _refresh())
	var trouble := ""
	for index in plans:
		var found: String = Plan.problem(plans[index])
		if not found.is_empty():
			trouble = ("EG: " if index==0 else "%d. OG: " % index)+found
	var price: int = world.furniture.REMODEL
	var broke: bool = world.market.account(multiplayer.get_unique_id()).money<price
	_info.text = trouble if not trouble.is_empty() else str(TOOLS.filter(func(entry): return entry[0]==tool)[0][2])
	_info.add_theme_color_override("font_color",Color("#ff9a8a") if not trouble.is_empty() else Color("#a9b6b9"))
	_build.text = "Umbauen · $%d" % price if not broke else "Umbauen kostet $%d" % price
	_build.disabled = not trouble.is_empty() or broke or _undo.is_empty()
	_canvas.queue_redraw()


func _choice(parent: Node, text: String, on: bool, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_pressed = on
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size",14)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)


func _apply() -> void:
	world.furniture.remodel(key,{"side":side,"floors":plans.duplicate(true)})
	close_requested.emit()


# ---------------------------------------------------------------- Zeichnen und Anfassen

func _scale() -> float:
	return minf((_canvas.size.x-40)/site.footprint.x,(_canvas.size.y-40)/site.footprint.y)


func to_screen(at: Vector2) -> Vector2:
	return _canvas.size*0.5+at*_scale()


func to_plan(at: Vector2) -> Vector2:
	return (at-_canvas.size*0.5)/_scale()


func _edge_at(mouse: Vector2) -> Dictionary:
	var best := {}
	var near := 11.0
	for edge: Dictionary in plans[level].walls:
		if not edge.has("a"):
			continue
		var spot := Geometry2D.get_closest_point_to_segment(mouse,to_screen(edge.from),to_screen(edge.to))
		var gap := spot.distance_to(mouse)
		if gap<near:
			near = gap
			best = edge
	return best


func _room_at(at: Vector2) -> int:
	for i in plans[level].rooms.size():
		if plans[level].rooms[i].rect.has_point(at):
			return i
	return -1


func _snap(value: float) -> float:
	return snappedf(value,Plan.GRID)


func _input_plan(event: InputEvent) -> void:
	var plan: Dictionary = plans[level]
	if event is InputEventMouseMotion:
		if not _line.is_empty():
			var span := Plan.limits(plan,_line)
			var to := clampf(_snap(to_plan(event.position)[_line.axis]),span.x,span.y)
			if span.x<=span.y and not is_equal_approx(to,_line.at):
				Plan.move_line(plan,_line,to)
				_rewall(level)
		_canvas.queue_redraw()
		return
	if not event is InputEventMouseButton:
		return
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_RIGHT]:
		_axis = 1-_axis
		_canvas.queue_redraw()
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if not _line.is_empty():
			_line = {}
			_refresh()
		return
	var edge := _edge_at(event.position)
	match tool:
		"move":
			if not edge.is_empty() and Plan.movable(plan,edge):
				_remember()
				_line = Plan.line_of(plan,edge)
			elif not edge.is_empty():
				_info.text = "Diese Wand trägt die Treppe, sie bleibt."
		"cycle":
			if not edge.is_empty():
				_remember()
				var at: int = Plan.KINDS.find(Plan.kind_of(edge))
				for step in range(1,5):
					var next: String = Plan.KINDS[(at+step)%4]
					if next=="gone" and "stairs" in [plan.rooms[edge.a].use,plan.rooms[edge.b].use]:
						continue
					if Plan.set_kind(edge,next):
						break
				_refresh()
		"split":
			var room := _room_at(to_plan(event.position))
			if room>=0:
				_remember()
				if Plan.split(plan,room,_axis,_snap(to_plan(event.position)[_axis])):
					_rewall(level)
					var fresh: int = plan.rooms.size()-1
					for wall: Dictionary in plan.walls:
						if wall.get("a",-1)==room and wall.get("b",-1)==fresh:
							Plan.set_kind(wall,"door")
					_refresh()
				else:
					_undo.pop_back()
					_info.text = "Hier wäre ein Zimmer zu klein (mindestens %.2f m)." % Plan.SMALLEST
		"merge":
			if not edge.is_empty():
				_remember()
				if Plan.merge_rooms(plan,edge):
					_rewall(level)
					_refresh()
				elif Plan.set_kind(edge,"gone") and not "stairs" in [plan.rooms[edge.a].use,plan.rooms[edge.b].use]:
					_refresh()
				else:
					undo()
		"floor":
			var room := _room_at(to_plan(event.position))
			if room>=0 and plan.rooms[room].use!="stairs":
				_remember()
				plan.rooms[room].use = use
				_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and event is InputEventKey and event.keycode==KEY_R:
		_axis = 1-_axis
		_canvas.queue_redraw()


func _paint() -> void:
	if not is_instance_valid(site) or not plans.has(level):
		return
	var c := _canvas
	var plan: Dictionary = plans[level]
	var unit := _scale()
	var mouse := c.get_local_mouse_position()
	var font := ThemeDB.fallback_font
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#0b1215"))
	for room: Dictionary in plan.rooms:
		var rect: Rect2 = room.rect
		var box := Rect2(to_screen(rect.position),rect.size*unit)
		c.draw_rect(box,Color(Layout.FINISH[room.use][0]).darkened(0.35))
		var text: String = "Treppe" if room.use=="stairs" else Layout.LABELS[room.use]
		c.draw_string(font,box.position+Vector2(8,20),text,HORIZONTAL_ALIGNMENT_LEFT,box.size.x-10,13,Color("#f0ead8"))
		if room.use!="stairs":
			c.draw_string(font,box.position+Vector2(8,36),"%.1f × %.1f m" % [rect.size.x,rect.size.y],HORIZONTAL_ALIGNMENT_LEFT,box.size.x-10,11,Color("#c4ccc8"))
	if site.storeys>0:
		var lane: float = (site.footprint.x-site.STAIR_WIDTH)*0.5*side
		var run: float = site.stair_run()
		var steps := Rect2(to_screen(Vector2(lane-site.STAIR_WIDTH*0.5,-run*0.5)),Vector2(site.STAIR_WIDTH,run)*unit)
		c.draw_rect(steps,Color("#4d4438"))
		for i in 14:
			var y := steps.position.y+steps.size.y*i/14.0
			c.draw_line(Vector2(steps.position.x,y),Vector2(steps.end.x,y),Color("#8d7b62"),1.0)
	for x in range(ceili(-site.footprint.x*0.5),floori(site.footprint.x*0.5)+1):
		c.draw_line(to_screen(Vector2(x,-site.footprint.y*0.5)),to_screen(Vector2(x,site.footprint.y*0.5)),Color(1,1,1,0.05))
	for z in range(ceili(-site.footprint.y*0.5),floori(site.footprint.y*0.5)+1):
		c.draw_line(to_screen(Vector2(-site.footprint.x*0.5,z)),to_screen(Vector2(site.footprint.x*0.5,z)),Color(1,1,1,0.05))
	# Möbel, damit keine Wand hindurchgeht.
	for entry: Dictionary in world.property_owners.get(key,{}).get("furniture",[]):
		if site.floor_for(entry.at)!=level:
			continue
		var local: Vector3 = site.to_local(entry.at)
		var dims: Vector3 = world.furniture.STOCK[entry.item][2]
		c.draw_set_transform(to_screen(Vector2(local.x,local.z)),-float(entry.get("yaw",0.0)) if is_finite(float(entry.get("yaw",0.0))) else 0.0)
		c.draw_rect(Rect2(-Vector2(dims.x,dims.z)*0.5*unit,Vector2(dims.x,dims.z)*unit),Color(1,1,1,0.28),false,1.5)
	c.draw_set_transform(Vector2.ZERO)
	var hover := _edge_at(mouse) if tool in ["move","cycle","merge"] and _line.is_empty() else {}
	for edge: Dictionary in plan.walls:
		var from := to_screen(edge.from)
		var to := to_screen(edge.to)
		var tint := Color("#ffd27a") if edge==hover and not hover.is_empty() else Color("#e9e4d6")
		var kind := Plan.kind_of(edge)
		if kind=="wall":
			c.draw_line(from,to,tint,5.0)
			continue
		var half: Vector2 = from.direction_to(to)*float(edge.width)*0.5*unit
		var middle := from.lerp(to,0.5)
		c.draw_line(from,middle-half,tint,5.0)
		c.draw_line(middle+half,to,tint,5.0)
		if kind=="door":
			c.draw_line(middle-half,middle+half,Color("#d2925a"),3.0)
			c.draw_arc(middle-half,half.length()*2.0,half.angle(),half.angle()-PI*0.5,16,Color("#d2925a80"),1.5,true)
		elif kind=="gone":
			c.draw_dashed_line(from,to,Color(tint,0.35),2.0,6.0)
	var outer := Rect2(to_screen(-site.footprint*0.5),site.footprint*unit)
	c.draw_rect(outer,Color("#93a09c"),false,7.0)
	for door in [site.front_door,site.rear_door]:
		if level==0 and is_instance_valid(door):
			var local: Vector3 = site.to_local(door.global_position)
			var spot := to_screen(Vector2(local.x,local.z))
			c.draw_line(spot-Vector2(unit*0.8,0),spot+Vector2(unit*0.8,0),Color("#6fe09e"),7.0)
	if tool=="split":
		var room := _room_at(to_plan(mouse))
		if room>=0 and plan.rooms[room].use!="stairs":
			var rect: Rect2 = plan.rooms[room].rect
			var at := _snap(to_plan(mouse)[_axis])
			var a := rect.position
			var b := rect.end
			a[_axis] = at
			b[_axis] = at
			c.draw_line(to_screen(a),to_screen(b),Color("#6fe09e"),4.0)


## Für die Tests: Klick und Ziehen auf dem Plan.
func poke(at: Vector2, pressed := true) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = to_screen(at)
	_input_plan(click)


func drag(to: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = to_screen(to)
	_input_plan(motion)
