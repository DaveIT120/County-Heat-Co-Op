extends Node3D
## Die Kanäle: ein Dungeon unter beiden Städten. Fast jede Straße hat einen Gullideckel (F: hinunter), und unten führt
## fast unter jeder Straße eine Leiter wieder hinauf. Ebene 1 liegt genau unter dem Straßennetz, darunter kommen sieben
## tiefere Ebenen (canal_plan.gd). Auf jeder steht irgendwo eine Leiter zur Oberfläche: Wer sie einmal öffnet, kommt über
## jeden Gullideckel direkt wieder dorthin. Wer hier wohnt und wer hinterherkommt, steht in canal_people.gd.
## Gebaut werden nur Stücke rund um Spieler, höchstens eins je Bild, jedes ist ein einziges Mesh.

const Plan := preload("res://canal_plan.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const CHUNK := 14
const SEE := 48.0
const KEEP := 78.0
const LAMPS := 6
const BODY := 0.95
const Chart := preload("res://canal_chart.gd")

var world: Node3D
var people: Node3D
## Ebene -> Plan, entsteht beim ersten Gebrauch
var plans := {}
## Ebenen, deren Leiter schon offen ist (gemeinsam, im Spielstand)
var opened: Array[int] = []
## Spieler -> Ort des zuletzt benutzten Gullideckels
var holes := {}
var chart := Chart.new()
var happenings: Node3D
var trip: CanvasLayer
var _chunks := {}
var _queue: Array = []
var _fade := ColorRect.new()
var _moving := false
var _inside := 0
var _far := Vector2(4000,4000)
var _environment := Environment.new()
var _lamps: Array[OmniLight3D] = []
var _paint := ShaderMaterial.new()
var _cells := {}
var _tick := 0.0
var _covers: Node3D


func setup(owner: Node3D) -> void:
	world = owner
	name = "Canals"
	_paint.shader = preload("res://canal_wall.gdshader")
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.fog_enabled = true
	_environment.fog_density = 0.016
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(_fade)
	_fade.color = Color.TRANSPARENT
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in LAMPS:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 17.0
		lamp.omni_attenuation = 0.9
		lamp.shadow_enabled = false
		lamp.hide()
		add_child(lamp)
		_lamps.append(lamp)
	_place_covers()
	people = preload("res://canal_people.gd").new()
	add_child(people)
	people.setup(world,self)
	chart.canals = self
	happenings = preload("res://canal_happenings.gd").new()
	add_child(happenings)
	happenings.setup(world,self)
	trip = preload("res://canal_trip.gd").new()
	add_child(trip)
	trip.setup(world,self)


func reset_session() -> void:
	opened = []
	holes = {}
	chart.reset()
	people.reset_session()
	happenings.reset_session()
	trip.reset_session()


func plan(level: int) -> Plan:
	if not plans.has(level):
		var made := Plan.new()
		if level==1:
			made.trace(world.get_node("Landscape").roads)
		else:
			made.dig(level)
		plans[level] = made
	return plans[level]


## Ebene an diesem Ort, 0 = nicht hier unten.
func level_at(at: Vector3) -> int:
	if at.x<7000.0:
		return 0
	for level: int in plans:
		if plans[level].contains(at):
			return level
	return 0


func contains(at: Vector3) -> bool:
	return level_at(at)>0


## Ort an der Oberfläche: Ebene 1 genau darüber, tiefer der Schacht, durch den er gekommen ist.
func surface(player: Node3D) -> Vector3:
	var level := level_at(player.global_position)
	if level==0:
		return player.global_position
	if level==1:
		var there := player.global_position-Plan.UNDER
		return Vector3(there.x,BODY,there.z)
	return holes.get(player.get_multiplayer_authority(),Vector3(12,BODY,6))


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


# ---------------------------------------------------------------- Oben: Gullideckel

func _place_covers() -> void:
	var first := plan(1)
	# Hinter manchen Reihenhäusern reicht der Anbau bis an die neue Straße: dort kein Deckel.
	first.shafts = first.shafts.filter(func(shaft):
		var site: Node3D = world.city.nearest_building(shaft[2],8.0)
		if not site:
			return true
		var local: Vector3 = site.to_local(shaft[2])
		return absf(local.x)>site.footprint.x*0.5+0.8 or local.z<-site.footprint.y*0.5-7.0 or local.z>site.footprint.y*0.5+1.2)
	var fields := {}
	for i in first.shafts.size():
		var at: Vector3 = first.shafts[i][2]
		at.y = world.population._pavement(Vector2(at.x,at.z)).y-0.015
		first.shafts[i][2] = at
		_cells.get_or_add(Vector2i(floori(at.x/32.0),floori(at.z/32.0)),[]).append(i)
		fields.get_or_add(Vector2i(floori(at.x/160.0),floori(at.z/160.0)),[]).append(i)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.6
	paint.metallic = 0.25
	var mesh := _cover_mesh()
	_covers = Node3D.new()
	_covers.name = "Gullideckel"
	add_child(_covers)
	# Felder mit Sichtweite: Einen Deckel sieht man nur aus der Nähe.
	for field: Vector2i in fields:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = fields[field].size()
		var middle := Vector3((field.x+0.5)*160.0,0,(field.y+0.5)*160.0)
		for i in fields[field].size():
			var shaft: Array = first.shafts[fields[field][i]]
			batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,float(shaft[3])),shaft[2]-middle))
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.position = middle
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 180.0
		_covers.add_child(node)


static func _cover_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var disc := CylinderMesh.new()
	disc.radial_segments = 16
	disc.rings = 0
	disc.height = 1.0
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	var bar := BoxMesh.new()
	var parts := [[disc,Vector3(1.24,0.03,1.24),Vector3.ZERO,Color("#8b9092")],[disc,Vector3(1.06,0.04,1.06),Vector3(0,0.004,0),Color("#3c4346")]]
	for i in 5:
		parts.append([bar,Vector3(0.80-absf(i-2)*0.16,0.02,0.06),Vector3(0,0.026,-0.32+i*0.16),Color("#596165")])
	parts.append([bar,Vector3(0.24,0.022,0.24),Vector3(0,0.028,0),Color("#c9a23a")])
	for part in parts:
		var arrays: Array = part[0].get_mesh_arrays()
		tool.set_color(part[3])
		for index in arrays[Mesh.ARRAY_INDEX]:
			tool.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
			tool.add_vertex((arrays[Mesh.ARRAY_VERTEX][index] as Vector3)*(part[1] as Vector3)+(part[2] as Vector3))
	tool.index()
	return tool.commit()


## Auch die eckigen Gullis an den Kreuzungen führen hinunter: Es gilt der Schacht, der am nächsten liegt.
func _gully_near(at: Vector3) -> int:
	for key: String in world.storage._outside:
		if key.begins_with("gully_") and is_instance_valid(world.storage._outside[key]) and at.distance_to(world.storage._outside[key].global_position+Vector3.UP*0.9)<1.7:
			var best := -1
			var gap := INF
			for i in plan(1).shafts.size():
				var there: float = at.distance_squared_to(plan(1).shafts[i][2])
				if there<gap:
					gap = there
					best = i
			return best
	return -1


func _cover_near(at: Vector3, reach := 1.7) -> int:
	var middle := Vector2i(floori(at.x/32.0),floori(at.z/32.0))
	var best := -1
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in _cells.get(middle+Vector2i(x,z),[]):
				var gap: float = at.distance_to(plan(1).shafts[i][2]+Vector3.UP*0.9)
				if gap<reach:
					reach = gap
					best = i
	return best if best>=0 else _gully_near(at)


# ---------------------------------------------------------------- Angebote am Ort (F)

func offers(player: CharacterBody3D) -> Array:
	var here := player.global_position
	var level := level_at(here)
	if level>0:
		var extra: Array = happenings.offers(player)
		if not extra.is_empty():
			return extra
	if level==0:
		if here.x>6000.0 or here.y<-3.0 or _cover_near(here)<0:
			return []
		var rows := [{"id":"in","text":"In die Kanalisation","sign":"down"}]
		var deep := opened.duplicate()
		deep.sort()
		for floor: int in deep:
			rows.append({"id":"floor/%d" % floor,"text":"Leiter · Ebene %d, %s" % [floor,Plan.THEMES[floor-1].name],"sign":"down"})
		return rows
	var here_plan := plan(level)
	var near := func(spot: Array) -> bool: return not spot.is_empty() and here.distance_to(here_plan.place(spot[0])+Vector3.UP*0.9)<2.3
	if level==1:
		for spot in here_plan.shafts:
			if near.call(spot):
				return [{"id":"out","text":"Hinauf auf die Straße","sign":"lift"}]
	elif near.call(here_plan.up):
		return [{"id":"up","text":"Zurück zu Ebene %d" % (level-1),"sign":"lift"}]
	if near.call(here_plan.ladder):
		return [{"id":"ladder","text":"Hinauf an die Oberfläche" if level in opened else "Leiter öffnen: Abkürzung zu Ebene %d" % level,"sign":"lift"}]
	for spot in here_plan.downs:
		if near.call(spot):
			return [{"id":"down","text":"Hinab zu Ebene %d, %s" % [level+1,Plan.THEMES[level].name],"sign":"down"}]
	return []


func act(player: CharacterBody3D, id: String) -> void:
	if _moving or not offers(player).any(func(row): return row.id==id):
		return
	if id.begins_with("ev/"):
		happenings.act(player,id)
		return
	var level := level_at(player.global_position)
	if level==0:
		var cover := _cover_near(player.global_position)
		var top: Vector3 = plan(1).shafts[cover][2]+Vector3.UP*BODY
		_note_hole(top)
		if id=="in":
			_go(player,1,plan(1).shafts[cover])
		else:
			var floor := int(id.trim_prefix("floor/"))
			_go(player,floor,plan(floor).ladder)
		return
	match id:
		"out":
			for spot in plan(1).shafts:
				if player.global_position.distance_to(plan(1).place(spot[0])+Vector3.UP*0.9)<2.3:
					_climb_out(player,spot[2]+Vector3.UP*BODY,float(spot[3]))
					return
		"ladder":
			if level in opened:
				_climb_out(player,surface(player),0.0)
			elif multiplayer.is_server():
				_open_ladder(level)
			else:
				_ask_ladder.rpc_id(1,level)
		"up":
			if level==2:
				# Zu dem Abstieg, der dem eigenen Schacht am nächsten liegt.
				var home := surface(player)
				var best: Array = plan(1).downs[0]
				for spot in plan(1).downs:
					if (plan(1).place(spot[0])-Plan.UNDER).distance_to(home)<(plan(1).place(best[0])-Plan.UNDER).distance_to(home):
						best = spot
				_go(player,1,best)
			else:
				_go(player,level-1,plan(level-1).downs[0])
		"down":
			_note_hole(surface(player))
			_go(player,level+1,plan(level+1).up)


func _note_hole(top: Vector3) -> void:
	holes[multiplayer.get_unique_id()] = top
	if not multiplayer.get_peers().is_empty():
		_receive_hole.rpc(top)


@rpc("any_peer","call_remote","reliable")
func _receive_hole(top: Vector3) -> void:
	if top.is_finite() and maxf(absf(top.x),absf(top.z))<2100.0:
		holes[multiplayer.get_remote_sender_id()] = top


@rpc("any_peer","call_remote","reliable")
func _ask_ladder(level: int) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_remote_sender_id())) as CharacterBody3D
	if multiplayer.is_server() and player and level_at(player.global_position)==level and player.global_position.distance_to(plan(level).place(plan(level).ladder[0]))<4.5:
		_open_ladder(level)


func _open_ladder(level: int) -> void:
	if level in opened or level<2 or level>Plan.DEPTHS:
		return
	_ladder_open(level)
	if not multiplayer.get_peers().is_empty():
		_ladder_open.rpc(level)
	world.world_xp.gain(10,"Leiter zu Ebene %d geöffnet" % level)


@rpc("authority","call_remote","reliable")
func _ladder_open(level: int) -> void:
	if level not in opened:
		opened.append(level)
	var me := _me()
	if me:
		me.gear.notice("Leiter offen: Ebene %d erreichst du jetzt über jeden Gullideckel." % level)
		if level_at(me.global_position)==level:
			Sounds.play_effect(me,&"latch",-2.0,0.6)


func sync_peer(peer: int) -> void:
	_receive_state.rpc_id(peer,opened,holes,chart.export_state())
	happenings.sync_peer(peer)


@rpc("authority","call_remote","reliable")
func _receive_state(floors: Array, tops: Dictionary, pages: Dictionary) -> void:
	import_state(floors)
	chart.import_state(pages)
	holes = tops


func import_state(floors: Variant) -> void:
	opened = []
	if floors is Array:
		for level in floors:
			if level is int and level>=2 and level<=Plan.DEPTHS and level not in opened:
				opened.append(level)


# ---------------------------------------------------------------- Hinein und hinaus

func _go(player: CharacterBody3D, level: int, spot: Array) -> void:
	var there := plan(level)
	var yaw := atan2(float(spot[1].x),float(spot[1].y))
	_travel(player,there.place(spot[0])+Vector3.UP*BODY-Vector3(spot[1].x,0,spot[1].y)*0.5,yaw,level)


func _climb_out(player: CharacterBody3D, at: Vector3, yaw: float) -> void:
	at.y = world.population._pavement(Vector2(at.x,at.z)).y+BODY
	_travel(player,at,yaw,0)


func _travel(player: CharacterBody3D, at: Vector3, yaw: float, level: int) -> void:
	var before := level_at(player.global_position)
	_moving = true
	player.input_enabled = false
	Sounds.play_effect(player,&"latch",-8.0,0.7)
	var tween := create_tween()
	tween.tween_property(_fade,"color",Color.BLACK,0.35)
	tween.tween_callback(func():
		if not is_instance_valid(player):
			return
		if level>0:
			_need(level,at,30.0)
			while not _queue.is_empty():
				_build_next()
		player.teleport_on_foot(at)
		player._view_yaw = yaw
		player.rotation.y = yaw
		player.camera.rotation.x = 0.0
		player._sync_cameras())
	tween.tween_interval(trip.swallow(_fade) if before==0 and level>0 else 0.25)
	tween.tween_property(_fade,"color",Color.TRANSPARENT,0.45)
	tween.tween_callback(func():
		_moving = false
		if is_instance_valid(player):
			player.input_enabled = world._active_panel==null
			if level>0:
				player.gear.notice("Ebene %d · %s" % [level,Plan.THEMES[level-1].name])
			elif before>0:
				player.gear.notice("Frische Luft. Der Rausch lässt langsam nach."))


## Kameras auf das Licht hier unten umstellen. true = Spieler ist hier.
func view(player: Node3D) -> bool:
	var level := level_at(player.global_position)
	if level!=_inside:
		if _inside==0:
			_far = Vector2(player.camera.far,player.third_person_camera.far)
		_inside = level
		if level>0:
			player.camera.far = 130.0
			player.third_person_camera.far = 130.0
			var lamp := Color(Plan.THEMES[level-1].lamp)
			_environment.background_color = lamp.darkened(0.965)
			_environment.fog_light_color = lamp.darkened(0.93)
			_environment.ambient_light_color = lamp.lerp(Color("#c4ccd2"),0.55)
			_environment.ambient_light_energy = 0.95
		else:
			player.camera.far = _far.x
			player.third_person_camera.far = _far.y
			player.camera.environment = null
			player.third_person_camera.environment = null
			for light in _lamps:
				light.hide()
	if level>0:
		_environment.ambient_light_energy = move_toward(_environment.ambient_light_energy,0.16 if happenings.dark() and int(happenings.state.level)==level else 0.95,get_process_delta_time()*1.6)
		player.camera.environment = _environment
		player.third_person_camera.environment = _environment
	return level>0


# ---------------------------------------------------------------- Bauen

func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	if not _queue.is_empty():
		_build_next()
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.25
	var spots := []
	for player: CharacterBody3D in world.players.get_children():
		if not multiplayer.is_server() and player!=_me():
			continue
		var level := level_at(player.global_position)
		if level>0:
			spots.append([level,player.global_position])
			_need(level,player.global_position,SEE)
	for player: CharacterBody3D in world.players.get_children():
		var level := level_at(player.global_position)
		if level>0 and chart.explore(level,player.global_position,player.get_multiplayer_authority()) and player==_me() and level>1:
			var count := chart.share(level)
			player.gear.notice("Raum entdeckt · %d von %d auf Ebene %d" % [count.x,count.y,level])
	if _chunks.is_empty():
		return
	for key: Vector3i in _chunks.keys():
		var middle := _middle(key)
		if not spots.any(func(spot): return spot[0]==key.x and middle.distance_to(Vector3(spot[1].x,middle.y,spot[1].z))<KEEP):
			_chunks[key].queue_free()
			_chunks.erase(key)
			break
	if _inside>0 and _me():
		_shine(_me().global_position)


func _middle(key: Vector3i) -> Vector3:
	return plan(key.x).base+Vector3((key.y+0.5)*CHUNK*Plan.CELL,0,(key.z+0.5)*CHUNK*Plan.CELL)


func _need(level: int, at: Vector3, reach: float) -> void:
	var there := plan(level)
	var wide := CHUNK*Plan.CELL
	var low := Vector2i(floori((at.x-reach-there.base.x)/wide),floori((at.z-reach-there.base.z)/wide)).clamp(Vector2i.ZERO,there.size/CHUNK)
	var high := Vector2i(floori((at.x+reach-there.base.x)/wide),floori((at.z+reach-there.base.z)/wide)).clamp(Vector2i.ZERO,there.size/CHUNK)
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var key := Vector3i(level,x,z)
			if not _chunks.has(key) and key not in _queue:
				_queue.append(key)
	if _queue.size()>1:
		_queue.sort_custom(func(a,b): return _middle(a).distance_squared_to(at)<_middle(b).distance_squared_to(at))


var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tint: Color) -> void:
	_v.append_array([a,b,c,a,c,d])
	for i in 6:
		_n.append(normal)
		_c.append(tint)


## Quader aus sechs Flächen; tint.a ist die Art (canal_wall.gdshader)
func _box(at: Vector3, size: Vector3, tint: Color, turn := Basis.IDENTITY) -> void:
	for axis in 3:
		for side in [-1.0,1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var u := Vector3.ZERO
			u[(axis+1)%3] = 1.0
			var w := out.cross(u)
			var middle := at+turn*(out*size*0.5)
			var x := turn*(u*size*0.5)
			var y := turn*(w*size*0.5)
			_quad(middle-x-y,middle-x+y,middle+x+y,middle+x-y,turn*out,tint)


func _build_next() -> void:
	var key: Vector3i = _queue.pop_front()
	if _chunks.has(key):
		return
	var there := plan(key.x)
	var theme := there.theme()
	var high: float = theme.high
	var origin := Vector2i(key.y,key.z)*CHUNK
	var root := StaticBody3D.new()
	root.name = "Kanal_%d_%d_%d" % [key.x,key.y,key.z]
	root.collision_mask = 0
	add_child(root)
	root.position = there.base+Vector3(origin.x*Plan.CELL,0,origin.y*Plan.CELL)
	_chunks[key] = root
	_v.clear()
	_n.clear()
	_c.clear()
	var lamps := []
	var wall := Color(Color(theme.wall),0.25 if float(theme.brick)>0.5 else 0.5)
	var ground := Color(Color(theme.floor),0.5)
	var roof := Color(Color(theme.wall).darkened(0.25),0.5)
	var water := Color({4:Color("#3b2f56"),6:Color("#5a3a20"),7:Color("#1f5a48"),8:Color("#5a1f22")}.get(key.x,Color("#31402a")),0.75)
	var lens := Color(Color(theme.lamp),1.0)
	var metal := Color(Color("#59524a"),0.0)
	var size := Plan.CELL
	var solid := func(at: Vector3, dims: Vector3) -> void:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = dims
		shape.shape = box
		shape.position = at
		root.add_child(shape)
	var any := false
	for z in CHUNK:
		var run := -1
		for x in CHUNK+1:
			var cell := origin+Vector2i(x,z)
			var kind := there.at(cell) if x<CHUNK else -1
			var edge: bool = x<CHUNK and (kind==Plan.ROCK and _beside_open(there,cell) or kind==Plan.PILLAR and float(theme.high)<0.0)
			if edge and run<0:
				run = x
			elif not edge and run>=0:
				solid.call(Vector3((run+x)*0.5*size,high*0.5,(z+0.5)*size),Vector3((x-run)*size,high,size))
				run = -1
			if x>=CHUNK or kind==Plan.ROCK:
				continue
			any = true
			var a := Vector3(x*size,0,z*size)
			var hashed := absi(hash(Vector3i(cell.x,cell.y,key.x)))
			var level := 0.045 if kind==Plan.WATER else 0.0
			_quad(a+Vector3(0,level,0),a+Vector3(size,level,0),a+Vector3(size,level,size),a+Vector3(0,level,size),Vector3.UP,water if kind==Plan.WATER else ground)
			_quad(a+Vector3(0,high,size),a+Vector3(size,high,size),a+Vector3(size,high,0),a+Vector3(0,high,0),Vector3.DOWN,roof)
			var middle := a+Vector3(size*0.5,0,size*0.5)
			if kind==Plan.PILLAR:
				_box(middle+Vector3.UP*high*0.5,Vector3(0.95,high,0.95),wall)
				_box(middle+Vector3.UP*0.2,Vector3(1.25,0.4,1.25),Color(metal,0.5))
				_box(middle+Vector3.UP*(high-0.2),Vector3(1.25,0.4,1.25),Color(metal,0.5))
				solid.call(middle+Vector3.UP*high*0.5,Vector3(1.0,high,1.0))
				if key.x==3 and hashed%3==0:
					_box(middle+Vector3(0,1.2,0),Vector3(1.0,0.35,1.0),Color(Color("#c2a02c"),0.0))
				if hashed%4==0:
					_lamp_at(lamps,middle,Vector2i(0,1),high,lens,metal,0.62)
				continue
			for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				if there.at(cell+way)!=Plan.ROCK:
					continue
				_wall(there,cell,way,middle,high,wall,metal,lens,lamps,hashed,key.x)
			_litter(there,cell,middle,hashed,key.x,solid)
	for spot: Vector2i in there.scenes:
		if Rect2i(origin,Vector2i.ONE*CHUNK).has_point(spot):
			_scene(there.scenes[spot],Vector3((spot.x-origin.x+0.5)*size,0,(spot.y-origin.y+0.5)*size),absi(hash(spot)),lamps,solid)
	# Auch am Rand zu Nachbarstücken steht die Wand: deren Felsfelder bauen sich selbst.
	if not any:
		return
	solid.call(Vector3(CHUNK*size*0.5,-0.25,CHUNK*size*0.5),Vector3(CHUNK*size,0.5,CHUNK*size))
	solid.call(Vector3(CHUNK*size*0.5,high+0.25,CHUNK*size*0.5),Vector3(CHUNK*size,0.5,CHUNK*size))
	_fixtures(there,origin,root,lamps,high)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(node)
	root.set_meta("lamps",lamps.map(func(at): return at+root.position))


static func _beside_open(there: Plan, cell: Vector2i) -> bool:
	for y in range(-1,2):
		for x in range(-1,2):
			if there.at(cell+Vector2i(x,y))!=Plan.ROCK:
				return true
	return false


func _wall(_there: Plan, cell: Vector2i, way: Vector2i, middle: Vector3, high: float, wall: Color, metal: Color, lens: Color, lamps: Array, hashed: int, level: int) -> void:
	var out := Vector3(way.x,0,way.y)
	var along := Vector3(-way.y,0,way.x)
	var half := Plan.CELL*0.5
	var foot := middle+out*half
	var top := high-0.7
	_quad(foot-along*half,foot-along*half+Vector3.UP*top,foot+along*half+Vector3.UP*top,foot+along*half,-out,wall)
	# Schräge zur Decke, dazu ein Sockel
	var lean := (-out+Vector3.DOWN*0.9).normalized()
	_quad(foot-along*half+Vector3.UP*top,foot-along*half-out*0.7+Vector3.UP*high,foot+along*half-out*0.7+Vector3.UP*high,foot+along*half+Vector3.UP*top,lean,wall.darkened(0.12))
	_box(foot-out*0.06+Vector3.UP*0.12,Vector3(absf(along.x)*Plan.CELL+absf(out.x)*0.12,0.24,absf(along.z)*Plan.CELL+absf(out.z)*0.12),Color(wall.darkened(0.3),0.5))
	var line := (cell.y*7+way.y) if way.x==0 else (cell.x*11+way.x)
	if posmod(line,3)!=0 and level!=7:
		var thick := 0.13 if posmod(line,2)==0 else 0.20
		_box(foot-out*0.22+Vector3.UP*(top-0.35),Vector3(absf(along.x)*Plan.CELL+absf(out.x)*thick,thick,absf(along.z)*Plan.CELL+absf(out.z)*thick),Color(metal.lightened(0.12) if thick<0.2 else Color("#5e4536"),0.0))
		if posmod((cell.x if way.x==0 else cell.y),3)==0:
			_box(foot-out*0.16+Vector3.UP*(top-0.35),Vector3(0.30,0.30,0.30),metal)
	if posmod((cell.x if way.x==0 else cell.y)+line,6 if level!=4 else 8)==0:
		_lamp_at(lamps,middle,way,high,lens,metal,half)
	if level==4 and hashed%3==0:
		for i in 3:
			var at := foot-out*(0.25+0.2*i)+along*(-0.7+0.6*i)
			var tall := 0.18+0.14*((hashed>>i)%4)
			_box(at+Vector3.UP*tall*0.5,Vector3(0.07,tall,0.07),Color(Color("#cfc3b4"),0.0))
			_box(at+Vector3.UP*tall,Vector3(0.26,0.09,0.26),Color(Color(["#8a4fd0","#c04fa0","#4f8ad0"][(hashed>>i)%3]),1.0))
	elif level==3 and posmod(cell.x+cell.y,5)==0:
		# Stahlträger wie in einer Werkhalle
		_box(foot-out*0.2+Vector3.UP*high*0.5,Vector3(0.34,high,0.34),Color(Color("#7a3a30"),0.0))
	elif level==5 and hashed%5==0:
		_box(foot-out*0.05+Vector3.UP*1.7,Vector3(absf(along.x)*1.5+0.06,0.95,absf(along.z)*1.5+0.06),Color(Color(["#b8493a","#d8b04a","#3f6f8a"][hashed%3]),0.5))


func _lamp_at(lamps: Array, middle: Vector3, way: Vector2i, high: float, lens: Color, metal: Color, gap: float) -> void:
	var out := Vector3(way.x,0,way.y)
	var at := middle+out*(gap-0.12)+Vector3.UP*minf(2.75,high-1.0)
	_box(at,Vector3(0.36,0.24,0.36)-out.abs()*0.14,metal)
	_box(at-out*0.10-Vector3.UP*0.05,Vector3(0.24,0.14,0.24),lens)
	lamps.append(at-out*0.55)


## Fässer, Kisten, Säcke, Abfall: nur an Wänden, damit die Mitte frei bleibt.
func _litter(there: Plan, cell: Vector2i, middle: Vector3, hashed: int, level: int, solid: Callable) -> void:
	if hashed%9!=0 or there.at(cell)!=Plan.FLOOR:
		return
	for spot in [there.up,there.ladder]+there.downs:
		if not spot.is_empty() and spot[0].distance_squared_to(cell)<9:
			return
	if cell in there.loot:
		return
	var out := Vector3.ZERO
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if there.at(cell+way)==Plan.ROCK:
			out = Vector3(way.x,0,way.y)
	if out==Vector3.ZERO:
		return
	if there.depth==1 and there.shafts.any(func(spot): return spot[0].distance_squared_to(cell)<5):
		return
	var at := middle+out*0.70
	match (hashed/9)%4:
		0:
			var tint := Color(Color(["#7a4a2c","#3f5f6b","#6b6a3a"][hashed%3]),0.0)
			for turn in 2:
				_box(at+Vector3.UP*0.45,Vector3(0.56,0.9,0.56),tint,Basis(Vector3.UP,turn*PI*0.25))
				_box(at+Vector3.UP*0.62,Vector3(0.60,0.05,0.60),tint.darkened(0.3),Basis(Vector3.UP,turn*PI*0.25))
			solid.call(at+Vector3.UP*0.45,Vector3(0.6,0.9,0.6))
		1:
			_box(at+Vector3.UP*0.36,Vector3(0.78,0.72,0.72),Color(Color("#8a6b3c"),0.0),Basis(Vector3.UP,0.2))
			_box(at+Vector3.UP*0.36,Vector3(0.82,0.10,0.76),Color(Color("#5f4828"),0.0),Basis(Vector3.UP,0.2))
			solid.call(at+Vector3.UP*0.36,Vector3(0.8,0.72,0.8))
		2:
			for i in 3:
				_box(at+Vector3((i-1)*0.36,0.17,0.1*i),Vector3(0.42,0.34,0.38),Color(Color(["#2b3034","#3a4a3a","#4a4038"][i]),0.0),Basis(Vector3.UP,i*0.8))
		3:
			for i in 5:
				_box(at+Vector3(sin(i*2.1)*0.5,0.03,cos(i*2.1)*0.35),Vector3(0.26,0.05,0.14),Color(Color(["#b9ad92","#8a3a30","#d0ccc0","#5a7a8a","#6a5a3a"][i]),0.0),Basis(Vector3.UP,i*1.3))


## Was mitten im Raum steht: Lager, Drogenküche, Schrein, Waffenkisten, Schrott, Kartenrunde, Käfig, Pilzgarten.
func _scene(kind: String, at: Vector3, seed_value: int, lamps: Array, solid: Callable) -> void:
	var paint := func(color: String, sort := 0.0) -> Color: return Color(Color(color),sort)
	var turn := Basis(Vector3.UP,(seed_value%8)*PI*0.25)
	var put := func(spot: Vector3, size: Vector3, tint: Color, more := 0.0) -> void: _box(at+turn*spot,size,tint,turn*Basis(Vector3.UP,more))
	match kind:
		"lager":
			# Feuertonne, Matratzen, Einkaufswagen voller Habe
			for i in 2:
				_box(at+Vector3.UP*0.42,Vector3(0.58,0.84,0.58),paint.call("#5a3a28"),Basis(Vector3.UP,i*PI*0.25))
			_box(at+Vector3.UP*0.88,Vector3(0.44,0.10,0.44),paint.call("#ff8a2a",1.0))
			for i in 3:
				_box(at+Vector3(sin(i*2.1)*0.10,1.02+0.10*i,cos(i*2.1)*0.10),Vector3(0.16-0.04*i,0.26,0.16-0.04*i),paint.call("#ffc24a",1.0),Basis(Vector3.UP,i*0.7))
			for i in 3:
				var way := i*TAU/3.0+0.5
				put.call(Vector3(cos(way)*1.75,0.09,sin(way)*1.75),Vector3(0.85,0.18,1.7),paint.call(["#6a6a72","#7a5a4a","#4a5a6a"][i]),way)
				put.call(Vector3(cos(way)*1.75,0.22,sin(way)*1.75)+Vector3(0,0,0.0),Vector3(0.80,0.08,0.9),paint.call(["#8a3a34","#3a5a44","#8a7a3a"][i]),way)
			lamps.append(at+Vector3.UP*1.5)
			solid.call(at+Vector3.UP*0.5,Vector3(0.8,1.0,0.8))
		"labor":
			put.call(Vector3(0,0.80,0),Vector3(2.3,0.07,0.95),paint.call("#8f959a"))
			for x in [-1.05,1.05]:
				for z in [-0.4,0.4]:
					put.call(Vector3(x,0.39,z),Vector3(0.06,0.78,0.06),paint.call("#5a6064"))
			for i in 7:
				var spot := Vector3(-0.95+i*0.31,0.84,0.12*(1 if i%2 else -1))
				var tint: String = ["#b04ae8","#5ae86a","#e84ab0","#4ac8e8"][(i+seed_value)%4]
				put.call(spot+Vector3.UP*0.09,Vector3(0.13,0.18,0.13),paint.call(tint,1.0),i*0.4)
				put.call(spot+Vector3.UP*0.24,Vector3(0.045,0.14,0.045),paint.call("#cfd8dc"))
			put.call(Vector3(0.75,1.12,-0.2),Vector3(0.05,0.62,0.05),paint.call("#cfd8dc"))
			put.call(Vector3(0.40,1.42,-0.2),Vector3(0.75,0.04,0.04),paint.call("#cfd8dc"))
			put.call(Vector3(-0.2,0.16,0.9),Vector3(0.55,0.32,0.45),paint.call("#d8c23a"),0.3)
			put.call(Vector3(0.55,0.20,0.95),Vector3(0.40,0.40,0.40),paint.call("#3a6a8a"),0.8)
			lamps.append(at+Vector3.UP*2.0)
			solid.call(at+Vector3.UP*0.5,Vector3(1.9,1.0,1.9))
		"schrein":
			for i in 3:
				_box(at+Vector3.UP*(0.12+0.22*i),Vector3(2.1-0.5*i,0.24,2.1-0.5*i),paint.call("#6b6660",0.5),Basis(Vector3.UP,0.1*i))
			_box(at+Vector3.UP*1.05,Vector3(0.20,0.62,0.20),paint.call("#d8ccb8"))
			for i in 3:
				_box(at+Vector3.UP*(1.36+0.09*i),Vector3(0.95-0.28*i,0.11,0.95-0.28*i),paint.call("#c02a5a" if i<2 else "#ff7ab0",1.0 if i==2 else 0.0),Basis(Vector3.UP,i*0.5))
			for i in 8:
				var way := i*TAU/8.0
				var spot := at+Vector3(cos(way)*0.92,0.27,sin(way)*0.92)
				_box(spot+Vector3.UP*0.07,Vector3(0.06,0.15,0.06),paint.call("#e8e0c8"))
				_box(spot+Vector3.UP*0.18,Vector3(0.03,0.06,0.03),paint.call("#ffc24a",1.0))
			lamps.append(at+Vector3.UP*2.1)
			solid.call(at+Vector3.UP*0.5,Vector3(1.7,1.0,1.7))
		"waffen":
			for i in 5:
				var spot := Vector3([-0.62,0.62,0.0,-0.5,0.4][i],[0.22,0.22,0.66,0.22,0.22][i],[0.0,0.05,0.0,0.75,0.8][i])
				put.call(spot,Vector3(1.05,0.42,0.52),paint.call("#4a5a34" if i%2==0 else "#5a5238"),0.06*(i-2))
				put.call(spot+Vector3(0,0.0,0.265),Vector3(0.36,0.14,0.01),paint.call("#e0d8b0"),0.06*(i-2))
			put.call(Vector3(0,0.91,0),Vector3(0.95,0.05,0.10),paint.call("#1e2022"),0.2)
			put.call(Vector3(0.1,0.94,0.1),Vector3(0.75,0.04,0.07),paint.call("#6a4a2a"),-0.3)
			for i in 9:
				put.call(Vector3(-0.8+0.2*i,0.015,-0.75-0.08*(i%3)),Vector3(0.09,0.03,0.03),paint.call("#c9a23a"),i*1.1)
			solid.call(at+Vector3.UP*0.45,Vector3(1.9,0.9,1.6))
		"schrott":
			put.call(Vector3(0,0.46,0),Vector3(1.55,0.50,2.3),paint.call("#7a4030"))
			put.call(Vector3(0,0.86,0.15),Vector3(1.30,0.36,1.15),paint.call("#5a3024"))
			put.call(Vector3(0,0.86,-0.45),Vector3(1.12,0.30,0.06),paint.call("#1a1e20"))
			for x in [-0.72,0.72]:
				for z in [-0.75,0.75]:
					put.call(Vector3(x,0.24,z),Vector3(0.16,0.44,0.44),paint.call("#17181a"))
			for i in 4:
				put.call(Vector3(-1.0+0.6*i,0.12,1.35),Vector3(0.42,0.24,0.30),paint.call(["#6a7074","#8a5a34","#4a4e52","#7a7040"][i]),i*0.9)
			solid.call(at+Vector3.UP*0.5,Vector3(1.9,1.0,2.2))
		"karten":
			_box(at+Vector3.UP*0.72,Vector3(1.15,0.07,1.15),paint.call("#2f5a3a"),Basis(Vector3.UP,0.4))
			_box(at+Vector3.UP*0.36,Vector3(0.30,0.70,0.30),paint.call("#5a4028"))
			for i in 9:
				_box(at+Vector3(sin(i*2.4)*0.38,0.765,cos(i*2.4)*0.38),Vector3(0.09,0.008,0.13),paint.call("#efe9de" if i%3 else "#b8382e"),Basis(Vector3.UP,i*0.8))
			for i in 3:
				_box(at+Vector3(sin(i*2.0)*0.22,0.84,cos(i*2.0)*0.22),Vector3(0.07,0.17,0.07),paint.call(["#3a6a3a","#7a4a1a","#3a5a7a"][i]))
			for i in 4:
				var way := i*TAU/4.0+0.4
				var chair := at+Vector3(cos(way),0,sin(way))*1.0
				_box(chair+Vector3.UP*0.24,Vector3(0.40,0.46,0.40),paint.call("#8a6b3c"),Basis(Vector3.UP,-way))
			solid.call(at+Vector3.UP*0.45,Vector3(1.8,0.9,1.8))
		"kaefig":
			_box(at+Vector3.UP*0.06,Vector3(2.0,0.12,2.0),paint.call("#4a4e52"))
			_box(at+Vector3.UP*2.1,Vector3(2.0,0.10,2.0),paint.call("#4a4e52"))
			for i in 9:
				for side in [-1.0,1.0]:
					var along := -0.96+0.24*i
					_box(at+Vector3(along,1.08,side*0.96),Vector3(0.045,1.95,0.045),paint.call("#6a6e72"))
					if i not in [3,4,5] or side<0.0:
						_box(at+Vector3(side*0.96,1.08,along),Vector3(0.045,1.95,0.045),paint.call("#6a6e72"))
			for i in 4:
				_box(at+Vector3(sin(i*1.9)*0.5,0.16,cos(i*1.9)*0.5),Vector3(0.34,0.05,0.07),paint.call("#e4dcc6"),Basis(Vector3.UP,i*1.3))
			_box(at+Vector3(0.2,0.22,-0.2),Vector3(0.18,0.19,0.20),paint.call("#e4dcc6"))
			solid.call(at+Vector3.UP*1.05,Vector3(2.0,2.1,2.0))
		"garten":
			for i in 11:
				var way := i*2.4
				var far := 0.18+0.10*i
				var tall := 0.35+0.17*((seed_value>>i)%5)+(0.9 if i==0 else 0.0)
				var spot := at+Vector3(cos(way)*far,0,sin(way)*far)
				var cap: String = ["#8a4fd0","#c04fa0","#4f8ad0","#d0643a"][(i+seed_value)%4]
				_box(spot+Vector3.UP*tall*0.5,Vector3(0.11,tall,0.11)*(1.0+0.5*float(i==0)),paint.call("#d8ccb8"))
				_box(spot+Vector3.UP*tall,Vector3(0.46,0.13,0.46)*(1.0+0.9*float(i==0)),paint.call(cap,1.0),Basis(Vector3.UP,i*0.5))
				_box(spot+Vector3.UP*(tall+0.10),Vector3(0.28,0.10,0.28)*(1.0+0.9*float(i==0)),paint.call(cap,1.0),Basis(Vector3.UP,i*0.9))
			lamps.append(at+Vector3.UP*2.2)
			solid.call(at+Vector3.UP*0.6,Vector3(1.5,1.2,1.5))


## Leitern, Treppen, Schilder
func _fixtures(there: Plan, origin: Vector2i, root: Node3D, lamps: Array, high: float) -> void:
	var here := Rect2i(origin,Vector2i.ONE*CHUNK)
	var rung := Color(Color("#b5a27a"),0.0)
	var ladders: Array = there.shafts.duplicate() if there.depth==1 else [there.ladder]
	for spot in ladders:
		if spot.is_empty() or not here.has_point(spot[0]):
			continue
		var out := Vector3(spot[1].x,0,spot[1].y)
		var along := Vector3(-out.z,0,out.x)
		var foot := there.place(spot[0])-root.position+out*(Plan.CELL*0.5-0.45)
		for side in [-0.28,0.28]:
			_box(foot+along*side+Vector3.UP*high*0.5,Vector3(0.07,high,0.07),rung)
		for i in floori(high/0.32):
			_box(foot+Vector3.UP*(0.3+i*0.32),along.abs()*0.56+Vector3(0.05,0.05,0.05),rung)
		# Tageslicht fällt durch den Schacht
		_box(foot-out*0.35+Vector3.UP*(high-0.03),Vector3(1.0,0.05,1.0),Color(Color("#dfeaf2"),1.0))
		lamps.append(foot-out*0.5+Vector3.UP*(high-0.9))
		if there.depth>1:
			_text(root,"LEITER",foot-out*0.05+Vector3.UP*2.6,out,Color("#9fe8b8"))
	var stairs := []
	for spot in there.downs:
		stairs.append([spot,"EBENE %d ▼" % (there.depth+1),Color("#ffb07a")])
	if not there.up.is_empty():
		stairs.append([there.up,"EBENE %d ▲" % (there.depth-1),Color("#cfe6ff")])
	for entry in stairs:
		var spot: Array = entry[0]
		if spot.is_empty() or not here.has_point(spot[0]):
			continue
		var out := Vector3(spot[1].x,0,spot[1].y)
		var along := Vector3(-out.z,0,out.x)
		var foot := there.place(spot[0])-root.position+out*(Plan.CELL*0.5)
		_box(foot-out*0.03+Vector3.UP*1.15,along.abs()*1.5+out.abs()*0.08+Vector3.UP*2.3,Color(Color("#070707"),0.0))
		for side in [-0.85,0.85]:
			_box(foot-out*0.10+along*side+Vector3.UP*1.2,Vector3(0.24,2.4,0.24),Color(Color("#6b6558"),0.5))
		_box(foot-out*0.10+Vector3.UP*2.45,along.abs()*1.95+out.abs()*0.26+Vector3.UP*0.26,Color(Color("#6b6558"),0.5))
		for i in 4:
			_box(foot-out*(0.10-0.02*i)+Vector3.UP*(0.62-i*0.17),along.abs()*1.4+out.abs()*0.10+Vector3.UP*0.04,Color(Color("#8a8372"),0.5))
		lamps.append(foot-out*0.9+Vector3.UP*2.5)
		_text(root,entry[1],foot-out*0.26+Vector3.UP*2.46,out,entry[2])


func _text(root: Node3D, word: String, at: Vector3, out: Vector3, tint: Color) -> void:
	var label := Label3D.new()
	label.text = word
	label.font_size = 48
	label.pixel_size = 0.0042
	label.outline_size = 10
	label.modulate = tint
	label.position = at
	label.rotation.y = atan2(-out.x,-out.z)
	label.visibility_range_end = 26.0
	root.add_child(label)


## Sechs echte Lampen wandern zu den nächsten Leuchten.
func _shine(at: Vector3) -> void:
	var near := []
	for key: Vector3i in _chunks:
		if key.x!=_inside:
			continue
		for lamp: Vector3 in _chunks[key].get_meta("lamps",[]):
			var gap := lamp.distance_squared_to(at)
			if gap<34.0*34.0:
				near.append([gap,lamp])
	near.sort_custom(func(a,b): return a[0]<b[0])
	var tint := Color(Plan.THEMES[_inside-1].lamp)
	for i in LAMPS:
		_lamps[i].visible = i<near.size()
		if i<near.size():
			_lamps[i].global_position = near[i][1]
			_lamps[i].light_color = tint
			var flicker := 0.05 if happenings.dark() and int(happenings.state.level)==_inside else 0.55+0.45*absf(sin(Time.get_ticks_msec()*0.011)) if absi(hash(near[i][1]))%7==0 else 1.0
			_lamps[i].light_energy = 6.5*flicker*(1.0-smoothstep(20.0,34.0,sqrt(float(near[i][0]))))
