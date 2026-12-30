extends SceneTree
## Rendert die Bildchen fürs Aussehen-Menü nach textures/look_icons.png.
## godot --path . --rendering-driver opengl3 -s res://tools/make_look_icons.gd
const Crew := preload("res://crew_model.gd")
const Looks := preload("res://looks.gd")
func _initialize() -> void: run.call_deferred()
func run() -> void:
	root.size = Vector2i(256,256)
	var stage := Node3D.new(); root.add_child(stage)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#33424a"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.55; stage.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35,150,0); stage.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 24; stage.add_child(cam); cam.make_current()
	var list := Looks.order(); var rows := ceili(list.size()/float(Looks.COLUMNS))
	var sheet := Image.create(Looks.COLUMNS*Looks.ICON,rows*Looks.ICON,false,Image.FORMAT_RGBA8)
	for i in list.size():
		var name_of: String = list[i]; var a := {"cut":2,"beard":0,"boxers":3,"skin_c":"#d8a27a","hair_c":"#4a3020","hair2_c":"#c8323f","eyes_c":"#493529"}
		for field in Looks.FIELDS:
			for n in Looks.FIELDS[field][1].size():
				if Looks.FIELDS[field][1][n][1]==name_of: a[field] = n
		if name_of in Looks.HEADS: a = {"merchant":&"mix","cut":2,"sets":[name_of],"tints":{"skin":"#d8a27a","hair":"#4a3020","eyes":"#493529","gang":"#9c2a30","dark":"#4a1418"}}
		var m := Crew.new(); stage.add_child(m); m.build(Color("#d8a27a"),false,"",a); m.set_outfit({})
		if name_of.begins_with("iro_"): m.rotation.y = PI; cam.position = Vector3(0,0.24,-1.9); cam.look_at(Vector3(0,0.24,0))
		else:
			m.rotation.y = 0.45 if not name_of.begins_with("haar") else 0.7; cam.position = Vector3(0,0.63,-1.25); cam.look_at(Vector3(0,0.615,0))
		for k in 5: await process_frame
		var shot := root.get_texture().get_image(); shot.convert(Image.FORMAT_RGBA8); shot.resize(Looks.ICON,Looks.ICON,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot,Rect2i(0,0,Looks.ICON,Looks.ICON),Vector2i((i%Looks.COLUMNS)*Looks.ICON,int(i/Looks.COLUMNS)*Looks.ICON)); m.free()
	sheet.save_png("res://textures/look_icons.png"); print("icons ",list.size()); quit()
