extends "res://county_building.gd"
## Ein Haus der Altstadt von innen. city_infill.gd baut es erst, wenn jemand davorsteht, und räumt es danach weg.
## Außen bleibt der gerechnete Würfel; hier kommen Innenwände, Decken, Treppe und eine echte Haustür dazu. Die
## Zimmer verteilt derselbe Grundriss-Algorithmus wie überall (county_room_layout.gd). Wo er nicht hineinpasst,
## gibt es ein Treppenhaus mit Wohnungen, in ganz kleinen Häusern eine einzelne Wohnung im Erdgeschoss.
## Bewohner, Kameras, Laser, Schlösser und Beute hängen sich wie bei jedem Gebäude an (county_security.gd).

const WALL := 0.15
const DOORS := ["#5b3a28","#2f4a3f","#6b2a24","#2d3b52","#7a5a34","#3a3a3a"]
enum {FAMILY, STAIRWELL, NARROW, FLAT, SHED}
var style := FLAT
## Treppe quer an der Rückwand statt längs an der rechten Seite
var turned := false
var stair := STAIR_WIDTH
var hall := 1.05
var high := 0.0
var number := 0


## Was in einen Würfel dieser Größe passt.
static func style_for(w: float, d: float, levels: int) -> Array:
	if minf(w,d)<3.4 and levels<2:
		return [SHED,false]
	if levels>=2:
		if w>=10.1 and d>=8.2:
			return [FAMILY,false]
		if w>=5.0 and d>=6.6 and (d>=w or d>=7.4):
			return [STAIRWELL,false]
		if w>=7.0 and d>=5.0:
			return [STAIRWELL,true]
		if climbable(w,d):
			# Schmales Haus: ein Haushalt über alle Etagen, steile Treppe an der Seite oder hinten quer.
			return [NARROW,w>d]
	elif w>=8.2 and d>=8.2:
		return [FAMILY,false]
	return [FLAT,false]


## Passt eine Treppe hinein? Sonst baut city_infill.gd das Haus nur einstöckig: Kein Haus ist höher, als man kommt.
static func climbable(w: float, d: float) -> bool:
	return maxf(w,d)>=4.6 and minf(w,d)>=2.9


func prepare(house: Array, height: float) -> void:
	number = int(house[6])
	high = height
	var picked := style_for(float(house[2]),float(house[3]),int(house[5]))
	style = picked[0]
	turned = picked[1]
	var kind := "terrace" if style==FAMILY else "apartment"
	set_meta("kind",kind)
	set_meta("row",true)
	profile = Property.make(absi(String(name).hash())+number,kind)
	if house.size()>7:
		Property.kurogane(profile,kind)
	if style!=FAMILY:
		profile.title = {STAIRWELL:"Treppenhaus Nr. %d",FLAT:"Kleine Wohnung Nr. %d",SHED:"Schuppen Nr. %d",NARROW:"Schmales Haus Nr. %d"}[style] % (number%190+1)
		# Kleine Wohnungen haben selten teure Technik.
		profile.difficulty = minf(profile.difficulty,[10.0,7.0,6.0,4.5,2.5][style])
	interior_seed = number
	footprint = Vector2(float(house[2])-WALL*2.0,float(house[3])-WALL*2.0)
	room_size = footprint
	storeys = 0 if style>=FLAT else maxi(1,floori((high-2.75)/STOREY))
	base_height = clampf(high-storeys*STOREY,2.7,3.9 if storeys>0 else 3.1)
	ground_height = base_height
	if style==NARROW:
		base_height = clampf(high-storeys*STOREY,2.7,3.1)
		ground_height = base_height
	var across := footprint.y if turned else footprint.x
	if style==STAIRWELL:
		stair = clampf(across*0.24,1.10,1.9)
		hall = 1.05 if across<7.5 else 1.3
	elif style==NARROW:
		stair = clampf(across*0.27,0.80,1.15)
	_plan = {"floors":[],"rear":0.0,"hall_x":0.0,"landing":0.0}
	_wall_color = ["#ded3bd","#c9d2c6","#d9c3b0","#cfd3d8","#e0d9c4"][number%5]
	if house.size()>7:
		_wall_color = ["#e8dfc9","#ddd2b6","#e3dccb"][number%3]


## U: quer zur Treppe, V: entlang der Treppe.
func _across() -> float:
	return footprint.y if turned else footprint.x


func _along() -> float:
	return footprint.x if turned else footprint.y


func stair_run() -> float:
	return minf(RUN,_along()-(1.7 if style==NARROW else 2.4))


## Vom gedachten Grundriss (Treppe rechts) in das gebaute Haus.
func _to_house(p: Vector2) -> Vector2:
	return Vector2(p.y,-p.x) if turned else p


func _rect_to_house(r: Rect2) -> Rect2:
	return Rect2(r.position.y,-r.end.x,r.size.y,r.size.x) if turned else r


func construct(epoch: int) -> void:
	layout_epoch = epoch
	var w := footprint.x
	var d := footprint.y
	front_door = add_door(self,Vector3(0,0.07,d*0.5+0.07),0.0,1.16,2.18)
	var leaf := preload("res://prop_mesh.gd").material(DOORS[(number/5)%DOORS.size()])
	for part in front_door.door.get_children():
		if part is MeshInstance3D and part.mesh is BoxMesh and part.mesh.size.y>1.5:
			part.material_override = leaf
	_box(Vector3(0,0.03,0),Vector3(w+0.1,0.10,d+0.1),"#8f8878",true)
	# Rahmen rund um die Haustür
	for side in [-1,1]:
		_box(Vector3(side*0.64,1.16,d*0.5+0.13),Vector3(0.10,2.32,0.18),"#d9d2bf",true)
	_box(Vector3(0,2.30,d*0.5+0.13),Vector3(1.38,0.12,0.18),"#d9d2bf",true)
	# Innenwände
	var roof := base_height+storeys*STOREY
	var tint := _wall_color
	for side in [-1,1]:
		_box(Vector3(side*(w*0.5+0.065),roof*0.5,0),Vector3(0.13,roof,d+0.26),tint,true)
	var wing := w*0.5-0.61
	for side in [-1,1]:
		_box(Vector3(side*(0.61+wing*0.5),roof*0.5,d*0.5+0.065),Vector3(wing,roof,0.13),tint,true)
	_box(Vector3(0,(roof+2.26)*0.5,d*0.5+0.065),Vector3(1.22,roof-2.26,0.13),tint,true)
	_box(Vector3(0,roof*0.5,-d*0.5-0.065),Vector3(w,roof,0.13),tint,true)
	_box(Vector3(0,roof-0.05,0),Vector3(w,0.10,d),"#d8d2c4",true)
	_windows(roof)
	if storeys>0:
		_flights()
	_batch(60.0)


## Fenster von innen: helle Scheiben mit Rahmen, dort, wo Platz an den Außenwänden ist.
func _windows(roof: float) -> void:
	if style==SHED:
		return
	var w := footprint.x
	var d := footprint.y
	for level in storeys+1:
		var y := floor_height(level)+1.55
		if y+0.8>roof:
			continue
		for face in [[w,Vector3(0,0,d*0.5-0.012),false],[w,Vector3(0,0,-d*0.5+0.012),false],[d,Vector3(w*0.5-0.012,0,0),true],[d,Vector3(-w*0.5+0.012,0,0),true]]:
			var count := maxi(1,floori((float(face[0])-0.7)/3.2))
			for i in count:
				var off: float = ((i+0.5)/count-0.5)*float(face[0])
				if level==0 and not face[2] and face[1].z>0.0 and absf(off)<1.35:
					continue
				var at: Vector3 = face[1]+(Vector3(0,y,off) if face[2] else Vector3(off,y,0))
				_box(at,Vector3(0.016,1.30,1.02) if face[2] else Vector3(1.02,1.30,0.016),"#dcd6c6")
				_box(at,Vector3(0.022,1.14,0.86) if face[2] else Vector3(0.86,1.14,0.022),"#8fb2bd")
				_box(at,Vector3(0.028,1.14,0.05) if face[2] else Vector3(0.05,1.14,0.028),"#dcd6c6")


## Kasten im gedachten Grundriss.
func _put(at: Vector3, size: Vector3, tint: String, solid := false) -> void:
	if turned:
		_box(Vector3(at.z,at.y,-at.x),Vector3(size.z,size.y,size.x),tint,solid)
	else:
		_box(at,size,tint,solid)


func _flights() -> void:
	var u := _across()
	var v := _along()
	var run := stair_run()
	var lane := u*0.5-stair*0.5
	var spin := Basis(Vector3.UP,PI*0.5) if turned else Basis.IDENTITY
	for level in storeys:
		var y := base_height+level*STOREY
		var lower := 0.08 if level==0 else y-STOREY
		_put(Vector3(-stair*0.5,y-0.09,0),Vector3(u-stair,0.18,v),"#cfc8b8",true)
		var landing := (v-run)*0.5
		for side in [-1,1]:
			_put(Vector3(lane,y-0.09,side*(run+landing)*0.5),Vector3(stair,0.18,landing),"#cfc8b8",true)
		# Stufen
		var rise := y-lower
		var steps := ceili(rise/0.19)
		for i in steps:
			_put(Vector3(lane,lower+(i+1)*rise/steps-0.085,run*(0.5-(i+0.5)/steps)),Vector3(stair,0.17,run/steps+0.015),"#9a7a5c" if style!=FAMILY else "#aa9279")
		var slope := Basis(Vector3.RIGHT,atan2(rise,run))
		var middle := Vector3(lane,(lower+y)*0.5,0)
		var ramp := Transform3D(spin,Vector3.ZERO)*Transform3D(slope,middle-slope.y*0.08)
		_solid(ramp,Vector3(stair,0.16,Vector2(run,rise).length()))
		if style in [STAIRWELL,NARROW]:
			# Geländer am Loch im Boden; im Familienhaus stehen dort Wände.
			var edge := u*0.5-stair-0.03
			_put(Vector3(edge,y+0.92,0),Vector3(0.07,0.07,run),"#5b4634")
			for i in 7:
				_put(Vector3(edge,y+0.46,run*(i/6.0-0.5)),Vector3(0.04,0.90,0.04),"#3c4144")
			_solid(Transform3D(spin,Vector3.ZERO)*Transform3D(Basis.IDENTITY,Vector3(edge,y+0.48,0)),Vector3(0.09,0.96,run))
			# Das letzte Loch endet an der Decke: vorn kein Schritt ins Leere.
			if level==storeys-1:
				_put(Vector3(lane,y+0.92,run*0.5+0.03),Vector3(stair,0.07,0.07),"#5b4634")
				_solid(Transform3D(spin,Vector3.ZERO)*Transform3D(Basis.IDENTITY,Vector3(lane,y+0.48,run*0.5+0.03)),Vector3(stair,0.96,0.09))
			if turned and level==0:
				_solid(Transform3D(spin,Vector3.ZERO)*Transform3D(Basis.IDENTITY,Vector3(edge,0.55,0)),Vector3(0.09,0.96,run))
				_put(Vector3(edge,0.98,0),Vector3(0.07,0.07,run),"#5b4634")
				for i in 7:
					_put(Vector3(edge,0.52,run*(i/6.0-0.5)),Vector3(0.04,0.90,0.04),"#3c4144")
		elif level==storeys-1:
			_solid(Transform3D(Basis.IDENTITY,Vector3(lane,y+0.48,run*0.5+0.03)),Vector3(stair,0.96,0.09))
			_put(Vector3(lane,y+0.92,run*0.5+0.03),Vector3(stair,0.07,0.07),"#5b4634")
	# Briefkästen und Klingelbrett im Hausflur
	if style==STAIRWELL and not turned:
		for i in mini(6,storeys*2):
			var x := -u*0.5+0.35+i*0.30
			if x<-0.90:
				_put(Vector3(x,1.45,v*0.5-0.05),Vector3(0.26,0.34,0.09),["#8d9aa0","#a05a4a","#5f7f6a"][i%3])


## Im schmalen Haus trennt oben nur ein Geländer das Zimmer von der Treppe: für das Licht ein einziger Raum.
func open_floor(level: int) -> bool:
	return style==NARROW and level>0


## Ein Zimmer bis über die Treppe hinweg verlängert.
func over_stairs(r: Rect2) -> Rect2:
	var half := footprint*0.5
	return Rect2(r.position.x,-half.y,r.size.x,r.end.y+half.y) if turned else Rect2(r.position.x,r.position.y,half.x-r.position.x,r.size.y)


## Mitte des Treppenlochs.
func stair_hole() -> Vector2:
	return _to_house(Vector2(_across()*0.5-stair*0.5,0))


# ---------------------------------------------------------------- Grundriss

func uses_generated_rooms() -> bool:
	return true


func can_remodel() -> bool:
	return false


func apply_layout(_epoch: int, _revision: int) -> void:
	_refit_pending = false


func renew_layout(_epoch: int, _visitors: PackedVector3Array) -> void:
	_refit_pending = false


func _make_generated_floor(index: int) -> Dictionary:
	if style==FAMILY:
		for attempt in 6:
			var plan := RoomLayout.generate("terrace",footprint,index,STAIR_WIDTH if storeys>0 else 0.0,stair_run(),layout_seed()+119*index+7907*attempt)
			if not plan.is_empty():
				return plan
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed()+131*index
	var rooms: Array[Dictionary] = []
	if storeys==0:
		_one_flat(rooms)
	elif style==NARROW:
		_narrow_floor(rooms,rng,index)
	elif index==0:
		_entrance_floor(rooms,rng)
	else:
		_flat_floor(rooms,rng)
	return _connect(rooms,index)


func _one_flat(rooms: Array[Dictionary]) -> void:
	var w := footprint.x
	var d := footprint.y
	if style==SHED:
		rooms.append({"rect":Rect2(-w*0.5,-d*0.5,w,d),"use":"tools" if number%2==0 else "stock","flat":1})
	elif d>=w and d>=5.2:
		var back := clampf(d*0.38,1.9,2.6)
		rooms.append({"rect":Rect2(-w*0.5,-d*0.5+back,w,d-back),"use":"lounge","flat":1})
		rooms.append({"rect":Rect2(-w*0.5,-d*0.5,w,back),"use":"washroom" if number%2==0 else "bedroom","flat":1})
	elif w>=5.2:
		var side := minf(w*0.36,w*0.5-1.0)
		rooms.append({"rect":Rect2(-w*0.5+side,-d*0.5,w-side,d),"use":"lounge","flat":1})
		rooms.append({"rect":Rect2(-w*0.5,-d*0.5,side,d),"use":"washroom" if number%2==0 else "bedroom","flat":1})
	else:
		rooms.append({"rect":Rect2(-w*0.5,-d*0.5,w,d),"use":"lounge","flat":1})


## Eine Wohnung in den Platz setzen, wenn es reicht mit zweitem Zimmer. away: Richtung weg vom Hausflur.
func _flat(rooms: Array[Dictionary], area: Rect2, away: Vector2, flat: int, rng: RandomNumberGenerator) -> void:
	var second: String = ["bedroom","washroom","kitchen","study"][rng.randi_range(0,3)]
	var deep := area.size.x if away.x!=0.0 else area.size.y
	if deep>=5.0:
		var share := clampf(deep*0.42,2.1,3.6)
		var far := area
		var near := area
		if away.x<0.0:
			far.size.x = share
			near.position.x += share
			near.size.x -= share
		elif away.y<0.0:
			far.size.y = share
			near.position.y += share
			near.size.y -= share
		else:
			far.position.y = area.end.y-share
			far.size.y = share
			near.size.y -= share
		rooms.append({"rect":near,"use":"lounge","flat":flat})
		rooms.append({"rect":far,"use":second,"flat":flat,"inner":true})
	else:
		rooms.append({"rect":area,"use":"lounge" if rng.randf()<0.75 else "bedroom","flat":flat})


## Eine Etage im schmalen Haus: neben der Treppe ein Zimmer, bei genug Tiefe zwei hintereinander.
func _narrow_floor(rooms: Array[Dictionary], rng: RandomNumberGenerator, index: int) -> void:
	var u := _across()
	var v := _along()
	var wide := u-stair
	var use: String = ["lounge" if index==0 else "bedroom","kitchen" if index==1 else "lounge","study","guest"][rng.randi_range(0,3) if index>1 else 0 if index==0 else 1]
	var second: String = ["kitchen","washroom","bedroom"][mini(index,2)]
	if v>=6.6 and wide>=2.0:
		# Vorn (Haustür) und hinten; beide liegen an einem Podest.
		var cut := clampf(v*0.42,2.4,3.6)
		rooms.append({"rect":Rect2(-u*0.5,-v*0.5+cut,wide,v-cut),"use":use,"flat":1})
		rooms.append({"rect":Rect2(-u*0.5,-v*0.5,wide,cut),"use":second,"flat":1,"inner":true})
	else:
		rooms.append({"rect":Rect2(-u*0.5,-v*0.5,wide,v),"use":use,"flat":1})
	_landings(rooms)
	if index==0:
		rooms.pop_back()


func _landings(rooms: Array[Dictionary]) -> void:
	var u := _across()
	var v := _along()
	var run := stair_run()
	rooms.append({"rect":Rect2(u*0.5-stair,run*0.5,stair,v*0.5-run*0.5),"use":"stairs","flat":0})
	rooms.append({"rect":Rect2(u*0.5-stair,-v*0.5,stair,v*0.5-run*0.5),"use":"stairs","flat":0})


func _entrance_floor(rooms: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	var u := _across()
	var v := _along()
	if turned:
		# Haustür an der langen Seite: Flur geradeaus zur Treppe, links und rechts je eine Wohnung.
		var inner := u-stair-hall
		rooms.append({"rect":Rect2(u*0.5-stair-hall,-v*0.5,hall,v),"use":"stairs","flat":0})
		rooms.append({"rect":Rect2(-u*0.5,-0.85,inner,1.7),"use":"stairs","flat":0})
		_landings(rooms)
		_flat(rooms,Rect2(-u*0.5,0.85,inner,v*0.5-0.85),Vector2(0,1),1,rng)
		_flat(rooms,Rect2(-u*0.5,-v*0.5,inner,v*0.5-0.85),Vector2(0,-1),2,rng)
		return
	var entry := 1.7
	rooms.append({"rect":Rect2(-u*0.5,v*0.5-entry,u-stair,entry),"use":"stairs","flat":0})
	_landings(rooms)
	rooms.pop_back() # hinten liegt kein Podest im Erdgeschoss
	var area := Rect2(-u*0.5,-v*0.5,u-stair,v-entry)
	if area.size.x>=6.4:
		var half := area.size.x*0.5
		_flat(rooms,Rect2(area.position,Vector2(half,area.size.y)),Vector2(0,-1),1,rng)
		_flat(rooms,Rect2(area.position+Vector2(half,0),Vector2(half,area.size.y)),Vector2(0,-1),2,rng)
	else:
		_flat(rooms,area,Vector2(0,-1),1,rng)


func _flat_floor(rooms: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	var u := _across()
	var v := _along()
	rooms.append({"rect":Rect2(u*0.5-stair-hall,-v*0.5,hall,v),"use":"stairs","flat":0})
	_landings(rooms)
	var wide := u-stair-hall
	var count := clampi(floori(v/3.4),1,4) if wide>=4.2 else clampi(floori(v/4.4),1,3)
	for i in count:
		_flat(rooms,Rect2(-u*0.5,-v*0.5+v*i/count,wide,v/count),Vector2(-1,0),i+1,rng)


## Türen: Flur zu jeder Wohnung, in der Wohnung von Zimmer zu Zimmer, Flur und Podeste offen.
func _connect(rooms: Array[Dictionary], index: int) -> Dictionary:
	var walls: Array[Dictionary] = []
	var served := {}
	for a in rooms.size():
		for b in range(a+1,rooms.size()):
			var edge := RoomLayout._shared(rooms[a].rect,rooms[b].rect)
			if edge.is_empty():
				continue
			var length: float = edge.from.distance_to(edge.to)
			edge.merge({"a":a,"b":b,"kind":"wall","id":walls.size(),"width":1.2})
			var both: bool = rooms[a].flat==0 and rooms[b].flat==0
			var same: bool = rooms[a].flat!=0 and rooms[a].flat==rooms[b].flat
			var enters: bool = rooms[a].flat==0 and rooms[b].flat!=0 and not rooms[b].has("inner") and not served.has(rooms[b].flat)
			var steps_in: bool = style==NARROW and rooms[a].flat!=rooms[b].flat
			if (both or steps_in) and length>0.75 or steps_in and length>0.6:
				edge.kind = "open"
				edge.width = length-0.06
			elif (same or enters) and length>=1.35:
				edge.kind = "door"
				edge.width = minf(1.2,length-0.24)
				if enters:
					served[rooms[b].flat] = true
			walls.append(edge)
	if index==0 and storeys>0 and not turned and style!=NARROW or index==0 and style==NARROW:
		# Wand zwischen Wohnung und Treppenlauf
		var x := _across()*0.5-stair
		walls.append({"from":Vector2(x,-_along()*0.5),"to":Vector2(x,stair_run()*0.5),"kind":"wall"})
	for spec in rooms:
		spec.rect = _rect_to_house(spec.rect)
	if turned:
		for edge in walls:
			var ends := [_to_house(edge.from),_to_house(edge.to)]
			edge.from = Vector2(minf(ends[0].x,ends[1].x),minf(ends[0].y,ends[1].y))
			edge.to = Vector2(maxf(ends[0].x,ends[1].x),maxf(ends[0].y,ends[1].y))
	return {"rooms":rooms,"walls":walls}


# ---------------------------------------------------------------- Wege für Polizei und Bewohner

func tower_flight(_index: int) -> Dictionary:
	var lane := _across()*0.5-(STAIR_WIDTH if style==FAMILY else stair)*0.5
	var reach := stair_run()*0.5
	var start := _to_house(Vector2(lane,reach))
	var finish := _to_house(Vector2(lane,-reach))
	return {"start":start,"end":finish,"direction":start.direction_to(finish)}


func stair_flight_at(at: Vector3) -> int:
	if storeys<=0:
		return -1
	var local := to_local(at)
	var flight := tower_flight(1)
	var way: Vector2 = flight.end-flight.start
	var ratio := (Vector2(local.x,local.z)-Vector2(flight.start)).dot(way)/way.length_squared()
	if ratio<0.03 or ratio>0.97 or Vector2(local.x,local.z).distance_to(Vector2(flight.start)+way*ratio)>stair*0.5:
		return -1
	for index in range(1,storeys+1):
		if absf(local.y-lerpf(floor_height(index-1),floor_height(index),ratio))<0.42:
			return index
	return -1


func _tower_landing(flight: Dictionary, top: bool, floor_index: int) -> Vector3:
	var edge: Vector2 = flight.end if top else flight.start
	edge += Vector2(flight.direction)*(0.55 if top else -0.55)
	return Vector3(edge.x,floor_height(floor_index),edge.y)


func _walk_generated(steps: Array[Dictionary], from: Vector3, to: Vector3, index: int) -> void:
	if style==FAMILY:
		super(steps,from,to,index)
		return
	var plan := generated_floor(index)
	var current := RoomLayout.room_at(plan,Vector2(from.x,from.z))
	var goal := RoomLayout.room_at(plan,Vector2(to.x,to.z))
	var height := floor_height(index)
	for passage in RoomLayout.route(plan,current,goal):
		var edge: Dictionary = passage.edge
		var at: Vector2 = edge.from.lerp(edge.to,0.5)
		var along_x := is_equal_approx(edge.from.y,edge.to.y)
		for pair in [[passage.from,-1.0],[passage.to,1.0]]:
			var rect: Rect2 = plan.rooms[pair[0]].rect
			var inward := rect.get_center()-at
			var step := Vector2(0,signf(inward.y)*minf(0.8,rect.size.y*0.5)) if along_x else Vector2(signf(inward.x)*minf(0.8,rect.size.x*0.5),0)
			var waypoint := {"p":to_global(Vector3(at.x+step.x,height,at.y+step.y)),"door":null,"outdoor":false}
			if edge.kind=="door":
				waypoint.merge({"tower":self,"floor":index,"key":edge.id})
			steps.append(waypoint)
	_route_step(steps,to)


## Solange hier noch jemand oder etwas ist, bleibt das Haus stehen.
func stream_ground_room(visitors: PackedVector3Array) -> void:
	var here := is_instance_valid(ground_room)
	var reach := 16.0 if here else 9.0
	for visitor in visitors:
		if global_position.distance_squared_to(Vector3(visitor.x,global_position.y,visitor.z))<reach*reach+footprint.length_squared()*0.25:
			ensure_ground_room()
			return


func update_rooms(visitors: PackedVector3Array) -> bool:
	return super(visitors) if storeys>0 else false


func _room_shell(x: float, y: float):
	var room = preload("res://county_building.gd").new()
	room.position = Vector3(x,y,0)
	add_child(room)
	return room
