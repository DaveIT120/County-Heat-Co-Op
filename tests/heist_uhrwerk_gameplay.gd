extends SceneTree

const Scenario := preload("res://heist_central/central_scenario.gd")
const Quest := preload("res://heist_central/heist_quest.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func run() -> void:
	var deterministic := true
	var navigable := true
	for day in 12:
		for tier in [1,2,3]:
			var a := Scenario.select(day,tier,true)
			deterministic = deterministic and a==Scenario.select(day,tier,true)
			navigable = navigable and Scenario._all_entries_clear(a.cameras)
	check(deterministic,"deterministic scenario for 36 seeds")
	check(navigable,"camera solutions preserve all four stealth routes")
	var votes := Quest.new()
	votes.owner = 1
	votes.crew = PackedInt32Array([1,2,3,4])
	votes.votes = {1:"d",2:"a",3:"d",4:"a"}
	check(votes.vote_winner()=="d","owner breaks a tied route vote")
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Uhrwerk Gameplay QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	player.set_physics_process(false)
	var cast: Node3D = world.bar.cast
	var prev_save: Dictionary = heist._save_data()
	var base: Node3D = cast.members.vesper
	player.global_position = base.global_position+Vector3.BACK*0.85
	for area in heist.world.gangs.areas:
		if area.kind=="uhrwerk": area.done = true
	heist._handle(1,"offer",{"trust":0})
	check(heist.quest.phase==Quest.Phase.NONE,"offer rejected below trust 1")
	heist._handle(1,"offer",{"trust":1})
	check(heist.quest.phase==Quest.Phase.OFFERED and heist.cinema.id=="c1","Vesper accepts offer and starts cinematic")
	heist.quest.scene = ""
	player.global_position = heist.van.to_global(Vector3(1.4,1.0,0.3))
	heist._handle(1,"board",null)
	check(heist.quest.phase==Quest.Phase.BOARDING and heist.quest.scene=="c2","E am Van startet die Mission (solo 1/1)")
	heist.reset_session()
	for route in Quest.ROUTES:
		heist.debug(PackedStringArray(["start",route]),player)
		check(heist.quest.route==route and heist.quest.phase in [Quest.Phase.INFILTRATION,Quest.Phase.LOUD],"enter route "+route)
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.set_process(false)
	check(heist.mask_allowed(heist.building.to_global(Vector3(18,1,14))) and (world.crime.masked(1) or world.crime.can_change_mask(1,player)),"Maske auf dem Gelände des Zentralamts erlaubt")
	check(heist.respawn_point(player).is_finite(),"Tod während des Einbruchs: Aufwachen in Vespers Bar")
	heist._tick_heat()
	check(int(world.crime.heist_locks.get(1,-1))==0 and int(world.crime._state(1).stars)==0,"keine Sterne während des Einbruchs")
	var blocked_part: String = heist.PART_NAMES.keys()[0]
	player.global_position = heist._part_nodes[blocked_part].marker.global_position
	heist._handle(1,"part_"+blocked_part,null)
	check(heist.quest.drill_parts.is_empty() and heist._parts.is_empty(),"Bohrerteile erst nach dem Schlüssel")
	heist._start_boss(false)
	heist.quest.scene = ""
	heist._begin_roof_fight()
	check(heist.quest.phase==Quest.Phase.BOSS,"roof fight starts before the drill")
	heist.boss.suffer(850,player.global_position,1)
	check(heist.boss.combat_phase==2,"boss enters second phase")
	heist.quest.scene = ""
	heist.boss.suffer(850,player.global_position,1)
	check(heist.boss.combat_phase==3,"boss enters third phase")
	heist.quest.scene = ""
	var book = preload("res://encyclopedia.gd")
	book.dry = true
	book.use(str(player.appearance.get("id","")))
	book._found = {}
	check(not world.collectors.spot(&"gold_revolvers").is_finite(),"Goldrevolver erst nach Kranichs Tod")
	heist.boss.suffer(1000,player.global_position,1)
	check(heist.quest.boss_down and heist.quest.scene=="c8","defeated boss enables key sequence")
	heist.quest.scene = ""
	heist._place_key()
	player.global_position = heist._markers.key.global_position
	heist._handle(1,"key",null)
	var dropped: Vector3 = world.collectors.spot(&"gold_revolvers")
	check(dropped.is_finite() and dropped.distance_to(heist.building.to_global(heist._boss_at))<1.2,"Goldrevolver liegen bei Kranich, auch wenn der Schlüssel schon weg ist")
	heist._tick_heat()
	heist._update_objects()
	check(heist.quest.assault and int(world.crime._state(1).stars)==4,"Schlüssel: Sturm beginnt mit festen 4 Sternen")
	check(heist.fences.gates["main"][0].position.x>heist.L.MAIN_GATE.x+5.0 and heist.fences.gates["service"][0].position.x>heist.L.SERVICE_GATE.x+5.0,"Schlüssel: beide Tore offen")
	check(heist._moving and heist._path[-1].distance_to(Vector3(-503,heist._path[-1].y,-587))<2.0,"Vesper fährt zum Haupteingang")
	world.crime.states[1].next_decay = 0.0
	world.crime._tick_host()
	check(int(world.crime._state(1).stars)==4,"4 Sterne bauen sich nicht ab")
	heist.van.global_position = heist._path[-1]
	heist._path_index = heist._path.size()
	heist._finish_van_drive()
	heist.security.start_assault(world.clock.seconds())
	heist.security._tick_assault(world.clock.seconds()+5.0)
	# Die SEK-Wagen fahren erst durch die Tore und laden dann aus.
	heist.security._tick_vans(world.clock.seconds()+30.0)
	var roles := {}
	for data in heist.security.units.values():
		roles[data.role] = true
	check(roles.has("swat") and roles.has("swat_shield") and heist.security.units.values().any(func(d): return d.role=="swat_shield" and d.actor.has_node("RiotShield")),"SWAT-Welle mit Schildträger")
	heist.security._tick_assault(world.clock.seconds()+40.0)
	heist.security._tick_vans(world.clock.seconds()+70.0)
	check(heist.security.units.values().any(func(d): return d.role=="swat_medic"),"zweite Welle bringt einen Sanitäter")
	for id in heist.PART_NAMES:
		heist._update_objects()
		player.global_position = heist._part_nodes[id].marker.global_position
		heist._handle(1,"part_"+id,null)
		player.global_position = heist._markers.drill.global_position
		heist._handle(1,"drill",null)
	check(heist.quest.drill_parts.size()==3 and heist.quest.scene=="c6","collect and install three drill parts")
	heist.quest.scene = ""
	heist.quest.drill_progress = 54.0
	heist.quest.fault = "Überhitzung"
	heist._publish()
	heist._handle(1,"drill",null)
	check(heist._operations.get(1,{}).get("kind")=="skill","Wartung öffnet ein Minispiel")
	check(heist._operations.get(1,{}).get("skill")=="fix","Wartung startet das Kühlmittel-Minispiel")
	heist._handle(1,"minigame_done","fix")
	check(not heist.quest.fault.is_empty(),"zu schnell gemeldeter Erfolg wird abgelehnt")
	heist._operations[1].start = world.clock.seconds()-10.0
	heist._handle(1,"minigame_done","fix")
	check(heist.quest.fault.is_empty(),"repair minigame clears a drill fault")
	heist._close_minigame()
	heist.quest.drill_progress = 100.0
	player.global_position = heist._markers.vault.global_position
	heist._handle(1,"vault",null)
	check(heist.quest.phase==Quest.Phase.VAULT_OPEN and heist.quest.scene=="c7","key plus drill opens the vault")
	heist.quest.scene = ""
	heist._update_objects()
	heist._update_carried_work()
	player.global_position = heist._markers.work.global_position
	heist._handle(1,"work",null)
	check(heist.carrying(1),"the objective is carried by the crew member")
	player.global_position = heist.van.to_global(Vector3(0,1.0,2.8))
	heist._handle(1,"van_rear",null)
	check(heist.quest.phase==Quest.Phase.EXTRACTED and heist.quest.scene=="c9","boss and work unlock extraction")
	var wallet: Dictionary = world.market.account(1)
	var before: int = wallet.money
	heist._debrief()
	heist._complete()
	check(world.market.account(1).money==before+18000 and heist.quest.phase==Quest.Phase.COMPLETE,"completion pays the crew")
	heist._set_save(prev_save)
	quit(1 if failures>0 else 0)
