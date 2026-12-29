extends Node3D
## Dreizehn Sicherheitsgeräte neben Kamera und Laser. Welche in einem Haus hängen, folgt aus Name und Etage (auf allen
## Rechnern gleich). Jedes hat einen Schaltkasten mit Leuchte, den man trennen kann, und eine eigene Schwäche. Ohne
## Maske bleiben alle still; ohne Strom auch, nur der Stolperdraht nicht. Der Host entscheidet über Alarm und Schaden.

const Props := preload("res://prop_mesh.gd")
const Plan := preload("res://vent_plan.gd")
const Vision := preload("res://county_vision.gd")
const Sounds := preload("res://field_audio.gd")

## least: ab dieser Schwierigkeit. spot: door, wall, ceiling, room. alert: arbeitet erst nach dem Alarm.
## trade: nur in Geschäften und Villen. shoot: lässt sich zerschießen.
const KINDS := {
	&"tripwire":{"name":"Stolperdraht","least":2.8,"spot":"door","hint":"drüberspringen oder durchschneiden"},
	&"microphone":{"name":"Geräuschmelder","least":3.0,"spot":"wall","shoot":true,"hint":"hört Rennen, Schüsse und Scherben. Gehen ist leise genug"},
	&"motion":{"name":"Bewegungsmelder","least":3.4,"spot":"wall","shoot":true,"hint":"sieht nur schnelle Bewegung. Geduckt kommst du vorbei"},
	&"plate":{"name":"Druckplatte","least":4.0,"spot":"door","hint":"drüberspringen oder flach darüberkriechen"},
	&"dome":{"name":"Rundumkamera","least":4.4,"spot":"ceiling","shoot":true,"hint":"sieht alles im roten Kreis. Außen herum gehen oder abschießen"},
	&"siren":{"name":"Alarmsirene","least":4.4,"spot":"wall","shoot":true,"alert":true,"hint":"verrät dich nach dem Alarm, solange du im Haus bist"},
	&"blinker":{"name":"Taktlaser","least":5.4,"spot":"door","hint":"geht regelmäßig kurz aus. Dann durch"},
	&"fogger":{"name":"Nebelkanone","least":5.4,"spot":"room","alert":true,"hint":"füllt nach dem Alarm das Zimmer mit Nebel. Auch die Polizei sieht dann nichts"},
	&"shock":{"name":"Stromgitter","least":6.0,"spot":"door","trade":true,"hint":"steht im Takt unter Strom. Abwarten oder springen"},
	&"shutter":{"name":"Rollgitter","least":6.4,"spot":"door","alert":true,"trade":true,"hint":"schließt nach dem Alarm für 22 Sekunden. Der Kasten öffnet es"},
	&"drone":{"name":"Wachdrohne","least":7.0,"spot":"room","shoot":true,"trade":true,"hint":"fliegt immer dieselbe Runde. Dahinter bleiben oder abschießen"},
	&"gas":{"name":"Gasdüse","least":7.4,"spot":"room","alert":true,"trade":true,"hint":"bläst nach dem Alarm Reizgas. Raus aus dem grünen Kreis"},
	&"turret":{"name":"Selbstschussanlage","least":8.4,"spot":"ceiling","shoot":true,"alert":true,"trade":true,"hint":"schießt nach dem Alarm. Deckung nehmen oder zerschießen"},
}
const HOMES := ["house","terrace","apartment"]
const SLOT := 20
const TICK := 0.05
const RED := Color("#ff3b3b")
const GREEN := Color("#5dff8a")
const SHUT_TIME := 22.0
const GAS_REACH := 2.7
const DOME_REACH := 5.2

var world: Node3D
var security: Node3D
## Laufende Alarme: Hausname -> {"since", "seen"}
var alerts := {}
## Nur für Tests: diese Geräte in jedem Haus aufbauen.
var only: Array = []
var _tick := 0.0
var _slow := 0.0
var _resend := 0.0
var _hint := 0.0
var _hinted := {}
var _known := {}
var _speed := {}
var _next := {}
var _shining := {}


func setup(owner: Node3D, parent: Node3D) -> void:
	world = owner
	security = parent
	name = "Gadgets"


func reset_session() -> void:
	close_game()
	alerts.clear()
	_known.clear()
	_speed.clear()
	_next.clear()
	_hinted.clear()


# ---------------------------------------------------------------- Auswahl und Plätze

## Wie viele Geräte eine Etage bekommt.
static func budget(difficulty: float, level: int) -> int:
	return clampi(int((difficulty-1.6)/1.7),0,4)-int(level>0)


## Geräte einer Etage mit Platz im Grundriss: [{kind, at, normal, along, wide, room}].
func choose(site: Node3D, level: int, layout: Dictionary) -> Array:
	var chosen := []
	if layout.is_empty() or site.get_meta("kind","")=="casino":
		return chosen
	var difficulty: float = site.profile.difficulty
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([String(site.name),level,site.layout_seed(),"geraete"])
	var home: bool = site.get_meta("kind","") in HOMES
	var order := []
	for kind: StringName in KINDS:
		var row: Dictionary = KINDS[kind]
		if only.is_empty() and (difficulty<float(row.least) or home and row.get("trade",false)):
			continue
		if only.is_empty() or kind in only:
			# Je sicherer das Haus, desto eher die teuren Geräte.
			order.append([rng.randf()+float(row.least)*0.05,kind])
	order.sort_custom(func(a,b): return a[0]>b[0])
	var rooms := []
	for i in layout.rooms.size():
		var rect: Rect2 = layout.rooms[i].rect
		if layout.rooms[i].use not in ["stairs","washroom","hall"] and minf(rect.size.x,rect.size.y)>=2.2:
			rooms.append(i)
	var left := budget(difficulty,level) if only.is_empty() else only.size()
	if only.is_empty():
		left = mini(left,rooms.size()+1)
	var doors := _doorways(site,layout)
	var used := {}
	for entry in order:
		if left<=0:
			break
		var spot := {}
		match str(KINDS[entry[1]].spot):
			"door":
				if not doors.is_empty():
					spot = doors.pop_at(rng.randi_range(0,doors.size()-1))
					if rng.randf()<0.5:
						spot.normal = -spot.normal
			"wall":
				spot = _wall_place(site,level,layout,rooms,used,rng)
			_:
				var free := rooms.filter(func(i): return not used.has(i))
				if not free.is_empty():
					var room: int = free[rng.randi_range(0,free.size()-1)]
					used[room] = true
					spot = {"at":(layout.rooms[room].rect as Rect2).get_center(),"normal":Vector2(0,1),"room":room}
		if spot.is_empty():
			continue
		spot.kind = entry[1]
		chosen.append(spot)
		left -= 1
	return chosen


## Durchgänge zwischen zwei Zimmern mit Platz für den Kasten daneben. Treppenhäuser bleiben frei.
func _doorways(_site: Node3D, layout: Dictionary) -> Array:
	var found := []
	for edge in layout.walls:
		if edge.kind not in ["door","open"] or not edge.has("a") or "stairs" in [layout.rooms[edge.a].use,layout.rooms[edge.b].use]:
			continue
		var from: Vector2 = edge.from
		var to: Vector2 = edge.to
		if from.distance_to(to)*0.5<float(edge.width)*0.5+0.5:
			continue
		var along := from.direction_to(to)
		found.append({"at":from.lerp(to,0.5),"along":along,"normal":Vector2(-along.y,along.x),"wide":float(edge.width),"room":int(edge.a)})
	return found


func _wall_place(site: Node3D, level: int, layout: Dictionary, rooms: Array, used: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var grilles: Array = Plan.spots(site,level)
	for _try in 24:
		if rooms.is_empty():
			break
		var room: int = rooms[rng.randi_range(0,rooms.size()-1)]
		if used.has(room) and _try<12:
			continue
		var rect: Rect2 = layout.rooms[room].rect
		var side: Array = [[rect.position,Vector2(rect.end.x,rect.position.y),Vector2(0,1)],[Vector2(rect.position.x,rect.end.y),rect.end,Vector2(0,-1)],
			[rect.position,Vector2(rect.position.x,rect.end.y),Vector2(1,0)],[Vector2(rect.end.x,rect.position.y),rect.end,Vector2(-1,0)]][rng.randi_range(0,3)]
		var at: Vector2 = (side[0] as Vector2).lerp(side[1],rng.randf_range(0.25,0.75))
		# Außenwände haben Fenster, die Kameraecke gehört der Kamera.
		if absf(absf(at.x)-site.footprint.x*0.5)<0.5 or absf(absf(at.y)-site.footprint.y*0.5)<0.5 or at.distance_to(rect.end-Vector2(0.44,0.45))<1.1:
			continue
		if Plan._taken(site,layout,level,at,side[0],side[1],true) or grilles.any(func(spot): return spot.at.distance_to(at)<1.1):
			continue
		used[room] = true
		return {"at":at,"normal":side[2],"room":room}
	return {}


# ---------------------------------------------------------------- Bauen

func install(root: Node3D, site: Node3D, level: int, layout: Dictionary) -> Array:
	var list := []
	var base: float = site.floor_height(level)+(0.08 if level==0 else 0.02)
	var ceiling: float = site.ground_height if level==0 else site.STOREY-0.2
	for spot in choose(site,level,layout):
		var kind: StringName = spot.kind
		var row: Dictionary = KINDS[kind]
		var at: Vector2 = spot.at
		var way: Vector2 = spot.normal
		var node := Props.pivot(root,Vector3(at.x,base,at.y))
		node.name = "Gadget_%s" % kind
		node.rotation.y = atan2(-way.x,-way.y)
		var data := {"kind":kind,"node":node,"site":site,"level":level,"base":base,"spot":spot,"slot":SLOT+KINDS.keys().find(kind),"height":minf(ceiling,3.1)}
		var rect: Rect2 = layout.rooms[spot.room].rect
		data.rect = rect
		var box := Vector3.ZERO
		match str(row.spot):
			"door":
				box = Vector3(float(spot.wide)*0.5+0.34,1.35,-0.13)
			"wall":
				node.position += Vector3(way.x,0,way.y)*0.09
				box = Vector3(0,1.35,-0.03)
			_:
				# Kasten an einer Innenwand des Zimmers, von der Mitte aus gesehen.
				box = _box_place(site,level,layout,rect)-Vector3(at.x,0,at.y)
				box = node.basis.inverse()*box
		data.box = box
		call("_make_%s" % kind,node,data)
		_register(node,data,box)
		list.append(data)
	return list


## Freie Stelle an einer Wand für den Schaltkasten eines Geräts, das mitten im Zimmer hängt.
func _box_place(site: Node3D, level: int, layout: Dictionary, rect: Rect2) -> Vector3:
	var best := Vector3(rect.position.x+0.1,1.35,rect.get_center().y)
	var most := -INF
	for side in [[Vector2(rect.position.x,rect.position.y),Vector2(rect.end.x,rect.position.y),Vector2(0,1)],[Vector2(rect.position.x,rect.end.y),rect.end,Vector2(0,-1)],
			[rect.position,Vector2(rect.position.x,rect.end.y),Vector2(1,0)],[Vector2(rect.end.x,rect.position.y),rect.end,Vector2(-1,0)]]:
		for share in [0.5,0.35,0.65,0.22,0.78]:
			var at: Vector2 = (side[0] as Vector2).lerp(side[1],share)
			var value := -absf(share-0.5)
			if absf(absf(at.x)-site.footprint.x*0.5)<0.5 or absf(absf(at.y)-site.footprint.y*0.5)<0.5:
				value -= 2.0
			if Plan._taken(site,layout,level,at,side[0],side[1],true):
				value -= 4.0
			if value>most:
				most = value
				var spot: Vector2 = at+side[2]*0.12
				best = Vector3(spot.x,1.35,spot.y)
	return best


func _register(node: Node3D, data: Dictionary, box: Vector3) -> void:
	var row: Dictionary = KINDS[data.kind]
	var action := StringName("security_cut_%s_%d_%d" % [data.site.name,data.level,data.slot])
	data.action = action
	node.set_meta("action",action)
	var anchor := Props.pivot(node,box)
	_mesh(anchor,[[Vector3.ZERO,Vector3(0.20,0.27,0.20),Color("#3f484d")],[Vector3(0,-0.02,0),Vector3(0.15,0.16,0.215),Color("#59656b")],[Vector3(0,0.35,0),Vector3(0.03,0.45,0.03),Color("#2a3034")]])
	data.lamp = _glow(anchor,Vector3(0.045,0.045,0.225),Vector3(0,0.10,0),RED)
	var cable := Props.area(anchor,Vector3(0.34,0.40,0.34),Vector3.ZERO,action)
	security._devices[action] = {"equipment":node,"cable":cable,"kind":String(data.kind),"site":data.site,"floor":data.level,"gadget":data}
	if row.get("shoot",false):
		var body: Node3D = data.get("head",node)
		var target := StaticBody3D.new()
		target.collision_layer = 16
		target.collision_mask = 0
		target.set_meta("security_camera",action)
		body.add_child(target)
		Props.solid_box(target,Vector3(0.36,0.32,0.36),data.get("aim",Vector3.ZERO))
		security._devices[action].shot_target = target
	var until: float = security._disabled.get(action,0.0)
	if until>0.0:
		switched(security._devices[action],until,true)


func _mesh(parent: Node3D, list: Array) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = Plan.boxes(list)
	mesh.material_override = Plan.paint()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 32.0
	parent.add_child(mesh)
	return mesh


func _shine(tint: Color, strength := 1.0) -> StandardMaterial3D:
	var key := [tint,strength]
	if not _shining.has(key):
		var skin := StandardMaterial3D.new()
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.albedo_color = Color(tint,strength)
		skin.disable_fog = true
		if strength<1.0:
			skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Über dem Raumdunkel, wie der Laserstrahl.
		skin.render_priority = 20
		_shining[key] = skin
	return _shining[key]


func _glow(parent: Node3D, size: Vector3, at: Vector3, tint: Color, strength := 1.0) -> MeshInstance3D:
	var part := Props.box(parent,size,at,_shine(tint,strength))
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 32.0
	return part


## Kreis am Boden, am Zimmer abgeschnitten: Bis hierhin reicht das Gerät.
func _circle(node: Node3D, data: Dictionary, reach: float, tint: Color) -> MeshInstance3D:
	var ring := PackedVector2Array()
	for i in 36:
		ring.append(data.spot.at+Vector2.from_angle(TAU*i/36.0)*reach)
	var rect: Rect2 = (data.rect as Rect2).grow(-0.12)
	var shapes := Geometry2D.intersect_polygons(ring,PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]))
	var disc := MeshInstance3D.new()
	if not shapes.is_empty():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var flat: PackedVector2Array = shapes[0]
		for i in flat.size():
			var a: Vector2 = flat[i]-data.spot.at
			var b: Vector2 = flat[(i+1)%flat.size()]-data.spot.at
			for point in [Vector2.ZERO,a,b,a*0.96,a,b,a*0.96,b,b*0.96]:
				tool.add_vertex(node.basis.inverse()*Vector3(point.x,0.03,point.y))
		disc.mesh = tool.commit()
	# Deckend gemischt statt aufgehellt, sonst sieht man ihn auf hellem Boden nicht.
	var skin := _shine(tint,0.13).duplicate() as StandardMaterial3D
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	skin.albedo_color.a = 0.26
	disc.material_override = skin
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(disc)
	disc.hide()
	return disc


func _make_tripwire(node: Node3D, data: Dictionary) -> void:
	var half: float = data.spot.wide*0.5
	_mesh(node,[[Vector3(-half,0.17,-0.5),Vector3(0.06,0.34,0.06),Color("#7a5b35")],[Vector3(half,0.17,-0.5),Vector3(0.06,0.34,0.06),Color("#7a5b35")],
		[Vector3(half+0.06,0.30,-0.54),Vector3(0.09,0.12,0.09),Color("#b9bec0")],[Vector3(half+0.15,0.26,-0.54),Vector3(0.08,0.10,0.08),Color("#a7473a")]])
	data.beam = _glow(node,Vector3(half*2.0,0.012,0.012),Vector3(0,0.28,-0.5),Color("#d8dfe2"),0.85)


func _make_microphone(node: Node3D, data: Dictionary) -> void:
	data.head = Props.pivot(node,Vector3(0,2.1,-0.06))
	_mesh(data.head,[[Vector3.ZERO,Vector3(0.24,0.24,0.10),Color("#d7dcdd")],[Vector3(0,0.03,-0.055),Vector3(0.15,0.12,0.02),Color("#2c3337")]])
	data.bars = []
	for i in 5:
		data.bars.append(_glow(data.head,Vector3(0.018,0.02+0.012*i,0.012),Vector3(-0.05+i*0.025,-0.075,-0.055),GREEN if i<3 else RED))


func _make_motion(node: Node3D, data: Dictionary) -> void:
	data.head = Props.pivot(node,Vector3(0,2.15,-0.07))
	_mesh(data.head,[[Vector3.ZERO,Vector3(0.14,0.22,0.11),Color("#e6e6e0")],[Vector3(0,-0.03,-0.055),Vector3(0.10,0.10,0.03),Color("#aeb8bb")]])
	data.eye = _glow(data.head,Vector3(0.022,0.022,0.02),Vector3(0,0.07,-0.055),RED)
	data.head.set_meta("action",StringName("security_cut_%s_%d_%d" % [data.site.name,data.level,data.slot]))


func _make_plate(node: Node3D, data: Dictionary) -> void:
	var wide: float = minf(data.spot.wide-0.1,1.7)
	data.half = Vector2(wide*0.5,0.42)
	data.push = -0.62
	_mesh(node,[[Vector3(0,0.012,-0.62),Vector3(wide,0.024,0.84),Color("#2b2f31")],[Vector3(0,0.026,-0.62),Vector3(wide-0.14,0.008,0.70),Color("#4a5257")]])
	data.edge = []
	for side in [-1.0,1.0]:
		data.edge.append(_glow(node,Vector3(wide,0.010,0.03),Vector3(0,0.028,-0.62+side*0.405),Color("#ffb13b"),0.8))


func _ceiling_pole(node: Node3D, data: Dictionary, list: Array) -> void:
	var real: float = data.site.ground_height if data.level==0 else data.site.STOREY-0.2
	if real>float(data.height)+0.02:
		list.append([Vector3(0,(real+data.height)*0.5,0),Vector3(0.05,real-data.height,0.05),Color("#3a4246")])
	_mesh(node,list)


func _make_dome(node: Node3D, data: Dictionary) -> void:
	_ceiling_pole(node,data,[[Vector3(0,data.height-0.03,0),Vector3(0.30,0.06,0.30),Color("#d9dddd")]])
	data.head = Props.pivot(node,Vector3(0,data.height-0.12,0))
	Props.ellipsoid(data.head,Vector3(0.13,0.13,0.13),Vector3.ZERO,Props.material("#15191c",0.3,0.18)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	data.eye = _glow(data.head,Vector3(0.05,0.05,0.02),Vector3(0,-0.05,-0.115),RED)
	data.disc = _circle(node,data,DOME_REACH,RED)


func _make_siren(node: Node3D, data: Dictionary) -> void:
	data.head = Props.pivot(node,Vector3(0,2.2,-0.08))
	_mesh(data.head,[[Vector3.ZERO,Vector3(0.30,0.20,0.12),Color("#c9382f")],[Vector3(0,-0.02,-0.07),Vector3(0.20,0.10,0.03),Color("#30363a")]])
	data.eye = _glow(data.head,Vector3(0.12,0.09,0.10),Vector3(0,0.14,0),Color("#ff8a2b"))


func _make_blinker(node: Node3D, data: Dictionary) -> void:
	var half: float = data.spot.wide*0.5
	_mesh(node,[[Vector3(-half-0.02,0.95,-0.13),Vector3(0.07,1.7,0.07),Color("#30383c")],[Vector3(half+0.02,0.95,-0.13),Vector3(0.07,1.7,0.07),Color("#30383c")]])
	data.beam = Props.pivot(node,Vector3(0,0,-0.13))
	for high in [0.22,0.62,1.02,1.42]:
		_glow(data.beam,Vector3(half*2.0,0.018,0.018),Vector3(0,high,0),RED,0.95)
		_glow(data.beam,Vector3(half*2.0,0.07,0.07),Vector3(0,high,0),RED,0.18)


func _make_fogger(node: Node3D, data: Dictionary) -> void:
	_ceiling_pole(node,data,[[Vector3(0,data.height-0.09,0),Vector3(0.42,0.18,0.28),Color("#e2e5e5")],[Vector3(0,data.height-0.20,0),Vector3(0.10,0.06,0.10),Color("#1f2427")]])


func _make_shock(node: Node3D, data: Dictionary) -> void:
	var wide: float = minf(data.spot.wide-0.1,1.7)
	data.half = Vector2(wide*0.5,0.45)
	data.push = -0.65
	var list := [[Vector3(0,0.010,-0.65),Vector3(wide,0.020,0.90),Color("#1d2225")]]
	for i in 7:
		list.append([Vector3(0,0.028,-1.04+i*0.13),Vector3(wide-0.08,0.02,0.035),Color("#b98a3c") if i%2 else Color("#9aa4a8")])
	_mesh(node,list)
	data.beam = _glow(node,Vector3(wide-0.06,0.012,0.86),Vector3(0,0.046,-0.65),Color("#6fd6ff"),0.42)


func _make_shutter(node: Node3D, data: Dictionary) -> void:
	var wide: float = data.spot.wide+0.16
	_mesh(node,[[Vector3(0,2.36,-0.17),Vector3(wide+0.1,0.24,0.24),Color("#59636a")],[Vector3(-wide*0.5,1.12,-0.17),Vector3(0.06,2.24,0.08),Color("#3c454a")],[Vector3(wide*0.5,1.12,-0.17),Vector3(0.06,2.24,0.08),Color("#3c454a")]])
	var list := []
	for i in 14:
		list.append([Vector3(0,-0.08-i*0.16,0),Vector3(wide-0.05,0.045,0.03),Color("#a5afb3")])
	for i in 9:
		list.append([Vector3((float(i)/8.0-0.5)*(wide-0.12),-1.12,0),Vector3(0.03,2.24,0.022),Color("#88949a")])
	data.gate = Props.pivot(node,Vector3(0,2.30,-0.17))
	_mesh(data.gate,list)
	data.gate.scale.y = 0.03
	data.gate.hide()
	data.shut = 0.0
	data.free = 0.0
	data.wall = StaticBody3D.new()
	data.wall.collision_layer = 0
	data.wall.collision_mask = 0
	node.add_child(data.wall)
	Props.solid_box(data.wall,Vector3(wide,2.3,0.08),Vector3(0,1.15,-0.17))


func _make_drone(node: Node3D, data: Dictionary) -> void:
	data.head = Props.pivot(node,Vector3(0,2.05,0))
	_mesh(data.head,[[Vector3.ZERO,Vector3(0.20,0.08,0.24),Color("#20272b")],[Vector3(0,0.045,0),Vector3(0.44,0.02,0.04),Color("#3b464c")],[Vector3(0,0.045,0.02),Vector3(0.04,0.02,0.44),Color("#3b464c")],
		[Vector3(0,-0.055,-0.09),Vector3(0.08,0.06,0.08),Color("#0c0f11")]])
	data.rotors = []
	for corner in [Vector3(-0.21,0.07,0),Vector3(0.21,0.07,0),Vector3(0,0.07,-0.19),Vector3(0,0.07,0.23)]:
		data.rotors.append(_glow(data.head,Vector3(0.22,0.006,0.03),corner,Color("#9fb0b7"),0.5))
	data.eye = _glow(data.head,Vector3(0.04,0.03,0.02),Vector3(0,-0.055,-0.135),RED)
	data.head.set_meta("action",StringName("security_cut_%s_%d_%d" % [data.site.name,data.level,data.slot]))
	data.head.set_meta("mount_height",2.05)


func _make_gas(node: Node3D, data: Dictionary) -> void:
	_ceiling_pole(node,data,[[Vector3(0,data.height-0.04,0),Vector3(0.20,0.08,0.20),Color("#46602f")],[Vector3(0,data.height-0.11,0),Vector3(0.09,0.08,0.09),Color("#b7c94a")]])
	data.disc = _circle(node,data,GAS_REACH,Color("#8fd13a"))


func _make_turret(node: Node3D, data: Dictionary) -> void:
	_ceiling_pole(node,data,[[Vector3(0,data.height-0.05,0),Vector3(0.34,0.10,0.34),Color("#3b4448")]])
	data.head = Props.pivot(node,Vector3(0,data.height-0.24,0))
	_mesh(data.head,[[Vector3.ZERO,Vector3(0.24,0.20,0.32),Color("#556067")],[Vector3(-0.05,-0.02,-0.30),Vector3(0.045,0.045,0.34),Color("#181c1f")],[Vector3(0.05,-0.02,-0.30),Vector3(0.045,0.045,0.34),Color("#181c1f")],[Vector3(0.16,0,0.02),Vector3(0.09,0.14,0.18),Color("#6d5a2c")]])
	data.eye = _glow(data.head,Vector3(0.05,0.05,0.02),Vector3(0,0.06,-0.165),RED)
	data.beam = _glow(data.head,Vector3(0.012,0.012,1.0),Vector3(0,0.06,-0.5),RED,0.7)
	data.beam.hide()
	data.lock = 0.0
	data.burst = 5


# ---------------------------------------------------------------- Zustand

func active(data: Dictionary) -> bool:
	return is_instance_valid(data.node) and security._device_active(data.node)


func _alert_age(site: Node3D) -> float:
	var alert: Dictionary = alerts.get(String(site.name),{})
	return -1.0 if alert.is_empty() else world.clock.seconds()-float(alert.since)


## Kasten getrennt, zerschossen oder wieder in Betrieb (auf allen Rechnern).
func switched(device: Dictionary, until: float, quiet := false) -> void:
	var data: Dictionary = device.gadget
	if is_inf(until):
		if device.has("shot_target") and is_instance_valid(device.shot_target):
			device.shot_target.set_deferred("collision_layer",0)
		if not quiet and data.node.is_inside_tree():
			var at: Vector3 = (data.get("head",data.node) as Node3D).global_position
			Sounds.play_at(self,&"glass",at,14.0,-15.0)
			for i in 5:
				world.ordnance.puff(at,Vector3(randf_range(-1,1),randf_range(0,1),randf_range(-1,1))*2.0,0.4,0.04,0.02,4,1.2)
	_show(data)


func _floors() -> Array:
	var found := []
	for floors: Dictionary in security._installed.values():
		for floor_data: Dictionary in floors.values():
			if floor_data.has("gadgets") and not floor_data.gadgets.is_empty():
				found.append(floor_data.gadgets)
	return found


## Kameraartige Geräte für den Sehkegel-Durchgang: [Figur, Boden, Reichweite, Art].
func watchers() -> Array:
	var found := []
	for list in _floors():
		for data in list:
			if data.kind==&"drone" and active(data):
				found.append([data.head,data.head.global_position-Vector3.UP*1.95,7.0,"camera"])
			elif data.kind==&"motion" and active(data):
				found.append([data.head,data.head.global_position-Vector3.UP*2.05,6.0,"sensor"])
	return found


## Was diesen Maskierten gerade bemerkt: [[Knoten, Zuwachs je Durchgang]] (Host, aus _player_awareness).
func noticed(player: CharacterBody3D, space: PhysicsDirectSpaceState3D) -> Array:
	var found := []
	if world.vents.inside(player.global_position):
		return found
	for data in _near(player):
		if data.kind not in [&"motion",&"dome"] or not active(data):
			continue
		var target := player.global_position+Vector3.UP*0.3
		var eye: Vector3 = data.head.global_position
		if data.kind==&"motion":
			if float(_speed.get(player.name,{}).get("pace",0.0))>3.7 and Vision.sees(eye,-data.head.global_basis.z,target,6.0,space,[player.get_rid()]):
				found.append([data.node,0.30])
		else:
			var local: Vector3 = data.site.to_local(player.global_position)
			var flat := Vector2(local.x,local.z)
			if flat.distance_to(data.spot.at)<DOME_REACH and (data.rect as Rect2).has_point(flat) and Vision._sight_ray(eye,target,space,[player.get_rid()]).is_empty():
				found.append([data.node,0.16])
	return found


## Ein Geräusch eines Maskierten (Host, aus security.hear).
func heard(at: Vector3, radius: float, peer: int) -> void:
	if radius<5.0 or peer<=0 or world.crime.wanted(peer)>0:
		return
	for list in _floors():
		for data in list:
			if data.kind!=&"microphone" or not active(data):
				continue
			var ear: Vector3 = data.head.global_position
			if absf(ear.y-0.6-at.y)>2.0 or ear.distance_to(at)>clampf(radius*1.25,0.0,11.0):
				continue
			var scores: Dictionary = security._suspicion.get(peer,{})
			var id: int = data.node.get_instance_id()
			var value: float = float(scores.get(id,{}).get("value",0.0))+(1.0 if radius>=12.0 else 0.30)
			data.level_until = world.clock.seconds()+0.5
			if value>=1.0:
				scores.erase(id)
				_raise(data,peer,at)
			else:
				scores[id] = {"value":value,"at":ear,"suspect":at-Vector3.UP*0.85,"seen":true,"camera":true,"guest":false,"hold_until":world.clock.seconds()+1.6}
			security._suspicion[peer] = scores


func _raise(data: Dictionary, peer: int, at: Vector3) -> void:
	var key := "%d:%s:%d" % [peer,data.site.name,data.level]
	var now: float = world.clock.seconds()
	if now<float(security._alarms.get(key,-1.0)):
		return
	security._alarms[key] = now+13.0
	world.crime.alarm(peer,at)
	_all(&"_trip",[data.action])


func _all(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv(&"rpc",[method]+args)


@rpc("authority","call_remote","reliable")
func _trip(action: StringName) -> void:
	var device: Dictionary = security._devices.get(action,{})
	if not device.is_empty() and is_instance_valid(device.equipment):
		Sounds.play_at(self,&"heist_laser_trip",device.equipment.global_position+Vector3.UP,24.0,-4.0,1.1)


func _near(player: Node3D) -> Array:
	var site: Node3D = world.city.nearest_building(player.global_position,1.0)
	if not security._installed.has(site):
		return []
	return security._installed[site].get(site.floor_for(player.global_position-Vector3.UP*0.6),{}).get("gadgets",[])


# ---------------------------------------------------------------- Ablauf

func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = TICK
	var now: float = world.clock.seconds()
	for player in world.players.get_children():
		var mark: Dictionary = _speed.get(player.name,{"at":player.global_position,"pace":0.0})
		var pace: float = (player.global_position-mark.at).slide(Vector3.UP).length()/maxf(delta,TICK)
		_speed[player.name] = {"at":player.global_position,"pace":lerpf(mark.pace,minf(pace,14.0),0.2)}
		if multiplayer.is_server() and player.health>0 and player.car_pose<0.03 and not world.vents.inside(player.global_position):
			var peer: int = player.get_multiplayer_authority()
			if world.crime.masked(peer):
				for data in _near(player):
					if active(data) and has_method("_touch_%s" % data.kind):
						call("_touch_%s" % data.kind,data,player,peer,now)
	var alarmed := false
	for list in _floors():
		for data in list:
			if data.kind in [&"drone",&"shutter",&"turret"]:
				call("_run_%s" % data.kind,data,now)
			alarmed = alarmed or alerts.has(String(data.site.name))
	_slow -= TICK
	if _slow>0.0:
		return
	_slow = 0.2
	if multiplayer.is_server():
		_watch_alerts(now)
	for list in _floors():
		for data in list:
			_show(data)
			if alarmed and KINDS[data.kind].get("alert",false) and has_method("_alert_%s" % data.kind) and active(data):
				var age := _alert_age(data.site)
				if age>=0.0:
					call("_alert_%s" % data.kind,data,age,now)
	_give_hint()


## Alarm im Haus: Ein maskierter Gesuchter ist drin. Klingt ab, sobald sechs Sekunden keiner mehr da ist.
func _watch_alerts(now: float) -> void:
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		if player.health<=0 or world.crime.wanted(peer)<=0 or not world.crime.masked(peer):
			continue
		var here: Vector3 = world.vents.whereabouts(player)
		var site: Node3D = world.city.nearest_building(here,0.5)
		if not security._installed.has(site) or not site.inside_footprint(here,0.1):
			continue
		var label := String(site.name)
		if not alerts.has(label):
			alerts[label] = {"since":now,"seen":now}
		alerts[label].seen = now
	for label in alerts.keys():
		if now-float(alerts[label].seen)>6.0:
			alerts.erase(label)
	_resend -= 0.2
	var starts := {}
	for label in alerts:
		starts[label] = alerts[label].since
	if starts!=_known or _resend<=0.0 and not starts.is_empty():
		_known = starts
		_resend = 4.0
		if not multiplayer.get_peers().is_empty():
			_receive.rpc(starts)


## Nachzügler: was schon getrennt oder zerstört ist, und laufende Alarme.
func sync_peer(peer: int) -> void:
	for action in security._disabled:
		security._apply_disable.rpc_id(peer,action,security._disabled[action])
	_receive.rpc_id(peer,_known)


@rpc("authority","call_remote","reliable")
func _receive(starts: Dictionary) -> void:
	alerts.clear()
	for label in starts:
		alerts[label] = {"since":starts[label],"seen":starts[label]}


## Leuchten und Strahlen.
func _show(data: Dictionary) -> void:
	if not is_instance_valid(data.node):
		return
	var on := active(data)
	var now: float = world.clock.seconds()
	var mine: bool = world.crime.masked(multiplayer.get_unique_id())
	data.lamp.material_override = _shine(RED if on else GREEN)
	match data.kind:
		&"tripwire":
			data.beam.visible = on
		&"blinker":
			data.beam.visible = on and _pulse(data,now)
		&"shock":
			data.beam.visible = on and _pulse(data,now)
		&"plate":
			for part in data.edge:
				part.visible = on
		&"dome":
			data.eye.visible = on
			data.disc.visible = on and mine
		&"motion":
			data.eye.visible = on
		&"microphone":
			var loud: bool = now<float(data.get("level_until",0.0))
			for i in 5:
				data.bars[i].visible = on and (loud or i<1+int(sin(now*7.0+i)>0.3))
		&"siren":
			data.eye.visible = on and (_alert_age(data.site)<0.0 or fmod(now,0.8)<0.4)
		&"gas":
			var age := _alert_age(data.site)
			data.disc.visible = on and age>2.0 and age<13.0
		&"turret":
			data.eye.visible = on
			if not on:
				data.head.rotation.x = -0.7
				data.beam.hide()
		&"drone":
			data.eye.visible = on


## An im ersten Teil des Takts. Taktlaser 2,2 von 3,8 s, Stromgitter 1,7 von 3,5 s.
func _pulse(data: Dictionary, now: float) -> bool:
	return fposmod(now+float(data.slot),3.8)<2.2 if data.kind==&"blinker" else fposmod(now,3.5)<1.7


## Ort des Spielers im Durchgang: x quer, y Fußhöhe über dem Boden, z Abstand zur Wandebene.
func _foot(data: Dictionary, player: Node3D) -> Vector3:
	return data.node.to_local(player.global_position)-Vector3.UP*0.92


func _touch_tripwire(data: Dictionary, player: CharacterBody3D, peer: int, now: float) -> void:
	var foot := _foot(data,player)
	if absf(foot.x)<data.spot.wide*0.5 and absf(foot.z+0.5)<0.24 and foot.y<0.26:
		# Der Draht reißt und scheppert: kein Alarm, aber das ganze Haus hört es.
		security._disable_device(data.action,now+90.0)
		_all(&"_rattle",[data.action])
		security.hear(player.global_position,16.0,peer)


@rpc("authority","call_remote","reliable")
func _rattle(action: StringName) -> void:
	var device: Dictionary = security._devices.get(action,{})
	if not device.is_empty() and is_instance_valid(device.equipment):
		Sounds.play_at(self,&"heist_grate_off",device.equipment.global_position,26.0,-2.0,1.5)


func _touch_plate(data: Dictionary, player: CharacterBody3D, peer: int, _now: float) -> void:
	var foot := _foot(data,player)
	if absf(foot.x)<data.half.x and absf(foot.z-data.push)<data.half.y and foot.y<0.16 and player.prone<0.6:
		_raise(data,peer,player.global_position)


func _touch_blinker(data: Dictionary, player: CharacterBody3D, peer: int, now: float) -> void:
	var foot := _foot(data,player)
	if _pulse(data,now) and _pulse(data,now-0.12) and absf(foot.x)<data.spot.wide*0.5 and absf(foot.z+0.13)<0.26:
		_raise(data,peer,player.global_position)


func _touch_shock(data: Dictionary, player: CharacterBody3D, peer: int, now: float) -> void:
	var foot := _foot(data,player)
	if not _pulse(data,now) or absf(foot.x)>data.half.x or absf(foot.z-data.push)>data.half.y or foot.y>0.18 or now<float(_next.get(peer,0.0)):
		return
	_next[peer] = now+2.6
	var back: Vector3 = data.node.global_basis.z*(-1.0 if foot.z<data.push else 1.0)
	world.characters._shove(peer,back*3.2+Vector3.UP*1.2,14,true)
	security.hear(player.global_position,6.0,peer)


func _run_drone(data: Dictionary, now: float) -> void:
	var head: Node3D = data.head
	if not active(data):
		head.position.y = move_toward(head.position.y,0.10,TICK*4.5)
		return
	# Runde an den Wänden des Zimmers entlang, aus der gemeinsamen Uhr: überall am selben Ort.
	var rect: Rect2 = (data.rect as Rect2).grow(-minf(1.0,minf(data.rect.size.x,data.rect.size.y)*0.32))
	var length := (rect.size.x+rect.size.y)*2.0
	var place := _along(rect,fposmod(now*1.15,length))
	var ahead := _along(rect,fposmod(now*1.15+0.5,length))
	var way: Vector2 = ahead-place
	var turn := Basis(Vector3.UP,atan2(-way.x,-way.y))
	var spot: Vector3 = data.node.basis.inverse()*Vector3(place.x-data.spot.at.x,0,place.y-data.spot.at.y)
	head.position = Vector3(spot.x,2.05+sin(now*2.1)*0.04,spot.z)
	head.basis = head.basis.slerp(data.node.basis.inverse()*turn,0.18).orthonormalized()
	for rotor in data.rotors:
		rotor.rotation.y = now*31.0
	if now>=float(data.get("hum",0.0)):
		data.hum = now+0.42
		Sounds.play_at(self,&"heist_drill",head.global_position,7.0,-34.0,2.6)


static func _along(rect: Rect2, way: float) -> Vector2:
	for side in [[rect.position,Vector2(1,0),rect.size.x],[Vector2(rect.end.x,rect.position.y),Vector2(0,1),rect.size.y],[rect.end,Vector2(-1,0),rect.size.x],[Vector2(rect.position.x,rect.end.y),Vector2(0,-1),rect.size.y]]:
		if way<=side[2]:
			return side[0]+side[1]*way
		way -= side[2]
	return rect.position


func _run_shutter(data: Dictionary, now: float) -> void:
	var age := _alert_age(data.site)
	var close: bool = age>1.2 and age<SHUT_TIME+1.2 and active(data)
	if close:
		# Bewohner und Polizei haben den Schlüssel: Vor ihnen geht es auf. Und es klemmt niemanden ein.
		var middle: Vector3 = data.node.global_position+Vector3.UP
		if now>=float(data.get("look",0.0)):
			data.look = now+0.2
			for actor in get_tree().get_nodes_in_group("county_actor"):
				if actor.health>0 and actor.global_position.distance_squared_to(middle)<2.6*2.6:
					data.free = now+2.5
					break
			if data.shut<0.9:
				for player in world.players.get_children():
					var foot := _foot(data,player)
					if absf(foot.x)<data.spot.wide*0.5+0.4 and absf(foot.z+0.17)<0.6 and absf(foot.y)<1.8:
						data.free = maxf(data.free,now+0.4)
		close = now>=float(data.free)
	var goal := 1.0 if close else 0.0
	if data.shut==goal:
		return
	if data.shut in [0.0,1.0]:
		Sounds.play_at(self,&"heist_grate_off",data.node.global_position+Vector3.UP,24.0,-4.0,0.6)
	data.shut = move_toward(data.shut,goal,TICK*(1.8 if close else 2.4))
	data.gate.visible = data.shut>0.0
	data.gate.scale.y = maxf(0.03,data.shut)
	data.wall.collision_layer = 1 if data.shut>0.9 else 0


func _run_turret(data: Dictionary, now: float) -> void:
	if not active(data):
		return
	var head: Node3D = data.head
	var player: CharacterBody3D = null
	if _alert_age(data.site)>1.0:
		var gap := 13.0*13.0
		var space := get_world_3d().direct_space_state
		for body in world.players.get_children():
			var peer: int = body.get_multiplayer_authority()
			var distance: float = body.global_position.distance_squared_to(head.global_position)
			if body.health>0 and distance<gap and world.crime.masked(peer) and world.crime.wanted(peer)>0 and absf(body.global_position.y-head.global_position.y)<3.6 \
				and Vision._sight_ray(head.global_position,body.global_position+Vector3.UP*0.2,space,[body.get_rid()]).is_empty() \
				and not world.ordnance.smoked(head.global_position,body.global_position):
				gap = distance
				player = body
	data.beam.visible = player!=null
	if not player:
		data.lock = 0.0
		head.rotation.x = lerp_angle(head.rotation.x,-0.35,0.05)
		return
	var at := player.global_position+Vector3.UP*0.1
	var aim := Basis.looking_at(head.global_position.direction_to(at),Vector3.UP)
	head.global_basis = head.global_basis.orthonormalized().slerp(aim,0.16)
	var reach := head.global_position.distance_to(at)
	data.beam.scale.z = reach
	data.beam.position.z = -reach*0.5
	if data.lock==0.0:
		Sounds.play_at(self,&"heist_keypad_beep",head.global_position,20.0,-6.0,0.8)
	data.lock += TICK
	if not multiplayer.is_server() or data.lock<1.3 or now<float(data.get("fire",0.0)):
		return
	data.burst -= 1
	data.fire = now+0.24
	if data.burst<=0:
		data.burst = 5
		data.fire = now+2.0
	# Wer rennt, wird oft verfehlt.
	var hit: bool = (-head.global_basis.z).dot(head.global_position.direction_to(at))>0.985 and randf()>(0.6 if float(_speed.get(player.name,{}).get("pace",0.0))>5.0 else 0.25)
	_all(&"_fire",[data.action,at if hit else at+Vector3(randf_range(-0.7,0.7),randf_range(-0.8,0.6),randf_range(-0.7,0.7))])
	if hit:
		_harm(player,7,head.global_position,&"ammo_9mm")


@rpc("authority","call_remote","unreliable")
func _fire(action: StringName, to: Vector3) -> void:
	var device: Dictionary = security._devices.get(action,{})
	if device.is_empty() or not is_instance_valid(device.equipment):
		return
	var head: Node3D = device.gadget.head
	var from := head.global_position-head.global_basis.z*0.48
	world.field_site._play_tracer(from,to,0.0)
	Sounds.play_shot(self,&"police_smg",from,false)


func _harm(player: Node3D, damage: int, at: Vector3, caliber: StringName) -> void:
	var peer := player.get_multiplayer_authority()
	if peer==multiplayer.get_unique_id():
		_hurt(damage,at,caliber)
	else:
		_hurt.rpc_id(peer,damage,at,caliber)


@rpc("authority","call_remote","reliable")
func _hurt(damage: int, at: Vector3, caliber: StringName) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player and player.health>0:
		player.apply_damage(damage,at,caliber)


# ---------------------------------------------------------------- Nach dem Alarm

func _alert_siren(data: Dictionary, _age: float, now: float) -> void:
	if now>=float(data.get("ring",0.0)):
		data.ring = now+1.5
		Sounds.play_at(self,&"heist_laser_trip",data.head.global_position,70.0,2.0,0.62)
	if multiplayer.is_server() and now>=float(data.get("call",0.0)):
		data.call = now+2.0
		for player in world.players.get_children():
			var peer: int = player.get_multiplayer_authority()
			if player.health>0 and world.crime.masked(peer) and world.crime.wanted(peer)>0 and not world.vents.inside(player.global_position) and data.site.inside_footprint(player.global_position,0.0):
				world.crime.spot(peer,player.global_position)


func _alert_fogger(data: Dictionary, age: float, now: float) -> void:
	if age<2.0 or age>8.0 or float(data.get("used",-1.0))==float(alerts[String(data.site.name)].since):
		return
	data.used = alerts[String(data.site.name)].since
	var at: Vector3 = data.node.global_position
	world.ordnance._smokes.append({"at":at+Vector3.UP*1.3,"until":world.ordnance.now+16.0,"next":0.0,"since":world.ordnance.now,"peer":0})
	Sounds.play_at(self,&"gas",at+Vector3.UP*2.0,26.0,-2.0,0.7)


func _alert_gas(data: Dictionary, age: float, now: float) -> void:
	if age<3.0 or age>13.0:
		return
	var at: Vector3 = data.node.global_position
	var turn := randf()*TAU
	world.ordnance.puff(at+Vector3.UP*(data.height-0.2),Vector3(cos(turn)*1.4,-1.6,sin(turn)*1.4),2.2,0.2,1.1,3,1.0)
	if now>=float(data.get("hiss",0.0)):
		data.hiss = now+1.4
		Sounds.play_at(self,&"gas",at+Vector3.UP*2.0,20.0,-7.0,1.1)
	if not multiplayer.is_server() or now<float(data.get("bite",0.0)):
		return
	data.bite = now+1.0
	for player in world.players.get_children():
		var local: Vector3 = data.site.to_local(player.global_position)
		var flat := Vector2(local.x,local.z)
		if player.health>0 and world.crime.masked(player.get_multiplayer_authority()) and flat.distance_to(data.spot.at)<GAS_REACH and (data.rect as Rect2).has_point(flat) and absf(local.y-data.base)<2.6:
			_harm(player,5,at,&"")


# ---------------------------------------------------------------- Minispiele am Kasten

## So lange bleibt ein Gerät aus; fehlerfrei länger.
const OFF := 55.0
const OFF_CLEAN := 90.0
var game: Control
var _game_action := &""
var _layer: CanvasLayer


@rpc("authority","call_remote","reliable")
func open_game(action: StringName) -> void:
	close_game()
	var device: Dictionary = security._devices.get(action,{})
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if device.is_empty() or not is_instance_valid(device.site) or not player:
		_finish_game(action,false,0,true)
		return
	if not _layer:
		_layer = CanvasLayer.new()
		_layer.layer = 40
		add_child(_layer)
	game = load("res://security_games/%s_game.gd" % device.kind).new()
	game.level = clampf((float(device.site.profile.difficulty)-2.8)/7.2,0.0,1.0)
	_game_action = action
	_layer.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	game.position = (get_viewport().get_visible_rect().size-game.custom_minimum_size)*0.5
	game.finished.connect(func(success: bool): _finish_game(action,success,game.mistakes,false))
	game.slipped.connect(func(): _tell_host(&"_game_noise",[action]))
	game.open(self)
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_game() -> void:
	if not is_instance_valid(game):
		return
	game.queue_free()
	game = null
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.input_enabled = world._active_panel==null
	if world._active_panel==null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Tasten und Maus gehen ans Minispiel (coop.gd). Escape bricht ab.
func handle(event: InputEvent) -> bool:
	if not is_instance_valid(game):
		return false
	if event.is_action_pressed("pause_menu"):
		_finish_game(_game_action,false,0,true)
		return true
	game.handle(event)
	return not event is InputEventMouseMotion


func _finish_game(action: StringName, success: bool, mistakes: int, quit: bool) -> void:
	close_game()
	_tell_host(&"_game_over",[action,success,mistakes,quit])


func _tell_host(method: StringName, args: Array) -> void:
	if multiplayer.is_server():
		callv(method,args)
	else:
		callv(&"rpc_id",[1,method]+args)


func _worker() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return sender if sender>0 else multiplayer.get_unique_id()


## Jeder Fehler ist im Zimmer zu hören.
@rpc("any_peer","call_remote","reliable")
func _game_noise(action: StringName) -> void:
	var peer := _worker()
	if multiplayer.is_server() and security._operations.get(peer,{}).get("action",&"")==action:
		var player := world.players.get_node_or_null(str(peer)) as Node3D
		if player:
			security.hear(player.global_position,4.5,peer)


@rpc("any_peer","call_remote","reliable")
func _game_over(action: StringName, success: bool, mistakes: int, quit: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer := _worker()
	var job: Dictionary = security._operations.get(peer,{})
	if job.get("kind","")!="game" or job.action!=action:
		return
	var target: Node3D = security._operation_target(peer,action)
	var quick: bool = world.clock.seconds()-float(job.since)<1.0
	security._cancel(peer)
	if quit or not target or quick:
		return
	if success:
		security._disable_device(action,world.clock.seconds()+(OFF_CLEAN if mistakes<=0 else OFF))
	else:
		_botched(action,peer)


## Dreimal danebengegriffen: Das Gerät tut, was es immer tut, oder es gibt Alarm.
func _botched(action: StringName, peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var device: Dictionary = security._devices.get(action,{})
	if not player or device.is_empty():
		return
	match str(device.kind):
		"tripwire":
			security._disable_device(action,world.clock.seconds()+90.0)
			_all(&"_rattle",[action])
			security.hear(player.global_position,16.0,peer)
		"shock":
			var back: Vector3 = (player.global_position-device.cable.global_position).slide(Vector3.UP).normalized()
			world.characters._shove(peer,back*3.2+Vector3.UP*1.2,14,true)
			security.hear(player.global_position,8.0,peer)
		"gas":
			_harm(player,15,device.cable.global_position,&"")
			world.crime.alarm(peer,player.global_position)
			_all(&"_trip",[action])
		_:
			world.crime.alarm(peer,player.global_position)
			_all(&"_trip",[action])


# ---------------------------------------------------------------- Texte

func prompt(device: Dictionary, broken: bool) -> String:
	var title: String = KINDS[device.gadget.kind].name
	return "%s %s" % [title,"zerstört" if broken else "lahmlegen"]


## Beim ersten Mal erklärt sich jedes Gerät selbst.
func _give_hint() -> void:
	_hint -= 0.2
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if _hint>0.0 or not player or not world.crime.masked(multiplayer.get_unique_id()) or world.vents.inside(player.global_position):
		return
	for data in _near(player):
		if _hinted.has(data.kind) or not active(data):
			continue
		var at: Vector3 = (data.get("head",data.node) as Node3D).global_position
		if at.distance_to(player.global_position)<5.5 and player.view_direction().dot(player.global_position.direction_to(at))>0.5:
			_hinted[data.kind] = true
			_hint = 5.0
			player.gear.notice("%s: %s" % [KINDS[data.kind].name,KINDS[data.kind].hint])
			player.gear._message_time = 4.5
			return
