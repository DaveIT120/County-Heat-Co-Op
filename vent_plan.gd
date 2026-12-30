extends RefCounted
## Lüftung eines Hauses, aus dem Zufall seines Grundrisses: je Etage ein Netz enger Gänge unter allen Zimmern, mit
## Gittern in die Räume (oben: nur hinausschauen und springen, unten: Ein- und Ausstieg), eine Rampe zur nächsten
## Etage und manchmal ein Gitter an der Außenwand. Hier wird nur gerechnet; gebaut und benutzt wird es in county_vents.gd.
##
## Knoten liegen auf einem Raster (i,j) im Grundriss des Hauses. Alle Maße in Metern, Orte im Haus als (x,z).

const WIDE := 0.94
const HIGH := 0.82
const RISE := 1.24
const LOW_SIZE := Vector2(0.86,0.66)
const TOP_SIZE := Vector2(0.66,0.36)
const TOP_AT := 2.34
const MOST_ROOMS := 7
const KINDS := ["stash","casino","bank"]
const WAYS: Array[Vector2i] = [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]


static func has(site: Node3D) -> bool:
	return is_instance_valid(site) and site.has_method("uses_generated_rooms") and site.uses_generated_rooms() and not site.has_meta("stash_tier") \
		and not site.get_meta("underground_bar",false) and site.get_meta("kind","") not in KINDS and minf(site.footprint.x,site.footprint.y)>=3.4


## Ändert sich der Grundriss (Tapetenwechsel, Umbau), gilt ein neues Netz.
static func _book(site: Node3D) -> Dictionary:
	var key := [site.layout_seed(),site.room_generation(),site.player_owned_layout,site.get("plan_revision")]
	var book: Dictionary = site.get_meta("vent_book",{})
	if book.get("key",[])!=key:
		book = {"key":key,"levels":{},"spots":{}}
		site.set_meta("vent_book",book)
	return book


static func _raster(site: Node3D) -> Dictionary:
	var half: Vector2 = site.footprint*0.5-Vector2.ONE*0.62
	var count := Vector2i(maxi(3,roundi(half.x*2.0/2.2)+1),maxi(3,roundi(half.y*2.0/2.2)+1))
	return {"half":half,"count":count,"step":half*2.0/Vector2(count-Vector2i.ONE)}


static func place(site: Node3D, node: Vector2i) -> Vector2:
	var raster := _raster(site)
	return -raster.half+raster.step*Vector2(node)


## Rampe von Etage level zur nächsten: {foot, top, between} oder leer.
static func ramp(site: Node3D, level: int) -> Dictionary:
	if level<0 or level>=site.storeys:
		return {}
	var raster := _raster(site)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_book(site).key[0],level,"rampe"])
	var column := 0 if level%2==0 else int(raster.count.x)-1
	var span := mini(ceili(2.7/raster.step.y),int(raster.count.y)-1)
	var from := rng.randi_range(0,int(raster.count.y)-1-span)
	var nodes: Array[Vector2i] = []
	for i in span+1:
		nodes.append(Vector2i(column,from+i))
	if rng.randf()<0.5:
		nodes.reverse()
	return {"foot":nodes[0],"top":nodes[-1],"between":nodes.slice(1,-1)}


## Zimmer, in denen sich Einbrecher lohnen: In besseren Häusern sind ihre Gitter verschweißt.
const VALUABLE := ["study","manager","server","stock","archive","parts","sales"]


## Dieses Gitter lässt sich nicht öffnen. Ein Einstieg je Etage bleibt immer.
static func welded(site: Node3D, index: int, at: int) -> bool:
	var book := _book(site)
	if not book.has("welded"):
		book.welded = {}
	if not book.welded.has(index):
		var shut := {}
		var list := spots(site,index)
		var plan: Dictionary = site.generated_floor(index)
		if site.get("profile")!=null and float(site.profile.difficulty)>=4.5:
			for i in list.size():
				if not list[i].outside and plan.rooms[list[i].room].use in VALUABLE:
					shut[i] = true
			var open := range(list.size()).filter(func(i): return list[i].low and not shut.has(i))
			if open.is_empty():
				for i in list.size():
					if list[i].low:
						shut.erase(i)
						break
		book.welded[index] = shut
	return book.welded[index].has(at)


## Hindernisse im Gang: Luftsensor (blinkt, löst Alarm aus) und Ventilator (läuft im Takt). [{kind, edge, a, b, id}]
static func hazards(site: Node3D, index: int) -> Array:
	var book := _book(site)
	if not book.has("hazards"):
		book.hazards = {}
	if book.hazards.has(index):
		return book.hazards[index]
	var found := []
	book.hazards[index] = found
	var difficulty: float = site.profile.difficulty if site.get("profile")!=null else 0.0
	var wanted: Array[String] = []
	if difficulty>=3.4:
		wanted.append("sensor")
	if difficulty>=5.6:
		wanted.append("fan")
	if difficulty>=7.6:
		wanted.append("sensor")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([book.key[0],index,"hindernis"])
	var free: Array = level(site,index).edges.keys()
	free = free.filter(func(way): return place(site,Vector2i(way.x,way.y)).distance_to(place(site,Vector2i(way.z,way.w)))>=WIDE+0.55)
	for kind in wanted:
		if free.is_empty():
			break
		var way: Vector4i = free.pop_at(rng.randi_range(0,free.size()-1))
		found.append({"kind":kind,"edge":way,"a":Vector2i(way.x,way.y),"b":Vector2i(way.z,way.w),"id":found.size()})
	return found


static func edge(a: Vector2i, b: Vector2i) -> Vector4i:
	return Vector4i(a.x,a.y,b.x,b.y) if a.x<b.x or a.x==b.x and a.y<b.y else Vector4i(b.x,b.y,a.x,a.y)


## Netz einer Etage: {nodes: {Knoten: Zimmer oder -1}, edges: {Kante: true}, grills: [{node, side, spot}]}.
static func level(site: Node3D, index: int) -> Dictionary:
	var book := _book(site)
	if book.levels.has(index):
		return book.levels[index]
	var raster := _raster(site)
	var count: Vector2i = raster.count
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([book.key[0],index,"luft"])
	var up := ramp(site,index)
	var down := ramp(site,index-1)
	var shut := {}
	var barred := {}
	for flight in [up,down]:
		if flight.is_empty():
			continue
		for node in flight.between:
			shut[node] = true
		var chain: Array = [flight.foot]+flight.between+[flight.top]
		for i in chain.size()-1:
			barred[edge(chain[i],chain[i+1])] = true
	var stops: Array[Vector2i] = []
	if not up.is_empty():
		stops.append(up.foot)
	if not down.is_empty() and down.top not in stops:
		stops.append(down.top)
	var list := spots(site,index)
	var grills := []
	var taken := {}
	for spot in list:
		var best := Vector2i(-1,-1)
		var rating := INF
		for i in count.x:
			for j in count.y:
				var node := Vector2i(i,j)
				if shut.has(node) or taken.has(node) or node in stops:
					continue
				var gap: float = (-raster.half+raster.step*Vector2(node)).distance_to(spot.at-spot.normal*0.2)
				if gap<rating:
					rating = gap
					best = node
		if best.x<0:
			continue
		taken[best] = true
		grills.append({"node":best,"spot":spot})
	for grill in grills:
		stops.append(grill.node)
	if stops.is_empty():
		stops.append(Vector2i(1,1))
	var weights := {}
	for i in count.x:
		for j in count.y:
			for way in [Vector2i(1,0),Vector2i(0,1)]:
				weights[edge(Vector2i(i,j),Vector2i(i,j)+way)] = rng.randf_range(0.6,1.7)
	var nodes := {stops[0]:true}
	var edges := {}
	for i in range(1,stops.size()):
		_join(nodes.duplicate(),stops[i],count,shut,barred,weights,nodes,edges,false)
	# Rundwege: ein, zwei weitere Verbindungen, die noch nicht da sind.
	for i in (1 if count.x*count.y<16 else 2):
		var from: Vector2i = stops[rng.randi_range(0,stops.size()-1)]
		var to: Vector2i = stops[rng.randi_range(0,stops.size()-1)]
		if from!=to:
			_join({from:true},to,count,shut,barred,weights,nodes,edges,true)
	# Das Gitter sitzt an einer Seite, an der kein Gang weitergeht.
	for grill in grills:
		var free: Array[Vector2i] = []
		for way in WAYS:
			if not edges.has(edge(grill.node,grill.node+way)) and not barred.has(edge(grill.node,grill.node+way)):
				free.append(way)
		var facing := Vector2i(Vector2(grill.spot.normal).round())
		grill.side = facing if facing in free else free[0] if not free.is_empty() else Vector2i.ZERO
	var result := {"nodes":nodes,"edges":edges,"grills":grills,"up":up,"down":down}
	book.levels[index] = result
	return result


static func _join(from: Dictionary, to: Vector2i, count: Vector2i, shut: Dictionary, barred: Dictionary, weights: Dictionary, nodes: Dictionary, edges: Dictionary, detour: bool) -> void:
	var cost := {}
	var back := {}
	var open: Array[Vector2i] = []
	for node in from:
		cost[node] = 0.0
		open.append(node)
	while not open.is_empty():
		var here := open[0]
		for node in open:
			if cost[node]<cost[here]:
				here = node
		open.erase(here)
		if here==to:
			break
		for way in WAYS:
			var next: Vector2i = here+way
			var step := edge(here,next)
			if next.x<0 or next.y<0 or next.x>=count.x or next.y>=count.y or shut.has(next) or barred.has(step):
				continue
			var price: float = cost[here]+float(weights[step])*(5.0 if detour and edges.has(step) else 1.0)
			if not cost.has(next) or price<cost[next]-0.0001:
				if not cost.has(next):
					open.append(next)
				cost[next] = price
				back[next] = here
	if not cost.has(to):
		return
	var at := to
	nodes[at] = true
	while back.has(at):
		nodes[back[at]] = true
		edges[edge(at,back[at])] = true
		at = back[at]


# ---------------------------------------------------------------- Gitter in den Zimmern

## Gitter einer Etage: {at, normal (ins Zimmer), low (Ein- und Ausstieg), room, outside}.
static func spots(site: Node3D, index: int) -> Array:
	if not has(site) or index<0 or index>site.storeys:
		return []
	var book := _book(site)
	if book.spots.has(index):
		return book.spots[index]
	var plan: Dictionary = site.generated_floor(index)
	var found := []
	book.spots[index] = found
	if plan.is_empty():
		return found
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([book.key[0],index,"gitter"])
	var order := []
	for i in plan.rooms.size():
		if plan.rooms[i].use not in ["stairs","hall"] and minf(plan.rooms[i].rect.size.x,plan.rooms[i].rect.size.y)>=1.7:
			order.append(i)
	for i in range(order.size()-1,0,-1):
		var other := rng.randi_range(0,i)
		var kept: int = order[i]
		order[i] = order[other]
		order[other] = kept
	var room_for: int = mini(MOST_ROOMS,_raster(site).count.x*_raster(site).count.y/2)
	var low := 0
	for i in order.slice(0,room_for):
		# Mindestens ein Einstieg je Etage, sonst jedes zweite Zimmer.
		var ground: bool = low==0 or rng.randf()<0.45
		var spot := _wall_spot(site,plan,index,i,ground,rng)
		if spot.is_empty() and ground:
			spot = _wall_spot(site,plan,index,i,false,rng)
		if spot.is_empty():
			continue
		low += int(spot.low)
		found.append(spot)
	if index==0:
		var outer := _outer_spot(site,rng)
		if not outer.is_empty():
			found.append(outer)
	return found


static func _wall_spot(site: Node3D, plan: Dictionary, index: int, room: int, ground: bool, rng: RandomNumberGenerator) -> Dictionary:
	var rect: Rect2 = plan.rooms[room].rect
	var sides := [[Vector2(rect.position.x,rect.position.y),Vector2(rect.end.x,rect.position.y),Vector2(0,1)],[Vector2(rect.position.x,rect.end.y),rect.end,Vector2(0,-1)],
		[rect.position,Vector2(rect.position.x,rect.end.y),Vector2(1,0)],[Vector2(rect.end.x,rect.position.y),rect.end,Vector2(-1,0)]]
	var margin := 0.62
	var best := {}
	var rating := -INF
	for side in sides:
		var from: Vector2 = side[0]
		var to: Vector2 = side[1]
		var length := from.distance_to(to)
		if length<margin*2.0:
			continue
		var outer := absf(absf(from.x)-site.footprint.x*0.5)<0.5 and is_equal_approx(from.x,to.x) or absf(absf(from.y)-site.footprint.y*0.5)<0.5 and is_equal_approx(from.y,to.y)
		for i in 5:
			var at := from.lerp(to,lerpf(margin/length,1.0-margin/length,rng.randf()))
			if _taken(site,plan,index,at,from,to,ground):
				continue
			var value := rng.randf()+(0.0 if outer else 0.9)
			if value>rating:
				rating = value
				best = {"at":at,"normal":side[2],"low":ground,"room":room,"outside":false}
	return best


## Tür, offene Wand, Treppe oder Haustür an dieser Stelle?
## Glasscheiben in Innenwänden: in Werkstätten vor dem Auftraggeber, damit man ihn von der Halle aus sieht. [{from, to}]
const COUNTER := -2.64


static func panes(site: Node3D, plan: Dictionary) -> Array:
	var found := []
	if str(site.get_meta("kind",""))!="garage" or site.player_owned_layout:
		return found
	for wall in plan.walls:
		if not wall.has("a") or not is_equal_approx(wall.from.y,wall.to.y) or "workshop" not in [plan.rooms[wall.a].use,plan.rooms[wall.b].use]:
			continue
		var door: float = (wall.from.x+wall.to.x)*0.5
		var half: float = float(wall.get("width",0.0))*0.5 if wall.kind!="wall" else 0.0
		for piece in [Vector2(wall.from.x+0.16,door-half-0.16),Vector2(door+half+0.16,wall.to.x-0.16)]:
			var from := maxf(piece.x,COUNTER-1.7)
			var to := minf(piece.y,COUNTER+1.7)
			if to-from>0.7:
				found.append({"from":Vector2(from,wall.from.y),"to":Vector2(to,wall.from.y),"wall":wall})
	return found


static func _taken(site: Node3D, plan: Dictionary, index: int, at: Vector2, from: Vector2, to: Vector2, ground: bool) -> bool:
	var along_x := is_equal_approx(from.y,to.y)
	for wall in plan.walls:
		if wall.kind=="wall" and not wall.get("gone",false):
			continue
		var middle: Vector2 = wall.from.lerp(wall.to,0.5)
		var wide: float = wall.from.distance_to(wall.to) if wall.get("gone",false) else float(wall.get("width",1.0))
		if absf((middle.y if along_x else middle.x)-(at.y if along_x else at.x))<0.25 and is_equal_approx(wall.from.y,wall.to.y)==along_x \
			and absf((middle.x if along_x else middle.y)-(at.x if along_x else at.y))<wide*0.5+0.62:
			return true
	if index==0 and along_x:
		for pane in panes(site,plan):
			if absf(pane.from.y-at.y)<0.25 and at.x>pane.from.x-0.35 and at.x<pane.to.x+0.35:
				return true
	for door in ([site.front_door,site.rear_door] if index==0 else [site.balcony_doors.get(index)]):
		if is_instance_valid(door):
			var point: Vector3 = site.to_local(door.global_position)
			if Vector2(point.x,point.z).distance_to(at)<1.9:
				return true
	if index==0 and site.garage_side!=0 and at.distance_to(Vector2(site.footprint.x*0.5*site.garage_side,site.footprint.y*0.5-3.1))<1.6:
		return true
	return false


## Manche Häuser haben auch draußen ein Gitter: hinten neben der Hintertür, sonst vorn neben der Haustür.
static func _outer_spot(site: Node3D, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf()>0.42 or site.footprint.x<4.6 or not is_instance_valid(site.front_door):
		return {}
	var back: bool = is_instance_valid(site.rear_door)
	var door: Vector3 = site.to_local((site.rear_door if back else site.front_door).global_position)
	var side := 1.0 if rng.randf()<0.5 else -1.0
	if site.garage_side!=0:
		side = -float(site.garage_side)
	var x := door.x+side*1.55
	if absf(x)>site.footprint.x*0.5-0.6:
		x = door.x-side*1.55
	if absf(x)>site.footprint.x*0.5-0.6:
		return {}
	var way := -1.0 if back else 1.0
	return {"at":Vector2(x,way*site.footprint.y*0.5),"normal":Vector2(0,way),"low":true,"room":-1,"outside":true}


# ---------------------------------------------------------------- Aussehen

static var _meshes := {}
static var _paint: StandardMaterial3D


static func paint() -> StandardMaterial3D:
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.metallic = 0.25
		_paint.roughness = 0.62
	return _paint


## Quader [Mitte, Größe, Farbe] zu einem einzigen Mesh.
static func boxes(list: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry in list:
		var half: Vector3 = entry[1]*0.5
		tool.set_color(entry[2])
		for axis in 3:
			for sign in [-1.0,1.0]:
				var normal := Vector3.ZERO
				normal[axis] = sign
				var u := Vector3.ZERO
				u[(axis+1)%3] = 1.0
				var v := normal.cross(u)
				var corners := []
				for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
					corners.append(entry[0]+(normal+u*corner.x+v*corner.y)*half)
				tool.set_normal(normal)
				for i in [0,2,1,0,3,2]:
					tool.add_vertex(corners[i])
	return tool.commit()


static func _grill_mesh(part: String) -> ArrayMesh:
	if _meshes.has(part):
		return _meshes[part]
	var size := TOP_SIZE if part=="top" else LOW_SIZE
	var list := []
	var frame := Color("#7f8b8e")
	var dark := Color("#07090a")
	if part!="flap":
		list.append([Vector3(0,0,0.012),Vector3(size.x,size.y,0.02),dark])
		for side in [-1.0,1.0]:
			list.append([Vector3(side*size.x*0.5,0,0.03),Vector3(0.05,size.y+0.05,0.05),frame])
			list.append([Vector3(0,side*size.y*0.5,0.03),Vector3(size.x+0.05,0.05,0.05),frame])
	if part!="low":
		var slats := 4 if part=="top" else 7
		for i in slats:
			list.append([Vector3(0,size.y*(float(i)+0.5)/slats-size.y*(0.5 if part=="top" else 1.0),0.035),Vector3(size.x-0.05,0.032,0.030),Color("#a3adaf") if i%2 else Color("#96a1a3")])
		if part=="flap":
			for side in [-1.0,1.0]:
				list.append([Vector3(side*(size.x*0.5-0.05),-size.y*0.5,0.038),Vector3(0.05,size.y-0.04,0.035),Color("#8b979a")])
	var mesh := boxes(list)
	mesh.surface_set_material(0,paint())
	_meshes[part] = mesh
	return mesh


static func name_of(index: int, at: int) -> String:
	return "Luft_%d_%d" % [index,at]


## Ort eines Gitters im Haus (örtlich), Blick ins Zimmer ist +Z.
static func pose(site: Node3D, index: int, spot: Dictionary) -> Transform3D:
	var turn := atan2(spot.normal.x,spot.normal.y)
	var out: float = 0.14 if spot.outside else 0.125
	var high: float = (LOW_SIZE.y*0.5+0.05 if spot.low else minf(TOP_AT,_clear_height(site,index)-0.30))
	var floor_y: float = site.floor_height(index)+(0.0 if spot.outside else 0.08 if index==0 else 0.02)
	return Transform3D(Basis(Vector3.UP,turn),Vector3(spot.at.x+spot.normal.x*out,floor_y+high,spot.at.y+spot.normal.y*out))


static func _clear_height(site: Node3D, index: int) -> float:
	return site.ground_height if index==0 else site.STOREY-0.2


## Gitter eines Zimmers aufhängen (city_interior.gd).
static func dress(room: Node3D, site: Node3D, index: int, _y: float) -> void:
	var list := spots(site,index)
	for i in list.size():
		var spot: Dictionary = list[i]
		var root := Node3D.new()
		root.name = name_of(index,i)
		room.add_child(root)
		root.transform = room.transform.affine_inverse()*pose(site,index,spot)
		var frame := MeshInstance3D.new()
		frame.mesh = _grill_mesh("low" if spot.low else "top")
		root.add_child(frame)
		if spot.low:
			var flap := MeshInstance3D.new()
			flap.name = "Klappe"
			flap.mesh = _grill_mesh("flap")
			flap.position.y = LOW_SIZE.y*0.5
			flap.rotation = Vector3.ZERO
			root.add_child(flap)
		for mesh: MeshInstance3D in root.get_children():
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end = 30.0 if spot.outside else 20.0
