extends SceneTree
## Händler: jedes Modell vollständig, jeder hat eigene Sprüche, steht in seinem Laden, redet und lässt sich töten.
const M := preload("res://merchants.gd")
const Rig := preload("res://merchant_rig.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	check(Rig.available(),"Modelldatei geladen")
	var listed := []
	for place in M.PLACES: listed.append_array(M.PLACES[place])
	check(listed.size()==M.PEOPLE.size() and listed.all(func(id): return M.PEOPLE.has(id)),"%d Händler, alle eingeteilt" % listed.size())
	var gaps := []
	var names := {}
	for id: StringName in M.PEOPLE:
		var who: Dictionary = M.PEOPLE[id]
		names[who.name] = true
		for joint in Rig.JOINTS+who.get("swing",{}).keys():
			if not Rig._parts.has("%s_%s" % [id,joint]): gaps.append("%s_%s" % [id,joint])
		for mood in ["greet","sale","broke","fear"]:
			if who.get(mood,[]).is_empty(): gaps.append("%s %s" % [id,mood])
	check(gaps.is_empty(),"Modelle und Sprüche vollständig %s" % [gaps])
	check(names.size()==M.PEOPLE.size(),"Jeder heißt anders")
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	var p: CharacterBody3D = w.players.get_node("1")
	p.godmode = true
	await frames(60)
	var shop: Node3D = w.market.shop
	p.teleport_on_foot(shop.to_global(Vector3(0,1,1.6)))
	await frames(200)
	var keeper: Node3D = w.security._staff["Staff_%s_00_00" % w.market.gun_store.name]
	var id: StringName = keeper.profile.get("merchant",&"")
	check(id in M.of("guns") and keeper.nameplate.text.begins_with(M.person(id).name),"Im Waffenladen steht %s" % M.person(id).name)
	p.camera.make_current()
	p._sync_cameras()
	for i in 200:
		p.camera.global_transform = Transform3D(Basis.IDENTITY,shop.to_global(Vector3(0,1.6,2.0))).looking_at(keeper.global_position+Vector3.UP*1.2)
		await physics_frame
		if is_instance_valid(keeper.body): break
	check(is_instance_valid(keeper.body),"Figur gebaut")
	var rig: Node3D = keeper.body.get_node_or_null("MerchantRig")
	check(rig!=null and rig.id==id,"trägt sein eigenes Modell")
	if rig:
		w.market.accounts[1] = {"money":500,"xp":0}
		w.market.purchase(&"pistol")
		check(is_instance_valid(rig._bubble) and rig._bubble.visible and rig._bubble.text.trim_prefix("„").trim_suffix("“") in M.person(id).sale,"Beim Kauf: %s" % rig._bubble.text)
		w.market.account(1).money = 1
		w.market.purchase(&"heavy_pistol")
		check(rig._bubble.text.trim_prefix("„").trim_suffix("“") in M.person(id).broke,"Ohne Geld: %s" % rig._bubble.text)
	keeper.receive_shot(500,p.global_position,1,1.0,keeper.global_position+Vector3.UP*1.2)
	await frames(30)
	check(keeper.health<=0 or not is_instance_valid(keeper),"kann sterben")
	check(not w.market.keeper_alive(),"ohne ihn verkauft niemand")
	# Schwarzmarkt: jede Nacht jemand anderes
	var seen := {}
	for style in 4:
		w.market.shady.actor.set_dealer_style(style)
		seen[w.market.shady.actor.profile.owner] = true
	check(seen.size()==4,"Vier Schwarzmarkthändler: %s" % [seen.keys()])
	check(w.market.vans.values().map(func(van): return van.merchant)==[&"eisenzoll",&"vito"],"In den Lieferwagen sitzen Olga und Vito")
	print("failures ",failures)
	quit(1 if failures else 0)
