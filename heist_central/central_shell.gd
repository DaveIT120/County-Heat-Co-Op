extends Node3D

const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Interior := preload("res://heist_central/central_interior.gd")
const Models := preload("res://heist_central/blender_models.gd")
## Blender-Außenteile (art/blender/heist_exterior.blend).
const X := "heist_exterior"
const WINDOWS := {"2.4":"Fenster_240","2.7":"Fenster_270","2.2":"Fenster_220"}
const Merge := preload("res://static_merge.gd")
const SimLod := preload("res://sim_lod.gd")
var mat := Materials.new()
var body := StaticBody3D.new()
var envelope := Node3D.new()
var south := Node3D.new()
var west := Node3D.new()
var roof := Node3D.new()
var arena := preload("res://heist_central/roof_arena.gd").new()
var structure: Interior
var interior: Node3D
var clock: Node
var portal: StaticBody3D
var ladder_window: StaticBody3D
var tower: Node3D
var vault: Node3D
var limestone := P.material("#e6dccb")
var light_nodes: Array[OmniLight3D] = []
var alarm_nodes: Array[OmniLight3D] = []
var sandstone := P.material("#b9a88d")


func build(game_clock: Node) -> void:
	clock = game_clock
	add_child(body)
	add_child(envelope)
	add_child(south)
	add_child(west)
	add_child(roof)
	structure = Interior.new()
	add_child(structure)
	structure.build(mat,body)
	_build_shell()
	_build_roof()
	add_child(arena)
	arena.build(mat,body)
	_build_tower()
	vault = preload("res://heist_central/central_vault.gd").new()
	add_child(vault)
	vault.build(mat,structure,body)
	_alarm_fixtures()
	Materials.compact(south,1400)
	Materials.compact(west,1400)
	Materials.compact(envelope,1400)
	Materials.compact(roof,1400)
	for piece in roof.get_children():
		if piece is MultiMeshInstance3D or (piece is MeshInstance3D and piece.visible and piece.material_override==mat.zinc):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Materials.retexture(self)
	# Putz, Lambris, Böden und Ziegel haben eigene Shader und blieben bisher Einzelteile. Je Bauteil
	# zusammenfassen; bewegliche Teile (keep_live) und Glas bleiben einzeln. Kleine Zellen innen,
	# weil der Renderer höchstens 8 Lampen je Mesh berücksichtigt.
	for part in [envelope,south,west,roof]:
		Merge.merge(part,[],14.0)
	for part in structure.get_children():
		Merge.merge(part,[],14.0)
	Merge.merge(tower.west_wall,[],14.0)
	Merge.merge(tower.clockwork,tower.wheels+[tower.pendulum],14.0)
	Merge.merge(tower,tower.flaps.values()+[tower.clockwork,tower.west_wall,tower.entrance,tower.clapper],20.0)
	Merge.merge(vault,[vault.door,vault.gate],7.0)
	# Gewölbe, Uhrwerk und Dachaufbauten sieht man aus der Stadt nicht.
	SimLod.cap_range(vault,130.0)
	SimLod.cap_range(tower.clockwork,220.0)
	SimLod.cap_range(structure,360.0)
	SimLod.cap_range(arena,360.0)


func _build_shell() -> void:
	for section in [
		[envelope,Vector3.ZERO,Vector3.RIGHT,Vector3.FORWARD,27.0,[[4.5,10.0,15.4,21.7],[4.5,10.0,16.0,22.0],[4.6,9.3]]],
		[west,Vector3.ZERO,Vector3.BACK,Vector3.LEFT,28.0,[[20.9,24.5],[5.7,12.0,18.3],[6.4,12.7]]],
		[envelope,Vector3(36,0,9),Vector3.BACK,Vector3.RIGHT,19.0,[[3.0,8.0,12.0],[3.0,8.0,13.4,17.4],[4.7,11.3,17.2]]],
		[south,Vector3(0,0,28),Vector3.RIGHT,Vector3.BACK,36.0,[[4.0,8.1,13.0,23.0,28.0,32.0],[3.5,8.2,12.5,18.0,23.5,28.0,32.5],[4.5,12.0,18.0,24.0,31.0]]],
	]:
		var parent: Node3D = section[0]
		var start: Vector3 = section[1]
		var axis: Vector3 = section[2]
		var outward: Vector3 = section[3]
		var length: float = section[4]
		var apertures: Array = section[5]
		var door_at := 18.0 if parent==south else (15.0 if start.x==36.0 else -10.0)
		var door_width := 2.8 if parent==south else 3.40
		var door_height := 4.0 if parent==south else 2.5
		for i in 3:
			var base: float = [0.0,3.6,7.2][i]
			var height: float = [3.6,3.6,4.0][i]
			var sill: float = [0.78,0.42,0.80][i]
			var window: float = [2.4,2.7,2.2][i]
			var entries := []
			for at in apertures[i]:
				if door_at>0.0 and base<door_height and absf(door_at-at)<door_width*0.5+0.85:
					continue
				entries.append([float(at),1.4,sill,window,false])
			if door_at>0.0 and base<door_height:
				entries.append([door_at,door_width,0.0,minf(height,door_height-base),true])
			entries.sort_custom(func(a,b): return a[0]<b[0])
			var end := 0.0
			for opening in entries:
				var first: float = opening[0]-opening[1]*0.5
				_wall(parent,start+axis*(end+first)*0.5+Vector3.UP*base,axis,outward,first-end,height)
				var opening_at := start+axis*float(opening[0])+Vector3.UP*base
				_wall(parent,opening_at,axis,outward,opening[1],opening[2])
				var top: float = opening[2]+opening[3]
				_wall(parent,opening_at+Vector3.UP*top,axis,outward,opening[1],height-top)
				if not opening[4]:
					var center: Vector3 = opening_at+Vector3.UP*(opening[2]+opening[3]*0.5)
					if parent==west and i==1 and absf(center.z-12.0)<0.02:
						_ladder_bay(center)
					else:
						_window(parent,center,axis,outward,opening[1],opening[3])
				end = opening[0]+opening[1]*0.5
			_wall(parent,start+axis*(end+length)*0.5+Vector3.UP*base,axis,outward,length-end,height)
		for y in [1.08,3.6,7.2,11.2]:
			var trim_size := 0.62 if y==11.2 else 0.43
			# Gesimsbänder laufen nicht durch Türöffnungen (sonst bleibt ein Steinriegel im offenen Portal).
			var spans := [[-0.20,length+0.20]]
			if door_at>0.0 and y+0.2<door_height:
				spans = [[-0.20,door_at-door_width*0.5],[door_at+door_width*0.5,length+0.20]]
			for span in spans:
				for row in 3:
					var lift := (row-1)*0.088
					var size := _sizes(axis,float(span[1])-float(span[0]),0.085,trim_size-row*0.065)
					P.box(parent,size,start+axis*(float(span[0])+float(span[1]))*0.5+outward*(0.14+row*0.035)+Vector3.UP*(y+lift),sandstone if y<1.1 else mat.trim)
	_build_portal()
	_plinth()


## Sockel: Das Erdgeschoss liegt 0,74 m über dem Gelände. Ein Sandsteinsockel rundum (bis unter
## die Grasnarbe) schließt die Lücke, damit man nicht mehr unter das Gebäude schauen kann.
func _plinth() -> void:
	var base := P.pivot(envelope,Vector3.ZERO)
	var stone := P.material("#9c8c72")
	var depth := 1.6
	for side in [[Vector3(18,0,-0.18),Vector3(36.9,depth,0.5)],[Vector3(18,0,28.18),Vector3(36.9,depth,0.5)],
			[Vector3(-0.18,0,14),Vector3(0.5,depth,28.86)],[Vector3(36.18,0,14),Vector3(0.5,depth,28.86)]]:
		var at: Vector3 = side[0]
		var size: Vector3 = side[1]
		P.box(base,size,at+Vector3.UP*(0.02-depth*0.5),stone)
		# Abschlussgesims knapp unter der Fußbodenkante.
		var cap := size+Vector3(0.12 if size.x<1 else 0.0,0,0.12 if size.z<1 else 0.0)
		cap.y = 0.08
		P.box(base,cap,at+Vector3.UP*0.0,sandstone)


func _sizes(axis: Vector3,width: float,height: float,thickness: float) -> Vector3:
	return Vector3(width,height,thickness) if axis==Vector3.RIGHT else Vector3(thickness,height,width)


func _wall(parent: Node3D,at: Vector3,axis: Vector3,normal: Vector3,width: float,height: float) -> void:
	if width<0.015 or height<0.015:
		return
	var position := at+Vector3.UP*height*0.5
	Materials.solid(parent,body,_sizes(axis,width,height,0.38),position,limestone)
	P.box(parent,_sizes(axis,width, height,0.016),position-normal*0.199,mat.putz)
	for level in [0.0,3.6,7.2]:
		var base := maxf(at.y,level)
		var top := minf(at.y+height,level+1.1)
		if top-base<0.03:
			continue
		var center := Vector3(at.x,(base+top)*0.5,at.z)
		P.box(parent,_sizes(axis,width,top-base,0.048),center-normal*0.22,mat.lambris)
		for i in ceili(width/0.61):
			var along := (i+0.5)/ceili(width/0.61)-0.5
			var box_at := center+axis*along*width-normal*0.251
			P.box(parent,_sizes(axis,minf(0.48,width*0.81),maxf(0.02,top-base-0.11),0.022),box_at,mat.rail)
		if absf(top-level-1.10)<0.02:
			P.box(parent,_sizes(axis,width,0.07,0.11),Vector3(at.x,top,at.z)-normal*0.23,mat.oak)


func _window(parent: Node3D,at: Vector3,axis: Vector3,normal: Vector3,width: float,height: float) -> void:
	var model: String = WINDOWS.get("%.1f" % height,"")
	if absf(width-1.4)<0.01 and model!="" and Models.slot(parent,X,model,Transform3D(Basis(Vector3.UP.cross(normal),Vector3.UP,normal),at)):
		P.solid_box(body,_sizes(axis,width,height,0.065),at)
		return
	P.box(parent,_sizes(axis,width,height,0.052),at,mat.glass)
	P.solid_box(body,_sizes(axis,width,height,0.065),at)
	for x in [-0.5,-0.165,0.165,0.5]:
		P.box(parent,_sizes(axis,0.059,height,0.145),at+axis*width*x,mat.rail)
	for y in [-0.5,-0.24,0.0,0.24,0.5]:
		P.box(parent,_sizes(axis,width,0.047,0.145),at+Vector3.UP*height*y,mat.rail)
	for side in [-1,1]:
		P.box(parent,_sizes(axis,0.173,height,0.121),at+axis*(width*0.5+0.077)*side+normal*0.199,mat.trim)
		P.box(parent,_sizes(axis,0.087,height,0.077),at+axis*width*0.49*side-normal*0.168,mat.oak)
	P.box(parent,_sizes(axis,width+0.34,0.12,0.37),at-Vector3.UP*height*0.5+normal*0.175,mat.trim)
	P.box(parent,_sizes(axis,width+0.18,0.062,0.265),at-Vector3.UP*height*0.5-normal*0.138,mat.oak)
	P.box(parent,_sizes(axis,width+0.32,0.107,0.13),at+Vector3.UP*height*0.51+normal*0.205,mat.trim)


func _ladder_bay(at: Vector3) -> void:
	ladder_window = StaticBody3D.new()
	add_child(ladder_window)
	ladder_window.position = at
	P.box(ladder_window,Vector3(0.075,2.7,1.4),Vector3.ZERO,mat.glass)
	P.solid_box(ladder_window,Vector3(0.11,2.7,1.4),Vector3.ZERO)
	for z in [-0.69,-0.23,0.23,0.69]:
		P.box(ladder_window,Vector3(0.164,2.7,0.065),Vector3.BACK*z,mat.oak)
	for y in [-1.34,-0.67,0.0,0.67,1.34]:
		P.box(ladder_window,Vector3(0.164,0.056,1.4),Vector3.UP*y,mat.oak)


func open_ladder_window(opened: bool) -> void:
	if is_instance_valid(ladder_window):
		ladder_window.visible = not opened
		ladder_window.collision_layer = 0 if opened else 1


func _build_portal() -> void:
	structure.stair(south,Vector3(18,-0.74,30.50),Vector3(18,0,28.0),6.2,5,false)
	for i in [-1,1]:
		P.box(south,Vector3(0.84,8.45,0.66),Vector3(18+i*5.7,4.24,28.32),sandstone)
		for x in [2.12,2.82]:
			if Models.slot(south,X,"Portalsaeule",Transform3D(Basis(),Vector3(18+i*x,0,29.04))):
				continue
			P.taper(south,0.204,0.248,4.18,1.0,Vector3(18+i*x,2.1,29.04),mat.column)
			for y in [0.15,4.13]:
				P.box(south,Vector3(0.62,0.17,0.62),Vector3(18+i*x,y,29.04),mat.bronze)
	P.box(south,Vector3(7.6,0.38,1.44),Vector3(18,4.37,28.77),sandstone)
	Materials.beam(south,Vector3(13.9,4.63,29.0),Vector3(18,5.83,29.0),0.175,0.25,mat.trim)
	Materials.beam(south,Vector3(18,5.83,29.0),Vector3(22.1,4.63,29.0),0.175,0.25,mat.trim)
	label(south,"ZENTRALAMT FÜR STATISTIK",Vector3(18,4.42,29.513),0.0069,Color("#382a20"))
	portal = StaticBody3D.new()
	portal.set_meta("keep_live",true)
	add_child(portal)
	portal.position = Vector3(18,2,28)
	var door := Models.part(X,"Portaltuer")
	if door:
		portal.add_child(door)
		P.solid_box(portal,Vector3(2.78,4.0,0.22),Vector3.ZERO)
		return
	Materials.solid(portal,portal,Vector3(2.78,4.0,0.22),Vector3.ZERO,mat.rail)
	for x in [-0.69,0.69]:
		for i in 3:
			var y := (i-1)*1.13
			P.box(portal,Vector3(1.11,0.94,0.045),Vector3(x,y,0.119),mat.oak)
			P.box(portal,Vector3(0.95,0.78,0.039),Vector3(x,y,0.144),mat.lambris)
		P.box(portal,Vector3(0.075,0.26,0.087),Vector3(x*0.21,-0.15,0.18),mat.bronze)


func _build_roof() -> void:
	for z in [0.0,28.0]:
		var length := 27.0 if z==0.0 else 36.0
		Materials.solid(roof,body,Vector3(length,0.97,0.28),Vector3(length*0.5,11.68,z),mat.trim)
	for x in [0.0,36.0]:
		var start := 9.0 if x>0.0 else 0.0
		Materials.solid(roof,body,Vector3(0.28,0.97,28-start),Vector3(x,11.68,(28+start)*0.5),mat.trim)
	for rect in [Rect2(0,0,27,9),Rect2(0,9,36,3),Rect2(0,15.5,36,12.5),Rect2(0,12,5,3.5),
			Rect2(11,12,4,3.5),Rect2(21,12,4,3.5),Rect2(31,12,5,3.5)]:
		structure.deck(roof,rect,L.ROOF,mat.zinc,0.28)
	for x in [8,18,28]:
		var base := Vector3(x,11.2,13.75)
		for side in [-1,1]:
			var glazing := P.box(roof,Vector3(6.0,0.045,2.11),base+Vector3(0,0.60,side*0.875),mat.glass)
			glazing.rotation.x = side*atan2(1.2,1.75)
			for i in range(-3,4):
				var frame := base+Vector3(i,0.0,0.0)
				Materials.beam(roof,frame+Vector3.UP*1.2,frame+Vector3.BACK*side*1.75,0.062,0.065,mat.iron)
			Materials.beam(roof,base+Vector3(-3,0,side*1.75),base+Vector3(3,0,side*1.75),0.097,0.12,mat.iron)
		Materials.beam(roof,base+Vector3(-3,1.2,0),base+Vector3(3,1.2,0),0.08,0.11,mat.iron)
		for end in [-3.0,3.0]:
			_skylight_end(base+Vector3.RIGHT*end)
		P.solid_box(body,Vector3(6,0.085,3.5),base)


func _skylight_end(at: Vector3) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [Vector3(0,0,-1.75),Vector3(0,1.2,0),Vector3(0,0,1.75),
			Vector3(0,0,-1.75),Vector3(0,0,1.75),Vector3(0,1.2,0)]:
		mesh.add_vertex(vertex)
	mesh.generate_normals()
	P.piece(roof,mesh.commit(),at,mat.glass)


func _build_tower() -> void:
	tower = preload("res://heist_central/central_tower.gd").new()
	add_child(tower)
	tower.build(mat,structure,body)


static func label(parent: Node3D,value: String,at: Vector3,scale_px: float,color: Color) -> void:
	var sign := Label3D.new()
	sign.text = value
	sign.font_size = 56
	sign.pixel_size = scale_px
	sign.modulate = color
	sign.outline_size = 0
	parent.add_child(sign)
	sign.position = at


func _alarm_fixtures() -> void:
	var lens := P.material("#982627")
	for at in [Vector3(5.8,2.77,8.0),Vector3(5.8,2.77,19.5),Vector3(27.5,2.77,8.0),
			Vector3(27.5,2.77,19.5),Vector3(10.0,-2.16,2.27),Vector3(20.3,-1.95,6.1),Vector3(28.7,-1.89,13.4)]:
		P.cylinder(self,0.12,0.063,at-Vector3.UP*0.10,mat.iron)
		P.ellipsoid(self,Vector3(0.103,0.122,0.105),at,lens)
		var blink := OmniLight3D.new()
		blink.light_color = Color("#ff3028")
		blink.light_energy = 1.32
		blink.omni_range = 5.2
		blink.distance_fade_enabled = true
		blink.distance_fade_begin = 20.0
		add_child(blink)
		blink.position = at+Vector3.BACK*0.16
		blink.hide()
		alarm_nodes.append(blink)


func set_alarm_lights(enabled: bool) -> void:
	for light in alarm_nodes:
		light.visible = enabled
	if is_instance_valid(interior):
		for child in interior.find_children("*","OmniLight3D",true,false):
			if not child.has_meta("day_energy"):
				child.set_meta("day_energy",child.light_energy)
			child.light_energy = float(child.get_meta("day_energy"))*(0.45 if enabled else 1.0)


func set_open(opened: bool) -> void:
	portal.position.y = 6.5 if opened else 2.0


func set_detailed(enabled: bool) -> void:
	if enabled==is_instance_valid(interior):
		return
	if enabled:
		interior = preload("res://heist_central/central_rooms.gd").new()
		add_child(interior)
		interior.build(mat)
		Materials.retexture(interior)
	else:
		remove_child(interior)
		interior.queue_free()
		interior = null


func display_time(minutes: float) -> void:
	tower.show_time(minutes)


func cutaway(active: bool) -> void:
	roof.visible = not active
	south.visible = not active
	west.visible = not active
	portal.visible = not active
	structure.binders.visible = not active
	tower.west_wall.visible = not active
