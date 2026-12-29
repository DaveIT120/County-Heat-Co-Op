extends SceneTree
## Loadout speichern, übers Handy bestellen, Paket aufheben und alles wieder anhaben. Dazu: Respawn nur in Boxershorts.
const Kit := preload("res://paint_kit.gd")
var w: Node3D
var fails := 0


func _init() -> void: call_deferred("run")


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	fails += int(not ok)


func frames(n: int) -> void:
	for i in n: await physics_frame


func run() -> void:
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("PAKET"); w.in_game = true; await frames(20)
	for box in root.find_children("*","Window",true,false): box.hide()
	w._show_panel(null)
	var p: CharacterBody3D = w.players.get_node("1"); var gear: Node = p.gear
	if p.appearance.is_empty() or not p.appearance.has("id"): p.appearance = {"id":"paket-test","name":"Paket","boxers":0,"skin":1,"hair":1,"eyes":1,"face":0,"cut":0,"build":0}
	w.starter.grant(1); await frames(5)
	var key: String = w.starter.key_for(str(p.appearance.id)); check(key!="","eigene Wohnung")
	w.market.accounts[1] = {"money":500000,"xp":999999}
	for slot in gear.outfit: gear.outfit[slot] = &""
	gear.outfit[&"shirt"] = &"leather_jacket"; gear.outfit[&"pants"] = &"dark_jeans"; gear.outfit[&"shoes"] = &"black_boots"; gear.outfit[&"headwear"] = &"cowboy_hat"
	gear.dyes = {}
	gear.style(&"leather_jacket","#2f9e44",{1000:[3,0.08,0.4,Color.RED]})
	gear.receive_stack(&"light_carbine",1,{"loaded":30,"parts":gear.Catalog.factory_parts(&"light_carbine").merged({&"sight":&"dot",&"magazine":&"drum"},true),"paint":{1:Color.ORANGE}})
	gear.receive_stack(&"deagle",1,{"loaded":7,"parts":gear.Catalog.factory_parts(&"deagle"),"paint":{}})
	gear.receive_stack(&"grenade",2,{}); gear.receive_stack(&"machete",1,{}); gear._refresh(); await frames(5)
	w.loadouts.save("Nachtschicht"); await frames(2)
	check(w.loadouts.mine().size()==1 and w.loadouts.mine()[0].name=="Nachtschicht","gespeichert")
	var kit: Dictionary = w.loadouts.clean(w.loadouts.mine()[0])
	check(kit.outfit.size()==4 and kit.guns.size()==2 and not kit.guns[0].paint.is_empty() and kit.dyes.size()>=1,"Kleidung, Farben und Waffen sind drin (%d Farben)" % kit.dyes.size())
	check(kit.belt[0]==&"grenade" and kit.belt[1]==&"machete","Platz 3 und 4 auch")
	var cost: int = w.loadouts.price(kit); check(cost>3000,"kostet viel ($%d)" % cost)
	# Tod: alles weg, aufgewacht wird nur in Boxershorts in der eigenen Wohnung.
	p.apply_damage(9999,p.global_position); p.health = 0
	for i in 60*20:
		await physics_frame
		if p.health>0: break
	await frames(20)
	check(gear.outfit.values().all(func(v): return v==&""),"aufgewacht nur in Boxershorts")
	var home: Node3D = w.city.get_node(NodePath(key)); check(p.global_position.distance_to(home.global_position)<14.0,"in der ersten Wohnung")
	check(gear.inventory.count(&"deagle")==0,"Waffen sind weg")
	w.phone._show_store() if w.get("phone") else null
	if w.get("phone"):
		w.phone._department = "Loadouts"; w.phone._fill_shelf(); check(w.phone._shelf.get_child_count()>=3,"Seite im Handy")
	w.loadouts.order(key,0); await frames(3)
	check(int(w.market.account(1).money)==500000-cost,"bezahlt"); check(w.furniture.parcels_of(key).size()==1,"ein einziges Paket")
	var parcel: Dictionary = w.furniture.parcels_of(key)[0]; parcel.at = w.clock.seconds()-1.0
	p.teleport_on_foot(home.front_door.to_global(Vector3(1.4,1.0,2.4))); await frames(10)
	w.furniture.begin(key); await frames(5)
	check(gear.outfit[&"shirt"]==&"leather_jacket" and gear.outfit[&"shoes"]==&"black_boots" and gear.outfit[&"headwear"]==&"cowboy_hat","alles sofort angezogen")
	check(gear.dyes.size()==kit.dyes.size(),"mit Farben und Mustern")
	check(gear.belt_item(0)==&"light_carbine" and gear.belt_item(1)==&"deagle" and gear.belt_item(2)==&"grenade" and gear.belt_item(3)==&"machete","Waffen in Platz 1 bis 4 (%s)" % str(range(4).map(func(i): return gear.belt_item(i))))
	check(gear._weapons[&"light_carbine"].parts[&"magazine"]==&"drum" and not gear.finish(&"light_carbine").is_empty(),"Aufsätze und Lack")
	check(w.furniture.parcels_of(key).is_empty(),"Paket weg")
	w.loadouts.remove(0); check(w.loadouts.mine().is_empty(),"gelöscht")
	print("loadouts: ",fails," fehlgeschlagen"); quit(1 if fails else 0)
