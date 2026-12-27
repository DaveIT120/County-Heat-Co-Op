extends Control
## Hintergrund des Hauptmenüs: Abendhimmel, Skyline mit Fenstern und Autos, die unten vorbeifahren.

var _time := 0.0
var _towers: Array = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	for layer in 3:
		var x := -40.0
		while x<2100.0:
			var wide := rng.randf_range(46,120)
			var tall := rng.randf_range(0.12,0.38)*(1.0-layer*0.20)
			var lights := []
			for i in 14:
				lights.append([rng.randf(),rng.randf(),rng.randf()*20.0])
			_towers.append([layer,x,wide,tall,lights])
			x += wide+rng.randf_range(-6,16)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	const SKY := ["#141024","#2b1738","#5a2142","#a83a3e","#e8743b","#f7b04f"]
	for i in 60:
		var share := i/59.0*(SKY.size()-1)
		var low := mini(int(share),SKY.size()-2)
		draw_rect(Rect2(0,i*h*0.72/60.0,w,h*0.72/60.0+1),Color(SKY[low]).lerp(Color(SKY[low+1]),share-low))
	var sun := Vector2(w*0.5,h*0.60)
	draw_circle(sun,h*0.17,Color("#ffd27a"),true,-1,true)
	for i in 5:
		draw_rect(Rect2(0,sun.y+h*0.015+i*h*0.030,w,2.0+i*1.8),Color(SKY[4]))
	const SHADE := ["#6a2c46","#3a1b36","#170f1f"]
	for tower in _towers:
		var layer: int = tower[0]
		var base := h*(0.72+layer*0.045)
		var box := Rect2(tower[1],base-tower[3]*h,tower[2],tower[3]*h+h*0.2)
		if box.position.x>w:
			continue
		draw_rect(box,Color(SHADE[layer]))
		if layer>0:
			for light in tower[4]:
				if sin(_time*0.3+light[2])>-0.55:
					draw_rect(Rect2(box.position+Vector2(6+light[0]*(box.size.x-16),8+light[1]*(tower[3]*h-14)),Vector2(4,6)),Color("#ffcf70",0.35+0.3*layer))
	draw_rect(Rect2(0,h*0.86,w,h*0.14),Color("#0e0c14"))
	draw_rect(Rect2(0,h*0.86,w,3),Color("#3a2f3c"))
	for i in 24:
		draw_rect(Rect2(fposmod(i*96.0,w+96.0)-48,h*0.93,48,4),Color("#c9a24b",0.55))
	for i in 4:
		var way := 1.0 if i%2==0 else -1.0
		var x := fposmod(_time*(150.0+i*37.0)*way+i*530.0,w+320.0)-160.0
		var y := h*(0.905 if way<0 else 0.955)
		var tint := Color(["#d02027","#25c2c7","#f9c22e","#9b4de0"][i])
		draw_colored_polygon(PackedVector2Array([Vector2(x-46,y),Vector2(x-42*way*way,y-12),Vector2(x-22,y-14),Vector2(x-12,y-27),Vector2(x+18,y-27),Vector2(x+28,y-14),Vector2(x+46,y-11),Vector2(x+46,y)]),tint.darkened(0.25))
		for wheel in [-26,27]:
			draw_circle(Vector2(x+wheel,y),8,Color("#050506"))
		var front := x+46*way
		draw_colored_polygon(PackedVector2Array([Vector2(front,y-9),Vector2(front+130*way,y-20),Vector2(front+130*way,y+8)]),Color(1,0.93,0.7,0.13))
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.03,0.02,0.05,0.30))
