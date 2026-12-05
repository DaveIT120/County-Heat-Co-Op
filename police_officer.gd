extends StaticBody3D

const Crew := preload("res://crew_model.gd")
const Props := preload("res://prop_mesh.gd")

@export var primary_weapon: StringName = &"light_carbine"
@export var sidearm: StringName = &"pistol"
var model: Crew


func _ready() -> void:
	Props.solid_box(self, Vector3(0.52, 1.77, 0.39), Vector3(0, 0.89, 0))
	model = Crew.new()
	add_child(model)
	model.position.y = 0.875
	model.build(Color("#354b66"), true)
	model.set_outfit({&"vest": &"patrol_vest"})
	model.holster_sidearm(sidearm)
	var label := Label3D.new()
	label.text = "COUNTY POLICE"
	label.font_size = 34
	label.pixel_size = 0.0021
	label.outline_size = 5
	label.position.y = 1.98
	label.rotation.y = PI
	add_child(label)


func _process(delta: float) -> void:
	model.animate(delta, Vector2.ZERO, true, -0.37, 0.0, 0.0, 1, 0.0, primary_weapon)
