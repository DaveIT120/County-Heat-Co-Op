extends CanvasLayer
## Anzeige im Panzer: Zustand, Geschütz und Tasten; beim Zielen das runde Zielfernrohr mit Strichplatte.

const Bindings := preload("res://keybindings.gd")
var tank: Node3D
var _mask := ColorRect.new()
var _draw := Control.new()


func setup(owner_tank: Node3D) -> void:
	tank = owner_tank
	layer = 0
	_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://tank_sight.gdshader")
	_mask.material = skin
	add_child(_mask)
	_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_paint)
	add_child(_draw)


func _process(_delta: float) -> void:
	if visible:
		_mask.visible = tank._scoping
		if _mask.size.y>0.0:
			_mask.material.set_shader_parameter("aspect",_mask.size.x/_mask.size.y)
		_draw.queue_redraw()


func _paint() -> void:
	var size := _draw.size
	var font := ThemeDB.fallback_font
	if tank._scoping:
		_reticle(size,font)
	# Zustand links über der Gesundheit
	var at := Vector2(24,size.y*0.70)
	var hull: float = tank.condition.x/100.0
	_draw.draw_rect(Rect2(at,Vector2(236,64)),Color(0.05,0.07,0.08,0.78))
	_draw.draw_string(font,at+Vector2(12,22),"PANZER  %d %%" % ceili(hull*100.0),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#e8ece6"))
	_draw.draw_rect(Rect2(at+Vector2(12,30),Vector2(212,7)),Color(1,1,1,0.14))
	_draw.draw_rect(Rect2(at+Vector2(12,30),Vector2(212*hull,7)),Color("#7fdc9a") if hull>0.5 else Color("#ffc85a") if hull>0.25 else Color("#ff6a5a"))
	var ready: bool = tank.load_left<=0.0
	_draw.draw_string(font,at+Vector2(12,55),"Geschütz bereit" if ready else "Lädt nach  %.1f s" % tank.load_left,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#a9e6b8") if ready else Color("#ffc85a"))
	var me: int = multiplayer.get_unique_id()
	var tips := PackedStringArray()
	if tank.gunner()==me:
		tips.append("[%s] %s" % [Bindings.display_name(&"aim_weapon"),"Zurück" if tank._scoping else "Durchs Rohr zielen"])
		tips.append("[%s] Schießen" % Bindings.display_name(&"fire"))
	if tank.passenger_seat(me)>0 and tank.hatch_id in [0,me]:
		tips.append("[%s] %s" % [Bindings.display_name(&"reload"),"Nach innen setzen" if tank.hatch_id==me else "In die Luke steigen"])
	var text := "   ".join(tips)
	var wide := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	_draw.draw_string(font,Vector2((size.x-wide)*0.5,size.y*0.775),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(0.92,0.95,0.9,0.85))


## Dicker Zeiger von oben, feine Linie nach unten, Winkel in der Mitte, Entfernungsbogen links und rechts.
func _reticle(size: Vector2, font: Font) -> void:
	var mid := size*0.5
	var r := size.y*0.47
	var ink := Color(0.02,0.02,0.02,0.95)
	_draw.draw_colored_polygon(PackedVector2Array([mid+Vector2(-r*0.045,-r),mid+Vector2(r*0.045,-r),mid+Vector2(0,-r*0.64)]),ink)
	_draw.draw_line(mid+Vector2(0,r*0.05),mid+Vector2(0,r),ink,1.6)
	for i in range(-3,4):
		var tall := r*(0.050 if i==0 else 0.028)
		var foot := mid+Vector2(i*r*0.055,0)
		_draw.draw_polyline(PackedVector2Array([foot+Vector2(-tall*0.6,tall),foot,foot+Vector2(tall*0.6,tall)]),ink,2.0 if i==0 else 1.5,true)
	for i in 61:
		var turn := lerpf(-PI*0.5,PI*0.62,i/60.0)
		var big := i%10==0
		for side: float in [-1.0,1.0]:
			var way := Vector2(cos(turn)*side,sin(turn))
			_draw.draw_circle(mid+way*r*0.52,2.6 if big else 1.4,ink)
			if big and i>0 and (side>0.0 or i<60):
				var word := str(i/2)
				var box := font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,14)
				_draw.draw_string(font,mid+way*r*0.585+Vector2(-box.x*0.5,5),word,HORIZONTAL_ALIGNMENT_LEFT,-1,14,ink)
	# Messwerte im Schwarzen links oben
	var gap := "—"
	var space: PhysicsDirectSpaceState3D = tank.get_world_3d().direct_space_state
	var from: Vector3 = tank.sight_transform().origin
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from-tank._barrel.global_basis.z*400.0,1|16,[tank.get_rid()]))
	if not hit.is_empty():
		gap = "%d m" % roundi(from.distance_to(hit.position))
	var x := maxf(24.0,mid.x-r-150.0)
	for row in [["TEMPO  %d km/h" % roundi(absf(tank.speed)*3.6),0],["ENTF.  "+gap,1],["TURM  %d°" % (posmod(roundi(-rad_to_deg(tank.look)),360)),2]]:
		_draw.draw_string(font,Vector2(x,size.y*0.40+int(row[1])*22.0),row[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#d8ded2"))
