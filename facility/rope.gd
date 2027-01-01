extends Node3D
## Festgenommen: Die Wache führt einen am Seil zum Ausgang (aims.gd). Ein paar Schritte Spiel hat man, dann zieht es.
## Springen, immer wieder und schnell, reißt einen los. Der Host weiß, wer an wem hängt; gezogen wird jeder bei sich selbst.

const Sounds := preload("res://field_audio.gd")
const Bindings := preload("res://keybindings.gd")
const SLACK := 3.1
const PULL := 6.2

var world: Node3D
var facility: Node3D
## Nummer des Mitspielers (oder minus Nummer des Häftlings) -> Nummer der Wache
var tied := {}
var _count := {}
var _safe := {}
var _need := 0
var _fight := 0.0
var _stuck := 0.0
var _asked := 0.0
var _mesh := ImmediateMesh.new()
var _box: Control


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	facility = home
	name = "Seil"
	var line := MeshInstance3D.new()
	line.mesh = _mesh
	line.top_level = true
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hemp := StandardMaterial3D.new()
	hemp.albedo_color = Color("#b39a68")
	hemp.roughness = 1.0
	hemp.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.material_override = hemp
	add_child(line)
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.draw.connect(_draw_box)
	_box.hide()
	layer.add_child(_box)


func reset_session() -> void:
	tied.clear()
	_count.clear()
	_safe.clear()
	_let_me_go()


func holds(peer: int) -> bool:
	return tied.has(peer)


## Gerade losgerissen: Ein paar Sekunden Vorsprung gibt es.
func slipped(peer: int) -> bool:
	return world.clock.seconds()<float(_safe.get(peer,0.0))


## Nur der Host. key: Mitspieler oder minus Häftling, guard 0 löst das Seil.
func tie(key: int, guard: int) -> void:
	if int(tied.get(key,0))==guard:
		return
	if guard!=0 and key>0:
		_count[key] = int(_count.get(key,0))+1
	facility.tell(&"_rope",[key,guard,int(_count.get(key,1))])


func of(guard: int) -> Array:
	return tied.keys().filter(func(key): return key>0 and tied[key]==guard)


func receive(key: int, guard: int, count: int) -> void:
	if guard==0:
		tied.erase(key)
	else:
		tied[key] = guard
	if key!=multiplayer.get_unique_id():
		return
	if guard==0:
		_let_me_go()
		return
	# Beim ersten Mal reichen gut drei Sekunden, jedes weitere Mal sitzt der Knoten fester.
	_need = 13+5*mini(count,6)
	_fight = 0.0
	_stuck = 0.0
	_box.show()


func _let_me_go() -> void:
	_need = 0
	_fight = 0.0
	if _box:
		_box.hide()


func _input(event: InputEvent) -> void:
	if _need<=0 or not event.is_action_pressed("jump") or event.is_echo():
		return
	press()
	get_viewport().set_input_as_handled()


func press() -> void:
	_fight += 1.0
	if _fight>=float(_need) and Time.get_ticks_msec()*0.001>_asked:
		_asked = Time.get_ticks_msec()*0.001+0.5
		facility._to_host(&"_ask_loose",[])


## Host: losgerissen. Die Wache stolpert kurz.
func loosen(peer: int) -> void:
	if not tied.has(peer):
		return
	var guard: Dictionary = world.extras.all.get(int(tied[peer]),{})
	tie(peer,0)
	_safe[peer] = world.clock.seconds()+4.0
	if not guard.is_empty() and is_instance_valid(guard.actor):
		guard.data.dazed = world.clock.seconds()+1.6
		var player: Node3D = world.players.get_node_or_null(str(peer))
		if player:
			world.shove._reel(world.get_path_to(guard.actor),player.global_position.direction_to(guard.actor.global_position).slide(Vector3.UP).normalized()*4.0,0.9)
			if not multiplayer.get_peers().is_empty():
				world.shove._reel.rpc(world.get_path_to(guard.actor),player.global_position.direction_to(guard.actor.global_position).slide(Vector3.UP).normalized()*4.0,0.9)
	facility.effect(peer,"text:LOSGERISSEN. LAUF!",2.0)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and not tied.is_empty():
		for key: int in tied.keys():
			var guard: Dictionary = world.extras.all.get(int(tied[key]),{})
			var gone: bool = guard.is_empty() or not is_instance_valid(guard.actor) or guard.actor.health<=0
			if key>0:
				var player := world.players.get_node_or_null(str(key)) as CharacterBody3D
				gone = gone or not player or player.health<=0 or facility.level_at(player.global_position)==0
				if not gone and Engine.get_physics_frames()%15==0:
					_hold_doors(player.global_position)
			else:
				var other: Dictionary = world.extras.all.get(-key,{})
				gone = gone or other.is_empty() or not is_instance_valid(other.actor) or other.actor.health<=0 or not other.data.has("captive")
			if gone:
				tie(key,0)
	if _need<=0:
		return
	_fight = maxf(0.0,_fight-delta*2.2)
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	var guard: Dictionary = world.extras.all.get(int(tied.get(multiplayer.get_unique_id(),0)),{})
	if not me or guard.is_empty() or not is_instance_valid(guard.actor):
		return
	# Die Leertaste reißt am Seil, gesprungen wird nicht, und die Hände sind zu
	me.leaving_stool = true
	if me.gear.equipped:
		me.gear.set_equipped(false)
	if me.tumbling():
		return
	var way: Vector3 = (guard.actor.global_position-me.global_position).slide(Vector3.UP)
	if way.length()<=SLACK:
		_stuck = 0.0
		return
	var before := me.global_position
	var pull := way.normalized()
	if not facility.crew._clear(me.global_position,guard.actor.global_position+Vector3.UP*0.9) or _stuck>0.15:
		# Um die Ecke: dem Gang nach statt gegen die Wand
		var there: Object = facility.plan(1)
		for step: Vector3 in there.path(me.global_position,guard.actor.global_position):
			var part := (step-me.global_position).slide(Vector3.UP)
			if part.length()>0.7:
				pull = part.normalized()
				break
	var bump := me.move_and_collide(pull*minf(way.length()-SLACK,PULL*delta*clampf((way.length()-SLACK)*2.0,0.4,1.6)))
	if bump:
		me.move_and_collide(bump.get_remainder().slide(bump.get_normal()))
	_stuck = _stuck+delta if way.length()>SLACK+3.5 and me.global_position.distance_to(before)<0.02 else 0.0
	if _stuck>5.0 or way.length()>18.0:
		# Hängt irgendwo fest: Das Seil reißt
		_stuck = 0.0
		facility._to_host(&"_ask_loose",[])


## Türen fallen dem Letzten am Seil nicht vor der Nase zu.
func _hold_doors(at: Vector3) -> void:
	var there: Object = facility.plan(1)
	var middle: Vector2i = there.cell_of(at)
	for x in range(-1,2):
		for y in range(-1,2):
			var id: int = there.door_at.get(middle+Vector2i(x,y),-1)
			if id>=0 and there.doors[id].kind!="halt" and not facility.is_open(1,id):
				facility.open_door(1,id,"")
				facility.shut_later(1,id)


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	if tied.is_empty():
		return
	var view := get_viewport().get_camera_3d()
	if not view:
		return
	if _need>0:
		_box.queue_redraw()
	var drawn := false
	for key: int in tied:
		var guard: Dictionary = world.extras.all.get(int(tied[key]),{})
		if guard.is_empty() or not is_instance_valid(guard.actor):
			continue
		var from: Vector3 = guard.actor.to_global(Vector3(0.22,0.98,-0.28))
		var to := Vector3.INF
		if key>0:
			var player := world.players.get_node_or_null(str(key)) as CharacterBody3D
			if player:
				to = player.global_position+Vector3.UP*0.08+(from-player.global_position).slide(Vector3.UP).normalized()*0.32
		else:
			var other: Dictionary = world.extras.all.get(-key,{})
			if not other.is_empty() and is_instance_valid(other.actor):
				to = other.actor.global_position+Vector3.UP*1.0
		if not to.is_finite() or view.global_position.distance_to(from)>45.0:
			continue
		if not drawn:
			_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			drawn = true
		var sag := clampf((SLACK+0.4-from.distance_to(to))*0.35,0.02,0.75)
		var last := from
		for k in range(1,11):
			var share := k/10.0
			var at := from.lerp(to,share)-Vector3.UP*sag*sin(PI*share)
			var side := (at-last).cross(view.global_position-at).normalized()*0.013
			for corner: Vector3 in [last-side,last+side,at+side,last-side,at+side,at-side]:
				_mesh.surface_set_normal(Vector3.UP)
				_mesh.surface_add_vertex(corner)
			last = at
	if drawn:
		_mesh.surface_end()


func _draw_box() -> void:
	var font := ThemeDB.fallback_font
	var box := Rect2(Vector2(_box.size.x*0.5-190,_box.size.y*0.66),Vector2(380,104))
	_box.draw_rect(box,Color(0.10,0.07,0.04,0.74))
	_box.draw_rect(box,Color("#d8b068"),false,1.5)
	_box.draw_string(font,box.position+Vector2(0,26),"Festgenommen. Reiß dich los!",HORIZONTAL_ALIGNMENT_CENTER,380,18,Color("#ffeccb"))
	var key := Bindings.display_name(&"jump")
	var down := Time.get_ticks_msec()%240<120
	var wide := font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+34.0
	var cap := Rect2(box.position+Vector2(190-wide*0.5,38+(3 if down else 0)),Vector2(wide,30))
	_box.draw_rect(cap,Color("#d8b068") if down else Color("#fff6e4"))
	_box.draw_string(font,cap.position+Vector2(0,21),key,HORIZONTAL_ALIGNMENT_CENTER,wide,17,Color("#2a1c0c"))
	var bar := Rect2(box.position+Vector2(20,82),Vector2(340,12))
	_box.draw_rect(bar,Color(0,0,0,0.6))
	_box.draw_rect(Rect2(bar.position,Vector2(340.0*clampf(_fight/maxf(1.0,_need),0.0,1.0),12)),Color("#d8b068"))
