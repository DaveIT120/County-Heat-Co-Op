extends SceneTree
## SEK-Taktik: Spieler an zwei Stellen (Halle im Erdgeschoss, Bohrer im Keller), Sturm läuft 90 s.
## Prüft: die erste Welle (nach 40 s im Einsatz) kommt an, keiner bleibt hängen, Abstand untereinander, Schilde nicht vor Kollegen.
## godot --headless --fixed-fps 60 --path . --script res://tests/swat_tactics.gd
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("SEK Taktik")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	player.set_physics_process(false)
	player.health = 100000
	heist.debug(PackedStringArray(["start","a"]),player)
	for spot in [["Halle", Vector3(16.5,-0.6,17.0)], ["Bohrer", Vector3(25.5,heist.L.CELLAR,10.0)]]:
		player.global_position = heist.building.to_global(spot[1]+Vector3.UP*0.89)
		heist._begin_assault()
		var security: Node3D = heist.security
		security._tick_vans(world.clock.seconds()+30.0)
		var first_wave := {}
		var trail := {}
		for f in 90*60:
			player.global_position = heist.building.to_global(spot[1]+Vector3.UP*0.89)
			await physics_frame
			if f==40*60:
				for id in security.units:
					if security.units[id].role in ["swat","swat_shield"]:
						first_wave[id] = true
			if f%60==0:
				for id in security.units:
					var data: Dictionary = security.units[id]
					if data.role in security.ASSAULT_ROLES:
						if not trail.has(id):
							trail[id] = []
						trail[id].append(data.actor.global_position)
		var arrived := 0
		var total := 0
		var stuck := 0
		var actors := []
		var shields_in_front := 0
		for id in security.units:
			var data: Dictionary = security.units[id]
			if not data.role in ["swat","swat_shield"] or data.actor.health<=0 or not first_wave.has(id):
				continue
			total += 1
			actors.append(data)
			var d: float = data.actor.global_position.distance_to(player.global_position)
			if d<11.0:
				arrived += 1
			var path: Array = trail.get(id,[])
			if path.size()>12 and d>11.0 and path[-1].distance_to(path[-10])<1.0:
				stuck += 1
		var min_gap := INF
		for i in actors.size():
			for j in range(i+1,actors.size()):
				min_gap = minf(min_gap,actors[i].actor.global_position.distance_to(actors[j].actor.global_position))
		for shield in actors:
			if shield.role!="swat_shield" or shield.actor.global_position.distance_to(player.global_position)>11.0:
				continue
			var s: Vector3 = shield.actor.global_position
			for rifle in actors:
				if rifle.role!="swat" or rifle.actor.global_position.distance_to(player.global_position)>11.0:
					continue
				var r: Vector3 = rifle.actor.global_position
				var to_player: Vector3 = (player.global_position-r)*Vector3(1,0,1)
				var to_shield: Vector3 = (s-r)*Vector3(1,0,1)
				if to_shield.length()<to_player.length() and to_shield.length()>0.1 and to_player.normalized().dot(to_shield.normalized())>0.97:
					shields_in_front += 1
		print("SWAT %s: %d/%d am Spieler, %d festgefahren, kleinster Abstand %.2f m, Schild-vor-Kollege %d" % [spot[0],arrived,total,stuck,min_gap,shields_in_front])
		check(total>0 and arrived>=int(total*0.75),"%s: mindestens 3/4 der Einheiten erreichen den Spieler" % spot[0])
		check(stuck==0,"%s: niemand bleibt hängen" % spot[0])
		check(min_gap>0.9,"%s: Einheiten halten Abstand" % spot[0])
		check(shields_in_front==0,"%s: kein Schildträger in der Schusslinie eines Kollegen" % spot[0])
		heist.reset_session()
		heist.debug(PackedStringArray(["start","a"]),player)
	quit(failures)
