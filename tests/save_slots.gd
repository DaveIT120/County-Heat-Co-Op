extends SceneTree
## Benennen beim ersten Speichern, Umbenennen, automatische Kopie alle 15 Minuten, Dauer des Speicherns, Menüs.
## BILDER=Ordner macht Fotos (dann mit Fenster starten).
var failures := 0
var world: Node


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func files(auto: bool) -> Array:
	return Array(world.Checkpoint.files(world.profiles.active_id)).filter(func(file): return world.Checkpoint.head(file).run==world.run_id and world.Checkpoint.head(file).auto==auto)


func wait(count := 3) -> void:
	for i in count:
		await process_frame


func shot(name: String) -> void:
	if OS.get_environment("BILDER")=="":
		return
	await wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("BILDER")+"/"+name+".png")


func run() -> void:
	world = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await wait(5)
	if world.profiles.current().is_empty():
		world.profiles.create("Tester",{})
	for window in root.find_children("*","Window",true,false):
		window.hide()
	world.home.refresh()
	await shot("start")
	world.new_checkpoint()
	await wait()
	check(files(false).is_empty() and files(true).size()==1,"neues Spiel legt nur eine automatische Kopie an")
	world.intro._finish()
	await wait()
	check(files(true).size()==1,"nach dem Intro dieselbe Kopie, keine zweite")
	world.request_save()
	await wait()
	check(world.save_list._naming.visible and not world.run_named,"erstes Speichern fragt nach dem Namen")
	await shot("name")
	world.save_list._name.text = "Dave und ich"
	world.save_list._naming.hide()
	world.save_list._named()
	await wait()
	check(world.run_name=="Dave und ich" and files(false).size()==1 and files(true).is_empty(),"gespeichert unter dem Namen, alte Kopie aufgegangen")
	var first: String = files(false)[0]
	check(world.save_base==first,"Speicherpunkt ist die Grundlage der nächsten Kopie")
	# 15 Minuten vergehen
	world._auto_left = 0.0
	await wait()
	check(files(true).size()==1 and files(false).size()==1,"nach 15 Minuten eine Kopie")
	check(world._auto_left>890.0,"Uhr läuft neu")
	world.market.reward(1,777,0,"Test")
	world._auto_left = 0.0
	var began := Time.get_ticks_usec()
	world._tick_autosave(0.01)
	print("Autospeichern dauert %.1f ms" % ((Time.get_ticks_usec()-began)/1000.0))
	await wait()
	check(files(true).size()==1,"Kopie überschreibt sich selbst")
	var copy: Dictionary = world.Checkpoint.read(files(true)[0])
	var manual: Dictionary = world.Checkpoint.read(first)
	check(copy.world.wallet!=manual.world.wallet and copy.base==first,"Kopie ist neuer, der Speicherpunkt bleibt unberührt")
	world.request_save()
	await wait()
	check(not world.save_list._naming.visible and files(false).size()==2 and files(true).is_empty(),"zweites Speichern fragt nicht mehr und beginnt eine neue Kopie")
	world._auto_left = 0.0
	await wait()
	world.save_list.open()
	await shot("liste")
	world.rename_run("Neuer Name")
	check(files(false).filter(func(file): return world.save_label(file).begins_with("Neuer Name")).size()==1 and world.save_label(files(true)[0]).begins_with("Neuer Name"),"Umbenennen gilt für Punkt und Kopie")
	check(world.save_label(first).begins_with("Dave und ich"),"ältere Speicherpunkte behalten ihren Namen")
	check(world.Checkpoint.rename(first,"Ganz am Anfang") and world.save_label(first).begins_with("Ganz am Anfang"),"auch alte lassen sich umbenennen: "+world.save_label(first))
	var order: Array = Array(world.Checkpoint.files(world.profiles.active_id))
	check(order[0]==files(true)[0] and order.find(first)==order.size()-1 or order.find(first)>1,"Reihenfolge bleibt nach dem Umbenennen")
	# Kopie laden: Die nächste überschreibt wieder dieselbe Datei.
	var auto: String = files(true)[0]
	world._load_run_file(auto)
	await wait()
	check(world.save_base!="" and world.run_name=="Neuer Name" and world.run_named,"Kopie geladen")
	world._auto_left = 0.0
	await wait()
	check(files(true)==[auto],"weiter in derselben Kopie")
	world.players.get_node("1").health = 0
	world._auto_left = 0.0
	await wait()
	check(world._auto_left<11.0,"tot wird nicht gespeichert, sondern gleich danach")
	world.players.get_node("1").health = 100
	world._show_panel(world.pause_menu)
	await shot("pause")
	world.open_lobby("online")
	await shot("online")
	world.open_lobby("lokal")
	await shot("lokal")
	world._return_home()
	await wait()
	world.open_lobby("online")
	world.online.state = world.online.HOSTING
	world.online.code = "K7QMP2XD"
	var peer := ENetMultiplayerPeer.new()
	peer.create_server(7345,2)
	world.multiplayer.multiplayer_peer = peer
	world._set_session_active(true)
	await shot("raum")
	world._return_home()
	await wait()
	check(world.home.saves.item_count>=3,"Startmenü listet alles")
	for file in world.Checkpoint.files(world.profiles.active_id):
		if world.Checkpoint.head(file).run_name in ["Neuer Name","Ganz am Anfang","Dave und ich"]:
			world.Checkpoint.remove(file)
	print("FINISH %d" % failures)
	quit(failures)
