extends Node3D

const Layout := preload("res://heist_central/central_layout.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Props := preload("res://prop_mesh.gd")
const Models := preload("res://heist_central/blender_models.gd")
const X := "heist_exterior"
var barriers := StaticBody3D.new()
var decoration := Node3D.new()
var lights: Array[SpotLight3D] = []
var gates := {}
## Gesprengte Tore (Weg E): Flügel weg, kein Kollisionskörper mehr.
var blown := {}
var weak: Array[Node3D] = []
var clock: Node
var steel := Props.material("#2f3336")
var stone := Props.material("#8b8a84")
var mesh_material := StandardMaterial3D.new()


func build(game_clock: Node) -> void:
	clock = game_clock
	add_child(barriers)
	add_child(decoration)
	_make_mesh_material()
	for inset in [0.0,3.0]:
		var bounds := Layout.SITE.grow(-float(inset))
		for z in [bounds.position.y,bounds.end.y]:
			var openings := [] if z==bounds.position.y else [[Layout.MAIN_GATE.x,10.0],[Layout.SERVICE_GATE.x,8.0]]
			var start := bounds.position.x
			for opening in openings:
				_fence(Vector2(start,z),Vector2(opening[0]-opening[1]*0.5,z))
				start = opening[0]+opening[1]*0.5
			_fence(Vector2(start,z),Vector2(bounds.end.x,z))
		var x := bounds.position.x
		_fence(Vector2(x,bounds.position.y),Vector2(x,Layout.WEAK_Z-1.48))
		_fence(Vector2(x,Layout.WEAK_Z+1.48),Vector2(x,bounds.end.y))
		_fence(Vector2(bounds.end.x,bounds.position.y),Vector2(bounds.end.x,bounds.end.y))
		_add_weak_panel(x)
	for gate in [[Layout.MAIN_GATE,10.0,"main"],[Layout.SERVICE_GATE,8.0,"service"]]:
		gates[gate[2]] = [_gate(gate[0],gate[1]),_gate(gate[0]+Vector2(0,-3),gate[1])]
	for x in [Layout.SITE.position.x+5.0,Layout.SITE.end.x-5.0]:
		for z in [Layout.SITE.position.y+5.0,Layout.SITE.end.y-5.0]:
			_tower(Layout.point(Vector2(x,z)))
	_courtyard()
	_service_yards()
	_approach()
	Materials.compact(decoration,1400.0)
	Materials.retexture(self)
	preload("res://static_merge.gd").merge(decoration,[],48.0)
	preload("res://static_merge.gd").merge(barriers,[],48.0)


func _make_mesh_material() -> void:
	var image := Image.create(32,32,false,Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var wire := posmod(x+y,32)<4 or posmod(x-y,32)<4
			image.set_pixel(x,y,Color("#9aa3a6") if wire else Color.TRANSPARENT)
	mesh_material.albedo_texture = ImageTexture.create_from_image(image)
	mesh_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mesh_material.alpha_scissor_threshold = 0.45
	mesh_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_material.uv1_scale = Vector3(1,1,1)


func _fence(a: Vector2,b: Vector2) -> void:
	var length := a.distance_to(b)
	var along_x := absf(a.x-b.x)>0.1
	var center := Layout.point((a+b)*0.5)
	var size := Vector3(length,3.6,0.06) if along_x else Vector3(0.06,3.6,length)
	Props.solid_box(barriers,size,center+Vector3.UP*1.8)
	Props.box(decoration,Vector3(size.x,0.3,size.z).max(Vector3(0.22,0.3,0.22)),center+Vector3.UP*0.15,stone)
	var sections := ceili(length/3.0)
	var panel := QuadMesh.new()
	panel.size = Vector2(length,3.3)
	var surface := mesh_material.duplicate() as StandardMaterial3D
	surface.uv1_scale = Vector3(length/0.085,3.3/0.085,1)
	var fabric := Props.piece(decoration,panel,center+Vector3.UP*1.95,surface)
	fabric.rotation.y = 0.0 if along_x else PI*0.5
	fabric.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(sections+1):
		var at := Layout.point(a.lerp(b,float(i)/sections))
		Props.box(decoration,Vector3(0.12,3.6,0.12),at+Vector3.UP*1.8,steel)
		var across := Vector3.BACK if along_x else Vector3.RIGHT
		for side in [-1,1]:
			Materials.beam(decoration,at+Vector3.UP*3.48,at+Vector3.UP*3.94+across*0.46*side,0.070,0.074,steel)
	for row in 3:
		for side in [-1,1]:
			var offset: float = (0.18+row*0.12)*side
			var wire_size := Vector3(length,0.027,0.027) if along_x else Vector3(0.027,0.027,length)
			Props.box(decoration,wire_size,center+Vector3(0 if along_x else offset,3.60+row*0.13,offset if along_x else 0),steel)


func _add_weak_panel(x: float) -> void:
	var panel := StaticBody3D.new()
	add_child(panel)
	panel.position = Layout.point(Vector2(x,Layout.WEAK_Z))
	Props.solid_box(panel,Vector3(0.083,3.59,2.96),Vector3.UP*1.80)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.96,3.30)
	var material := mesh_material.duplicate() as StandardMaterial3D
	material.uv1_scale = Vector3(34.8,38.8,1.0)
	var cloth := Props.piece(panel,mesh,Vector3.UP*1.95,material)
	cloth.rotation.y = PI*0.5-0.05
	Props.box(panel,Vector3(0.22,0.3,2.96),Vector3.UP*0.15,stone)
	Props.box(panel,Vector3(0.028,0.053,2.98),Vector3.UP*3.59,steel).rotation.x = 0.09
	weak.append(panel)


func open_weak(index: int,opened: bool) -> void:
	var panel := weak[index] as StaticBody3D
	panel.visible = not opened
	panel.collision_layer = 0 if opened else 1


func _gate(at: Vector2,width: float) -> Node3D:
	var gate := Node3D.new()
	add_child(gate)
	gate.position = Layout.point(at)
	var body := StaticBody3D.new()
	gate.add_child(body)
	Props.solid_box(body,Vector3(width,3.6,0.18),Vector3.UP*1.8)
	for x in range(ceili(width/0.24)+1):
		Props.box(gate,Vector3(0.07,3.6,0.07),Vector3(-width*0.5+minf(x*0.24,width),1.8,0),steel)
	for y in [0.22,1.8,3.48]:
		Props.box(gate,Vector3(width,0.09,0.16),Vector3(0,y,0),steel)
	Materials.compact(gate,1400.0)
	return gate


func set_gate(id: String, opened: bool) -> void:
	var start: float = Layout.MAIN_GATE.x if id=="main" else Layout.SERVICE_GATE.x
	for gate: Node3D in gates[id]:
		gate.position.x = start+(10.4 if opened else 0.0)


## Tor bleibt nach der Sprengung weg (auch für spät beitretende Spieler und nach Szenenwechseln).
func set_blown(id: String, value: bool) -> void:
	if bool(blown.get(id,false))==value:
		return
	blown[id] = value
	for gate: Node3D in gates[id]:
		gate.visible = not value
		for body in gate.find_children("*","StaticBody3D",false,false):
			(body as StaticBody3D).collision_layer = 0 if value else 1


## Sprengung „Glockenschlag“: Lichtblitz, Rauchpilz, beide Flügel zerreißen in Trümmer, die über
## den Hof fliegen. Rein optisch und lokal auf jedem Rechner; die Trümmer verschwinden nach 25 s.
func blast_gate(id: String) -> void:
	if not gates.has(id):
		return
	var center: Vector3 = Layout.point((Layout.MAIN_GATE if id=="main" else Layout.SERVICE_GATE)+Vector2(0,-1.5),1.6)
	var effect := Node3D.new()
	add_child(effect)
	effect.global_position = center
	var flash := OmniLight3D.new()
	flash.light_color = Color("#ffcf8a")
	flash.light_energy = 14.0
	flash.omni_range = 28.0
	effect.add_child(flash)
	var fire := CPUParticles3D.new()
	fire.amount = 90
	fire.lifetime = 0.7
	fire.one_shot = true
	fire.explosiveness = 0.95
	fire.direction = Vector3.UP
	fire.spread = 180.0
	fire.initial_velocity_min = 7.0
	fire.initial_velocity_max = 16.0
	fire.gravity = Vector3(0,-6,0)
	fire.scale_amount_min = 0.25
	fire.scale_amount_max = 0.7
	var spark := SphereMesh.new()
	spark.radius = 0.12
	spark.height = 0.24
	spark.radial_segments = 6
	spark.rings = 3
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("#ffb54a")
	spark.material = hot
	fire.mesh = spark
	effect.add_child(fire)
	fire.emitting = true
	var smoke := CPUParticles3D.new()
	smoke.amount = 46
	smoke.lifetime = 4.5
	smoke.one_shot = true
	smoke.explosiveness = 0.85
	smoke.direction = Vector3.UP
	smoke.spread = 70.0
	smoke.initial_velocity_min = 1.5
	smoke.initial_velocity_max = 4.5
	smoke.gravity = Vector3(0,0.6,0)
	smoke.damping_min = 1.2
	smoke.damping_max = 2.0
	smoke.scale_amount_min = 1.6
	smoke.scale_amount_max = 3.4
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 8
	puff.rings = 4
	var grey := StandardMaterial3D.new()
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.albedo_color = Color(0.22,0.21,0.2,0.55)
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = grey
	smoke.mesh = puff
	effect.add_child(smoke)
	smoke.emitting = true
	var fade := effect.create_tween()
	fade.tween_property(flash,"light_energy",0.0,0.45).set_ease(Tween.EASE_OUT)
	# Trümmer: jeder Flügel zerfällt in Gitterstücke und Querriegel.
	var pieces := 0
	for gate: Node3D in gates[id]:
		var origin := gate.global_position
		for k in 7:
			var piece := RigidBody3D.new()
			piece.collision_layer = 0
			piece.collision_mask = 1
			piece.mass = 18.0
			add_child(piece)
			var width := randf_range(0.9,1.8)
			var height := randf_range(0.5,1.6)
			piece.global_position = origin+Vector3(randf_range(-4.2,4.2),randf_range(0.6,3.0),0)
			Props.box(piece,Vector3(width,height,0.08),Vector3.ZERO,steel)
			for bar in 3:
				Props.box(piece,Vector3(0.06,height,0.06),Vector3(-width*0.4+bar*width*0.4,0,0),steel)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(width,height,0.1)
			shape.shape = box
			piece.add_child(shape)
			var away := (piece.global_position-center).normalized()+Vector3(0,0.55,-0.9)
			piece.linear_velocity = away.normalized()*randf_range(8.0,17.0)
			piece.angular_velocity = Vector3(randf_range(-9,9),randf_range(-9,9),randf_range(-9,9))
			get_tree().create_timer(25.0).timeout.connect(piece.queue_free)
			pieces += 1
	get_tree().create_timer(6.0).timeout.connect(effect.queue_free)
	set_blown(id,true)


func _tower(at: Vector3) -> void:
	if Models.slot(decoration,X,"Wachturm",Transform3D(Basis(),at)):
		_tower_light(at)
		return
	for x in [-1.25,1.25]:
		for z in [-1.25,1.25]:
			Props.box(decoration,Vector3(0.24,9,0.24),at+Vector3(x,4.5,z),steel)
	for y in [7.6,9.0,10.1]:
		Props.box(decoration,Vector3(3.2,0.17,3.2),at+Vector3.UP*float(y),steel)
	var sheet := Props.material("#596167")
	for side in [-1,1]:
		Props.box(decoration,Vector3(3.0,0.98,0.13),at+Vector3(0,8.15,side*1.45),sheet)
		Props.box(decoration,Vector3(0.13,0.98,3.0),at+Vector3(side*1.45,8.15,0),sheet)
	for y in [0.25,2.6,5.0]:
		for z in [-1.25,1.25]:
			Materials.beam(decoration,at+Vector3(-1.25,y,z),at+Vector3(1.25,y+2.35,z),0.065,0.085,steel)
	for x in [-0.29,0.29]:
		Materials.beam(decoration,at+Vector3(x,0.20,1.39),at+Vector3(x,7.77,1.39),0.041,0.044,steel)
	for i in 23:
		Props.box(decoration,Vector3(0.62,0.045,0.044),at+Vector3(0,0.26+i*0.325,1.39),steel)
	Props.box(decoration,Vector3(0.58,0.47,0.58),at+Vector3(0,9.43,0.98),sheet)
	_tower_light(at)


func _tower_light(at: Vector3) -> void:
	var light := SpotLight3D.new()
	add_child(light)
	light.position = at+Vector3.UP*9.6
	light.light_color = Color("#ffe4b1")
	light.spot_range = 80
	light.spot_angle = 14
	lights.append(light)


func _courtyard() -> void:
	var paving := Materials.finish(Color("#77736b"),4)
	var hedge := Props.material("#3a5e34")
	Props.box(decoration,Vector3(50,0.13,42),Layout.point(Vector2(-515,-569),0.061),paving)
	for x in [-529.5,-500.5]:
		for z in [-580.5,-558.5]:
			var bed := Layout.point(Vector2(x,z),0.10)
			Props.box(decoration,Vector3(13.5,0.145,8.4),bed,stone)
			Props.box(decoration,Vector3(13.06,0.10,7.92),bed+Vector3.UP*0.093,Props.material("#5d713d"))
			for dx in [-6.43,6.43]:
				Props.box(decoration,Vector3(0.38,0.43,7.92),bed+Vector3(dx,0.23,0),hedge)
			for dz in [-3.88,3.88]:
				Props.box(decoration,Vector3(13.0,0.43,0.35),bed+Vector3(0,0.23,dz),hedge)
	for z in [-587,-576,-565,-554]:
		Props.box(decoration,Vector3(4.0,0.046,10.72),Layout.point(Vector2(-515,z),0.152),Materials.finish(Color("#a89a7b"),3))
	var fountain := Layout.point(Vector2(-515,-568.5),0.18)
	Props.solid_box(barriers,Vector3(5.5,0.57,5.5),fountain+Vector3.UP*0.26)
	if not Models.slot(decoration,X,"Brunnen",Transform3D(Basis(),fountain-Vector3.UP*0.06)):
		_fountain_boxes(fountain)
	for x in [-5.0,5.0]:
		var pole := Layout.point(Vector2(-515+x,-585.5))
		if Models.slot(decoration,X,"Fahnenmast",Transform3D(Basis(),pole)):
			continue
		Props.cylinder(decoration,0.055,7,pole+Vector3.UP*3.5,steel)
		Props.box(decoration,Vector3(1.7,1.1,0.04),pole+Vector3(0.85,6.1,0),Props.material("#7a2a22"))
	_courtyard_rest(hedge)


func _fountain_boxes(fountain: Vector3) -> void:
	Props.cylinder(decoration,3.50,0.53,fountain+Vector3.UP*0.18,stone)
	Props.cylinder(decoration,3.58,0.11,fountain+Vector3.UP*0.42,Props.material("#b9a88d"))
	Props.cylinder(decoration,3.29,0.060,fountain+Vector3.UP*0.462,Props.material("#668c92",0.30,0.15))
	Props.cylinder(decoration,0.88,0.23,fountain+Vector3.UP*0.62,stone)
	for height in [1.16,2.10]:
		var form := Props.taper(decoration,0.69,0.16,0.99,1.0,fountain+Vector3.UP*float(height),stone)
		if height<1.6:
			form.rotation.z = PI
	Props.cylinder(decoration,0.77,0.12,fountain+Vector3.UP*2.64,stone)


func _courtyard_rest(hedge: StandardMaterial3D) -> void:
	for z in [-585.7,-570.2,-554.6]:
		for x in [-522.15,-507.85]:
			_lantern(Layout.point(Vector2(x,z)))
	# Formhecken: dunkler Kern, hellere, gewölbte Krone (statt glatter dunkler Balken).
	var leaves := Props.material("#4f7a3c")
	var leaves_light := Props.material("#628f47")
	for x in [-554,-527,-500,-473]:
		var at := Layout.point(Vector2(x,-640),0.62)
		Props.box(decoration,Vector3(21.6,1.24,1.3),at,hedge)
		Props.box(decoration,Vector3(21.9,0.5,1.6),at+Vector3.UP*0.42,leaves)
		for i in 12:
			var bump := at+Vector3(-10.1+i*1.84,0.72,0)
			Props.ellipsoid(decoration,Vector3(1.05,0.32,0.82),bump,leaves_light if i%2==0 else leaves)
	var north := Layout.point(Vector2(-531,-629),0.06)
	Props.box(decoration,Vector3(29,0.12,3.2),north,Materials.finish(Color("#988b73"),4))
	for x in [-539,-521]:
		var seat := Layout.point(Vector2(x,-629))
		Props.box(decoration,Vector3(2.35,0.095,0.49),seat+Vector3.UP*0.46,Props.material("#7a4a2c"))
		Props.box(decoration,Vector3(2.35,0.18,0.085),seat+Vector3(0,0.77,-0.21),Props.material("#5b2f24"))
		for dx in [-0.89,0.89]:
			Props.box(decoration,Vector3(0.12,0.42,0.41),seat+Vector3(dx,0.21,0),steel)
	Props.cylinder(decoration,0.73,0.055,Layout.point(Vector2(-546,-630),0.14),steel)
	var booth := Layout.point(Vector2(-619,-533))
	Props.solid_box(barriers,Vector3(3.15,2.75,3.15),booth+Vector3.UP*1.375)
	if not Models.slot(decoration,X,"Pfoertnerhaus",Transform3D(Basis(),booth)):
		_booth_boxes(booth)
	_courtyard_sign()


func _booth_boxes(booth: Vector3) -> void:
	var glass := Props.material("#9ab5bd",0.2,0.17)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.32
	Props.box(decoration,Vector3(3.2,0.20,3.2),booth+Vector3.UP*0.10,stone)
	for side in [-1,1]:
		for x in [-1.53,1.53]:
			Props.box(decoration,Vector3(0.16,2.71,0.16),booth+Vector3(x,1.43,side*1.53),stone)
		for y in [0.63,2.40]:
			Props.box(decoration,Vector3(3.2,0.76,0.19),booth+Vector3(0,y,side*1.53),stone)
			Props.box(decoration,Vector3(0.19,0.76,3.2),booth+Vector3(side*1.53,y,0),stone)
		Props.box(decoration,Vector3(3.0,0.92,0.054),booth+Vector3(0,1.54,side*1.53),glass)
		Props.box(decoration,Vector3(0.054,0.92,3.0),booth+Vector3(side*1.53,1.54,0),glass)
	Props.box(decoration,Vector3(4.0,0.24,4.0),booth+Vector3.UP*2.78,steel)
	Props.box(decoration,Vector3(1.40,0.04,0.81),booth+Vector3(0,0.91,0.49),Props.material("#7a4a2c"))
	Props.box(decoration,Vector3(0.36,0.31,0.30),booth+Vector3(-0.49,1.12,0.51),steel)
	Props.box(decoration,Vector3(0.27,0.19,0.036),booth+Vector3(-0.49,1.15,0.339),Props.material("#65879a"))


func _courtyard_sign() -> void:
	var sign := Label3D.new()
	sign.text = "Zentralamt für Statistik\nZufahrt nur mit Genehmigung"
	sign.font_size = 56
	sign.pixel_size = 0.008
	var sign_position := Layout.point(Vector2(-638,-515),2.1)
	Props.box(decoration,Vector3(6.6,1.4,0.12),sign_position,Props.material("#234333"))
	for x in [-2.4,2.4]:
		Props.box(decoration,Vector3(0.11,2.1,0.11),sign_position+Vector3(x,-1,0),steel)
	add_child(sign)
	sign.position = sign_position+Vector3.FORWARD*-0.08



func _service_yards() -> void:
	var asphalt := Props.material("#555758")
	var painted := Props.material("#e6dccb")
	var bodywork := Props.material("#292d31",0.48,0.27)
	var window := Props.material("#40515a",0.4,0.12)
	var rubber := Props.material("#232426")
	var pallet := Props.material("#84624a")
	var container := Props.material("#445447")
	var base := Layout.point(Vector2(-600,-551))
	Props.box(decoration,Vector3(32,0.12,18),base+Vector3.UP*0.04,asphalt)
	for i in 9:
		Props.box(decoration,Vector3(0.10,0.012,5.6),base+Vector3((i-4.0)*3.2,0.108,-4.8),painted)
	for bay in [0,3,6]:
		var at := base+Vector3((bay-3.5)*3.2,0.09,-4.8)
		Props.box(decoration,Vector3(2.0,0.62,4.7),at+Vector3.UP*0.54,bodywork)
		Props.box(decoration,Vector3(1.78,0.51,2.4),at+Vector3(0,1.10,0.19),window)
		Props.box(decoration,Vector3(1.84,0.07,2.48),at+Vector3(0,1.38,0.19),bodywork)
		Props.solid_box(barriers,Vector3(2.0,1.25,4.7),at+Vector3.UP*0.67)
		for x in [-0.95,0.95]:
			for z in [-1.46,1.46]:
				Props.cylinder(decoration,0.35,0.24,at+Vector3(x,0.37,z),rubber).rotation.z = PI*0.5
			Props.box(decoration,Vector3(0.41,0.14,0.1),at+Vector3(x*0.8,0.55,-2.36),painted)
	var loading := Layout.point(Vector2(-487.5,-597))
	Props.box(decoration,Vector3(19,0.14,18),loading+Vector3.UP*0.055,asphalt)
	for x in [-9.0,-6.8]:
		Props.box(decoration,Vector3(1.65,0.94,1.07),loading+Vector3(x,0.57,-6.3),container)
		Props.box(decoration,Vector3(1.72,0.12,1.13),loading+Vector3(x,1.09,-6.3),steel)
	for i in 4:
		for slat in 5:
			Props.box(decoration,Vector3(1.25,0.09,0.18),loading+Vector3(-1.5+i*1.65,0.22,-6.8+slat*0.22),pallet)
	var frame := Layout.point(Vector2(-490.5,-599.4))
	Props.box(decoration,Vector3(1.09,0.66,1.48),frame+Vector3.UP*0.38,Props.material("#cf9a34"))
	Props.box(decoration,Vector3(0.98,0.10,1.28),frame+Vector3.UP*1.53,steel)
	for x in [-0.44,0.44]:
		Props.box(decoration,Vector3(0.05,1.1,0.055),frame+Vector3(x,1.0,0.51),steel)
		Props.box(decoration,Vector3(0.095,0.052,0.85),frame+Vector3(x,0.15,-0.75),steel)
		for z in [-0.45,0.5]:
			Props.cylinder(decoration,0.208,0.13,frame+Vector3(x,0.23,z),rubber).rotation.z = PI*0.5
	for i in 6:
		Props.box(decoration,Vector3(0.07,0.012,0.82),loading+Vector3(2.0+i*0.29,0.139,2.1),painted).rotation.y = -0.5


func _approach() -> void:
	var land: Node3D = get_parent().world.get_node("Landscape")
	_paved(land,Layout.SERVICE+[Layout.SERVICE_GATE+Vector2(0,-6)],7.2)
	_paved(land,Layout.ACCESS.slice(Layout.ACCESS.size()-3),8.0)
	var points: Array = Layout.ACCESS
	var white := Props.material("#e8e2c8")
	var red := Props.material("#a93a34")
	for i in points.size()-1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i+1]
		var along := a.direction_to(b)
		var side := along.orthogonal()
		var count := maxi(1,ceili(a.distance_to(b)/25))
		for j in count:
			for direction in [-1,1]:
				var at: Vector2 = a.lerp(b,(j+0.5)/count)+side*7.9*direction
				var post := Vector3(at.x,land._ground_y(at.x,at.y),at.y)
				Props.box(decoration,Vector3(0.11,0.94,0.14),post+Vector3.UP*0.47,white)
				Props.box(decoration,Vector3(0.115,0.16,0.148),post+Vector3.UP*0.72,steel)
				Props.box(decoration,Vector3(0.071,0.037,0.151),post+Vector3.UP*0.76,red)
	var turn := Vector2(-744,-366)
	var at := Vector3(turn.x,land._ground_y(turn.x,turn.y),turn.y)
	Props.box(decoration,Vector3(5.3,1.10,0.12),at+Vector3.UP*1.99,Props.material("#234333"))
	for x in [-1.94,1.94]:
		Props.box(decoration,Vector3(0.09,2.31,0.10),at+Vector3(x,1.15,0),steel)
	var label := Label3D.new()
	label.text = "Zentralamt für Statistik\nZufahrt nur mit Genehmigung"
	label.font_size = 56
	label.pixel_size = 0.0061
	add_child(label)
	label.position = at+Vector3(0,1.99,0.072)


## Fahrbahn aus kurzen Platten, die der Geländehöhe folgen – deckt das Gras über der Zufahrt ab.
func _paved(land: Node3D,points: Array,width: float) -> void:
	var asphalt := Props.material("#55524c",0.0,0.95)
	var edge := Props.material("#d8d2bc")
	for i in points.size()-1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i+1]
		var pieces := maxi(1,ceili(a.distance_to(b)/4.0))
		for j in pieces:
			var p0 := a.lerp(b,float(j)/pieces)
			var p1 := a.lerp(b,float(j+1)/pieces)
			var y0: float = land._ground_y(p0.x,p0.y)+0.13
			var y1: float = land._ground_y(p1.x,p1.y)+0.13
			var start := Vector3(p0.x,y0,p0.y)
			var finish := Vector3(p1.x,y1,p1.y)
			var slab := Props.box(decoration,Vector3(width,0.08,start.distance_to(finish)+0.35),(start+finish)*0.5,asphalt)
			slab.look_at_from_position((start+finish)*0.5,finish,Vector3.UP)
			for side in [-1,1]:
				var line := Props.box(decoration,Vector3(0.18,0.085,start.distance_to(finish)+0.35),Vector3.ZERO,edge)
				line.transform = slab.transform*Transform3D(Basis(),Vector3(side*(width*0.5-0.35),0.004,0))


func _lantern(at: Vector3) -> void:
	if Models.slot(decoration,X,"Laterne",Transform3D(Basis(),at)):
		_lantern_light(at)
		return
	var warm := Props.material("#ffd9a0")
	warm.emission_enabled = true
	warm.emission = Color("#ffd9a0")
	warm.emission_energy_multiplier = 0.36
	Props.cylinder(decoration,0.075,3.8,at+Vector3.UP*1.90,steel)
	Props.box(decoration,Vector3(0.24,0.34,0.24),at+Vector3.UP*3.86,warm)
	Props.taper(decoration,0.05,0.22,0.23,1.0,at+Vector3.UP*4.12,steel)
	_lantern_light(at)


func _lantern_light(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.omni_range = 9.0
	light.light_energy = 2.2
	light.light_color = Color("#ffd9a0")
	light.add_to_group("county_night_light")
	light.hide()
	add_child(light)
	light.position = at+Vector3.UP*3.8


func update_lights(seconds: float) -> void:
	for i in lights.size():
		var light := lights[i]
		var phase := seconds*TAU/21.0+i*1.7
		var view := get_viewport().get_camera_3d()
		var nearby := view!=null and view.global_position.distance_squared_to(light.global_position)<110.0*110.0
		light.visible = nearby and clock.night and (i!=0 or fposmod(seconds,9.0)>=3.0 and fposmod(seconds,0.23)>0.025)
		light.rotation = Vector3(-0.3+0.12*sin(2.0*phase),i*PI*0.5+0.58*sin(phase),0.0)
