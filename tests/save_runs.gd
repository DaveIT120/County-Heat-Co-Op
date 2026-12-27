extends SceneTree
## Zuneigung und Heist-Fortschritt gehören zum Spielstand, nicht zum Rechner. Prüft auch /spielstand.
var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	for i in 5:
		await process_frame
	var cast = world.bar.cast
	world._begin_new_run("Lauf A")
	await process_frame
	var key_a: String = world.progress_key(world.profiles.active_id)
	world.quests.bond(1,"vesper","heist")
	world.quests.bond(1,"vesper","heist")
	var points_a: int = cast.affection.value("vesper")
	check(points_a>=200,"Zuneigung im Lauf A gesammelt (%d)" % points_a)
	world._write_checkpoint()
	await process_frame
	var files: PackedStringArray = world.Checkpoint.files(world.profiles.active_id)
	var file_a := files[0]
	check(world.save_label(file_a).begins_with("Lauf A"),"Speicherpunkt trägt den Namen: "+world.save_label(file_a))
	world._begin_new_run("Lauf B")
	await process_frame
	await process_frame
	check(world.progress_key(world.profiles.active_id)!=key_a,"neuer Lauf hat eigenen Schlüssel")
	check(cast.affection.value("vesper")==0,"Lauf B beginnt bei 0 Zuneigung")
	world.quests.bond(1,"vesper","talk")
	check(cast.affection.profile==world.progress_key(world.profiles.active_id),"Zuneigung schreibt in Lauf B")
	world._load_run_file(file_a)
	await process_frame
	cast.affection.load_for(world.progress_key(world.profiles.active_id))
	check(cast.affection.value("vesper")==points_a,"Laden von Lauf A holt dessen Zuneigung zurück (%d)" % cast.affection.value("vesper"))
	var listing: String = world.save_command(PackedStringArray(["liste"]),"/spielstand liste")
	check("Lauf A" in listing and "Lauf B" in listing,"/spielstand liste: "+listing)
	check(world.save_command(PackedStringArray(["name"]),"/spielstand name Mein Lauf").contains("Mein Lauf"),"/spielstand name")
	check(world.run_name=="Mein Lauf","Name übernommen (Groß-/Kleinschreibung bleibt)")
	# Aufräumen: Testspeicherpunkte entfernen.
	for f in world.Checkpoint.files(world.profiles.active_id):
		if world.save_label(f).begins_with("Lauf A") or world.save_label(f).begins_with("Lauf B"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(world.Checkpoint.DIR+f))
	print("FINISH %d" % failures)
	quit(failures)
