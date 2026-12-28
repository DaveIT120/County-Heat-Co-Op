extends Node
## Deckung der Polizei: hinter Ecken und Wagen stellen, sich zum Schießen kurz hinauslehnen, auf freier Fläche
## hinlegen. Der Host sucht die Stelle aus, danach läuft alles auf jedem Rechner nach der gemeinsamen Uhr.

const Citizen := preload("res://city_resident.gd")
## Ein Durchgang hinter der Ecke: so lange draußen, den Rest in Deckung.
const CYCLE := 3.4
const OUT := 1.9
const NEAR := 5.5
const FAR := 36.0
const HIDDEN_PATIENCE := 7.0

var world: Node3D
var _next_search := 0.0
var posts := {}


func setup(owner: Node3D) -> void:
	world = owner


func reset_session() -> void:
	posts.clear()


## Haltung für diesen Schritt. Liefert die Stelle, an der er stehen soll, oder INF ohne Deckung.
func tend(officer: Citizen, suspect: CharacterBody3D, seen: Vector3, now: float) -> Vector3:
	var id := officer.get_instance_id()
	var post: Dictionary = posts.get(id,{})
	if post.is_empty():
		if multiplayer.is_server() and suspect and seen.is_finite():
			_look_for(officer,suspect,seen,now)
		return Vector3.INF
	if seen.is_finite():
		post.seen = seen
		post.last = now
	var gap := officer.global_position.distance_to(suspect.global_position) if suspect else INF
	if multiplayer.is_server() and (now>float(post.until) or gap<NEAR or gap>FAR+6.0 or now-float(post.last)>HIDDEN_PATIENCE or officer.impact_left>0.0):
		leave(officer)
		return Vector3.INF
	if now>float(post.until)+1.0:
		posts.erase(id)
		return Vector3.INF
	if officer.global_position.distance_to(post.at)>0.75:
		return post.at
	if post.kind=="low":
		officer.low_goal = 1.0
	else:
		if float(post.arrived)<0.0:
			post.arrived = now
		officer.peek_goal = float(post.side) if fposmod(now-float(post.arrived),CYCLE)<OUT else 0.0
	return officer.global_position


## Zuletzt gesehener Punkt, solange er gerade hinter der Ecke wartet.
func watching(officer: Citizen) -> Vector3:
	return posts.get(officer.get_instance_id(),{}).get("seen",Vector3.INF)


## Darf jetzt schießen: ganz draußen oder fertig hingelegt.
func ready_to_fire(officer: Citizen) -> bool:
	var post: Dictionary = posts.get(officer.get_instance_id(),{})
	return post.is_empty() or (officer.low>0.95 if post.kind=="low" else absf(officer.peek)>=absf(float(post.side))-0.05 or officer.global_position.distance_to(post.at)>0.75)


func leave(officer: Citizen) -> void:
	_set_post(world.population.get_path_to(officer),{})
	officer.set_meta("cover_next",world.clock.seconds()+randf_range(2.5,5.0))
	if not multiplayer.get_peers().is_empty():
		_set_post.rpc(world.population.get_path_to(officer),{})


@rpc("authority","call_remote","reliable")
func _set_post(path: NodePath, post: Dictionary) -> void:
	var officer := world.population.get_node_or_null(path) as Citizen
	if not officer:
		return
	if post.is_empty():
		posts.erase(officer.get_instance_id())
		return
	post["arrived"] = -1.0
	post["last"] = world.clock.seconds()
	posts[officer.get_instance_id()] = post


func _look_for(officer: Citizen, suspect: CharacterBody3D, seen: Vector3, now: float) -> void:
	if now<_next_search or now<float(officer.get_meta("cover_next",0.0)):
		return
	var gap := officer.global_position.distance_to(suspect.global_position)
	if gap<NEAR+2.0 or gap>FAR or officer.has_meta("stationary") or is_instance_valid(officer.seated_car) or officer.response_uniform=="swat_shield":
		return
	_next_search = now+0.12
	officer.set_meta("cover_next",now+randf_range(1.6,3.6))
	if posts.size()>40:
		for id in posts.keys():
			if not is_instance_valid(instance_from_id(id)):
				posts.erase(id)
	var post := find(officer.global_position,seen,officer.get_rid())
	if post.is_empty() and gap>13.0 and randf()<0.30 and _flat(officer):
		post = {"kind":"low","at":officer.global_position,"side":0.0}
	if post.is_empty():
		return
	for other in posts:
		if posts[other].at.distance_squared_to(post.at)<1.2:
			return
	post["until"] = now+(randf_range(5.0,9.0) if post.kind=="low" else randf_range(10.0,18.0))
	post["seen"] = seen
	var path: NodePath = world.population.get_path_to(officer)
	_set_post(path,post.duplicate())
	if not multiplayer.get_peers().is_empty():
		_set_post.rpc(path,post)


## Eine Stelle in der Nähe, an der der Körper verdeckt ist, der hinausgelehnte Kopf den Gesuchten aber sieht.
func find(feet: Vector3, seen: Vector3, own: RID) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(feet,feet,1,[own])
	var turn := randf()*TAU
	for i in 10:
		var way := Vector3.FORWARD.rotated(Vector3.UP,turn+TAU*float(i)*0.382)
		var at := feet+way*(0.0 if i==0 else 0.9+float(i%5)*0.75)
		var toward := (seen-at).slide(Vector3.UP).normalized()
		var right := toward.cross(Vector3.UP)
		# Steht etwas dicht vor ihm, brusthoch und kniehoch?
		ray.from = at+Vector3.UP*1.15
		ray.to = ray.from+(seen-ray.from).limit_length(1.9)
		if space.intersect_ray(ray).is_empty():
			continue
		ray.from = at+Vector3.UP*0.6
		ray.to = ray.from+toward*1.9
		if space.intersect_ray(ray).is_empty():
			continue
		if i>0:
			ray.from = feet+Vector3.UP*0.6
			ray.to = at+Vector3.UP*0.6+way*0.35
			if not space.intersect_ray(ray).is_empty():
				continue
			ray.from = at+Vector3.UP*0.5
			ray.to = at+Vector3.DOWN*0.4
			var floor_hit := space.intersect_ray(ray)
			if floor_hit.is_empty() or absf(floor_hit.position.y-feet.y)>0.35:
				continue
			at = floor_hit.position
		for reach: float in [1.0,1.8]:
			for side: float in [1.0,-1.0]:
				var out := 0.33+(reach-1.0)*0.34
				ray.from = at+Vector3.UP*1.0
				ray.to = at+Vector3.UP*1.30+right*side*(out+0.12)
				if not space.intersect_ray(ray).is_empty():
					continue
				ray.from = at+Vector3.UP*1.30+right*side*out
				ray.to = seen
				if space.intersect_ray(ray).is_empty():
					return {"kind":"peek","at":at,"side":side*reach}
	return {}


## Genug Platz, um sich hinzulegen.
func _flat(officer: Citizen) -> bool:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var low := officer.global_position+Vector3.UP*0.35
	for reach: float in [1.4,-1.1]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(low,low-officer.global_basis.z*reach,1,[officer.get_rid()])).is_empty():
			return false
	return true
