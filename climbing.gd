extends Node3D
## Klettern an allem Senkrechten: Leitern und Schächte auf Grundstücken, Regenrohre an Häusern. Man hängt an einer Linie
## vom Fuß bis oben; W und S bewegen, Springen lässt los. Rechnet nur der eigene Rechner, die anderen sehen den Ort.

const ActionBox := preload("res://action_box.gd")
const Bindings := preload("res://keybindings.gd")
const Sounds := preload("res://field_audio.gd")
const SPEED := 2.3
const BODY := 0.93

var world: Node3D
## {"base", "high", "out", "gap", "kind", "at" (erklommene Höhe), "yaw"}
var act := {}
var _prompt: ActionBox
var _hand := 0.0


func setup(owner: Node3D) -> void:
	world = owner
	name = "Climbing"
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_prompt = ActionBox.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -240.0
	_prompt.offset_right = 240.0
	_prompt.offset_top = -142.0


func reset_session() -> void:
	act = {}
	_prompt.show_text("")


func acting(peer: int) -> bool:
	return not act.is_empty() and peer==multiplayer.get_unique_id()


## Alles, woran man in der Nähe hochkommt.
func _lines(at: Vector3) -> Array:
	var list: Array = world.plots.climbs(at)
	if world.get("pipes"):
		list.append_array(world.pipes.climbs(at))
	return list


func offers(player: CharacterBody3D) -> Array:
	if not act.is_empty() or player.car_pose>0.03 or player.prone>0.5 and not world.plots.holds(player.global_position):
		return []
	var feet := player.global_position-Vector3.UP*BODY
	for line: Dictionary in _lines(player.global_position):
		var side := Vector2(feet.x-line.base.x,feet.z-line.base.z).length()
		if side<float(line.get("reach",1.15)) and feet.y>line.base.y-0.8 and feet.y<line.base.y+line.high-0.6:
			return [{"id":"up","text":"%s hochklettern" % line.title,"sign":"up"}]
		if side<1.5 and absf(feet.y-line.base.y-line.high)<0.8:
			return [{"id":"down","text":"%s runterklettern" % line.title,"sign":"down"}]
	return []


func start(player: CharacterBody3D, way: String) -> void:
	var feet := player.global_position-Vector3.UP*BODY
	var best := {}
	var gap := 2.0
	for line: Dictionary in _lines(player.global_position):
		var side := Vector2(feet.x-line.base.x,feet.z-line.base.z).length()
		if side<gap and feet.y>line.base.y-1.0 and feet.y<line.base.y+line.high+1.0:
			gap = side
			best = line
	if best.is_empty():
		return
	act = best
	act.at = clampf(feet.y-best.base.y,0.0,best.high-0.9) if way=="up" else best.high-1.0
	act.t = 0.0
	act.from = player.global_position
	player.gear.empty_hands()


func drive(player: CharacterBody3D, delta: float) -> void:
	player.velocity = Vector3.ZERO
	if player.health<=0 or player.is_downed():
		_stop(player)
		return
	act.t += delta
	var push := 0.0
	if player.input_enabled or player.map_movement:
		push = Input.get_axis("move_back","move_forward")
		if act.t>0.25 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch")):
			_let_go(player)
			return
	act.at += push*SPEED*delta
	if act.at<0.0:
		_stop(player)
		return
	if act.at>act.high-0.35:
		_over(player)
		return
	_hand += absf(push)*delta*SPEED
	if _hand>0.75:
		_hand = 0.0
		Sounds.play_at(self,&"cloth",player.global_position,8.0,-22.0,1.3)
	var goal: Vector3 = act.base+Vector3.UP*(act.at+BODY)+act.out*float(act.gap)
	player.global_position = act.from.lerp(goal,smoothstep(0.0,1.0,minf(1.0,act.t/0.35))) if act.t<0.35 else goal
	if act.t<0.4:
		player._view_yaw = lerp_angle(player._view_yaw,atan2(act.out.x,act.out.z),1.0-exp(-14.0*delta))
	player.rotation.y = lerp_angle(player.rotation.y,atan2(act.out.x,act.out.z),1.0-exp(-10.0*delta))
	player._posture = player._posture.move_toward(Vector2.ZERO,delta*4.0)
	player.prone = move_toward(player.prone,0.0,delta*4.0)
	player._sync_cameras()
	player._render_and_sync(delta,Vector2(0,-absf(push)*1.6),true,0.0)
	_prompt.show_text("[%s/%s] Klettern     [%s] Loslassen" % [Bindings.display_name(&"move_forward"),Bindings.display_name(&"move_back"),Bindings.display_name(&"jump")])


func _stop(player: CharacterBody3D) -> void:
	act = {}
	_prompt.show_text("")
	player.velocity = Vector3.ZERO


func _let_go(player: CharacterBody3D) -> void:
	var side: Variant = null
	if act.has("cells"):
		# Im Schacht: in den Gang daneben, in dessen Richtung man schaut.
		side = world.plots.duct_exit(player.global_position,player.gaze())
	var out: Vector3 = act.out
	_stop(player)
	if side is Vector3:
		player.global_position = side
		player._prone_held = true
		player._wants_crouch = true
		player.prone = 1.0
		player._prone_heading = player._view_yaw
		player._set_collider_crouched(true)
	else:
		player.velocity = out*2.0


## Oben angekommen: über die Kante aufs Dach oder in den nächsten Gang.
func _over(player: CharacterBody3D) -> void:
	if act.has("cells"):
		_let_go(player)
		return
	var top: Vector3 = act.base+Vector3.UP*act.high
	var back: Vector3 = -act.out
	var space := get_world_3d().direct_space_state
	for reach in [0.75,1.1,0.5,-0.7]:
		var spot: Vector3 = top+back*reach+Vector3.UP*1.2
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot+Vector3.UP*0.8,spot-Vector3.UP*2.4,1,[player.get_rid()]))
		if not hit.is_empty() and hit.normal.y>0.6:
			player.global_position = hit.position+Vector3.UP*(BODY+0.05)
			_stop(player)
			return
	act.at = act.high-0.4
