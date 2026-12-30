extends RefCounted

const SHAPES := {
	"owned_home":[[Vector2(-7,-1),Vector2(0,-7),Vector2(7,-1)],[Vector2(-5,-2),Vector2(-5,6),Vector2(5,6),Vector2(5,-2)],[Vector2(-2,6),Vector2(-2,1),Vector2(2,1),Vector2(2,6)]],
	"delivery":[[Vector2(-6,4),Vector2(-6,-4),Vector2(2,-4),Vector2(6,0),Vector2(6,4),Vector2(-6,4)],[Vector2(-3,4),Vector2(-3,6)],[Vector2(3,4),Vector2(3,6)]],
	"heist_central":[[Vector2(0,-6),Vector2(4,-4.5),Vector2(6,0),Vector2(4.5,4),Vector2(0,6),Vector2(-4.5,4),Vector2(-6,0),Vector2(-4,-4.5),Vector2(0,-6)],[Vector2(0,-3.8),Vector2(0,0),Vector2(3,1.3)]],
	"military_base":[[Vector2(0,-6),Vector2(0,6)],[Vector2(-6,1),Vector2(0,-2),Vector2(6,1)],[Vector2(-3,5),Vector2(0,3),Vector2(3,5)]],
	"stash":[[Vector2(-6,5),Vector2(-6,-1),Vector2(0,-6),Vector2(6,-1),Vector2(6,5),Vector2(-6,5)],[Vector2(-2,0),Vector2(2,0),Vector2(2,3),Vector2(-2,3),Vector2(-2,0)],[Vector2(-1,0),Vector2(-1,-1.5),Vector2(1,-1.5),Vector2(1,0)]],
	"guns":[[Vector2(-6,-4),Vector2(6,-4),Vector2(6,-1),Vector2(1,-1),Vector2(0,5),Vector2(-4,5),Vector2(-3,0),Vector2(-6,0),Vector2(-6,-4)]],
	"clothing":[[Vector2(-3,-5),Vector2(-7,-2),Vector2(-5,1),Vector2(-3,0),Vector2(-3,6),Vector2(3,6),Vector2(3,0),Vector2(5,1),Vector2(7,-2),Vector2(3,-5),Vector2(0,-3),Vector2(-3,-5)]],
	"firehouse":[[Vector2(0,-7),Vector2(4,-2),Vector2(5,2),Vector2(3,6),Vector2(-3,6),Vector2(-5,2),Vector2(-3,-1),Vector2(-1,1),Vector2(0,-7)],[Vector2(0,1),Vector2(2,3),Vector2(0,6),Vector2(-2,3),Vector2(0,1)]],
	"hospital":[[Vector2(-2,-6),Vector2(2,-6),Vector2(2,-2),Vector2(6,-2),Vector2(6,2),Vector2(2,2),Vector2(2,6),Vector2(-2,6),Vector2(-2,2),Vector2(-6,2),Vector2(-6,-2),Vector2(-2,-2),Vector2(-2,-6)]],
	"jeweler":[[Vector2(-6,-2),Vector2(-3,-5),Vector2(3,-5),Vector2(6,-2),Vector2(0,5),Vector2(-6,-2),Vector2(6,-2)]],
	"bank":[[Vector2(-6,-2),Vector2(0,-6),Vector2(6,-2),Vector2(-6,-2)],[Vector2(-6,5),Vector2(6,5)],[Vector2(-4,-1),Vector2(-4,4)],[Vector2(0,-1),Vector2(0,4)],[Vector2(4,-1),Vector2(4,4)]],
	"police":[[Vector2(-5,-4),Vector2(-4,2),Vector2(0,6),Vector2(4,2),Vector2(5,-4),Vector2(0,-6),Vector2(-5,-4)],[Vector2(-2,0),Vector2(2,0)],[Vector2(0,-2),Vector2(0,2)]],
	"parking":[[Vector2(-3,5),Vector2(-3,-5),Vector2(3,-5),Vector2(3,0),Vector2(-3,0)]],
	"fuel":[[Vector2(-5,5),Vector2(-5,-6),Vector2(0,-6),Vector2(0,5),Vector2(-5,5)],[Vector2(-5,-2),Vector2(0,-2),Vector2(3,1),Vector2(3,4),Vector2(5,4),Vector2(5,-2),Vector2(3,-4)]],
	"cafe":[[Vector2(-5,-3),Vector2(3,-3),Vector2(2,3),Vector2(-3,3),Vector2(-5,-3)],[Vector2(3,-3),Vector2(6,-3),Vector2(5,1),Vector2(3,1)],[Vector2(-6,5),Vector2(5,5)]],
	"market":[[Vector2(-6,-5),Vector2(-4,-5),Vector2(-2,2),Vector2(4,2),Vector2(6,-3),Vector2(-3,-3)],[Vector2(-2,5),Vector2(-1,5)],[Vector2(3,5),Vector2(4,5)]],
	"garage":[[Vector2(-6,5),Vector2(-6,-1),Vector2(0,-5),Vector2(6,-1),Vector2(6,5),Vector2(-6,5)],[Vector2(-3,5),Vector2(-3,-1),Vector2(3,-1),Vector2(3,5)]],
	"hotel":[[Vector2(-6,4),Vector2(-6,-4),Vector2(-6,1),Vector2(6,1),Vector2(6,4),Vector2(6,-2),Vector2(-6,-2)]],
	"dealer":[[Vector2(-7,3),Vector2(-7,0),Vector2(-4,-1),Vector2(-2,-4.5),Vector2(3,-4.5),Vector2(5,-1),Vector2(7,0),Vector2(7,3),Vector2(5.6,3)],[Vector2(-5.6,3),Vector2(-7,3)],[Vector2(-2,3),Vector2(2,3)],[Vector2(-4,-1),Vector2(5,-1)],[Vector2(0.5,-4.5),Vector2(0.5,-1)],[Vector2(-5.6,3),Vector2(-4.9,1.6),Vector2(-2.7,1.6),Vector2(-2,3),Vector2(-2.7,4.6),Vector2(-4.9,4.6),Vector2(-5.6,3)],[Vector2(2,3),Vector2(2.7,1.6),Vector2(4.9,1.6),Vector2(5.6,3),Vector2(4.9,4.6),Vector2(2.7,4.6),Vector2(2,3)]],
	"casino":[[Vector2(0,-6.5),Vector2(2.6,-3.2),Vector2(5.6,0),Vector2(5.4,2.6),Vector2(3.2,3.6),Vector2(0.7,2.2),Vector2(2,6),Vector2(-2,6),Vector2(-0.7,2.2),Vector2(-3.2,3.6),Vector2(-5.4,2.6),Vector2(-5.6,0),Vector2(-2.6,-3.2),Vector2(0,-6.5)]],
	"mod_garage":[[Vector2(-1,6),Vector2(-1,-1),Vector2(0,-2.6),Vector2(3,-2.6),Vector2(4,-1),Vector2(4,6),Vector2(-1,6)],[Vector2(-1,1.2),Vector2(4,1.2)],[Vector2(0.6,-2.6),Vector2(0.6,-5),Vector2(2.4,-5),Vector2(2.4,-2.6)],[Vector2(-1.4,-4.4),Vector2(-3,-4.4)],[Vector2(-1.4,-5.4),Vector2(-4.6,-6.6)],[Vector2(-1.4,-3.4),Vector2(-4.6,-2.2)]],
	"black_market":[[Vector2(-6,3),Vector2(-6,-3),Vector2(2,-3),Vector2(6,0),Vector2(6,3),Vector2(-6,3)],[Vector2(-3,3),Vector2(-3,5)],[Vector2(3,3),Vector2(3,5)]],
}


static func draw(canvas: Control, center: Vector2, kind: String, tint: Color, scale_factor := 1.0) -> void:
	for segment in SHAPES.get(kind,[]):
		var line := PackedVector2Array()
		for point: Vector2 in segment:
			line.append(center+point*scale_factor)
		canvas.draw_polyline(line,tint,1.35,true)


static func draw_stop(canvas: CanvasItem, at: Vector2, size: float = 1.0) -> void:
	var green := Color("#277646")
	canvas.draw_circle(at,8.0*size,green,true,-1,true)
	canvas.draw_circle(at,6.3*size,Color("#f4dd52"),true,-1,true)
	var x := Vector2(2.55,0)*size
	var y := Vector2(0,3.35)*size
	for sign_x in [-1,1]:
		var edge := at+x*float(sign_x)
		canvas.draw_line(edge-y,edge+y,green,maxf(1.0,size*1.6),true)
	canvas.draw_line(at-x,at+x,green,maxf(1.0,size*1.5),true)
