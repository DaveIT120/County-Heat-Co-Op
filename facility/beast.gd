extends Node3D
## Körper einer Kreatur: lädt facility/models/<Nummer>.glb und spielt deren Animationen. Verhalten: crew.gd.

const FOLDER := "res://facility/models/%s.glb"
## Drehung in Grad, falls ein Modell nicht nach +z schaut
const TURN := {}
## Höhe in Metern, falls ein Modell umgerechnet werden soll
const HEIGHT := {"250":2.36}

var dead := false
var _model: Node3D
var _player: AnimationPlayer
var _clips := {}
var _last := Vector3.INF
var _speed := 0.0
var _hit := 0.0
var _fall := 0.0
var _id := ""
var _pose := "idle"
var _was_still := false
var _size := 1.0
## 1 = außer sich oder enttarnt
var rage := 0.0


static func has_model(id: String) -> bool:
	return ResourceLoader.exists(FOLDER % id)


func build(id: String, size: Array) -> void:
	name = "Wesen"
	_id = id
	if has_model(id):
		_model = (load(FOLDER % id) as PackedScene).instantiate()
	else:
		# Nur für Tests: graue Kapsel
		var stand_in := MeshInstance3D.new()
		var shape := CapsuleMesh.new()
		shape.radius = size[0]
		shape.height = size[1]
		stand_in.mesh = shape
		stand_in.position.y = size[1]*0.5
		_model = Node3D.new()
		_model.add_child(stand_in)
	add_child(_model)
	_model.rotation_degrees.y = 180.0+float(TURN.get(id,0.0))
	if HEIGHT.has(id):
		var tall := _tall()
		if tall>0.01:
			_model.scale *= float(HEIGHT[id])/tall
	for part: GeometryInstance3D in _model.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 60.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id=="457":
		_set_on_fire()
	var players := _model.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		return
	_player = players[0]
	for clip: String in _player.get_animation_list():
		for word: String in ["idle","walk","run","attack","sit","death"]:
			if word in clip.to_lower() and not _clips.has(word):
				_clips[word] = clip
				_player.get_animation(clip).loop_mode = Animation.LOOP_NONE if word in ["attack","death"] else Animation.LOOP_LINEAR


func _tall() -> float:
	var top := 0.0
	for part: MeshInstance3D in _model.find_children("*","MeshInstance3D",true,false):
		var place := part.transform
		var up := part.get_parent()
		while up is Node3D and up!=_model:
			place = (up as Node3D).transform*place
			up = up.get_parent()
		top = maxf(top,(place*part.get_aabb()).end.y)
	return top


## 457: glühende Risse in der Haut, Flammen an den Knochen und ein Licht, das mitläuft
func _set_on_fire() -> void:
	var ember := ShaderMaterial.new()
	ember.shader = preload("res://facility/ember.gdshader")
	var flame := ShaderMaterial.new()
	flame.shader = preload("res://facility/flame.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9,1.0)
	quad.center_offset = Vector3(0,0.42,0)
	quad.custom_aabb = AABB(Vector3(-1,-0.5,-1),Vector3(2,2,2))
	for part: MeshInstance3D in _model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i) and part.mesh.surface_get_material(i).resource_name=="haut":
				part.set_surface_override_material(i,ember)
	for bones: Skeleton3D in _model.find_children("*","Skeleton3D",true,false):
		for spot: Array in [["kopf",0.62,Vector3(0,0.10,0)],["kopf",0.44,Vector3(0.05,0.02,-0.06)],["brust",0.85,Vector3(0,0.10,-0.05)],["brust",0.60,Vector3(0.14,0.12,0)],["brust",0.60,Vector3(-0.14,0.12,0)],["unter_l",0.42,Vector3.ZERO],["unter_r",0.42,Vector3.ZERO],["hand_l",0.34,Vector3.ZERO],["hand_r",0.34,Vector3.ZERO],["wurzel",0.55,Vector3.ZERO],["knie_l",0.36,Vector3.ZERO],["knie_r",0.36,Vector3.ZERO]]:
			if bones.find_bone(spot[0])<0:
				continue
			var hook := BoneAttachment3D.new()
			bones.add_child(hook)
			hook.bone_name = spot[0]
			var fire := MeshInstance3D.new()
			fire.mesh = quad
			fire.material_override = flame
			fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fire.visibility_range_end = 50.0
			fire.position = spot[2]
			fire.scale = Vector3.ONE*spot[1]
			hook.add_child(fire)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ff8a35")
	lamp.light_energy = 2.2
	lamp.omni_range = 7.0
	lamp.position.y = 1.3
	add_child(lamp)


## Wächst oder ist noch klein (perils.gd)
func swell(size: float, delta: float) -> void:
	if _size!=size:
		_size = move_toward(_size,size,delta*0.5)
		scale = Vector3.ONE*_size


## Ein Opfer im Eis: eine Haltung, sonst nichts
func freeze_at(share: float) -> void:
	if _player:
		_player.play(_clips.get("attack",_clips["idle"]))
		_player.seek(share*0.6,true)
		_player.pause()
		_player.active = false


## Für Bilder in der Enzyklopädie: stehen und atmen
func show_off() -> void:
	if _player:
		_player.play(_clips.get("run" if _id=="096" else "idle",_player.get_animation_list()[0]))
		_player.advance(0.4)
		if _id=="096":
			_player.pause()


func strike() -> void:
	_hit = 0.7


func _show(word: String) -> void:
	var clip: String = _clips.get(word,_clips.get("walk" if word=="run" else "idle",""))
	if clip!="" and _player.current_animation!=clip and not (word=="death" and _player.assigned_animation==clip):
		_player.play(clip,0.2)


## frozen: rührt sich gar nicht. sitting: kauert
func tick(delta: float, frozen: bool, sitting: bool) -> void:
	if not _last.is_finite():
		_last = global_position
	var moved := (global_position-_last).slide(Vector3.UP).length()
	_last = global_position
	_speed = lerpf(_speed,moved/maxf(delta,0.001),minf(1.0,delta*9.0))
	_hit = maxf(0.0,_hit-delta)
	if dead:
		if _clips.has("death"):
			_player.speed_scale = 1.0
			_show("death")
		else:
			_fall = minf(1.0,_fall+delta*1.6)
			_model.rotation.x = -PI*0.5*_fall*_fall
			_model.position.y = 0.15*_fall
		return
	if not _player:
		return
	if _id=="173":
		# Statue: Die vier Haltungen sind einzelne Clips. Gewechselt wird nur, solange keiner hinsieht.
		if not frozen and (_was_still or randf()<delta*2.0):
			_pose = ["idle","walk","run","sit"].pick_random() if _speed<6.0 else "run"
			_player.play(_clips["attack" if _hit>0.0 else _pose],0.0)
		_was_still = frozen
		return
	_player.speed_scale = 0.0 if frozen else 1.0
	if not frozen:
		_show("attack" if _hit>0.0 else "sit" if sitting else "run" if _speed>4.5 else "walk" if _speed>0.25 else "idle")
