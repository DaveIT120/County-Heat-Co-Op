extends Node3D
## Blender-Modell für Direktor Kranich auf dem Gelenkskelett von crew_model.gd.
## Die Box-Figur bleibt als Skelett erhalten (alle Animationen, Zwischensequenzen und Pose.hands
## laufen unverändert); nur ihre Sichtteile werden gegen die Blender-Teile getauscht.
## Dazu: Gesicht mit Lippensynchronität (kranich_face.gd) und Sekundärbewegung
## (Rockschöße, Monokelkette, Zahnräder der Uhrwerk-Prothese).

const Models := preload("res://heist_central/blender_models.gd")
const Face := preload("res://heist_central/kranich_face.gd")
const FILE := "heist_boss"
const SKIN := Color("#cf9575")

var figure: Node3D
var tails: Array[Node3D] = []
var chain: Node3D
var gears: Array[Node3D] = []
var _tail_angle := [0.0,0.0]
var _tail_speed := [0.0,0.0]
var _chain_angle := Vector2.ZERO
var _chain_speed := Vector2.ZERO
var _last_hips := Vector3.INF
var _last_head := Vector3.INF
var _hips_velocity := Vector3.ZERO
var _spin := 0.0


static func available() -> bool:
	return Models.exists(FILE)


## Auf eine fertig gebaute Figur (crew_model, Uniform „kranich“) anwenden, vor Props.compact_boxes.
func dress(model: Node3D) -> void:
	figure = model
	name = "KranichRig"
	set_meta("keep_live",true)
	model.add_child(self)
	var keep: Array[Node] = [model._held_pistol,model._carry_anchor,model._service_anchor]
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if keep.any(func(anchor: Node): return is_instance_valid(anchor) and anchor.is_ancestor_of(mesh)):
			continue
		mesh.hide()
	if is_instance_valid(model.face):
		model.face.get_parent().remove_child(model.face)
		model.face.queue_free()
	model._head.scale = Vector3.ONE
	var joints := {"Becken":model._hips,"Rumpf":model._torso,"Kopf":model._head,
		"OberarmL":model._arms[0],"OberarmR":model._arms[1],"UnterarmL":model._forearms[0],"UnterarmR":model._forearms[1],
		"OberschenkelL":model._thighs[0],"OberschenkelR":model._thighs[1],"SchienbeinL":model._shins[0],"SchienbeinR":model._shins[1]}
	for piece in joints:
		_attach(piece,joints[piece],Vector3.ZERO)
	for i in 2:
		var tail := _attach("SchossL" if i==0 else "SchossR",model._hips,Vector3(-0.08 if i==0 else 0.08,0.075,0.152))
		if tail:
			tails.append(tail)
	chain = _attach("Monokelkette",model._head,Vector3(-0.05,0.146,-0.121))
	var a := _attach("ZahnradA",model._forearms[0],Vector3(-0.068,-0.13,0.0))
	var b := _attach("ZahnradB",model._forearms[0],Vector3(0.0,-0.15,-0.071))
	for gear in [a,b]:
		if gear:
			gears.append(gear)
	var face := Face.new()
	face.setup(model._head,_skin_of(model._head))
	model.face = face


## Hautfarbe so, wie Godot das Blender-Material importiert hat (Lider und Kinn müssen exakt passen).
func _skin_of(head: Node3D) -> Color:
	for mesh: MeshInstance3D in head.find_children("*","MeshInstance3D",true,false):
		if not mesh.visible or not mesh.mesh:
			continue
		for i in mesh.mesh.get_surface_count():
			var surface := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if surface and surface.resource_name=="Kranich Haut":
				return surface.albedo_color
	return SKIN


func _attach(piece: String,parent: Node3D,at: Vector3) -> Node3D:
	var node := Models.part(FILE,piece)
	if not node:
		return null
	node.set_meta("keep_live",true)
	parent.add_child(node)
	node.position = at
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return node


func _process(delta: float) -> void:
	if not is_instance_valid(figure) or not figure.is_visible_in_tree():
		return
	delta = clampf(delta,0.001,0.1)
	var resident := figure.get_parent()
	var phase := int(resident.get("combat_phase")) if resident and "combat_phase" in resident else 1
	var alive := not (resident and "health" in resident) or int(resident.health)>0
	if is_instance_valid(figure.face) and resident and "response_look" in resident:
		figure.face.look_at_point = resident.response_look
	# Hüftbewegung in Weltkoordinaten -> Trägheit für Rockschöße und Kette.
	var hips: Vector3 = figure._hips.global_position
	if _last_hips.is_finite():
		var velocity := (hips-_last_hips)/delta
		var accel := (velocity-_hips_velocity)/delta
		_hips_velocity = velocity
		var local_accel: Vector3 = figure.global_basis.inverse()*accel
		var local_velocity: Vector3 = figure.global_basis.inverse()*velocity
		for i in tails.size():
			# Schöße wehen beim Laufen nach hinten, folgen dem Oberschenkel, federn nach.
			var thigh: float = figure._thighs[i].rotation.x
			var target := -clampf(-local_velocity.z*0.09,-0.1,0.55)+minf(thigh,0.0)*0.75-absf(sin(Time.get_ticks_msec()*0.004+i))*0.02
			var force: float = (target-_tail_angle[i])*90.0-_tail_speed[i]*9.0+local_accel.z*0.006
			_tail_speed[i] += force*delta
			_tail_angle[i] += _tail_speed[i]*delta
			_tail_angle[i] = clampf(_tail_angle[i],-1.3,0.35)
			tails[i].rotation.x = _tail_angle[i]
			tails[i].rotation.z = clampf(-local_accel.x*0.0015,-0.2,0.2)*(1.0 if i==0 else 1.0)
	_last_hips = hips
	if is_instance_valid(chain):
		# Pendel: hängt nach unten in Weltrichtung, schwingt bei Kopfbewegung nach.
		var head: Vector3 = figure._head.global_position
		var push := Vector2.ZERO
		if _last_head.is_finite():
			var move: Vector3 = figure._head.global_basis.inverse()*((head-_last_head)/delta)
			push = Vector2(move.z,-move.x)*0.8
		_last_head = head
		var tilt: Vector3 = figure._head.global_basis.inverse()*Vector3.DOWN
		var rest := Vector2(atan2(-tilt.z,-tilt.y),atan2(tilt.x,-tilt.y))
		_chain_speed += ((rest-_chain_angle)*55.0-_chain_speed*3.2+push*12.0)*delta
		_chain_angle += _chain_speed*delta
		_chain_angle = _chain_angle.limit_length(1.1)
		chain.rotation = Vector3(_chain_angle.x,0,_chain_angle.y)
	# Prothese: Zahnräder laufen; im Kampf schneller, tot stehen sie.
	if alive:
		_spin += delta*(1.6+phase*1.4+(2.0 if resident and resident.get("guns_drawn")==true else 0.0))
	for i in gears.size():
		if i==0:
			gears[i].rotation.x = _spin
		else:
			gears[i].rotation.z = -_spin*1.5
