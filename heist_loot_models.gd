extends RefCounted

const Props := preload("res://prop_mesh.gd")
const STEEL := "#9cabaa"
const DARK := "#30383c"
const GOLD := "#dcb152"
const WHITE := "#e6e1d1"
const WOOD := "#865737"
const BLUE := "#487c92"
const RED := "#b74641"

static func box(root: Node3D, size: Vector3, pos: Vector3, color: String) -> void:
	Props.box(root,size,pos,Props.material(color))

static func disc(root: Node3D, radius: float, height: float, pos: Vector3, color: String) -> void:
	Props.cylinder(root,radius,height,pos,Props.material(color))

static func build(root: Node3D, id: StringName) -> void:
	match id:
		&"small_painting":
			box(root,Vector3(.44,.30,.035),Vector3.ZERO,GOLD)
			box(root,Vector3(.40,.26,.04),Vector3.ZERO,BLUE)
			box(root,Vector3(.40,.10,.045),Vector3.DOWN*.08,"#5a7758")
		&"pearl_necklace",&"ruby_necklace",&"diamond_ring":
			var radius := .035 if id==&"diamond_ring" else .095
			var ring := TorusMesh.new()
			ring.inner_radius = radius*.86
			ring.outer_radius = radius
			ring.rings = 16
			ring.ring_segments = 6
			Props.piece(root,ring,Vector3.ZERO,Props.material(GOLD,.65))
			var count := 1 if id==&"diamond_ring" else 12
			for i in count:
				var pos := Vector3(cos(TAU*i/count),0,sin(TAU*i/count))*radius
				Props.ellipsoid(root,Vector3.ONE*.014,pos,Props.material(RED if id==&"ruby_necklace" else WHITE))
		&"police_badge",&"scarab_amulet",&"luxury_car_key":
			Props.ellipsoid(root,Vector3(.034,.012,.05),Vector3.ZERO,Props.material(GOLD if id!=&"luxury_car_key" else DARK))
			Props.ellipsoid(root,Vector3(.020,.009,.031),Vector3.UP*.010,Props.material(BLUE if id!=&"luxury_car_key" else STEEL))
		&"antique_coin",&"casino_chips",&"roulette_wheel":
			var radius := .30 if id==&"roulette_wheel" else .032
			disc(root,radius,.034,Vector3.ZERO,WOOD if id==&"roulette_wheel" else GOLD)
			disc(root,radius*.84,.012,Vector3.UP*.020,DARK if id!=&"antique_coin" else GOLD)
			for i in 8:
				var pos := Vector3(cos(i*TAU/8),0,sin(i*TAU/8))*radius*.77
				disc(root,radius*.09,.005,pos+Vector3.UP*.028,RED if id==&"roulette_wheel" else WHITE)
		&"ming_vase",&"aged_whisky":
			var color := WHITE if id==&"ming_vase" else "#ae692c"
			Props.ellipsoid(root,Vector3(.082,.11,.075),Vector3.UP*.06,Props.material(color))
			disc(root,.038,.06,Vector3.UP*.17,color)
			disc(root,.045,.02,Vector3.UP*.20,BLUE if id==&"ming_vase" else WOOD)
		&"television",&"ultrasound",&"laptop":
			var scale_factor := 2.4 if id==&"television" else 1.0
			var pivot := Props.pivot(root,Vector3.ZERO)
			pivot.scale = Vector3.ONE*scale_factor
			box(pivot,Vector3(.28,.025,.13),Vector3.ZERO,STEEL)
			box(pivot,Vector3(.32,.19,.025),Vector3(0,.1,-.05),DARK)
			box(pivot,Vector3(.30,.16,.026),Vector3(0,.1,-.05),BLUE)
			if id==&"ultrasound":
				Props.ellipsoid(root,Vector3(.022,.02,.05),Vector3(.18,0,.05),Props.material(WHITE))
		&"chainsaw",&"torque_wrench",&"vintage_guitar":
			box(root,Vector3(.33,.034,.045),Vector3.RIGHT*.12,STEEL if id!=&"vintage_guitar" else WOOD)
			if id==&"vintage_guitar":
				Props.ellipsoid(root,Vector3(.13,.035,.11),Vector3.LEFT*.11,Props.material("#a8562a"))
				box(root,Vector3(.07,.04,.05),Vector3.RIGHT*.30,WOOD)
			elif id==&"chainsaw":
				box(root,Vector3(.18,.15,.13),Vector3.LEFT*.11,"#de7c2d")
				box(root,Vector3(.12,.027,.035),Vector3(-.11,.105,0),DARK)
			else:
				disc(root,.034,.04,Vector3.RIGHT*.29,STEEL)
				box(root,Vector3(.13,.042,.054),Vector3.LEFT*.07,RED)
		&"sport_engine",&"catalytic_converter":
			box(root,Vector3(.32,.16,.20),Vector3.ZERO,STEEL)
			if id==&"sport_engine":
				for i in 4:
					disc(root,.036,.035,Vector3(i*.072-.108,.09,0),DARK)
			else:
				box(root,Vector3(.52,.06,.06),Vector3.ZERO,DARK)
		&"electric_bike":
			for side in [-1,1]:
				var wheel := TorusMesh.new()
				wheel.inner_radius = .14
				wheel.outer_radius = .163
				wheel.rings = 16
				wheel.ring_segments = 6
				Props.piece(root,wheel,Vector3(side*.28,0,0),Props.material(DARK)).rotation.x = PI/2
				Props.box(root,Vector3(.04,.31,.045),Vector3(side*.20,.09,0),Props.material(STEEL)).rotation.z = -side*.48
			box(root,Vector3(.34,.075,.05),Vector3.UP*.16,BLUE)
			box(root,Vector3(.13,.03,.075),Vector3(-.13,.25,0),DARK)
			box(root,Vector3(.045,.03,.18),Vector3(.14,.25,0),DARK)
		&"microscope",&"bronze_statue":
			var color := WHITE if id==&"microscope" else "#886843"
			box(root,Vector3(.19,.035,.14),Vector3.ZERO,DARK)
			Props.ellipsoid(root,Vector3(.05,.12,.04),Vector3.UP*.13,Props.material(color))
			if id==&"microscope":
				box(root,Vector3(.045,.11,.055),Vector3(.04,.23,0),STEEL)
				box(root,Vector3(.12,.015,.085),Vector3(.035,.095,0),DARK)
			else:
				Props.ellipsoid(root,Vector3.ONE*.045,Vector3.UP*.28,Props.material(color))
		&"police_armor":
			box(root,Vector3(.36,.34,.11),Vector3.ZERO,DARK)
			for side in [-1,1]:
				box(root,Vector3(.085,.12,.10),Vector3(side*.12,.20,0),DARK)
				box(root,Vector3(.13,.10,.04),Vector3(side*.084,-.06,.07),STEEL)
		&"radio_handset",&"evidence_usb":
			var radio := id==&"radio_handset"
			box(root,Vector3(.055,.032,.092),Vector3.ZERO,DARK)
			box(root,Vector3(.03,.009,.031),Vector3.UP*.018,BLUE)
			box(root,Vector3(.013 if radio else .031,.016,.045),Vector3(.008,0,-.061),DARK if radio else STEEL)
		&"gold_ingot":
			box(root,Vector3(.12,.045,.065),Vector3.ZERO,GOLD)
			box(root,Vector3(.053,.002,.023),Vector3.UP*.023,"#b68a45")
		_:
			build_case(root,id)

# Body dimensions, finish and top detailing for boxed goods and equipment.
const CASES := {
	&"jewelry_box":[Vector3(.16,.085,.12),WOOD,"clasp",GOLD],
	&"game_console":[Vector3(.28,.06,.18),WHITE,"vents",DARK],
	&"silver_cutlery":[Vector3(.30,.045,.18),WOOD,"tools",STEEL],
	&"wall_safe":[Vector3(.40,.30,.23),STEEL,"keypad",DARK],
	&"locked_dossier":[Vector3(.27,.036,.20),"#283752","clasp",STEEL],
	&"bodycam_dock":[Vector3(.27,.04,.10),STEEL,"cameras",DARK],
	&"drill_set":[Vector3(.32,.085,.21),RED,"tools",DARK],
	&"medical_case":[Vector3(.21,.10,.15),WHITE,"cross",RED],
	&"surgery_set":[Vector3(.30,.03,.16),STEEL,"tools",WHITE],
	&"defibrillator":[Vector3(.30,.10,.21),"#e6bb42","keypad",DARK],
	&"blood_cooler":[Vector3(.20,.15,.17),STEEL,"cross",RED],
	&"deposit_box":[Vector3(.30,.065,.16),STEEL,"clasp",GOLD],
	&"coin_album":[Vector3(.26,.026,.18),WOOD,"coins",GOLD],
	&"hotel_safe":[Vector3(.26,.14,.18),DARK,"keypad",STEEL],
	&"server_drives":[Vector3(.23,.055,.16),DARK,"labels",WHITE],
	&"cigarette_carton":[Vector3(.25,.055,.10),WHITE,"labels",RED],
	&"till_drawer":[Vector3(.32,.045,.23),DARK,"tools",STEEL],
	&"collector_card":[Vector3(.07,.004,.10),BLUE,"labels",GOLD],
	&"grow_box":[Vector3(.27,.14,.19),DARK,"vents",STEEL]
}

static func build_case(root: Node3D, id: StringName) -> void:
	if not CASES.has(id):
		return
	var spec: Array = CASES[id]
	var size: Vector3 = spec[0]
	var top := Vector3.UP*size.y*.5
	var color: String = spec[3]
	box(root,size,Vector3.ZERO,spec[1])
	match spec[2]:
		"cross":
			box(root,Vector3(size.x*.46,.003,size.z*.18),top,color)
			box(root,Vector3(size.x*.13,.004,size.z*.64),top,color)
		"clasp":
			box(root,Vector3(size.x*.21,size.y*.40,.009),Vector3(0,.009,size.z*.5),color)
			box(root,Vector3(size.x*1.01,.006,size.z*1.01),top*.55,color)
		"keypad":
			for i in 6:
				disc(root,.009,.004,top+Vector3((i%3-1)*.025,0,(floori(i/3.)-.5)*.023),color)
		"tools","vents","cameras","coins":
			for i in 4:
				var pos := top+Vector3.RIGHT*(i-1.5)*size.x*.20
				if spec[2]=="coins":
					disc(root,.019,.005,pos,color)
				else:
					box(root,Vector3(size.x*.10,.032 if spec[2]=="cameras" else .005,size.z*.62),pos,color)
		"labels":
			box(root,Vector3(size.x*.63,.002,size.z*.33),top,color)
