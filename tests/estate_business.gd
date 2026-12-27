extends SceneTree

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1


func run() -> void:
	var w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("Estates QA")
	w.in_game = true
	w._show_panel(null)
	await physics_frame
	await physics_frame
	var p = w.players.get_node("1")
	p.godmode = true
	var b = w.business
	var sites = w.city.stash_sites
	check(sites.size()>0 and sites.all(func(s):return w.city.estate_listings.has(String(s.name))),"stash listings")
	var site = sites.filter(func(s):return s.get_meta("stash_tier")==3).front()
	var key = String(site.name)
	var wallet = w.market.account(1)
	wallet.money = 5000000
	w.market.accounts[1] = wallet
	if p.appearance.is_empty():
		p.appearance = {"id":"estates-test","name":"Tester","shirt":0}
	var home = site.to_global(Vector3(0,1.05,site.footprint.y*0.36))
	site.ensure_ground_room()
	site._load_upper_room(0)
	w._show_panel(w.phone)
	w.phone._show_estates()
	var app = w.phone._web
	app._select(key)
	app._choose()
	check(w.property_owners.has(key),"purchase")
	if not w.property_owners.has(key):
		quit(1)
		return
	app._choose()
	app.refresh()
	check(app._editing and app._plant.visible,"property editor")
	var owner = w.property_owners[key]
	check(site.player_owned_layout and not w.crime.viable(site),"private property")
	check(w.security._staff.values().all(func(a):return a.get_meta("staff_site")!=site),"guards removed")
	for room in [site.ground_room,site._load_upper_room(0)]:
		check(room.get_children().all(func(n):return n.get("reward")==null or n.reward==&""),"old loot cleared")
	b.request(key,"rename","West End")
	check(owner.title=="West End","rename")
	w.furniture.order(key,{"chair":1})
	check(owner.get("orders",[]).size()==1,"remote furniture order")
	var funds = wallet.money
	b.request(key,"install","invalid")
	check(wallet.money==funds and site.production_rooms.is_empty(),"invalid installation rejected")
	check(site.ground_room.has_node("LagerPC"),"office in owned stash")
	b.request(key,"hire")
	check(owner.workers.is_empty(),"remote hiring rejected")
	var desk = preload("res://stash_interior.gd").desk(site.footprint)
	p.teleport_on_foot(site.to_global(desk+Vector3(0,1.05,1.5)))
	w._show_panel(null)
	w._hud_tick = 0.0
	w._process(0.2)
	check(p.hud.business_objective.contains("Lager-PC"),"desk interaction prompt")
	var interact := InputEventAction.new()
	interact.action = &"interact"
	interact.pressed = true
	w._input(interact)
	check(w.terminal.visible,"desk interaction")
	check(p.at_terminal and w.terminal.view.current and site.ground_room.has_node("DeskChair"),"sitting at monitor")
	var terminal = w.terminal
	terminal._elapsed = 1.0
	terminal._position_camera()
	await process_frame
	await process_frame
	var uv = terminal.orders.grow.get_global_rect().get_center()/Vector2(terminal.RESOLUTION)-Vector2(0.5,0.5)
	var at = terminal.view.unproject_position(terminal.display.to_global(Vector3(uv.x*0.96,-uv.y*0.54,0)))
	var move := InputEventMouseMotion.new()
	move.position = at
	w._input(move)
	for press in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = at
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = press
		w._input(click)
	check(owner.get("equipment",[])==["grow"],"projected mouse click")
	if owner.get("equipment",[]).is_empty():
		quit(1)
		return
	w.terminal.refresh()
	w.terminal.orders.lab.pressed.emit()
	check(site.production_rooms==["grow","lab"],"production installed")
	w.terminal.refresh()
	w.terminal.supplies.pressed.emit()
	check(b.status(owner).supplies==100,"buy supplies")
	owner.since -= 120
	check(b.status(owner).stock==0 and b.status(owner).supplies==100,"unattended equipment stays idle")
	var old = owner.duplicate(true)
	old.erase("workers")
	b.migrate_staff(old)
	check(old.stock==40 and old.workers.is_empty() and b.status(old).active==0,"legacy stock retained and paused")
	w.terminal.refresh()
	var funds_before = w.market.account(1).money
	w.terminal.hire.pressed.emit()
	w.terminal.refresh()
	check(w.market.account(1).money==funds_before-b.HIRE_COST and owner.workers==[-1],"hire at PC")
	owner.since -= 120
	check(b.status(owner).stock==0,"unassigned worker idle")
	w.terminal.rows[0].get_child(2).pressed.emit()
	w.terminal.refresh()
	owner.since -= 60
	check(b.status(owner).stock==10 and b.status(owner).value==4500,"only staffed plantation produces")
	b.request(key,"hire")
	b.request(key,"assign","1,0")
	check(owner.workers==[0,0] and b.status(owner).active==2,"two workers on one plantation")
	b.request(key,"assign","1,-1")
	b.request(key,"assign","0,1")
	owner.since -= 60
	check(b.status(owner).stock==20 and b.status(owner).value==11500,"worker reassignment preserves prior value")
	b.request(key,"assign","0,-1")
	owner.since -= 120
	check(b.status(owner).stock==20,"unassign pauses production")
	b.request(key,"assign","0,0")
	b.request(key,"assign","1,1")
	w.terminal.refresh()
	w._show_panel(null)
	check(not p.at_terminal and not w.terminal.view.current,"leave desk")
	owner.since -= 60
	check(b.status(owner).stock==40 and b.status(owner).supplies==60,"timed stock and supply use")
	var saved = preload("res://county_checkpoint.gd").county(w).duplicate(true)
	check(saved.property_owners[key].equipment.size()==2,"save equipment")
	b.request(key,"deliver")
	check(b.jobs.is_empty(),"partial stock cannot sell")
	p.teleport_on_foot(site.to_global(desk+Vector3(0,1.05,1.9)))
	w.terminal.open(key)
	w.terminal.raid.pressed.emit()
	check(b.jobs.has(1) and w.terminal.cancel.visible,"start resupply from PC")
	w.terminal.cancel.pressed.emit()
	w._show_panel(null)
	check(b.jobs.is_empty() and b._guards.is_empty() and not w.waypoints.marker.is_finite(),"cancel clears cargo and GPS")
	b.request(key,"steal")
	check(b.jobs.has(1),"start cargo job")
	if not b.jobs.has(1):
		quit(1)
		return
	check(b.objective(1,p).begins_with("15:00"),"15 minute resupply")
	b.jobs[1].deadline -= 61
	w._show_panel(null)
	p.teleport_on_foot(b.jobs[1].target+Vector3.UP)
	b._defend(1,0.016)
	b._collect(1)
	check(b.jobs[1].phase=="raid" and b._guards[1].size()==3,"gang guards block cargo")
	for actor in b._guards[1]:
		actor.health = 0
		w.population.publish_actor(actor)
	b.try_collect(p)
	check(b.jobs[1].phase=="return","box collected")
	check(b.objective(1,p).begins_with("13:59"),"pickup keeps original deadline")
	p.teleport_on_foot(home)
	b.jobs[1].deadline = w.clock.seconds()
	b._advance(1,p)
	check(b.jobs.is_empty() and b.status(owner).supplies==60 and b._markers.is_empty(),"late return gives no supplies")
	b.request(key,"steal")
	p.teleport_on_foot(b.jobs[1].target+Vector3.UP)
	for guard in b._guards[1]:
		guard.health = 0
	b.try_collect(p)
	p.teleport_on_foot(home)
	b._advance(1,p)
	check(b.jobs.is_empty() and b.status(owner).supplies==100,"returned supplies")
	owner.since -= 300
	check(b.status(owner).stock==100,"full stock")
	p.teleport_on_foot(site.to_global(desk+Vector3(0,1.05,1.9)))
	w.terminal.open(key)
	w.terminal.delivery.pressed.emit()
	w._show_panel(null)
	check(b.jobs.has(1) and not b.jobs[1].chase,"delivery starts quietly")
	if not b.jobs.has(1):
		quit(1)
		return
	check(b.objective(1,p).begins_with("30:00"),"30 minute delivery")
	var before = w.market.account(1).money
	var payout = b.status(owner).value
	var target = b.jobs[1].target
	p.teleport_on_foot(home.move_toward(target,260))
	b._advance(1,p)
	check(b.jobs[1].chase and w.population._pending_units.any(func(u):return u.subject==b.CHASE_TAG),"delivery chase")
	w.population._next_spawn_check = 0.0
	w.population._pump_dispatches()
	check(w.population._dispatches.any(func(u):return u.subject==b.CHASE_TAG and u.crew.size()==2),"gang car dispatched")
	p.teleport_on_foot(target+Vector3.UP)
	b.jobs[1].deadline = w.clock.seconds()
	b._advance(1,p)
	check(b.jobs.is_empty() and w.market.account(1).money==before and b.status(owner).stock==100,"late delivery retains stock without payout")
	check(not w.population._dispatches.any(func(u):return u.subject==b.CHASE_TAG) and not w.population._pending_units.any(func(u):return u.subject==b.CHASE_TAG),"timeout clears pursuit")
	p.teleport_on_foot(home)
	b.request(key,"deliver")
	p.teleport_on_foot(b.jobs[1].target+Vector3.UP)
	b._advance(1,p)
	check(w.market.account(1).money==before+payout and b.status(owner).stock==0,"payout and reset")
	check(b.jobs.is_empty() and not w.population._dispatches.any(func(u):return u.subject==b.CHASE_TAG) and not w.population._pending_units.any(func(u):return u.subject==b.CHASE_TAG),"chase cleanup")
	w._receive_property_owners({})
	preload("res://county_checkpoint.gd").restore_county(w,saved)
	var restored = w.property_owners[key]
	check(restored.workers==[0,1] and b.status(restored).active==2,"staff assignments restored")
	check(restored.title=="West End" and b.status(restored).stock==40 and site.production_rooms.size()==2,"restored name, stock and equipment")
	p.teleport_on_foot(site.to_global(desk+Vector3(0,1.05,1.5)))
	w.terminal.open(key)
	b.request(key,"install","lab")
	for i in 8:
		b.request(key,"hire")
	check(restored.workers.size()==9,"large stash accepts nine workers only")
	b.request(key,"assign","2,0")
	b.request(key,"assign","3,0")
	b.request(key,"assign","4,0")
	w.terminal.refresh()
	check(restored.workers.count(0)==3 and restored.workers[4]==-1 and w.terminal.rows[4].get_child(2).disabled,"fourth worker refused on full plantation")
	for i in range(4,9):
		b.request(key,"assign","%d,%d" % [i,1 if i<6 else 2])
	w.terminal.refresh()
	check(w.terminal.hire.disabled and site.ground_room.get_node("Staff").get_child_count()==9,"full roster and worker models")
	var prior = b.status(restored)
	restored.since -= 30
	var after = b.status(restored)
	check(after.stock==prior.stock+45 and after.supplies==prior.supplies-45,"nine workers produce 45 units in 30 seconds")
	check(after.value==prior.value+15*450+30*700,"payout weighted by staffing")
	b.request(key,"courier")
	check(not restored.has("courier"),"courier requires full stock")
	restored.since -= 10
	var gross = b.status(restored).value
	var balance = w.market.account(1).money
	w.terminal.refresh()
	w.terminal.courier.pressed.emit()
	check(restored.courier.value==gross and b.status(restored).stock==0 and w.terminal.courier.disabled,"dispatch from PC reserves full cargo")
	var shipment = preload("res://county_checkpoint.gd").county(w).duplicate(true)
	w._receive_property_owners({})
	preload("res://county_checkpoint.gd").restore_county(w,shipment)
	restored = w.property_owners[key]
	check(restored.courier==shipment.property_owners[key].courier and b.countdown(restored.courier)=="02:00","saved courier and timer")
	b._settle_couriers()
	check(w.market.account(1).money==balance,"no early payment")
	restored.supplies = 100
	restored.since -= 70
	b.request(key,"courier")
	b.request(key,"deliver")
	check(b.status(restored).stock==100 and b.jobs.is_empty(),"production continues and duplicate dispatch blocked")
	restored.courier.loss = 20
	restored.courier.deadline = w.clock.seconds()
	b._settle_couriers()
	b._settle_couriers()
	check(not restored.has("courier") and w.market.account(1).money==balance+roundi(gross*0.72),"partial cargo loss and commission paid once")
	w._show_panel(w.phone)
	w.phone._show_estates()
	app._select(key)
	app._choose()
	var next_value = b.status(restored).value
	balance = w.market.account(1).money
	app._courier.pressed.emit()
	check(restored.has("courier") and app._courier.disabled,"phone courier booking")
	restored.courier.loss = 0
	restored.courier.deadline = w.clock.seconds()
	b._settle_couriers()
	check(w.market.account(1).money==balance+roundi(next_value*0.90),"intact delivery pays after commission")
	w.queue_free()
	await process_frame
	await process_frame
	print("Estate failures: ",failures)
	quit(failures)
