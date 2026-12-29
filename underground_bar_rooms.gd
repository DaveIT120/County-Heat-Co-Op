extends Node3D

const Materials := preload("res://heist_central/central_materials.gd")
const C := preload("res://underground_bar_config.gd")
const P := preload("res://prop_mesh.gd")
const Fixture := preload("res://city_fixture.gd")
var east: Node3D
var west: Node3D
var doors := {}
var rooms := {}
var lamps := []
var _materials := {}
var _bottles := {}
var _surface_materials := {}
var _volume := StaticBody3D.new()
## Jede Boden-/Deckenplatte liegt minimal versetzt, damit überlappende Platten benachbarter Räume nicht flackern.
var _slab := 0


func build() -> void:
	add_child(_volume)
	_volume.name = "BarCollision"
	east = _zone("Ostflügel",C.RIGHT_GATE,PI-C.WING_ANGLE)
	west = _zone("Westflügel",C.LEFT_GATE,-PI+C.WING_ANGLE)
	_main()
	_foot()
	_shaft()
	_hall()
	_lounge()
	_coat()
	_west_stairs()
	_restroom()
	_storage()
	_outer_shell()
	_batch_bottles()
	_set_render_layer(self)


func _zone(label: String, at: Vector3, yaw := 0.0, parent: Node3D = null) -> Node3D:
	var root := P.pivot(parent if parent else self,at)
	root.name = label
	root.rotation.y = yaw
	return root


func _room(label: String, base: Node3D, at: Vector3) -> Node3D:
	var root := _zone(label,at,0.0,base)
	rooms[label] = root
	return root


func mat(code: String, gloss := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := "%s/%s/%s" % [code,gloss,glow]
	if not _materials.has(key):
		var material := P.material(code,gloss)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if glow>0.0:
			material.emission_enabled = true
			material.emission = Color(code)
			material.emission_energy_multiplier = glow
		_materials[key] = material
	return _materials[key]


func _box(root: Node3D, at: Vector3, size: Vector3, color: String, solid := false, yaw := 0.0, glow := 0.0) -> MeshInstance3D:
	var part := P.box(root,size,at,mat(color,0.1,glow))
	part.rotation.y = yaw
	if solid:
		var shape := P.solid_box(_volume,size,Vector3.ZERO)
		shape.global_transform = part.global_transform
	return part


func _rod(root: Node3D, a: Vector3, b: Vector3, radius: float, color: String) -> void:
	var direction := b-a
	if direction.length_squared()<0.00001:
		return
	var piece := P.cylinder(root,radius,direction.length(),(a+b)*0.5,mat(color))
	piece.basis = Basis(Quaternion(Vector3.UP,direction.normalized()))


func _mesh(root: Node3D, points: PackedVector3Array, color: String, solid := false, glow := 0.0) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points:
		mesh.add_vertex(point)
	mesh.generate_normals()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh.commit()
	visual.material_override = mat(color,0.12,glow)
	root.add_child(visual)
	if solid:
		_face_collision(root,points)


func _face_collision(root: Node3D, points: PackedVector3Array) -> void:
	var data := ConcavePolygonShape3D.new()
	data.backface_collision = true
	data.set_faces(points)
	var collider := CollisionShape3D.new()
	collider.shape = data
	_volume.add_child(collider)
	collider.global_transform = root.global_transform


func _line(root: Node3D, a: Vector3,b: Vector3,color: String,width: float) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat(color,0.0,width))
	mesh.surface_add_vertex(a)
	mesh.surface_add_vertex(b)
	mesh.surface_end()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	root.add_child(visual)


func _slab_offset() -> float:
	_slab += 1
	return float(_slab%4)*0.004


func _wall(root: Node3D, from: Vector2, to: Vector2, height: float, color: String, opening := -1.0, pane := false) -> void:
	var distance := from.distance_to(to)
	var axis := from.direction_to(to)
	var yaw := -atan2(axis.y,axis.x)
	var edge := _zone("Wand",Vector3(from.x,0,from.y),yaw,root)
	if opening<0.0:
		_wall_span(edge,0,distance,0,height,color,pane)
	else:
		# Die Seitenwände enden knapp im Türrahmen, das Stück über der Tür sitzt 2 mm zurück.
		# So liegen keine Flächen deckungsgleich übereinander.
		var reach := C.WALL*0.16
		var left := opening-C.WIDTH*0.5
		var right := opening+C.WIDTH*0.5
		_wall_span(edge,0,left-reach-0.005,0,height,color,pane)
		_wall_span(edge,right+reach+0.005,distance,0,height,color,pane)
		_wall_span(edge,left,right,C.HEIGHT,height,color,false,0.012)


func _wall_span(edge: Node3D, from: float,to: float,bottom: float,top: float,color: String,pane: bool,inset := 0.0) -> void:
	if to-from<0.02 or top<=bottom:
		return
	var wall := _box(edge,Vector3((from+to)*0.5,(bottom+top)*0.5,0),Vector3(to-from+C.WALL*0.32,top-bottom,C.WALL-inset),color,true)
	if color==C.BRICK:
		wall.material_override = _finish_surface(0,color,C.RED_DARK,C.MASONRY)
	if pane:
		_box(edge,Vector3((from+to)*0.5,C.PANE*0.5+0.001,0),Vector3(to-from-0.01,C.PANE,C.WALL+0.036),C.TIMBER)
	if color==C.RED:
		for i in floori((to-from)/0.20):
			if i%2==0:
				_box(edge,Vector3(from+i*0.2+0.1,(maxf(bottom,C.PANE)+top)*0.5,C.WALL*0.5+0.005),Vector3(0.10,top-maxf(bottom,C.PANE),0.012),C.RED_DARK)
				_box(edge,Vector3(from+i*0.2+0.1,(maxf(bottom,C.PANE)+top)*0.5,-C.WALL*0.5-0.005),Vector3(0.10,top-maxf(bottom,C.PANE),0.012),C.RED_DARK)


## Palette der Bar → Texturebenen des Zentralamts (heist_central/central_materials.gd).
const BAR_LAYERS := {
	C.TIMBER:2,C.WALNUT:1,C.FRAME:2,C.BRICK:5,C.RED:11,C.RED_DARK:11,C.VIOLET:11,C.LEATHER:11,C.BLOOM:11,
	C.STONE:6,C.SHAFT_STONE:6,C.GROUT:8,C.CREAM:4,C.STEEL:10,C.BRASS:9,C.BLACK_TILE:12,C.WHITE_TILE:12,
	C.TEAL:12,C.TEAL_DARK:12,C.LOCKER:10,C.BOARD:15,C.LEAF:14,C.PORCELAIN:12,C.ORANGE:0,
}


## Alle einfarbigen Teile der Bar bekommen die Blender-Texturen (Holz, Backstein, Samt, Messing …).
## Leuchtende, durchsichtige und schon texturierte Teile bleiben, wie sie sind. Projektion im Objektraum,
## damit Schwingtüren, Ventilatoren und das Grammophon ihre Maserung mitnehmen.
func texture_surfaces() -> void:
	var done := {}
	for node in find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		var source := part.material_override as StandardMaterial3D
		if not source or source.albedo_texture or source.emission_enabled or source.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if not done.has(source):
			var code := "#"+source.albedo_color.to_html(false)
			var layer: int = BAR_LAYERS.get(code,-1)
			if layer<0:
				layer = Materials.layer_of(source)
			var surface := Materials.surface(source.albedo_color,layer,true,
				source.metallic if layer in [0,11,15,14] else -1.0,source.roughness if layer==0 else -1.0)
			surface.shader = preload("res://underground_bar_props.gdshader")
			done[source] = surface
		part.material_override = done[source]


func _finish_surface(pattern: int,tint: String,joints: String,size: Vector2) -> ShaderMaterial:
	var key := str(pattern)+tint
	if not _surface_materials.has(key):
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://underground_bar_surface.gdshader")
		finish.set_shader_parameter("pattern",pattern)
		finish.set_shader_parameter("tint",Color(tint))
		finish.set_shader_parameter("joints",Color(joints))
		finish.set_shader_parameter("size_m",size)
		Materials.textured(finish)
		_surface_materials[key] = finish
	return _surface_materials[key]


func _shell(root: Node3D, size: Vector2, height: float,color: String, gaps := {}, floor_color := C.TIMBER) -> void:
	var x := size.x*0.5
	var z := size.y*0.5
	var offset := _slab_offset()
	var floor_mesh := _box(root,Vector3(0,-C.FLOOR*0.5-offset,0),Vector3(size.x+C.WALL,C.FLOOR,size.y+C.WALL),floor_color,true)
	if floor_color==C.TIMBER:
		floor_mesh.material_override = _finish_surface(1,C.WALNUT,C.TIMBER,C.PLANKS)
	_box(root,Vector3(0,height+C.FLOOR*0.5+offset,0),Vector3(size.x+C.WALL,C.FLOOR,size.y+C.WALL),color,true)
	var corners := [Vector2(-x,-z),Vector2(x,-z),Vector2(x,z),Vector2(-x,z)]
	for i in 4:
		if gaps.get(i,-1.0)!=-2.0:
			_wall(root,corners[i],corners[(i+1)%4],height,color,gaps.get(i,-1.0),color in [C.RED,C.BRICK])


func door(root: Node3D,at: Vector3,yaw: float,id: String, tone: String,arched := false,steel := false) -> Node3D:
	var instance := Fixture.new()
	instance.name = id
	root.add_child(instance)
	instance.position = at
	instance.rotation.y = yaw
	instance.build_door(C.WIDTH,C.HEIGHT,0,false)
	instance.remove_from_group(instance.action)
	instance._swing.set_meta("interaction",StringName(id))
	for child in instance.door.get_children():
		if child is MeshInstance3D and child.position.y>C.HEIGHT*0.49 and child.position.y<C.HEIGHT*0.51:
			child.material_override = mat(tone,0.25)
	for side in [-1,1]:
		_box(instance,Vector3(side*(C.WIDTH*0.5+0.075),1.10,0),Vector3(0.15,2.22,0.46),C.CREAM if steel else C.WALNUT,true)
	var lintel := _box(instance,Vector3(0,C.HEIGHT+0.06,0),Vector3(C.WIDTH+0.28,0.16,0.46),C.WALNUT,true)
	if arched:
		lintel.material_override = mat(tone)
		_arch(instance,Vector3(0,1.66,0.21),C.WIDTH*0.59,0.52,0.065,C.CREAM if steel else C.WALNUT)
	if steel:
		for x in [0.10,C.WIDTH-0.10]:
			for i in 8:
				P.ellipsoid(instance.door,Vector3(0.021,0.021,0.013),Vector3(x,0.20+i*0.26,0.056),mat(C.BRASS))
		_box(instance.door,Vector3(C.WIDTH*0.5,1.56,0.052),Vector3(0.30,0.25,0.014),C.GROUT)
		for index in 4:
			_box(instance.door,Vector3(C.WIDTH*0.5-0.11+0.071*index,1.56,0.071),Vector3(0.017,0.27,0.02),C.STEEL)
	doors[id] = instance
	instance.set_meta("bar_state",0)
	return instance


func _arch(root: Node3D,center: Vector3,radius: float,rise: float,width: float,color: String) -> void:
	var last := center+Vector3(radius,0,0)
	for i in range(1,17):
		var angle := PI*float(i)/16.0
		var point := center+Vector3(cos(angle)*radius,sin(angle)*rise,0)
		_rod(root,last,point,width,color)
		last = point


func _lamp(root: Node3D,at: Vector3,tint: String,power: float,radius: float,flare := false) -> void:
	var light := OmniLight3D.new()
	light.name = "Laternenlicht"
	light.position = at
	light.light_color = Color(tint)
	light.light_energy = power
	light.omni_range = radius
	light.light_cull_mask = C.LIGHT_LAYER
	root.add_child(light)
	lamps.append([light,power,flare])


func _lantern(root: Node3D,at: Vector3,tint := C.WARM, hanging := false) -> void:
	_box(root,at+Vector3.UP*0.17,Vector3(0.28,0.07,0.28),C.STEEL)
	_box(root,at,Vector3(0.19,0.27,0.19),tint,false,0,0.75)
	_box(root,at-Vector3.UP*0.17,Vector3(0.28,0.07,0.28),C.STEEL)
	for x in [-0.11,0.11]:
		for z in [-0.11,0.11]:
			_rod(root,at+Vector3(x,-0.17,z),at+Vector3(x,0.17,z),0.016,C.STEEL)
	if hanging:
		_rod(root,at+Vector3.UP*0.2,at+Vector3.UP*0.47,0.011,C.BRASS)
	_lamp(root,at+Vector3.DOWN*0.13,tint,1.32 if hanging else 0.95,6.6,true)


func _outer_shell() -> void:
	var envelope := _room("Außenhülle",self,Vector3(0,0,-8))
	var size := Vector2(49,33)
	var low := -3.2
	var high := 10.1
	_box(envelope,Vector3(0,low,0),Vector3(size.x,C.FLOOR*2,size.y),C.SHADOW,true)
	_box(envelope,Vector3(0,high,0),Vector3(size.x,C.FLOOR*2,size.y),C.SHADOW,true)
	for side in [-1,1]:
		_box(envelope,Vector3(side*size.x*0.5,(low+high)*0.5,0),Vector3(C.WALL*2,high-low,size.y+C.WALL),C.SHADOW,true)
		_box(envelope,Vector3(0,(low+high)*0.5,side*size.y*0.5),Vector3(size.x+C.WALL,high-low,C.WALL*2),C.SHADOW,true)


func _set_render_layer(root: Node) -> void:
	for child in root.get_children():
		if child is MeshInstance3D or child is MultiMeshInstance3D:
			child.layers = C.LIGHT_LAYER
			child.visibility_range_end = C.MODEL_RANGE
		_set_render_layer(child)


func tick(at: Vector3,now: float) -> void:
	for item in lamps:
		var lamp: OmniLight3D = item[0]
		lamp.visible = at.distance_squared_to(lamp.global_position)<C.ROOM_LIGHT_DISTANCE*C.ROOM_LIGHT_DISTANCE
		if lamp.visible and item[2]:
			lamp.light_energy = float(item[1])*(0.93+sin(now*11.3+lamp.position.x)*0.045+sin(now*19.7+lamp.position.y)*0.025)

func _foot() -> void:
	var room := _room("B Treppenhaus-Fuß",east,Vector3(0,0,C.FOOT.y*0.5))
	_shell(room,C.FOOT,3.0,C.RED,{0:1.5,1:1.5,2:1.5})
	_lantern(room,Vector3(-1.25,2.1,0.12))
	door(east,Vector3(0,0,C.WALL*0.14),0.0,"bar_exit",C.WALNUT,true)
	door(room,Vector3(1.50,0,0),PI*0.5,"bar_room_storage",C.STEEL,true,true)


func helix(t: float) -> Vector3:
	var angle := t*TAU*C.TURNS
	return east.to_global(Vector3(sin(angle)*C.WALK_RADIUS,(1.0-t)*C.RISE*C.STEP_COUNT,C.SHAFT_Z-cos(angle)*C.WALK_RADIUS))


func upper_door() -> Vector3:
	return east.to_global(Vector3(0,C.RISE*C.STEP_COUNT,2.65))


func _sector(radius: float, y: float, angle: float) -> Vector3:
	return Vector3(sin(angle)*radius,y,-cos(angle)*radius)


func _quad(points: PackedVector3Array,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	points.append_array(PackedVector3Array([a,b,c,a,c,d]))


func _shaft() -> void:
	var root := _room("C Wendeltreppenschacht",east,Vector3(0,0,C.SHAFT_Z))
	var height := C.RISE*C.STEP_COUNT
	var cap := height+C.CLEARANCE
	var step_angle := TAU*C.TURNS/C.STEP_COUNT
	var column := P.cylinder(root,C.INNER,cap,Vector3.UP*(cap*0.5),mat(C.STONE))
	var column_shape := CylinderShape3D.new()
	column_shape.radius = C.INNER
	column_shape.height = cap
	var column_collision := CollisionShape3D.new()
	column_collision.shape = column_shape
	_volume.add_child(column_collision)
	column_collision.global_transform = column.global_transform
	var offset := _slab_offset()
	_box(root,Vector3(0,-C.FLOOR*0.5-offset,0),Vector3(C.WALL_RADIUS*2+C.WALL,C.FLOOR,C.WALL_RADIUS*2+C.WALL),C.GROUT,true)
	_box(root,Vector3(0,cap+C.FLOOR*0.5+offset,0),Vector3(C.WALL_RADIUS*2+C.WALL,C.FLOOR,C.WALL_RADIUS*2+C.WALL),C.GROUT,true)
	for i in C.SHAFT_SIDES:
		var theta := TAU*(float(i)+0.5)/C.SHAFT_SIDES
		var arc := TAU/C.SHAFT_SIDES
		var span := 2.0*C.WALL_RADIUS*tan(arc*0.5)+0.016
		if absf(wrapf(theta,-PI,PI))<0.37:
			_shaft_wall(root,theta,span,C.HEIGHT,height,C.SHAFT_STONE)
			_shaft_wall(root,theta,span,height+C.HEIGHT,cap,C.SHAFT_STONE)
		else:
			_shaft_wall(root,theta,span,0,cap,C.SHAFT_STONE)
			for band in range(1,11):
				var at := _sector(C.WALL_RADIUS-0.007,band*0.76,theta)
				_box(root,at,Vector3(span+0.013,0.027,0.022),C.GROUT,false,-theta)
	var ramp := PackedVector3Array()
	var railing := PackedVector3Array()
	var steps := PackedVector3Array()
	for i in C.STEP_COUNT:
		var a := i*step_angle
		var b := a+step_angle
		var y := height-i*C.RISE
		var floor_y := y-C.STEP_THICK
		for j in 4:
			var first := lerpf(a,b,float(j)/4.0)
			var last := lerpf(a,b,float(j+1)/4.0)
			var inner_a := _sector(C.INNER,y,first)
			var inner_b := _sector(C.INNER,y,last)
			var outer_a := _sector(C.OUTER,y,first)
			var outer_b := _sector(C.OUTER,y,last)
			var drop := Vector3.DOWN*C.STEP_THICK
			_quad(steps,inner_a,inner_b,outer_b,outer_a)
			_quad(steps,outer_a+drop,outer_b+drop,inner_b+drop,inner_a+drop)
			_quad(steps,outer_a,outer_b,outer_b+drop,outer_a+drop)
			_quad(steps,inner_b,inner_a,inner_a+drop,inner_b+drop)
			var ramp_a := y-C.RISE*float(j)/4.0
			var ramp_b := y-C.RISE*float(j+1)/4.0
			_quad(ramp,_sector(C.INNER,ramp_a,first),_sector(C.INNER,ramp_b,last),_sector(C.OUTER,ramp_b,last),_sector(C.OUTER,ramp_a,first))
			_quad(railing,_sector(C.OUTER,ramp_a,first),_sector(C.OUTER,ramp_b,last),_sector(C.OUTER,ramp_b+C.HANDRAIL,last),_sector(C.OUTER,ramp_a+C.HANDRAIL,first))
			_rod(root,_sector(C.OUTER,ramp_a+C.HANDRAIL,first),_sector(C.OUTER,ramp_b+C.HANDRAIL,last),0.031,C.STEEL)
		_quad(steps,_sector(C.INNER,floor_y,a),_sector(C.OUTER,floor_y,a),_sector(C.OUTER,y,a),_sector(C.INNER,y,a))
		_quad(steps,_sector(C.OUTER,floor_y,b),_sector(C.INNER,floor_y,b),_sector(C.INNER,y,b),_sector(C.OUTER,y,b))
		if i%2==0:
			_rod(root,_sector(C.OUTER,y,a),_sector(C.OUTER,y+C.HANDRAIL,a),0.021,C.STEEL)
	_mesh(root,steps,C.STONE)
	_face_collision(root,ramp)
	_face_collision(root,railing)
	for i in 4:
		var angle := PI*(float(i)+0.5)
		var y := height-0.75-1.50*i
		_lantern(root,_sector(C.WALL_RADIUS-0.31,y,angle))
	for y in [0.0,height]:
		_box(root,Vector3(0,y-C.FLOOR*0.5-_slab_offset(),-1.92),Vector3(2.0,C.FLOOR,2.0),C.STONE,true)
	var top := _room("Oberer Absatz",east,Vector3(0,height,2.64))
	_shell(top,Vector2(2.0,0.90),C.CLEARANCE,C.SHAFT_STONE,{0:-2.0,2:-2.0})
	_box(top,Vector3(0,C.CLEARANCE*0.5,-0.45),Vector3(2.0,C.CLEARANCE,C.WALL),C.GROUT,true)
	door(east,Vector3(0,height,2.75),0.0,"bar_upper",C.WALNUT)


func _shaft_wall(root: Node3D,angle: float,width: float,low: float,high: float,color: String) -> void:
	if high>low:
		_box(root,_sector(C.WALL_RADIUS+C.WALL*0.5,(low+high)*0.5,angle),Vector3(width+C.WALL*0.14,high-low,C.WALL),color,true,-angle)


func _hall() -> void:
	var room := _room("D Flur West",west,Vector3(0,0,C.HALL.y*0.5))
	_shell(room,C.HALL,3.0,C.RED,{0:1.2,1:3.0,2:-2.0,3:6.0})
	_box(room,Vector3(0,0.016,0),Vector3(1.08,0.032,8.48),C.RED_DARK)
	for i in 3:
		var z := -3.64+i*3.22
		_lantern(room,Vector3(-0.94,2.28,z))
		for side in [-1,1]:
			var frame := _zone("Bilderrahmen",Vector3(side*1.01,1.52,z+0.57),-side*PI/2.0,room)
			_picture(frame,Vector3.ZERO,0.38,0.47,i)
	door(west,Vector3(0,0,C.WALL*0.15),0.0,"bar_room_west",C.STEEL,true,true)
	door(west,Vector3(-1.2,0,3.0),PI*0.5,"bar_room_lounge",C.WALNUT)
	door(west,Vector3(1.2,0,3.0),PI*0.5,"bar_room_coat",C.WALNUT)


func _lounge() -> void:
	var room := _room("E Lounge",west,Vector3(-1.2-C.LOUNGE.x*0.5,0,3))
	_shell(room,C.LOUNGE,3.0,C.VIOLET,{1:2.0})
	for i in 4:
		var x := -2.05+i*0.59
		_box(room,Vector3(x,0.95,-1.64),Vector3(0.55,1.91,0.51),C.LOCKER,true)
		_box(room,Vector3(x,0.94,-1.37),Vector3(0.50,1.81,0.025),C.STEEL)
		_box(room,Vector3(x-0.15,0.92,-1.34),Vector3(0.037,0.14,0.039),C.BRASS)
		for vent in 4:
			_box(room,Vector3(x,1.37+vent*0.05,-1.35),Vector3(0.24,0.016,0.01),C.GROUT)
	var seat := _zone("Sofa",Vector3(-2.39,0,0.6),PI*0.5,room)
	_box(seat,Vector3(0,0.26,0),Vector3(2.15,0.45,0.78),C.LEATHER,true)
	_box(seat,Vector3(0,0.64,-0.31),Vector3(2.10,0.47,0.22),C.LEATHER)
	for side in [-1,1]:
		_box(seat,Vector3(side*1.02,0.54,0),Vector3(0.19,0.28,0.81),C.LEATHER)
		P.ellipsoid(seat,Vector3(0.87,0.15,0.57),Vector3(side*0.47,0.50,0.03),mat(C.BLOOM))
	P.cylinder(room,0.36,0.08,Vector3(-1.4,0.48,1.36),mat(C.WALNUT))
	_rod(room,Vector3(-1.4,0.04,1.36),Vector3(-1.4,0.44,1.36),0.052,C.STEEL)
	_rod(room,Vector3(-2.47,0,-0.72),Vector3(-2.47,1.63,-0.72),0.023,C.BRASS)
	P.cylinder(room,0.25,0.25,Vector3(-2.47,1.75,-0.72),mat(C.CREAM,0.0,0.22))
	_lamp(room,Vector3(-2.47,1.71,-0.72),C.PINK,1.7,7.8)


func _coat() -> void:
	var room := _room("F Garderobe",west,Vector3(1.2+C.COAT.x*0.5,0,3))
	_shell(room,C.COAT,3.0,C.VIOLET,{3:2.0})
	for x in [-1.12,1.12]:
		_rod(room,Vector3(x,0,-0.37),Vector3(x,1.78,-0.37),0.034,C.STEEL)
		_rod(room,Vector3(x,0.05,-0.82),Vector3(x,0.05,0.07),0.054,C.STEEL)
	_rod(room,Vector3(-1.12,1.72,-0.37),Vector3(1.12,1.72,-0.37),0.035,C.STEEL)
	for i in 8:
		var x := -0.94+i*0.268
		var hook := Vector3(x,1.62,-0.37)
		_rod(room,hook,hook+Vector3(0,0.12,0),0.011,C.BRASS)
		for side in [-1,1]:
			_rod(room,hook,hook+Vector3(0,-0.12,side*0.21),0.011,C.WALNUT)
		var jacket: String = C.BOTTLES[i%C.BOTTLES.size()]
		_box(room,Vector3(x,1.18,-0.37),Vector3(0.17,0.62,0.38),jacket)
		for side in [-1,1]:
			_box(room,Vector3(x,1.19,-0.37+side*0.216),Vector3(0.13,0.52,0.08),jacket, false,0.16)
	P.cylinder(room,0.22,0.08,Vector3(0,0.48,0.85),mat(C.STEEL))
	P.cylinder(room,0.045,0.46,Vector3(0,0.24,0.85),mat(C.STEEL))
	_lantern(room,Vector3(1.65,2.24,0))


func _west_stairs() -> void:
	var root := _room("G Holztreppe",west,Vector3(0,0,C.HALL.y))
	var span := C.HALL.x*0.5
	var walk := PackedVector3Array()
	_quad(walk,Vector3(-span,0,0),Vector3(span,0,0),Vector3(span,-C.FLOOR_DROP,C.WEST_RUN),Vector3(-span,-C.FLOOR_DROP,C.WEST_RUN))
	_face_collision(root,walk)
	for i in C.WEST_STEPS:
		var z := C.WEST_RUN*(float(i)+0.5)/C.WEST_STEPS
		var y := -C.FLOOR_DROP*float(i)/C.WEST_STEPS
		_box(root,Vector3(0,y-0.105,z),Vector3(C.HALL.x,0.21,C.WEST_RUN/C.WEST_STEPS+0.014),C.WALNUT)
		if i%2==0:
			_rod(root,Vector3(-0.96,y,z),Vector3(-0.96,y+1.00,z),0.033,C.TIMBER)
	_rod(root,Vector3(-0.96,1.0,0),Vector3(-0.96,1.0-C.FLOOR_DROP,C.WEST_RUN),0.046,C.WALNUT)
	for side in [-1,1]:
		var wall := _zone("Treppenwand",Vector3(side*span,-C.FLOOR_DROP,C.WEST_RUN*0.5),PI*0.5,root)
		_wall_span(wall,-C.WEST_RUN*0.5,C.WEST_RUN*0.5,0,3.0+C.FLOOR_DROP,C.RED,true,0.012)
	_box(root,Vector3(0,3.16+_slab_offset(),C.WEST_RUN*0.5),Vector3(C.HALL.x+C.WALL,C.FLOOR,C.WEST_RUN+C.WALL),C.TIMBER,true)
	var art := _zone("Bild Treppe",Vector3(span-0.18,1.39,1.36),-PI*0.5,root)
	_picture(art,Vector3.ZERO,0.43,0.51,2)
	_lantern(root,Vector3(-0.93,2.14,0.7))


func _restroom() -> void:
	var threshold := C.HALL.y+C.WEST_RUN
	var room := _room("H WC",west,Vector3(0,-C.FLOOR_DROP,threshold+C.RESTROOM.y*0.5))
	_shell(room,C.RESTROOM,2.8,C.TEAL,{0:1.5},C.TEAL_DARK)
	var tile_wall := _box(room,Vector3(0,0.80,1.325),Vector3(2.96,1.60,0.012),C.TEAL)
	tile_wall.material_override = _finish_surface(2,C.TEAL,C.TEAL_DARK,C.BATH_TILE)
	var hatch := door(west,Vector3(0,-C.FLOOR_DROP,threshold),0.0,"bar_room_wc",C.TEAL_DARK)
	_box(hatch.door,Vector3(0.60,1.63,-0.061),Vector3(0.32,0.33,0.018),C.MILK_GLASS)
	var sink := Vector3(-1.03,0.83,0.50)
	P.ellipsoid(room,Vector3(0.62,0.21,0.48),sink,mat(C.PORCELAIN,0.35))
	P.ellipsoid(room,Vector3(0.38,0.08,0.29),sink+Vector3.UP*0.097,mat(C.TEAL_DARK))
	_rod(room,sink+Vector3(0,0.07,0.18),sink+Vector3(0,0.23,0.16),0.022,C.BRASS)
	_box(room,Vector3(-1.29,1.55,0.50),Vector3(0.05,0.67,0.56),C.GLASS)
	_box(room,Vector3(0.28,1.04,0.75),Vector3(0.09,2.08,1.18),C.TEAL_DARK,true)
	P.ellipsoid(room,Vector3(0.43,0.42,0.58),Vector3(0.86,0.34,0.92),mat(C.PORCELAIN))
	P.ellipsoid(room,Vector3(0.27,0.10,0.34),Vector3(0.86,0.53,0.88),mat(C.TEAL_DARK))
	_box(room,Vector3(0.86,0.68,1.18),Vector3(0.41,0.42,0.18),C.PORCELAIN)
	_box(room,Vector3(-0.87,1.90,1.32),Vector3(0.70,0.40,0.06),C.RED_DARK)
	for i in 6:
		_box(room,Vector3(-0.87,1.74+i*0.055,1.29),Vector3(0.61,0.022,0.035),C.RED)
	_lamp(room,Vector3(0,2.38,-0.22),C.CREAM,2.1,5.1)


func _storage() -> void:
	var room := _room("I Lager",east,Vector3(C.FOOT.x*0.5+C.STORE.x*0.5,0,C.FOOT.y*0.5))
	_shell(room,C.STORE,3.0,C.TEAL,{3:2.0},C.TEAL_DARK)
	for i in 16:
		_box(room,Vector3(0,0.18+i*0.145,1.80),Vector3(2.35,0.135,0.10),C.RED if i%2==0 else C.RED_DARK)
	for side in [-1,1]:
		_box(room,Vector3(side*1.22,1.27,1.76),Vector3(0.085,2.54,0.13),C.STEEL)
	for i in 3:
		var at := Vector3(-0.7+i*0.70,0.28,-1.24)
		_box(room,at,Vector3(0.61,0.55,0.59),C.WALNUT,true)
		for strap in [-1,1]:
			_box(room,at+Vector3(strap*0.19,0,0.303),Vector3(0.077,0.54,0.025),C.BRASS)
	for i in 2:
		var at := Vector3(1.35,0.37,-0.81+i*0.68)
		P.cylinder(room,0.29,0.75,at,mat(C.WALNUT))
		for y in [-0.24,0.24]:
			P.cylinder(room,0.303,0.071,at+Vector3.UP*y,mat(C.STEEL))
	for h in [0.38,0.85,1.33,1.79]:
		_box(room,Vector3(-1.52,h,-0.88),Vector3(0.57,0.072,1.72),C.WALNUT)
	_lamp(room,Vector3(0,2.56,0),C.WARM,1.8,5.8)

func _main() -> void:
	var room := _room("A Bar-Hauptraum",self,Vector3.ZERO)
	_box(room,Vector3(0,-C.FLOOR*0.5,0),Vector3(12.0,C.FLOOR,9.0),C.BLACK_TILE,true)
	var white := PackedVector3Array()
	var dark := PackedVector3Array()
	for x in 20:
		for z in 15:
			var start := Vector2(-6+x*C.TILE,-4.5+z*C.TILE)
			var points := _clip_tile(PackedVector2Array([start,start+Vector2(C.TILE,0),start+Vector2(C.TILE,C.TILE),start+Vector2(0,C.TILE)]))
			for j in range(1,points.size()-1):
				var tile := white if (x+z)%2==0 else dark
				for corner in [points[0],points[j],points[j+1]]:
					tile.append(Vector3(corner.x,0.008,corner.y))
				if (x+z)%2==0:
					white = tile
				else:
					dark = tile
	_mesh(room,white,C.WHITE_TILE)
	_mesh(room,dark,C.BLACK_TILE)
	for i in C.OCT.size():
		var a: Vector2 = C.OCT[i]
		var b: Vector2 = C.OCT[(i+1)%C.OCT.size()]
		_wall(room,a,b,C.EAVE,C.BRICK,a.distance_to(b)*0.5 if i in [1,7] else -1.0,true)
		var column := Vector3(a.x*0.969,0,a.y*0.969)
		_column(room,column,C.EAVE)
		var cornice := _zone("Flaschenleiste",Vector3((a.x+b.x)*0.5,3.31,(a.y+b.y)*0.5),-atan2(b.y-a.y,b.x-a.x),room)
		_box(cornice,Vector3(0,0,0),Vector3(a.distance_to(b)+0.13,0.16,0.43),C.TIMBER)
		for j in maxi(2,floori(a.distance_to(b)*2.8)):
			var along := lerpf(-a.distance_to(b)*0.46,a.distance_to(b)*0.46,float(j)/maxf(1.0,floorf(a.distance_to(b)*2.8)-1.0))
			var inward := -Vector2(a.x+b.x,a.y+b.y).normalized()
			_bottle(room,Vector3((a.x+b.x)*0.5+(b-a).normalized().x*along+inward.x*0.14,3.41,(a.y+b.y)*0.5+(b-a).normalized().y*along+inward.y*0.14),i*19+j,0.67)
	_dome(room)
	_backbar(room)
	_counter(room)
	for side in [-1,1]:
		var gallery := _zone("Seitengalerie",Vector3(side*5.77,0,0.29),side*PI*0.5,room)
		_candle(gallery,Vector3(-1.88,2.2,0.27))
		_candle(gallery,Vector3(2.07,2.2,0.27))
		for j in (3 if side==1 else 2):
			_picture(gallery,Vector3(-0.88+j*0.78,1.94,0.05),0.50,0.57,j)
	for j in 3:
		_picture(room,Vector3(-2.01+j*1.14,1.83,4.29),0.89,0.43,j,true)
	_box(room,Vector3(2.68,1.95,4.20),Vector3(0.52,0.42,0.35),C.STEEL)
	_box(room,Vector3(2.68,1.98,4.014),Vector3(0.43,0.31,0.024),C.TEAL_DARK,false,0,0.25)
	for i in 3:
		_box(room,Vector3(2.68,1.86+i*0.079,3.999),Vector3(0.39,0.006,0.002),C.MILK_GLASS)
	_lamp(room,Vector3(0,4.4,1.0),C.AMBIENT,1.6,12.0)
	_lamp(room,Vector3(0,2.38,-2.61),C.WARM,0.52,5.5)
	_dust(room)


func _clip_tile(points: PackedVector2Array) -> PackedVector2Array:
	for i in C.OCT.size():
		if points.is_empty():
			break
		var a: Vector2 = C.OCT[i]
		var b: Vector2 = C.OCT[(i+1)%C.OCT.size()]
		var output := PackedVector2Array()
		var before := points[-1]
		var side_before := (b-a).cross(before-a)
		for point in points:
			var side := (b-a).cross(point-a)
			if (side>=0)!=(side_before>=0):
				output.append(before.lerp(point,side_before/(side_before-side)))
			if side>=0:
				output.append(point)
			before = point
			side_before = side
		points = output
	return points


func _column(room: Node3D, at: Vector3,height: float) -> void:
	_box(room,at+Vector3.UP*height*0.49,Vector3(0.28,height*0.98,0.28),C.TIMBER)
	for y in [0.19,height-0.18]:
		_box(room,at+Vector3.UP*y,Vector3(0.44,0.15,0.43),C.WALNUT)
		_box(room,at+Vector3.UP*(y-0.12),Vector3(0.37,0.10,0.36),C.TIMBER)


func _rib(at: Vector2,t: float) -> Vector3:
	var curve := t*PI*0.5
	return Vector3(at.x*cos(curve),lerpf(C.EAVE,C.CROWN,sin(curve)),at.y*cos(curve))


func _dome(room: Node3D) -> void:
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for i in C.OCT.size():
		var a: Vector2 = C.OCT[i]
		var b: Vector2 = C.OCT[(i+1)%C.OCT.size()]
		for j in 16:
			var t := float(j)/16.0
			var n := float(j+1)/16.0
			var p0 := _rib(a,t)
			var p1 := _rib(a,n)
			var p2 := _rib(b,n)
			var p3 := _rib(b,t)
			_quad(inner,p0,p1,p2,p3)
			var thick := Vector3.UP*C.FLOOR
			_quad(outer,p3+thick,p2+thick,p1+thick,p0+thick)
			_rod(room,p0,p1,0.091,C.TIMBER)
			if j==0:
				_quad(outer,p0,p3,p3+thick,p0+thick)
		_rod(room,_rib(a,0),_rib(b,0),0.20,C.TIMBER)
		_web(room,a,b)
	_mesh(room,inner,C.CREAM,true,0.16)
	_mesh(room,outer,C.TIMBER,true)
	P.cylinder(room,0.20,0.19,Vector3.UP*(C.CROWN-0.06),mat(C.WALNUT))
	P.taper(room,0.11,0.012,0.22,0.20,Vector3.UP*(C.CROWN-0.23),mat(C.BRASS))


func _web(room: Node3D,a: Vector2,b: Vector2) -> void:
	var origin := _rib(a,0.018)
	var one := _rib(a,0.14)
	var two := _rib(a.lerp(b,0.15),0.02)
	for i in 5:
		var ratio := float(i)/4.0
		_line(room,origin,one.lerp(two,ratio),C.CREAM,0.09)
	for i in range(1,5):
		var ratio := float(i)/5.0
		_line(room,origin.lerp(one,ratio),origin.lerp(two,ratio),C.CREAM,0.09)


func _picture(root: Node3D,at: Vector3,width: float,height: float,index: int,chalk := false) -> void:
	_box(root,at,Vector3(width+0.07,height+0.07,0.075),C.WALNUT)
	_box(root,at+Vector3.FORWARD*0.046,Vector3(width,height,0.012),C.BOARD if chalk else C.BOTTLES[index%C.BOTTLES.size()])
	if chalk:
		var label := Label3D.new()
		label.text = ["ABENDKARTE","SPEZIALITÄTEN","HAUSDRINKS"][index%3]
		label.font_size = 24
		label.pixel_size = width*0.003
		label.rotation.y = PI
		root.add_child(label)
		label.position = at+Vector3(0,0.03,-0.06)
	else:
		_box(root,at+Vector3(0,-height*0.21,-0.059),Vector3(width*0.88,height*0.32,0.010),C.SHADOW)
		P.ellipsoid(root,Vector3(width*0.12,height*0.12,0.01),at+Vector3(width*0.19,height*0.19,-0.07),mat(C.CREAM))


func _backbar(room: Node3D) -> void:
	_display(room,0.0,3.0,3.20,4,15)
	_display(room,-3.0,1.4,3.0,5,7)
	_display(room,3.0,1.4,3.0,5,7)
	for x in [-4.18,-2.16,2.16,4.18]:
		_column(room,Vector3(x,0.004,-4.18),3.28)
		if absf(x)>4.0:
			_gargoyle(room,Vector3(x,3.29,-4.05))
	for x in [-3.0,3.0]:
		_lantern(room,Vector3(x,3.60,-3.82),C.RED_LIGHT,true)
	_gramophone(room,C.GRAMOPHONE)
	_armor(room,Vector3(4.60,0,-3.95))
	P.ellipsoid(room,Vector3(0.14,0.23,0.14),Vector3(0,2.89,-4.03),mat(C.ORANGE))
	P.cylinder(room,0.061,0.18,Vector3(0,3.08,-4.03),mat(C.ORANGE))
	for side in [-1,1]:
		for i in 8:
			var x := float(side)*(0.15+i*0.16)
			var h := 3.49-absf(x)*0.15
			_rod(room,Vector3(x-side*0.10,h,-3.87),Vector3(x,h+0.08,-3.87),0.025,C.BRASS)
			P.ellipsoid(room,Vector3(0.041,0.067,0.016),Vector3(x,h+0.075,-3.87),mat(C.WALNUT))


func _display(room: Node3D,x: float,width: float,height: float,shelves: int,columns: int) -> void:
	var root := _zone("Gittervitrine",Vector3(x,0,-4.35),0.0,room)
	var base := 0.39
	var arch_base := height-0.54
	_box(root,Vector3(0,(height+base)*0.5,0),Vector3(width, height-base,0.05),C.PINK,false,0,0.46)
	_box(root,Vector3(0,base*0.5,0.21),Vector3(width+0.13,base,0.54),C.WALNUT,true)
	for side in [-1,1]:
		_box(root,Vector3(side*(width*0.5+0.04),(arch_base+base)*0.5,0.29),Vector3(0.11,arch_base-base,0.41),C.WALNUT)
	_arch(root,Vector3(0,arch_base,0.43),width*0.50,0.54,0.075,C.WALNUT)
	for row in shelves:
		var y := 0.57+row*(height-1.10)/shelves
		_box(root,Vector3(0,y,0.23),Vector3(width,0.065,0.42),C.WALNUT)
		for i in columns:
			var pos := Vector3((float(i)+0.5)*width/columns-width*0.5,y+0.036,0.20+0.038*float(i%2))
			_bottle(root,pos,row*columns+i,0.69 if width<2.0 else 0.82)
	for i in range(-floori(width/0.30),floori(width/0.30)+1):
		var sx := float(i)*0.15
		var tip := arch_base+sqrt(maxf(0.0,1.0-pow(sx/(width*0.5),2)))*0.50
		_rod(root,Vector3(sx,base,0.44),Vector3(sx,tip,0.44),0.017,C.STEEL)
	for y in [1.32,2.27]:
		_rod(root,Vector3(-width*0.5,y,0.46),Vector3(width*0.5,y,0.46),0.026,C.STEEL)
	_lamp(root,Vector3(0,1.86,0.61),C.PINK,2.1 if width<2.0 else 4.5,7.2)


func _bottle(root: Node3D,at: Vector3,index: int,scale_value: float) -> void:
	var index_color := posmod(index,C.BOTTLES.size())
	var key: String = C.BOTTLES[index_color]
	if not _bottles.has(key):
		_bottles[key] = []
	var height := scale_value*(0.76+float(index%4)*0.09)
	var pose := Transform3D(Basis.from_scale(Vector3.ONE*height),room_pos(root,at))
	_bottles[key].append(pose)


func room_pos(root: Node3D,at: Vector3) -> Vector3:
	return to_local(root.to_global(at))


func _batch_bottles() -> void:
	var meshes := []
	for spec in [[0.066,0.064,0.19,0.095],[0.026,0.068,0.07,0.225],[0.024,0.028,0.08,0.300],[0.023,0.023,0.025,0.351]]:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 8
		cylinder.rings = 0
		cylinder.top_radius = spec[0]
		cylinder.bottom_radius = spec[1]
		cylinder.height = spec[2]
		meshes.append([cylinder,spec[3]])
	for color in _bottles:
		var transforms: Array = _bottles[color]
		for part in meshes:
			var instances := MultiMesh.new()
			instances.transform_format = MultiMesh.TRANSFORM_3D
			instances.mesh = part[0]
			instances.instance_count = transforms.size()
			for i in transforms.size():
				var pose: Transform3D = transforms[i]
				instances.set_instance_transform(i,pose.translated_local(Vector3.UP*float(part[1])))
			var batch := MultiMeshInstance3D.new()
			batch.multimesh = instances
			batch.material_override = mat(color,0.51)
			add_child(batch)
	_bottles.clear()


func _gramophone(room: Node3D,at: Vector3) -> void:
	var record := _zone("Grammophon",at,0.08,room)
	for i in 2:
		var y := 0.22+i*0.39
		_box(record,Vector3(0,y,0),Vector3(0.73-i*0.07,0.37,0.59-i*0.06),C.WALNUT,true)
		for x in [-0.20,0.20]:
			_box(record,Vector3(x,y,0.30),Vector3(0.048,0.37,0.023),C.BRASS)
	_box(record,Vector3(0,0.90,0),Vector3(0.79,0.25,0.65),C.TIMBER,true)
	P.cylinder(record,0.24,0.020,Vector3(0.02,1.04,-0.02),mat(C.STEEL))
	var bell := _zone("Messingtrichter",Vector3(-0.06,1.28,-0.07),0.0,record)
	bell.rotation.x = -1.16
	bell.rotation.z = 0.38
	for j in 8:
		var z0 := float(j)/8.0
		var z1 := float(j+1)/8.0
		var r0 := 0.062+0.44*pow(z0,2.4)
		var r1 := 0.062+0.44*pow(z1,2.4)
		var shell := PackedVector3Array()
		for i in 24:
			var a := TAU*float(i)/24.0
			var b := TAU*float(i+1)/24.0
			_quad(shell,Vector3(cos(a)*r0,z0*0.77,sin(a)*r0),Vector3(cos(b)*r0,z0*0.77,sin(b)*r0),Vector3(cos(b)*r1,z1*0.77,sin(b)*r1),Vector3(cos(a)*r1,z1*0.77,sin(a)*r1))
		_mesh(bell,shell,C.BRASS)
	_rod(record,Vector3(0.1,1.06,0.16),Vector3(-0.06,1.30,-0.07),0.056,C.BRASS)


func _gargoyle(room:Node3D,at:Vector3) -> void:
	P.ellipsoid(room,Vector3(0.16,0.19,0.22),at+Vector3.UP*0.13,mat(C.GROUT))
	P.ellipsoid(room,Vector3(0.13,0.13,0.13),at+Vector3(0,0.28,0.14),mat(C.SHAFT_STONE))
	P.ellipsoid(room,Vector3(0.09,0.06,0.11),at+Vector3(0,0.25,0.24),mat(C.STONE))
	for side in [-1,1]:
		_rod(room,at+Vector3(side*0.074,0.35,0.12),at+Vector3(side*0.10,0.46,0.08),0.035,C.STEEL)
		_mesh(room,PackedVector3Array([at+Vector3(side*0.10,0.16,0),at+Vector3(side*0.43,0.36,-0.12),at+Vector3(side*0.24,0.12,0.13)]),C.GROUT)
		P.ellipsoid(room,Vector3.ONE*0.013,at+Vector3(side*0.058,0.30,0.25),mat(C.RED_LIGHT,0,0.32))


func _armor(room:Node3D,at:Vector3) -> void:
	P.ellipsoid(room,Vector3(0.23,0.31,0.13),at+Vector3.UP*1.26,mat(C.STEEL,0.35))
	P.ellipsoid(room,Vector3(0.145,0.18,0.15),at+Vector3.UP*1.71,mat(C.GROUT,0.44))
	_box(room,at+Vector3(0,1.71,0.146),Vector3(0.21,0.029,0.026),C.SHADOW)
	for side in [-1,1]:
		P.ellipsoid(room,Vector3(0.11,0.14,0.16),at+Vector3(side*0.24,1.39,0),mat(C.STEEL,0.3))
		_rod(room,at+Vector3(side*0.26,1.34,0),at+Vector3(side*0.33,0.84,0.055),0.060,C.GROUT)
		_rod(room,at+Vector3(side*0.12,1.0,0),at+Vector3(side*0.13,0.13,0),0.083,C.STEEL)
		P.ellipsoid(room,Vector3(0.099,0.072,0.145),at+Vector3(side*0.13,0.09,0.052),mat(C.GROUT))
	_rod(room,at+Vector3(0.33,0.15,0.17),at+Vector3(0.33,1.11,0.17),0.025,C.BRASS)


func _counter(room:Node3D) -> void:
	_box(room,Vector3(0,0.54,-3.01),Vector3(6.91,1.08,0.74),C.TIMBER,true)
	_box(room,Vector3(0,1.07,-3.0),Vector3(7.0,0.06,0.81),C.WALNUT)
	for i in 7:
		var x := -3.0+i
		_box(room,Vector3(x,0.52,-2.622),Vector3(0.86,0.76,0.045),C.WALNUT)
		_box(room,Vector3(x,0.53,-2.592),Vector3(0.69,0.59,0.042),C.TIMBER)
	for x in [-3.0,-1.8,-0.6,0.6,1.8,3.0]:
		var at := Vector3(x,0,-1.6)
		P.cylinder(room,0.13,0.71,at+Vector3.UP*0.355,mat(C.STEEL))
		P.cylinder(room,0.24,0.045,at+Vector3.UP*0.035,mat(C.STEEL))
		P.cylinder(room,0.27,0.11,at+Vector3.UP*0.75,mat(C.LEATHER,0.25))
		var seat := _zone("Hocker",at,0.0,room)
		var coll := P.solid_box(_volume,Vector3(0.48,0.76,0.48),Vector3.ZERO)
		coll.global_position = seat.to_global(Vector3.UP*0.38)
	_hourglass(room,Vector3(-2.88,1.1,-3.15))
	_candle(room,Vector3(-2.39,1.1,-3.02),false)
	P.cylinder(room,0.11,0.038,Vector3(-1.97,1.12,-2.81),mat(C.GLASS,0.65))
	for i in 6:
		_bottle(room,Vector3(-1.71+i*0.32,1.10,-3.12),i,0.95)
	for x in [0.73,1.61]:
		_box(room,Vector3(x,1.116,-2.94),Vector3(0.57,0.035,0.32),C.BRASS)
		for i in 5:
			var at := Vector3(x+(i-2)*0.104,1.166,-2.94)
			P.cylinder(room,0.039,0.085,at,mat(C.GLASS,0.45))
			P.cylinder(room,0.034,0.036,at-Vector3.UP*0.009,mat(C.PINK,0.36,0.13))
	var rose := Vector3(2.30,1.11,-3.03)
	P.cylinder(room,0.19,0.055,rose,mat(C.WALNUT))
	_rod(room,rose,rose+Vector3(0.027,0.36,0),0.009,C.LEAF)
	for i in 6:
		var t := TAU*i/6.0
		P.ellipsoid(room,Vector3(0.039,0.055,0.039),rose+Vector3(cos(t)*0.042+0.027,0.36,sin(t)*0.042),mat(C.BLOOM))
	for side in [-1,1]:
		P.ellipsoid(room,Vector3(0.078,0.032,0.025),rose+Vector3(side*0.064,0.19+side*0.045,0),mat(C.LEAF))
	var glass := mat(C.GLASS,0.6).duplicate() as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.66,0.79,0.81,0.21)
	P.ellipsoid(room,Vector3(0.16,0.255,0.16),rose+Vector3.UP*0.23,glass)
	P.cylinder(room,0.047,0.17,Vector3(2.95,1.18,-3.09),mat(C.BRASS))
	P.ellipsoid(room,Vector3(0.20,0.052,0.17),Vector3(2.95,1.27,-3.09),mat(C.WALNUT))
	for i in 7:
		var t := TAU*i/7.0
		P.ellipsoid(room,Vector3.ONE*(0.043 if i<4 else 0.064),Vector3(2.95+cos(t)*0.10,1.34,-3.09+sin(t)*0.09),mat(C.BLOOM if i<4 else C.ORANGE))


func _hourglass(room: Node3D,at:Vector3) -> void:
	for y in [0.015,0.39]:
		P.cylinder(room,0.105,0.037,at+Vector3.UP*y,mat(C.BRASS))
	for i in 3:
		var x := cos(TAU*i/3.0)*0.085
		var z := sin(TAU*i/3.0)*0.085
		_rod(room,at+Vector3(x,0.03,z),at+Vector3(x,0.38,z),0.012,C.BRASS)
	P.taper(room,0.068,0.013,0.16,0.12,at+Vector3.UP*0.285,mat(C.GLASS,0.4))
	P.taper(room,0.013,0.068,0.16,0.12,at+Vector3.UP*0.115,mat(C.CREAM,0.22))


func _candle(room:Node3D,at:Vector3,wall := true) -> void:
	if wall:
		_rod(room,at+Vector3(0,-0.19,-0.19),at,0.026,C.BRASS)
	P.cylinder(room,0.082,0.032,at,mat(C.BRASS))
	P.cylinder(room,0.031,0.17,at+Vector3.UP*0.09,mat(C.RED))
	P.ellipsoid(room,Vector3(0.014,0.037,0.014),at+Vector3.UP*0.205,mat(C.WARM,0,1.4))
	_lamp(room,at+Vector3.UP*0.225,C.WARM,0.58,4.1,true)


func _dust(room:Node3D) -> void:
	var dust := GPUParticles3D.new()
	dust.name = "Staub im Vitrinenlicht"
	dust.amount = 65
	dust.lifetime = 9.0
	dust.visibility_aabb = AABB(Vector3(-5,-0.1,-4),Vector3(10,4,8))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(4.7,1.7,3.3)
	process.gravity = Vector3(0,0.005,0)
	process.initial_velocity_min = 0.02
	process.initial_velocity_max = 0.06
	dust.process_material = process
	var particle := SphereMesh.new()
	particle.radius = 0.009
	particle.height = 0.018
	particle.material = mat(C.PINK,0,0.22)
	dust.draw_pass_1 = particle
	room.add_child(dust)
	dust.position.y = 1.8
