extends SceneTree
## Verstärkte Mündung und Schalldämpfer sitzen auf eigenen Plätzen und wirken zusammen; alte Spielstände ziehen um.
const Catalog := preload("res://weapon_catalog.gd")
const Guns := preload("res://weapon_models.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	for i in 20: await physics_frame
	var p: CharacterBody3D = w.players.get_node("1"); var gear: Node = p.gear; p.godmode = true
	gear.inventory.slots.clear(); gear.inventory.add(&"battle_rifle",1); gear.inventory.add(&"suppressor",1); gear.inventory.add(&"piercer",1)
	gear._weapons[&"battle_rifle"] = {"loaded":20,"parts":{&"sight":&"",&"magazine":&"",&"barrel":&"",&"light":&""}}
	gear.equip_weapon(&"battle_rifle")
	for i in 120: await physics_frame
	w.field_menu.open(gear,true,false); w._show_panel(w.field_menu)
	for i in 6: await process_frame
	var texts: Array = w.field_menu.find_children("*","Button",true,false).map(func(b): return b.text); check(texts.any(func(t): return "Verstärkte" in t) and w.field_menu.find_children("*","Label",true,false).any(func(l): return l.text=="Durchschlag"),"eigener Platz im Anbauteile-Menü")
	if "shots" in OS.get_cmdline_user_args(): root.get_texture().get_image().save_png("/tmp/perf/x_slot_menu.png")
	w._show_panel(null)
	gear.customizing = true
	var first: String = gear.change_part(&"barrel",&"suppressor")
	for i in 400:
		await physics_frame
		if not gear.busy(): break
	gear.customizing = true
	var second: String = gear.change_part(&"pierce",&"piercer")
	for i in 400:
		await physics_frame
		if not gear.busy(): break
	check(gear.attachments[&"barrel"]==&"suppressor" and gear.attachments[&"pierce"]==&"piercer","beides montiert (%s|%s)" % [first,second])
	check(gear.inventory.count(&"suppressor")==0 and gear.inventory.count(&"piercer")==0,"beide Teile aus dem Inventar verbaut")
	check(Catalog.pierce(&"battle_rifle",w.field_site._muzzle_of(p))==2.0,"Durchschlag 2,0"); check(gear.rig._parts.suppressor.visible and gear.rig._parts.piercer.visible,"beides an der Waffe zu sehen")
	var bits := Catalog.encode_parts(gear.attachments); var back := Catalog.decode_parts(bits); check(back[&"barrel"]==&"suppressor" and back[&"pierce"]==&"piercer" and (bits<<4)&(Catalog.AIM_KIT|Catalog.DEPLOY_KIT|Catalog.LIGHT_KIT|Catalog.PHONE_KIT)==0,"Mitspieler bekommen beides")
	gear._weapons[&"battle_rifle"].parts = {&"sight":&"",&"magazine":&"",&"barrel":&"piercer"}; check(gear.attachments[&"barrel"]==&"" and gear.attachments[&"pierce"]==&"piercer","alte Waffe: Mündung zieht auf den neuen Platz")
	check(Catalog.choices(&"rocket_launcher",&"pierce").is_empty() and Catalog.choices(&"crossbow",&"pierce").is_empty(),"wo sie nichts bringt, passt sie nicht")
	if "shots" in OS.get_cmdline_user_args():
		for c in root.find_children("*","CanvasLayer",true,false): c.hide()
		var stage := SubViewport.new(); stage.size = Vector2i(1500,900); stage.own_world_3d = true; stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(stage)
		var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.5; stage.add_child(cam); cam.look_at_from_position(Vector3(4,-0.45,-0.25),Vector3(0,-0.45,-0.25))
		var sun := DirectionalLight3D.new(); stage.add_child(sun); sun.look_at_from_position(Vector3(3,4,2),Vector3.ZERO)
		var i := 0
		for gun in [&"battle_rifle",&"pistol",&"smg" if Catalog.WEAPONS.has(&"smg") else &"machine_pistol"]:
			for parts in [{&"pierce":&"piercer"},{&"pierce":&"piercer",&"barrel":&"suppressor"}]:
				var holder := Node3D.new(); stage.add_child(holder); holder.position.y = -i*0.24+0.15; Guns.show_parts(Guns.build(holder,gun),parts); i += 1
		for n in 6: await process_frame
		stage.get_texture().get_image().save_png("/tmp/perf/x_slot_guns.png")
	print("muzzle failures=",failures); quit(failures)
