extends RefCounted

const Fixture := preload("res://city_fixture.gd")
const Props := preload("res://prop_mesh.gd")
const Station := preload("res://county_casino_station.gd")
const Decor := preload("res://county_casino_decor.gd")
const GOLD := "#d2ab5d"
const DARK := "#272232"
const GAMES := ["Blackjack", "Spielautomaten", "Roulette", "Craps"]


static func furnish(site: Node3D) -> void:
	var half: Vector2 = site.footprint / 2.0
	var decor := Decor.new()
	decor.exterior(site)
	_entry_doors(site.front_door)
	for floor_index in site.storeys + 1:
		var y: float = site.floor_height(floor_index)
		var top: bool = floor_index == site.storeys
		var title: String = ["SPIELHALLE", "SPIELTISCHE", "VIP-SALON", "TRESOR"][floor_index]
		_sign(site, title, Vector3(half.x - 4.0, y + 2.6, 4))
		var ceiling: float = site.floor_height(floor_index + 1) - 0.035
		var pillar_height := ceiling - y
		decor.interior(site, floor_index, y, ceiling)
		for side in [-1, 1]:
			for z in [-9.0, 0.0, 9.0]:
				site._box(Vector3(side * (half.x - 5), y + pillar_height * 0.5, z), Vector3(0.55, pillar_height, 0.55), DARK, true)
		for x in [-12.0, 0.0, 12.0]:
			site._box(Vector3(x, y + 3.04, 0), Vector3(3.2, 0.12, 0.46), "#ffddb0")
			var light := OmniLight3D.new()
			light.position = Vector3(x, y + 2.85, 0)
			light.light_color = Color("#ffe4bb")
			light.light_energy = 1.0
			light.omni_range = 12.0
			light.distance_fade_enabled = true
			light.distance_fade_begin = 25.0
			site.add_child(light)
		if top:
			_vault(site, y)
			continue
		for game in [0,2,3]:
			var center := Vector3(-12.0 + 8.0 * game, y, -5.0)
			for row in 2:
				var station := center + Vector3(0, 0, row * 12.0)
				_table(site, station, game)
				_station(site,floor_index,game,row,station)
		for index in 9:
			_slot(site,floor_index,index,Vector3(-16.0+index*4.0,y,-half.y+0.69),1.0)
		for index in 4:
			var x: float = [-16.0,-5.0,4.0,15.0][index]
			_slot(site,floor_index,index+9,Vector3(x,y,half.y-0.69),-1.0)
	_sign(site, "COUNTY GRAND CASINO", Vector3(0, 4.07, half.y + 0.59))


static func _station(site: Node3D, floor_index: int, game: int, row: int, at: Vector3, facing := 1.0) -> void:
	var sign := _sign(site,GAMES[game] + "  [E]",at+Vector3(0,2.26,0.18*facing))
	var marker := Station.new()
	marker.name = "CasinoStation_%d_%d_%d" % [floor_index,game,row]
	marker.position = at+Vector3(0,0,1.52*facing)
	if facing < 0:
		sign.rotation.y = PI
		marker.rotation.y = PI
	site.add_child(marker)
	marker.build(game)


static func _slot(site: Node3D, floor_index: int, index: int, at: Vector3, facing: float) -> void:
	site._box(at+Vector3(0,0.86,0),Vector3(1.20,1.72,0.83),DARK,true)
	site._box(at+Vector3(0,1.25,0.43*facing),Vector3(0.83,0.42,0.04),GOLD)
	for x in [-0.244,0.0,0.244]:
		site._box(at+Vector3(x,1.25,0.455*facing),Vector3(0.218,0.34,0.018),"#f3e7d0")
	site._box(at+Vector3(0,0.86,0.47*facing),Vector3(0.86,0.10,0.14),"#81394e")
	_station(site,floor_index,1,index,at,facing)


static func _entry_doors(fixture: Node3D) -> void:
	fixture.set_meta("casino_entrance",true)
	var leaf: Node3D = fixture.door
	for child in leaf.get_children():
		if child is MeshInstance3D:
			child.hide()
	var brass := Props.material("#d2ab5d",0.58,0.28)
	var wood := Props.material("#36273a")
	var glass := Props.material("#658a91",0.0,0.20).duplicate() as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.39
	var width: float = fixture.doorway_width
	for side in [0,1]:
		var center: float = width * (0.25 + 0.5 * side)
		Props.box(leaf,Vector3(width * 0.49,0.78,0.10),Vector3(center,0.39,0),wood)
		Props.box(leaf,Vector3(width * 0.49,1.61,0.038),Vector3(center,1.57,0),glass)
		for edge in [-1,1]:
			Props.box(leaf,Vector3(0.063,2.55,0.13),Vector3(center+edge*(width*0.25-0.035),1.275,0),brass)
		for y in [0.09,0.77,1.92,2.50]:
			Props.box(leaf,Vector3(width*0.49,0.075,0.13),Vector3(center,y,0),brass)
		for face in [-1,1]:
			var handle_x: float = width / 2.0 + (side * 2 - 1) * 0.13
			Props.box(leaf,Vector3(0.075,0.46,0.085),Vector3(handle_x,1.13,face*0.11),brass)
			var diamond := Props.box(leaf,Vector3(0.29,0.29,0.035),Vector3(center,1.55,face*0.048),brass)
			diamond.rotation.z = PI / 4.0


static func _table(site: Node3D, at: Vector3, game: int) -> void:
	site._box(at + Vector3.UP * 0.44, Vector3(2.9, 0.88, 1.25), DARK, true)
	site._box(at + Vector3.UP * 0.92, Vector3(3.2, 0.12, 1.58), GOLD, true)
	site._box(at + Vector3.UP * 0.99, Vector3(2.95, 0.04, 1.33), "#286352")
	for side in [-1, 1]:
		site._box(at + Vector3(side * 1.03, 0.42, 1.7), Vector3(0.52, 0.84, 0.52), "#803c52", true)
	if game == 2:
		var wheel := CylinderMesh.new()
		wheel.top_radius = 0.48
		wheel.bottom_radius = 0.50
		wheel.height = 0.13
		var props := preload("res://prop_mesh.gd")
		props.piece(site, wheel, at + Vector3(-0.88, 1.06, 0), props.material("#654332"))


static func _vault(site: Node3D, y: float) -> void:
	var wall := "#616673"
	for side in [-1, 1]:
		site._box(Vector3(side * 7.0, y + 1.55, -8.0), Vector3(0.32, 3.10, 10.0), wall, true)
		site._box(Vector3(side * 4.0, y + 1.55, -3.0), Vector3(6.0, 3.10, 0.32), wall, true)
	site._box(Vector3(0, y + 1.55, -13.0), Vector3(14.0, 3.10, 0.32), wall, true)
	site._box(Vector3(0, y + 2.79, -3.0), Vector3(2.0, 0.62, 0.32), wall, true)
	var door: Node3D = site.add_door(site, Vector3(0, y, -3.0), 0.0, 2.0, 2.48)
	door.set_meta("restricted_room", true)
	var safe := Fixture.new()
	safe.name = "CasinoSafe"
	safe.position = Vector3(0, y, -11.8)
	site.add_child(safe)
	safe.build("safe", 231, "casino", &"gold_ingot")
	safe.scale = Vector3(2.5, 2.0, 1.65)
	_sign(site, "ZUTRITT NUR FÜR PERSONAL", Vector3(0, y + 2.54, -2.80))


static func _sign(site: Node3D, title: String, at: Vector3) -> Label3D:
	var sign := Label3D.new()
	sign.text = title
	sign.position = at
	sign.font_size = 56
	sign.pixel_size = 0.012 if title == "COUNTY GRAND CASINO" else 0.0045
	sign.modulate = Color(GOLD)
	sign.outline_size = 4
	sign.visibility_range_end = 210 if title == "COUNTY GRAND CASINO" else 24
	site.add_child(sign)
	return sign
