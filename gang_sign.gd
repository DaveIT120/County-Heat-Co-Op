extends Control
## Totenkopf mit Zähler oben in der Mitte, solange man sich mit einer Bande anlegt: „1/14“, danach der Name des
## Bosses mit seinem Leben. In der Farbe der Bande. Nur für Spieler in der Nähe.

const REACH := 190.0
var world: Node3D
var _tick := 0.0
var _shown := {}
var _pop := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	_tick -= delta
	if _pop>0.0:
		_pop = maxf(0.0,_pop-delta*2.4)
		queue_redraw()
	if _tick>0.0:
		return
	_tick = 0.25
	var next := _current()
	if _shown.has("boss"):
		queue_redraw()
	if next!=_shown:
		if int(next.get("count",0))>int(_shown.get("count",0)) or next.get("boss","")!=_shown.get("boss",""):
			_pop = 1.0
		_shown = next
		queue_redraw()


func _current() -> Dictionary:
	if not world.in_game or world._active_panel!=null or world.gangs._show>=0.0:
		return {}
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	if not player or player.health<=0:
		return {}
	var here := Vector2(player.global_position.x,player.global_position.z)
	var best := {}
	var gap := REACH
	for area: Dictionary in world.gangs.areas:
		if not (area.phase=="boss" or area.phase=="held" and int(area.fallen)>0):
			continue
		var there := here.distance_to(area.center)
		if there<gap:
			gap = there
			best = area
	if best.is_empty():
		return {}
	var found := {"tint":Color(best.color),"title":best.title,"count":int(best.fallen),"all":int(best.fallen)+int(best.alive)}
	if best.phase=="boss" or int(best.alive)<=0:
		found.boss = str(best.boss.name)
	return found


func _draw() -> void:
	if _shown.is_empty():
		return
	var tint: Color = _shown.tint
	var area := get_viewport_rect().size
	var row := area.y*0.115
	if _shown.has("boss") and world.gangs.powers._bar.visible:
		# Name und Leben stehen schon da (boss_powers.gd), der Totenkopf kommt davor.
		var label: Label = world.gangs.powers._bar_name
		var long := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		_skull(Vector2(area.x*0.5-long*0.5-24.0,row-14.0),0.95*(1.0+0.3*_pop),tint)
		return
	var text: String = _shown.boss if _shown.has("boss") else "%d/%d" % [_shown.count,_shown.all]
	var big := 26 if _shown.has("boss") else 32
	var wide := _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,big).x
	var left := area.x*0.5-(wide+52.0)*0.5
	var grow := 1.0+0.22*_pop
	_skull(Vector2(left+20.0,row),1.35*grow,tint)
	var at := Vector2(left+52.0,row+11.0)
	draw_string_outline(_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,big,9,Color("#0b0b0dd0"))
	draw_string(_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,big,tint.lerp(Color.WHITE,0.35+0.5*_pop))
	var under := str(_shown.title)
	var narrow := _font.get_string_size(under,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	draw_string_outline(_font,Vector2(area.x*0.5-narrow*0.5,row+36.0),under,HORIZONTAL_ALIGNMENT_LEFT,-1,14,6,Color("#0b0b0dc0"))
	draw_string(_font,Vector2(area.x*0.5-narrow*0.5,row+36.0),under,HORIZONTAL_ALIGNMENT_LEFT,-1,14,tint)


func _skull(at: Vector2, scale_by: float, tint: Color) -> void:
	for pass_index in 2:
		var edge := 2.5 if pass_index==0 else 0.0
		var paint := Color("#0b0b0dd0") if pass_index==0 else tint
		for block: Rect2 in [Rect2(-11,-14,22,17),Rect2(-14,-10,28,10),Rect2(-7,2,14,9)]:
			draw_rect(Rect2(at+block.position*scale_by-Vector2.ONE*edge,block.size*scale_by+Vector2.ONE*edge*2.0),paint)
	var hole := Color("#0b0b0d")
	for block: Rect2 in [Rect2(-9,-6,7,7),Rect2(2,-6,7,7),Rect2(-1.5,1,3,4),Rect2(-3.5,7,1.6,4),Rect2(-0.8,7,1.6,4),Rect2(1.9,7,1.6,4)]:
		draw_rect(Rect2(at+block.position*scale_by,block.size*scale_by),hole)
