extends Node
## Nachschub für leere Häuser: Sind in einem Gebäude mehrere Leute gestorben, kommen nach und nach andere zu
## Fuß von draußen, manche mit Einkaufstüte, und gehen durch die Vorder- oder Hintertür hinein. Wer dann eine
## Leiche findet, ruft die Polizei (county_gore.gd). So bleibt ein Haus nicht für immer leer.
##
## Der Host zählt die Toten und schickt die Leute los; sie laufen auf allen Rechnern als gewöhnliche Bewohner
## (county_population.gd), nur mit neuem Aussehen und einem eigenen Startpunkt.

## Ab so vielen Toten in einem Haus.
const ENOUGH := 3
const FIRST := Vector2(40.0,75.0)
const NEXT := Vector2(35.0,80.0)
## Nur solange ein Spieler in der Nähe ist.
const NEAR := 120.0
const NAMES := ["Mira Falk","Jonas Reuter","Aylin Kaya","Tom Berger","Nora Lind","Emil Vogt","Lea Brandt","Deniz Aksoy",
	"Paula Stern","Finn Keller","Hanna Wolf","Karim Said","Ida Roth","Ben Krüger","Zoe Marin","Oskar Thiel"]
const Props := preload("res://prop_mesh.gd")

var population: Node3D
## Haus -> {"dead": Zahl der Toten, die noch niemand ersetzt hat, "total": alle, "at": nächste Ankunft}
var _losses := {}
var _tick := 0.0
var _serial := 0


func setup(owner: Node3D) -> void:
	population = owner


func reset_session() -> void:
	_losses.clear()
	_serial = 0
	for record in population._homes:
		record.erase("newcomer")
		record.erase("person")


## Jemand ist gestorben (nur Host).
func died(at: Vector3) -> void:
	var site: Node3D = population.city.nearest_building(at,1.0)
	if not site or site.get("ground_height")==null or site.ground_height<=0.0 or not site.inside_footprint(at,0.3) or site.get_meta("underground_bar",false) or site.get_meta("private_property",false):
		return
	var entry: Dictionary = _losses.get(site,{"dead":0,"total":0,"at":0.0})
	entry.dead += 1
	entry.total += 1
	if entry.total==ENOUGH:
		entry.at = population.clock.seconds()+randf_range(FIRST.x,FIRST.y)
	_losses[site] = entry


func _process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0 or _losses.is_empty() or not population or not multiplayer.is_server() or not population.world.in_game:
		return
	_tick = 1.0
	var now: float = population.clock.seconds()
	for site in _losses.keys():
		if not is_instance_valid(site):
			_losses.erase(site)
			continue
		var entry: Dictionary = _losses[site]
		if entry.total<ENOUGH or entry.dead<=0 or now<float(entry.at):
			continue
		entry.at = now+randf_range(NEXT.x,NEXT.y)
		if _calm(site) and _send_someone(site):
			entry.dead -= 1


## Niemand läuft in eine Schießerei, und ohne Spieler in der Nähe lohnt es sich nicht.
func _calm(site: Node3D) -> bool:
	var world: Node3D = population.world
	var near := false
	for player in world.players.get_children():
		if player.global_position.distance_to(site.global_position)<NEAR+site.footprint.length()*0.5:
			near = true
			if world.crime.wanted(player.get_multiplayer_authority())>0:
				return false
	return near and world.crime.remaining(site)<=0.0


func _send_someone(site: Node3D) -> bool:
	var index := _anyone()
	var from := _start(site)
	if index<0 or not from.is_finite():
		return false
	_serial += 1
	var back: bool = is_instance_valid(site.rear_door) and randf()<0.35
	_arrive(index,population.city.get_path_to(site),from,back,_serial)
	if not multiplayer.get_peers().is_empty():
		_arrive.rpc(index,population.city.get_path_to(site),from,back,_serial)
	return true


## Zuerst jemand, der gestorben ist (es kommt ein anderer Mensch), sonst wer gerade weit weg ist.
func _anyone() -> int:
	var spare := -1
	for step in population._homes.size():
		var index: int = (step+_serial*37)%population._homes.size()
		var record: Dictionary = population._homes[index]
		if record.has("newcomer") or record.home.get_meta("private_property",false):
			continue
		var active: bool = population._active.has(index)
		if int(population._actor_states.get(NodePath("Resident%d" % index),{}).get("health",100))<=0:
			return index
		if not active and spare<0 and not is_instance_valid(record.home.garage_bay):
			spare = index
	return spare


## Ein Stück Gehweg um die Ecke, das kein Spieler sieht.
func _start(site: Node3D) -> Vector3:
	var graph: AStar2D = population.roads.travel.sidewalks
	var door: Vector3 = population._entrance(site)
	var options := []
	for id in graph.get_point_ids():
		var gap := graph.get_point_position(id).distance_to(Vector2(door.x,door.z))
		if gap>22.0 and gap<75.0:
			options.append(id)
	options.shuffle()
	for id in options:
		var at: Vector3 = population._pavement(graph.get_point_position(id))
		# Ohne Ampel unterwegs, sonst dauert es ewig.
		if not _seen(at) and not population.roads.travel.foot_route(population._xy(at),population._xy(door)).any(func(step): return step.controlled):
			return at
	return Vector3.INF


func _seen(at: Vector3) -> bool:
	var space := population.get_world_3d().direct_space_state
	for player in population.world.players.get_children():
		var eye: Vector3 = player.global_position+Vector3.UP*0.7
		var gap := eye.distance_to(at)
		if gap<14.0:
			return true
		if gap<90.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,at+Vector3.UP*1.2,1)).is_empty():
			return true
	return false


@rpc("authority","call_remote","reliable")
func _arrive(index: int, path: NodePath, from: Vector3, back: bool, serial: int) -> void:
	var site: Node3D = population.city.get_node_or_null(path)
	if not site or index>=population._homes.size():
		return
	var record: Dictionary = population._homes[index]
	if population._active.has(index):
		population._remove(population._active[index])
		population._active[index].avatar.name = "Gone%d_%d" % [index,serial]
		population._active.erase(index)
	population._actor_states.erase(NodePath("Resident%d" % index))
	record.person = serial
	record.newcomer = {"site":site,"from":from,"back":back}


func sync_peer(peer: int) -> void:
	for index in population._homes.size():
		var record: Dictionary = population._homes[index]
		if record.has("person"):
			_introduce.rpc_id(peer,index,record.person)


@rpc("authority","call_remote","reliable")
func _introduce(index: int, serial: int) -> void:
	population._homes[index].person = serial


## Aussehen und Name dieses Bewohners; nach einem Todesfall ist es ein anderer Mensch.
func profile(record: Dictionary) -> Dictionary:
	if not record.has("person"):
		return record.home.profile
	var result: Dictionary = record.home.profile.duplicate()
	result.seed = int(result.seed)+int(record.person)*7919
	result.owner = NAMES[posmod(int(result.seed),NAMES.size())]
	result.description = "Anwohner"
	return result


## Der Weg von der Straße durch die Tür. data ist frisch von population._spawn().
func walk_in(data: Dictionary) -> void:
	var record: Dictionary = data.record
	var visit: Dictionary = record.newcomer
	record.erase("newcomer")
	var site: Node3D = visit.site
	var avatar: Node3D = data.avatar
	avatar.global_position = visit.from
	site.ensure_ground_room()
	data.task = population.activity_at(record,population.clock.minutes)
	data.walking = []
	if visit.back and is_instance_valid(site.rear_door):
		var local := Vector3(float(site._plan.get("rear",0.0)),0.1,-site.footprint.y*0.5)
		var outside: Vector3 = population._ground(population._xy(site.to_global(local+Vector3.FORWARD*1.7)))
		var corner: Vector3 = site.to_global(Vector3((site.footprint.x*0.5+1.8)*(1.0 if site.to_local(visit.from).x>0.0 else -1.0),0.1,0))
		for step in population.roads.travel.foot_route(population._xy(visit.from),population._xy(corner)):
			data.walking.append(population._walk(population._pavement(step.at),step.controlled))
		for side in [site.footprint.y*0.5+1.7,-site.footprint.y*0.5-1.7]:
			var edge: Vector3 = site.to_local(corner)
			data.walking.append(population._walk(population._ground(population._xy(site.to_global(Vector3(edge.x,0.1,side))))))
		data.walking.append(population._walk(outside,false,site.rear_door))
		var hall: Vector3 = site.to_global(local+Vector3.BACK*1.4)
		data.walking.append(population._walk(hall,false,site.rear_door))
		if site.uses_generated_rooms():
			for step in site.pursuit_route(hall,population._inside(site)):
				data.walking.append(population._walk(step.p,false,step.tower.tower_door(step.floor,step.key) if step.has("tower") else step.door))
		else:
			data.walking.append(population._walk(population._inside(site)))
		data.location = site
	else:
		population._travel(data,site)
		# Gerade auf die Tür zu, nicht schräg gegen das Geländer.
		for i in data.walking.size():
			if data.walking[i].door==site.front_door and site.front_door:
				data.walking.insert(i,population._walk(population._ground(population._xy(site.to_global(Vector3(0,0.1,site.footprint.y*0.5+4.4))))))
				break
	data.arriving = population.clock.seconds()+110.0
	data.shopping = int(record.person)%3!=0


func _bag(data: Dictionary) -> void:
	# Der ausführliche Körper wird erst in der Nähe gebaut; vorher sähe man die Tüte ohnehin nicht.
	var body: Node3D = data.avatar.body
	if not is_instance_valid(body):
		return
	if is_instance_valid(data.get("bag")):
		# Hängt senkrecht an der Hand, egal wie der Arm schwingt.
		data.bag.global_transform = Transform3D(body.global_basis.orthonormalized()*Basis(Vector3.UP,PI*0.5),body._forearms[0].to_global(Vector3(0,-0.23,0))+Vector3.DOWN*0.26)
		return
	var bag := Props.pivot(body._forearms[0],Vector3(0,-0.42,0))
	var paper := Props.material(["#c9a36a","#dfe3e0","#7fae7a"][int(data.record.person)%3])
	Props.box(bag,Vector3(0.24,0.28,0.12),Vector3.ZERO,paper)
	for side in [-0.05,0.05]:
		Props.box(bag,Vector3(0.012,0.12,0.012),Vector3(side,0.20,0),paper)
	Props.box(bag,Vector3(0.05,0.16,0.05),Vector3(0.05,0.18,0),Props.material("#b98a4e"))
	data.bag = bag


## Beschriftung, solange er unterwegs ist. Drinnen stellt er die Tüte ab.
func label(data: Dictionary) -> String:
	if data.walking.is_empty() or population.clock.seconds()>float(data.arriving):
		data.erase("arriving")
		if not data.walking.is_empty() and not data.location.inside_footprint(data.avatar.global_position,0.1) and not _seen(data.avatar.global_position):
			# Unterwegs hängen geblieben, und niemand sieht hin.
			data.walking = []
			data.avatar.global_position = population._inside(data.location)
		if is_instance_valid(data.get("bag")):
			data.bag.queue_free()
		data.erase("bag")
		return ""
	if data.shopping:
		_bag(data)
	return "Kommt vom Einkaufen" if data.shopping else "Kommt nach Hause" if data.location==data.record.home else "Kommt zu Besuch"
