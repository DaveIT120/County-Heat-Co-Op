extends SceneTree

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func run() -> void:
	var world = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Casino lockers")
	world.in_game = true
	world._show_panel(null)
	var player = world.players.get_node("1")
	var site = world.casino.lounge.get_parent()
	var lockers = site.get_node("CasinoLockers").get_children()
	var security = world.security
	var loot = world.field_site.interiors
	await physics_frame
	await physics_frame
	var space = world.get_world_3d().direct_space_state
	var seen := {}
	var drawers := 0
	for locker in lockers:
		if locker.has_meta("drawer"):
			drawers += 1
		check(not seen.has(locker.action), "Duplicate locker action")
		seen[locker.action] = true
		var eye = locker.to_global(Vector3(0,1.58+site.floor_height(site.storeys)-locker.position.y,1.45))
		var query = PhysicsRayQueryParameters3D.create(eye,locker.global_position,1)
		check(space.intersect_ray(query).get("collider")==locker,"Cannot target "+str(locker.name))
	check(drawers==64 and lockers.size()==104,"Missing compartments")
	var manifest
	for level in site.storeys+1:
		manifest = world.crime.loot_manifest(site)
	for locker in lockers:
		check(manifest.items.has(locker.action),"Missing raid entry")
	player.gear.inventory.add(&"lockpick",1)
	world.crime.put_on_mask(1)
	for index in [0,63,64,103]:
		var locker = lockers[index]
		var at = locker.position
		at.y = site.floor_height(site.storeys)+0.95
		player.teleport_on_foot(site.to_global(at+Vector3.BACK*1.45))
		var before = world.field_site._pickups.keys()
		loot.interact(locker.action,player.gear)
		check(security._locks.has(1),"No lockpick job")
		for stage in 10:
			if not security._locks.has(1):
				break
			var job = security._locks[1]
			job.start = world.clock.seconds()-job.center*security.LOCK_PERIOD
			security._tap(1)
		check(locker.opened and not security.is_locked(locker),"Did not unlock")
		check(security.is_locked(lockers[index^1]),"Neighbor unlocked")
		loot.activate(locker,1)
		var drops = world.field_site._pickups
		check(drops.size()==before.size()+1,"Wrong number of pickups")
		for action in drops:
			if action not in before:
				var pickup = drops[action]
				check(pickup.item in locker.get_meta("locker_loot"),"Unexpected loot")
				check(pickup.weapon_state.loot_token.fixture==locker.action,"Wrong loot token")
				print(locker.name," -> ",pickup.item)
	security.restock_bank(site)
	for locker in lockers:
		check(not locker.opened and security.is_locked(locker),"Locker did not reset")
	print("Checked ",lockers.size()," casino lockers. Failures: ",failures)
	quit(failures)
