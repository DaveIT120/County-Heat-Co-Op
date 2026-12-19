extends RefCounted

const Fixture := preload("res://city_fixture.gd")
const Stool := preload("res://casino_stool.gd")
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
	_stockroom(site,half)
	for floor_index in site.storeys + 1:
		var y: float = site.floor_height(floor_index)
		var top: bool = floor_index == site.storeys
		var title: String = ["SPIELHALLE", "SPIELTISCHE", "VIP-SALON", "TRESOR"][floor_index]
		var ceiling: float = site.floor_height(floor_index + 1) - 0.035 - (0.12 if top else 0.18)
		_plaque(site,title,Vector3(half.x-5,y+2.38,0.33),2.65,1.0)
		var pillar_height := ceiling - y
		decor.interior(site, floor_index, y, ceiling)
		for side in [-1, 1]:
			for z in [-9.0, 0.0, 9.0]:
				if floor_index==0 and side==1 and z==-9.0:
					continue
				site._box(Vector3(side * (half.x - 5), y + pillar_height * 0.5, z), Vector3(0.55, pillar_height, 0.55), DARK, true)
		for x in [-12.0, 0.0, 12.0]:
			var light := OmniLight3D.new()
			light.position = Vector3(x, ceiling - 0.22, 0)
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
		for index in range(6 if floor_index==0 else 9):
			_slot(site,floor_index,index,Vector3(-16.0+index*4.0,y,-half.y+0.69),1.0)
		for index in 4:
			var x: float = [-16.0,-5.0,4.0,15.0][index]
			_slot(site,floor_index,index+9,Vector3(x,y,half.y-0.69),-1.0)
	_sign(site, "COUNTY GRAND CASINO", Vector3(0, 4.07, half.y + 0.59))


static func _plaque(site: Node3D, text: String, center: Vector3, width: float, facing: float) -> void:
	site._box(center,Vector3(width,0.46,0.12),GOLD)
	site._box(center,Vector3(width-0.06,0.40,0.14),DARK)
	for face in [facing,-facing]:
		var label := _sign(site,text,center+Vector3.BACK*0.078*face)
		label.pixel_size = 0.0036
		label.double_sided = false
		if face<0:
			label.rotation.y = PI


static func _station(site: Node3D, floor_index: int, game: int, row: int, at: Vector3, facing := 1.0) -> void:
	var height := 1.94 if game==1 else 2.47
	var width := 2.30 if game==1 else 2.05
	var center := at+Vector3(0,height,0)
	_plaque(site,GAMES[game]+"  [E]",center,width,facing)
	if game!=1:
		var ceiling: float = site.floor_height(floor_index+1)-0.215
		var drop := ceiling-center.y
		for side in [-1,1]:
			site._box(center+Vector3(side*0.77,drop/2,0),Vector3(0.036,drop,0.036),GOLD)
	var marker := Station.new()
	marker.name = "CasinoStation_%d_%d_%d" % [floor_index,game,row]
	marker.position = at+Vector3(0,0,1.52*facing)
	if facing < 0:
		marker.rotation.y = PI
	site.add_child(marker)
	marker.build(game)


static func _slot(site: Node3D, floor_index: int, index: int, at: Vector3, facing: float) -> void:
	site._box(at+Vector3(0,0.86,0),Vector3(1.20,1.72,0.83),DARK,true)
	site._box(at+Vector3(0,1.25,0.43*facing),Vector3(0.83,0.42,0.04),GOLD)
	for x in [-0.244,0.0,0.244]:
		site._box(at+Vector3(x,1.25,0.455*facing),Vector3(0.218,0.34,0.018),"#f3e7d0")
	site._box(at+Vector3(0,0.86,0.47*facing),Vector3(0.86,0.10,0.14),"#81394e")
	Stool.place(site,at+Vector3(0,0.035,1.12*facing),0.0 if facing>0 else PI,0.56)
	_station(site,floor_index,1,index,at,facing)


static func _stockroom(site: Node3D, half: Vector2) -> void:
	var y: float = site.floor_height(0)+0.05
	var height: float = site.floor_height(1)-y-0.10
	var back := -half.y
	var front := back+4.6
	var left := half.x-12.0
	var entry := (left+half.x)*0.5
	var side := back+2.35
	site.set_meta("bar_position",Vector3(entry,y,front+2.4))
	# Both openings are 1.8 m wide, with clear aisles for carrying a case.
	for span in [Vector2(left,entry-0.9),Vector2(entry+0.9,half.x)]:
		var mid: float = (span.x+span.y)/2
		site._box(Vector3(mid,y+height/2,front),Vector3(span.y-span.x,height,0.18),DARK,true)
	for span in [Vector2(back,side-0.9),Vector2(side+0.9,front)]:
		site._box(Vector3(left,y+height/2,(span.x+span.y)/2),Vector3(0.18,height,span.y-span.x),DARK,true)
	var lintel := height-2.42
	site._box(Vector3(entry,y+height-lintel/2,front),Vector3(1.8,lintel,0.18),DARK,true)
	site._box(Vector3(left,y+height-lintel/2,side),Vector3(0.18,lintel,1.8),DARK,true)
	var service: Node3D = site.add_door(site,Vector3(entry,y,front),PI,1.8,2.42)
	var staff: Node3D = site.add_door(site,Vector3(left,y,side),PI/2,1.8,2.42)
	for door in [service,staff]:
		door.set_meta("casino_stockroom",true)
		for edge in [-1,1]:
			Props.box(door,Vector3(0.085,2.48,0.24),Vector3(edge*0.94,1.24,0),Props.material(GOLD,0.55))
		Props.box(door,Vector3(1.97,0.085,0.24),Vector3(0,2.47,0),Props.material(GOLD,0.55))
		var face := -1
		Props.box(door.door,Vector3(1.53,0.34,0.024),Vector3(0.9,1.59,face*0.062),Props.material("#201b29"))
		var plaque := _sign(door.door,"Nur für Personal" if door==staff else "Getränkelager",Vector3(0.9,1.59,face*0.08))
		plaque.pixel_size = 0.0028
		plaque.rotation.y = PI
	for level in [2.64,height-0.13]:
		site._box(Vector3(left-0.10,y+level,side),Vector3(0.06,0.055,4.6),GOLD)
		site._box(Vector3(left+6,y+level,front+0.10),Vector3(12,0.055,0.06),GOLD)
	site._box(Vector3(left+6,y+0.005,side),Vector3(11.76,0.035,4.34),"#58434a")
	site._box(Vector3(half.x-0.18,y+height/2,side),Vector3(0.10,height,4.36),"#473445",true)
	var stock: Array[Node3D] = []
	for bay in 3:
		var x := left+2.05+bay*3.6
		for edge in [-1,1]:
			site._box(Vector3(x+edge*1.48,y+1.12,back+0.67),Vector3(0.09,2.24,0.94),"#46312a",true)
		for level in [0.24,1.08,1.92]:
			site._box(Vector3(x,y+level,back+0.67),Vector3(2.94,0.09,0.94),"#986844",true)
			site._box(Vector3(x,y+level,back+1.15),Vector3(2.94,0.045,0.03),GOLD)
		for row in 2:
			for column in 3:
				var crate := Fixture.new()
				crate.position = Vector3(x+(column-1)*0.92,y+0.47+row*0.84,back+0.79)
				site.add_child(crate)
				var item: StringName = [&"wine_case",&"whisky_case",&"champagne_case"][bay]
				crate.build("loose",stock.size(),"casino",item)
				stock.append(crate)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x,y+2.68,side)
		lamp.light_color = Color("#ffdaae")
		lamp.omni_range = 3.7
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 12
		site.add_child(lamp)
	site.set_meta("drink_cases",stock)


static func _entry_doors(fixture: Node3D) -> void:
	fixture.set_meta("casino_entrance",true)
	for child in fixture.door.get_children():
		if child is MeshInstance3D:
			child.hide()
	var brass := Props.material("#d2ab5d",0.58,0.28)
	var wood := Props.material("#36273a")
	var glass := Props.material("#658a91",0.0,0.20).duplicate() as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.39
	var width: float = fixture.doorway_width
	fixture._swing.get_child(0).free()
	fixture.second_leaf = Props.pivot(fixture,Vector3(width/2,0,0))
	for side in [0,1]:
		var leaf: Node3D = fixture.door if side==0 else fixture.second_leaf
		var direction := 1.0 if side==0 else -1.0
		var center := direction * width * 0.25
		var body: StaticBody3D = fixture._swing if side==0 else StaticBody3D.new()
		if side==1:
			leaf.add_child(body)
			body.set_meta("interaction",fixture.action)
		Props.solid_box(body,Vector3(width/2,2.55,0.095),Vector3(center,1.275,0))
		leaf.rotation.y = direction * 1.53 if fixture.opened else 0.0
		Props.box(leaf,Vector3(width * 0.49,0.78,0.10),Vector3(center,0.39,0),wood)
		Props.box(leaf,Vector3(width * 0.49,1.61,0.038),Vector3(center,1.57,0),glass)
		for edge in [-1,1]:
			Props.box(leaf,Vector3(0.063,2.55,0.13),Vector3(center+edge*(width*0.25-0.035),1.275,0),brass)
		for y in [0.09,0.77,1.92,2.50]:
			Props.box(leaf,Vector3(width*0.49,0.075,0.13),Vector3(center,y,0),brass)
		for face in [-1,1]:
			var handle_x: float = direction * (width / 2.0 - 0.13)
			Props.box(leaf,Vector3(0.075,0.46,0.085),Vector3(handle_x,1.13,face*0.11),brass)
			var diamond := Props.box(leaf,Vector3(0.29,0.29,0.035),Vector3(center,1.55,face*0.048),brass)
			diamond.rotation.z = PI / 4.0


static func _table(site: Node3D, at: Vector3, game: int) -> void:
	site._box(at + Vector3.UP * 0.44, Vector3(2.9, 0.88, 1.25), DARK, true)
	site._box(at + Vector3.UP * 0.92, Vector3(3.2, 0.12, 1.58), GOLD, true)
	site._box(at + Vector3.UP * 0.99, Vector3(2.95, 0.04, 1.33), "#286352")
	for side in [-1, 1]:
		var seat := at + Vector3(side * 1.03, 0.03, 1.7)
		Stool.place(site,seat,side*0.18)
		site._solid(Transform3D(Basis.IDENTITY,seat+Vector3.UP*0.39),Vector3(0.52,0.78,0.52))
	if game == 0:
		Stool.place(site,at+Vector3(0,0.035,1.64),0.0,0.56)
	if game == 2:
		var wheel := CylinderMesh.new()
		wheel.top_radius = 0.48
		wheel.bottom_radius = 0.50
		wheel.height = 0.13
		var props := preload("res://prop_mesh.gd")
		props.piece(site, wheel, at + Vector3(-0.88, 1.06, 0), props.material("#654332"))


static func _vault(site: Node3D, y: float) -> void:
	var wall := "#262231"
	for face in [-1,1]:
		for height in [0.18,2.88]:
			site._box(Vector3(0,y+height,-13+face*0.17),Vector3(13.96,0.05,0.025),GOLD)
			for side in [-1,1]:
				site._box(Vector3(side*4.0,y+height,-3+face*0.17),Vector3(5.96,0.05,0.025),GOLD)
				site._box(Vector3(side*(7+face*0.17),y+height,-8),Vector3(0.025,0.05,9.96),GOLD)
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
	sign.double_sided = false
	sign.text = title
	sign.position = at
	sign.font_size = 56
	sign.pixel_size = 0.012 if title == "COUNTY GRAND CASINO" else 0.0045
	sign.modulate = Color(GOLD)
	sign.outline_size = 4
	sign.visibility_range_end = 210 if title == "COUNTY GRAND CASINO" else 24
	site.add_child(sign)
	return sign
