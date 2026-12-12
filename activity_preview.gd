extends Control

var action := ""
var progress := 0.0
const STEEL := Color("#a7c0c8")
const WOOD := Color("#987459")
const SIGNAL := Color("#ea6a54")


func _ready() -> void:
	custom_minimum_size = Vector2(280,88)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#121d24"))
	var at := size*0.5
	match action:
		"wire":
			draw_rect(Rect2(at+Vector2(-67,-24),Vector2(44,48)),Color("#37505c"))
			draw_rect(Rect2(at+Vector2(25,-24),Vector2(43,48)),Color("#37505c"))
			var gap := 9.0*smoothstep(0.61,0.78,progress)
			draw_line(at+Vector2(-24,0),at-Vector2(gap,0),SIGNAL,4,true)
			draw_line(at+Vector2(gap,0),at+Vector2(26,0),SIGNAL,4,true)
			for side in [-1,1]:
				draw_line(at+Vector2(5,-3),at+Vector2(side*(15-12*progress),27),STEEL,4,true)
		"closet","cabinet","drawer","safe","vent":
			var frame := Rect2(at+Vector2(-42,-33),Vector2(84,66))
			draw_rect(frame,STEEL if action not in ["closet","cabinet","drawer"] else WOOD,false,3)
			draw_rect(frame.grow(-5),Color("#28323b"))
			var opening := 1.0-smoothstep(0.28,1.0,progress)*0.81
			draw_rect(Rect2(frame.position+Vector2.ONE*4,Vector2((frame.size.x-8)*opening,frame.size.y-8)),STEEL if action not in ["closet","cabinet","drawer"] else WOOD)
			draw_circle(frame.position+Vector2(4+(frame.size.x-16)*opening,frame.size.y*0.5),4,Color("#263139"))
		_:
			draw_rect(Rect2(at+Vector2(4,-25),Vector2(49,50)),STEEL)
			draw_circle(at+Vector2(25,0),9,Color("#182329"))
			var tool := at+Vector2(lerpf(-53,7,smoothstep(0.0,0.55,progress)),sin(progress*TAU*3.0)*3.0)
			draw_polyline(PackedVector2Array([tool-Vector2(28,0),tool+Vector2(14,0),tool+Vector2(18,-4)]),Color("#f4ce79"),3,true)
