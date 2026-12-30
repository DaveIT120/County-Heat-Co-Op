extends Control
## Anzeige zum Sprachchat: Mikrofon an oder aus, Pegel beim Schleichen, wer gerade redet, Zeichen über den Köpfen.

const GREEN := Color("#6fd08c")
const RED := Color("#ff5a4d")
const AMBER := Color("#ffb347")
var chat: Node
var _shown := false
var _level := -100.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _wants_meter() -> bool:
	return chat._mic!=null and (chat.settings.meter==2 and chat.talking or chat.settings.meter==1 and chat.settings.noise and chat.sneaking())


func _busy() -> bool:
	if not chat.world.in_game or not chat.settings.on:
		return false
	return chat.talking or _wants_meter() or chat.speakers.keys().any(func(peer): return peer!=0 and chat.speaking(peer))


func _process(delta: float) -> void:
	if not chat or not chat.world:
		return
	var busy: bool = _busy() and (chat.world._active_panel==null or chat.talking)
	_level = lerpf(_level,chat.level_db if chat.talking else -100.0,1.0-exp(-(18.0 if chat.level_db>_level else 7.0)*delta))
	if busy or _shown:
		queue_redraw()
	_shown = busy


func _draw() -> void:
	if not _shown:
		return
	var font := ThemeDB.fallback_font
	var at := Vector2(24,size.y*0.56)
	if chat.talking and not chat.testing:
		_mic(at+Vector2(8,0),RED if chat.heard>0.0 and chat.sneaking() else GREEN)
	elif _wants_meter():
		_mic(at+Vector2(8,0),Color("#8d9aa0"))
	if _wants_meter():
		_meter(at+Vector2(30,-7))
	at.y += 30
	for peer in chat.speakers:
		if peer==0 or not chat.speaking(peer) or chat.speakers[peer].volume<0.01:
			continue
		if chat.settings.names:
			var strong: float = clampf((chat.speakers[peer].db+50.0)/45.0,0.1,1.0)
			for i in 3:
				draw_arc(at+Vector2(3,-5),4.0+i*4.5,-0.8,0.8,8,Color(GREEN,1.0 if strong>i*0.33 else 0.2),2.0)
			draw_string_outline(font,at+Vector2(24,0),chat.display_name(peer),HORIZONTAL_ALIGNMENT_LEFT,-1,16,5,Color(0,0,0,0.7))
			draw_string(font,at+Vector2(24,0),chat.display_name(peer),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
			at.y += 24
		if chat.settings.heads:
			_head(peer)


func _mic(at: Vector2, tint: Color) -> void:
	draw_circle(at,13,Color(0,0,0,0.5))
	draw_line(at+Vector2(0,-5),at+Vector2(0,0),tint,6.0)
	draw_circle(at+Vector2(0,-5),3,tint)
	draw_circle(at,3,tint)
	draw_arc(at,6,0,PI,10,tint,1.6)
	draw_line(at+Vector2(0,6),at+Vector2(0,9),tint,1.6)


## Balken von leise bis laut. Rechts vom Strich hört man dich im Haus.
func _meter(at: Vector2) -> void:
	var wide := 150.0
	var limit: float = clampf((chat.settings.noise_db+65.0)/60.0,0.0,1.0) if chat.settings.noise else 1.0
	var value := clampf((_level+65.0)/60.0,0.0,1.0)
	draw_rect(Rect2(at-Vector2(3,3),Vector2(wide+6,20)),Color(0,0,0,0.55))
	draw_rect(Rect2(at+Vector2(wide*limit,0),Vector2(wide*(1.0-limit),14)),Color(RED,0.22))
	for i in 25:
		var share := i/25.0
		if share<value:
			draw_rect(Rect2(at+Vector2(share*wide,0),Vector2(4.2,14)),RED if share>=limit else AMBER if share>limit-0.16 else GREEN)
	if chat.settings.noise:
		draw_line(at+Vector2(wide*limit,-4),at+Vector2(wide*limit,18),Color.WHITE,2.0)
	if chat.heard>0.0 and chat.sneaking():
		var font := ThemeDB.fallback_font
		draw_string_outline(font,at+Vector2(wide+12,12),"Zu laut!",HORIZONTAL_ALIGNMENT_LEFT,-1,16,5,Color(0,0,0,0.7))
		draw_string(font,at+Vector2(wide+12,12),"Zu laut!",HORIZONTAL_ALIGNMENT_LEFT,-1,16,RED)


func _head(peer: int) -> void:
	var body: Node3D = chat._body(peer)
	var camera := get_viewport().get_camera_3d()
	if not body or not camera or chat.world.vents.inside(body.global_position):
		return
	var spot := body.global_position+Vector3.UP*1.35
	var distance := camera.global_position.distance_to(spot)
	if camera.is_position_behind(spot) or distance>40.0 or distance<0.8 or chat.speakers[peer].goal>0.0:
		return
	_mic(camera.unproject_position(spot),GREEN)
