extends Button
## Großer Menüknopf: Symbol links, Titel und eine Zeile dazu. Die Symbole sind gezeichnet.

const INK := Color("#f4efe2")
const HOT := Color("#ff9a3c")

var icon_id := &"play"
var caption := ""
var detail := ""
var danger := false
var _glow := 0.0


static func make(id: StringName, title: String, text: String, action: Callable, risky := false) -> Button:
	var button: Button = load("res://menu_button.gd").new()
	button.icon_id = id
	button.caption = title
	button.detail = text
	button.danger = risky
	button.pressed.connect(action)
	return button


func _ready() -> void:
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x,460),maxf(custom_minimum_size.y,58))
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())


func _process(delta: float) -> void:
	var goal := 1.0 if (is_hovered() or has_focus()) and not disabled else 0.0
	if not is_equal_approx(_glow,goal):
		_glow = move_toward(_glow,goal,delta*7.0)
		queue_redraw()


func _draw() -> void:
	var accent := Color("#ff5a4a") if danger else HOT
	var fade := 0.38 if disabled else 1.0
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#1b282c").lerp(accent.darkened(0.62),_glow*0.75)
	plate.bg_color.a = 0.94
	plate.set_corner_radius_all(9)
	plate.border_color = Color(accent,0.25+0.75*_glow)
	plate.border_width_left = 5
	draw_style_box(plate,Rect2(Vector2.ZERO,size))
	var middle := Vector2(38+_glow*3.0,size.y*0.5)
	draw_circle(middle,20.0,Color(accent,(0.16+0.24*_glow)*fade),true,-1,true)
	_symbol(middle,Color(INK.lerp(accent,0.25+0.4*_glow),fade))
	var font := get_theme_font("font")
	var x := 74.0+_glow*3.0
	var has_text := not detail.is_empty()
	draw_string(font,Vector2(x,size.y*0.5+(-2.0 if has_text else 7.0)),caption,HORIZONTAL_ALIGNMENT_LEFT,size.x-x-14,20,Color(INK,fade))
	if has_text:
		draw_string(font,Vector2(x,size.y*0.5+16.0),detail,HORIZONTAL_ALIGNMENT_LEFT,size.x-x-14,13,Color("#9fb0b3",fade))


func _symbol(at: Vector2, tint: Color) -> void:
	match icon_id:
		&"play": draw_colored_polygon(PackedVector2Array([at+Vector2(-6,-10),at+Vector2(11,0),at+Vector2(-6,10)]),tint)
		&"new":
			draw_rect(Rect2(at-Vector2(10,2),Vector2(20,4)),tint)
			draw_rect(Rect2(at-Vector2(2,10),Vector2(4,20)),tint)
		&"crew":
			for side in [-1,1]:
				draw_circle(at+Vector2(side*6,-5),4.6,tint,true,-1,true)
				draw_arc(at+Vector2(side*6,11),8.0,PI,TAU,16,tint,3.4,true)
		&"person":
			draw_circle(at+Vector2(0,-5),5.4,tint,true,-1,true)
			draw_arc(at+Vector2(0,13),10.0,PI,TAU,18,tint,4.0,true)
		&"gear":
			draw_arc(at,6.4,0,TAU,24,tint,4.0,true)
			for i in 8:
				var way := Vector2.from_angle(i*TAU/8.0)
				draw_line(at+way*7.0,at+way*12.0,tint,4.2,true)
		&"save":
			draw_rect(Rect2(at-Vector2(10,10),Vector2(20,20)),tint,false,2.4)
			draw_rect(Rect2(at+Vector2(-5,-10),Vector2(10,7)),tint)
			draw_rect(Rect2(at+Vector2(-6,2),Vector2(12,8)),tint)
		&"car":
			draw_colored_polygon(PackedVector2Array([at+Vector2(-13,4),at+Vector2(-12,-1),at+Vector2(-7,-2),at+Vector2(-3,-8),at+Vector2(5,-8),at+Vector2(9,-2),at+Vector2(13,0),at+Vector2(13,5),at+Vector2(-13,5)]),tint)
			for x in [-7,7]:
				draw_circle(at+Vector2(x,6),4.2,Color("#1b282c"),true,-1,true)
				draw_circle(at+Vector2(x,6),2.9,tint,true,-1,true)
		&"home":
			draw_colored_polygon(PackedVector2Array([at+Vector2(-12,0),at+Vector2(0,-11),at+Vector2(12,0)]),tint)
			draw_rect(Rect2(at+Vector2(-8,0),Vector2(5,10)),tint)
			draw_rect(Rect2(at+Vector2(3,0),Vector2(5,10)),tint)
			draw_rect(Rect2(at+Vector2(-8,0),Vector2(16,3)),tint)
		&"exit":
			draw_polyline(PackedVector2Array([at+Vector2(1,-10),at+Vector2(-10,-10),at+Vector2(-10,10),at+Vector2(1,10)]),tint,3.0,true)
			draw_line(at+Vector2(-3,0),at+Vector2(11,0),tint,3.0,true)
			draw_polyline(PackedVector2Array([at+Vector2(6,-5),at+Vector2(11,0),at+Vector2(6,5)]),tint,3.0,true)
