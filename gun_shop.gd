extends Node3D
## Einrichtung von County Guns: Tresen mit Glasvitrine, Waffenwand, Schautische, Munitionsregale und eine
## Werkbank zum Lackieren. Der Verkäufer ist ein normaler Angestellter der Kasse (county_security.gd),
## er lässt sich also auch ausrauben oder töten. Ursprung: Boden vor dem Tresen, +z zeigt zur Ladentür.

const Props := preload("res://prop_mesh.gd")
const Weapons := preload("res://weapon_models.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Items := preload("res://item_models.gd")
const Merge := preload("res://static_merge.gd")
const Kit := preload("res://paint_kit.gd")
const RANGE := 60.0
const LAMP_HEIGHT := 3.75
## Abstand der Bretter an der Waffenwand.
const SHELF := 0.40
## Mitte des Tresens relativ zur Gebäudemitte.
const COUNTER := Vector3(0,0.09,-2.7)
const KEEPER := Vector3(0,0.10,-3.75)

var _stocked := false
var _body: StaticBody3D


func build(building: Node3D) -> void:
	building.set_meta("cashier_station",KEEPER)
	_body = StaticBody3D.new()
	add_child(_body)
	var look := Node3D.new()
	add_child(look)
	var wood := Props.material("#4c3324",0.0,0.75)
	var top := Props.material("#2a1d15",0.0,0.55)
	var steel := Props.material("#4b565b",0.35,0.5)
	var felt := Props.material("#29424b",0.0,0.95)
	var board := Props.material("#6b5136",0.0,0.9)
	var glass := Props.material("#a9d3dc")
	glass.albedo_color.a = 0.20
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	# Tresen, in der Mitte Glas mit Pistolen darin.
	_solid(look,Vector3(7.2,0.62,0.78),Vector3(0,0.31,0),wood)
	Props.solid_box(_body,Vector3(7.2,1.06,0.78),Vector3(0,0.53,0))
	for side in [-1,1]:
		Props.box(look,Vector3(1.5,0.40,0.78),Vector3(side*2.85,0.82,0),wood)
		_solid(look,Vector3(0.78,1.06,2.3),Vector3(side*3.6,0.53,-1.1),wood)
		Props.box(look,Vector3(0.86,0.06,2.4),Vector3(side*3.6,1.08,-1.1),top)
	Props.box(look,Vector3(7.3,0.06,0.86),Vector3(0,1.08,0),top)
	Props.box(look,Vector3(4.2,0.03,0.66),Vector3(0,0.64,0),felt)
	var pane := Props.box(self,Vector3(4.2,0.38,0.02),Vector3(0,0.85,0.38),glass)
	pane.visibility_range_end = 40.0
	for i in 5:
		Props.box(look,Vector3(0.05,0.40,0.05),Vector3(-2.1+i*1.05,0.84,0.38),steel)
	# Kasse und Klingel.
	Props.box(look,Vector3(0.44,0.13,0.36),Vector3(1.9,1.18,-0.05),steel)
	Props.box(look,Vector3(0.40,0.26,0.08),Vector3(1.9,1.36,0.0),Props.material("#1f2a2e"))
	Props.cylinder(look,0.05,0.05,Vector3(-1.3,1.13,0.18),Props.material("#dca737",0.45,0.3))
	# Waffenwand.
	var back := -2.95
	# In der Mitte bleibt die Hintertür frei (county_building.gd, _build_rear_wall).
	for side in [-1,1]:
		Props.box(look,Vector3(3.9,2.95,0.08),Vector3(side*3.05,1.95,back),board)
		for row in 7:
			Props.box(look,Vector3(3.8,0.03,0.16),Vector3(side*3.05,0.66+row*SHELF,back+0.08),top)
	# Deckenleuchten.
	var glow := Props.material("#f4ead6")
	glow.emission_enabled = true
	glow.emission = Color("#ffe9c8")
	glow.emission_energy_multiplier = 1.4
	for side in [-1,1]:
		for z: float in [-1.0,4.2]:
			Props.box(look,Vector3(2.6,0.05,0.34),Vector3(side*3.9,LAMP_HEIGHT,z),glow)
			Props.box(look,Vector3(2.7,0.05,0.44),Vector3(side*3.9,LAMP_HEIGHT+0.05,z),steel)
	var sign := Label3D.new()
	sign.text = "COUNTY GUNS"
	sign.font_size = 84
	sign.pixel_size = 0.0055
	sign.outline_size = 12
	sign.modulate = Color("#ffb780")
	sign.outline_modulate = Color("#51230c")
	sign.position = Vector3(0,3.42,back+0.10)
	sign.visibility_range_end = 45.0
	add_child(sign)
	# Schautische mit Glashaube.
	for side in [-1,1]:
		_solid(look,Vector3(2.6,0.78,1.15),Vector3(side*3.9,0.39,3.2),wood)
		Props.box(look,Vector3(2.5,0.03,1.05),Vector3(side*3.9,0.80,3.2),felt)
		Props.solid_box(_body,Vector3(2.6,0.45,1.15),Vector3(side*3.9,1.0,3.2))
		var hood := Props.box(self,Vector3(2.56,0.36,1.10),Vector3(side*3.9,0.99,3.2),glass)
		hood.visibility_range_end = 40.0
		# Regale unter den Fenstern: Munition, Westen, Kisten.
		_solid(look,Vector3(0.55,1.0,5.6),Vector3(side*7.45,0.50,1.3),steel)
		for i in 9:
			var tint: String = ["#b3382c","#d9b23c","#2f5d3c","#23467a","#c9c0a8"][(i*2+side+1)%5]
			for level in 2:
				Props.box(look,Vector3(0.36,0.20,0.40),Vector3(side*7.36,1.12+level*0.21,-1.1+i*0.58),Props.material(tint))
	# Teppich zur Tür.
	Props.box(look,Vector3(2.2,0.012,5.2),Vector3(0,0.008,3.6),Props.material("#5a2a22",0.0,0.98))
	# Werkbank zum Lackieren.
	var bench := Vector3(6.2,0,-2.2)
	_solid(look,Vector3(2.3,0.92,0.85),bench+Vector3.UP*0.46,board)
	Props.box(look,Vector3(2.4,0.06,0.92),bench+Vector3.UP*0.95,top)
	for i in 8:
		var can := bench+Vector3(-0.98+i*0.17,1.09,-0.26)
		Props.cylinder(look,0.055,0.20,can,Props.material(Kit.SWATCHES[(i*4+7)%Kit.SWATCHES.size()]))
		Props.cylinder(look,0.022,0.04,can+Vector3.UP*0.12,steel)
	Props.box(look,Vector3(0.22,0.16,0.20),bench+Vector3(0.78,1.05,0.05),steel)
	Props.box(look,Vector3(0.7,0.015,0.42),bench+Vector3(0.05,0.985,0.12),Props.material("#d8d2c4"))
	var hint := Label3D.new()
	hint.text = "LACKIEREN"
	hint.font_size = 44
	hint.pixel_size = 0.004
	hint.modulate = Color("#25c2c7")
	hint.position = bench+Vector3(0,1.75,-0.35)
	hint.visibility_range_end = 25.0
	add_child(hint)
	Props.area(self,Vector3(2.4,0.9,1.1),bench+Vector3.UP*1.2,&"gun_paint")
	Props.area(self,Vector3(5.6,1.3,1.1),Vector3(0,1.15,0),&"gun_shop")
	Merge.merge(look)
	_cap(look)


func _solid(look: Node3D, size: Vector3, at: Vector3, surface: Material) -> void:
	Props.box(look,size,at,surface)
	Props.solid_box(_body,size,at)


func _cap(root: Node3D) -> void:
	for part: GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 75.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Die Waffen kommen erst in den Laden, wenn jemand in die Nähe kommt, alle zusammen als ein Mesh.
func _process(_delta: float) -> void:
	if _stocked or Engine.get_process_frames()%20!=0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(global_position)<RANGE*RANGE:
		stock()


func stock() -> void:
	_stocked = true
	set_process(false)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long: Array = Catalog.WEAPONS.keys().filter(func(id): return not Catalog.COLLECTORS.has(id) and Catalog.weapon(id).style not in [&"pistol",&"revolver"])
	for i in long.size():
		var row: int = i/4
		var at := Vector3([-4.0,-2.05,2.05,4.0][i%4]-0.50,0.82+row*SHELF,-2.80)
		_append(tool,long[i],Transform3D(Basis(Vector3.UP,-PI*0.5),at+Vector3(0.35,0,0)))
	var short: Array = [&"pistol",&"compact_pistol",&"heavy_pistol",&"double_revolver",&"single_revolver",&"machine_pistol",&"glock_auto",&"deagle",&"flare_pistol"]
	for i in short.size():
		_append(tool,short[i],Transform3D(Basis(Vector3.UP,0.5)*Basis(Vector3.BACK,PI*0.5),Vector3(-2.10+i*0.52,0.70,0.10)))
		for side in [-1,1]:
			if i<4:
				_append(tool,short[(i+side+1)%short.size()],Transform3D(Basis(Vector3.UP,-0.5+i*0.3)*Basis(Vector3.BACK,PI*0.5),Vector3(side*3.9-0.9+i*0.6,0.85,3.25)))
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.metallic = 0.25
	skin.roughness = 0.5
	var goods := MeshInstance3D.new()
	goods.mesh = tool.commit()
	goods.material_override = skin
	goods.visibility_range_end = 45.0
	goods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(goods)


func _append(tool: SurfaceTool, id: StringName, pose: Transform3D) -> void:
	const Traffic := preload("res://county_road_traffic.gd")
	var stand := Node3D.new()
	add_child(stand)
	Weapons.build(stand,id)
	for part: MeshInstance3D in stand.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or not part.material_override is BaseMaterial3D:
			continue
		Traffic._append_colored(tool,part.mesh,0,pose*(stand.global_transform.affine_inverse()*part.global_transform),part.material_override)
	stand.free()
