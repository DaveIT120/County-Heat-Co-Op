extends SceneTree
## Kurogane: Buden, Schlüssel, Omikuji, Minispiele, Stile, Glutschlag, Schläger, Bär, Käfig, Nebengeschichten, Spielstand.

var failures := 0
var world: Node3D
var me: CharacterBody3D
var shots := "shots" in OS.get_cmdline_user_args()


func check(good: bool, text: String) -> void:
	print("%s: %s" % ["PASS" if good else "FAIL",text])
	failures += int(not good)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func snap(name: String, from: Vector3, to: Vector3, ui := false) -> void:
	if not shots:
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.global_position = from
	camera.look_at(to)
	camera.fov = 72
	if not ui:
		camera.make_current()
		me.hud.hide()
	await frames(30)
	if not ui:
		camera.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_y_%s.png" % name)
	RenderingServer.render_loop_enabled = false
	me.hud.show()
	if me.get("camera"):
		me.camera.make_current()
	camera.queue_free()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	RenderingServer.render_loop_enabled = false
	world = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Test")
	world.in_game = true
	world._show_panel(null)
	for window in root.find_children("*","Window",true,false):
		window.hide()
	me = world.players.get_node("1")
	me.godmode = true
	var kuro: Node3D = world.kuro
	kuro._raid = 1e9
	world.clock.set_period("day")
	check(kuro.venues.size()==kuro.Data.VENUES.size(),"%d Buden stehen" % kuro.venues.size())
	var far: Array = kuro.venues.map(func(venue): return Vector2(venue.at.x,venue.at.z).distance_to(kuro.Data.VENUES[kuro.venues.find(venue)][3])).map(func(v): return roundi(v))
	print("   Abstand zum Wunschort ",far)
	check(kuro.key_spots.size()==26,"26 Schlüssel versteckt")
	world.market.account(1)
	world.market.accounts[1] = {"money":20000,"xp":0}
	var blocked := 0
	var space := world.get_world_3d().direct_space_state
	for venue in kuro.venues:
		var shape := CapsuleShape3D.new()
		shape.radius = 0.35
		shape.height = 1.6
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = shape
		probe.collision_mask = 1
		probe.transform.origin = venue.front+Vector3.UP*1.05
		var hits := space.intersect_shape(probe,2)
		if not hits.is_empty():
			blocked += 1
			print("   zugestellt: ",venue.name," ",hits[0].collider.get_path())
	check(blocked==0,"Vor jeder Bude kann man stehen")
	# Essen
	var ramen: Dictionary = kuro.venues.filter(func(venue): return venue.kind=="ramen")[0]
	me.teleport_on_foot(ramen.front+Vector3.UP*1.0)
	await frames(40)
	var rows: Array = kuro.offers(me)
	check(rows.size()==1 and "Essen" in rows[0].text,"Angebot am Imbiss: %s" % str(rows))
	check(is_instance_valid(ramen.get("cook")),"Der Wirt steht hinter der Theke")
	me.health = 40
	kuro.act(me,rows[0].id)
	check(kuro.open() and kuro._choices.size()==5,"Speisekarte mit drei Gerichten offen")
	await snap("karte",Vector3.ZERO,Vector3.ONE,true)
	kuro._choose(0)
	check(me.health==85 and kuro.state.food==["Tonkotsu-Ramen"],"Ramen macht satt (%d)" % me.health)
	check(world.brawl.heat>0.2,"und bringt Glut")
	await snap("ramen",ramen.front+ramen.out*3.4+Vector3.UP*1.9,ramen.at+Vector3.UP*1.6)
	# Schlüssel und Fach
	me.teleport_on_foot(kuro.key_spots[0]+Vector3.UP*0.8)
	await frames(60)
	rows = kuro.offers(me)
	check(rows.size()==1 and "Schlüssel" in rows[0].text,"Schlüssel liegt da")
	if not rows.is_empty():
		kuro.act(me,rows[0].id)
	var lockers: Dictionary = kuro.venues.filter(func(venue): return venue.kind=="lockers")[0]
	me.teleport_on_foot(lockers.front+Vector3.UP*1.0)
	await frames(30)
	kuro.act(me,kuro.offers(me)[0].id)
	check(kuro.state.lockers.size()==1 and kuro.state.keys.is_empty(),"Schließfach geöffnet")
	await snap("faecher",lockers.front+lockers.out*2.6+Vector3.UP*1.8,lockers.at+Vector3.UP*1.4)
	# Omikuji
	me.teleport_on_foot(kuro._shrine+Vector3.UP*0.2)
	await frames(20)
	rows = kuro.offers(me)
	check(rows.size()==1 and rows[0].id=="shrine","Omikuji am Schrein %s" % str(rows))
	kuro.ask("fortune",[])
	kuro.ask("fortune",[])
	check(int(kuro.state.fortunes)==1,"nur eins am Tag")
	await snap("omikuji",Vector3.ZERO,Vector3.ONE,true)
	kuro.close()
	# Minispiele
	var bar: Dictionary = kuro.venues[0]
	me.teleport_on_foot(bar.front+Vector3.UP*1.0)
	await frames(20)
	for song in kuro.songs:
		kuro.ask("play",[0,"song/"+song.file])
		check(is_instance_valid(kuro._game),"Lied startet: %s" % song.title)
		var game: Control = kuro._game
		# Der Test läuft schneller als die Musik.
		game._player.stop()
		var pressed := {}
		var guard := 0
		while is_instance_valid(game) and not game.done and guard<5000:
			guard += 1
			for note in game._notes:
				if note.state==0 and absf(game._clock-note.at)<0.05:
					game._down[note.lane] = true
					pressed[note.lane] = note.at+note.hold
					game._hit(note.lane)
			for lane in pressed.keys():
				if game._clock>pressed[lane]:
					game._down[lane] = false
					pressed.erase(lane)
			if guard==500 and song==kuro.songs[1]:
				await snap("karaoke",Vector3.ZERO,Vector3.ONE,true)
			await process_frame
		check(int(kuro.state.songs.get(song.file,0))>=85,"%s: %d Punkte" % [song.title,int(kuro.state.songs.get(song.file,0))])
	for which in ["claw","punch","batting"]:
		kuro._start_game(which)
		await frames(50)
		await snap(which,Vector3.ZERO,Vector3.ONE,true)
		check(is_instance_valid(kuro._game),"Spiel läuft: %s" % which)
		kuro.close()
	kuro._score(1,"claw",3)
	kuro._score(1,"punch",950)
	kuro._score(1,"batting",9)
	check(kuro.state.plush==[3] and "punch" in kuro.state.paid and "batting" in kuro.state.paid,"Ergebnisse zählen im Pass")
	# Stile
	var dojo: Dictionary = kuro.venues.filter(func(venue): return venue.kind=="master_wind")[0]
	me.teleport_on_foot(dojo.front+Vector3.UP*1.0)
	await frames(20)
	kuro.ask("lesson",["master_wind"])
	check("wirbel" in kuro.state.styles,"Meisterin Kazane lehrt den Wirbelwind")
	world.brawl._take_style("wirbel")
	check(world.brawl.style=="wirbel" and world.brawl._styles_of[1]=="wirbel","Stil gewechselt")
	world.brawl._take_style("bulle")
	check(world.brawl.style=="wirbel","Unbekannter Stil bleibt gesperrt")
	await snap("dojo",dojo.front+dojo.out*3.0+Vector3.UP*1.8,dojo.at+Vector3.UP*1.6)
	# Schläger
	kuro._gather(me,2)
	check(not kuro.pack.is_empty(),"Schläger tauchen auf (%d)" % kuro.pack.get("ids",[]).size())
	if not kuro.pack.is_empty():
		var waited := 0
		while kuro.pack.get("phase","")!="fight" and waited<3600 and not kuro.pack.is_empty():
			waited += 10
			await frames(10)
			if kuro.pack.get("phase","")=="intro" and waited%50==0:
				await snap("schlaeger",Vector3.ZERO,Vector3.ONE,true)
		check(kuro.pack.get("phase","")=="fight","Sie finden den Spieler und stellen sich vor (%.1f s)" % (waited/60.0))
		await frames(200)
		var first: Dictionary = world.extras.all.get(kuro.pack.front,{})
		check(not first.is_empty() and world.brawl.engaged(first.actor),"Einer greift an, die anderen lauern")
		var before: float = world.brawl.fights[1].hp if world.brawl.fights.has(1) else 0.0
		check(is_equal_approx(float(world.brawl.fights[1].most) if world.brawl.fights.has(1) else 0.0,115.0),"mit eigener Kraft")
		if world.brawl.fights.has(1):
			world.brawl._begin(1,world.get_path_to(first.actor))
			me.global_position = first.actor.global_position+Vector3(0,0.95,1.3)
			world.brawl.heat = 1.0
			world.brawl._wait = 0.0
			world.brawl.ember()
			check(world.brawl.fights.has(1) and before-float(world.brawl.fights[1].hp)>35.0,"Glutschlag trifft hart (%.0f)" % (before-float(world.brawl.fights[1].hp) if world.brawl.fights.has(1) else -1.0))
			check(world.brawl.heat<0.2,"Glut ist verbraucht")
			world.brawl.heat = 0.6
			await snap("glut",Vector3.ZERO,Vector3.ONE,true)
		for id in kuro.pack.ids:
			world.knockout.knock(world.extras.all[id].actor,1)
		await frames(60)
		check(int(kuro.state.thugs)==1 and kuro.pack.is_empty(),"Sieg zählt")
	# Bär
	kuro.state.bear_day = -9
	world.clock.minutes = 14.0*60.0+1440.0
	var tries := 0
	while world.extras.of(&"kuro_bear").is_empty() and tries<900:
		tries += 10
		await frames(10)
	check(not world.extras.of(&"kuro_bear").is_empty(),"Der Sparkassen-Bär ist unterwegs")
	if not world.extras.of(&"kuro_bear").is_empty():
		var bear: Dictionary = world.extras.of(&"kuro_bear")[0]
		var chest: Vector3 = bear.actor.global_position+Vector3.UP*1.2
		var beside := Vector3(0,0,3.5)
		for turn in 8:
			var way := Vector3(0,0,3.5).rotated(Vector3.UP,turn*PI/4.0)
			if world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest,chest+way*1.3,1)).is_empty():
				beside = way
				break
		me.teleport_on_foot(bear.actor.global_position+beside+Vector3.UP*1.0)
		bear.actor.rotation.y = PI
		await frames(260)
		check(bear.data.phase in ["intro","hunt"],"Er stellt sich vor (%s)" % bear.data.phase)
		await snap("baer",bear.actor.global_position+Vector3(1.0,1.9,4.2),bear.actor.global_position+Vector3.UP*1.2)
		var had: int = world.market.account(1).money
		kuro._bear_robs(1)
		check(world.market.account(1).money<had and int(kuro.state.pot)>600,"Wer verliert, füllt seinen Topf")
		had = world.market.account(1).money
		world.knockout.knock(bear.actor,1)
		bear.actor.last_attacker = 1
		await frames(60)
		check(int(kuro.state.giant)==1 and world.market.account(1).money>had+600,"Wer gewinnt, bekommt alles")
	# Käfig
	me.teleport_on_foot(kuro.cage_at+Vector3(0,1.0,9.0))
	await frames(60)
	rows = kuro.offers(me)
	check(rows.size()==1 and rows[0].id=="cage","Anmeldung am Käfig")
	await snap("kaefig",kuro.cage_at+Vector3(10,6,14),kuro.cage_at+Vector3.UP*1.0)
	kuro.ask("cage",[])
	for number in 5:
		var spent := 0
		while kuro.cage.get("phase","")!="fight" and spent<900:
			spent += 5
			await frames(5)
		check(world.brawl.locked(1) and str(world.brawl.fights[1].name)==kuro.Data.CAGE[number][0],"Runde %d: %s" % [number+1,world.brawl.fights[1].name if world.brawl.fights.has(1) else "–"])
		if number==1:
			await snap("kampf",Vector3.ZERO,Vector3.ONE,true)
		world.brawl._end(1,"won")
		await frames(20)
	await frames(320)
	check(kuro.cage.is_empty() and "cage" in kuro.state.paid,"Champion im Drachenkäfig")
	kuro.ask("cage",[])
	var late := 0
	while kuro.cage.get("phase","")!="fight" and late<900:
		late += 5
		await frames(5)
	world.brawl._end(1,"lost")
	await frames(30)
	check(kuro.cage.is_empty() and me.global_position.distance_to(kuro.cage_at)>8.0,"Verlieren führt wieder hinaus")
	# Nebengeschichten
	var done := 0
	for story in kuro.stories:
		me.teleport_on_foot(kuro._story_place(story)+Vector3.UP*1.0)
		await frames(50)
		var found: Dictionary = kuro._story_near(me.global_position)
		if found.is_empty():
			print("   fehlt: ",story.id)
			continue
		if done==0:
			kuro._open_story(story.id)
			await snap("geschichte",Vector3.ZERO,Vector3.ONE,true)
			kuro.close()
		for choice in story.choices:
			if choice.has("need") and choice.need.has("food"):
				kuro.state.food.append(choice.need.food)
		if not kuro.pack.is_empty():
			kuro._scatter(0.0)
		kuro.ask("story",[story.id,story.choices.find(story.choices.filter(func(choice): return choice.good)[0])])
		done += int(str(kuro.state.stories.get(story.id,""))=="done")
		kuro.close()
	check(done==14,"%d von 14 Nebengeschichten lassen sich lösen" % done)
	check("stories" in kuro.state.paid,"und zahlen in den Pass ein")
	# Spielstand
	var copy: Dictionary = JSON.parse_string(JSON.stringify(kuro.export_state()))
	kuro.reset_session()
	check(kuro.state.food.is_empty(),"Neue Runde beginnt leer")
	kuro.import_state(copy)
	check(kuro.state.food.size()>=4 and "wirbel" in kuro.state.styles and int(kuro.state.thugs)==1 and kuro.state.lockers[0] is int,"Spielstand kommt zurück")
	kuro.import_state(null)
	check(kuro.state.styles==["raufer"],"Alter Spielstand ohne Kurogane geht auch")
	print("failures=",failures)
	quit(failures)
