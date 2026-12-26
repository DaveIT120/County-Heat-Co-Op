extends SceneTree
## Arme der Ich-Ansicht: nie ineinander, Ellbogen vorhanden, Hände an der Waffe – für alle Waffen und Bewegungen.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	var Catalog := preload("res://weapon_catalog.gd")
	var rig = preload("res://first_person_rig.gd").new()
	root.add_child(rig)
	await process_frame
	var closest := {}
	var steepest := {}
	for style in [0,2]:
		rig.set_shirt({},Color.RED,style)
		for id: StringName in Catalog.WEAPONS:
			rig.set_weapon(id); rig.set_parts(Catalog.factory_parts(id)); rig.set_equipped(true)
			for mode in ["hip","aim","run","inspect","reload","reload_shell","pickup","custom"]:
				if mode in ["inspect","reload","reload_shell","pickup"]: rig.play_action(StringName(mode))
				if mode=="custom": rig.set_customizing(true)
				var worst := INF
				var jump := 0.0
				var before: Vector3 = rig._left.position
				for i in (40 if mode in ["hip","aim","run","custom"] else 200):
					if mode=="hip" and i%8==0: rig.kick()
					rig.update_view(1.0/60.0,true,6.0 if mode=="run" else 0.0,true,mode=="run",mode=="aim")
					await process_frame
					if i>12 and mode=="custom" or mode!="custom":
						var a: PackedVector3Array = rig._joints(rig._left,-1.0,0.1)
						var b: PackedVector3Array = rig._joints(rig._right,1.0,0.1)
						for m in 3:
							for n in 3:
								var pair := Geometry3D.get_closest_points_between_segments(a[m],a[m+1],b[n],b[n+1])
								worst = minf(worst,pair[0].distance_to(pair[1])-rig.arm_room())
					# Beim Schuss darf die Hand mit dem Rückstoß springen.
					if i>2 and mode not in ["reload","reload_shell"] and not (mode=="hip" and i%8<1): 
						jump = maxf(jump,before.distance_to(rig._left.position))
					before = rig._left.position
				closest[mode] = minf(closest.get(mode,INF),worst)
				steepest[mode] = maxf(steepest.get(mode,0.0),jump)
				if mode=="custom": rig.set_customizing(false)
				for i in 25: rig.update_view(1.0/60.0,true,0.0,true)
				if rig.action!=&"": rig._timeline.kill(); rig._finish_action(rig.action)
	for mode in closest:
		check(closest[mode]>-0.012,"%s: Arme berühren sich nicht (Reserve %.0f mm)" % [mode,closest[mode]*1000.0])
		check(steepest[mode]<0.09,"%s: linke Hand springt nicht (%.0f mm je Bild)" % [mode,steepest[mode]*1000.0])
	for sight in [&"scope",&"scope_16x",&"scope_4x"]:
		rig.set_weapon(&"bolt_rifle"); rig.set_parts({&"sight":sight}); rig.set_equipped(true)
		for i in 60: rig.update_view(1.0/60.0,true,0.0,true,false,true,-1.0,8)
		var half: float = rig._lens_material.get_shader_parameter("aperture")
		check((half>0.45 and rig._scope_view.visible)==(sight in Catalog.SNIPER_OPTICS),"%s: Bild %.0f %% der Bildschirmhöhe" % [sight,half*200.0])
	print("failures: ",failures)
	quit(failures)
