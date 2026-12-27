extends SceneTree
## Der Gast lackiert Auto und Waffe, der Host sieht es; Sammlerwaffen zählen nur für den, der sie findet. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
var failures := 0
var network := ENetMultiplayerPeer.new()
const Book := preload("res://encyclopedia.gd")
const Kit := preload("res://paint_kit.gd")
const GOLD := &"gold_revolvers"
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func until(condition: Callable, seconds := 40.0) -> bool:
	var deadline := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<deadline:
		if condition.call(): return true
		await process_frame
	return false
func run() -> void:
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(w._connected)
	mp.peer_connected.disconnect(w._configure_link)
	var host := "host" in OS.get_cmdline_user_args()
	var flag := OS.get_environment("CREW_TEST_DIR").path_join("ready")
	if host:
		network.create_server(27981,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27981)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	Book.dry = true
	var g: Node3D = w.mod_garage
	var me: int = mp.get_unique_id()
	await create_timer(3.0).timeout
	Book.use(str(player.appearance.get("id","")))
	Book._found = {}
	var car: CharacterBody3D = null
	for q in w.find_children("*","CharacterBody3D",true,false):
		if q.name=="CountySedan": car = q
	player.teleport_on_foot(g.approach()+Vector3(0 if host else 1.5,1,8))
	if host:
		w.market.accounts[guest] = {"money":1000,"xp":0}
		w.market._publish(guest,w.market.accounts[guest])
		await create_timer(2.0).timeout
		car._heading = g.global_rotation.y
		car.global_transform = Transform3D(g.global_basis,g.to_global(Vector3(0,0.6,-4.6)))
		car.speed = 0.0
		await create_timer(1.0).timeout
		car.take_driver_seat(guest)
	check(await until(func(): return g.peer==guest,20.0),"Gast ist in der Werkstatt, beide wissen es")
	check(await until(func(): return g._closed>0.99,6.0),"Tor bei beiden zu")
	if not host:
		check(await until(func(): return w._active_panel==w.paint_view,8.0),"Lackierung beim Gast offen")
		w.paint_view.select(Kit.Zone.ROOF); w.paint_view.choose(Color("#8000ff"))
		w.paint_view._finish()
	else:
		check(w._active_panel!=w.paint_view,"Beim Host bleibt alles wie es war")
	check(await until(func(): return car.zone_color(Kit.Zone.ROOF).is_equal_approx(Color("#8000ff")),15.0),"Lila Dach bei beiden")
	check(await until(func(): return g.peer==0 and g._closed<0.02,8.0),"Tor wieder offen")
	if host:
		check(w.market.account(guest).money==1000-g.PRICE,"Vom Gast bezahlt")
		car._set_driver(0)
	await create_timer(2.0).timeout
	player.teleport_on_foot(w.market.shop.to_global(Vector3(0 if host else 1.2,1,2.0)))
	await create_timer(2.0).timeout
	if not host:
		player.gear.receive_stack(GOLD,1,{"parts":player.gear.Catalog.factory_parts(GOLD),"loaded":12})
		player.gear.equip_weapon(GOLD)
		await create_timer(1.0).timeout
		check(not Book.found(GOLD),"Erhaltene Sammlerwaffe zählt nicht als Fund")
		w.market.purchase(GOLD)
		w.market.purchase(&"pistol")
		check(await until(func(): return player.gear.inventory.count(&"pistol")==1,6.0),"Kauf des Gasts landet in seinem Inventar")
		w.market.paint_gun(GOLD,{0:Color("#00ff80")})
		check(await until(func(): return not player.gear.finish(GOLD).is_empty(),8.0),"Waffe des Gasts lackiert")
	else:
		var other_player: Node3D = w.players.get_node(str(guest))
		check(await until(func(): return Color(other_player.model._finish.get(0,Color.BLACK)).is_equal_approx(Color("#00ff80")),20.0),"Host sieht die Farbe an der Waffe des Gasts")
		check(w.market.account(guest).money==1000-g.PRICE-w.market.GUN_PAINT-w.market.price(&"pistol"),"Nur Pistole und Lackierung abgebucht")
	w.heist.quest.crew = PackedInt32Array([1,guest])
	w.heist.quest.boss_down = true
	w.heist.quest.scene = "c7"
	if host:
		check(await until(func(): return w.collectors._stands.has(GOLD) and w.collectors._stands[GOLD].visible,5.0),"Fundstück beim Host")
		w.collectors.take(&"collector_gold_revolvers",player.gear)
		check(Book.found(GOLD),"Host hat es gefunden")
		await create_timer(4.0).timeout
	else:
		await create_timer(4.0).timeout
		check(w.collectors._stands.has(GOLD) and w.collectors._stands[GOLD].visible and not Book.found(GOLD),"Der Gast hat seins noch vor sich")
	# Tod des Gasts: Totenkopf nur beim Gast, der Host führt Buch.
	if not host:
		player.godmode = false
		player.apply_damage(500,player.global_position+Vector3(0,0,-2.5))
		check(await until(func(): return w.remains.state==1,6.0),"Gast sieht seinen Totenkopf")
		check(await until(func(): return w.remains.state==2,20.0),"und den roten, wenn die Polizei da war")
	else:
		player.teleport_on_foot(Vector3(-300,1,40))
		check(await until(func(): return w.remains._records.has(guest),15.0) and w.remains.state==0,"Host merkt sich die Sachen des Gasts")
		await create_timer(1.5).timeout
		w.remains._records[guest].at += Vector3(0,500,0)
		w.remains._records[guest].due = 0.0
		check(await until(func(): return not w.remains._records.has(guest),10.0),"Polizei hat sie eingesammelt")
		await create_timer(4.0).timeout
	await create_timer(2.0).timeout
	print("failures ",failures)
	quit(1 if failures else 0)
