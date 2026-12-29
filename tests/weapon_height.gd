extends SceneTree
## Ungezielt bleibt jede Waffe unter der Linie im Bild, gezielt sitzt sie vor dem Auge. BILDER=Ordner macht Fotos.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func top(rig: Node) -> float:
	var best := -9.0
	for holder in [rig._geometry,rig._twin_geometry if is_instance_valid(rig._twin) else null]:
		if not holder: continue
		for mesh: MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
			if mesh.mesh==null or not mesh.is_visible_in_tree(): continue
			for at in mesh.mesh.get_faces():
				var p: Vector3 = mesh.global_transform*at
				if p.z< -0.06: best = maxf(best,p.y/-p.z/tan(deg_to_rad(rig.VIEWMODEL_FOV*0.5)))
	return 0.5-best*0.5
func run() -> void:
	var Catalog := preload("res://weapon_catalog.gd")
	RenderingServer.set_default_clear_color(Color("#8fb0b8"))
	var rig = preload("res://first_person_rig.gd").new()
	root.add_child(rig); await process_frame
	for id: StringName in Catalog.WEAPONS:
		rig.set_weapon(id); rig.set_parts(Catalog.factory_parts(id)); rig.set_equipped(true)
		for i in 40: rig.update_view(1.0/60.0,true,0.0,true)
		await process_frame
		var high := top(rig)
		var grip: float = rig._right.position.y/-rig._right.position.z/tan(deg_to_rad(rig.VIEWMODEL_FOV*0.5))
		check(high>=0.588,"%s: Oberkante bei %.0f %% der Bildhöhe, Hand bei %.0f %%, gesenkt %s" % [id,high*100.0,50.0-grip*50.0,rig._low])
		if OS.get_environment("BILDER")!="":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("BILDER")+"/w_%s.png" % id)
		for i in 60: rig.update_view(1.0/60.0,true,0.0,true,false,true)
		if not Catalog.weapon(id).get("mounted",false) and id not in Catalog.PAIRS: check(top(rig)<0.56,"%s: gezielt vor dem Auge (%.0f %%)" % [id,top(rig)*100.0])
		for i in 40: rig.update_view(1.0/60.0,true,0.0,true)
	print("failures: ",failures); quit(failures)
