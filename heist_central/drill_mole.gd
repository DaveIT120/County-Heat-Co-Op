extends Node3D
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Models := preload("res://heist_central/blender_models.gd")

var frame: Node3D
var bit: Node3D
var motor: Node3D
var cooling: Node3D
## Lüfterrad hinten am Motor (nur im Blender-Modell).
var fan: Node3D
var full := false
var functioning := false
var amber: MeshInstance3D
var pulse := 0.0


func build() -> void:
	var model := Models.instance("heist_drill")
	if model:
		add_child(model)
		frame = model.find_child("Frame",true,false) as Node3D
		motor = model.find_child("Motor",true,false) as Node3D
		bit = model.find_child("Bit",true,false) as Node3D
		cooling = model.find_child("Cooling",true,false) as Node3D
		fan = model.find_child("Fan",true,false) as Node3D
		amber = model.find_child("Lamp",true,false) as MeshInstance3D
		if frame and motor and bit and cooling and amber:
			update_parts(PackedStringArray(),false)
			return
		model.free()
	_build_boxes()


## Box-Variante des Maulwurfs (falls heist_drill.glb fehlt).
func _build_boxes() -> void:
	var steel := P.material("#5c6166",0.58,0.28)
	var red := P.material("#782824",0.18)
	var edge := P.material("#b08a3e",0.76,0.32)
	var hose := P.material("#303537",0.25)
	frame = P.pivot(self,Vector3.ZERO)
	for z in [-0.46,0.46]:
		P.box(frame,Vector3(1.38,0.086,0.10),Vector3(-0.45,0.12,z),steel)
		Materials.beam(frame,Vector3(-1.07,0.185,z),Vector3(-0.33,1.44,z),0.075,0.084,red)
		Materials.beam(frame,Vector3(-0.33,0.18,z),Vector3(-0.33,1.52,z),0.089,0.09,steel)
		P.ellipsoid(frame,Vector3(0.13,0.15,0.15),Vector3(-1.1,0.145,z),hose)
	for y in [0.19,1.29,1.54]:
		P.box(frame,Vector3(0.11,0.086,1.05),Vector3(-0.34,y,0),steel)
	motor = P.pivot(self,Vector3(-0.37,1.11,0.0))
	P.box(motor,Vector3(0.62,0.41,0.63),Vector3.ZERO,red)
	for z in [-0.284,0.284]:
		for i in 6:
			P.box(motor,Vector3(0.073,0.3,0.11),Vector3(-0.26+i*0.095,-0.01,z),steel)
	P.box(motor,Vector3(0.15,0.13,0.15),Vector3(-0.276,0.19,0.17),hose)
	amber = P.box(motor,Vector3(0.13,0.035,0.117),Vector3(-0.28,0.27,0.173),edge)
	bit = P.pivot(motor,Vector3(0.45,-0.02,0))
	P.cylinder(bit,0.125,0.45,Vector3.ZERO,steel).rotation.z = PI*0.5
	for i in 6:
		P.box(bit,Vector3(0.131,0.069,0.047),Vector3(-0.01,sin(i*TAU/6)*0.132,cos(i*TAU/6)*0.132),edge).rotation.x = i*TAU/6
	cooling = P.pivot(self,Vector3(-0.89,0.39,0.36))
	P.cylinder(cooling,0.21,0.48,Vector3.ZERO,steel)
	P.cylinder(cooling,0.16,0.11,Vector3.UP*0.26,edge)
	Materials.beam(cooling,Vector3.UP*0.29,Vector3(0.39,0.64,-0.24),0.058,0.061,hose)
	update_parts(PackedStringArray(),false)


func update_parts(parts: PackedStringArray,running: bool) -> void:
	frame.visible = "frame" in parts
	motor.visible = "motor" in parts
	cooling.visible = "cooling" in parts
	full = parts.size()==3
	functioning = full and running


func _process(delta: float) -> void:
	if functioning:
		bit.rotate_x(delta*38.0)
		if fan:
			fan.rotate_x(delta*24.0)
		pulse += delta*78.0
		motor.position.y = 1.11+sin(pulse)*0.006
	if full:
		amber.visible = functioning or fposmod(Time.get_ticks_msec()*0.001,0.86)<0.48
