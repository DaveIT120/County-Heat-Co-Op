extends RefCounted

const WOOD := ["#8a5940","#ae8055","#73523e","#b18c64"]
const FABRIC := ["#51736e","#a2604e","#637695","#a58545","#77596c"]
const INK := "#343c40"
const LINEN := "#eee3cb"
const Tower := preload("res://county_tower_plan.gd")
const Fixture := preload("res://city_fixture.gd")
var room
var wood: String
var cloth: String
var seed_value: int
static var floor_finishes := {}
static var fabrics := {}
static var soft_mesh: SphereMesh
static var counter_glazing: StandardMaterial3D
var security_glazing: StandardMaterial3D


const VentPlan := preload("res://vent_plan.gd")
const Generated := preload("res://county_room_layout.gd")
static var generated_finishes := {}


var _door_clearances: Array[Rect2] = []
var _exterior_clearances: Array[Rect2] = []
var _furnishing := false


func _clearance_area(at: Vector2,width: float,along_x: bool) -> Rect2:
	var size := Vector2(width+.30,2.7) if along_x else Vector2(2.7,width+.30)
	return Rect2(at-size/2,size)


func _clear_floor_area(at: Vector2,size: Vector2) -> bool:
	var footprint := Rect2(at-size/2,size)
	return not _door_clearances.any(func(zone):return zone.intersects(footprint))


## Etage, zu der der Raum gerade eingerichtet wird.
func _level(property: Node3D) -> int:
	return property.floor_for(room.global_position+Vector3.UP*.15) if room.position.y>0.5 else 0


func _reserve_doorways(property: Node3D, layout: Dictionary, ground: bool) -> void:
	var entries: Array = [property.front_door,property.rear_door] if ground else [property.balcony_doors.get(property.floor_for(room.global_position+Vector3.UP*.15))]
	for entry in entries:
		if not is_instance_valid(entry):
			continue
		var point: Vector3 = room.to_local(entry.global_position)
		_exterior_clearances.append(_clearance_area(Vector2(point.x,point.z),5.2 if entry.has_meta("open_entry") else entry.doorway_width,true))
	if ground and property.garage_side!=0:
		_exterior_clearances.append(_clearance_area(Vector2(property.footprint.x/2.0*property.garage_side,property.footprint.y/2.0-3.1),1.23,false))
	_door_clearances.assign(_exterior_clearances)
	for spot in VentPlan.spots(property,_level(property)):
		if spot.low:
			_door_clearances.append(_clearance_area(spot.at,0.80,spot.normal.y!=0.0))
	for edge in layout.walls:
		var along_x: bool = is_equal_approx(edge.from.y,edge.to.y)
		if edge.kind!="wall":
			_door_clearances.append(_clearance_area(edge.from.lerp(edge.to,.5),edge.width,along_x))


func furnish_generated(building: Node3D, layout: Dictionary, height: float, seed_number: int, ground: bool) -> void:
	room = building
	seed_value = seed_number
	wood = WOOD[posmod(seed_number,WOOD.size())]
	cloth = FABRIC[posmod(seed_number,FABRIC.size())]
	var doors := {}
	room.set_meta("tower_doors",doors)
	if layout.is_empty():
		return
	var y := 0.083 if ground else 0.018
	var property := room.get_parent() as Node3D
	_reserve_doorways(property,layout,ground)
	VentPlan.dress(room,property,_level(property),y)
	var panes := VentPlan.panes(property,layout) if ground else []
	for edge in layout.walls:
		var mid: Vector2 = edge.from.lerp(edge.to,0.5)
		var openings: Array[Dictionary] = []
		if edge.kind!="wall":
			openings.append({"at":mid,"kind":edge.kind,"width":edge.width})
		var start: Vector2 = edge.from
		var axis: Vector2 = start.direction_to(edge.to)
		var along_x := absf(axis.x)>0.5
		for aperture in openings:
			var first: Vector2 = aperture.at-axis*float(aperture.width)/2
			var last: Vector2 = aperture.at+axis*float(aperture.width)/2
			_glazed_wall(start,first,height,along_x,panes)
			var clear_height := 2.30
			_generated_wall(first,last,height-clear_height,clear_height,along_x)
			var at := Vector3(aperture.at.x,y,aperture.at.y)
			var rotation := 0.0 if along_x else PI/2.0
			if aperture.kind=="door" and property.has_meta("row"):
				# Enge Häuser: Die Tür schwingt in die Wohnung, nicht in den schmalen Flur.
				var a: Dictionary = layout.rooms[edge.a]
				var b: Dictionary = layout.rooms[edge.b]
				var into: Dictionary = b if a.use=="stairs" or b.use!="stairs" and b.rect.get_area()>a.rect.get_area() else a
				var inside: Vector2 = into.rect.get_center()-aperture.at
				if (inside.y if along_x else inside.x)<0.0:
					rotation += PI
			if aperture.kind=="door":
				var portal: Node3D = room.add_door(room,at,rotation,aperture.width-0.025,clear_height-y-0.015,room.get_meta("layout_epoch",0))
				if edge.get("secure",false) and not property.player_owned_layout:
					portal.set_meta("restricted_room",true)
				doors[edge.id] = portal
			start = last
		_glazed_wall(start,edge.to,height,along_x,panes)
	_furnishing = true
	for i in layout.rooms.size():
		var spec: Dictionary = layout.rooms[i]
		var rect: Rect2 = spec.rect
		var finish := _generated_finish(spec.use)
		var surfaces: Array[Rect2] = [rect]
		for surface in surfaces:
			var tile := PlaneMesh.new()
			tile.size = (surface.size-Vector2.ONE*0.06).max(Vector2.ONE*0.005)
			var center := surface.get_center()
			preload("res://prop_mesh.gd").piece(room,tile,Vector3(center.x,y+0.003,center.y),finish).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if spec.use!="stairs" and not property.player_owned_layout:
			_furnish_generated_room(spec,layout.walls,i,y)
	_furnishing = false
	room.set_meta("door_keepouts",_door_clearances)


## Wandstück, in dem vielleicht eine Glasscheibe sitzt.
func _glazed_wall(from: Vector2, to: Vector2, height: float, along_x: bool, panes: Array) -> void:
	for pane in panes:
		if along_x and is_equal_approx(pane.from.y,from.y) and pane.from.x>=from.x-0.01 and pane.to.x<=to.x+0.01:
			const Props := preload("res://prop_mesh.gd")
			const LOW := 0.92
			const HIGH := 2.12
			_generated_wall(from,pane.from,height,0.0,true)
			_generated_wall(pane.from,pane.to,LOW,0.0,true)
			_generated_wall(pane.from,pane.to,height-HIGH,HIGH,true)
			_generated_wall(pane.to,to,height,0.0,true)
			var wide: float = pane.to.x-pane.from.x
			var glass := StaticBody3D.new()
			room.add_child(glass)
			glass.add_to_group("county_security_glass")
			glass.set_meta("counter_glass",true)
			glass.position = Vector3((pane.from.x+pane.to.x)*0.5,(LOW+HIGH)*0.5,from.y)
			Props.solid_box(glass,Vector3(wide,HIGH-LOW,0.06),Vector3.ZERO)
			if not counter_glazing:
				counter_glazing = Props.material("#a9cfd62e",0.1,0.08)
				counter_glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			Props.box(glass,Vector3(wide,HIGH-LOW,0.03),Vector3.ZERO,counter_glazing).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for edge in [[Vector3(0,-0.60,0),Vector3(wide,0.05,0.17)],[Vector3(0,0.60,0),Vector3(wide,0.05,0.17)],[Vector3(-wide*0.5+0.025,0,0),Vector3(0.05,1.2,0.17)],[Vector3(wide*0.5-0.025,0,0),Vector3(0.05,1.2,0.17)]]:
				Props.box(glass,edge[1],edge[0],Props.material("#3b464b"))
			return
	_generated_wall(from,to,height,0.0,along_x)


func _generated_wall(from: Vector2,to: Vector2,height: float,lower: float,along_x: bool) -> void:
	if from.distance_to(to)<0.025 or height<.02:
		return
	var fixed := from.y if along_x else from.x
	var ranges: Array[Vector2] = [Vector2(from.x,to.x) if along_x else Vector2(from.y,to.y)]
	if lower<1.90:
		for zone in _exterior_clearances:
			var start := zone.position.y if along_x else zone.position.x
			var end := zone.end.y if along_x else zone.end.x
			if fixed<start-.08 or fixed>end+.08:
				continue
			var clear_low := (zone.position.x if along_x else zone.position.y)-.08
			var clear_high := (zone.end.x if along_x else zone.end.y)+.08
			var remaining: Array[Vector2] = []
			for span in ranges:
				if span.x<clear_low:
					remaining.append(Vector2(span.x,minf(span.y,clear_low)))
				if span.y>clear_high:
					remaining.append(Vector2(maxf(span.x,clear_high),span.y))
				var open := Vector2(maxf(span.x,clear_low),minf(span.y,clear_high))
				if lower<0.3 and open.y-open.x>0.2:
					# Hier endet die Wand vor einer Außentür: Durch die Lücke fällt auch Licht (county_light_volumes.gd).
					var gaps: Array = room.get_meta("wall_gaps",[])
					var place := (open.x+open.y)*0.5
					gaps.append({"at":Vector3(place,lower,fixed) if along_x else Vector3(fixed,lower,place),"way":Vector3.BACK if along_x else Vector3.RIGHT,"width":open.y-open.x})
					room.set_meta("wall_gaps",gaps)
			ranges = remaining
	for span in ranges:
		if span.y-span.x<=.025:
			continue
		var mid := (span.x+span.y)*.5
		var at := Vector3(mid,lower,fixed) if along_x else Vector3(fixed,lower,mid)
		_tower_wall(at,span.y-span.x+.012,height,along_x,"#dbd8cb")


func _generated_finish(use: String) -> Material:
	if not generated_finishes.has(use):
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://county_room_finish.gdshader")
		finish.set_shader_parameter("tint",Color(Generated.FINISH[use][0]))
		finish.set_shader_parameter("pattern",Generated.FINISH[use][1])
		generated_finishes[use] = finish
	return generated_finishes[use]


func _furnish_generated_room(spec: Dictionary,walls: Array,index: int,y: float) -> void:
	var rect: Rect2 = spec.rect
	if room.get_parent().has_meta("row") and (room.get_parent().style!=0 or minf(rect.size.x,rect.size.y)<4.7 or spec.use in ["tools","stock"]):
		_furnish_small(spec,walls,y,index)
		return
	var center := rect.get_center()
	var back := Vector2(center.x,rect.position.y+(1.68 if spec.use in ["bedroom","guest","lounge"] else 0.88))
	var front := Vector2(center.x,rect.end.y-(1.68 if spec.use in ["bedroom","guest","lounge"] else 0.88))
	var candidates := [back,front]
	var portals: Array[Vector2] = []
	var vent_approaches: Array[Vector2] = []
	for edge in walls:
		if edge.kind in ["door","open"] and index in [edge.a,edge.b]:
			var opening: Vector2 = edge.from.lerp(edge.to,0.5)
			portals.append(opening)
	var site := room.get_parent() as Node3D
	for doorway in [site.front_door,site.rear_door] if is_zero_approx(room.position.y) else [site.balcony_doors.get(site.floor_for(room.global_position+Vector3.UP*.15))]:
		if is_instance_valid(doorway):
			var door: Vector3 = room.to_local(doorway.global_position)
			var point := Vector2(door.x,door.z)
			if rect.grow(.15).has_point(point):
				portals.append(point)
	for spot in VentPlan.spots(site,_level(site)):
		if spot.low and spot.room==index:
			vent_approaches.append(spot.at)
	var clearance := func(point: Vector2) -> float:
		var best := INF
		for portal in portals:
			best = minf(best,point.distance_squared_to(portal))
		for opening in vent_approaches:
			best = minf(best,point.distance_squared_to(opening)*0.45)
		return best
	var bulk := Vector2(2.42,2.76) if spec.use in ["bedroom","guest","lounge","reception"] else Vector2(3.0,1.3)
	var back_ok := _clear_floor_area(back,bulk)
	var front_ok := _clear_floor_area(front,bulk)
	var face := 1.0 if back_ok and (not front_ok or clearance.call(back)>=clearance.call(front)) else -1.0
	var point: Vector2 = candidates[0] if face>0.0 else candidates[1]
	var at := Vector3(point.x,y,point.y)
	var profile_kind: String = room.get_parent().get_meta("kind","")
	var furnished: bool = _clear_floor_area(point,bulk) and clearance.call(point)>1.70
	if spec.use in ["showroom","workshop"]:
		if spec.use=="workshop":
			for x in [-1.0,1.0]:
				var station := Vector3(x*(rect.size.x/2-1.6)+center.x,y,center.y)
				box(station+Vector3.UP*0.60,Vector3(1.58,1.1,0.77),"#7e4550",true)
				box(station+Vector3.UP*1.14,Vector3(1.65,0.10,0.83),"#b5afb0")
		return
	_place_storage(rect,spec.use,point,y)
	_place_body_box(rect,spec.use,point,y,index)
	if not furnished:
		return
	match spec.use:
		"bedroom","guest":
			at.z = clampf(at.z,rect.position.y+1.65,rect.end.y-1.6)
			if _clear_floor_area(Vector2(at.x,at.z),Vector2(3.1,2.95)):
				bedroom(at,rect.size.x,false)
				_anchor("bed",at+Vector3(0,0.06,1.73))
			else:
				_anchor("bed",Vector3(center.x,y+0.06,center.y))
		"kitchen","staff_kitchen":
			kitchen(at)
			_anchor("cook",at+Vector3(0,0.06,1.0))
		"washroom":
			box(at+Vector3(0,.39,0),Vector3(.66,.65,.82),LINEN,true)
			box(at+Vector3(0,.81,-.31),Vector3(.57,.37,.31),LINEN,true)
			box(at+Vector3(1.03,.47,0),Vector3(.76,.88,.62),LINEN,true)
			_anchor("bath",at+Vector3(0,0.06,1.0))
			var washer := Vector3(rect.end.x-.7,y,rect.end.y-.62)
			if _clear_floor_area(Vector2(washer.x,washer.z),Vector2(.74,.74)):
				box(washer+Vector3.UP*.46,Vector3(.72,.92,.72),"#c7cdcc",true)
				box(washer+Vector3(0,.52,-.37),Vector3(.42,.43,.045),"#637884")
				_activity("Bedient die Waschmaschine",washer-Vector3.BACK*.9)
		"study","open_office","sales","manager":
			at.z = rect.position.y+1.06 if face>0 else rect.end.y-1.66
			study(at)
			_anchor("study",at+Vector3(0,0.12,.98))
		"dining","meeting":
			if rect.size.y>=4.5:
				dining(at+Vector3(0,0,face*0.66))
		"lounge","reception":
			lounge(at)
			_activity("Sitzt auf dem Sofa",at+Vector3(0,0.07,-0.41),true,PI,0.86)
		"cafe_room":
			for side in [-1,1]:
				var table := Vector3(center.x+side*rect.size.x*.25,y,center.y)
				if _clear_floor_area(Vector2(table.x,table.z),Vector2(1.9,2.6)):
					dining(table)
					_activity("Trinkt Kaffee",table+Vector3(0,0.07,0.86),true,0.0,0.86)
		"server","archive","stock","parts","tools":
			var tint := "#40535b" if spec.use=="server" else "#7c8079"
			for dx in [-0.85,0.85]:
				box(at+Vector3(dx,1.04,0),Vector3(.74,1.96,.52),tint,true)
				for row in 5:
					box(at+Vector3(dx,.26+row*.36,.27),Vector3(.58,.04,.03),"#95a4a8")
			_activity("Liest am Regal" if spec.use=="archive" else "Kontrolliert das Regal",at+Vector3.BACK*.72)
	if spec.use in ["server","parts","manager"] and clearance.call(Vector2(at.x-1.33,at.z))>2.5:
		_fixture("safe",at+Vector3(-1.32,0,0),0.0)
	elif spec.use in ["study","sales","lounge","bedroom","guest"]:
		var x := rect.position.x+.55
		var spot := Vector2(x,center.y)
		if clearance.call(spot)>2.0:
			_side_table_loot(Vector3(x,y,center.y))
	if profile_kind in ["house","villa","terrace","office","apartment","hotel"] and spec.use in ["meeting","lounge","bedroom"]:
		# Exterior walls are always solid at this panel height.
		var size: Vector2 = room.get_parent().footprint
		if is_equal_approx(rect.position.y,-size.y/2.0):
			_fixture("painting",Vector3(center.x,2.77,rect.position.y+.16),0.0)


## Kleine Zimmer der Altstadt: Möbel stehen an der Wand, vor jeder Tür bleibt frei.
func _furnish_small(spec: Dictionary, walls: Array, y: float, index: int) -> void:
	var rect: Rect2 = spec.rect
	# Laufwege: von jeder Tür zu jeder anderen und in die Mitte bleibt es frei.
	var gates: Array[Vector2] = [rect.get_center()]
	for edge in walls:
		if edge.has("a") and edge.kind in ["door","open"] and index in [edge.a,edge.b]:
			gates.append((edge.from as Vector2).lerp(edge.to,0.5))
	var paths: Array[Vector2] = []
	for a in gates.size():
		for b in range(a+1,gates.size()):
			for i in range(0,13):
				paths.append(gates[a].lerp(gates[b],i/12.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value*31+index*977
	var taken: Array[Rect2] = []
	# Platz an einer Wand: [Mitte, Drehung] mit der Rückseite zur Wand, leer wenn es nicht passt.
	var spot := func(wide: float, deep: float, free: float) -> Array:
		var options := []
		for side in 4:
			var along: float = rect.size.x if side<2 else rect.size.y
			var shares := [0.06+wide*0.5,along-0.06-wide*0.5,along*0.5]
			for share in shares:
				if share<wide*0.5 or share>along-wide*0.5:
					continue
				var at := Vector2.ZERO
				match side:
					0: at = Vector2(rect.position.x+share,rect.position.y+deep*0.5+0.07)
					1: at = Vector2(rect.position.x+share,rect.end.y-deep*0.5-0.07)
					2: at = Vector2(rect.position.x+deep*0.5+0.07,rect.position.y+share)
					3: at = Vector2(rect.end.x-deep*0.5-0.07,rect.position.y+share)
				var turn: float = [0.0,PI,PI*0.5,-PI*0.5][side]
				var size := Vector2(wide,deep) if side<2 else Vector2(deep,wide)
				options.append([at,turn,size])
		for i in options.size():
			var pick: int = rng.randi_range(i,options.size()-1)
			var option: Array = options[pick]
			options[pick] = options[i]
			options[i] = option
			var area := Rect2(option[0]-option[2]*0.5,option[2])
			var ahead := Vector2(sin(option[1]),cos(option[1]))
			var wanted := area.merge(Rect2(area.position+ahead*free,area.size))
			if not rect.grow(0.02).encloses(area) or not _clear_floor_area(option[0],option[2]*0.92) or taken.any(func(other): return other.intersects(area) or other.grow(-0.05).intersects(wanted)) or paths.any(func(step): return area.grow(0.36).has_point(step)):
				continue
			taken.append(wanted)
			return option
		return []
	var put := func(option: Array, at: Vector3, size: Vector3, tint: String, solid := false) -> void:
		var swapped: bool = absf(sin(option[1]))>0.5
		var turned := at.rotated(Vector3.UP,option[1])
		room._box(Vector3(option[0].x,y,option[0].y)+turned,Vector3(size.z,size.y,size.x) if swapped else size,tint,solid)
	var bed := func() -> void:
		var option: Array = spot.call(1.02,2.02,0.35)
		if option.is_empty():
			return
		put.call(option,Vector3(0,0.24,0),Vector3(0.98,0.40,1.98),wood,true)
		put.call(option,Vector3(0,0.50,0),Vector3(0.94,0.16,1.94),LINEN)
		put.call(option,Vector3(0,0.60,0.30),Vector3(0.98,0.08,1.32),cloth)
		put.call(option,Vector3(0,0.63,-0.72),Vector3(0.62,0.12,0.36),"#f4efe2")
		put.call(option,Vector3(0,0.52,-0.99),Vector3(0.98,0.95,0.06),wood)
		var mark := Marker3D.new()
		room.add_child(mark)
		mark.position = Vector3(option[0].x,y,option[0].y)
		mark.rotation.y = option[1]
		mark.set_meta("rest_top",0.62)
		mark.add_to_group("house_bed")
		_anchor("bed",Vector3(option[0].x,y+0.06,option[0].y)+Vector3(0,0,1.35).rotated(Vector3.UP,option[1]))
	var store := func(kind: String) -> void:
		var option: Array = spot.call(1.06,0.80,0.75)
		if not option.is_empty():
			_furnishing = false
			_fixture(kind,Vector3(option[0].x,y,option[0].y),option[1])
			_furnishing = true
	var table := func() -> void:
		var option: Array = spot.call(0.52,0.52,0.45)
		if not option.is_empty():
			_furnishing = false
			_side_table_loot(Vector3(option[0].x,y,option[0].y))
			_furnishing = true
	var counter := func() -> void:
		var option: Array = spot.call(1.50,0.62,0.70)
		if option.is_empty():
			return
		put.call(option,Vector3(0,0.45,0),Vector3(1.46,0.86,0.58),wood,true)
		put.call(option,Vector3(0,0.91,0),Vector3(1.50,0.06,0.62),LINEN)
		put.call(option,Vector3(-0.38,0.95,0),Vector3(0.44,0.02,0.40),"#788f97")
		put.call(option,Vector3(0.38,0.95,0),Vector3(0.50,0.03,0.46),INK)
		put.call(option,Vector3(0,1.72,-0.14),Vector3(1.46,0.56,0.30),wood)
		_anchor("cook",Vector3(option[0].x,y+0.06,option[0].y)+Vector3(0,0,0.75).rotated(Vector3.UP,option[1]))
	var seats := func() -> void:
		var option: Array = spot.call(1.56,0.82,0.55)
		if option.is_empty():
			return
		put.call(option,Vector3(0,0.28,0),Vector3(1.52,0.40,0.78),cloth,true)
		put.call(option,Vector3(0,0.64,-0.30),Vector3(1.52,0.52,0.20),cloth)
		for side in [-1,1]:
			put.call(option,Vector3(side*0.70,0.50,0),Vector3(0.14,0.26,0.74),wood)
	match spec.use:
		"lounge":
			if room.get_parent().style!=0:
				bed.call()
			store.call(["closet","drawer","cabinet"][rng.randi_range(0,2)])
			counter.call()
			table.call()
			seats.call()
			if rng.randf()<0.22:
				store.call("safe")
		"dining":
			var board: Array = spot.call(1.70,0.90,0.60)
			if not board.is_empty():
				put.call(board,Vector3(0,0.74,0),Vector3(1.60,0.08,0.80),wood,true)
				for side in [-1,1]:
					put.call(board,Vector3(side*0.70,0.36,0),Vector3(0.10,0.70,0.60),INK)
					put.call(board,Vector3(side*0.42,0.46,0.62),Vector3(0.44,0.08,0.44),cloth)
					put.call(board,Vector3(side*0.42,0.22,0.62),Vector3(0.40,0.42,0.40),INK)
			store.call("cabinet")
			table.call()
		"bedroom":
			bed.call()
			store.call("closet")
			table.call()
			if rng.randf()<0.30:
				store.call("safe")
		"washroom":
			var bowl: Array = spot.call(0.62,0.74,0.45)
			if not bowl.is_empty():
				put.call(bowl,Vector3(0,0.24,0.10),Vector3(0.42,0.44,0.50),LINEN,true)
				put.call(bowl,Vector3(0,0.66,-0.24),Vector3(0.46,0.44,0.18),LINEN)
			var sink: Array = spot.call(0.72,0.50,0.45)
			if not sink.is_empty():
				put.call(sink,Vector3(0,0.44,0),Vector3(0.66,0.84,0.44),wood,true)
				put.call(sink,Vector3(0,0.89,0),Vector3(0.72,0.08,0.50),LINEN)
				put.call(sink,Vector3(0,1.50,-0.22),Vector3(0.60,0.70,0.03),"#b8cacf")
				_anchor("bath",Vector3(sink[0].x,y+0.06,sink[0].y)+Vector3(0,0,0.65).rotated(Vector3.UP,sink[1]))
			store.call("cabinet")
		"kitchen":
			counter.call()
			store.call("cabinet")
			table.call()
		"study":
			var desk: Array = spot.call(1.36,0.70,0.80)
			if not desk.is_empty():
				put.call(desk,Vector3(0,0.74,0),Vector3(1.32,0.07,0.66),wood,true)
				for side in [-1,1]:
					put.call(desk,Vector3(side*0.58,0.36,0),Vector3(0.07,0.70,0.58),INK)
				put.call(desk,Vector3(0,1.08,-0.14),Vector3(0.70,0.42,0.06),INK)
				_anchor("study",Vector3(desk[0].x,y+0.06,desk[0].y)+Vector3(0,0,0.85).rotated(Vector3.UP,desk[1]))
			store.call("drawer")
			if rng.randf()<0.35:
				store.call("safe")
			table.call()
		_:
			# Schuppen: Regal, Schrank, Kisten
			var shelf: Array = spot.call(1.30,0.46,0.70)
			if not shelf.is_empty():
				for row in 4:
					put.call(shelf,Vector3(0,0.16+row*0.52,0),Vector3(1.26,0.05,0.42),"#7c8079",row==0)
					put.call(shelf,Vector3(-0.30+row*0.17,0.33+row*0.52,0),Vector3(0.38,0.28,0.32),["#a9825a","#5f7f6a","#8c4a3a","#6a7480"][row])
				for side in [-1,1]:
					put.call(shelf,Vector3(side*0.62,0.92,0),Vector3(0.05,1.80,0.42),INK,true)
			store.call("cabinet")
			table.call()
	if spec.use in ["bedroom","lounge","kitchen","tools","stock"] and int(room.get_meta("body_boxes",0))<2 and rng.randf()<0.5:
		const Storage := preload("res://county_body_storage.gd")
		var kind: String = {"kitchen":"freezer","bedroom":"hamper","lounge":"trunk"}.get(spec.use,"locker")
		var size: Vector3 = Storage.KINDS[kind][2]
		var option: Array = spot.call(size.x+0.06,size.z+0.06,0.70)
		if not option.is_empty():
			var property := room.get_parent() as Node3D
			Storage.build(room,kind,"%s/%d/%d/%d" % [property.name,property.room_generation(),roundi(room.position.y*10.0),index],Vector3(option[0].x,y,option[0].y),option[1])
			room.set_meta("body_boxes",int(room.get_meta("body_boxes",0))+1)


func _place_storage(rect: Rect2,use: String,main: Vector2,y: float) -> void:
	var kind := "drawer" if use in ["study","sales","manager","office","meeting"] else "cabinet" if use in ["stock","parts","tools","archive","kitchen","staff_kitchen","cafe_room"] else "closet"
	for x in [rect.position.x+.70,rect.end.x-.70]:
		for z in [rect.position.y+.60,rect.end.y-.60]:
			var at := Vector2(x,z)
			if at.distance_squared_to(main)<2.05 or not _clear_floor_area(at,Vector2(1.2,1.9)):
				continue
			var direction := PI if z>rect.get_center().y else 0.0
			_fixture(kind,Vector3(x,y,z),direction)
			return


## Platz für eine Leiche: Truhe, Kühltruhe, Wäschekorb oder Spind in einer freien Ecke, höchstens zwei je Etage.
func _place_body_box(rect: Rect2,use: String,main: Vector2,y: float,index: int) -> void:
	const Storage := preload("res://county_body_storage.gd")
	var kind := "freezer" if use in ["kitchen","staff_kitchen","cafe_room","stock"] else "hamper" if use in ["washroom","bedroom","guest"] else "locker" if use in ["parts","tools","archive","server","manager","open_office"] else "trunk" if use in ["lounge","study","dining","reception"] else ""
	if kind=="" or int(room.get_meta("body_boxes",0))>=2:
		return
	var size: Vector3 = Storage.KINDS[kind][2]
	var taken: Array[Rect2] = [Rect2(main-Vector2(1.75,1.55),Vector2(3.5,3.1)),
		Rect2(rect.position.x+0.05,rect.get_center().y-0.55,1.05,1.1),Rect2(rect.end.x-1.2,rect.end.y-1.6,1.2,1.6)]
	for child in room.get_children():
		if child is Fixture and child.kind in ["closet","cabinet","drawer","safe"]:
			taken.append(Rect2(Vector2(child.position.x,child.position.z)-Vector2(0.6,1.15),Vector2(1.2,2.3)))
	for x in [rect.end.x-size.x*0.5-0.16,rect.position.x+size.x*0.5+0.16]:
		for z in [rect.position.y+size.z*0.5+0.16,rect.end.y-size.z*0.5-0.16]:
			var at := Vector2(x,z)
			var front: bool = z<rect.get_center().y
			var needed := Rect2(at-Vector2(size.x,size.z)*0.5,Vector2(size.x,size.z)).grow_side(SIDE_BOTTOM if front else SIDE_TOP,0.75)
			if taken.any(func(zone): return zone.intersects(needed)) or not _clear_floor_area(needed.get_center(),needed.size):
				continue
			var property := room.get_parent() as Node3D
			Storage.build(room,kind,"%s/%d/%d/%d" % [property.name,property.room_generation(),roundi(room.position.y*10.0),index],Vector3(x,y,z),0.0 if front else PI)
			room.set_meta("body_boxes",int(room.get_meta("body_boxes",0))+1)
			return


func _activity(label: String,at: Vector3,seated := false,heading := 0.0,hip_height := 0.60) -> void:
	if not _clear_floor_area(Vector2(at.x,at.z),Vector2(.70,.70)):
		return
	var stations: Array = room.get_meta("activity_stations",[])
	stations.append({"label":label,"at":at,"seated":seated,"heading":heading,"hip":hip_height})
	room.set_meta("activity_stations",stations)


func _anchor(name: String,at: Vector3) -> void:
	if not room.has_meta(name+"_waypoint"):
		room.set_meta(name+"_waypoint",at)
		room.set_meta(name+"_entry",at)
		var labels := {"study":"Arbeitet","bath":"Wäscht sich","cook":"Kocht","bed":"Richtet das Bett"}
		_activity(labels.get(name,"Macht Pause"),at,name=="study")


func furnish_tower_lobby(building: Node3D, size: Vector2, height: float, seed_number: int) -> void:
	room = building
	seed_value = seed_number
	wood = WOOD[seed_number%WOOD.size()]
	cloth = FABRIC[int(seed_number/3)%FABRIC.size()]
	box(Vector3(0,0.012,0),Vector3(size.x-0.15,0.022,size.y-0.15),"#a7a78e")
	for side in [-1,1]:
		lounge(Vector3(side*size.x*0.35,0,side*size.y*0.32))
		box(Vector3(side*size.x*0.30,height-0.14,0),Vector3(1.7,0.13,0.58),"#fff5ce")
	_fixture("painting",Vector3(-size.x*0.5+0.17,1.58,-size.y*0.34),PI/2)


func furnish_tower(building: Node3D, size: Vector2, plan: Dictionary, height: float, seed_number: int) -> Dictionary:
	room = building
	seed_value = seed_number
	wood = WOOD[seed_number%WOOD.size()]
	cloth = FABRIC[int(seed_number/3)%FABRIC.size()]
	var doors := {}
	var unit := size/float(Tower.GRID)
	for edge: Dictionary in plan.edges:
		var center := (Tower.point(edge.a,size)+Tower.point(edge.b,size))/2
		var along_x: bool = edge.a.y!=edge.b.y
		var length := unit.x if along_x else unit.y
		var floor_point := Vector3(center.x,0,center.y)
		var along := Vector3.RIGHT if along_x else Vector3.BACK
		var wall := "#cdd4ce" if edge.kind!="rail" else "#6c8284"
		if edge.kind in ["wall","rail"]:
			var wall_height := height if edge.kind=="wall" else 0.96
			_tower_wall(floor_point,length,wall_height,along_x,wall)
			continue
		if edge.kind=="security_glass":
			_security_window(floor_point,length,height,along_x,wall)
			continue
		var open_width := 1.46
		var clear_height := 2.26
		for side in [-1,1]:
			_tower_wall(floor_point+along*float(side)*(length+open_width)/4,(length-open_width)/2,height,along_x,wall)
		_tower_wall(floor_point+Vector3.UP*clear_height,open_width,height-clear_height,along_x,wall)
		if edge.kind=="door":
			doors[edge.key] = room.add_door(room,floor_point,0.0 if along_x else PI/2,open_width-0.025,clear_height-0.02,room.get_meta("layout_epoch",0))
	var supports: Array[Vector3] = []
	for tile: Vector2i in plan.rooms:
		var center := Tower.point(tile,size)
		var spec: Dictionary = plan.rooms[tile]
		box(Vector3(center.x,0.021,center.y),Vector3(unit.x-0.1,0.035,unit.y-0.1),WOOD[spec.id%WOOD.size()])
		var at := Vector3(center.x-unit.x*0.28,0,center.y-unit.y*0.26)
		match spec.use:
			"study":
				box(at+Vector3.UP*0.66,Vector3(0.96,0.13,0.61),wood,true)
				box(at+Vector3.UP*0.95,Vector3(0.48,0.27,0.066),INK)
				box(at+Vector3(0,0.49,0.57),Vector3(0.42,0.08,0.38),cloth)
				supports.append(at+Vector3(0.26,0.78,0.10))
			"kitchen":
				box(at+Vector3.UP*0.50,Vector3(0.91,0.98,0.58),wood,true)
				box(at+Vector3.UP*1.03,Vector3(0.94,0.08,0.60),LINEN)
				supports.append(at+Vector3(0.15,1.12,0.08))
			_:
				box(at+Vector3.UP*0.41,Vector3(0.94,0.61,0.62),cloth,true)
	var walls: Array = plan.edges.filter(func(edge): return edge.kind=="wall" and (plan.rooms.has(edge.a) or plan.rooms.has(edge.b)))
	if not walls.is_empty():
		var mount: Dictionary = walls[posmod(seed_number,walls.size())]
		var tile: Vector2i = mount.a if plan.rooms.has(mount.a) else mount.b
		var neighbor: Vector2i = mount.b if tile==mount.a else mount.a
		var normal := Vector2(tile-neighbor).normalized()
		var midpoint := (Tower.point(tile,size)+Tower.point(neighbor,size))*0.5+normal*0.112
		_fixture("painting",Vector3(midpoint.x,1.61,midpoint.y),atan2(normal.x,normal.y))
	if not supports.is_empty():
		_fixture("loose",supports[posmod(seed_number,supports.size())],0.0)
	return doors


func _tower_wall(at: Vector3, width: float, height: float, along_x: bool, color: String) -> void:
	box(at+Vector3.UP*height/2,Vector3(width,height,0.13) if along_x else Vector3(0.13,height,width),color,true)


func _security_window(at: Vector3, length: float, height: float, along_x: bool, color: String) -> void:
	const Props := preload("res://prop_mesh.gd")
	const WIDTH := 0.94
	const BOTTOM := 1.18
	const GLASS_HEIGHT := 0.72
	var axis := Vector3.RIGHT if along_x else Vector3.BACK
	for side in [-1,1]:
		_tower_wall(at+axis*side*(length+WIDTH)/4.0,(length-WIDTH)/2.0,height,along_x,color)
	_tower_wall(at,WIDTH,BOTTOM,along_x,color)
	_tower_wall(at+Vector3.UP*(BOTTOM+GLASS_HEIGHT),WIDTH,height-BOTTOM-GLASS_HEIGHT,along_x,color)
	if not security_glazing:
		security_glazing = Props.material("#6aadb185",0.15,0.18)
		security_glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pane := StaticBody3D.new()
	room.add_child(pane)
	pane.add_to_group("county_security_glass")
	pane.position = at+Vector3.UP*(BOTTOM+GLASS_HEIGHT/2)
	var size := Vector3(WIDTH,GLASS_HEIGHT,0.095) if along_x else Vector3(0.095,GLASS_HEIGHT,WIDTH)
	Props.solid_box(pane,size,Vector3.ZERO)
	var visual := Props.box(pane,size,Vector3.ZERO,security_glazing)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func furnish_house_ground(building: Node3D, size: Vector2, height: float, seed_number: int) -> void:
	room = building
	seed_value = seed_number
	wood = WOOD[posmod(seed_number,WOOD.size())]
	cloth = FABRIC[posmod(seed_number/3,FABRIC.size())]
	var x := -size.x/2+1.68
	var bed := Vector3(x,0,-size.y/2+1.42)
	var bath := Vector3(x,0,0.0)
	var cook := Vector3(x,0,size.y/2-1.10)
	bedroom(bed,3.8,false)
	_washroom(bath,height)
	var side := bed.x+1.79
	var rear := -size.y/2
	var front := bed.z+1.32
	var door_z := bed.z+0.47
	var width := 1.16
	var door_height := 2.20
	box(Vector3((side-size.x/2)/2.0,height/2,front),Vector3(side+size.x/2,height,0.12),"#d8ccba",true)
	for segment in [Vector2(rear,door_z-width/2),Vector2(door_z+width/2,front)]:
		box(Vector3(side,height/2,(segment.x+segment.y)/2),Vector3(0.12,height,segment.y-segment.x),"#d8ccba",true)
	box(Vector3(side,(height+door_height)/2,door_z),Vector3(0.12,height-door_height,width),"#d8ccba",true)
	room.add_door(room,Vector3(side,0.04,door_z),PI/2,width-0.02,door_height-0.035,room.get_meta("layout_epoch",0))
	kitchen(cook)
	room.set_meta("bed_waypoint",bed+Vector3(0,0.74,0))
	room.set_meta("bed_entry",Vector3(side,0.07,door_z))
	room.set_meta("bath_waypoint",bath+Vector3(-0.52,0.04,-0.16))
	room.set_meta("bath_entry",bath+Vector3(-0.52,0.04,1.52))
	room.set_meta("cook_waypoint",cook+Vector3(0,0.04,0.88))
	room.set_meta("cook_entry",cook+Vector3(1.62,0.04,0.82))
	box(Vector3(x,height-0.16,0),Vector3(1.4,0.12,0.52),"#fff0cc")
	_fixture("painting",Vector3((side-size.x/2)/2.0,1.61,front-0.108),PI)
	_side_table_loot(Vector3(0.65,0,size.y*0.22))
	_fixture("vase",Vector3(-1.45,0.06,size.y/2-0.50),0)


func furnish_upper(building, kind: String, left: float, partition: float, stair_edge: float,
		rooms: Array, height: float, seed_number: int) -> Array[Node3D]:
	room = building
	seed_value = seed_number
	wood = WOOD[seed_number % WOOD.size()]
	cloth = FABRIC[int(seed_number / 3) % FABRIC.size()]
	var doors: Array[Node3D] = []
	var wall := "#dbd8cb"
	var hall := (partition+stair_edge)/2
	var first: float = rooms.front().span.x
	var last: float = rooms.back().span.y
	box(Vector3(hall,0.015,(first+last)/2),Vector3(stair_edge-partition,0.025,last-first-0.18),"#79898a")
	for index in rooms.size():
		var spec: Dictionary = rooms[index]
		var span: Vector2 = spec.span
		var center := (span.x+span.y)/2
		var opening := 1.64
		var portal: float = spec.door
		box(Vector3((left+partition)/2,0.013,center),Vector3(partition-left-0.1,0.021,span.y-span.x-0.10),wood)
		for segment in [Vector2(span.x,portal-opening/2),Vector2(portal+opening/2,span.y)]:
			box(Vector3(partition,height/2,(segment.x+segment.y)/2),
				Vector3(0.13,height,segment.y-segment.x),wall,true)
		box(Vector3(partition,(height+2.25)/2,portal),Vector3(0.13,height-2.25,opening),wall,true)
		doors.append(room.add_door(room,Vector3(partition,0.03,portal),-PI/2,opening-0.025,2.24,room.get_meta("layout_epoch",0)))
		if index>0:
			box(Vector3((left+partition)/2,height/2,span.x),Vector3(partition-left,height,0.13),wall,true)
		box(Vector3(hall,height-0.15,center),Vector3(0.46,0.09,1.3),"#fff0c1")
		if kind=="stash":
			if not room.get_parent().player_owned_layout:
				preload("res://stash_interior.gd").furnish_upper_room(room,Rect2(left,span.x,partition-left,span.y-span.x),index)
			continue
		var furniture := Vector3(left+1.65,0,center-0.45)
		match spec.use:
			"meeting": dining(furniture)
			"kitchen": kitchen(furniture)
			"bedroom": bedroom(furniture,partition-left)
			"lounge": lounge(furniture)
			_: study(furniture)
		var loot_at := Vector3(partition-1.45,0.08,span.y-0.47)
		if spec.loot=="painting":
			_fixture("painting",Vector3(left+0.17,1.55,center),PI/2)
		else:
			_fixture(spec.loot,loot_at,PI)
	return doors


func furnish(building, kind: String, w: float, d: float, h: float, seed_number: int) -> void:
	room = building
	seed_value = seed_number
	wood = WOOD[seed_number % WOOD.size()]
	cloth = FABRIC[(seed_number / 3) % FABRIC.size()]
	var mirror := -1 if seed_number % 2 else 1
	var x := w * 0.26 * mirror
	var z := d * (0.18 if seed_number % 4 < 2 else 0.26)
	if not floor_finishes.has(wood):
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://interior_floor.gdshader")
		finish.set_shader_parameter("timber",Color(wood))
		floor_finishes[wood] = finish
	var flooring := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(w-0.32,d-0.32)
	flooring.mesh = floor_mesh
	flooring.material_override = floor_finishes[wood]
	flooring.position.y = 0.092
	room.add_child(flooring)
	# Flush ceiling fixture and a framed print on the inside of the rear wall.
	box(Vector3(0,h-0.12,0), Vector3(1.35,0.18,0.8), INK)
	box(Vector3(0,h-0.22,0), Vector3(1.17,0.04,0.65), "#ffebad")
	# Hang artwork on the solid left wall, clear of the street-facing glass.
	_fixture("painting",Vector3(-w/2+0.17,1.73,-d*0.34),PI/2)
	var fixture_type: String = ["closet","vase","safe"][seed_number%3]
	if kind == "bank":
		fixture_type = "safe"
	_fixture(fixture_type,Vector3(w/2-0.68,0.10,d*0.34),-PI/2)
	if kind in ["house","villa","terrace","apartment","hotel"]:
		for side in [-1,1]:
			box(Vector3(side*(w/2-0.16),0.17,0),Vector3(0.08,0.16,d-0.28),LINEN)
		box(Vector3(0,0.17,-d/2+0.16),Vector3(w-0.3,0.16,0.08),LINEN)
		var bed := Vector3(x,0,-d/2+1.65)
		var bath := Vector3(-mirror*minf(2.35,w*0.25),0,-d/2+1.55)
		bedroom(bed, w)
		_bedroom_entry(bed, mirror)
		_washroom(bath,h)
		var kitchen_x := -mirror*(w/2-0.60)
		_kitchen_side(Vector3(kitchen_x,0,-0.36), mirror)
		room.set_meta("bed_waypoint", bed+Vector3(0,0.76,0))
		room.set_meta("bath_waypoint", bath+Vector3(-0.58,0.02,-0.16))
		room.set_meta("bed_entry", bed+Vector3(0,0.02,1.74))
		room.set_meta("bath_entry", bath+Vector3(-0.53,0.02,1.47))
		if kind != "hotel":
			_fixture("closet",Vector3(mirror*(w/2-0.60),0.10,-d*0.23),-mirror*PI/2)
			var extra := preload("res://property_profile.gd").extra_fixture(room.profile.difficulty)
			_fixture(extra,Vector3(mirror*(w/2-0.68),0.10,d*0.12),-mirror*PI/2)
		lounge(Vector3(-x,0,z))
		var pot := Vector3(-mirror*(w/2-0.70),0,d/2-0.7)
		box(pot+Vector3.UP*0.36,Vector3(0.52,0.52,0.52),wood,true)
		box(pot+Vector3.UP*0.86,Vector3(0.12,0.65,0.12),wood)
		box(pot+Vector3.UP*1.25,Vector3(0.64,0.72,0.54),"#537955")
		box(pot+Vector3(0.18,1.56,0),Vector3(0.41,0.45,0.39),"#74965b")
		match seed_number % 3:
			0: study(Vector3(x,0,z))
			1: dining(Vector3(x,0,z))
			2: bookcase(Vector3(x,0,z))
		if kind == "villa":
			box(Vector3(w/2-0.48,1.05,0),Vector3(0.6,2.0,2.8),"#48505a",true)
			box(Vector3(w/2-0.81,0.65,0),Vector3(0.08,0.65,1.5),"#bd6947")
	else:
		match kind:
			"office", "police", "bank":
				study(Vector3(w*0.28,0,0))
				lounge(Vector3(-w*0.27,0,d*0.27))
				bookcase(Vector3(w*0.26,0,-d*0.34))
				if kind == "office":
					for aisle in [-1,1]:
						study(Vector3(aisle*w*0.22,0,-d*0.20))
					dining(Vector3(-w*0.31,0,-d*0.37))
					box(Vector3(-w*0.18,1.12,-d*0.37),Vector3(0.10,2.1,3.8),"#adbcb9",true)
			"cafe":
				dining(Vector3(-w*0.27,0,d*0.17))
				dining(Vector3(w*0.27,0,d*0.17))
				kitchen(Vector3(w*0.26,0,-d*0.34))
				box(Vector3(-w*0.22,1.52,-d*0.23),Vector3(1.1,0.70,0.56),"#818b88")
				box(Vector3(-w*0.22,1.49,-d*0.23+0.29),Vector3(0.83,0.39,0.06),INK)
			"garage":
				var bench := Vector3(w*0.32,0,-d*0.33)
				box(bench+Vector3.UP*0.64,Vector3(2.5,1.08,0.85),"#9c493b",true)
				for drawer in 4:
					box(bench+Vector3(0,0.35+0.22*drawer,0.44),Vector3(2.0,0.045,0.05),LINEN)
				box(bench+Vector3(0,1.68,-0.41),Vector3(2.5,1.2,0.12),wood)
				for tool in 5:
					box(bench+Vector3(tool*0.32-0.7,1.78,-0.30),Vector3(0.10,0.4+0.04*tool,0.08),INK)
			"market":
				_grocery(w,d)
			"fuel":
				bookcase(Vector3(-w*0.29,0,d*0.23))
				box(Vector3(w*0.32,0.63,-d*0.33),Vector3(1.9,1.05,0.82),cloth,true)
				box(Vector3(w*0.32,1.64,-d*0.33),Vector3(1.9,1.04,0.82),LINEN,true)
				box(Vector3(w*0.32,1.66,-d*0.33+0.43),Vector3(1.55,0.81,0.06),"#72949c")
			"jeweler":
				for side in [-1,1]:
					for i in 3:
						box(Vector3(side*3.6+(i-1)*0.63,1.34,0),Vector3(0.35,0.09,0.29),INK)
						box(Vector3(side*3.6+(i-1)*0.63,1.44,0),Vector3(0.15,0.13,0.15),"#edcb79")


func _grocery(w: float,d: float) -> void:
	var packages := ["#b84d39","#f1b859","#58865c","#7c9aa4","#dbcfaa"]
	for aisle in [-1,1]:
		var x := float(aisle)*w*0.24
		var length := d*0.46
		box(Vector3(x,0.88,0),Vector3(0.14,1.70,length),INK,true)
		for tier in 3:
			var y := 0.30+tier*0.51
			box(Vector3(x,y,0),Vector3(1.05,0.09,length),LINEN,true)
			for side in [-1,1]:
				for n in 9:
					var z := (n-4)*length/10
					box(Vector3(x+side*0.29,y+0.20,z),Vector3(0.33,0.31,length/14),packages[posmod(n/2+tier+aisle,5)])
	var checkout := Vector3(w*0.30,0,d*0.34)
	var site := room.get_parent() as Node3D
	site.set_meta("cashier_station",room.position+checkout+Vector3(0,0.10,0.90))
	box(checkout+Vector3.UP*0.56,Vector3(2.4,1.12,0.82),wood,true)
	box(checkout+Vector3.UP*1.14,Vector3(2.5,0.10,0.90),INK)
	box(checkout+Vector3(0.7,1.41,0),Vector3(0.50,0.44,0.15),"#536e71")


func box(p: Vector3, dims: Vector3, color: String, solid := false) -> void:
	if _furnishing and p.y-dims.y/2<2.10 and not _clear_floor_area(Vector2(p.x,p.z),Vector2(dims.x,dims.z)):
		return
	room._box(p,dims,color,solid)


func cushion(p: Vector3, dims: Vector3, tint: String) -> void:
	if soft_mesh == null:
		soft_mesh = SphereMesh.new()
		soft_mesh.radial_segments = 12
		soft_mesh.rings = 6
	if not fabrics.has(tint):
		var fabric := StandardMaterial3D.new()
		fabric.albedo_color = Color(tint)
		fabric.roughness = 0.94
		fabrics[tint] = fabric
	var piece := MeshInstance3D.new()
	piece.mesh = soft_mesh
	piece.material_override = fabrics[tint]
	piece.position = p
	piece.scale = dims
	piece.visibility_range_end = 32
	room.add_child(piece)


func _washroom(p: Vector3, height: float) -> void:
	# Front opening has a full metre of clearance between the jamb and vanity.
	box(p+Vector3.UP*0.112,Vector3(2.35,0.025,2.65),"#a7b3ae")
	box(p+Vector3(0,height/2,-1.30),Vector3(2.35,height,0.11),"#d8d8ca",true)
	for side in [-1,1]:
		box(p+Vector3(side*1.16,height/2,0),Vector3(0.11,height,2.7),"#d8d8ca",true)
	box(p+Vector3(0.58,height/2,1.30),Vector3(1.18,height,0.11),"#d8d8ca",true)
	box(p+Vector3(-0.56,(height+2.22)/2,1.30),Vector3(1.09,height-2.22,0.11),"#d8d8ca",true)
	room.add_door(room,p+Vector3(-0.53,0.10,1.30),0.0,1.08,2.12,room.get_meta("layout_epoch",0))
	box(p+Vector3(-0.59,0.45,-0.73),Vector3(0.60,0.65,0.81),LINEN,true)
	box(p+Vector3(-0.59,0.82,-1.03),Vector3(0.62,0.45,0.26),LINEN)
	box(p+Vector3(0.62,0.56,-0.74),Vector3(0.8,0.88,0.62),wood,true)
	box(p+Vector3(0.62,1.04,-0.74),Vector3(0.87,0.12,0.67),LINEN)
	box(p+Vector3(0.62,1.11,-0.74),Vector3(0.50,0.025,0.36),"#909d99")
	box(p+Vector3(0.62,1.65,-1.18),Vector3(0.74,0.8,0.05),"#b8cacf")


func bedroom(p: Vector3, width: float, partial_partition := true) -> void:
	var spot := Marker3D.new()
	room.add_child(spot)
	spot.position = p
	spot.set_meta("rest_top",0.80)
	spot.add_to_group("house_bed")
	box(p+Vector3.UP*0.33,Vector3(1.72,0.47,2.45),wood,true)
	box(p+Vector3.UP*0.65,Vector3(1.69,0.23,2.38),LINEN)
	box(p+Vector3(0,0.79,0.34),Vector3(1.71,0.09,1.55),cloth)
	for s in [-1,1]:
		cushion(p+Vector3(s*0.41,0.84,-0.79),Vector3(0.73,0.20,0.53),LINEN)
	# Padded headboard against the rear wall, with a bedside light and a side partition.
	var nightstand := p+Vector3(1.25,0,0)
	box(nightstand+Vector3(0,0.41,-0.75),Vector3(0.56,0.64,0.48),wood,true)
	box(nightstand+Vector3(0,0.89,-0.75),Vector3(0.07,0.36,0.07),INK)
	box(nightstand+Vector3(0,1.13,-0.75),Vector3(0.34,0.29,0.31),LINEN)
	var side := signf(p.x)
	if partial_partition:
		box(p+Vector3(-side*1.36,1.21,-0.42),Vector3(0.12,2.25,2.5),"#d8ccba",true)
	box(p+Vector3(0,0.81,-1.28),Vector3(minf(width*0.34,2.0),1.38,0.15),"#c9b99b",true)


func _bedroom_entry(p: Vector3, mirror: int) -> void:
	box(p+Vector3(-mirror*1.36,1.23,1.02),Vector3(0.12,2.25,1.08),"#d8ccba",true)
	box(p+Vector3(mirror*0.87,1.23,1.50),Vector3(0.86,2.25,0.11),"#d8ccba",true)
	room.add_door(room, p+Vector3(-mirror*0.14,0.10,1.50), 0.0, 1.13, 2.12, room.get_meta("layout_epoch",0))


func _kitchen_side(p: Vector3, mirror: int) -> void:
	room.set_meta("cook_waypoint",p+Vector3(mirror*0.94,0.10,0))
	room.set_meta("cook_entry",p+Vector3(mirror*1.32,0.10,0.65))
	box(p+Vector3.UP*0.57,Vector3(0.79,0.96,2.2),wood,true)
	box(p+Vector3.UP*1.10,Vector3(0.89,0.10,2.2),LINEN)
	box(p+Vector3(0,1.16,-0.51),Vector3(0.53,0.028,0.66),INK)
	box(p+Vector3(0,1.16,0.45),Vector3(0.53,0.028,0.59),"#788f97")
	box(p+Vector3(-mirror*0.31,1.25,0.58),Vector3(0.08,0.31,0.08),INK)


func kitchen(p: Vector3) -> void:
	box(p+Vector3(0,1.22,-0.52),Vector3(2.94,2.25,0.12),"#d9d2b9",true)
	box(p+Vector3.UP*0.58,Vector3(2.8,0.94,0.85),wood,true)
	box(p+Vector3.UP*1.08,Vector3(2.92,0.10,0.95),LINEN)
	box(p+Vector3(-0.74,1.14,0),Vector3(0.72,0.025,0.53),"#788f97")
	box(p+Vector3(-0.74,1.29,-0.28),Vector3(0.08,0.34,0.08),INK)
	box(p+Vector3(0.76,1.14,0),Vector3(0.78,0.035,0.66),INK)
	for i in 3:
		box(p+Vector3(i*0.84-0.85,0.84,0.44),Vector3(0.32,0.06,0.05),INK)
	box(p+Vector3(0.12,1.8,-0.30),Vector3(2.65,0.74,0.4),wood)


func lounge(p: Vector3) -> void:
	box(p+Vector3.UP*0.105,Vector3(2.95,0.018,2.95),cloth)
	for s in [-1,1]:
		box(p+Vector3(s*1.32,0.117,0),Vector3(0.06,0.006,2.70),LINEN)
		box(p+Vector3(0,0.117,s*1.32),Vector3(2.70,0.006,0.06),LINEN)
	box(p+Vector3(0,0.43,-0.5),Vector3(2.36,0.64,0.90),cloth,true)
	box(p+Vector3(0,0.92,-0.92),Vector3(2.36,0.58,0.25),cloth)
	for s in [-1,1]:
		box(p+Vector3(s*1.06,0.78,-0.48),Vector3(0.22,0.39,0.86),cloth)
		cushion(p+Vector3(s*0.52,0.88,-0.69),Vector3(0.58,0.37,0.28),LINEN)
		box(p+Vector3(s*0.47,0.27,0.78),Vector3(0.09,0.35,0.40),INK,true)
	box(p+Vector3(0,0.49,0.78),Vector3(1.22,0.10,0.58),wood,true)
	box(p+Vector3(0.24,0.56,0.8),Vector3(0.28,0.05,0.21),LINEN)


func study(p: Vector3) -> void:
	room.set_meta("study_waypoint",p+Vector3(0,0.10,0.98))
	box(p+Vector3.UP*0.86,Vector3(1.7,0.10,0.75),wood,true)
	for leg in [-1,1]:
		box(p+Vector3(leg*0.70,0.45,0),Vector3(0.09,0.74,0.60),INK,true)
	box(p+Vector3(0,1.13,-0.16),Vector3(0.14,0.46,0.12),INK)
	box(p+Vector3(0,1.40,-0.16),Vector3(0.98,0.55,0.09),INK)
	box(p+Vector3(0,1.4,-0.10),Vector3(0.86,0.43,0.025),"#72949c")
	box(p+Vector3(0,0.32,0.98),Vector3(0.13,0.41,0.13),INK)
	box(p+Vector3(0,0.52,0.98),Vector3(0.60,0.12,0.56),cloth)
	box(p+Vector3(0,0.83,1.22),Vector3(0.56,0.53,0.09),cloth)


func dining(p: Vector3) -> void:
	box(p+Vector3.UP*0.52,Vector3(0.41,0.85,0.41),INK,true)
	box(p+Vector3.UP*0.99,Vector3(1.6,0.12,0.95),wood,true)
	for s in [-1,1]:
		box(p+Vector3(0,0.46,s*0.86),Vector3(0.69,0.65,0.59),cloth,true)
		box(p+Vector3(0,0.96,s*1.11),Vector3(0.69,0.47,0.12),wood)
		box(p+Vector3(s*0.4,1.07,0),Vector3(0.32,0.03,0.29),LINEN)


func bookcase(p: Vector3) -> void:
	box(p+Vector3.UP*1.09,Vector3(2.0,1.95,0.45),wood,true)
	for row in 3:
		for i in 7:
			var height := 0.23+0.07*((i+row+seed_value)%4)
			box(p+Vector3(-0.78+i*0.25,0.24+row*0.58+height/2,0.24),Vector3(0.19,height,0.10),FABRIC[(seed_value+i+row)%FABRIC.size()])

func _fixture(kind: String, at: Vector3, yaw: float) -> void:
	if _furnishing and at.y<2.1 and not _clear_floor_area(Vector2(at.x,at.z),Vector2(1.05,.82)):
		return
	var prop := preload("res://city_fixture.gd").new()
	prop.position = at
	prop.rotation.y = yaw
	room.add_child(prop)
	var roll := hash([seed_value,at,kind]) if kind in ["closet","safe","cabinet","drawer"] else seed_value
	prop.build(kind,roll,room.get_parent().get_meta("kind","house"))


func _side_table_loot(at: Vector3) -> void:
	if _furnishing and not _clear_floor_area(Vector2(at.x,at.z),Vector2(1.05,.82)):
		return
	box(at+Vector3.UP*0.60,Vector3(0.43,0.13,0.43),wood,true)
	box(at+Vector3.UP*0.28,Vector3(0.14,0.52,0.14),wood,true)
	_fixture("loose",at+Vector3.UP*0.72,0.0)
