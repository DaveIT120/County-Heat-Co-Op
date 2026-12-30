extends Node3D
## Wegweiser, der auch unter der Erde gilt: leuchtende Spur auf dem Boden und ein Zeichen, das durch Wände zu sehen ist.
## Führt zum Kartenziel oder, wenn keins gesetzt ist, zu den eigenen Sachen am Todesort. Liegt das Ziel auf einer anderen
## Ebene, zeigt er den nächsten Gullideckel, die richtige Treppe oder die Leiter.

const Plan := preload("res://canal_plan.gd")
const SKULL := Color("#ffe27a")
const BLUE := Color("#58cfee")
const REACH := 90

var world: Node3D
## Nächster Punkt auf dem Weg und was dort zu tun ist, für die Karte.
var goal := Vector3.INF
var hint := ""
var trail := PackedVector3Array()
var _grids := {}
var _tasks := {}
var _mesh := ImmediateMesh.new()
var _paint := StandardMaterial3D.new()
var _sign := Label3D.new()
var _tick := 0.0
var _asked := Vector3.INF
var _from := Vector3.INF
var _mine := Vector2.INF
var _told := false


func setup(owner: Node3D) -> void:
	world = owner
	name = "UnderGuide"
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.disable_fog = true
	var visual := MeshInstance3D.new()
	visual.mesh = _mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.no_depth_test = true
	_sign.fixed_size = true
	_sign.pixel_size = 0.0006
	_sign.font_size = 40
	_sign.outline_size = 12
	_sign.render_priority = 12
	add_child(_sign)
	_sign.hide()


func reset_session() -> void:
	for level in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[level][0])
	_tasks.clear()
	_clear()
	_mine = Vector2.INF


func _exit_tree() -> void:
	for level in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[level][0])
	_tasks.clear()


func _clear() -> void:
	goal = Vector3.INF
	hint = ""
	trail.clear()
	_mesh.clear_surfaces()
	_sign.hide()
	_asked = Vector3.INF


## Wo ist dieser Ort? 0 Oberfläche, 1 bis 8 Kanal, -1 Unterstadt
func floor_of(at: Vector3) -> int:
	if world.undercity.contains(at):
		return -1
	return world.canals.level_at(at)


## Ort auf der Karte der Oberfläche, der diesem Ziel am nächsten kommt.
func entrance(at: Vector3) -> Vector3:
	var level := floor_of(at)
	if level==0:
		return at
	if level==-1:
		return world.undercity._entry
	var there: Plan = world.canals.plan(1)
	var under: Vector3 = at-Plan.UNDER if level==1 else world.players.get_node(str(multiplayer.get_unique_id())).global_position
	var best := Vector3.INF
	for spot in there.shafts:
		if not best.is_finite() or Vector2(spot[2].x-under.x,spot[2].z-under.z).length_squared()<Vector2(best.x-under.x,best.z-under.z).length_squared():
			best = spot[2]
	return best


## Nächster Schritt vom Spieler zum Ziel: [Ort, was dort ist]
func next_step(here: Vector3, target: Vector3) -> Array:
	var canals: Node3D = world.canals
	var from := floor_of(here)
	var to := floor_of(target)
	if from==to:
		return [target,""]
	if from==-1:
		return [world.undercity.CELL+Vector3(-5.2,0.0,12.7),"Hinauf"]
	if from==0:
		return [entrance(target),"Eingang zur Unterstadt" if to==-1 else "Gullideckel"]
	var there: Plan = canals.plan(from)
	if to>from:
		return [_closest(there,there.downs,here),"Hinab zu Ebene %d" % (from+1)]
	if from==1:
		var best := Vector3.INF
		var gap := INF
		for spot in there.shafts:
			var there_gap: float = Vector2(spot[2].x-target.x,spot[2].z-target.z).length()+Vector2(there.place(spot[0]).x-here.x,there.place(spot[0]).z-here.z).length()*1.05
			if there_gap<gap:
				gap = there_gap
				best = there.place(spot[0])
		return [best,"Hinauf auf die Straße"]
	if to==0 and from in canals.opened and not there.ladder.is_empty():
		return [there.place(there.ladder[0]),"Leiter an die Oberfläche"]
	return [there.place(there.up[0]),"Zurück zu Ebene %d" % (from-1)]


func _closest(there: Plan, spots: Array, here: Vector3) -> Vector3:
	var best := Vector3.INF
	for spot in spots:
		var at := there.place(spot[0])
		if not best.is_finite() or at.distance_squared_to(here)<best.distance_squared_to(here):
			best = at
	return best


# ---------------------------------------------------------------- Wege durch eine ganze Ebene

## Das Wegenetz einer Ebene entsteht im Nebenfaden, Ebene 1 hat fast eine Million Felder.
func _grid(level: int) -> AStarGrid2D:
	if _grids.has(level):
		return _grids[level]
	if _tasks.has(level):
		if WorkerThreadPool.is_task_completed(_tasks[level][0]):
			WorkerThreadPool.wait_for_task_completion(_tasks[level][0])
			_grids[level] = _tasks[level][1]
			_tasks.erase(level)
			return _grids[level]
		return null
	var there: Plan = world.canals.plan(level)
	var grid := AStarGrid2D.new()
	_tasks[level] = [WorkerThreadPool.add_task(_fill.bind(grid,there.cells.duplicate(),there.size),false,"Kanalwege"),grid]
	return null


static func _fill(grid: AStarGrid2D, cells: PackedByteArray, size: Vector2i) -> void:
	grid.region = Rect2i(Vector2i.ZERO,size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in size.y:
		var start := -1
		for x in size.x+1:
			var shut := x<size.x and cells[y*size.x+x]!=Plan.FLOOR and cells[y*size.x+x]!=Plan.WATER
			if shut and start<0:
				start = x
			elif not shut and start>=0:
				grid.fill_solid_region(Rect2i(start,y,x-start,1))
				start = -1


func path(level: int, from: Vector3, to: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	var grid := _grid(level)
	if not grid:
		return result
	var there: Plan = world.canals.plan(level)
	var a := there._near_floor(there.cell_of(from))
	var b := there._near_floor(there.cell_of(to))
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return result
	for cell in grid.get_id_path(a,b):
		result.append(there.place(cell))
	return result


# ---------------------------------------------------------------- Ablauf

func _process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0 or not world or not world.in_game:
		return
	_tick = 0.2
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or player.health<=0:
		_clear()
		return
	var here := player.global_position
	var mark: Vector2 = world.waypoints.marker
	var remains: Node3D = world.remains
	var lying: bool = remains.state==1
	_offer_way(player,lying)
	var skull: bool = lying and (not mark.is_finite() or mark==_mine)
	var target: Vector3 = remains.at if skull else Vector3(mark.x,0.0,mark.y) if mark.is_finite() else Vector3.INF
	if not target.is_finite() or player.car_pose>0.5 and not skull:
		_clear()
		return
	var level := floor_of(here)
	if level==0 and not skull and floor_of(target)==0:
		_clear()
		return
	var step := next_step(here,target)
	goal = step[0]
	hint = step[1]
	if not goal.is_finite():
		_clear()
		return
	var gap := here.distance_to(goal)
	_paint.albedo_color = SKULL if skull else BLUE
	_sign.modulate = _paint.albedo_color
	_sign.global_position = goal+Vector3.UP*1.4
	_sign.visible = gap>2.5 and (gap<900.0)
	var what: String = "Deine Sachen" if skull else "Ziel"
	_sign.text = "%s\n%d m" % [what if hint=="" else "%s\n%s" % [what,hint],roundi(gap)]
	if level<=0:
		trail.clear()
		_mesh.clear_surfaces()
		return
	if trail.is_empty() or _asked.distance_to(goal)>1.0 or _from.distance_to(here)>7.0:
		trail = path(level,here,goal)
		_asked = goal
		_from = here
	_draw(here)


## Nach dem Aufwachen gleich den Weg zu den eigenen Sachen aufs Handy legen, sofern kein anderes Ziel gesetzt ist.
func _offer_way(player: CharacterBody3D, lying: bool) -> void:
	if not lying:
		if _mine.is_finite():
			if world.waypoints.marker==_mine:
				world.waypoints.clear()
			_mine = Vector2.INF
		_told = false
		return
	var remains: Node3D = world.remains
	if _told or player.global_position.distance_to(remains.at)<25.0:
		return
	_told = true
	if world.waypoints.marker.is_finite():
		return
	var door := entrance(remains.at)
	if door.is_finite():
		_mine = Vector2(door.x,door.z)
		world.waypoints.place(_mine,true)
		player.gear.notice("Der Weg zu deinen Sachen ist markiert.")


func _draw(here: Vector3) -> void:
	_mesh.clear_surfaces()
	if trail.size()<2:
		return
	var nearest := 0
	for i in mini(trail.size(),30):
		if trail[i].distance_squared_to(here)<trail[nearest].distance_squared_to(here):
			nearest = i
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_paint)
	for i in range(nearest,mini(trail.size()-1,nearest+REACH/3)):
		var a := trail[i]+Vector3.UP*0.07
		var b := trail[i+1]+Vector3.UP*0.07
		var way := (b-a).normalized()
		var side := way.cross(Vector3.UP)
		# Pfeilspitzen statt eines Strichs: Man sieht sofort, in welche Richtung es geht.
		var middle := a.lerp(b,0.5)
		var tip := middle+way*0.45
		for turn in [-1.0,1.0]:
			var out: Vector3 = middle-way*0.25+side*0.42*turn
			for point in [tip,out,out-way*0.26,tip,out-way*0.26,tip-way*0.34]:
				_mesh.surface_add_vertex(point)
	_mesh.surface_end()
