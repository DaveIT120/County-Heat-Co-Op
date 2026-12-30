extends Node3D
## Fahrwege abseits der Straße: über Wiesen, durch Gärten und um Häuser herum, für Streifen und andere
## Verfolger (county_population.gd). Raster von 3 m rund um Wagen und Ziel. Grundrisse der Häuser sind von
## Anfang an gesperrt; Bäume, Zäune und steile Hänge findet eine Probe auf dem Weg, und das Ergebnis
## bleibt gemerkt. Gerechnet wird nur, wenn ein Wagen einen neuen Weg braucht, höchstens einer je Bild.

const CELL := 3.0
const REACH := 170.0
const CHUNK := 16
const TRIES := 7
const STEEP := 0.62

var world: Node3D
var _solid := {}
var _known := {}
var _box := BoxShape3D.new()
var _frame := -1


func setup(host: Node3D, city: Node3D) -> void:
	world = host
	_box.size = Vector3(2.3,0.55,2.3)
	for site in city.get_children():
		if site.get("footprint") is Vector2 and site.get_meta("kind","")!="park":
			_add_building(site)
	if city.infill:
		for house in city.infill.houses:
			_add_box(Transform3D(Basis(Vector3.UP,float(house[4])),Vector3(float(house[0]),0,float(house[1]))),Vector2(float(house[2]),float(house[3])))


func _add_building(site: Node3D) -> void:
	_add_box(site.global_transform,site.footprint)


func _add_box(pose: Transform3D, footprint: Vector2) -> void:
	var half: Vector2 = footprint*0.5+Vector2.ONE*1.5
	var radius := half.length()
	var at := Vector2(pose.origin.x,pose.origin.z)
	var inverse := pose.affine_inverse()
	var low := Vector2i(((at-Vector2.ONE*radius)/CELL).floor())
	var high := Vector2i(((at+Vector2.ONE*radius)/CELL).ceil())
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			var local: Vector3 = inverse*Vector3(x*CELL,pose.origin.y,y*CELL)
			if absf(local.x)<=half.x and absf(local.z)<=half.y:
				_block(Vector2i(x,y))


func _block(cell: Vector2i) -> void:
	var chunk := Vector2i(floori(float(cell.x)/CHUNK),floori(float(cell.y)/CHUNK))
	if not _solid.has(chunk):
		_solid[chunk] = {}
	_solid[chunk][cell] = true


static func cell_of(at: Vector2) -> Vector2i:
	return Vector2i((at/CELL).round())


## Hier ging es nicht weiter.
func bumped(at: Vector2) -> void:
	_block(cell_of(at))


## Höchstens ein Weg je Bild, die anderen fragen gleich wieder.
func busy() -> bool:
	return _frame==Engine.get_physics_frames()


## Weg als Punkte, leer, wenn es keinen gibt. keep: so weit vor dem Ziel anhalten.
func plan(from: Vector2, to: Vector2, keep := 0.0) -> PackedVector2Array:
	if from.distance_to(to)>REACH+30.0:
		return PackedVector2Array()
	_frame = Engine.get_physics_frames()
	var first := cell_of(from)
	var last := cell_of(to)
	var low := first.min(last)-Vector2i.ONE*24
	var high := first.max(last)+Vector2i.ONE*24
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(low,high-low+Vector2i.ONE)
	grid.cell_size = Vector2.ONE*CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for x in range(floori(float(low.x)/CHUNK),floori(float(high.x)/CHUNK)+1):
		for y in range(floori(float(low.y)/CHUNK),floori(float(high.y)/CHUNK)+1):
			for cell: Vector2i in _solid.get(Vector2i(x,y),{}):
				if grid.is_in_boundsv(cell):
					grid.set_point_solid(cell)
	first = _free_near(grid,first)
	last = _free_near(grid,last)
	if first.x==0x7fffffff or last.x==0x7fffffff:
		return PackedVector2Array()
	for attempt in TRIES:
		var cells := grid.get_id_path(first,last)
		if cells.is_empty():
			return PackedVector2Array()
		var blocked := false
		for cell in cells:
			if cell!=first and not _passable(cell):
				grid.set_point_solid(cell)
				blocked = true
		if not blocked:
			return _smooth(grid,cells,from,to if last==cell_of(to) else Vector2(last)*CELL,keep)
		if grid.is_point_solid(last):
			last = _free_near(grid,last)
			if last.x==0x7fffffff:
				break
	return PackedVector2Array()


func _free_near(grid: AStarGrid2D, cell: Vector2i) -> Vector2i:
	for ring in 6:
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				if maxi(absi(x),absi(y))==ring and grid.is_in_boundsv(cell+Vector2i(x,y)) and not grid.is_point_solid(cell+Vector2i(x,y)):
					return cell+Vector2i(x,y)
	return Vector2i.ONE*0x7fffffff


## Bäume, Zäune, Mauern, Abhänge: einmal nachgesehen, dann gemerkt.
func _passable(cell: Vector2i) -> bool:
	if _known.has(cell):
		return _known[cell]
	if _known.size()>30000:
		_known.clear()
	var population: Node3D = world.population
	var at := Vector2(cell)*CELL
	var ground: Vector3 = population._ground(at)
	var across: Vector3 = population._ground(at+Vector2(CELL,0))-population._ground(at-Vector2(CELL,0))
	var along: Vector3 = population._ground(at+Vector2(0,CELL))-population._ground(at-Vector2(0,CELL))
	var free := Vector2(across.y,along.y).length()/(CELL*2.0)<STEEP
	if free:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _box
		query.collision_mask = 1
		query.transform = Transform3D(Basis.IDENTITY,ground+Vector3.UP*1.10)
		for hit in get_world_3d().direct_space_state.intersect_shape(query,6):
			var body: Node = hit.collider
			if body is StaticBody3D and body.name!=&"Ground_col" and not body.is_in_group("county_vehicle"):
				free = false
				break
	_known[cell] = free
	if not free:
		_block(cell)
	return free


## Aus der Treppe des Rasters werden gerade Stücke mit runden Ecken.
func _smooth(grid: AStarGrid2D, cells: Array[Vector2i], from: Vector2, to: Vector2, keep: float) -> PackedVector2Array:
	var corners := PackedVector2Array([from])
	var index := 0
	while index<cells.size()-1:
		var next := index+1
		for look in range(mini(cells.size()-1,index+14),index+1,-1):
			if _sight(grid,Vector2(cells[index])*CELL,Vector2(cells[look])*CELL):
				next = look
				break
		index = next
		corners.append(Vector2(cells[index])*CELL if index<cells.size()-1 else to)
	var result := PackedVector2Array()
	for i in range(1,corners.size()):
		var a := corners[i-1]
		var b := corners[i]
		if i==corners.size()-1:
			result.append(b)
			continue
		var c := corners[i+1]
		var cut := minf(3.2,minf(a.distance_to(b),b.distance_to(c))*0.4)
		var enter := b.move_toward(a,cut)
		var leave := b.move_toward(c,cut)
		for share in [0.0,0.33,0.67,1.0]:
			result.append(enter.lerp(b,share).lerp(b.lerp(leave,share),share))
	while keep>0.0 and result.size()>1 and result[-1].distance_to(to)<keep and result[-2].distance_to(to)<keep:
		result.remove_at(result.size()-1)
	if keep>0.0 and not result.is_empty():
		var before := result[-2] if result.size()>1 else from
		if result[-1].distance_to(to)<keep and before.distance_to(to)>keep:
			result[-1] = to.move_toward(before,keep) if to.distance_to(before)>keep else before
	return result


func _sight(grid: AStarGrid2D, from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to)/1.5)
	for i in range(1,steps):
		var cell := cell_of(from.lerp(to,float(i)/steps))
		if grid.is_point_solid(cell) or not _passable(cell):
			return false
	return true
