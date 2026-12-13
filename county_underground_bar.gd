extends Node3D

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const TOP := Vector3(0,3.8,14)
const BOTTOM := Vector3(0,0,5.4)
const ROOM_DOOR := Vector3(0,0,3.9)
var building: Node3D
var world: Node3D
var outside: Vector3
var _entry: Area3D
var _exit: Area3D
var _door: Node3D
var _camera := Camera3D.new()
var _fade := ColorRect.new()
var _rider: Node3D
var _time := 0.0
var _going_in := false
var _step := -1


func build(host: Node3D) -> void:
	world = host
	for site in world.city.buildings:
		if site.get_meta("kind","")=="house" and site.global_position.distance_to(Vector3.ZERO)>240.0:
			building = site
			break
	if not building:
		return
	global_position = Vector3(building.global_position.x,-7.2,building.global_position.z)
	building.set_meta("underground_bar",true)
	building.profile.title = "Verlassenes Haus"
	var entry: Node3D = building.front_door
	outside = entry.to_global(Vector3(0,1.0,1.5))
	var old_wood := Props.material("#66564c")
	for i in 3:
		var plank := Props.box(entry,Vector3(1.70,0.12,0.055),Vector3(0,0.52+i*0.52,0.19),old_wood)
		plank.rotation.z = -0.07 if i%2==0 else 0.07
	_entry = Props.area(building,Vector3(1.7,2.1,0.26),building.to_local(entry.to_global(Vector3(0,1.1,0.34))),&"bar_enter")
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color("#392333")
	var wood := Props.material("#392224")
	var brick := Props.material("#4a263d")
	var brass := Props.material("#b18149")
	_solid(Vector3(18,0.4,11),Vector3(0,-0.2,-1),wood)
	_solid(Vector3(18,0.4,11),Vector3(0,3.9,-1),shell)
	_solid(Vector3(18,4,0.35),Vector3(0,1.9,-6.5),brick)
	for side in [-1,1]:
		_solid(Vector3(0.35,4,11),Vector3(side*9,1.9,-1),brick)
		_solid(Vector3(8,4,0.35),Vector3(side*5,1.9,4.5),brick)
		_solid(Vector3(0.25,4,9.7),Vector3(side*1.12,2.3,9.3),brick)
	_solid(Vector3(2.4,0.32,10),Vector3(0,5.3,9.4),shell)
	_solid(Vector3(2.4,2.3,0.32),Vector3(0,4.2,14.4),brick)
	_solid(Vector3(2.4,0.21,1.2),Vector3(0,TOP.y-0.1,14.0),wood)
	for index in 22:
		var t := float(index)/21.0
		_solid(Vector3(2.06,0.23,0.44),BOTTOM.lerp(TOP,t)-Vector3.UP*0.115,wood)
	_door = Props.pivot(self,Vector3(-0.88,0,4.46))
	Props.box(_door,Vector3(1.75,2.43,0.14),Vector3(0.88,1.22,0),wood)
	Props.box(_door,Vector3(0.07,0.10,0.17),Vector3(1.59,1.08,-0.08),brass)
	_exit = Props.area(self,Vector3(1.8,2.15,0.22),Vector3(0,1.1,4.28),&"bar_exit")
	for i in 12:
		for j in 6:
			var color := Props.material("#c5b7a3" if (i+j)%2==0 else "#232027")
			Props.box(self,Vector3(1.0,0.04,1.0),Vector3(float(i)-5.5,0.01,float(j)-3.5),color)
	_solid(Vector3(8.7,1.12,0.82),Vector3(0,0.56,-4.06),wood)
	var red := Props.material("#751f42")
	for i in 8:
		var x := float(i)*1.05-3.66
		Props.cylinder(self,0.16,0.69,Vector3(x,0.345,-3.0),brass)
		Props.cylinder(self,0.30,0.11,Vector3(x,0.74,-3.0),red)
		Props.box(self,Vector3(0.09,2.9,0.30),Vector3(x,1.48,-6.17),wood)
	for level in 3:
		Props.box(self,Vector3(8.3,0.11,0.46),Vector3(0,1.0+level*0.52,-6.14),wood)
		for i in 18:
			var bottle := Props.material(["#845289","#443b65","#688c75","#9b6047"][posmod(i*7+level,4)])
			Props.box(self,Vector3(0.12,0.22,0.11),Vector3(i*0.45-3.8,1.16+level*0.52,-6.04),bottle)
			Props.box(self,Vector3(0.05,0.08,0.05),Vector3(i*0.45-3.8,1.30+level*0.52,-6.04),bottle)
	for side in [-1,1]:
		for i in 3:
			var z := float(i)*2.5-2.0
			Props.box(self,Vector3(0.87,0.45,1.7),Vector3(side*7.9,0.23,z),red)
			Props.box(self,Vector3(0.20,0.73,1.70),Vector3(side*8.30,0.70,z),red)
			_solid(Vector3(0.9,0.12,1.04),Vector3(side*6.9,0.75,z),wood)
		_light(Vector3(side*3.1,2.5,-5.7),Color("#ff65ce"),4.5,8.0)
		_light(Vector3(side*5.9,2.7,1.8),Color("#ffa054"),1.85,9.0)
	_light(Vector3(0,2.5,8),Color("#b77c9d"),2.0,8.0)
	add_child(_camera)
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.hide()
	set_process(false)


func _solid(size: Vector3,at: Vector3,material: Material) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at
	Props.box(body,size,Vector3.ZERO,material)
	Props.solid_box(body,size,Vector3.ZERO)


func _light(at: Vector3,tint: Color,power: float,radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = power
	lamp.omni_range = radius
	add_child(lamp)
	lamp.position = at


func use(player: Node3D,enter: bool) -> void:
	var target := _entry if enter else _exit
	if not is_instance_valid(target) or is_instance_valid(_rider) or player.global_position.distance_to(target.global_position)>3.3:
		return
	_rider = player
	_going_in = enter
	_time = 0.0
	_step = -1
	_camera.global_transform = get_viewport().get_camera_3d().global_transform
	_camera.make_current()
	_rider.input_enabled = false
	world.set_train_view(true)
	_fade.color = Color.TRANSPARENT
	_fade.show()
	set_process(true)


func _process(delta: float) -> void:
	if not is_instance_valid(_rider):
		set_process(false)
		_fade.hide()
		world.set_train_view(false)
		return
	_time += delta
	var fade_in := smoothstep(0.0,0.45,_time)
	if _time<0.45:
		_fade.color = Color(0,0,0,fade_in)
		return
	const DURATION := 3.8
	var progress := clampf((_time-0.45)/(DURATION-0.45),0,1)
	var path := TOP.lerp(ROOM_DOOR,progress if _going_in else 1.0-progress)
	var stair_progress := clampf((path.z-BOTTOM.z)/(TOP.z-BOTTOM.z),0.0,1.0)
	path.y = lerpf(BOTTOM.y,TOP.y,stair_progress)
	var steps := progress*17.0
	if floori(steps)>_step:
		_step = floori(steps)
		Sounds.play_effect(self,&"walk",-13.0,randf_range(0.94,1.05))
	_door.rotation.y = -1.32*smoothstep(0.68,0.99,progress) if _going_in else -1.32*(1.0-smoothstep(0.0,0.24,progress))
	_camera.global_position = to_global(path+Vector3(sin(steps*PI)*0.019,1.61+sin(steps*TAU)*0.027,0))
	_camera.look_at(_camera.global_position+Vector3(0,-0.13,-1 if _going_in else 1))
	_fade.color = Color(0,0,0,1.0-smoothstep(0.45,0.78,_time)+smoothstep(DURATION-0.30,DURATION,_time))
	if _time<DURATION:
		return
	_rider.teleport_on_foot(to_global(Vector3(0,0.90,3.30)) if _going_in else outside)
	var player_camera: Camera3D = _rider.third_person_camera if _rider.third_person else _rider.camera
	player_camera.make_current()
	_rider.input_enabled = world._active_panel==null
	_rider = null
	_fade.hide()
	world.set_train_view(false)
	set_process(false)
