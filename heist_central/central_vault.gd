extends Node3D
const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Interior := preload("res://heist_central/central_interior.gd")
const Models := preload("res://heist_central/blender_models.gd")

var mat: Materials
var hall: Interior
var body: StaticBody3D
var door: StaticBody3D
var gate: StaticBody3D
var amber: StandardMaterial3D
var dark_brick := P.material("#4a2e22")
var glass := P.material("#afc3c4",0.15,0.12)


func build(materials: Materials,geometry: Interior,collision: StaticBody3D) -> void:
	mat = materials
	hall = geometry
	body = collision
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.30
	amber = P.material("#ffd39a")
	amber.emission_enabled = true
	amber.emission = Color("#ffc276")
	amber.emission_energy_multiplier = 0.63
	_lobby()
	_corridor()
	_anteroom()
	_chamber()
	_escape_ramp()
	Materials.compact(self,90.0)


func _wall_x(x: float,z0: float,z1: float,height := 4.2) -> void:
	_wall(Vector3(x,L.CELLAR+height*0.5,(z0+z1)*0.5),Vector3(0.30,height,z1-z0))


func _wall_z(z: float,x0: float,x1: float,height := 4.2) -> void:
	_wall(Vector3((x0+x1)*0.5,L.CELLAR+height*0.5,z),Vector3(x1-x0,height,0.30))


func _wall(at: Vector3,size: Vector3) -> void:
	Materials.solid(self,body,size,at,mat.brick)
	var along_x := size.x>size.z
	for y in [-0.5,0.5]:
		var sill := Vector3(size.x,0.12,size.z)+Vector3(0.06,0.0,0.06)
		P.box(self,sill,at+Vector3.UP*(size.y*0.45*y*2.0),dark_brick)
	for near in [-1,1]:
		var offset: float = 0.16*near
		var grid := P.box(self,Vector3(size.x if along_x else 0.015,size.y,size.z if not along_x else 0.015),
			at+(Vector3.BACK*offset if along_x else Vector3.RIGHT*offset),mat.masonry)
		grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lobby() -> void:
	hall.deck(self,Rect2(0.66,0.43,7.49,7.57),L.CELLAR,mat.brick,0.28)
	_wall_x(0.66,0.43,8)
	_wall_z(0.43,0.66,8)
	_wall_z(8,0.66,8)
	_wall_x(8,0.43,2)
	_wall_x(8,5,8)
	hall.stair(self,Vector3(2.5,L.CELLAR,1.10),Vector3(2.5,0,6.6),2.72,27,false)
	# Kellerabgang als kleiner Einbau im Erdgeschoss: Wände rund um das Treppenauge, die Kellertür
	# sitzt in einer Zarge mit Sturz oben an der Treppe (statt frei zwischen zwei Geländern zu stehen).
	for x in [1.0,4.0]:
		Materials.solid(self,body,Vector3(0.15,3.55,6.12),Vector3(x,1.775,3.56),mat.putz)
		P.box(self,Vector3(0.19,0.14,6.16),Vector3(x,0.07,3.56),mat.rail)
	Materials.solid(self,body,Vector3(3.15,3.55,0.15),Vector3(2.5,1.775,0.5),mat.putz)
	Materials.solid(self,body,Vector3(3.15,1.41,0.24),Vector3(2.5,2.845,6.56),mat.putz)
	for x in [1.04,3.96]:
		P.box(self,Vector3(0.12,2.2,0.30),Vector3(x,1.1,6.56),mat.oak)
	P.box(self,Vector3(3.04,0.14,0.30),Vector3(2.5,2.21,6.56),mat.oak)
	var sign := Label3D.new()
	sign.text = "GEWÖLBE · KEIN ZUTRITT"
	sign.font_size = 44
	sign.pixel_size = 0.004
	sign.modulate = Color("#2b211b")
	sign.position = Vector3(2.5,2.62,6.69)
	add_child(sign)
	for x in [5.0,7.8]:
		Materials.solid(self,body,Vector3(0.13,0.99,2.4),Vector3(x,L.CELLAR+0.495,6.59),dark_brick)
		P.box(self,Vector3(0.056,1.46,2.4),Vector3(x,L.CELLAR+1.68,6.59),glass)
	Materials.solid(self,body,Vector3(2.8,0.96,0.12),Vector3(6.4,L.CELLAR+0.48,5.40),dark_brick)
	P.box(self,Vector3(2.8,1.50,0.06),Vector3(6.4,L.CELLAR+1.71,5.40),glass)
	P.box(self,Vector3(1.43,0.076,0.66),Vector3(6.4,L.CELLAR+0.78,6.15),mat.iron)
	P.box(self,Vector3(0.17,0.12,0.26),Vector3(5.96,L.CELLAR+0.89,6.18),mat.rail)
	_lamp(Vector3(7.7,L.CELLAR+2.55,3.8))
	_lamp(Vector3(4.5,L.CELLAR+2.55,7.78))


func _corridor() -> void:
	hall.deck(self,Rect2(8.15,2,13.85,3),L.CELLAR,mat.paving,0.28)
	_wall_z(2.0,8.0,22.0,2.55)
	_wall_z(5.0,8.0,18.75,2.55)
	_wall_z(5.0,21.8,22.0,2.55)
	_wall_x(22.0,2.0,5.0,2.55)
	for i in 12:
		var theta := (i+0.5)*PI/12
		var angle := theta-PI*0.5
		var at := Vector3(15,L.CELLAR+2.49+sin(theta)*1.48,3.5+cos(theta)*1.48)
		var vault := P.box(self,Vector3(14.03,0.22,0.39),at,mat.brick)
		vault.rotation.x = angle
		P.solid_box(body,Vector3(14.0,0.22,0.39),at).rotation.x = angle
		for x in [8.14,10.8,13.5,16.3,19.1,21.9]:
			P.box(self,Vector3(0.115,0.24,0.40),Vector3(x,at.y-0.02,at.z),dark_brick).rotation.x = angle
	for x in [9.6,12.6,15.6,18.6,21.55]:
		_lamp(Vector3(x,L.CELLAR+2.34,2.16))


func _anteroom() -> void:
	hall.deck(self,Rect2(18,5,12,10),L.CELLAR,mat.brick,0.32)
	_wall_x(18,5,15)
	_wall_z(5.0,22.0,30.0)
	_wall_z(5.0,18.0,18.74)
	_wall_z(15,18,26)
	_wall_z(15,29,30)
	_wall_x(30.0,5,8.18)
	_wall_x(30.0,11.82,15)
	Materials.solid(self,body,Vector3(0.32,0.53,3.64),Vector3(30,L.CELLAR+3.965,10),mat.brick)
	hall.deck(self,Rect2(18,5,12,10),L.CELLAR+4.25,mat.brick,0.22)
	for x in [19.9,25.9]:
		P.cylinder(self,0.27,4.0,Vector3(x,L.CELLAR+2,12.77),dark_brick)
		for y in [0.15,3.78]:
			P.box(self,Vector3(0.74,0.18,0.74),Vector3(x,L.CELLAR+y,12.77),mat.trim)
		P.solid_box(body,Vector3(0.55,4,0.55),Vector3(x,L.CELLAR+2,12.77))
	for side in [0,1]:
		var rack := P.pivot(self,Vector3(18.37,L.CELLAR,11.4) if side==0 else Vector3(23.0,L.CELLAR,14.61))
		rack.rotation.y = PI*0.5 if side==0 else PI
		P.box(rack,Vector3(4.6,2.47,0.55),Vector3.UP*1.235,mat.iron)
		for row in 6:
			for col in 10:
				var at := Vector3((col-4.5)*0.446,0.22+row*0.38,0.30)
				P.box(rack,Vector3(0.427,0.352,0.055),at,mat.rail)
				P.box(rack,Vector3(0.095,0.048,0.015),at+Vector3(0,0.093,0.034),mat.bronze)
				P.box(rack,Vector3(0.11,0.025,0.038),at+Vector3(0,-0.062,0.052),mat.bronze)
	for x in [25.72,28.22]:
		P.box(self,Vector3(0.04,0.009,1.40),Vector3(x,L.CELLAR+0.01,10),mat.trim)
	for z in [9.30,10.70]:
		P.box(self,Vector3(2.54,0.009,0.038),Vector3(26.97,L.CELLAR+0.01,z),mat.trim)
	for z in [5.22,14.83]:
		_lamp(Vector3(22.25,L.CELLAR+2.87,z))
		_lamp(Vector3(27.5,L.CELLAR+2.87,z))
	_vault_door()


func _vault_door() -> void:
	door = StaticBody3D.new()
	door.set_meta("keep_live",true)
	add_child(door)
	door.position = Vector3(29.72,L.CELLAR+1.81,10)
	var model := Models.part("heist_vault_door","Tresortuer")
	if model:
		door.add_child(model)
	else:
		_vault_door_boxes()
	P.solid_box(door,Vector3(0.83,3.62,3.62),Vector3.ZERO)
	Materials.beam(self,Vector3(30.0,L.CELLAR+1.81,10.0),Vector3(30.0,L.CELLAR+4.15,10.0),0.19,0.15,mat.bronze)
	var spot := SpotLight3D.new()
	spot.light_color = Color("#ffd7a3")
	spot.light_energy = 2.45
	spot.spot_range = 10.0
	spot.spot_angle = 33.0
	add_child(spot)
	spot.position = Vector3(25.0,L.CELLAR+3.86,8.15)
	spot.look_at(to_global(door.position))


## Box-Variante der Kranich-Tür (falls heist_vault_door.glb fehlt).
func _vault_door_boxes() -> void:
	for ring in [[1.82,0.90,0.0,mat.iron],[1.77,0.13,-0.49,mat.bronze],[1.61,0.086,-0.574,mat.iron],
			[0.43,0.082,-0.638,mat.bronze],[0.352,0.11,-0.696,mat.trim]]:
		P.cylinder(door,ring[0],ring[1],Vector3(ring[2],0,0),ring[3]).rotation.z = PI*0.5
	for i in 12:
		var angle := i*TAU/12
		var point := Vector3(-0.54,cos(angle)*1.63,sin(angle)*1.63)
		P.box(door,Vector3(0.21,0.175,0.16),point,mat.bronze).rotation.x = angle
		var bolt := Vector3(0.36,cos(angle)*1.74,sin(angle)*1.74)
		P.cylinder(door,0.087,0.26,bolt,mat.bronze).rotation.z = PI*0.5
	for i in 6:
		var angle := i*TAU/6
		var handle := Vector3(-0.76,cos(angle)*0.48,sin(angle)*0.48)
		Materials.beam(door,Vector3(-0.76,0,0),handle,0.055,0.055,mat.iron)


func _chamber() -> void:
	hall.deck(self,Rect2(30,7,5.9,6),L.CELLAR,mat.brick,0.25)
	hall.deck(self,Rect2(30,7,5.9,6),L.CELLAR+3.89,mat.brick,0.22)
	var center := Vector3(33,L.CELLAR,10)
	for i in 14:
		var angle := i*TAU/14
		var axis := Vector3.BACK.rotated(Vector3.UP,angle)
		if axis.x<-0.79:
			continue
		var p := center+axis*2.92+Vector3.UP*1.78
		P.box(self,Vector3(1.40,3.56,0.27),p,mat.brick).rotation.y = angle
		P.solid_box(body,Vector3(1.40,3.56,0.27),p).rotation.y = angle
		if i%2==0:
			P.box(self,Vector3(0.061,1.22,0.051),p-axis*0.151+Vector3.UP*0.15,amber).rotation.y = angle
	P.cylinder(self,0.66,1.06,center+Vector3.UP*0.53,mat.trim)
	P.cylinder(self,0.71,0.11,center+Vector3.UP*1.07,mat.bronze)
	P.ellipsoid(self,Vector3(0.46,0.57,0.46),center+Vector3.UP*1.49,glass)
	Materials.light(self,center+Vector3.UP*2.31,Color("#ffc765"),1.7,4.0)


func _escape_ramp() -> void:
	hall.deck(self,Rect2(26,15,3,11.13),L.CELLAR,mat.brick,0.24)
	_wall_x(26,15.0,25.8)
	_wall_x(29,15.0,22.2)
	_wall_z(25.9,26.0,29.0)
	# Fluchttreppe zum Rolltor: geschlossener Schacht (Ziegelwände bis unter den Erdgeschossboden),
	# oben ein ebener Absatz vor dem Tor statt der letzten Stufe direkt am Rolltor, Wandlampen.
	hall.stair(self,Vector3(28.8,L.CELLAR,24),Vector3(34.7,0,24),3.3,26,false)
	hall.deck(self,Rect2(34.6,22.35,1.4,3.3),0.0,mat.brick,0.24)
	for z in [22.20,25.80]:
		_wall_z(z,29.0,36.0,4.6)
		Materials.beam(self,Vector3(29,L.CELLAR+0.95,z+(0.2 if z<24 else -0.2)),Vector3(34.7,0.95,z+(0.2 if z<24 else -0.2)),0.06,0.07,mat.iron)
	_wall_x(36.12,22.2,25.8,4.6)
	for x in [30.4,33.2]:
		var y := lerpf(L.CELLAR,0.0,(x-28.8)/5.9)+1.9
		_lamp(Vector3(x,y,22.38))
	Materials.light(self,Vector3(35.3,2.2,24),Color("#ffd9a0"),0.9,4.5)
	gate = StaticBody3D.new()
	gate.set_meta("keep_live",true)
	add_child(gate)
	gate.position = Vector3(35.93,0,24)
	Materials.solid(gate,gate,Vector3(0.14,2.4,3.28),Vector3.UP*1.2,mat.iron)
	for row in 12:
		P.box(gate,Vector3(0.175,0.036,3.30),Vector3(0,row*0.19+0.17,0),mat.rail)


func _lamp(at: Vector3) -> void:
	if Models.slot(self,"heist_interior","Wandlampe",Transform3D(Basis(),at)):
		Materials.light(self,at+Vector3(0,0.05,0.32),Color("#ffc180"),0.84,5.1)
		return
	P.box(self,Vector3(0.23,0.30,0.115),at,mat.iron)
	P.box(self,Vector3(0.17,0.12,0.28),at+Vector3(0,-0.093,0.07),mat.bronze)
	P.ellipsoid(self,Vector3(0.103,0.149,0.105),at+Vector3(0,0.05,0.127),amber)
	for x in [-0.084,0.084]:
		Materials.beam(self,at+Vector3(x,-0.085,0.195),at+Vector3(x,0.214,0.195),0.015,0.018,mat.iron)
	Materials.light(self,at+Vector3(0,0.05,0.32),Color("#ffc180"),0.84,5.1)


func set_open(opened: bool) -> void:
	door.position.z = 13.88 if opened else 10.0
	# Nur bis knapp über die Öffnung hochfahren: Weiter oben schaute das Tor im Fenster darüber heraus.
	gate.position.y = 2.3 if opened else 0.0
