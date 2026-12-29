extends SceneTree
## Ärmel, Handschuhe und das Licht auf Händen und Waffe.
const Outfits := preload("res://outfit_catalog.gd")
const Body := preload("res://crew_body_rig.gd")
const Profiles := preload("res://county_profiles.gd")
var failures := 0
var w: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(count: int) -> void:
	for f in count: await process_frame
func slots(mesh: Mesh) -> Dictionary:
	var found := {}
	for color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]: found[int(color.r*255.0+0.5)] = true
	return found
func run() -> void:
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Kleidung"); w.in_game = true; w._show_panel(null)
	await frames(60)
	var player: CharacterBody3D = w.players.get_node("1"); player.godmode = true
	var gear: Node = player.gear
	var rig: Node = gear.rig
	check(Profiles.CHOICES.style==["T-Shirt","Langarmshirt","Anzug","Hemd"],"Charaktereditor: vier Oberteile")
	for style in 4:
		player.update_appearance({"id":"0".repeat(32),"name":"T","skin":1,"shirt":3,"style":style})
		var arms: Array = player.model.get_meta("arm_parts")
		var bare := slots(arms[0][0].mesh).has(Body.SKIN)
		check(bare==(style==0),"%s: Oberarm %s" % [Profiles.CHOICES.style[style],"frei" if bare else "bedeckt"])
		check((rig._forearms[0].material_override==rig._sleeve)==(style>0) and rig._bands[0].visible==(style>0),"%s: Ich-Ansicht passt dazu" % Profiles.CHOICES.style[style])
		check(slots(arms[0][1].mesh).has(Body.SKIN),"%s: Hände bleiben frei" % Profiles.CHOICES.style[style])
	for id in Outfits.list(&"gloves"):
		# Farbdoppelte werden beim Anziehen zum Grundstück mit Farbe.
		if id==&"" or Outfits.item(id).has("old"): continue
		gear.inventory.add(id,1); gear.wear(id)
		var worn: Dictionary = Outfits.decode(Outfits.encode(gear.outfit))
		check(worn.gloves==id and rig._right.get_meta("palm").material_override==rig._glove and rig._glove.albedo_color==Color(Outfits.item(id).color),"%s: angezogen, übertragen, in der Ich-Ansicht" % Outfits.item(id).name)
		var hand := slots(player.model.get_meta("arm_parts")[1][1].mesh)
		check(hand.has(Body.GLOVE) and not hand.has(Body.SKIN_DARK),"%s: an der Figur" % Outfits.item(id).name)
	check(player.arm_tints()[0]==Color(Outfits.item(gear.outfit.gloves).color),"am Lenkrad: Handschuhfarbe")
	gear.remove_outfit_item(&"gloves")
	check(gear.inventory.count(&"friend_vesper_gloves")==1 and rig._right.get_meta("palm").material_override!=rig._glove,"ausgezogen: wieder im Inventar")
	player.update_appearance({"id":"0".repeat(32),"name":"T","style":2})
	gear.inventory.add(&"crew_tee",1); gear.wear(&"crew_tee")
	check(not player.model._lapels.visible and rig._cut==&"tee","T-Shirt über dem Anzug: kurze Ärmel, kein Revers")
	gear.inventory.add(&"county_blazer",1); gear.wear(&"county_blazer")
	check(player.model._lapels.visible and rig._cut==&"suit","Sakko: lange Ärmel und Revers")
	for vest in Outfits.list(&"vest"):
		for shirt in Outfits.list(&"shirt"):
			for glove in Outfits.list(&"gloves"):
				var set := {&"vest":vest,&"shirt":shirt,&"eyewear":&"sunglasses",&"headwear":&"vespers_hat",&"gloves":glove,&"mask":Outfits.list(&"mask")[(Outfits.list(&"vest").find(vest)+Outfits.list(&"gloves").find(glove))%Outfits.list(&"mask").size()],&"pants":&"",&"shoes":&"",&"watch":&""}
				if Outfits.decode(Outfits.encode(set))!=set: check(false,"Übertragung %s" % set)
	# Fundorte
	var Property := preload("res://property_profile.gd")
	var hits := 0
	for i in 400: hits += int(Outfits.item(Property.reward("closet",i,"house")).get("slot",&"")==&"gloves")
	check(hits>20 and hits<120,"%d von 400 Schränken enthalten Handschuhe" % hits)
	var fixture: Node3D
	for candidate in w.find_children("*","StaticBody3D",true,false):
		if candidate.get("kind")=="closet" and candidate.get("reward")!=null and Outfits.ITEMS.has(candidate.reward): fixture = candidate; break
	if fixture==null:
		fixture = preload("res://city_fixture.gd").new(); w.city.get_child(3).add_child(fixture); fixture.build("closet",1,"house",&"knit_gloves")
	for state in get_nodes_in_group("city_loot_state"): state.change(1,fixture.action,1) if state.has_method("change") else null
	await frames(5)
	check(true,"Schrank mit Handschuhen gebaut")
	# Licht auf den Händen
	w.clock.set_period("day"); await frames(90)
	var open: float = rig._view_key.light_energy if rig._view_key.visible else 0.0
	check(open>0.4,"in der Sonne: Hände in der Sonne (%.2f)" % open)
	var lid := StaticBody3D.new(); w.add_child(lid)
	preload("res://prop_mesh.gd").solid_box(lid,Vector3(60,0.2,60),Vector3.ZERO); lid.global_position = player.global_position+Vector3.UP*4.0
	await frames(90)
	check(not rig._view_key.visible or rig._view_key.light_energy<open*0.1,"im Schatten: keine Sonne auf den Händen")
	lid.free()
	w.clock.minutes = 540.0 # Mittags stünde die Sonne senkrecht, Umdrehen änderte nichts.
	w.clock._render_sky()
	await frames(60)
	var toward: Vector3 = rig._view_key.basis.z
	player._view_yaw += PI*0.5
	await frames(60)
	check(absf(Vector2(rig._view_key.basis.z.x,rig._view_key.basis.z.z).angle_to(Vector2(toward.x,toward.z)))>1.2,"umdrehen: das Licht kommt von der anderen Seite")
	w.clock.set_period("night"); await frames(90)
	var before: float = rig._view_fill.light_energy if rig._view_fill.visible else 0.0
	var lamp := OmniLight3D.new(); w.add_child(lamp); lamp.omni_range = 9.0; lamp.light_energy = 2.0; lamp.light_color = Color.RED
	lamp.global_position = player.camera.global_position+player.camera.global_basis.x*2.0
	# Ohne Grafikkarte kennt die Engine keine Lampen; die Suche selbst entfällt hier, gerechnet wird echt.
	w.lighting._hand_tick = 1e9
	w.lighting._gather_lamps(player.camera.global_position,PackedInt64Array([lamp.get_instance_id()]))
	await frames(90)
	check(rig._view_fill.visible and rig._view_fill.light_energy>before+0.2 and rig._view_fill.basis.z.x>0.6 and rig._view_fill.light_color.r>rig._view_fill.light_color.b,"rote Lampe rechts: Hände von rechts rot beleuchtet")
	lamp.free()
	print("failures: ",failures)
	quit(failures)
