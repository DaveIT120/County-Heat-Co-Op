extends Node3D
## Die erste eigene Bude: Jeder Spieler bekommt zum Start eine kleine Wohnung der Altstadt (row_house.gd) mit Bett,
## Kommode, Küchenzeile und Radio. Sie zählt wie ein gekauftes Haus (property_owners), also gehen Lagern, Schlafen,
## Möbel bestellen und /home dort genauso. Hier wacht man auch nach dem Tod wieder auf.

const Row := preload("res://row_house.gd")
const TITLE := "Deine erste Bude"
var world: Node3D
var _sorted: Array = []


func setup(owner: Node3D) -> void:
	world = owner
	name = "Starter"


static func index_of(key: String) -> int:
	return int(key.trim_prefix("row_")) if key.begins_with("row_") else -1


## Kleine Wohnungen in der Nähe des alten Startplatzes, mit Bad dahinter und freiem Weg vor der Tür.
func _flats() -> Array:
	if _sorted.is_empty():
		var town: Node3D = world.city.infill
		var start := Vector2(-47.5,15.6)
		for index in town.houses.size():
			var house: Array = town.houses[index]
			var w := float(house[2])
			var d := float(house[3])
			if Row.style_for(w,d,int(house[5]))[0]!=Row.FLAT or w<5.0 or w>7.6 or d<5.9 or d<w:
				continue
			_sorted.append([start.distance_to(Vector2(float(house[0]),float(house[1]))),index])
		_sorted.sort()
	return _sorted


## Wohnung eines Spielers, "" wenn er keine hat.
func key_for(profile_id: String) -> String:
	for key: String in world.property_owners:
		if world.property_owners[key].get("starter",false) and world.property_owners[key].id==profile_id:
			return key
	return ""


## Nur Host: Wohnung zuteilen, falls der Spieler noch keine hat.
func grant(peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if not multiplayer.is_server() or not player or player.appearance.is_empty() or key_for(str(player.appearance.id))!="":
		return
	for entry in _flats():
		var key := "row_%04d" % int(entry[1])
		if world.property_owners.has(key):
			continue
		var row: Node3D = world.city.infill.open(world.city,int(entry[1]),world.clock.layout_epoch())
		var owners: Dictionary = world.property_owners.merged({key:{"id":player.appearance.id,"name":player.appearance.name,
			"color":preload("res://county_profiles.gd").badge(player.appearance),"title":TITLE,"starter":true,"furniture":_furniture(row)}})
		world._receive_property_owners(owners)
		if not multiplayer.get_peers().is_empty():
			world._receive_property_owners.rpc(world.property_owners)
		return


## Von coop._receive_property_owners: Eigene Wohnungen der Altstadt bleiben immer gebaut.
func hold(key: String, owned: bool) -> void:
	var index := index_of(key)
	if index<0 or index>=world.city.infill.houses.size():
		return
	if owned:
		var row: Node3D = world.city.infill.open(world.city,index,world.clock.layout_epoch())
		row.set_meta("pinned",true)
		row.profile.title = TITLE
		world.city.estate_listings[key] = row
	elif world.city.infill.rows.has(index):
		world.city.infill.rows[index].remove_meta("pinned")
		world.city.estate_listings.erase(key)


## Ort vor dem eigenen Bett, INF ohne Wohnung.
func bedside(profile_id: String) -> Transform3D:
	var key := key_for(profile_id)
	if key=="":
		return Transform3D(Basis.IDENTITY,Vector3.INF)
	var row := world.city.get_node_or_null(NodePath(key)) as Node3D
	var main: Rect2 = row.generated_floor(0).rooms[0].rect
	return row.global_transform*Transform3D(Basis(Vector3.UP,-PI*0.5),Vector3(main.position.x+1.75,0.10,main.position.y+1.55))


func bed(profile_id: String) -> Transform3D:
	var row := world.city.get_node_or_null(NodePath(key_for(profile_id))) as Node3D
	var main: Rect2 = row.generated_floor(0).rooms[0].rect
	return row.global_transform*Transform3D(Basis.IDENTITY,Vector3(main.position.x+0.60,0.10,main.position.y+1.14))


## Aufwachen in der eigenen Wohnung; false, wenn es keine gibt.
func wake(player: CharacterBody3D) -> bool:
	var spot := bedside(str(player.appearance.get("id","")))
	if not spot.origin.is_finite():
		return false
	player.teleport_on_foot(spot.origin+Vector3.UP*0.93)
	player._view_yaw = spot.basis.get_euler().y
	player.rotation.y = player._view_yaw
	return true


## Einrichtung: [Stück, Ort im Haus, Drehung]. Rückseite ist +z der Möbel, sie schauen nach -z.
func _furniture(row: Node3D) -> Array:
	var plan: Dictionary = row.generated_floor(0)
	var main: Rect2 = plan.rooms[0].rect
	var back: Rect2 = plan.rooms[1].rect if plan.rooms.size()>1 else Rect2()
	var x0 := main.position.x
	var x1 := main.end.x
	var z0 := main.position.y
	var z1 := main.end.y
	var y := 0.083
	var list := [
		["single_bed",Vector3(x0+0.60,y,z0+1.14),PI],
		["nightstand",Vector3(x0+0.32,y,z0+2.48),-PI*0.5],
		["radio",Vector3(x0+0.32,y+0.60,z0+2.48),-PI*0.5],
		["rug",Vector3((x0+x1)*0.5,y,(z0+z1)*0.5+0.1),0.0],
		["wardrobe",Vector3(x1-0.36,y,z1-0.98),PI*0.5],
		["kitchen_sink",Vector3(x1-0.38,y,z0+0.68),PI*0.5],
		["oven",Vector3(x1-0.38,y,z0+1.56),PI*0.5],
		["floor_lamp",Vector3(x0+0.32,y,z1-0.34),0.0],
		["light_switch",Vector3(0.98,1.16,z1-0.03),0.0],
	]
	if back.has_area():
		list.append(["toilet",Vector3(back.position.x+0.42,y,back.position.y+0.44),PI])
		list.append(["basin",Vector3(back.position.x+1.30,y,back.position.y+0.32),PI])
		list.append(["shower",Vector3(back.end.x-0.54,y,back.position.y+0.54),PI])
	var result := []
	for i in list.size():
		var entry := {"item":list[i][0],"at":row.to_global(list[i][1]),"yaw":list[i][2],"built":-100.0,"id":randi()}
		if entry.item=="radio":
			entry.tune = 1
		if entry.item=="floor_lamp":
			entry.on = true
		result.append(entry)
	return result
