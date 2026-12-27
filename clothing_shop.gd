extends Node3D
## Einrichtung von County Clothing: Tresen mit Schneider, Kleiderstangen, Schuhwand, Hutregal, Schaufensterpuppen,
## Umkleide mit Spiegel und Uhrenvitrine. Der Schneider ist ein normaler Angestellter der Kasse
## (county_security.gd). Ursprung: Boden vor dem Tresen, +z zeigt zur Ladentür.

const Props := preload("res://prop_mesh.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Items := preload("res://item_models.gd")
const Merge := preload("res://static_merge.gd")
const Traffic := preload("res://county_road_traffic.gd")
const Crew := preload("res://crew_model.gd")
const RANGE := 60.0
const COUNTER := Vector3(0,0.09,-2.7)
const KEEPER := Vector3(0,0.10,-3.75)
const DOLLS := [
	{&"shirt":&"white_suit",&"pants":&"white_pants",&"shoes":&"dress_shoes",&"headwear":&"fedora",&"eyewear":&"aviators",&"watch":&"watch_rolax_gold"},
	{&"shirt":&"leather_jacket",&"pants":&"dark_jeans",&"shoes":&"black_boots",&"headwear":&"cowboy_hat"},
	{&"shirt":&"pink_hoodie",&"pants":&"light_jeans",&"shoes":&"white_sneakers",&"headwear":&"black_cap",&"eyewear":&"heart_glasses"},
	{&"shirt":&"flannel_shirt",&"pants":&"cargo_pants",&"shoes":&"work_boots",&"headwear":&"beanie"}]

var _stocked := false
var _body: StaticBody3D


func build(building: Node3D) -> void:
	building.set_meta("cashier_station",KEEPER)
	_body = StaticBody3D.new()
	add_child(_body)
	var look := Node3D.new()
	add_child(look)
	var wood := Props.material("#5b3b4d",0.0,0.75)
	var pale := Props.material("#e6dccb",0.0,0.85)
	var top := Props.material("#2c1c26",0.0,0.45)
	var brass := Props.material("#c99b4a",0.6,0.35)
	var glass := Props.material("#a9d3dc")
	glass.albedo_color.a = 0.20
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	# Tresen, rechts eine Vitrine für Uhren und Brillen.
	_solid(look,Vector3(4.8,1.02,0.78),Vector3(0,0.51,0),wood)
	Props.box(look,Vector3(4.95,0.06,0.88),Vector3(0,1.05,0),top)
	for i in 6:
		Props.box(look,Vector3(0.05,0.88,0.03),Vector3(-2.1+i*0.84,0.50,0.40),brass)
	Props.box(look,Vector3(0.44,0.13,0.36),Vector3(1.7,1.15,-0.05),Props.material("#4b565b",0.35,0.5))
	Props.box(look,Vector3(0.40,0.26,0.08),Vector3(1.7,1.33,0.0),Props.material("#1f2a2e"))
	Props.box(look,Vector3(1.5,0.02,0.52),Vector3(-1.3,1.09,0),Props.material("#23303a",0.0,0.95))
	var hood := Props.box(self,Vector3(1.54,0.20,0.56),Vector3(-1.3,1.19,0),glass)
	hood.visibility_range_end = 40.0
	# Rückwand: Fächer mit gefalteter Ware, in der Mitte bleibt die Hintertür frei.
	for side in [-1,1]:
		Props.box(look,Vector3(3.6,2.5,0.30),Vector3(side*3.05,1.35,-3.02),pale)
		for row in 4:
			Props.box(look,Vector3(3.6,0.04,0.34),Vector3(side*3.05,0.42+row*0.60,-2.72),wood)
			for i in 6:
				var tint: String = ["#1d2942","#8b2f2a","#e9e6dd","#5b6440","#7d8389","#c9a03a","#3f5f86","#e0559a"][(i*3+row*5+side+1)%8]
				var tall := 0.10+float((i+row*2)%4)*0.045
				Props.box(look,Vector3(0.40,tall,0.26),Vector3(side*3.05-1.45+i*0.58,0.44+row*0.60+tall*0.5,-2.72),Props.material(tint))
	# Schuhwand links, Hutregal rechts.
	for side in [-1,1]:
		_solid(look,Vector3(0.40,0.40,5.0),Vector3(side*7.45,0.20,1.2),wood)
		for row in 3:
			Props.box(look,Vector3(0.38,0.04,5.0),Vector3(side*7.45,0.80+row*0.52,1.2),wood)
		for edge in [-1,1]:
			Props.box(look,Vector3(0.40,2.1,0.06),Vector3(side*7.45,1.05,1.2+edge*2.5),wood)
	# Umkleide mit Vorhang hinten links, Spiegel hinten rechts.
	var booth := Vector3(-6.3,0,-2.55)
	for edge in [-1,1]:
		_solid(look,Vector3(0.08,2.3,1.5),booth+Vector3(edge*0.80,1.15,0),pale)
	Props.cylinder(look,0.025,1.6,booth+Vector3(0,2.18,0.74),brass).rotation.z = PI*0.5
	for i in 9:
		Props.box(look,Vector3(0.075,2.0,0.06),booth+Vector3(-0.70+i*0.085,1.12,0.74+(i%2)*0.04),Props.material("#7a1f33" if i%2 else "#912840"))
	var mirror := Vector3(6.3,0,-2.75)
	_solid(look,Vector3(1.35,2.3,0.12),mirror+Vector3(0,1.18,0),brass)
	var shine := Props.material("#cfdde2",0.95,0.05)
	Props.box(look,Vector3(1.20,2.14,0.02),mirror+Vector3(0,1.18,0.07),shine)
	Props.cylinder(look,0.75,0.12,mirror+Vector3(0,0.06,1.0),top)
	Props.area(self,Vector3(1.4,2.0,0.5),mirror+Vector3(0,1.2,0.15),&"clothing_mirror")
	# Kleiderstangen.
	for side in [-1,1]:
		for z: float in [1.0,3.1]:
			var rack := Vector3(side*3.9,0,z)
			for edge in [-1,1]:
				Props.box(look,Vector3(0.05,1.50,0.05),rack+Vector3(edge*1.15,0.75,0),brass)
				Props.box(look,Vector3(0.07,0.05,0.60),rack+Vector3(edge*1.15,0.03,0),brass)
			Props.box(look,Vector3(2.36,0.05,0.05),rack+Vector3(0,1.50,0),brass)
			Props.solid_box(_body,Vector3(2.4,1.5,0.5),rack+Vector3(0,0.75,0))
			for i in 13:
				var tint: String = ["#1d1e21","#8b2f2a","#3f5f86","#e9e6dd","#5b6440","#1f3f7a","#5a3a24","#e0559a","#7d8389"][(i*4+int(z)+side*2+3)%9]
				var at := rack+Vector3(-1.0+i*0.167,0,0)
				Props.box(look,Vector3(0.012,0.012,0.36),at+Vector3(0,1.44,0),top)
				var cloth := Props.material(tint)
				Props.box(look,Vector3(0.075,0.62,0.44),at+Vector3(0,1.11,0),cloth)
				for arm in [-1,1]:
					Props.box(look,Vector3(0.07,0.42,0.11),at+Vector3(0,1.17,arm*0.26),cloth)
	# Podeste der Puppen, Teppich.
	for i in DOLLS.size():
		var stand := _doll_at(i)
		Props.cylinder(look,0.46,0.12,stand+Vector3.UP*0.06,top)
		Props.solid_box(_body,Vector3(0.55,1.9,0.45),stand+Vector3.UP*0.95)
	Props.box(look,Vector3(2.4,0.012,6.0),Vector3(0,0.008,3.6),Props.material("#7a1f33",0.0,0.98))
	var glow := Props.material("#f4ead6")
	glow.emission_enabled = true
	glow.emission = Color("#ffe9c8")
	glow.emission_energy_multiplier = 1.4
	for side in [-1,1]:
		for z: float in [-1.0,4.2]:
			Props.box(look,Vector3(2.6,0.05,0.34),Vector3(side*3.9,3.75,z),glow)
			Props.box(look,Vector3(2.7,0.05,0.44),Vector3(side*3.9,3.80,z),brass)
	_label("COUNTY CLOTHING",84,Vector3(0,3.42,-2.84),Color("#ffb3d1"))
	_label("UMKLEIDE",40,booth+Vector3(0,2.45,0.76),Color("#ffd9a0"))
	_label("ANPROBE & FÄRBEN",40,mirror+Vector3(0,2.52,0.08),Color("#ffd9a0"))
	Props.area(self,Vector3(4.9,1.3,1.1),Vector3(0,1.15,0),&"clothing_shop")
	Merge.merge(look)
	for part: GeometryInstance3D in look.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 75.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _doll_at(index: int) -> Vector3:
	return Vector3([-6.0,-4.2,4.2,6.0][index],0,6.6)


func _label(text: String, size: int, at: Vector3, tint: Color) -> void:
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = size
	sign.pixel_size = 0.0055 if size>50 else 0.004
	sign.outline_size = 12
	sign.modulate = tint
	sign.outline_modulate = Color("#3a1526")
	sign.position = at
	sign.visibility_range_end = 45.0
	add_child(sign)


func _solid(look: Node3D, size: Vector3, at: Vector3, surface: Material) -> void:
	Props.box(look,size,at,surface)
	Props.solid_box(_body,size,at)


## Schuhe, Hüte, Uhren und Puppen kommen erst, wenn jemand in die Nähe kommt, alle zusammen als ein Mesh.
func _process(_delta: float) -> void:
	if _stocked or Engine.get_process_frames()%20!=7:
		return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(global_position)<RANGE*RANGE:
		stock()


func stock() -> void:
	_stocked = true
	set_process(false)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoes := Outfits.list(&"shoes").slice(1)
	for i in 21:
		var row := i/7
		_item(tool,shoes[(i*5+row)%shoes.size()],Transform3D(Basis(Vector3.UP,PI*0.5),Vector3(-7.45,0.84+row*0.52,-0.95+(i%7)*0.72)))
	var hats := Outfits.list(&"headwear").filter(func(id): return Outfits.item(id).has("form"))
	for i in 18:
		var row := i/6
		_item(tool,hats[(i*3+row)%hats.size()],Transform3D(Basis(Vector3.UP,PI*0.5),Vector3(7.45,0.84+row*0.52,-0.85+(i%6)*0.82)))
	var watches := Outfits.list(&"watch").slice(1)
	for i in 6:
		_item(tool,watches[i],Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.8),Vector3(-1.90+i*0.24,1.16,0.02)))
	for i in DOLLS.size():
		var doll := Crew.new()
		doll.defer_texture = true
		doll.textured = false
		add_child(doll)
		doll.build(Color("#cfc6b8"),false,"",{"skin":0,"hair":0})
		doll.set_outfit(DOLLS[i])
		_bake(tool,doll,Transform3D(Basis(Vector3.UP,PI),_doll_at(i)+Vector3.UP*0.96))
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.75
	var goods := MeshInstance3D.new()
	goods.mesh = tool.commit()
	goods.material_override = skin
	goods.visibility_range_end = 45.0
	goods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(goods)


func _item(tool: SurfaceTool, id: StringName, pose: Transform3D) -> void:
	var stand := Node3D.new()
	add_child(stand)
	Items.build(stand,id)
	_bake(tool,stand,pose)


func _bake(tool: SurfaceTool, stand: Node3D, pose: Transform3D) -> void:
	for part: MeshInstance3D in stand.find_children("*","MeshInstance3D",true,false):
		if part.is_visible_in_tree() and part.mesh and part.material_override is BaseMaterial3D:
			Traffic._append_colored(tool,part.mesh,0,pose*(stand.global_transform.affine_inverse()*part.global_transform),part.material_override)
	stand.free()
