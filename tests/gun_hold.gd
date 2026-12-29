extends SceneTree
## Figuren mit allen Waffen: getragen, angelegt, beim Rennen. Mit Fenster: Bilder; ohne: prüft Griff und Richtung.
const Crew := preload("res://crew_model.gd")
const Catalog := preload("res://weapon_catalog.gd")
var fails := 0
var checked := 0


func _init() -> void: call_deferred("run")


func run() -> void:
	var stage := Node3D.new(); root.add_child(stage)
	var shots := "shots" in OS.get_cmdline_user_args()
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8,-0.6,0); stage.add_child(sun)
	var air := WorldEnvironment.new(); air.environment = Environment.new(); air.environment.background_mode = Environment.BG_COLOR; air.environment.background_color = Color("#a9b4ba"); air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; air.environment.ambient_light_color = Color.WHITE; air.environment.ambient_light_energy = 0.6; stage.add_child(air)
	var eye := Camera3D.new(); stage.add_child(eye); eye.fov = 26
	var guns: Array = Catalog.WEAPONS.keys()
	for mode in ["getragen","gezielt","hoch","rennen"]:
		var row := 0
		for part in range(0,guns.size(),9):
			var people := []
			for i in range(part,mini(part+9,guns.size())):
				var man := Crew.new(); stage.add_child(man); man.build(Color("#4a6b86")); man.position = Vector3((i-part)*1.25,0,0); man.rotation.y = -0.9; people.append(man)
				var kit: int = 1 | (Catalog.AIM_KIT if mode in ["gezielt","hoch"] else 0)
				var pitch := 0.45 if mode=="hoch" else 0.0
				for f in 60: man.animate(1.0/60.0,Vector2(0,-9.6) if mode=="rennen" else Vector2.ZERO,true,pitch,0.0,0.0,kit,0.0,guns[i])
				checked += 1
				var held: Node3D = man._held_pistol
				var fist: Vector3 = man._forearms[1].to_global(Crew.FIST)
				var gap := fist.distance_to(held.to_global(Crew.GRIP))
				var way := man.global_basis.orthonormalized().inverse()*(-held.global_basis.z.normalized())
				var roll := absf(held.global_basis.x.normalized().y)
				var bad := gap>0.01 or roll>0.05
				if mode in ["gezielt","hoch"]: bad = bad or absf(way.x)>0.03 or absf(asin(way.y)-pitch)>0.05
				if bad:
					fails += 1; print("FAIL ",mode," ",guns[i]," Griff ",snappedf(gap,0.001)," Richtung ",way.snappedf(0.01)," Rolle ",snappedf(roll,0.01))
			if shots:
				eye.position = Vector3(5.0,1.5,-13.0 if row<3 else -13.0); eye.look_at(Vector3(5.0,0.95,0))
				for f in 3: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().get_region(Rect2i(0,180,960,240)).save_png("/tmp/perf/h_%s_%d.png" % [mode,row])
			for man in people: man.free()
			row += 1
	print("gun_hold: ",checked," geprüft, ",fails," fehlgeschlagen")
	quit(1 if fails else 0)
