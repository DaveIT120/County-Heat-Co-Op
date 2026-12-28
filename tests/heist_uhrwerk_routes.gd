extends SceneTree

const Quest := preload("res://heist_central/heist_quest.gd")
const Layout := preload("res://heist_central/central_layout.gd")

class CrewBody extends CharacterBody3D:
	var health := 100


var world: Node3D
var heist: Node3D
var player: CharacterBody3D
var failures := 0
var route := ""


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> bool:
	print("PASS " if condition else "FAIL ",route," ",label)
	failures += int(not condition)
	return condition


func finish_scene(expected: String) -> bool:
	if not check(heist.quest.scene==expected,"cinematic "+expected):
		return false
	heist.cinema.stop()
	world.clock._elapsed = heist.quest.scene_ends+0.01
	heist._tick_mission(0.0)
	return true


func drive() -> bool:
	for i in 2000:
		if not heist._moving:
			return true
		heist._move_van(2.0)
	return check(false,"van reached its destination")


func use(action: String, marker: Area3D, value: Variant = null) -> void:
	player.global_position = marker.global_position
	heist.request(action,value)


func game_action(action: String, marker: Area3D, game: String) -> bool:
	use(action,marker)
	var op: Dictionary = heist._operations.get(1,{})
	if not check(op.get("skill")==game and heist._game_skill==game,"opens minigame "+game):
		return false
	heist.request("minigame_done",game)
	if not check(heist._operations.has(1),"early success rejected for "+game):
		return false
	heist.request("lock_tap")
	world.clock._elapsed += float(heist.MIN_TIME[game])+0.2
	heist._game.finished.emit(true)
	return check(not heist._operations.has(1) and not is_instance_valid(heist._game),"completes "+game)


func play_route() -> bool:
	var vesper: Node3D = world.bar.cast.members.vesper
	player.global_position = vesper.global_position+Vector3.BACK*0.85
	for area in heist.world.gangs.areas:
		if area.kind=="uhrwerk": area.done = true
	heist.request("offer",{"trust":1,"completed":int(route=="e")})
	if not finish_scene("c1"):
		return false
	check(heist._objective_points(1).size()==1,"van has a world objective")
	player.global_position = heist.van.to_global(Vector3(1.4,1.0,0.3))
	heist.request("board")
	if not finish_scene("c2"):
		return false
	check(world.clock.night and heist.night_required(),"crew boarding forces night")
	heist.request("depart")
	if not finish_scene("c3"):
		return false
	heist.request("skip_drive")
	check(heist.quest.phase==Quest.Phase.DRIVING and heist.quest.route.is_empty(),"drive skip is unavailable before the route vote")
	heist.request("vote",route)
	heist.request("confirm")
	if not finish_scene("c3_confirm"):
		return false
	heist._draw_ui(0.0)
	var skip_button: Button
	for control in heist._buttons.get_children():
		if control is Button and control.text=="Fahrt überspringen":
			skip_button = control
	if not check(heist._planner.visible and is_instance_valid(skip_button) and not skip_button.disabled,"route confirmation opens the skip button"):
		return false
	skip_button.pressed.emit()
	var van_stop: Vector2 = heist.VAN_STOPS[route]
	if not check(not heist._moving and heist.van.opened and Vector2(heist.van.global_position.x,heist.van.global_position.z).distance_to(van_stop)<0.1,"skip parks the van at the selected entrance"):
		return false
	heist.request("skip_drive")
	check(not heist._moving,"duplicate skip does not restart the trip")
	if route!="a":
		check(heist.quest.entry_pending and heist._objective_points(1).size()==1,"only the active entry has a glint")
		var part: Area3D = heist._part_nodes.frame.marker
		use("part_frame",part)
		check(heist._parts.is_empty(),"no drill pickup before entry")
	var markers: Dictionary = heist.entries.markers
	match route:
		"b":
			if not game_action("route_drain",markers.drain,"drain"):
				return false
			player.global_position = heist.entries.drain_end()
			heist._tick_mission(0.0)
		"c":
			for action in ["cut_outer","cut_inner"]:
				world.clock._elapsed = (floorf(world.clock.seconds()/9.0)+1.0)*9.0+0.1
				if not game_action("route_"+action,markers[action],action):
					return false
			use("route_ladder",markers.ladder)
			heist._tick_mission(0.01)
		"d":
			heist.set_alarm(2)
			check(not heist._moving,"van stays at the hill while the entry is pending")
			if not game_action("route_slide",markers.slide,"slide"):
				return false
		"e":
			if not game_action("route_charge",markers.charge,"charge"):
				return false
	if not finish_scene("c4"+route):
		return false
	check(not heist.quest.entry_pending and player.global_position.distance_to(heist.building.to_global(heist.ENTRY_POINTS[route]))<0.7,"arrives at the selected entrance")
	check(heist._objective_points(9999).is_empty(),"outsiders have no objectives")
	check(heist.security.units.values().all(func(unit): return unit.role in ["guard","supervisor"] and is_instance_valid(unit.torch)),"night deployment consists of guards with flashlights")
	if route=="d":
		check(heist._moving,"early alarm relocates the van as soon as the crew is inside")
		if not finish_scene("c5") or not await duel():
			return false
		player.global_position = heist._markers.roof_exit.global_position
		heist.request("roof_exit")
	var camera: StringName = heist.security.cameras.keys()[0]
	if route=="a":
		var patrol: Dictionary = heist.security.units.get("patrol_00",{})
		if check(not patrol.is_empty(),"night shift has a moving patrol"):
			var first_node: Vector3 = patrol.actor.global_position
			for i in 30:
				await physics_frame
				heist.security._tick_staff(0.10,world.clock.seconds())
			check(patrol.actor.global_position.distance_to(first_node)>1.0,"guard walks to the next patrol waypoint in physics")
		heist.damage_camera(camera)
		if not game_action("security_panel",heist._markers.security_panel,"security_panel"):
			return false
		check(is_inf(heist.quest.disabled_devices[camera]),"panel leaves a destroyed camera destroyed")

	var lock: String = {"a":"lockpick","b":"keypad","c":"card_blue","d":"keypad","e":"lockpick"}[route]
	heist.security.deployment.locks.cellar = lock
	if lock=="card_blue":
		use("cellar",heist._markers.cellar)
		check("cellar" not in heist.quest.opened,"blue card required")
		use("card_blue",heist._markers.card_blue)
	use("cellar",heist._markers.cellar)
	if lock=="keypad":
		heist.request("code","0000")
		check("cellar" not in heist.quest.opened,"incorrect code rejected")
		heist.request("code",heist._key_code("cellar"))
	elif lock=="lockpick":
		for i in 3:
			var op: Dictionary = heist._operations.get(1,{})
			if op.is_empty():
				break
			world.clock._elapsed = float(op.start)+float(op.center)/0.85
			heist.request("lock_tap")
	if not check("cellar" in heist.quest.opened,"opens cellar with "+lock):
		return false

	if route=="c":
		use("tower",heist._markers.tower)
		check(heist._operations.get(1,{}).get("kind")=="code" and "tower" not in heist.quest.opened,"ohne rote Karte nur per Code")
		heist.request("cancel")
		use("card_red",heist._markers.card_red)
		check("card_red" in heist.quest.opened,"rote Karte vom Zufallsplatz aufgenommen")
		use("tower",heist._markers.tower)
		check("tower" in heist.quest.opened,"rote Karte öffnet die Turmtür direkt")
		player.global_position = heist.building.to_global(Vector3(33,23,3))
		heist._tick_mission(0.0)
		if not finish_scene("c5"):
			return false

	if route in ["a","b","e"]:
		# Neuer Ablauf: erst Kranich auf dem Dach, dann mit dem Schlüssel der Sturm und der Bohrer.
		player.global_position = heist.building.to_global(Vector3(33,23,3))
		heist._tick_mission(0.0)
		if not finish_scene("c5"):
			return false
	if route!="d":
		if not await duel():
			return false
		player.global_position = heist._markers.roof_exit.global_position
		heist.request("roof_exit")
		check(absf(heist.building.to_local(player.global_position).y-Layout.CELLAR-0.95)<0.2,"roof hatch returns to vault level")

	heist.set_alarm(3)
	if not drive():
		return false
	var service: bool = route in ["a","d"]
	var gate: Node3D = heist.fences.gates["service" if service else "main"][0]
	var gate_position: Vector2 = Layout.SERVICE_GATE if service else Layout.MAIN_GATE
	check(gate.position.x>gate_position.x+5.0 and heist.van.opened,"lockdown leaves a path to the open van")
	check(heist.quest.assault and heist.fences.gates["main"][0].position.x>Layout.MAIN_GATE.x+5.0 and heist.fences.gates["service"][0].position.x>Layout.SERVICE_GATE.x+5.0,"assault opens both gates")
	check(Vector2(heist.van.global_position.x,heist.van.global_position.z).distance_to(Vector2(-503,-587))<1.5,"Vesper waits at the main entrance")
	await physics_frame
	var gate_center := Layout.point(gate_position,1.1)
	var gate_ray := PhysicsRayQueryParameters3D.create(gate_center+Vector3.BACK*2,gate_center+Vector3.FORWARD*6,1)
	check(world.get_world_3d().direct_space_state.intersect_ray(gate_ray).is_empty(),"both fence openings are physically clear")

	for part_id in heist.PART_NAMES:
		var part: Area3D = heist._part_nodes[part_id].marker
		if part_id=="frame":
			player.global_position = heist.van.to_global(Vector3(0,1.0,3.8))
			heist.request("van_rear")
		else:
			use("part_"+part_id,part)
		if not check(heist._parts.get(1)==part_id,"collects "+part_id):
			return false
		use("drill",heist._markers.drill)
	if not finish_scene("c6"):
		return false
	heist._tick_mission(42.0)
	if not game_action("drill",heist._markers.drill,"fix"):
		return false
	heist._tick_mission(25.0)
	heist._tick_mission(22.0)
	if not game_action("drill",heist._markers.drill,"fix"):
		return false
	heist._tick_mission(35.0)
	check(heist.quest.drill_progress>=100.0 and not heist.quest.vault_ready(),"vault requires both completed drill and key")
	if route=="a":
		# Give the host a second live crew body so losing the key holder does not end this run.
		var ally := CrewBody.new()
		ally.name = "2"
		ally.set_multiplayer_authority(2)
		world.players.add_child(ally)
		ally.set_physics_process(false)
		ally.global_position = player.global_position
		heist.quest.crew.append(2)
		player.health = 0
		heist._tick_mission(0.25)
		check(heist.quest.key_peer==0 and heist._markers.key.collision_layer==2,"crew can recover a fallen player's key")
		player.health = 100
		heist._fallen.erase(1)
		heist.quest.crew.remove_at(1)
		world.players.remove_child(ally)
		ally.free()
		use("key",heist._markers.key)
	use("vault",heist._markers.vault)
	if not finish_scene("c7"):
		return false
	heist._update_carried_work()
	use("work",heist._markers.work)
	check(heist.carrying(1),"picks up golden work")
	heist.request("drop_work")
	heist._update_carried_work()
	check(heist.quest.work_dropped and heist._objective_points(1).size()==1,"dropped work is marked for recovery")
	use("work",heist._markers.work)
	player.global_position = heist.van.to_global(Vector3(0,1.0,3.8))
	heist.request("van_rear")
	var before: int = world.market.account(1).money
	if not finish_scene("c9") or not finish_scene("c10"):
		return false
	return check(heist.quest.phase==Quest.Phase.COMPLETE and world.market.account(1).money==before+(10800 if route=="e" else 18000),"returns to Vesper and receives payout")


func duel() -> bool:
	var place: Vector3 = heist.building.to_local(player.global_position)
	check(heist.quest.roof_reached and Layout.ROOF_ARENA.has_point(Vector2(place.x,place.z)) and heist.building.arena.boundary.collision_layer==1,"intro lands the crew inside the closed roof arena")
	var boss: CharacterBody3D = heist.boss
	check(boss.revolvers.size()==2,"Kranich carries two gold revolvers")
	if route=="a":
		await physics_frame
		var wall := PhysicsRayQueryParameters3D.create(heist.building.to_global(Vector3(0,Layout.ROOF+1.35,22)),heist.building.to_global(Vector3(2,Layout.ROOF+1.35,22)),1)
		check(world.get_world_3d().direct_space_state.intersect_ray(wall).get("collider")==heist.building.arena.boundary,"transparent wall has arena collision")
		var vent := PhysicsRayQueryParameters3D.create(heist.building.to_global(Vector3(5,Layout.ROOF+1.30,20)),heist.building.to_global(Vector3(9,Layout.ROOF+1.30,20)),1)
		check(not world.get_world_3d().direct_space_state.intersect_ray(vent).is_empty(),"vent provides physical cover")
	for phase in ["c5b","c5c","c8"]:
		boss.suffer(850 if phase!="c8" else 1000,player.global_position,1)
		if phase=="c5b" and route=="a":
			world.clock._elapsed = heist.quest.scene_start+3.1
			heist.cinema._process(0.0)
			check(is_instance_valid(heist.cinema._heads_coin),"phase two shows the toss and heads result")
		if not finish_scene(phase):
			return false
		if phase=="c5b" and route=="a":
			var before := boss.global_position
			boss._throw_coin(player,world.clock.seconds(),true)
			boss.show_coins(boss.coins,world.clock.seconds())
			check(boss.coin_visuals.size()==1 and boss.coin_visuals[0].visible,"time coin has a visible warning")
			world.clock._elapsed += 1.3
			boss._resolve_coins(world.clock.seconds())
			check(player.heist_time_scale<1.0 and boss.global_position.distance_to(before)>2.0,"time coin slows the player and teleports Kranich")
			heist._update_time_color()
			check(heist._time_color.visible,"time effect enables grayscale overlay")
			heist.apply_time_effect(1,1.0,0.0)
			heist._update_time_color()
	use("key",heist._markers.key)
	return check(heist.quest.key_peer==1 and heist.building.arena.boundary.collision_layer==0,"defeating Kranich opens the arena and releases the key")


func run() -> void:
	world = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Uhrwerk Routes QA")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	world.clock.set_process(false)
	heist = world.heist
	heist.set_process(false)
	heist.security.set_physics_process(false)
	player = world.players.get_node("1")
	player.set_physics_process(false)
	for id in Quest.ROUTES:
		route = id
		if not await play_route():
			failures += 1
		heist.reset_session(true)
		await physics_frame
	print("Uhrwerk route checks finished with ",failures," failures")
	quit(int(failures>0))
