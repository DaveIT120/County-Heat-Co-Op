extends Node3D
const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")

var boundary := StaticBody3D.new()


func build(mat: Materials, roof_collision: StaticBody3D) -> void:
	add_child(boundary)
	var veil := P.material("#d8ad67",0.15)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.albedo_color.a = 0.21
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var trim := P.material("#d0a050",0.45)
	trim.emission_enabled = true
	trim.emission = Color("#d0a050")
	var bounds := L.ROOF_ARENA
	for z in [bounds.position.y,bounds.end.y]:
		var at := Vector3(bounds.get_center().x,L.ROOF+2.35,z)
		Materials.solid(boundary,boundary,Vector3(bounds.size.x,4.7,0.07),at,veil)
		for height in [-2.26,2.26]:
			P.box(boundary,Vector3(bounds.size.x,0.035,0.09),at+Vector3.UP*height,trim)
	for x in [bounds.position.x,bounds.end.x]:
		var at := Vector3(x,L.ROOF+2.35,bounds.get_center().y)
		Materials.solid(boundary,boundary,Vector3(0.07,4.7,bounds.size.y),at,veil)
		for height in [-2.26,2.26]:
			P.box(boundary,Vector3(0.09,0.035,bounds.size.y),at+Vector3.UP*height,trim)
	for i in L.ROOF_COVER.size():
		var at: Vector2 = L.ROOF_COVER[i]
		var center := Vector3(at.x,L.ROOF+0.79,at.y)
		var width := 2.45 if i%2==0 else 1.9
		Materials.solid(self,roof_collision,Vector3(width,1.58,1.28),center,mat.rail)
		P.box(self,Vector3(width+0.14,0.13,1.43),center+Vector3.UP*0.78,mat.zinc)
		for slat in 6:
			P.box(self,Vector3(width-0.18,0.055,0.075),center+Vector3(0,-0.51+slat*0.19,0.66),mat.iron)
	for at in [Vector2(3.0,17.4),Vector2(13.0,25.9),Vector2(22.5,17.4),Vector2(33.7,25.6)]:
		var post := Vector3(at.x,L.ROOF,at.y)
		P.box(self,Vector3(0.10,2.4,0.10),post+Vector3.UP*1.2,mat.iron)
		P.box(self,Vector3(0.45,0.14,0.24),post+Vector3.UP*2.35,trim)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffdfae")
		lamp.light_energy = 1.18
		lamp.omni_range = 11.0
		add_child(lamp)
		lamp.position = post+Vector3.UP*2.24
	var hatch: Vector3 = L.ROOF_EXIT
	P.box(self,Vector3(1.70,0.22,1.55),hatch+Vector3.UP*0.11,mat.iron)
	P.box(self,Vector3(1.48,0.06,1.35),hatch+Vector3.UP*0.24,mat.zinc)
	P.box(self,Vector3(0.27,0.08,0.08),hatch+Vector3(0.44,0.31,0),trim)
	set_closed(false)


func set_closed(closed: bool) -> void:
	boundary.visible = closed
	boundary.collision_layer = 1 if closed else 0
