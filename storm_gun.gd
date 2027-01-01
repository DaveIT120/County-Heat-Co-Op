extends RefCounted
## Der Blitzwerfer „Donnerwetter“ (facility, steht unten beim Sprengkopf): Modell, Rechnung und Bild der Blitze.
## Drei Ladungen, jede hält BEATS Stöße. Gehalten springt der Blitz von einem zum nächsten. Nachladen gibt es nicht.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const ID := &"arc_thrower"
const BEATS := 32
const REACH := 17.0
const WIDE := 0.24
const JUMP := 6.0
const MOST := 5
const DAMAGE := 64

static var _shows := {}
static var _roar := {}


## Wen der Blitz trifft: [Ziele der Reihe nach], das erste am nächsten an der Blickrichtung (nur Host).
static func victims(ordnance: Node3D, peer: int, from: Vector3, way: Vector3) -> Array:
	var all := []
	for actor in ordnance.get_tree().get_nodes_in_group("county_actor"):
		if actor.health>0 and actor.visible and actor.global_position.distance_to(from)<REACH+JUMP:
			all.append([actor,actor.global_position+Vector3.UP])
	for player: CharacterBody3D in ordnance.world.players.get_children():
		if player.health>0 and player.get_multiplayer_authority()!=peer and player.global_position.distance_to(from)<REACH:
			all.append([player,player.global_position])
	var hits := []
	var best := {}
	var rating := INF
	for entry in all:
		var to: Vector3 = entry[1]-from
		var off := way.angle_to(to)
		if to.length()<REACH and off<maxf(WIDE,0.8/maxf(to.length(),0.5)) and off+to.length()*0.01<rating and ordnance._open(from,entry[1]):
			rating = off+to.length()*0.01
			best = {"hit":entry}
	if best.is_empty():
		return hits
	hits.append(best.hit)
	while hits.size()<MOST:
		var last: Vector3 = hits[-1][1]
		var near: Array = all.filter(func(entry): return entry not in hits and entry[1].distance_to(last)<JUMP and ordnance._open(last,entry[1]))
		if near.is_empty():
			break
		near.sort_custom(func(a,b): return a[1].distance_squared_to(last)<b[1].distance_squared_to(last))
		hits.append(near[0])
	return hits


static func fire(ordnance: Node3D, peer: int, from: Vector3, way: Vector3) -> void:
	var line := PackedVector3Array([from])
	var hits := victims(ordnance,peer,from,way)
	for i in hits.size():
		var body: Node3D = hits[i][0]
		line.append(hits[i][1])
		if body is CharacterBody3D and not body.has_method("suffer"):
			var id := body.get_multiplayer_authority()
			if id==ordnance.multiplayer.get_unique_id():
				ordnance._scald(5.0)
			else:
				ordnance._scald.rpc_id(id,5.0)
		else:
			body.suffer(DAMAGE if i==0 else DAMAGE*2/3,from,peer,0.15)
	if hits.is_empty():
		var wall: Dictionary = ordnance._ray(from,from+way*REACH)
		line.append(wall.position if not wall.is_empty() else from+way*REACH)
		if not wall.is_empty():
			if wall.collider is CharacterBody3D and wall.collider.is_in_group("county_vehicle") and not wall.collider.wrecked:
				wall.collider.set_meta("blame",peer)
				wall.collider.condition.x = maxf(0.0,wall.collider.condition.x-7.0)
				wall.collider._update_damage_state(0.0)
			elif randf()<0.06:
				ordnance.ignite(wall.position,peer,4.0)
	ordnance._all(ordnance._show_storm,[peer,line])


# ---------------------------------------------------------------- Bild

static func _paint(color: Color, glow: float, clear: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = color*Color(glow,glow,glow,1.0)
	if clear:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return paint


static func _jag(from: Vector3, to: Vector3, wild: float) -> PackedVector3Array:
	var steps := clampi(ceili(from.distance_to(to)/0.55),3,22)
	var path := PackedVector3Array([from])
	for i in range(1,steps):
		path.append(from.lerp(to,float(i)/steps)+Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*wild*sin(PI*i/steps)**0.5)
	path.append(to)
	return path


static func _ribbon(mesh: ImmediateMesh, path: PackedVector3Array, thick: float) -> void:
	for i in path.size()-1:
		var along := (path[i+1]-path[i]).normalized()
		var side := along.cross(Vector3.UP if absf(along.y)<0.9 else Vector3.RIGHT).normalized()*thick
		for lift: Vector3 in [side,side.cross(along)]:
			for spot: Vector3 in [path[i]-lift,path[i]+lift,path[i+1]+lift,path[i]-lift,path[i+1]+lift,path[i+1]-lift]:
				mesh.surface_add_vertex(spot)


static func show(ordnance: Node3D, peer: int, line: PackedVector3Array) -> void:
	var node: MeshInstance3D = _shows.get(peer) if is_instance_valid(_shows.get(peer)) else null
	if not node:
		node = MeshInstance3D.new()
		node.mesh = ImmediateMesh.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta("looks",[_paint(Color("#f2f8ff"),2.2,false),_paint(Color(0.20,0.45,1.0,0.30),1.0,true)])
		var light := OmniLight3D.new()
		light.light_color = Color("#8fc0ff")
		light.omni_range = 11.0
		node.add_child(light)
		ordnance.add_child(node)
		_shows[peer] = node
	var me := ordnance.world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if peer==ordnance.multiplayer.get_unique_id() and me and not me.third_person:
		# Die Waffe in der Hand liegt näher am Auge als in der Welt: Der Blitz soll vorn aus der Gabel kommen.
		var eye: Transform3D = me.camera.global_transform
		line[0] = eye*Vector3(0.055,-0.21,-0.90)
	var mesh: ImmediateMesh = node.mesh
	var bolts := []
	for i in line.size()-1:
		for k in (3 if i==0 else 2):
			bolts.append([_jag(line[i],line[i+1],0.10+0.10*k),0.011 if k==0 else 0.006])
		var stem: PackedVector3Array = bolts[-1][0]
		for k in 3:
			var root: Vector3 = stem[randi_range(1,stem.size()-1)]
			bolts.append([_jag(root,root+Vector3(randf_range(-1,1),randf_range(-0.8,1),randf_range(-1,1))*0.9,0.14),0.004])
	mesh.clear_surfaces()
	for pass_id in 2:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,node.get_meta("looks")[pass_id])
		for bolt in bolts:
			_ribbon(mesh,bolt[0],bolt[1]*(1.0 if pass_id==0 else 5.5))
		mesh.surface_end()
	var light: OmniLight3D = node.get_child(0)
	light.global_position = line[1].lerp(line[0],0.15)
	light.light_energy = randf_range(2.2,4.2)
	node.show()
	var stamp := Time.get_ticks_msec()
	node.set_meta("stamp",stamp)
	ordnance.get_tree().create_timer(0.11).timeout.connect(func():
		if is_instance_valid(node) and int(node.get_meta("stamp"))==stamp:
			node.hide())
	if stamp-int(_roar.get(peer,-999))>260:
		_roar[peer] = stamp
		Sounds.play_at(ordnance,&"facility_zap",line[0],60.0,2.0,randf_range(0.85,1.35))


# ---------------------------------------------------------------- Modell

## Selber Aufbau wie long_gun_models.gd launcher(): Mündung nach -Z, Griff am Ursprung.
static func build(root: Node3D, L: GDScript) -> Dictionary:
	root = Props.pivot(root,Vector3.ZERO)
	var gun := {"root":root}
	gun.front = Props.pivot(root,Vector3(0,0,-0.25))
	gun.slide = Props.pivot(root,Vector3(0.035,0.065,-0.10))
	gun.magazine = Props.pivot(root,Vector3(0,-0.030,-0.17))
	gun.feed = Props.pivot(gun.magazine,Vector3.ZERO)
	var dark: Material = L._m("#1b2026",0.45,0.5)
	var shell: Material = L._m("#8d959b",0.35,0.45)
	var poly: Material = L._m("#121418",0.05,0.88)
	var copper: Material = L._m("#c0703a",0.8,0.3)
	var hazard: Material = L._m("#e0b020",0.1,0.55)
	var white: Material = L._m("#dfe3e4",0.05,0.35)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color("#bfe0ff")
	blue.emission_enabled = true
	blue.emission = Color("#4aa0ff")
	blue.emission_energy_multiplier = 2.4
	# Gehäuse, Griff, Schulterstütze
	L._p(root,[0.060,0.004,0.060,0.076,0.040,0.092,-0.262,0.092,-0.290,0.074,-0.290,0.022,-0.262,0.000,-0.110,-0.008,0.040,-0.008],0.074,0.011,shell)
	for side in [-1,1]:
		L._p(root,[0.030,0.022,0.030,0.050,-0.240,0.050,-0.254,0.036,-0.240,0.022],0.005,0.001,dark,side*0.037)
		for i in 5:
			L._p(root,[-0.010-i*0.046,0.024,-0.026-i*0.046,0.048,-0.040-i*0.046,0.048,-0.024-i*0.046,0.024],0.003,0.0008,hazard,side*0.0405)
	L._grip(root,poly,dark,0.044)
	L._p(root,[0.056,0.010,0.058,0.074,0.190,0.070,0.214,0.060,0.214,-0.040,0.188,-0.046,0.120,0.004],0.046,0.008,poly)
	# Drei Ladungen: Glasröhren quer über dem Gehäuse
	for i in 3:
		var z := 0.010-i*0.094
		for end: float in [0.036,-0.036]:
			L._tube(root,0.0270,z+end+0.007,z+end-0.007,0.122,dark)
		L._tube(root,0.0200,z+0.030,z-0.030,0.122,blue)
		L._tube(root,0.0060,z+0.046,z-0.046,0.122,copper)
		L._b(root,Vector3(0.030,0.018,0.070),Vector3(0,0.096,z),dark)
	# Spule
	L._tube(root,0.0150,-0.280,-0.600,0.050,dark)
	for i in 11:
		L._tube(root,0.0290,-0.300-i*0.020,-0.312-i*0.020,0.050,copper)
	for z: float in [-0.292,-0.530]:
		L._tube(root,0.0400,z+0.008,z-0.008,0.050,white)
	# Gabel mit Kugel, aus der die Blitze kommen
	for k in 3:
		var turn := TAU*k/3.0+PI*0.5
		var out := Vector3(cos(turn),sin(turn),0)
		var prong: MeshInstance3D = L._b(root,Vector3(0.012,0.012,0.150),Vector3(0,0.050,-0.610)+out*0.042,shell)
		prong.basis = Basis.looking_at(Vector3(0,0,-1)+out*0.22,Vector3.UP)
		L._b(root,Vector3(0.018,0.018,0.018),Vector3(0,0.050,-0.690)+out*0.058,copper)
	var orb := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.024
	ball.height = 0.048
	ball.radial_segments = 12
	ball.rings = 6
	orb.mesh = ball
	orb.material_override = blue
	orb.position = Vector3(0,0.050,-0.624)
	root.add_child(orb)
	# Vorderer Halt und dickes Kabel zur Spule
	L._p(gun.front,[-0.300,0.004,-0.300,0.026,-0.440,0.026,-0.450,0.014,-0.440,-0.002],0.050,0.009,poly)
	for i in 6:
		var a := i/5.0
		L._b(root,Vector3(0.014,0.014,0.050),Vector3(-0.046,0.020-sin(a*PI)*0.030,-0.160-a*0.160),poly)
	Props.box(gun.slide,Vector3(0.016,0.016,0.040),Vector3(0.008,0,0),copper)
	# Kondensator unten
	Props.cylinder(gun.feed,0.0340,0.100,Vector3(0,-0.040,0),dark)
	Props.cylinder(gun.feed,0.0352,0.020,Vector3(0,-0.040,0),hazard)
	Props.cylinder(gun.feed,0.0200,0.030,Vector3(0,0.020,0),copper)
	return {"parts":{"slide":gun.slide,"front":gun.front,"magazine":gun.magazine,"stock_feed":gun.feed,"grab":Vector3(-0.046,-0.045,0.012),"lamp_at":Vector3(0,-0.006,-0.470),"muzzle_y":0.050},"length":0.72,"muzzle":-0.66,"top":0.150}
