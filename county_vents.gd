extends Node3D
## Lüftungsschächte (Netz aus vent_plan.gd). Die Gänge liegen weit unter der Karte, Haus für Haus an derselben Stelle
## wie oben, und werden nur gebaut, solange jemand drin ist. Hinein und hinaus kriecht man durch die unteren Gitter,
## durch die oberen schaut man ins Zimmer und springt hinunter. Polizisten kommen selten auch hier durch.

const Plan := preload("res://vent_plan.gd")
const Sounds := preload("res://field_audio.gd")
const ActionBox := preload("res://action_box.gd")
const Bindings := preload("res://keybindings.gd")
const BASE := -300.0
const LAYER := 2
const BODY := 0.92
const REACH := 1.5
const INTO := 1.70
const STEEL := Color("#59666a")
## Ein festes Gitter abschrauben dauert. Danach bleibt es lose.
const UNSCREW := 3.6
const CUT := 2.4
## Über diesem Tempo (m/s) scheppert das Blech.
const LOUD := 1.32
## So lange darf man sich vor der Polizei im Schacht verstecken, dann kommt Reizgas.
const PATIENCE := 18.0

var world: Node3D
## Haus: {root, levels: {Etage: Node3D}, idle}
var nets := {}
## Der eigene Spieler ist gerade beim Hinein, Hinaus oder Hinausschauen: {kind, t, site, level, index, spot …}
var act := {}
## Kriechbewegungen aller Figuren an Gittern: {who, plane, until}
var _cuts: Array[Dictionary] = []
var _environment := Environment.new()
var _fade := ColorRect.new()
var _prompt: Control
var _bars: Control
var _lamp: OmniLight3D
var _camera: Camera3D
var _inside := false
var _was_third := false
var _tick := 0.0
var _spots_near: Array = []
var _spots_at := Vector3.INF
var _flank := 9.0
## Lose Gitter: "Haus/Etage/Nummer" -> true
var loose := {}
## Ausgeschaltete Sensoren und Ventilatoren: "Haus/Etage/Nummer" -> bis wann
var _off := {}
## Host, je Spieler: {at, pace, noise, stay, bite, hit}
var _crawlers := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "Vents"
	world.extras.brains[&"vent_cop"] = think_flanker
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("#040506")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("#8fa3ab")
	_environment.ambient_light_energy = 0.30
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("#0a0d0f")
	_environment.fog_density = 0.09
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_bars = Control.new()
	_bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	_bars.hide()
	layer.add_child(_bars)
	layer.add_child(_fade)
	_fade.color = Color.TRANSPARENT
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt = ActionBox.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -240.0
	_prompt.offset_right = 240.0
	_prompt.offset_top = -190.0
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("#c9dbe2")
	_lamp.light_energy = 0.55
	_lamp.omni_range = 4.6
	_lamp.light_cull_mask = LAYER
	_lamp.hide()
	add_child(_lamp)
	_camera = Camera3D.new()
	_camera.fov = 78.0
	_camera.near = 0.05
	add_child(_camera)


func reset_session() -> void:
	_leave_act()
	loose.clear()
	_off.clear()
	_crawlers.clear()
	for key in nets.keys():
		_drop_net(key)


func sync_peer(peer: int) -> void:
	for key in loose:
		_loosen.rpc_id(peer,key)
	for key in _off:
		_switch_off.rpc_id(peer,key,_off[key])


# ---------------------------------------------------------------- Orte

func inside(at: Vector3) -> bool:
	return at.y<BASE+90.0 and at.y>BASE-20.0


func acting(peer: int) -> bool:
	return not act.is_empty() and peer==multiplayer.get_unique_id()


## Haus, in dessen Schacht dieser Ort liegt.
func site_at(at: Vector3) -> Node3D:
	return world.city.nearest_building(at,2.0) if inside(at) else null


func level_at(site: Node3D, at: Vector3) -> int:
	return clampi(floori((at.y-BASE-BODY+Plan.RISE*0.5)/Plan.RISE),0,site.storeys)


## Wo die Figur im echten Haus wäre. Außerhalb der Schächte der Ort selbst.
func surface(at: Vector3) -> Vector3:
	if not inside(at):
		return at
	var site := site_at(at)
	if not site:
		return at
	var local: Vector3 = site.to_local(at)
	return site.to_global(Vector3(local.x,site.floor_height(level_at(site,at))+BODY,local.z))


func whereabouts(player: Node3D) -> Vector3:
	return surface(player.global_position)


func point(site: Node3D, level: int, node: Vector2i) -> Vector3:
	var flat: Vector2 = Plan.place(site,node)
	var at: Vector3 = site.to_global(Vector3(flat.x,0,flat.y))
	return Vector3(at.x,BASE+level*Plan.RISE,at.z)


func nearest_node(site: Node3D, level: int, at: Vector3) -> Vector2i:
	var best := Vector2i(-1,-1)
	var gap := INF
	var flat := Vector2(at.x,at.z)
	for node: Vector2i in Plan.level(site,level).nodes:
		var there := point(site,level,node)
		var distance := Vector2(there.x,there.z).distance_squared_to(flat)
		if distance<gap:
			gap = distance
			best = node
	return best


# ---------------------------------------------------------------- Bauen

func _net(site: Node3D) -> Dictionary:
	var key := str(site.name)
	if not nets.has(key):
		var root := Node3D.new()
		root.name = key
		add_child(root)
		root.global_transform = Transform3D(site.global_basis,Vector3(site.global_position.x,BASE,site.global_position.z))
		nets[key] = {"root":root,"site":site,"levels":{},"idle":0.0,"key":Plan._book(site).key}
	return nets[key]


func _drop_net(key: String) -> void:
	nets[key].root.queue_free()
	nets.erase(key)


func ensure(site: Node3D, level: int) -> void:
	var net := _net(site)
	net.idle = 0.0
	for index in [level,level+1,level-1]:
		if index>=0 and index<=site.storeys and not net.levels.has(index):
			net.levels[index] = _build(net.root,site,index)
			_build_hazards(net.levels[index],site,index)
			if index!=level:
				return


func _build(root: Node3D, site: Node3D, index: int) -> Node3D:
	var plan: Dictionary = Plan.level(site,index)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	body.position.y = index*Plan.RISE
	var list := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([site.name,index])
	var half: float = Plan.WIDE*0.5
	for node: Vector2i in plan.nodes:
		var flat: Vector2 = Plan.place(site,node)
		var at := Vector3(flat.x,0,flat.y)
		_slab(body,list,at,Vector2(Plan.WIDE,Plan.WIDE),STEEL)
		for way in Plan.WAYS:
			var next: Vector2i = node+way
			var side := Vector3(way.x,0,way.y)
			var flight := _flight(plan,node,next)
			if plan.edges.has(Plan.edge(node,next)):
				# Jede Kante einmal, vom kleineren Knoten aus.
				if way.x+way.y>0:
					var there: Vector2 = Plan.place(site,next)
					_passage(body,list,at,Vector3(there.x,0,there.y),rng)
			elif flight=="":
				_wall(body,list,at+side*(half+0.02),Vector3(0.04 if way.x!=0 else Plan.WIDE+0.08,Plan.HIGH,0.04 if way.y!=0 else Plan.WIDE+0.08),STEEL.darkened(0.08))
	if not plan.up.is_empty():
		_incline(body,list,site,plan.up)
	for grill in plan.grills:
		if grill.side==Vector2i.ZERO:
			# Ringsum Gänge: Das Gitter liegt im Boden.
			var hole: Vector2 = Plan.place(site,grill.node)
			for i in 6:
				list.append([Vector3(hole.x,0.004,hole.y-0.25+i*0.1),Vector3(0.56,0.012,0.045),Color("#bfe8a8") if grill.spot.low else Color("#ffc9e6"),true])
			continue
		var flat: Vector2 = Plan.place(site,grill.node)
		var way := Vector3(grill.side.x,0,grill.side.y)
		var across := Vector3(absf(way.z),0,absf(way.x))
		var face := Vector3(flat.x,0,flat.y)+way*(half-0.012)
		var glow: Color = Color("#bfe8a8") if grill.spot.low else Color("#ffc9e6")
		for i in 6:
			list.append([face+Vector3.UP*(0.13+i*0.095),across*0.56+Vector3.UP*0.045+way.abs()*0.012,glow,true])
		for i in 7:
			list.append([face-way*0.012+Vector3.UP*(0.083+i*0.095),across*0.62+Vector3.UP*0.03+way.abs()*0.03,STEEL.lightened(0.25)])
	var solid := MeshInstance3D.new()
	solid.mesh = Plan.boxes(list.filter(func(entry): return entry.size()<4))
	solid.material_override = Plan.paint()
	var bright := MeshInstance3D.new()
	var lit := list.filter(func(entry): return entry.size()>3)
	if not lit.is_empty():
		bright.mesh = Plan.boxes(lit)
		var shine := StandardMaterial3D.new()
		shine.vertex_color_use_as_albedo = true
		shine.vertex_color_is_srgb = true
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bright.material_override = shine
	for mesh in [solid,bright]:
		mesh.layers = LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mesh)
	return body


## Rampe an dieser Kante? "up", "down" oder "".
static func _flight(plan: Dictionary, node: Vector2i, next: Vector2i) -> String:
	for entry in [["up",plan.up,"foot"],["down",plan.down,"top"]]:
		var flight: Dictionary = entry[1]
		if flight.is_empty() or flight[entry[2]]!=node:
			continue
		var other: Vector2i = flight.top if entry[2]=="foot" else flight.foot
		if (other-node).sign()==next-node:
			return entry[0]
	return ""


static func _shape(body: StaticBody3D, at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	shape.transform = Transform3D(turn,at)


static func _slab(body: StaticBody3D, list: Array, at: Vector3, size: Vector2, tint: Color) -> void:
	_shape(body,at-Vector3.UP*0.03,Vector3(size.x,0.06,size.y))
	list.append([at-Vector3.UP*0.02,Vector3(size.x,0.04,size.y),tint])
	list.append([at+Vector3.UP*(Plan.HIGH+0.02),Vector3(size.x,0.04,size.y),tint.darkened(0.15)])


static func _wall(body: StaticBody3D, list: Array, at: Vector3, size: Vector3, tint: Color) -> void:
	_shape(body,at+Vector3.UP*size.y*0.5,size)
	list.append([at+Vector3.UP*size.y*0.5,size,tint])


static func _passage(body: StaticBody3D, list: Array, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	var way := (b-a).normalized()
	var across := Vector3(absf(way.z),0,absf(way.x))
	var length: float = a.distance_to(b)-Plan.WIDE
	if length<=0.0:
		return
	var middle := (a+b)*0.5
	var size := way.abs()*length+across*Plan.WIDE
	_slab(body,list,middle,Vector2(size.x,size.z),STEEL.darkened(0.04))
	for side in [-1.0,1.0]:
		_wall(body,list,middle+across*side*(Plan.WIDE*0.5+0.02),way.abs()*length+across*0.04+Vector3.UP*Plan.HIGH,STEEL.darkened(rng.randf_range(0.02,0.16)))
	# Falze, an denen die Bleche verschraubt sind.
	for share in ([0.5] if length<1.2 else [0.2,0.8]):
		var at: Vector3 = a+way*(Plan.WIDE*0.5+length*share)
		for side in [-1.0,1.0]:
			list.append([at+across*side*(Plan.WIDE*0.5-0.008)+Vector3.UP*Plan.HIGH*0.5,way.abs()*0.05+across*0.016+Vector3.UP*Plan.HIGH,STEEL.lightened(0.16)])
		list.append([at+Vector3.UP*(Plan.HIGH-0.008),way.abs()*0.05+across*Plan.WIDE+Vector3.UP*0.016,STEEL.lightened(0.12)])


## Schräge zur nächsten Etage.
static func _incline(body: StaticBody3D, list: Array, site: Node3D, flight: Dictionary) -> void:
	var foot: Vector2 = Plan.place(site,flight.foot)
	var top: Vector2 = Plan.place(site,flight.top)
	var way := Vector3(top.x-foot.x,0,top.y-foot.y).normalized()
	var a := Vector3(foot.x,0,foot.y)+way*Plan.WIDE*0.5
	var b := Vector3(top.x,Plan.RISE,top.y)-way*Plan.WIDE*0.5
	var slope := b-a
	var turn := Basis.looking_at(slope.normalized(),Vector3.UP)
	var middle := (a+b)*0.5
	# Ein Hauch höher und länger als das Blech, sonst bleibt man oben an der Kante hängen.
	_shape(body,middle-turn.y*0.025,Vector3(Plan.WIDE,0.08,slope.length()+0.10),turn)
	var across := Vector3(absf(way.z),0,absf(way.x))
	var run := Vector2(slope.x,slope.z).length()
	var steps := 12
	# Die Schräge aus schmalen Blechstreifen, damit alles in einem Mesh bleibt.
	for i in steps:
		var at := a+slope*(float(i)+0.5)/steps
		list.append([at-Vector3.UP*0.05,way.abs()*(run/steps+0.01)+across*Plan.WIDE+Vector3.UP*(slope.y/steps+0.03),Color("#6a5f86") if i%2 else Color("#5d5478")])
		list.append([at+Vector3.UP*(Plan.HIGH+0.09),way.abs()*(run/steps+0.01)+across*Plan.WIDE+Vector3.UP*(slope.y/steps+0.03),STEEL.darkened(0.2)])
	for side in [-1.0,1.0]:
		_wall(body,list,Vector3(middle.x,0,middle.z)+across*side*(Plan.WIDE*0.5+0.02),way.abs()*run+across*0.04+Vector3.UP*(Plan.RISE+Plan.HIGH),STEEL.darkened(0.1))


# ---------------------------------------------------------------- Angebote für die Benutzen-Taste

func offers(player: CharacterBody3D) -> Array:
	if not act.is_empty() or player.car_pose>0.03:
		return []
	if inside(player.global_position):
		var rows := []
		if not grill_near(player).is_empty():
			rows.append({"id":"peek","text":"Durchs Gitter schauen","sign":"door"})
		var snag := hazard_near(player)
		if not snag.is_empty():
			rows.append({"id":"cut","text":"Sensor kappen" if snag.kind=="sensor" else "Ventilator anhalten","sign":"door"})
		return rows
	var near := spot_near(player)
	if near.is_empty():
		return []
	var shut := Plan.welded(near.site,near.level,near.index)
	return [{"id":"enter","text":"Verschweißtes Gitter" if shut else "In die Lüftung kriechen" if loose.has(_key(near)) else "Gitter abschrauben","sign":"door"}]


static func _key(entry: Dictionary) -> String:
	return "%s/%d/%d" % [entry.site.name,entry.level,entry.index]


@rpc("any_peer","call_remote","reliable")
func _loosen(key: String) -> void:
	loose[key] = true


func _open_up(entry: Dictionary) -> void:
	_loosen(_key(entry))
	if not multiplayer.get_peers().is_empty():
		_loosen.rpc(_key(entry))


## Lärm an einem Ort im Haus. Bewohner und Geräuschmelder hören ihn.
func _noise(at: Vector3, radius: float) -> void:
	if multiplayer.is_server():
		world.security.hear(at,radius,multiplayer.get_unique_id())
	else:
		_request_noise.rpc_id(1,at,radius)


@rpc("any_peer","call_remote","reliable")
func _request_noise(at: Vector3, radius: float) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if player and at.is_finite() and whereabouts(player).distance_to(at)<6.0:
		world.security.hear(at,clampf(radius,0.0,9.0),peer)


## Einstieg vor dem Spieler: {site, level, index, spot}.
func spot_near(player: CharacterBody3D) -> Dictionary:
	var here := player.global_position
	var site: Node3D = world.city.nearest_building(here,2.0)
	if not site or not Plan.has(site) or here.y<site.global_position.y-0.5:
		return {}
	var level: int = site.floor_for(here-Vector3.UP*0.6)
	if absf(site.to_local(here).y-site.floor_height(level)-BODY)>0.75:
		return {}
	var facing := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	var list: Array = Plan.spots(site,level)
	for i in list.size():
		if not list[i].low:
			continue
		var pose: Transform3D = site.global_transform*Plan.pose(site,level,list[i])
		var gap := (pose.origin-here).slide(Vector3.UP)
		if gap.length()<REACH and pose.basis.z.dot(-gap)>-0.05 and (gap.length()<0.5 or gap.normalized().dot(facing)>0.45):
			return {"site":site,"level":level,"index":i,"spot":list[i]}
	return {}


func grill_near(player: CharacterBody3D) -> Dictionary:
	var site := site_at(player.global_position)
	if not site or not Plan.has(site):
		return {}
	var level := level_at(site,player.global_position)
	var list: Array = Plan.spots(site,level)
	for grill in Plan.level(site,level).grills:
		var there := point(site,level,grill.node)
		if Vector2(there.x-player.global_position.x,there.z-player.global_position.z).length()<0.75:
			return {"site":site,"level":level,"index":list.find(grill.spot),"spot":grill.spot,"node":grill.node}
	return {}


func perform(player: CharacterBody3D, what: String) -> void:
	if not act.is_empty():
		return
	if what=="enter":
		var near := spot_near(player)
		if near.is_empty() or not near.site or world.brawl.mine():
			return
		if Plan.welded(near.site,near.level,near.index):
			player.gear.notice("Verschweißt. Hier geht es nur durch die Tür.")
			return
		act = near
		act.merge({"kind":"screw","t":0.0,"from":player.global_position,"yaw":player._view_yaw,"turns":0})
		if loose.has(_key(near)):
			_go_in(player)
	elif what=="cut":
		var snag := hazard_near(player)
		if not snag.is_empty():
			act = snag
			act.merge({"t":0.0,"what":snag.kind},true)
			act.kind = "cut"
	elif what=="peek":
		var grill := grill_near(player)
		if grill.is_empty():
			return
		act = grill
		act.merge({"kind":"peek","t":0.0,"turn":Vector2(0,-0.42 if not grill.spot.low else -0.02)})
		_load_room(act)
		var pose: Transform3D = _pose_of(act)
		_camera.global_transform = Transform3D(pose.basis*Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,act.turn.y),pose.origin+pose.basis.z*0.03)
		_camera.cull_mask = player.third_person_camera.cull_mask
		_camera.far = player.third_person_camera.far
		_camera.make_current()
		_bars.show()
		_lamp.hide()
		Sounds.play_effect(player,&"heist_grate_bolt",-27.0,1.1)


func _go_in(player: CharacterBody3D) -> void:
	act.kind = "in"
	act.t = 0.0
	act.from = player.global_position
	act.yaw = player._view_yaw
	_show_crawl(player,act,false)


static func _pose_of(entry: Dictionary) -> Transform3D:
	return entry.site.global_transform*Plan.pose(entry.site,entry.level,entry.spot)


## Das Zimmer hinter dem Gitter muss da sein, solange man hineinschaut.
func _load_room(entry: Dictionary) -> void:
	if entry.level==0:
		entry.site.ensure_ground_room()
	else:
		entry.site._load_upper_room(entry.level-1)


func _unhandled_input(event: InputEvent) -> void:
	if act.is_empty() or act.t<0.15:
		return
	if act.kind in ["screw","cut"]:
		for way in ["move_forward","move_back","move_left","move_right","jump"]:
			if event.is_action_pressed(way):
				get_viewport().set_input_as_handled()
				_leave_act()
				return
		return
	if act.kind!="peek":
		return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		act.turn = Vector2(clampf(act.turn.x-event.relative.x*0.0022,-1.0,1.0),clampf(act.turn.y-event.relative.y*0.0022,-1.0,0.45))
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F or event.is_action_pressed("inspect_weapon"):
		get_viewport().set_input_as_handled()
		climb_out()
	elif event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		_leave_act()


func climb_out() -> void:
	var player := _me()
	if not player or act.is_empty() or act.kind!="peek":
		return
	if Plan.welded(act.site,act.level,act.index):
		player.gear.notice("Verschweißt. Hier kommst du nicht hinaus.")
		return
	if act.spot.low and not loose.has(_key(act)):
		# Von innen tritt man es auf: schnell, aber laut.
		_open_up(act)
		_noise(surface(player.global_position),7.5)
	player._set_third_person(player.third_person)
	_bars.hide()
	act.kind = "out" if act.spot.low else "drop"
	act.t = 0.0
	if act.kind=="out":
		_show_crawl(player,act,true)


func _leave_act() -> void:
	if act.is_empty():
		return
	act = {}
	_bars.hide()
	_prompt.show_text("")
	_fade.color = Color.TRANSPARENT
	var player := _me()
	if player:
		player._set_third_person(player.third_person)


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


# ---------------------------------------------------------------- Der eigene Spieler

## Ersetzt die normale Bewegung, solange acting() gilt (player.gd).
func drive(player: CharacterBody3D, delta: float) -> void:
	act.t += delta
	player.velocity = Vector3.ZERO
	if player.health<=0 or not is_instance_valid(act.get("site")):
		_leave_act()
		return
	match act.kind:
		"screw": _unscrew(player,delta)
		"cut": _cut_hazard(player,delta)
		"in": _crawl_in(player,delta)
		"out": _crawl_out(player,delta)
		"drop": _drop_down(player,delta)
		"peek":
			_load_room(act)
			var pose := _pose_of(act)
			_camera.global_transform = Transform3D(pose.basis*Basis(Vector3.UP,PI+act.turn.x)*Basis(Vector3.RIGHT,act.turn.y),pose.origin+pose.basis.z*0.03)
			player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	if act.is_empty():
		return
	_prompt.show_text("[F] %s     [%s] In der Lüftung bleiben" % ["Verschweißt" if Plan.welded(act.site,act.level,act.index) else "In den Raum springen (laut)" if not act.spot.low else "Hinauskriechen" if loose.has(_key(act)) else "Gitter auftreten (laut)",Bindings.display_name(&"jump")] if act.kind=="peek" \
		else "Gitter abschrauben … %d %%     [%s] Abbrechen" % [int(act.t/UNSCREW*100.0),Bindings.display_name(&"jump")] if act.kind=="screw" \
		else "%s … %d %%" % ["Sensor kappen" if act.what=="sensor" else "Ventilator anhalten",int(act.t/CUT*100.0)] if act.kind=="cut" else "")


func _lay(player: CharacterBody3D, yaw: float, share: float) -> void:
	player._prone_held = true
	player._wants_crouch = true
	player._set_collider_crouched(true)
	player.prone = share
	player._posture.x = move_toward(player._posture.x,1.0,0.1)
	player._prone_heading = yaw
	player.rotation.y = yaw
	player._view_yaw = yaw


func _unscrew(player: CharacterBody3D, delta: float) -> void:
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	if act.t>=float(act.turns)*0.85+0.2:
		act.turns += 1
		Sounds.play_effect(player,&"heist_grate_bolt",-26.0,randf_range(0.9,1.15))
	if act.t<UNSCREW:
		return
	_open_up(act)
	_noise(player.global_position,4.5)
	_go_in(player)


func _cut_hazard(player: CharacterBody3D, delta: float) -> void:
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	if act.t<CUT:
		return
	_switch_off(act.key,world.clock.seconds()+60.0)
	if not multiplayer.get_peers().is_empty():
		_switch_off.rpc(act.key,world.clock.seconds()+60.0)
	Sounds.play_effect(player,&"heist_keypad_beep",-22.0,0.7)
	_leave_act()


@rpc("any_peer","call_remote","reliable")
func _switch_off(key: String, until: float) -> void:
	_off[key] = until


# ---------------------------------------------------------------- Hindernisse im Gang

## Mitte des Gangstücks, an dem das Hindernis hängt (unten in der Schachtebene).
func _hazard_at(site: Node3D, level: int, hazard: Dictionary) -> Vector3:
	return (point(site,level,hazard.a)+point(site,level,hazard.b))*0.5


func hazard_key(site: Node3D, level: int, hazard: Dictionary) -> String:
	return "%s/%d/%d" % [site.name,level,hazard.id]


## Arbeitet gerade? Der Takt kommt aus der gemeinsamen Uhr, ein Augenblick zum Durchkriechen bleibt immer.
func hazard_on(site: Node3D, level: int, hazard: Dictionary) -> bool:
	var now: float = world.clock.seconds()
	if now<float(_off.get(hazard_key(site,level,hazard),0.0)) or world.power.out.has(String(site.name)):
		return false
	return fposmod(now+hazard.id*1.7,4.6)<2.5 if hazard.kind=="sensor" else fposmod(now+hazard.id*1.7,5.4)<2.9


func hazard_near(player: CharacterBody3D) -> Dictionary:
	var site := site_at(player.global_position)
	if not site or not Plan.has(site):
		return {}
	var level := level_at(site,player.global_position)
	for hazard in Plan.hazards(site,level):
		var gap := _hazard_at(site,level,hazard)-player.global_position
		if Vector2(gap.x,gap.z).length()<1.05 and world.clock.seconds()>=float(_off.get(hazard_key(site,level,hazard),0.0)):
			return {"site":site,"level":level,"kind":hazard.kind,"key":hazard_key(site,level,hazard)}
	return {}


func _build_hazards(body: Node3D, site: Node3D, index: int) -> void:
	var parts := []
	for hazard in Plan.hazards(site,index):
		var from := Plan.place(site,hazard.a)
		var to := Plan.place(site,hazard.b)
		var node := Node3D.new()
		body.add_child(node)
		var middle := from.lerp(to,0.5)
		node.position = Vector3(middle.x,0,middle.y)
		var way := from.direction_to(to)
		node.rotation.y = atan2(-way.x,-way.y)
		var half: float = Plan.WIDE*0.5
		var moving := Node3D.new()
		node.add_child(moving)
		if hazard.kind=="sensor":
			_part(node,[[Vector3(-half+0.03,0.42,0),Vector3(0.05,0.34,0.09),Color("#22292c")],[Vector3(half-0.03,0.42,0),Vector3(0.05,0.34,0.09),Color("#22292c")]],false)
			_part(moving,[[Vector3(0,0.30,0),Vector3(Plan.WIDE-0.1,0.014,0.014),Color("#ff4a3d")],[Vector3(0,0.52,0),Vector3(Plan.WIDE-0.1,0.014,0.014),Color("#ff4a3d")]],true)
		else:
			_part(node,[[Vector3(0,0.03,0),Vector3(Plan.WIDE,0.05,0.12),Color("#c2a23a")],[Vector3(0,Plan.HIGH-0.03,0),Vector3(Plan.WIDE,0.05,0.12),Color("#c2a23a")]],false)
			moving.position.y = Plan.HIGH*0.5
			_part(moving,[[Vector3.ZERO,Vector3(0.12,0.12,0.14),Color("#40494d")],[Vector3(0,0.18,0),Vector3(0.13,0.30,0.02),Color("#8f9ca1")],[Vector3(0,-0.18,0),Vector3(0.13,0.30,0.02),Color("#8f9ca1")],
				[Vector3(0.18,0,0),Vector3(0.30,0.13,0.02),Color("#7d8a8f")],[Vector3(-0.18,0,0),Vector3(0.30,0.13,0.02),Color("#7d8a8f")]],false)
		parts.append({"hazard":hazard,"moving":moving,"turn":0.0,"speed":0.0})
	body.set_meta("hazards",parts)


static func _part(parent: Node3D, list: Array, bright: bool) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = Plan.boxes(list)
	mesh.layers = LAYER
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = Plan.paint()
	if bright:
		var shine := StandardMaterial3D.new()
		shine.vertex_color_use_as_albedo = true
		shine.vertex_color_is_srgb = true
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material_override = shine
	parent.add_child(mesh)


func _move_hazards(delta: float) -> void:
	for net in nets.values():
		if not is_instance_valid(net.site):
			continue
		for index in net.levels:
			for part in net.levels[index].get_meta("hazards",[]):
				var on := hazard_on(net.site,index,part.hazard)
				if part.hazard.kind=="sensor":
					part.moving.visible = on
				else:
					part.speed = move_toward(part.speed,16.0 if on else 0.0,delta*30.0)
					part.turn = fposmod(part.turn+part.speed*delta,TAU)
					part.moving.rotation.z = part.turn


## Host, jeden Schritt: Lärm, Sensoren, Ventilatoren und Reizgas für alle Spieler in Schächten.
func _watch_crawlers(delta: float) -> void:
	var now: float = world.clock.seconds()
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		if player.health<=0 or not inside(player.global_position):
			if _crawlers.has(peer):
				# Kurz den Kopf hinausstrecken setzt die Geduld der Polizei nicht zurück.
				_crawlers[peer].stay = maxf(0.0,_crawlers[peer].stay-delta*0.5)
				_crawlers[peer].at = Vector3.INF
			continue
		var data: Dictionary = _crawlers.get_or_add(peer,{"at":Vector3.INF,"pace":0.0,"noise":0.0,"stay":0.0,"bite":0.0,"hit":0.0,"warned":false})
		var here: Vector3 = player.global_position
		var before: Vector3 = data.at
		data.at = here
		if not before.is_finite() or before.distance_to(here)>1.5:
			continue
		data.pace = lerpf(data.pace,before.distance_to(here)/maxf(delta,0.001),minf(1.0,delta*1.6))
		var site := site_at(here)
		if not site or not Plan.has(site):
			continue
		var level := level_at(site,here)
		data.noise -= delta
		if data.pace>LOUD and data.noise<=0.0:
			data.noise = 0.7
			world.security.hear(surface(here),6.0,peer)
			_all(&"_clatter",[here,surface(here)])
		for hazard in Plan.hazards(site,level):
			var middle := _hazard_at(site,level,hazard)
			var way := (point(site,level,hazard.b)-point(site,level,hazard.a)).normalized()
			var was := (before-middle).dot(way)
			var along := (here-middle).dot(way)
			if ((here-middle)-way*along).slide(Vector3.UP).length()>0.6 or (absf(along)>0.22 and was*along>0.0) or absf(along)>1.0 or now<float(data.hit) or not hazard_on(site,level,hazard):
				continue
			if hazard.kind=="sensor":
				if world.crime.masked(peer):
					data.hit = now+13.0
					_all(&"_beep",[here])
					world.crime.alarm(peer,surface(here))
			else:
				data.hit = now+1.2
				var back := signf(was if absf(was)>0.02 else along)
				_fan_hit.rpc_id(peer,middle+way*back*0.62+Vector3.UP*BODY) if peer!=multiplayer.get_unique_id() else _fan_hit(middle+way*back*0.62+Vector3.UP*BODY)
				world.security.hear(surface(here),6.0,peer)
		_smoke_out(player,peer,data,site,delta,now)


func _all(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv(&"rpc",[method]+args)


@rpc("authority","call_remote","unreliable")
func _clatter(at: Vector3, above: Vector3) -> void:
	for spot in [at,above]:
		Sounds.play_at(self,&"heist_grate_bolt",spot,9.0,-27.0,randf_range(0.6,0.8))


@rpc("authority","call_remote","reliable")
func _beep(at: Vector3) -> void:
	Sounds.play_at(self,&"heist_laser_trip",at,14.0,-14.0,1.2)


@rpc("authority","call_remote","reliable")
func _fan_hit(to: Vector3) -> void:
	var player := _me()
	if player and inside(player.global_position):
		_leave_act()
		player.global_position = to
		player.velocity = Vector3.ZERO
		player.apply_damage(16,to)
		Sounds.play_effect(player,&"heist_grate_off",-17.0,1.3)
		player.gear.notice("Der Ventilator! Warte, bis er steht.")


## Gesuchte, die sich im Schacht verkriechen, holt die Polizei mit Reizgas heraus.
func _smoke_out(player: Node3D, peer: int, data: Dictionary, site: Node3D, delta: float, now: float) -> void:
	if world.crime.wanted(peer)<=0 or _cops_near(site.global_position if site.storeys==0 else surface(player.global_position),40.0)<2:
		data.stay = maxf(0.0,data.stay-delta*0.5)
		data.warned = data.warned and data.stay>PATIENCE-6.0
		return
	data.stay += delta
	if data.stay>PATIENCE-6.0 and not data.warned:
		data.warned = true
		_tell(peer,"Die Polizei leitet gleich Reizgas ein. Raus aus dem Schacht!",0)
	if data.stay>PATIENCE and now>=float(data.bite):
		data.bite = now+1.1
		_tell(peer,"Reizgas!",6)


func _tell(peer: int, text: String, damage: int) -> void:
	if peer==multiplayer.get_unique_id():
		_told(text,damage)
	else:
		_told.rpc_id(peer,text,damage)


@rpc("authority","call_remote","reliable")
func _told(text: String, damage: int) -> void:
	var player := _me()
	if not player:
		return
	player.gear.notice(text)
	if damage>0:
		player.apply_damage(damage,player.global_position)
		for i in 5:
			world.ordnance.puff(player.global_position+Vector3(randf_range(-0.8,0.8),-0.5,randf_range(-0.8,0.8)),Vector3(0,0.12,0),1.6,0.2,0.6,3,1.0)
		Sounds.play_effect(player,&"gas",-22.0,1.0)
	else:
		player.gear._message_time = 4.0


func _cops_near(at: Vector3, reach: float) -> int:
	var close := 0
	for unit: Dictionary in world.population._dispatches:
		for officer in unit.crew:
			close += int(is_instance_valid(officer) and officer.health>0 and officer.global_position.distance_to(at)<reach)
	return close


## Kriechtempo im Schacht: ruhig ist leise, mit Rennen-Taste schnell und laut (player.gd).
func pace() -> float:
	return 2.05 if Input.is_action_pressed("fly_boost") else 1.35


func _crawl_in(player: CharacterBody3D, delta: float) -> void:
	var pose := _pose_of(act)
	var wall := Vector3(pose.origin.x,_floor_y(act)+BODY,pose.origin.z)
	var yaw := atan2(pose.basis.z.x,pose.basis.z.z)
	var lined := smoothstep(0.0,0.42,act.t)
	_lay(player,lerp_angle(act.yaw,yaw,lined),smoothstep(0.05,0.55,act.t))
	player.camera.rotation.x = lerpf(player.camera.rotation.x,0.0,lined)
	var start := wall+pose.basis.z*1.20
	player.global_position = (act.from as Vector3).lerp(start,lined) if act.t<0.42 else start.lerp(wall-pose.basis.z*1.05,clampf((act.t-0.55)/1.05,0.0,1.0))
	_fade.color = Color(0,0,0,smoothstep(1.12,1.38,act.t))
	player._sync_cameras()
	player._render_and_sync(delta,Vector2(0,-1.1) if act.t>0.55 else Vector2.ZERO,true,0.0)
	if act.t<INTO:
		return
	var node := _node_of(act)
	var site: Node3D = act.site
	ensure(site,act.level)
	player.teleport_on_foot(point(site,act.level,node)+Vector3.UP*BODY)
	var way := _open_way(site,act.level,node)
	_lay(player,atan2(-way.x,-way.z),1.0)
	player._posture.x = 1.0
	player.camera.rotation.x = 0.0
	player._sync_cameras()
	act = {}
	view(player)
	create_tween().tween_property(_fade,"color",Color.TRANSPARENT,0.3)


static func _node_of(entry: Dictionary) -> Vector2i:
	for grill in Plan.level(entry.site,entry.level).grills:
		if grill.spot==entry.spot:
			return grill.node
	return Plan.level(entry.site,entry.level).nodes.keys()[0]


## Richtung, in die es von diesem Knoten weitergeht.
func _open_way(site: Node3D, level: int, node: Vector2i) -> Vector3:
	for way in Plan.WAYS:
		if Plan.level(site,level).edges.has(Plan.edge(node,node+way)):
			return site.global_basis*Vector3(way.x,0,way.y)
	return Vector3.FORWARD


static func _floor_y(entry: Dictionary) -> float:
	return entry.site.global_position.y+entry.site.floor_height(entry.level)+(0.08 if entry.level==0 and not entry.spot.outside else 0.0)


func _crawl_out(player: CharacterBody3D, delta: float) -> void:
	var pose := _pose_of(act)
	var wall := Vector3(pose.origin.x,_floor_y(act)+BODY,pose.origin.z)
	var yaw := atan2(-pose.basis.z.x,-pose.basis.z.z)
	_fade.color = Color(0,0,0,smoothstep(0.0,0.14,act.t) if act.t<0.2 else 1.0-smoothstep(0.42,0.66,act.t))
	if act.t<0.2:
		player._render_and_sync(delta,Vector2.ZERO,true,0.0)
		return
	if not act.has("moved"):
		act.moved = true
		player.teleport_on_foot(wall-pose.basis.z*0.9)
		player.camera.rotation.x = 0.0
		_restore_view(player)
	var share := clampf((act.t-0.25)/1.05,0.0,1.0)
	_lay(player,yaw,1.0-smoothstep(1.32,1.6,act.t))
	player.global_position = (wall-pose.basis.z*0.9).lerp(wall+pose.basis.z*1.0,share)
	player._sync_cameras()
	player._render_and_sync(delta,Vector2(0,-1.1) if share<1.0 else Vector2.ZERO,true,0.0)
	if act.t>=1.6:
		_free(player,yaw)


## Aus dem oberen Gitter fallen lassen.
func _drop_down(player: CharacterBody3D, delta: float) -> void:
	_fade.color = Color(0,0,0,smoothstep(0.0,0.14,act.t))
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	if act.t<0.2:
		return
	var pose := _pose_of(act)
	var ground := Vector3(pose.origin.x,_floor_y(act),pose.origin.z)+pose.basis.z*0.62
	var free: Vector3 = world.extras.fit(ground,act.site)
	if free.distance_to(ground)>0.05 and free.distance_to(ground)<3.5:
		ground = free
	player.teleport_on_foot(ground+Vector3.UP*(BODY+0.85))
	_restore_view(player)
	_free(player,atan2(-pose.basis.z.x,-pose.basis.z.z))
	player._wants_crouch = true
	player._set_collider_crouched(true)
	player.velocity = pose.basis.z*1.1
	Sounds.play_effect(player,&"land",-16.0,0.9)
	_noise(ground+Vector3.UP,7.0)
	create_tween().tween_property(_fade,"color",Color.TRANSPARENT,0.25)


func _restore_view(player: CharacterBody3D) -> void:
	view(player)


func _free(player: CharacterBody3D, yaw: float) -> void:
	player._reset_posture()
	player._wants_crouch = true
	player._set_collider_crouched(true)
	player.rotation.y = yaw
	player._view_yaw = yaw
	act = {}
	_prompt.show_text("")


## Während man im Schacht ist: immer im Liegen, Blick rundum frei. Aus player.gd vor jedem Schritt.
func hold(player: CharacterBody3D) -> void:
	player._prone_held = true
	player._wants_crouch = true
	player.prone = 1.0
	player.flatten(true)
	player._prone_heading = player._view_yaw


## Kameras auf das Licht im Schacht umstellen. true = der Spieler ist hier.
var _arms_off := false


func view(player: Node3D) -> bool:
	var here := inside(player.global_position)
	if here!=_inside:
		_inside = here
		if not here:
			player.flatten(false)
		if here:
			_was_third = player.third_person
			if _was_third:
				player._set_third_person(false)
		else:
			player.camera.environment = null
			player.third_person_camera.environment = null
			if _was_third:
				player._set_third_person(true)
	var peeking: bool = here and not act.is_empty() and act.kind=="peek"
	if peeking!=_arms_off:
		# Die Kamera schaut durchs Gitter, die eigenen Hände sind dabei nicht im Bild.
		_arms_off = peeking
		player.gear.rig.visible = not peeking
	_lamp.visible = here and not peeking
	if here:
		player.camera.environment = _environment
		player.third_person_camera.environment = _environment
		_lamp.global_position = player.camera.global_position-player.view_direction()*0.25
	return here


## Gitterstäbe vor dem Blick ins Zimmer.
func _draw_bars() -> void:
	var size := _bars.size
	for i in 9:
		var y := size.y*(float(i)+0.5)/9.0
		_bars.draw_rect(Rect2(0,y-size.y*0.012,size.x,size.y*0.024),Color(0.04,0.05,0.055,0.93))
	_bars.draw_rect(Rect2(0,0,size.x*0.04,size.y),Color(0.03,0.035,0.04))
	_bars.draw_rect(Rect2(size.x*0.96,0,size.x*0.04,size.y),Color(0.03,0.035,0.04))


# ---------------------------------------------------------------- Klappe und Körper, für alle sichtbar

## Der Körper verschwindet an der Wand: Alles hinter der Ebene wird auf sie gedrückt (crew_body.gdshader).
func _show_crawl(who: Node3D, entry: Dictionary, out: bool) -> void:
	_crawl(world.get_path_to(who),str(entry.site.name),entry.level,entry.index)
	if not multiplayer.get_peers().is_empty():
		_crawl.rpc(world.get_path_to(who),str(entry.site.name),entry.level,entry.index)


@rpc("any_peer","call_remote","reliable")
func _crawl(path: NodePath, home: String, level: int, index: int) -> void:
	var who := world.get_node_or_null(path) as Node3D
	var site := world.city.get_node_or_null(NodePath(home)) as Node3D
	if not who or not Plan.has(site):
		return
	if "_detail_tick" in who:
		who._detail_tick = 0.0
	var list: Array = Plan.spots(site,level)
	if index<0 or index>=list.size():
		return
	var pose: Transform3D = site.global_transform*Plan.pose(site,level,list[index])
	var normal := -pose.basis.z
	_cuts.append({"who":who,"plane":Vector4(normal.x,normal.y,normal.z,normal.dot(pose.origin)+0.02),"hidden":{},"until":world.clock.seconds()+1.9})
	var flap := _flap(site,level,index)
	if flap:
		Sounds.play_effect(who,&"heist_grate_off",-20.0,1.0)
		var tween := flap.create_tween()
		tween.tween_property(flap,"rotation:x",-1.75,0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(1.25)
		tween.tween_property(flap,"rotation:x",0.0,0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _flap(site: Node3D, level: int, index: int) -> Node3D:
	var room: Node3D = site.ground_room if level==0 else site.loaded_rooms.get(level-1)
	return room.get_node_or_null(NodePath("%s/Klappe" % Plan.name_of(level,index))) as Node3D if is_instance_valid(room) else null


static func _figure(who: Node3D) -> Node3D:
	var model: Variant = who.get("model") if who.get("model") else who.get("body")
	return model if model is Node3D and is_instance_valid(model) else null


func _cut_bodies() -> void:
	var now: float = world.clock.seconds()
	for i in range(_cuts.size()-1,-1,-1):
		var cut: Dictionary = _cuts[i]
		var done: bool = not is_instance_valid(cut.who) or now>float(cut.until)
		var figure := _figure(cut.who) if is_instance_valid(cut.who) else null
		var bodies := []
		if figure:
			for key in ["crew_body","crew_body_female"]:
				if figure.has_meta(key):
					bodies.append(figure.get_meta(key))
					(figure.get_meta(key) as ShaderMaterial).set_shader_parameter("cut",Vector4.ZERO if done else cut.plane)
			var normal := Vector3(cut.plane.x,cut.plane.y,cut.plane.z)
			# Haare, Hüte und Taschen haben eigene Materialien: weg, sobald sie an der Wand sind.
			for mesh: MeshInstance3D in [] if done else figure.find_children("*","MeshInstance3D",true,false):
				if not mesh.mesh or mesh.mesh.get_surface_count()==0:
					continue
				var paint: Material = mesh.get_active_material(0)
				if paint and paint in bodies:
					continue
				var gone: bool = normal.dot(mesh.global_position)>float(cut.plane.w)-(0.05 if not bodies.is_empty() else 0.17)
				if gone and mesh.visible:
					mesh.hide()
					cut.hidden[mesh] = true
				elif not gone and cut.hidden.has(mesh):
					mesh.show()
					cut.hidden.erase(mesh)
		if done:
			for mesh in cut.hidden:
				if is_instance_valid(mesh):
					mesh.show()
			_cuts.remove_at(i)


# ---------------------------------------------------------------- Ablauf

func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	if not _cuts.is_empty():
		_cut_bodies()
	if not nets.is_empty():
		_move_hazards(delta)
	if multiplayer.is_server():
		_watch_crawlers(delta)
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.2
	for net in nets.values():
		net.idle += 0.2
	for player in world.players.get_children():
		var site := site_at(player.global_position)
		if site and Plan.has(site):
			ensure(site,level_at(site,player.global_position))
	for key in nets.keys():
		if float(nets[key].idle)>3.0 or not is_instance_valid(nets[key].site):
			_drop_net(key)
		elif nets[key].key!=Plan._book(nets[key].site).key:
			_evict(key)
	if multiplayer.is_server():
		_flank -= 0.2
		if _flank<=0.0:
			_flank = randf_range(7.0,11.0)
			_send_flanker()


## Der Grundriss hat sich geändert, während jemand drin war: neu bauen und zum nächsten Gang rücken.
func _evict(key: String) -> void:
	var site: Node3D = nets[key].site
	var player := _me()
	var mine := player!=null and site_at(player.global_position)==site
	var level := level_at(site,player.global_position) if mine else 0
	_drop_net(key)
	if mine:
		_leave_act()
		ensure(site,level)
		player.global_position = point(site,level,nearest_node(site,level,player.global_position))+Vector3.UP*BODY


# ---------------------------------------------------------------- Andere Kriecher (Host)

## Weg durch das Netz, auch über Etagen. Orte sind Vector3i(i,j,Etage).
func route(site: Node3D, from: Vector3i, to: Vector3i) -> Array[Vector3i]:
	var back := {from:from}
	var open: Array[Vector3i] = [from]
	while not open.is_empty():
		var here: Vector3i = open.pop_front()
		if here==to:
			break
		var plan: Dictionary = Plan.level(site,here.z)
		var node := Vector2i(here.x,here.y)
		var next: Array[Vector3i] = []
		for way in Plan.WAYS:
			if plan.edges.has(Plan.edge(node,node+way)):
				next.append(Vector3i(node.x+way.x,node.y+way.y,here.z))
		if not plan.up.is_empty() and plan.up.foot==node:
			next.append(Vector3i(plan.up.top.x,plan.up.top.y,here.z+1))
		if not plan.down.is_empty() and plan.down.top==node:
			next.append(Vector3i(plan.down.foot.x,plan.down.foot.y,here.z-1))
		for step in next:
			if not back.has(step):
				back[step] = here
				open.append(step)
	var path: Array[Vector3i] = []
	if not back.has(to):
		return path
	var at := to
	while at!=from:
		path.push_front(at)
		at = back[at]
	return path


## Figur in den Schacht setzen, als wäre sie gerade hineingekrochen.
func admit(record: Dictionary, site: Node3D, level: int, node: Vector2i) -> void:
	record.data.vent = {"site":site,"at":Vector3i(node.x,node.y,level),"path":[] as Array[Vector3i],"next":0.0,"goal":Vector3i(-1,-1,-1)}
	record.actor.global_position = point(site,level,node)
	record.actor.navigation.clear()


## Einen Schritt durchs Netz kriechen. true = am Ziel (Vector3i).
func creep(record: Dictionary, delta: float, goal: Vector3i, speed: float) -> bool:
	var vent: Dictionary = record.data.vent
	var actor: CharacterBody3D = record.actor
	if vent.goal!=goal:
		vent.goal = goal
		vent.path = route(vent.site,vent.at,goal)
	var before := actor.global_position
	var left := speed*delta
	while left>0.0 and not vent.path.is_empty():
		var next: Vector3i = vent.path[0]
		var there := point(vent.site,next.z,Vector2i(next.x,next.y))
		var gap := actor.global_position.distance_to(there)
		actor.global_position = actor.global_position.move_toward(there,left)
		left -= gap
		if left>=0.0:
			vent.at = next
			vent.path.pop_front()
	actor.low = 1.0
	actor.low_goal = 1.0
	var moved := actor.global_position-before
	record.label = "Kriecht durch die Lüftung"
	record.lying = false
	record.seated = false
	var at := actor.global_position
	actor.pose(delta,moved,record.label,false)
	actor.global_position = at
	return vent.path.is_empty()


## Freie Sicht im Schacht, dicht über dem Boden.
func sees(actor: Node3D, player: CharacterBody3D, reach := 11.0) -> bool:
	if not inside(actor.global_position) or not inside(player.global_position) or player.health<=0:
		return false
	var eye := actor.global_position+Vector3.UP*0.36
	var there := player.global_position-Vector3.UP*(BODY-0.36)
	if eye.distance_to(there)>reach:
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,there,1,[actor.get_rid(),player.get_rid()])).is_empty()


## Gemeinsames Verhalten aller Kriecher auf der Jagd nach peer. true, solange die Figur im Schacht ist.
## pause: Zeit zwischen Schüssen, damage: Schaden je Treffer.
func hunt(record: Dictionary, delta: float, player: CharacterBody3D, speed: float, pause: float, damage: int) -> bool:
	if not record.data.has("vent"):
		return false
	var vent: Dictionary = record.data.vent
	var site: Node3D = vent.site
	var actor: CharacterBody3D = record.actor
	var now: float = world.clock.seconds()
	if not is_instance_valid(site):
		world.extras.remove(record.id)
		return true
	if player and sees(actor,player):
		actor.armed = true
		actor.response_look = player.global_position
		actor.low = 1.0
		actor.low_goal = 1.0
		var at := actor.global_position
		actor.pose(delta,Vector3.ZERO,"Zielt im Schacht",false)
		actor.global_position = at
		if float(vent.next)<=0.0:
			vent.next = now+0.75
		elif now>=float(vent.next):
			vent.next = now+pause*randf_range(0.85,1.3)
			world.field_site.queue_police_shot(actor,player.global_position-Vector3.UP*(BODY-0.36),player,null,damage,actor.global_position+Vector3.UP*0.40)
		return true
	actor.armed = false
	actor.response_look = Vector3.INF
	vent.next = 0.0
	var goal: Vector3i = vent.at
	if player and site_at(player.global_position)==site:
		var level := level_at(site,player.global_position)
		var node := nearest_node(site,level,player.global_position)
		goal = Vector3i(node.x,node.y,level)
		creep(record,delta,goal,speed)
		return true
	var exit := exit_near(site,surface(player.global_position) if player else actor.global_position,vent.at.z)
	if exit.is_empty():
		creep(record,delta,goal,speed)
		return true
	if creep(record,delta,Vector3i(exit.node.x,exit.node.y,exit.level),speed):
		_emerge(record,exit)
		return false
	return true


## Ausstieg, der dem Ort am nächsten liegt: {site, level, index, spot, node}.
func exit_near(site: Node3D, at: Vector3, fallback := 0) -> Dictionary:
	var best := {}
	var gap := INF
	var home: int = site.floor_for(at-Vector3.UP*0.6) if site.inside_footprint(at,1.0) else fallback
	for level in [home,home-1,home+1]:
		if level<0 or level>site.storeys:
			continue
		var list: Array = Plan.spots(site,level)
		for grill in Plan.level(site,level).grills:
			var there: Vector3 = (site.global_transform*Plan.pose(site,level,grill.spot)).origin
			var distance := there.distance_to(at)+absi(level-home)*6.0+(0.0 if grill.spot.low else 1.5)
			if distance<gap:
				gap = distance
				best = {"site":site,"level":level,"index":list.find(grill.spot),"spot":grill.spot,"node":grill.node}
	return best


func _emerge(record: Dictionary, exit: Dictionary) -> void:
	var actor: CharacterBody3D = record.actor
	var pose: Transform3D = exit.site.global_transform*Plan.pose(exit.site,exit.level,exit.spot)
	var ground := Vector3(pose.origin.x,_floor_y(exit),pose.origin.z)+pose.basis.z*0.65
	record.data.erase("vent")
	record.data.emerge = {"from":Vector3(pose.origin.x,ground.y,pose.origin.z)-pose.basis.z*0.8,"to":ground+pose.basis.z*0.35,"t":0.0,"yaw":atan2(-pose.basis.z.x,-pose.basis.z.z),"low":exit.spot.low}
	actor.global_position = record.data.emerge.from
	actor.rotation.y = record.data.emerge.yaw
	_show_crawl(actor,exit,true)


## Herauskriechen aus dem Gitter. true, solange es dauert.
func emerging(record: Dictionary, delta: float) -> bool:
	if not record.data.has("emerge"):
		return false
	var out: Dictionary = record.data.emerge
	var actor: CharacterBody3D = record.actor
	out.t += delta/1.15
	var share := clampf(out.t,0.0,1.0)
	var at: Vector3 = (out.from as Vector3).lerp(out.to,share)
	if not out.low:
		# Von oben: erst hinaus, dann fallen.
		at.y += maxf(0.0,1.5*(1.0-share*share*1.2))
	actor.low = 1.0-smoothstep(0.75,1.0,share)
	actor.low_goal = actor.low
	actor.keep_facing = true
	actor.rotation.y = out.yaw
	actor.pose(delta,(out.to-out.from).normalized()*delta*1.2,"Kriecht heraus",false)
	actor.keep_facing = false
	actor.global_position = at
	record.label = "Kriecht heraus"
	if share<1.0:
		return true
	record.data.erase("emerge")
	return false


## In das nächste Gitter eines Hauses kriechen. true, solange er noch dabei ist.
func climb_in(record: Dictionary, delta: float, entry: Dictionary, speed: float) -> bool:
	var actor: CharacterBody3D = record.actor
	var pose: Transform3D = entry.site.global_transform*Plan.pose(entry.site,entry.level,entry.spot)
	var ground := Vector3(pose.origin.x,_floor_y(entry),pose.origin.z)
	if not record.data.has("climb"):
		if world.extras.go(record,delta,ground+pose.basis.z*1.0,speed,"Im Einsatz"):
			record.data.climb = 0.0
			_show_crawl(actor,entry,false)
		return true
	record.data.climb += delta/1.3
	var share: float = record.data.climb
	actor.low = smoothstep(0.0,0.35,share)
	actor.low_goal = actor.low
	actor.keep_facing = true
	actor.rotation.y = atan2(pose.basis.z.x,pose.basis.z.z)
	actor.pose(delta,-pose.basis.z*delta,"Kriecht hinein",false)
	actor.keep_facing = false
	actor.global_position = (ground+pose.basis.z*1.0).lerp(ground-pose.basis.z*0.95,smoothstep(0.25,1.0,share))
	if share<1.0:
		return true
	record.data.erase("climb")
	admit(record,entry.site,entry.level,entry.node)
	return false


## Einstieg eines Hauses, der at am nächsten liegt.
func entrance_near(site: Node3D, at: Vector3) -> Dictionary:
	var best := {}
	var gap := INF
	for level in ([site.floor_for(at),0] if site.floor_for(at)!=0 else [0]):
		var list: Array = Plan.spots(site,level)
		for grill in Plan.level(site,level).grills:
			if not grill.spot.low:
				continue
			var there: Vector3 = (site.global_transform*Plan.pose(site,level,grill.spot)).origin
			if there.distance_to(at)<gap:
				gap = there.distance_to(at)
				best = {"site":site,"level":level,"index":list.find(grill.spot),"spot":grill.spot,"node":grill.node}
	return best


## Selten kriecht ein Streifenpolizist aus dem Einsatz durch die Lüftung in den Rücken des Gesuchten.
func _send_flanker(sure := false) -> Dictionary:
	if world.extras.of(&"vent_cop").size()>0:
		return {}
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		if player.health<=0 or world.crime.wanted(peer)<=0 or world.crime.nonlethal(peer) or not sure and randf()>(0.42 if inside(player.global_position) else 0.16):
			continue
		var here := whereabouts(player)
		var site: Node3D = world.city.nearest_building(here,0.5)
		if not Plan.has(site) or world.crime.escape_left(peer)>=0.0 and not sure:
			continue
		if not sure and _cops_near(here,35.0)<2:
			continue
		# Der entfernteste Einstieg der Etage: Er hat einen Weg vor sich.
		var level: int = site.floor_for(here-Vector3.UP*0.6)
		var far := {}
		var gap := -1.0
		for grill in Plan.level(site,level).grills:
			var there: Vector3 = (site.global_transform*Plan.pose(site,level,grill.spot)).origin
			if there.distance_to(here)>gap:
				gap = there.distance_to(here)
				far = grill
		if far.is_empty():
			continue
		var record: Dictionary = world.extras.spawn(&"vent_cop",point(site,level,far.node),0.0,{"title":"Polizist","police":true,"sidearm":&"pistol","seed":randi(),"health":100},
			{"area":maxi(0,world.gangs.area_at(here)),"goal":here,"pause":0.0,"side":1.0,"peer":peer})
		admit(record,site,level,far.node)
		return record
	return {}


func think_flanker(record: Dictionary, delta: float) -> void:
	var player := world.players.get_node_or_null(str(record.data.peer)) as CharacterBody3D
	if player and (player.health<=0 or world.crime.wanted(record.data.peer)<=0):
		player = null
	if emerging(record,delta) or hunt(record,delta,player,0.95,1.15,16):
		return
	world.street_cops._think_officer(record,delta)
