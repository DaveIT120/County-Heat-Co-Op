extends Node3D
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")


func build() -> void:
	var gold := P.material("#cfaa57",0.72,0.27)
	var base := P.material("#3f2921")
	var dial := P.material("#e9d8b1")
	P.box(self,Vector3(0.46,0.05,0.31),Vector3.UP*0.025,base)
	P.box(self,Vector3(0.43,0.032,0.28),Vector3.UP*0.064,gold)
	for x in [-0.16,0.16]:
		P.cylinder(self,0.033,0.32,Vector3(x,0.232,-0.09),gold)
	var ring := P.cylinder(self,0.155,0.096,Vector3(0,0.255,0),gold)
	ring.rotation.x = PI*0.5
	P.cylinder(self,0.128,0.021,Vector3(0,0.255,0.052),dial).rotation.x = PI*0.5
	for i in 12:
		var angle := i*TAU/12
		P.box(self,Vector3(0.014,0.021,0.008),Vector3(sin(angle)*0.105,0.255+cos(angle)*0.105,0.067),base).rotation.z = -angle
	Materials.beam(self,Vector3(0,0.255,0.073),Vector3(0.052,0.319,0.073),0.008,0.007,base)
	Materials.beam(self,Vector3(0,0.255,0.073),Vector3(0.005,0.211,0.073),0.011,0.009,base)
	P.cylinder(self,0.055,0.061,Vector3(0,0.448,-0.018),gold)
