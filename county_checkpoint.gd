extends RefCounted

const DIR := "user://checkpoints/"


## Kopfzeilen der Dateien, damit Listen nicht jedes Mal alle Spielstände ganz lesen: Datei -> [Änderungszeit, Kopf]
static var _heads := {}


## Neueste zuerst.
static func files(profile_id := "") -> PackedStringArray:
	var found := []
	var dir := DirAccess.open(DIR)
	if dir:
		for file in dir.get_files():
			if not file.ends_with(".save"):
				continue
			var top := head(file)
			if profile_id.is_empty() or str(top.get("profile","")) in ["",profile_id]:
				found.append([str(top.get("at",file)),file])
	found.sort_custom(func(one,two): return one[0]>two[0] or one[0]==two[0] and one[1]>two[1])
	var paths := PackedStringArray()
	for entry in found:
		paths.append(entry[1])
	return paths


## {profile, run, run_name, named, auto, base, at}. at = "2026-12-29T04-10-00_…", auch bei alten Dateien.
static func head(name: String) -> Dictionary:
	var stamp := FileAccess.get_modified_time(DIR+name)
	var size := FileAccess.get_size(DIR+name)
	if _heads.has(name) and _heads[name][0]==stamp and _heads[name][1]==size:
		return _heads[name][2]
	var data := read(name)
	var top := {}
	if not data.is_empty():
		var title := str(data.get("run_name","Älterer Spielstand"))
		top = {"profile":str(data.host.get("profile","")),"run":str(data.get("run","alt")),"run_name":title,"named":data.get("named",not title.begins_with("Spielstand vom ") and title!="Älterer Spielstand"),
			"auto":data.get("auto",false),"base":str(data.get("base","")),"at":str(data.get("at",name.trim_suffix(".save")))}
	_heads[name] = [stamp,size,top]
	return top


static func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "-")+"_%015d" % Time.get_ticks_usec()


## Name der Datei, in die von selbst gespeichert wird: eine je manuellem Speicherpunkt, vor dem ersten eine je Spiel.
static func auto_file(base: String,run: String) -> String:
	return "auto_"+(base.trim_suffix(".save") if base!="" else "neu_"+run)+".save"


## Legt einen neuen Speicherpunkt an oder überschreibt die genannte Datei. Der Name steht danach in last_file.
static var last_file := ""


static func write(data: Dictionary,name := "") -> Error:
	var folder := ProjectSettings.globalize_path(DIR)
	var result := DirAccess.make_dir_recursive_absolute(folder)
	if result!=OK:
		return result
	if not data.has("at"):
		data.at = _stamp()
	if name.is_empty():
		name = str(data.at)+".save"
	# Erst fertig schreiben, dann tauschen: Ein Absturz mittendrin kostet nie den alten Stand.
	var file := FileAccess.open(DIR+name+".tmp",FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_var(data)
	file.flush()
	result = file.get_error()
	file.close()
	if result!=OK:
		return result
	_heads.erase(name)
	last_file = name
	return DirAccess.rename_absolute(folder.path_join(name+".tmp"),folder.path_join(name))


static func remove(name: String) -> void:
	if name!="" and name==name.get_file() and FileAccess.file_exists(DIR+name):
		_heads.erase(name)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR+name))


## Neuer Name für einen Speicherpunkt. Seine automatische Kopie heißt mit um.
static func rename(name: String,title: String) -> bool:
	var top := head(name)
	if top.is_empty() or title.strip_edges().is_empty():
		return false
	var both := [name]
	if top.auto and top.base!="":
		both.append(top.base)
	elif not top.auto:
		both.append(auto_file(name,""))
	for file: String in both:
		var data := read(file)
		if not data.is_empty():
			data.at = str(data.get("at",file.trim_suffix(".save")))
			data.run_name = title.strip_edges().left(40)
			data.named = true
			write(data,file)
	return true


static func read(name: String) -> Dictionary:
	if name.is_empty() or name!=name.get_file():
		return {}
	var file := FileAccess.open(DIR+name,FileAccess.READ)
	if file:
		var data = file.get_var(false)
		if data is Dictionary and data.get("version")==1 and data.has("host") and data.has("world"):
			return data
	return {}


static func _escaped_nothing(player) -> Dictionary:
	var world = player.field_site.get_parent()
	var outfit := {}
	for slot in player.gear.outfit:
		outfit[slot] = {&"shirt":&"d_shirt",&"pants":&"d_pants",&"shoes":&"white_sneakers"}.get(slot,&"")
	return {"profile":str(player.appearance.get("id","")),"position":world.facility.gate.outside(),"yaw":0.0,"health":60,"slots":[],"outfit":outfit,"rags":true,"armor":0,"dyes":{},
		"weapons":{},"assigned":[&"",&""] if player.gear._assigned.size()==2 else player.gear._assigned.map(func(_id): return &""),"weapon":&"","equipped":false,"held":-1,"canal_chart":_canal_chart(player)}


static func character(player) -> Dictionary:
	var gear = player.gear
	var position: Vector3 = player.global_position
	if player.field_site and player.field_site.get_parent().get("vents"):
		position = player.field_site.get_parent().vents.surface(position)
		# Wer mitten in der Anlage speichert, hat nichts herausgetragen: Er steht danach draußen, in Häftlingskleidung, ohne Beute.
		if player.field_site.get_parent().facility.contains(player.global_position):
			return _escaped_nothing(player)
		if player.field_site.get_parent().canals.contains(player.global_position):
			position = player.field_site.get_parent().canals.surface(player)
		if player.field_site.get_parent().hideout.controls(player):
			position = player.field_site.get_parent().hideout.outside(player)
	if is_instance_valid(player.vehicle):
		var seat: int = player.vehicle.passenger_seat(player.get_multiplayer_authority())
		position = player.vehicle.passenger_exit_position(seat) if seat>0 else player.vehicle.exit_position()
	return {"profile":str(player.appearance.get("id","")),"position":position,
		"yaw":player.rotation.y,"health":player.health,"slots":gear.inventory.slots.duplicate(true),"outfit":gear.outfit.duplicate(),"rags":true,"armor":player.armor,"dyes":gear.dyes.duplicate(),
		"weapons":gear._weapons.duplicate(true),"assigned":gear._assigned.duplicate(),"weapon":gear.weapon_id,
		"equipped":gear.equipped,"held":gear.held_slot(),"canal_chart":_canal_chart(player)}


## Jeder Spieler hat seine eigene Kanalkarte. Gespeichert und geladen wird sie auf seinem Rechner.
static func _canal_chart(player) -> Dictionary:
	var world = player.field_site.get_parent() if player.field_site else null
	return world.canals.chart.export_state() if world and world.get("canals") else {}


static func restore_character(player,data: Dictionary) -> void:
	var gear = player.gear
	player.global_position = data.position
	player.rotation.y = data.yaw
	player._view_yaw = data.yaw
	if data.has("canal_chart") and player.field_site and player.field_site.get_parent().get("canals"):
		player.field_site.get_parent().canals.chart.import_state(data.canal_chart)
	player.health = data.health
	player.hud.health = data.health
	gear.inventory.slots.assign(data.slots)
	gear.inventory.stack_medicine()
	gear.outfit.merge(data.outfit,true)
	# Ältere Spielstände kannten noch die Kleidung aus dem Charaktereditor.
	if not data.get("rags",false) and player.appearance.has("boxers"):
		gear.dress_rags(false)
	gear.dyes = data.get("dyes",{}).duplicate()
	# Auch die Figur von außen anziehen, nicht nur die eigenen Hände.
	gear._outfit_changed()
	player.armor = int(data.get("armor",player.armor))
	player.hud.armor = player.armor
	gear._weapons = data.weapons
	for state: Dictionary in gear._weapons.values():
		gear.Catalog.tidy_parts(state.get("parts",{}))
	gear._assigned.assign(data.assigned)
	gear.weapon_id = data.weapon
	if data.equipped:
		gear.equip_weapon(data.weapon)
	elif int(data.held)>=0:
		gear.hold_slot(data.held)
	gear._refresh()


static func county(world) -> Dictionary:
	var site = world.field_site
	var car = site.car
	var loot := {}
	for key in site._loot:
		loot[key] = site._loot[key].quantity
	var drops := []
	for body in site._pickups.values():
		drops.append([body.item,body.quantity,body.weapon_state,body.global_position])
	var garages := {}
	for key in world.population.fleet._records:
		var record: Dictionary = world.population.fleet._records[key]
		var sedan = record.car
		if is_instance_valid(sedan):
			garages[key] = [sedan.global_transform,world.population.fleet.car_state(sedan),record.get("own_seed",-1)]
		elif not record.state.is_empty():
			garages[key] = [record.pose,record.state,record.get("own_seed",-1)]
	var layouts := []
	for building in world.city.buildings:
		if building.room_generation()!=0 or building._refit_pending:
			layouts.append([str(building.name),building.layout_epoch,building._refit_revision,building._refit_pending])
	return {"gangs":world.gangs.export_state(),"world_xp":world.world_xp.points,"heirs":world.races.heirs,"rare":world.villains.rare,"canals":world.canals.opened.duplicate(),"kuro":world.kuro.export_state(),"plots":world.plots.export_state(),"facility_held":world.facility.held.duplicate(true),"minutes":world.clock.minutes,"elapsed":world.clock.seconds(),"loot":loot,"drops":drops,
		"layouts":layouts,"property_owners":world.property_owners,"broken_cameras":world.security.broken_cameras(),"interiors":site.interiors.states,"locks":world.security._opened,"empty_registers":world.security.empty_registers,"banks":world.security.bank_records,"subdued":world.security.subdued_until,"robbed":world.crime.robbed_until,
		"progress":world.crime._loot_progress,"tokens":world.crime._loot_tokens,"serial":world.crime._next_loot_token,
		"sold":world.market.sold,"host_crime":world.crime._state(1),"windows":site._broken_windows,
		"wallet":world.market.account(1),"garages":garages,"car":world.population.fleet.car_state(car),"pose":car.global_transform}


static func restore_county(world,data: Dictionary) -> void:
	world.clock.sync_clock(data.minutes,data.elapsed)
	world._receive_property_owners(data.get("property_owners",{}))
	world.gangs.restore(data.get("gangs",[]))
	world.world_xp.restore(int(data.get("world_xp",0)))
	world.races.heirs = data.get("heirs",{}).duplicate()
	world.villains.import_rare(data.get("rare",{}))
	world.canals.import_state(data.get("canals",[]))
	# Stand 0.12.5 hatte noch eine gemeinsame Karte. Heute steht sie bei der Figur und kommt in restore_character.
	world.canals.chart.import_state(data.get("canal_chart",{}))
	world.kuro.import_state(data.get("kuro",{}))
	world.facility.held = data.get("facility_held",{}).duplicate(true)
	world.plots.import_state(data.get("plots",{}))
	world.security.restore_broken_cameras(data.get("broken_cameras",[]))
	world.market._set_account(1,data.wallet)
	world.crime.robbed_until = data.robbed
	for entry in data.get("layouts",[]):
		var building: Node3D = world.city.get_node_or_null(NodePath(entry[0]))
		if building:
			building.apply_layout(entry[1],entry[2])
			building._refit_pending = entry[3]
	world.security._opened = data.locks
	world.security.empty_registers = data.get("empty_registers",{})
	world.security.bank_records = data.get("banks",{})
	world.security.subdued_until = data.get("subdued",{})
	world.crime._loot_progress = data.get("progress",{})
	world.crime._loot_tokens = data.get("tokens",{})
	world.crime._next_loot_token = data.get("serial",0)
	world.market.sold = data.get("sold",{})
	if data.has("host_crime"):
		world.crime.states[1] = data.host_crime
	var site = world.field_site
	for path in data.get("windows",{}):
		for pane in data.windows[path]:
			site._set_window(path,pane,true)
	site.interiors.snapshot(data.interiors)
	for key in data.loot:
		if site._loot.has(key):
			site._loot[key].quantity = data.loot[key]
			site._set_loot_visible(site._loot[key],data.loot[key]>0)
	for drop in data.drops:
		site.spawn_collectible(drop[0],drop[1],drop[2],drop[3])
	var fleet = world.population.fleet
	var car = site.car
	car.global_transform = data.pose
	car._traffic_end()
	fleet.restore_state(car,data.car)
	car.traffic_mode = false
	for key in data.garages:
		if not fleet._records.has(key) and data.garages[key].size()>2 and data.garages[key][2]!=-1:
			fleet._register(key,data.garages[key][0],data.garages[key][2],null)
			fleet._records[key].own_seed = data.garages[key][2]
		if fleet._records.has(key):
			fleet._records[key].pose = data.garages[key][0]
			fleet._records[key].state = data.garages[key][1]
