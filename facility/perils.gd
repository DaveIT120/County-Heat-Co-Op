extends Node3D
## Was die neuen Kreaturen (breeds.gd) in der Anlage hinterlassen und was sie mit einzelnen Spielern anstellen:
## rotes Eis, erstarrte Opfer, Fangstrahlen und Behälter der Einheiten, Taubheit, Fieber und Träume.

const Plan := preload("res://facility/plan.gd")
const Build := preload("res://facility/build.gd")
const Beast := preload("res://facility/beast.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const MOST_ICE := 42
const MOST_STATUES := 7
const WAYS := [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]

var world: Node3D
var facility: Node3D
## Vereiste Felder der Hauptebene: Feld -> Alter in Sekunden
var ice := {}
var _sheet := MultiMeshInstance3D.new()
var _spikes := MultiMeshInstance3D.new()
var _fresh := false
var _statues: Array = []
var _crates: Array = []
var _rays: Array = []
var _glow := {}
var _web := MeshInstance3D.new()
var _check := 0.0
var _host_check := 0.0
var _sizes := {}
# Nur der eigene Spieler
var _cold := 0.0
var _bite := 0.0
var _deaf := 0.0
var _muffle: AudioEffectLowPassFilter
var _sick := ""
var _sick_left := 0.0
var _sick_tick := 0.0
var _last_health := 100
var _dream := 0.0
var _wake := Vector3.INF
var _doors: Array = []
# Host
var _asleep := {}
var _ill := {}


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	facility = home
	name = "Gefahren"
	for part: Array in [[_sheet,_floe()],[_spikes,_crystals()]]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = part[1]
		part[0].multimesh = many
		part[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part[0].material_override = _ice_paint()
		add_child(part[0])
	_web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_web)


func reset() -> void:
	ice.clear()
	_fresh = true
	_sizes.clear()
	_asleep.clear()
	_ill.clear()
	_rays.clear()
	for list: Array in [_statues,_crates]:
		for node in list:
			if is_instance_valid(node):
				node.queue_free()
		list.clear()
	cure()
	_wake_up(false)
	_hear_again()


func tell(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv("rpc",[method]+args)


func _one(peer: int, method: StringName, args: Array) -> void:
	if peer==multiplayer.get_unique_id():
		callv(method,args)
	elif peer in multiplayer.get_peers():
		callv("rpc_id",[peer,method]+args)


func sync_peer(peer: int) -> void:
	if not ice.is_empty():
		_freeze.rpc_id(peer,ice.keys())
	for id in _sizes:
		_grow.rpc_id(peer,id,_sizes[id])


# ---------------------------------------------------------------- 009: das Eis

static var _ice_look: StandardMaterial3D


static func _ice_paint() -> StandardMaterial3D:
	if _ice_look==null:
		_ice_look = StandardMaterial3D.new()
		_ice_look.vertex_color_use_as_albedo = true
		_ice_look.albedo_color = Color(0.52,0.42,0.42)
		_ice_look.roughness = 0.08
		_ice_look.metallic_specular = 0.9
		_ice_look.emission_enabled = true
		_ice_look.emission = Color("#3a0205")
		_ice_look.emission_energy_multiplier = 0.55
	return _ice_look


static func _faces(list: Array, tool: SurfaceTool) -> void:
	for face: Array in list:
		var normal := Plane(face[0],face[1],face[2]).normal
		for i in 3:
			tool.set_normal(normal)
			tool.set_color(face[3])
			tool.add_vertex(face[i])


## Eine Scholle, etwas größer als ein Feld und mit zackigem Rand
static func _floe() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := []
	for i in 18:
		var turn := TAU*i/18.0
		rim.append(Vector3(cos(turn),0,sin(turn))*dice.randf_range(1.75,2.35))
	var ring := []
	for i in 9:
		var turn := TAU*(i+0.5)/9.0
		ring.append(Vector3(cos(turn),0,sin(turn))*dice.randf_range(0.7,1.1)+Vector3.UP*dice.randf_range(0.035,0.075))
	var faces := []
	for i in 9:
		var tint := Color("#8e0d16").lerp(Color("#d23038"),dice.randf())
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i+1)%9]
		faces.append([Vector3(0,0.06,0),a,b,tint])
		faces.append([a,rim[(i*2+1)%18],rim[(i*2+2)%18],tint.darkened(0.25)])
		faces.append([a,rim[(i*2+2)%18],b,tint.darkened(0.1)])
		faces.append([b,rim[(i*2+2)%18],rim[(i*2+3)%18],tint.darkened(0.35)])
	for face: Array in faces:
		if Plane(face[0],face[1],face[2]).normal.y<0.0:
			var swap = face[1]
			face[1] = face[2]
			face[2] = swap
	_faces(faces,tool)
	return tool.commit()


## Splitter, die aus der Scholle ragen
static func _crystals() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := []
	for i in 20:
		var turn := dice.randf()*TAU
		var foot := Vector3(cos(turn),0,sin(turn))*dice.randf_range(0.25,1.55)
		var tall := dice.randf_range(0.10,0.34) if i%5 else dice.randf_range(0.45,0.95)
		var up := (Vector3.UP+foot.normalized()*dice.randf_range(0.0,0.7)+Vector3(dice.randf_range(-0.2,0.2),0,dice.randf_range(-0.2,0.2))).normalized()
		var side := up.cross(Vector3.FORWARD).normalized()
		var out := side.cross(up)
		var wide := tall*dice.randf_range(0.11,0.19)
		var tint := Color("#a30f1a").lerp(Color("#ff5058"),dice.randf()*0.7)
		var low := []
		var high := []
		for k in 5:
			var way := side*cos(TAU*k/5.0)+out*sin(TAU*k/5.0)
			low.append(foot+way*wide*0.8)
			high.append(foot+up*tall*0.72+way*wide)
		for k in 5:
			var n := (k+1)%5
			var shade := tint.darkened(0.12*(k%3))
			faces.append([low[k],low[n],high[n],shade])
			faces.append([low[k],high[n],high[k],shade])
			faces.append([high[k],high[n],foot+up*tall,shade.lightened(0.15)])
		for face: Array in faces.slice(-15):
			var middle: Vector3 = (face[0]+face[1]+face[2])/3.0
			if Plane(face[0],face[1],face[2]).normal.dot(middle-(foot+up*middle.y))<0.0:
				var swap = face[1]
				face[1] = face[2]
				face[2] = swap
	_faces(faces,tool)
	return tool.commit()


## Host: ein Feld weiter, durch offene Türen, nie in eine Zelle mit Bett und nie auf einen Ausgang.
func spread(level: int, from: Vector3) -> void:
	if level!=1 or ice.size()>=MOST_ICE:
		return
	var there: Plan = facility.plan(1)
	if ice.is_empty():
		tell(&"_freeze",[[there.cell_of(from)]])
		return
	var keep: Array = ["manhole","train","gate"].filter(func(key): return there.spots.has(key)).map(func(key): return there.spots[key])
	var old: Array = ice.keys()
	for attempt in 24:
		var cell: Vector2i = old.pick_random()+WAYS.pick_random()
		if ice.has(cell) or not there.roomy(cell) or cell in there.spots.spawn or there.door_at.has(cell) and not facility.is_open(1,there.door_at[cell]):
			continue
		if keep.any(func(spot): return (spot-cell).length()<2.5):
			continue
		tell(&"_freeze",[[cell]])
		facility.noise(&"facility_ice",there.place(cell),22.0,-3.0)
		return


## Host: nimmt das Eis zurück, von außen nach innen.
func thaw(count: int) -> void:
	var cells: Array = ice.keys()
	if cells.is_empty():
		return
	tell(&"_melt",[cells.slice(-count)])


@rpc("authority","call_remote","reliable")
func _freeze(cells: Array) -> void:
	for cell: Vector2i in cells:
		if not ice.has(cell):
			ice[cell] = 0.0
	_fresh = true


@rpc("authority","call_remote","reliable")
func _melt(cells: Array) -> void:
	for cell: Vector2i in cells:
		ice.erase(cell)
	_fresh = true


func on_ice(at: Vector3) -> bool:
	if ice.is_empty() or facility.level_at(at)!=1:
		return false
	var cell: Vector2i = facility.plan(1).cell_of(at)
	return float(ice.get(cell,0.0))>1.2


func _draw_ice(delta: float) -> void:
	for cell in ice:
		if float(ice[cell])<1.6:
			ice[cell] += delta
			_fresh = true
	if not _fresh:
		return
	_fresh = false
	var there: Plan = facility.plan(1) if not ice.is_empty() else null
	_sheet.multimesh.instance_count = ice.size()
	_spikes.multimesh.instance_count = ice.size()
	var i := 0
	for cell: Vector2i in ice:
		var age := clampf(float(ice[cell])/1.5,0.02,1.0)
		var turn := Basis(Vector3.UP,float(absi(hash(cell))%628)*0.01)
		var at: Vector3 = there.place(cell)+Vector3.UP*(0.012+0.004*(absi(hash(cell))%3))
		_sheet.multimesh.set_instance_transform(i,Transform3D(turn.scaled(Vector3(age,1,age)),at))
		_spikes.multimesh.set_instance_transform(i,Transform3D(turn.scaled(Vector3(1,age*age,1)),at))
		i += 1


## Wer darauf stehen bleibt, erstarrt. Zurück bleibt eine Figur aus Eis.
@rpc("authority","call_remote","reliable")
func _statue(at: Vector3, yaw: float) -> void:
	if facility.here==0:
		return
	var thing := Beast.new()
	add_child(thing)
	thing.build("009",[0.3,1.8])
	thing.global_position = at
	thing.rotation.y = yaw
	thing.freeze_at(randf())
	thing.scale = Vector3.ONE*randf_range(0.9,1.02)
	_statues.append(thing)
	if _statues.size()>MOST_STATUES:
		var old = _statues.pop_front()
		if is_instance_valid(old):
			old.queue_free()


# ---------------------------------------------------------------- Größe

@rpc("authority","call_remote","reliable")
func _grow(id: int, size: float) -> void:
	_sizes[id] = size


func size_of(id: int) -> float:
	return float(_sizes.get(id,1.0))


# ---------------------------------------------------------------- Einheiten: Strahl und Behälter

@rpc("authority","call_remote","unreliable")
func _beams(hands: Array, prey: int, color: String) -> void:
	if facility.here==0:
		return
	_rays = _rays.filter(func(ray): return ray[1]!=prey)
	_rays.append([hands,prey,Color(color),0.45])


func _draw_beams(delta: float) -> void:
	for ray: Array in _rays.duplicate():
		ray[3] -= delta
		if ray[3]<=0.0:
			_rays.erase(ray)
	_web.visible = not _rays.is_empty()
	var view := get_viewport().get_camera_3d()
	if _rays.is_empty() or view==null:
		return
	var mesh := ImmediateMesh.new()
	for ray: Array in _rays:
		var prey: Dictionary = world.extras.all.get(int(ray[1]),{})
		if prey.is_empty() or not is_instance_valid(prey.actor):
			continue
		var goal: Vector3 = prey.actor.global_position
		var size: Array = prey.actor.get_meta("wesen",[0.3,1.6])
		if not _glow.has(ray[2]):
			_glow[ray[2]] = Build.light("#"+(ray[2] as Color).to_html(false),4.0)
			_glow[ray[2]].cull_mode = BaseMaterial3D.CULL_DISABLED
		var paint: StandardMaterial3D = _glow[ray[2]]
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,paint)
		for id in ray[0]:
			var hand: Dictionary = world.extras.all.get(int(id),{})
			if hand.is_empty() or not is_instance_valid(hand.actor):
				continue
			var from: Vector3 = hand.actor.global_position+Vector3.UP*1.25-hand.actor.global_basis.z*0.6
			var to := goal+Vector3(randf_range(-0.2,0.2),float(size[1])*randf_range(0.35,0.7),randf_range(-0.2,0.2))
			_line(mesh,view,from,to,0.018,7,0.12)
		# Drei Ringe schnüren das Ziel ein
		for ring in 3:
			var high := float(size[1])*(0.2+0.3*ring)+0.05*sin(Time.get_ticks_msec()*0.01+ring)
			var wide := float(size[0])*1.6+0.12
			var last := goal+Vector3(wide,high,0)
			for k in range(1,13):
				var turn := TAU*k/12.0
				var next := goal+Vector3(cos(turn)*wide,high+randf_range(-0.03,0.03),sin(turn)*wide)
				_line(mesh,view,last,next,0.010,1,0.0)
				last = next
		mesh.surface_end()
	_web.mesh = mesh


func _line(mesh: ImmediateMesh, view: Camera3D, from: Vector3, to: Vector3, wide: float, steps: int, wild: float) -> void:
	var last := from
	for k in steps:
		var next := from.lerp(to,(k+1.0)/steps)
		if k<steps-1:
			next += Vector3(randf_range(-wild,wild),randf_range(-wild,wild),randf_range(-wild,wild))
		var side := (next-last).cross(view.global_position-last).normalized()*wide
		for spot: Vector3 in [last-side,last+side,next+side,last-side,next+side,next-side]:
			mesh.surface_add_vertex(spot)
		last = next


## Der Behälter, in dem die Kreatur verschwindet: bleibt als Zeichen stehen, dass man hier sicher ist.
@rpc("authority","call_remote","reliable")
func _crate(at: Vector3, id: String, color: String) -> void:
	if facility.here==0:
		return
	var box := Node3D.new()
	add_child(box)
	box.global_position = at
	box.rotation.y = randf()*TAU
	var steel := Props.material("#4a4f54",0.5,0.35)
	var dark := Props.material("#1c1f22",0.4,0.5)
	var glow := Build.light(color,2.4)
	Props.box(box,Vector3(1.5,0.16,1.5),Vector3(0,0.08,0),dark)
	Props.box(box,Vector3(1.5,0.16,1.5),Vector3(0,1.72,0),dark)
	Props.box(box,Vector3(1.28,1.5,1.28),Vector3(0,0.9,0),steel)
	for side: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		Props.box(box,Vector3(0.14,1.5,0.14),Vector3(side.x*0.66,0.9,side.y*0.66),dark)
		Props.box(box,Vector3(0.03,1.2,0.03),Vector3(side.x*0.735,0.9,side.y*0.735),glow)
	Props.box(box,Vector3(0.62,0.20,0.03),Vector3(0,1.22,-0.655),glow)
	Props.box(box,Vector3(0.20,0.10,0.20),Vector3(0,1.85,0),glow)
	var sign := Label3D.new()
	sign.text = id+"\nGESICHERT"
	sign.font_size = 64
	sign.pixel_size = 0.0032
	sign.modulate = Color("#e8e4d8")
	sign.position = Vector3(0,0.72,-0.66)
	sign.rotation.y = PI
	box.add_child(sign)
	box.scale = Vector3(1,0.02,1)
	box.create_tween().tween_property(box,"scale",Vector3.ONE,0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_crates.append(box)
	if _crates.size()>8:
		_crates.pop_front().queue_free()


# ---------------------------------------------------------------- Einzelne Spieler

func deafen(peer: int, seconds: float) -> void:
	_one(peer,&"_deafen",[seconds])


@rpc("authority","call_remote","reliable")
func _deafen(seconds: float) -> void:
	_deaf = maxf(_deaf,seconds)
	facility.horror.fear = 1.0
	Sounds.play_effect(world,&"facility_ears",4.0)
	facility.horror.effect("text:Du hörst nichts mehr.",3.0)
	if _muffle==null:
		_muffle = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(0,_muffle)
	_muffle.cutoff_hz = 240.0


func _hear_again() -> void:
	_deaf = 0.0
	if _muffle==null:
		return
	for i in range(AudioServer.get_bus_effect_count(0)-1,-1,-1):
		if AudioServer.get_bus_effect(0,i)==_muffle:
			AudioServer.remove_bus_effect(0,i)
	_muffle = null


func infect(peer: int, kind: String) -> void:
	if _ill.has(peer):
		return
	_ill[peer] = kind
	_one(peer,&"_infect",[kind])


@rpc("authority","call_remote","reliable")
func _infect(kind: String) -> void:
	_sick = kind
	_sick_left = 75.0
	_sick_tick = 3.0
	var me: CharacterBody3D = facility._me()
	_last_health = me.health if me else 100
	facility.horror.effect("text:"+{"008":"Gebissen. Du brauchst Verbandszeug, und zwar schnell.","217":"In dir tickt etwas. Du brauchst Verbandszeug."}[kind],4.5)


func cure() -> void:
	_sick = ""


@rpc("any_peer","call_remote","reliable")
func _over(died: bool, at: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	peer = peer if peer>0 else multiplayer.get_unique_id()
	if not _ill.has(peer):
		return
	var kind: String = _ill[peer]
	_ill.erase(peer)
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if died and player and facility.run.get("on",false) and facility.level_at(at)==1 and player.global_position.distance_to(at)<12.0:
		facility.crew.breeds.rise(kind,1,at,4.0)


func _report(died: bool, at: Vector3) -> void:
	_sick = ""
	if multiplayer.is_server():
		_over(died,at)
	else:
		_over.rpc_id(1,died,at)


func asleep(peer: int) -> bool:
	return facility.now()<float(_asleep.get(peer,0.0))


## Traum: graue, schwankende Welt mit Ausgängen, die es nicht gibt. Danach wacht man woanders auf.
func dream(peer: int, at: Vector3, night: int) -> void:
	_asleep[peer] = facility.now()+14.0
	_one(peer,&"_dreaming",[at,night])


@rpc("authority","call_remote","reliable")
func _dreaming(at: Vector3, night: int) -> void:
	var me: CharacterBody3D = facility._me()
	if not me or me.health<=0 or _dream>0.0 or facility.here!=1:
		return
	_dream = 11.0
	_wake = at
	Sounds.play_effect(world,&"facility_dream",2.0)
	facility.horror.effect("text:"+["Schlaf gut.","Wieder hier?","Diesmal bleibst du."][(night-1)%3],3.0)
	var there: Plan = facility.plan(1)
	for i in 3:
		var cell := there.somewhere(there.cell_of(me.global_position),2,6)
		if cell.x>=0:
			_doors.append(_false_door(there,cell))


func _false_door(there: Plan, cell: Vector2i) -> Node3D:
	var door := Node3D.new()
	add_child(door)
	door.global_position = there.place(cell)
	var me: CharacterBody3D = facility._me()
	var way: Vector3 = me.global_position-door.global_position
	door.rotation.y = atan2(-way.x,-way.z)
	var white := Build.light("#eaf2ff",1.5)
	Props.box(door,Vector3(1.0,2.1,0.04),Vector3(0,1.05,0),white)
	for side: float in [-1.0,1.0]:
		Props.box(door,Vector3(0.12,2.25,0.14),Vector3(side*0.56,1.12,0),Props.material("#3a4046"))
	Props.box(door,Vector3(1.24,0.12,0.14),Vector3(0,2.25,0),Props.material("#3a4046"))
	Props.box(door,Vector3(0.7,0.24,0.06),Vector3(0,2.50,0),Build.light("#1c9a48",1.2))
	var sign := Label3D.new()
	sign.text = "AUSGANG"
	sign.font_size = 48
	sign.pixel_size = 0.0028
	sign.position = Vector3(0,2.50,-0.04)
	sign.rotation.y = PI
	door.add_child(sign)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#dfeaff")
	lamp.light_energy = 2.0
	lamp.omni_range = 6.0
	lamp.position = Vector3(0,1.3,-0.7)
	door.add_child(lamp)
	return door


func _wake_up(move: bool) -> void:
	_dream = 0.0
	for door in _doors:
		if is_instance_valid(door):
			door.queue_free()
	_doors.clear()
	if facility and facility.horror:
		facility.horror.dream = 0.0
	if move and _wake.is_finite():
		facility._dragged(_wake,0,"text:Du bist wach. Glaubst du.")
	_wake = Vector3.INF


# ---------------------------------------------------------------- Laufend

func _process(delta: float) -> void:
	if not world or not world.in_game:
		return
	if facility.here>0 or not ice.is_empty():
		_draw_ice(delta)
	if facility.here>0:
		_draw_beams(delta)
	elif _web.visible:
		_rays.clear()
		_web.hide()


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	_me_too(delta)
	if not multiplayer.is_server() or not facility.run.get("on",false):
		return
	facility.crew.response.watch(delta)
	_host_check -= delta
	if _host_check>0.0:
		return
	_host_check = 0.4
	if ice.is_empty():
		return
	if not facility.crew.locals().any(func(record): return record.data.get("id","")=="objekt/009" and record.actor.health>0):
		thaw(2)
		return
	for record in facility.cast():
		if not is_instance_valid(record.actor) or record.actor.health<=0 or int(record.data.get("level",0))!=1 or record.data.get("side","") in ["objekt","klein"] or not on_ice(record.actor.global_position):
			continue
		if record.data.get("task","")=="009" or "kaelte" in record.data.row.get("traits",[]) or "robot" in record.data.row.get("traits",[]):
			continue
		record.data.chill = float(record.data.get("chill",0.0))+0.4
		if float(record.data.chill)>1.4:
			var at: Vector3 = record.actor.global_position
			tell(&"_statue",[at,record.actor.rotation.y])
			facility.noise(&"facility_ice",at,34.0,4.0)
			if randf()<0.5:
				facility.noise(&"facility_scream_%d" % randi_range(1,2),at,34.0,0.0)
			facility.dismiss(record.id)


func _me_too(delta: float) -> void:
	var me: CharacterBody3D = facility._me()
	if not me:
		return
	if _deaf>0.0:
		_deaf -= delta
		if _muffle:
			_muffle.cutoff_hz = lerpf(9000.0,240.0,smoothstep(0.0,3.0,_deaf))
		if _deaf<=0.0 or facility.here==0:
			_hear_again()
	if facility.here==0:
		if _sick!="":
			_report(false,Vector3.ZERO)
		if _dream>0.0:
			_wake_up(false)
		_cold = 0.0
		return
	if _dream>0.0:
		_dream -= delta
		facility.horror.dream = clampf(minf(_dream,11.0-_dream)*1.4,0.0,1.0)
		for door in _doors.duplicate():
			if is_instance_valid(door) and me.global_position.distance_to(door.global_position+Vector3.UP)<2.3:
				_doors.erase(door)
				door.queue_free()
				Sounds.play_effect(world,&"facility_laugh",0.0)
				facility.horror.effect("text:Da war nie eine Tür.",2.0)
		if _dream<=0.0 or me.health<=0:
			_wake_up(me.health>0)
	if _sick!="":
		_fever(me,delta)
	# Eis unter den Füßen
	if me.health>0 and me.is_on_floor() and on_ice(me.global_position):
		if _cold<=0.0:
			facility.horror.effect("kaelte",1.4)
			Sounds.play_effect(world,&"facility_ice",0.0)
		_cold += delta
		_bite -= delta
		if _bite<=0.0:
			_bite = 0.5
			facility.horror.effect("frost",0.9)
			if _cold>0.5:
				me.apply_damage(4 if _cold<3.0 else 9,me.global_position)
				if me.health<=0:
					_ask_statue(me)
	else:
		_cold = maxf(0.0,_cold-delta*2.0)


func _ask_statue(me: CharacterBody3D) -> void:
	if multiplayer.is_server():
		tell(&"_statue",[me.global_position-Vector3.UP*0.92,me.rotation.y])


## Fieber: kleine Schäden, bis man sich verbindet. Jede Heilung hilft.
func _fever(me: CharacterBody3D, delta: float) -> void:
	if me.health<=0:
		_report(true,me.global_position-Vector3.UP*0.92)
		return
	if me.health>=_last_health+8:
		facility.horror.effect("text:Es geht dir besser.",2.5)
		_report(false,Vector3.ZERO)
		return
	_last_health = me.health
	_sick_left -= delta
	_sick_tick -= delta
	if _sick_tick<=0.0:
		_sick_tick = 2.4
		if _sick=="217":
			Sounds.play_effect(world,&"facility_tick",2.0)
		else:
			Sounds.play_effect(world,&"facility_heart",0.0)
		facility.horror.effect("fieber",1.6)
		me.apply_damage(1,me.global_position)
		_last_health = me.health
	if _sick_left<=0.0:
		_report(false,Vector3.ZERO)
