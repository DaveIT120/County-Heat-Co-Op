extends RefCounted

const Fixture := preload("res://city_fixture.gd")
const Stool := preload("res://casino_stool.gd")
const Props := preload("res://prop_mesh.gd")
const Station := preload("res://county_casino_station.gd")
const Decor := preload("res://county_casino_decor.gd")
const GOLD := "#d2ab5d"
const DARK := "#272232"
const Bank := preload("res://bank_interior.gd")
const ARCHIVE_LOOT := [&"cash_bundle", &"casino_chips", &"antique_coin", &"pearl_necklace", &"gold_watch"]
const VAULT_LOOT := [&"gold_watch", &"gold_ingot", &"diamond_ring", &"ruby_necklace"]
const GAMES := ["Blackjack", "Spielautomaten", "Roulette", "Craps"]


static func furnish(site: Node3D) -> void:
	var half: Vector2 = site.footprint / 2.0
	var decor := Decor.new()
	decor.exterior(site)
	_entry_doors(site.front_door)
	_stockroom(site,half)
	var floor_visuals := []
	site.set_meta("casino_floor_visuals", floor_visuals)
	for floor_index in site.storeys + 1:
		var y: float = site.floor_height(floor_index)
		var top: bool = floor_index == site.storeys
		var title: String = ["SPIELHALLE", "SPIELTISCHE", "VIP-SALON", "TRESOR"][floor_index]
		var ceiling: float = site.floor_height(floor_index + 1) - 0.035 - (0.12 if top else 0.18)
		_plaque(site,title,Vector3(half.x-5,y+2.38,0.33),2.65,1.0)
		var pillar_height := ceiling - y
		decor.interior(site, floor_index, y, ceiling)
		var visuals: Array[Node3D] = [site.get_node("CasinoFloorDecor%d" % floor_index)]
		floor_visuals.append(visuals)
		for side in [-1, 1]:
			for z in [-9.0, 0.0, 9.0]:
				if z==-9.0 and (floor_index==site.storeys or (floor_index==0 and side==1)):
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
			var lockers := Node3D.new()
			lockers.name = "CasinoLockers"
			site.add_child(lockers)
			visuals.append(lockers)
			_executive_floor(site, y, lockers)
			_vault(site, y, lockers)
			continue
		# Keep station paths stable for RPCs. Only register the game visuals,
		# never lights, security, doors, collision shapes or vault fixtures.
		var first_game_child := site.get_child_count()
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
		for i in range(first_game_child, site.get_child_count()):
			var child := site.get_child(i)
			if child is Station or child is GeometryInstance3D:
				visuals.append(child)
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
	_plaque(site,GAMES[game]+"  [%s]" % preload("res://keybindings.gd").display_name(&"interact"),center,width,facing)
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
	# Alternate the dealer on opposite rows and across floors.
	var dealer_style := (floor_index + game)%2 if (row+floor_index+game)%2==0 else -1
	marker.build(game, dealer_style)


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


# Rooms face the open central corridor. The east edge stays clear for the stairs.
static func _suite(site: Node3D, at: Vector3, width: float, title: String, facing: float, rear: float) -> void:
	var half := width*0.5
	var wing := half-1.0
	# Keep the corridor doors fixed while the back walls meet the exterior.
	var depth := 5.0+rear
	var middle := (5.0-rear)*0.5*facing
	var wall := "#302437"
	site._box(at+Vector3(0,1.56,-rear*facing),Vector3(width,3.12,0.22),wall,true)
	for side in [-1,1]:
		var x: float = side*(half-0.11)
		var front: float = side*(1+wing*0.5)
		site._box(at+Vector3(x,1.56,middle),Vector3(0.22,3.12,depth),wall,true)
		site._box(at+Vector3(front,1.56,5*facing),Vector3(wing,3.12,0.22),wall,true)
		for height in [0.2,2.86]:
			site._box(at+Vector3(x,height,middle),Vector3(0.25,0.045,depth-0.02),GOLD)
			site._box(at+Vector3(front,height,5*facing),Vector3(wing,0.045,0.25),GOLD)
		site._box(at+Vector3(side*1.04,1.24,5*facing),Vector3(0.08,2.48,0.26),GOLD)
	site._box(at+Vector3(0,2.79,5*facing),Vector3(2,0.66,0.22),wall,true)
	site.add_door(site,at+Vector3(0,0,5*facing),0 if facing>0 else PI,2.0,2.46)
	_plaque(site,title,at+Vector3(0,2.70,5.15*facing),3.7,facing)
	site._box(at+Vector3(0,0.065,middle),Vector3(width-1.4,0.016,depth-1.8),GOLD)
	site._box(at+Vector3(0,0.076,middle),Vector3(width-1.5,0.014,depth-1.9),"#4c1c35")


# The cabinet is part of the building mesh. Each front has its own bank
# locker action and a thin collider just ahead of the cabinet collision.
static func _locker(site: Node3D, lockers: Node3D, at: Vector3, archive: bool) -> void:
	var number := lockers.get_child_count()+1
	var locker := Fixture.new()
	locker.name = "Locker%03d" % number
	locker.position = at
	lockers.add_child(locker)
	locker.kind = "deposit_locker"
	locker.action = Bank.locker_action(site,number)
	locker.set_meta("interaction",locker.action)
	locker.set_meta("number",number)
	locker.add_to_group(locker.action)
	var pool := ARCHIVE_LOOT if archive else VAULT_LOOT
	locker.set_meta("locker_loot",pool)
	locker.reward = pool[0]
	var width := 1.58 if archive else 0.98
	var height := 0.42 if archive else 0.45
	Props.solid_box(locker,Vector3(width,height,0.06),Vector3.ZERO)
	var hinge := 0.0 if archive else width*0.5
	if archive:
		locker.set_meta("drawer",true)
	locker.door = Props.pivot(locker,Vector3(-hinge,0,0))
	var steel := Props.material("#544b57" if archive else "#49535f",0.35)
	var front := Props.box(locker.door,Vector3(width,height,0.05),Vector3(hinge,0,0),steel)
	var handle := Props.box(locker.door,Vector3(0.38 if archive else 0.18,0.055,0.055),
		Vector3(hinge if archive else width*0.8,0,0.045),Props.material(GOLD,0.45))
	for mesh in [front,handle]:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var state := site.get_tree().get_first_node_in_group("city_loot_state")
	if state and state.states.get(locker.action,0)==1:
		locker.apply(1)


static func _executive_floor(site: Node3D, y: float, lockers: Node3D) -> void:
	# End the stair landing after the turn into the corridor.
	var edge: float = site.footprint.x*0.5-0.12
	var back_edge: float = site.footprint.y*0.5-0.15
	var landing: float = site.stair_run()*0.5+2.5
	var infill := Vector3((18.0+edge)*0.5,y+1.56,-(back_edge+landing)*0.5)
	site._box(infill,Vector3(edge-18.0,3.12,back_edge-landing),"#302437",true)
	for height in [0.2,2.86]:
		site._box(Vector3(infill.x,y+height,-landing),Vector3(edge-18.0,0.045,0.03),GOLD)
	var office := Vector3(12.75,y,-8)
	var rear: float = site.footprint.y*0.5-0.24-absf(office.z)
	_suite(site,office,10.5,"GESCHÄFTSFÜHRUNG",1,rear)
	site.set_meta("owner_office",Rect2(7.72,office.z-rear+0.11,10.06,rear+4.78))
	site.set_meta("owner_seat",office+Vector3(0,0.08,-0.65))
	site.set_meta("note_drop",office+Vector3(0,1.01,0.69))
	# High-backed leather chair and a walnut desk with a clear handover area.
	site._box(office+Vector3(0,0.34,-0.65),Vector3(0.75,0.52,0.71),DARK)
	site._box(office+Vector3(0,0.90,-1.02),Vector3(0.78,1.48,0.15),"#602237")
	site._box(office+Vector3(0,0.47,0.51),Vector3(3.45,0.8,0.89),"#462a2a",true)
	site._box(office+Vector3(0,0.86,0.51),Vector3(3.62,0.05,1.03),GOLD)
	site._box(office+Vector3(0,0.91,0.51),Vector3(3.66,0.07,1.06),DARK,true)
	for i in 5:
		var cash := office+Vector3(-1.32+0.20*i,0.98,0.53+0.13*(i%2))
		site._box(cash,Vector3(0.17,0.064,0.10),"#658b68")
		site._box(cash,Vector3(0.04,0.067,0.105),"#f6dfb4")
	site._box(office+Vector3(1.05,1.17,0.46),Vector3(0.72,0.45,0.07),"#171727",true)
	site._box(office+Vector3(1.05,1.18,0.50),Vector3(0.58,0.025,0.017),GOLD)
	_plaque(site,"COUNTY GRAND   /   DIREKTION",office+Vector3(0,1.95,-rear+0.22),5.4,1)
	for side in [-1,1]:
		var cabinet := office+Vector3(side*3.48,0,-rear+0.55)
		site._box(cabinet+Vector3.UP*1.35,Vector3(2.28,2.58,0.64),"#402433",true)
		for row in 4:
			site._box(cabinet+Vector3(0,0.49+row*0.52,0.34),Vector3(2.16,0.04,0.15),GOLD)
			for book in 9:
				var h := 0.27+((row*7+book*3)%5)*0.035
				site._box(cabinet+Vector3(-0.88+book*0.22,0.51+row*0.52+h/2,0.35),Vector3(0.18,h,0.13),["#275049","#792e42","#bd9351","#25263a"][(book+row)%4])
		var panel := office+Vector3(side*4.97,1.67,0.38)
		site._box(panel,Vector3(0.045,1.81,4.35),GOLD)
		site._box(panel-Vector3(side*0.03,0,0),Vector3(0.04,1.70,4.24),"#163638")
		for i in 11:
			site._box(panel+Vector3(-side*0.07,-0.36,-1.85+0.37*i),Vector3(0.04,0.37+0.14*((i*3)%7),0.29),"#bb9357")
	# Records room and boardroom off the same secured corridor.
	var archive_width: float = site.footprint.x*0.5-0.14-7.5
	var archive := Vector3(-7.5-archive_width*0.5,y,-8)
	_suite(site,archive,archive_width,"ARCHIV",1,rear)
	for x in [-5.25,-2.35,2.35,5.25]:
		for row in 4:
			var rack := archive+Vector3(x,0,-rear+1.25+row*3.15)
			site._box(rack+Vector3.UP*1.12,Vector3(1.7,2.1,0.72),DARK,true)
			for slot in 4:
				_locker(site,lockers,rack+Vector3(0,0.42+slot*0.46,0.39),true)
	var meeting := Vector3(0,y,8+(rear-5.0)*0.5)
	_suite(site,Vector3(0,y,8),14,"KONFERENZ",-1,rear)
	site._box(meeting+Vector3.UP*0.49,Vector3(6,0.82,1.68),DARK,true)
	site._box(meeting+Vector3.UP*0.91,Vector3(6.32,0.075,1.95),GOLD)
	site._box(meeting+Vector3.UP*0.96,Vector3(6.21,0.05,1.86),"#472639")
	for side in [-1,1]:
		for i in 4:
			var chair := meeting+Vector3(-2.25+i*1.5,0,side*1.49)
			site._box(chair+Vector3.UP*0.34,Vector3(0.61,0.52,0.57),"#532338",true)
			site._box(chair+Vector3(0,0.83,side*0.25),Vector3(0.61,0.89,0.11),"#532338")
	var screen := Vector3(0,y,8+rear)
	site._box(screen+Vector3(0,1.72,-0.24),Vector3(5.2,2.12,0.08),GOLD)
	site._box(screen+Vector3(0,1.72,-0.30),Vector3(5.08,2.02,0.06),"#181628")
	_plaque(site,"COUNTY GRAND   /   VIP",screen+Vector3(0,1.72,-0.40),4.5,-1)


static func _vault(site: Node3D, y: float, lockers: Node3D) -> void:
	var wall := "#262231"
	# Solid vault backing preserves the safe location and its persistent action ID.
	var backing: float = site.footprint.y*0.5-0.12-13.16
	site._box(Vector3(0,y+1.55,-13.16-backing*0.5),Vector3(15,3.10,backing),wall,true)
	for side in [-1,1]:
		site._box(Vector3(side*7.33,y+1.55,-8.08),Vector3(0.34,3.10,10.16),wall,true)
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
	door.set_meta("bank_gate", true)
	var safe := Fixture.new()
	safe.name = "CasinoSafe"
	safe.position = Vector3(0, y, -11.8)
	site.add_child(safe)
	safe.build("safe", 231, "casino", &"briefcase")
	safe.kind = "vault"
	safe.set_meta("gate",door)
	safe.set_meta("bonus_loot",[&"gold_ingot",&"ruby_necklace",&"diamond_ring",&"gold_ingot"])
	site.set_meta("bank_vault",safe)
	safe.scale = Vector3(2.5, 2.0, 1.65)
	_plaque(site,"TRESOR   /   PIN BEI DIREKTION",Vector3(0,y+2.72,-2.79),5.5,1)
	var keypad := Props.material("#d2ab5d",0.6)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.146
	wheel.outer_radius = 0.17
	Props.piece(safe.door,wheel,Vector3(0.47,0.52,0.13),keypad).rotation.x = PI/2
	for i in 3:
		Props.box(safe.door,Vector3(0.31,0.018,0.024),Vector3(0.47,0.52,0.13),keypad).rotation.z = i*PI/3
	Props.box(safe.door,Vector3(0.19,0.24,0.055),Vector3(0.83,0.55,0.12),Props.material(DARK))
	for side in [-1,1]:
		for i in 4:
			var rack := Vector3(side*(2.15+i*1.07),y,-12.24)
			site._box(rack+Vector3.UP*1.33,Vector3(1.05,2.60,0.76),DARK,true)
			for j in 5:
				_locker(site,lockers,rack+Vector3(0,0.33+0.5*j,0.41),false)
	for i in 9:
		Props.box(safe.door,Vector3(0.026,0.032,0.025),Vector3(0.79+0.04*(i%3),0.50+0.048*(i/3),0.16),keypad)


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
