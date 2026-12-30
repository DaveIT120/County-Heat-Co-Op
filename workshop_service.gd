extends Node3D
## Der Mechaniker der Werkstätten: kommt mit dem Teil an, baut es ein, schlägt die Haube zu und sagt etwas dazu.
## Der Auftraggeber sieht das als kurze Szene, alle anderen sehen ihn am Wagen arbeiten. Der Host rechnet beim
## Fertigwerden ab (field_car.gd → apply_workshop_service).

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const Merchants := preload("res://merchants.gd")
const Parts := preload("res://vehicle_parts.gd")
const Rig := preload("res://car_mod_rig.gd")
const Sounds := preload("res://field_audio.gd")
const MECHANIC := &"bolle"
const PACE := 2.7
const OUTRO := 2.6
## So viel Platz braucht er zwischen Wagen und Wand.
const SPACE := 1.15

var world: Node3D
## Laufende Aufträge je Werkstatt: {car, service, wheel, peer, time, length, plan, worker …}
var jobs := {}
var watching: Dictionary = {}
var _camera: Camera3D
var _bars: CanvasLayer
var _health := 0.0


func setup(host: Node3D) -> void:
	world = host
	_camera = Camera3D.new()
	_camera.fov = 44.0
	add_child(_camera)
	_bars = CanvasLayer.new()
	_bars.layer = 30
	add_child(_bars)
	for top in [true,false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		_bars.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			bar.offset_bottom = 58
		else:
			bar.offset_top = -58
	var hint := Label.new()
	hint.text = "[Leertaste] Überspringen"
	hint.add_theme_font_size_override("font_size",15)
	hint.add_theme_color_override("font_color",Color("#9aa7ac"))
	_bars.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.offset_top = -42
	hint.offset_right = -24
	_bars.hide()
	set_process_input(false)


static func steps_for(service: StringName, wheel: int) -> Array:
	match service:
		&"repair": return [["body",&"fasteners",-1],["engine",&"drive_belt",-1]]
		&"tune": return [["engine",&"engine_block",-1],["wheel",&"tires",0],["wheel",&"tires",1]]
	if String(service).begins_with("trunk_l"):
		return [["trunk",&"fasteners",-1]]
	if String(service).begins_with("glove_l"):
		return [["body",&"fasteners",-1]]
	match Parts.base_id(service):
		&"tires": return [["wheel",service,wheel]]
		&"fuel_can": return [["fuel",service,-1]]
		&"fasteners",&"windshield",&"windows": return [["body",service,-1]]
	return [["engine",service,-1]]


## Nur Host.
func start(site: Node3D, car: Node3D, service: StringName, wheel: int, peer: int) -> void:
	var pose := _make_room(car)
	car.global_transform = pose
	car.velocity = Vector3.ZERO
	_play(site.get_path(),car.get_path(),service,wheel,peer,pose)
	if not multiplayer.get_peers().is_empty():
		_play.rpc(site.get_path(),car.get_path(),service,wheel,peer,pose)


## Rückt den Wagen von Wänden ab, bis der Mechaniker vorne und an den Seiten Platz hat.
func _make_room(car: Node3D) -> Transform3D:
	var pose := car.global_transform
	var fit: Dictionary = Rig.fit(car.civilian_style)
	var facing := pose.basis.orthonormalized()
	var space := get_world_3d().direct_space_state
	var reach := func(from: Vector3, way: Vector3, need: float) -> float:
		var room := need
		for height in [0.5,1.3]:
			for shift in [-0.55,0.0,0.55]:
				var start: Vector3 = pose*from+Vector3.UP*height+facing*(way.cross(Vector3.UP)*shift)
				var query := PhysicsRayQueryParameters3D.create(start,start+facing*way*need,1)
				query.exclude = [car.get_rid()]
				var hit := space.intersect_ray(query)
				if not hit.is_empty():
					room = minf(room,start.distance_to(hit.position))
		return room
	var front: Vector3 = Vector3(0,0,fit[&"front"].z)
	var rear := Vector3(0,0,fit[&"exhaust"].z)
	var ahead: float = reach.call(front,Vector3.FORWARD,SPACE+0.35)
	if ahead<SPACE+0.35:
		pose.origin += facing.z*minf(SPACE+0.35-ahead,maxf(0.0,reach.call(rear,Vector3.BACK,3.5)-SPACE))
	for side in [-1.0,1.0]:
		var wall: float = reach.call(Vector3(side*fit.half,0,0),Vector3(side,0,0),SPACE)
		if wall<SPACE:
			pose.origin -= facing.x*side*minf(SPACE-wall,maxf(0.0,reach.call(Vector3(-side*fit.half,0,0),Vector3(-side,0,0),2.5)-SPACE))
	return pose


@rpc("authority","call_remote","reliable")
func _play(site_path: NodePath, car_path: NodePath, service: StringName, wheel: int, peer: int, pose: Transform3D) -> void:
	var site := get_node_or_null(site_path) as Node3D
	var car := get_node_or_null(car_path) as Node3D
	if not site or not car:
		return
	_stop(str(site_path))
	car.in_service = true
	var job := {"key":str(site_path),"site":site,"car":car,"service":service,"wheel":wheel,"peer":peer,"time":0.0,"shot":-1,"beat":-1.0}
	car.global_transform = pose
	_plan(job)
	jobs[job.key] = job
	if peer==multiplayer.get_unique_id():
		_watch(job)


# ---------------------------------------------------------------- Ablauf

## Wagen als Rechteck: Der Mechaniker läuft außen herum. Punkte sind Meter ab der Mitte, vorne = -Z.
func _plan(job: Dictionary) -> void:
	var car: Node3D = job.car
	var fit: Dictionary = Rig.fit(car.civilian_style)
	var half: float = fit.half
	var front: float = fit[&"front"].z
	var rear: float = fit[&"exhaust"].z
	job.base = Transform3D(Basis(Vector3.UP,atan2(-(-car.global_basis.z).x,-(-car.global_basis.z).z)),car.global_position)
	job.base.origin.y = job.site.global_position.y+0.08
	job.half = half
	job.front = front
	job.rear = rear
	job.box = Rect2(-half-0.60,front-0.42,half*2.0+1.20,rear-front+1.05)
	# Auf der Seite, auf der die Halle offen ist (die Tafel hängt auf der anderen).
	var inward: Vector3 = job.base.basis.inverse()*(job.site.global_basis.x)
	job.side = 1.0 if inward.x>=0.0 else -1.0
	var steps := steps_for(job.service,job.wheel)
	var work := 2.7 if steps.size()==1 else 2.1 if steps.size()==2 else 1.7
	var at := Vector3(job.side*(half+0.60),0,rear+0.63)
	var plan: Array[Dictionary] = []
	var clock := 0.0
	for step in steps:
		var goal := _station(job,step)
		var route := _route(job.box,at,goal.at)
		var length := 0.0
		for i in route.size()-1:
			length += route[i].distance_to(route[i+1])
		var walk := maxf(0.25,length/PACE)
		plan.append({"kind":"walk","from":clock,"to":clock+walk,"route":route,"length":length,"item":step[1],"next":goal,"step":step})
		clock += walk
		plan.append({"kind":"work","from":clock,"to":clock+work,"at":goal.at,"face":goal.face,"item":step[1],"step":step,"look":goal.look})
		clock += work
		at = goal.at
	job.done = clock
	plan.append({"kind":"outro","from":clock,"to":clock+OUTRO,"at":at,"face":plan[-1].face,"step":steps[-1]})
	job.plan = plan
	job.length = clock+OUTRO


func _station(job: Dictionary, step: Array) -> Dictionary:
	var half: float = job.half
	match step[0]:
		"wheel":
			var hub: Vector3 = job.car._wheels[step[2]].position
			var away := signf(hub.x)
			return {"at":Vector3(away*(half+0.60),0,hub.z),"face":Vector3(-away,0,0),"look":Vector3(hub.x,0.45,hub.z)}
		"body":
			return {"at":Vector3(job.side*(half+0.60),0,0.35),"face":Vector3(-job.side,0,0),"look":Vector3(job.side*half,0.85,0.30)}
		"trunk":
			return {"at":Vector3(0,0,job.rear+0.42),"face":Vector3(0,0,-1),"look":Vector3(0,0.85,job.rear-0.30)}
		"fuel":
			return {"at":Vector3(job.side*(half+0.60),0,1.45),"face":Vector3(-job.side,0,0),"look":Vector3(job.side*half,0.95,1.40)}
	return {"at":Vector3(0,0,job.front-0.42),"face":Vector3(0,0,1),"look":Vector3(0,0.95,job.front+0.55)}


## Weg entlang des Rechtecks, die kürzere Richtung.
static func _route(box: Rect2, from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _along(box,Vector2(from.x,from.z))
	var b := _along(box,Vector2(to.x,to.z))
	var around := 2.0*(box.size.x+box.size.y)
	var ahead := fposmod(b-a,around)
	var step := 1.0 if ahead<=around*0.5 else -1.0
	var total := ahead if step>0.0 else around-ahead
	var corners := [0.0,box.size.x,box.size.x+box.size.y,2.0*box.size.x+box.size.y]
	var stops := []
	for corner: float in corners:
		var gap := fposmod((corner-a)*step,around)
		if gap>0.01 and gap<total-0.01:
			stops.append([gap,corner])
	stops.sort_custom(func(p,q): return p[0]<q[0])
	var result := PackedVector3Array([from])
	for stop in stops:
		var corner: float = stop[1]
		var point := box.position
		if corner==corners[1]: point = Vector2(box.end.x,box.position.y)
		elif corner==corners[2]: point = box.end
		elif corner==corners[3]: point = Vector2(box.position.x,box.end.y)
		result.append(Vector3(point.x,0,point.y))
	result.append(to)
	return result


static func _along(box: Rect2, point: Vector2) -> float:
	var p := point-box.position
	var gaps := [absf(p.y),absf(p.x-box.size.x),absf(p.y-box.size.y),absf(p.x)]
	match gaps.find(gaps.min()):
		0: return clampf(p.x,0.0,box.size.x)
		1: return box.size.x+clampf(p.y,0.0,box.size.y)
		2: return box.size.x+box.size.y+box.size.x-clampf(p.x,0.0,box.size.x)
	return 2.0*box.size.x+box.size.y+box.size.y-clampf(p.y,0.0,box.size.y)


func _process(delta: float) -> void:
	for key: String in jobs.keys():
		var job: Dictionary = jobs[key]
		if not is_instance_valid(job.car) or not is_instance_valid(job.site) or not world.in_game:
			_stop(key)
			continue
		job.time += delta
		if multiplayer.is_server() and not job.has("applied") and job.time>=job.done:
			job.applied = true
			job.car.apply_workshop_service(job.service,job.wheel)
		if job.time>=job.length:
			_stop(key)
			continue
		_act(job,delta)
	if not watching.is_empty():
		var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
		if not player or player.health<=0 or player.health<_health-0.5:
			_leave()
		else:
			player.gear.rig._surface.hide()
			_film(watching)


func _segment(job: Dictionary) -> int:
	for i in job.plan.size():
		if job.time<job.plan[i].to:
			return i
	return job.plan.size()-1


func _act(job: Dictionary, delta: float) -> void:
	var worker: Node3D = job.get("worker")
	if not is_instance_valid(worker):
		worker = Crew.new()
		worker.npc_render = true
		add_child(worker)
		worker.build(Color("#c9d4da"),false,"",{"merchant":MECHANIC,"cut":2})
		job.worker = worker
	var index := _segment(job)
	var part: Dictionary = job.plan[index]
	var phase: float = clampf((job.time-part.from)/(part.to-part.from),0.0,1.0)
	var base: Transform3D = job.base
	var step: Array = part.step
	var fresh: bool = job.shot!=index
	if fresh:
		_finish_shot(job)
		job.shot = index
		job.beat = 0.0
	match part.kind:
		"walk":
			var way: float = phase*part.length
			var at: Vector3 = part.route[-1]
			var toward: Vector3 = part.next.face
			for i in part.route.size()-1:
				var piece: float = part.route[i].distance_to(part.route[i+1])
				if way<=piece and piece>0.01:
					toward = (part.route[i+1]-part.route[i])/piece
					at = part.route[i]+toward*way
					break
				way -= piece
			_place(worker,base,at,toward,delta)
			worker.set_carried_item(part.item)
			worker.animate(delta,Vector2(0,-PACE),true,0.0,0.0,0.0)
		"work":
			_place(worker,base,part.at,part.face,delta)
			worker.set_carried_item(&"")
			var item: StringName = part.item
			var style := float(Parts.motion_style(item))
			if step[0] in ["body","fuel","trunk"]:
				style = 0.0
			worker.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(0.30+phase*0.68,style),item if phase>0.40 and phase<0.74 else &"")
			if fresh and step[0]=="engine":
				_hood(job,true)
			job.beat -= delta
			if job.beat<=0.0:
				job.beat = 0.26
				var look: Vector3 = base*(part.look as Vector3)
				Sounds.play_at(self,&"heist_ratchet",look,16.0,-11.0,0.75+randf()*0.35)
				if randf()<0.55 and step[0]!="fuel":
					_sparks(look)
			if step[0]=="wheel":
				# Altes Rad ab, neues drauf.
				job.car._wheels[step[2]].visible = phase<0.34 or phase>0.62
				if phase>0.62 and not job.has("wheel%d" % step[2]):
					job["wheel%d" % step[2]] = true
					Sounds.play_at(self,&"heist_grate_bolt",base*(part.look as Vector3),18.0,-7.0,0.7)
		"outro":
			if fresh:
				_hood(job,false)
				var rig := worker.get_node_or_null("MerchantRig")
				if rig and (watching.is_empty() or job==watching):
					Merchants.Voices.staged = true
					rig.speak("sale")
					Merchants.Voices.staged = false
			# Dreht sich zur Kamera und klopft sich die Hände ab.
			var face: Vector3 = part.face
			if job==watching:
				var eye: Vector3 = base.affine_inverse()*_camera.global_position
				face = Vector3(eye.x-part.at.x,0,eye.z-part.at.z).normalized()
			_place(worker,base,part.at,face,delta)
			worker.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
			var clap := clampf(phase*3.2,0.0,1.0)*(1.0-smoothstep(0.80,1.0,phase))
			var rub := sin(job.time*17.0)*0.035
			worker._reach_hand(0,Vector3(-0.035+rub,0.33,-0.32),clap)
			worker._reach_hand(1,Vector3(0.035-rub,0.33,-0.32),clap)


func _place(worker: Node3D, base: Transform3D, at: Vector3, toward: Vector3, delta: float) -> void:
	var aim := base.basis*toward
	var yaw := atan2(-aim.x,-aim.z)
	worker.rotation.y = yaw if not worker.has_meta("turned") else lerp_angle(worker.rotation.y,yaw,1.0-exp(-9.0*delta))
	worker.set_meta("turned",true)
	worker.global_position = base*at+Vector3.UP*0.84


func _hood(job: Dictionary, open: bool) -> void:
	if job.car.hood_open!=open:
		job.car.hood_open = open
		Sounds.play_at(self,&"latch",job.base*Vector3(0,0.9,job.front+0.4),20.0,-6.0,0.8)


func _finish_shot(job: Dictionary) -> void:
	if job.shot<0:
		return
	var step: Array = job.plan[job.shot].step
	if job.plan[job.shot].kind=="work":
		if step[0]=="engine":
			_hood(job,false)
		elif step[0]=="wheel":
			job.car._wheels[step[2]].visible = true


func _sparks(at: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_squared_to(at)>400.0:
		return
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.emitting = true
	burst.amount = 10
	burst.lifetime = 0.45
	burst.explosiveness = 0.95
	burst.direction = Vector3.UP
	burst.spread = 75.0
	burst.initial_velocity_min = 1.4
	burst.initial_velocity_max = 3.2
	burst.gravity = Vector3(0,-9.0,0)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.012,0.012,0.03)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = Color("#ffcf70")
	bit.material = skin
	burst.mesh = bit
	add_child(burst)
	burst.global_position = at
	burst.finished.connect(burst.queue_free)


func _stop(key: String) -> void:
	if not jobs.has(key):
		return
	var job: Dictionary = jobs[key]
	jobs.erase(key)
	if is_instance_valid(job.get("worker")):
		job.worker.queue_free()
	if is_instance_valid(job.car):
		_finish_shot(job)
		job.car.in_service = false
		job.car.hood_open = false
		for step in steps_for(job.service,job.wheel):
			if step[0]=="wheel":
				job.car._wheels[step[2]].visible = true
		if multiplayer.is_server() and not job.has("applied") and world.in_game:
			job.car.apply_workshop_service(job.service,job.wheel)
	if watching==job:
		_leave()


# ---------------------------------------------------------------- Kamera des Auftraggebers

func _watch(job: Dictionary) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player:
		return
	world._show_panel(null)
	watching = job
	job.erase("eye")
	_health = player.health
	player.input_enabled = false
	player.hud.hide()
	world.get_node("Interface").hide()
	_bars.show()
	set_process_input(true)


func _leave() -> void:
	watching = {}
	_bars.hide()
	set_process_input(false)
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	world.get_node("Interface").show()
	if player:
		player.gear.rig._surface.show()
		player._set_third_person(player.third_person)
		world._show_panel(world._active_panel)


## Feste Einstellung je Abschnitt mit etwas Fahrt; der erste Platz mit freier Sicht gewinnt.
func _film(job: Dictionary) -> void:
	var index := _segment(job)
	var part: Dictionary = job.plan[index]
	var base: Transform3D = job.base
	if job.get("eye",-1)!=index:
		job.eye = index
		var side: float = job.side
		var half: float = job.half
		var spots: Array[Vector3] = []
		var look := Vector3(0,1.0,0)
		match part.kind:
			"walk":
				look = part.route[-1]+Vector3(0,1.05,0)
				spots.assign([Vector3(side*3.5,1.75,job.front-2.6),Vector3(side*3.4,1.9,3.6),Vector3(-side*2.6,2.0,job.front-2.6),Vector3(side*2.2,2.3,job.front-1.6)])
			"work":
				look = part.look
				match part.step[0]:
					"wheel":
						var away := signf(look.x)
						look = Vector3(away*(half+0.15),0.75,look.z)
						spots.assign([Vector3(away*(half+2.0),1.05,look.z-1.9),Vector3(away*(half+2.0),1.05,look.z+1.9),Vector3(away*(half+0.7),1.25,look.z-2.6),Vector3(away*(half+0.7),1.25,look.z+2.6)])
					"engine":
						look = Vector3(0,1.10,job.front+0.15)
						spots.assign([Vector3(side*2.3,1.70,job.front-0.55),Vector3(-side*2.3,1.70,job.front-0.55),Vector3(side*1.5,2.1,job.front-1.9)])
					"trunk":
						look = Vector3(0,1.05,job.rear+0.10)
						spots.assign([Vector3(side*2.3,1.60,job.rear+0.60),Vector3(-side*2.3,1.60,job.rear+0.60),Vector3(side*1.5,2.0,job.rear+1.9)])
					_:
						look = Vector3(side*(half+0.2),1.0,look.z)
						spots.assign([Vector3(side*(half+2.1),1.45,look.z-1.9),Vector3(side*(half+2.1),1.45,look.z+1.9),Vector3(side*(half+0.8),1.6,look.z-2.8)])
			"outro":
				look = part.at+Vector3(0,1.42,0)
				spots.assign([part.at+Vector3(side*1.25,1.55,-1.35),part.at+Vector3(side*1.25,1.55,1.35),part.at+Vector3(-side*0.9,1.6,-1.5),part.at+Vector3(0,1.6,-1.8)])
		# Weitere Plätze für enge Hallen.
		for turn in 16:
			# Bei offener Haube bringt der Blick vom Wagen her nichts.
			if part.kind=="work" and part.step[0]=="engine" and cos(turn*TAU/16.0)>0.05:
				continue
			spots.append(look+Vector3(sin(turn*TAU/16.0)*2.4,0.75,cos(turn*TAU/16.0)*2.4))
		var other := look
		if part.kind=="walk":
			other = (part.route[0]+part.route[-1])*0.5+Vector3(0,1.2,0)
		elif part.kind=="work":
			other = part.at+Vector3(0,1.35,0)
		var best := -1.0
		for i in spots.size():
			var gap := minf(_room(job,base*look,base*spots[i]),_room(job,base*other,base*spots[i]))
			var score := gap-i*0.02
			if score>best:
				best = score
				job.view = look.lerp(spots[i],minf(1.0,_room(job,base*look,base*spots[i])))
			if gap>=1.0:
				break
		job.look = look
	var phase: float = clampf((job.time-part.from)/(part.to-part.from),0.0,1.0)
	var aim: Vector3 = job.look
	if part.kind=="walk" and is_instance_valid(job.get("worker")):
		aim = (base.affine_inverse()*job.worker.global_position)+Vector3(0,0.15,0)
	var eye: Vector3 = job.view
	eye = eye.lerp(aim,0.05+phase*0.09)
	_camera.look_at_from_position(base*eye,base*aim)
	if not _camera.current:
		_camera.make_current()


## Wie weit man vom Ziel Richtung Kamera kommt, 1 = ganz bis hin.
func _room(job: Dictionary, target: Vector3, eye: Vector3) -> float:
	var way := eye-target
	var query := PhysicsRayQueryParameters3D.create(target,eye+way.normalized()*0.3,1)
	query.exclude = [job.car.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return 1.0 if hit.is_empty() else clampf((target.distance_to(hit.position)-0.3)/way.length(),0.0,0.99)


func _input(event: InputEvent) -> void:
	if watching.is_empty():
		return
	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed() and not event.is_echo() and (event.is_action("jump") or event.is_action("interact") or event.is_action("pause_menu")):
			skip()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


## Der Auftraggeber will nicht warten: Der Einbau ist sofort fertig.
func skip() -> void:
	if watching.is_empty():
		return
	var key: String = watching.key
	if multiplayer.is_server():
		_finish(key)
	else:
		_leave()
		_request_skip.rpc_id(1,key)


@rpc("any_peer","call_remote","reliable")
func _request_skip(key: String) -> void:
	if multiplayer.is_server() and jobs.has(key) and jobs[key].peer==multiplayer.get_remote_sender_id():
		_finish(key)


func _finish(key: String) -> void:
	_end(key)
	if not multiplayer.get_peers().is_empty():
		_end.rpc(key)


@rpc("authority","call_remote","reliable")
func _end(key: String) -> void:
	_stop(key)


func reset_session() -> void:
	for key: String in jobs.keys():
		jobs[key].applied = true
		_stop(key)
