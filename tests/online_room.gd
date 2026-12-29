extends SceneTree
## Raum über einen nachgestellten Vermittler: ROLE=host|guest|old, ONLINE_TEST=mqtt,stun, ROOM_DIR gemeinsamer Ordner.
## Starten über tests/online_room.sh.

var world: Node
var fails := 0
var folder := OS.get_environment("ROOM_DIR")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:
		fails += 1


func mark(file: String, text := "x") -> void:
	var out := FileAccess.open(folder+"/"+file+".tmp",FileAccess.WRITE)
	out.store_string(text)
	out.close()
	DirAccess.rename_absolute(folder+"/"+file+".tmp",folder+"/"+file)


func has(file: String) -> bool:
	return FileAccess.file_exists(folder+"/"+file)


func until(what: Callable, seconds := 40.0) -> bool:
	var stop := Time.get_ticks_msec()+int(seconds*1000.0)
	while Time.get_ticks_msec()<stop:
		if what.call():
			return true
		await process_frame
	return false


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	RenderingServer.render_loop_enabled = false
	world = load("res://world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	current_scene = world
	for i in 10:
		await process_frame
	var role := OS.get_environment("ROLE")
	if role=="old":
		ProjectSettings.set_setting("application/config/version","0.0.1")
	if world.profiles.current().is_empty():
		world.profiles.create(role.capitalize(),{}) if world.profiles.has_method("create") else null
	if role=="host":
		await host()
	elif role=="guest":
		await guest()
	else:
		await old()
	print("failures %d" % fails)
	quit(1 if fails>0 else 0)


func host() -> void:
	# Erst allein spielen, dann das laufende Spiel öffnen.
	world.new_checkpoint()
	await process_frame
	world.intro._finish() if world.intro.phase!="" else null
	var before: Vector3 = world.players.get_node("1").global_position
	world.open_lobby("online")
	world.online.set_listed(true)
	world.online.create()
	check(await until(func(): return world.multiplayer.multiplayer_peer is ENetMultiplayerPeer),"Raum steht")
	check(world.in_game and world.players.has_node("1") and world.players.get_node("1").global_position.distance_to(before)<3.0,"das laufende Spiel geht weiter")
	check(world.online.code.length()==8,"Raumcode "+world.online.pretty())
	check(world.online._outside.get("port",0)==world.online._port,"eigene Adresse über STUN gefunden")
	check(await until(func(): return world.online._links.any(func(link): return link.ready())),"Vermittler erreicht")
	mark("code",world.online.code)
	check(await until(func(): return has("old_done"),120.0),"alter Mitspieler war da")
	check(world.multiplayer.get_peers().is_empty(),"falsche Version kommt nicht herein")
	check(OS.get_environment("NAT")!="" or "Version" in world.status.text,"Host sieht den Grund: "+world.status.text)
	check(await until(func(): return world.players.get_child_count()==2,120.0),"Mitspieler steht in der Stadt")
	check(await until(func(): return not world._ready_peers.is_empty()),"Mitspieler ist bereit")
	world.save_checkpoint(true)
	check(await until(func(): return not world.saving),"Autospeichern mit Mitspieler")
	var auto: Array = Array(world.Checkpoint.files()).filter(func(file): return world.Checkpoint.head(file).auto)
	check(auto.size()==1 and world.Checkpoint.read(auto[0]).guests.size()==1,"Kopie enthält den Mitspieler")
	mark("saved")
	check(await until(func(): return has("guest_done"),60.0),"Mitspieler fertig")
	await until(func(): return world.multiplayer.get_peers().is_empty(),20.0)
	world._leave()
	await process_frame
	check(world.online.state==world.online.IDLE and world.online._links.is_empty(),"Raum ist zu")
	mark("closed")
	await create_timer(0.5).timeout


func guest() -> void:
	check(await until(func(): return has("old_done") and has("code"),200.0),"Raum gefunden")
	world.open_lobby("online")
	world.online.join("falsch")
	check("acht" in world.status.text,"kurzer Code wird abgelehnt")
	world.online.browse(true)
	check(await until(func(): return world.online.rooms.size()==1),"Raum steht in der Liste")
	var code := FileAccess.get_file_as_string(folder+"/code")
	check(world.online.rooms.values()[0].code==code,"Liste nennt den Code")
	world.online.join(code.to_lower().left(4)+" - "+code.right(4))
	check(await until(func(): return world.in_game,60.0),"im Spiel: "+world.status.text)
	check(world.online.state==world.online.JOINED,"Verbindung steht")
	check(await until(func(): return has("saved"),60.0),"gespeichert")
	mark("guest_done")
	await create_timer(0.5).timeout
	world._leave()
	check(not world.in_game and world.online.state==world.online.IDLE,"verlassen")
	check(await until(func(): return has("closed"),40.0),"Host hat zugemacht")
	world.online.join(code)
	check(await until(func(): return "Kein Raum" in world.status.text,40.0),"geschlossener Raum wird nicht mehr gefunden: "+world.status.text)


func old() -> void:
	check(await until(func(): return has("code"),200.0),"Raum gefunden")
	var code := FileAccess.get_file_as_string(folder+"/code")
	world.open_lobby("online")
	world.online.join(code)
	check(await until(func(): return "Verschiedene Versionen" in world.status.text),"online abgewiesen: "+world.status.text)
	# Dasselbe über die lokale Sitzung mit IP und Port des Raums: Die Prüfung sitzt auch in der Verbindung selbst.
	var peer := ENetMultiplayerPeer.new()
	peer.create_client("127.0.0.1",7000,2)
	world._join(peer,"Test")
	check(await until(func(): return "Verschiedene Versionen" in world.status.text),"lokal abgewiesen: "+world.status.text)
	check(world.multiplayer.multiplayer_peer is OfflineMultiplayerPeer and not world.in_game,"wieder im Menü")
	mark("old_done")
