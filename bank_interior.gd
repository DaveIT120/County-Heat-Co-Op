extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Fixture := preload("res://city_fixture.gd")
const DEPTH := 3.35
const LOCKER_COLUMNS := 5
const LOCKER_ROWS := 3
const LOCKER_COUNT := 2*LOCKER_COLUMNS*LOCKER_ROWS
const LOCKER_LOOT := [&"cash_bundle",&"gold_watch",&"antique_coin",&"diamond_ring",&"gold_ingot"]
const METAL := "#59676b"
const BRASS := "#c4ab70"

static func build(site, w: float, d: float, apron: float) -> void:
	var run := minf(7.8,w*0.49)
	var hole := Rect2(-run/2,-d*0.38,run,2.1)
	site.get_parent().get_parent().register_parking_cut(site.global_transform,hole)
	var stair_z := hole.get_center().y
	var landing := run/2+.70
	site.set_meta("guard_route",PackedVector3Array([
		Vector3(-landing,.10,-1.85), Vector3(-landing,.10,stair_z),
		Vector3(-run/2,.10,stair_z), Vector3(run/2,-DEPTH+.02,stair_z),
		Vector3(landing,-DEPTH+.02,stair_z), Vector3(landing,-DEPTH+.02,-1.85),
		Vector3(.18,-DEPTH+.02,-1.85), Vector3(.18,-DEPTH+.02,1.9),
		Vector3(1.95,-DEPTH+.02,d*.23)]))
	var left := -w/2-0.36
	var right := -left
	var back := -d/2
	var front := d/2+apron
	site._slabs(left,right,back,hole.position.y,0.015,0.13)
	site._slabs(left,right,hole.end.y,front,0.015,0.13)
	site._slabs(left,hole.position.x,hole.position.y,hole.end.y,0.015,0.13)
	site._slabs(hole.end.x,right,hole.position.y,hole.end.y,0.015,0.13)
	var teller := Vector3(-w*0.20,0,d*0.14)
	site._box(teller+Vector3.UP*0.58,Vector3(w*.39,1.16,.83),"#765446",true)
	site._box(teller+Vector3.UP*1.18,Vector3(w*.40,.08,.91),BRASS,true)
	site.set_meta("note_drop",teller+Vector3(-.52,1.30,.16))
	site._box(teller+Vector3(.66,1.44,0),Vector3(.58,.42,.09),METAL)
	site.set_meta("cashier_station",teller+Vector3(0,.10,-.97))
	sign_at(site,"COUNTY TRUST",Vector3(-w*.22,2.8,-.52))
	# Staff doorway links the public hall to the deposit lockers.
	var opening := w*.24
	for span in [Vector2(-w/2,opening-.83),Vector2(opening+.83,w/2)]:
		site._box(Vector3((span.x+span.y)/2,2.4,-.65),Vector3(span.y-span.x,4.8,.22),"#bab4a3",true)
	site.add_door(site,Vector3(opening,.08,-.65),0,1.65,2.3)
	for i in 3:
		site._box(Vector3(w*.32,.45,d*.18+i*.9),Vector3(1.7,.18,.56),"#61736e",true)
	# Shallow visible treads share one continuous collision ramp.
	var rise := DEPTH+.08
	var slope := Basis(Vector3.BACK,-atan2(rise,run))
	var center := Vector3(0,.08-rise/2,hole.get_center().y)
	site._solid(Transform3D(slope,center-slope.y*.09),Vector3(Vector2(run,rise).length(),.18,hole.size.y))
	for step in 24:
		var t := (step+.5)/24.0
		site._box(Vector3(lerpf(-run/2,run/2,t),.08-rise*t-.07,center.z),Vector3(run/24,.14,hole.size.y),"#929796")
	site._box(Vector3(0,-DEPTH-.1,0),Vector3(w,.20,d),METAL,true)
	for side in [-1,1]:
		site._box(Vector3(side*(w/2-.1),-DEPTH/2,0),Vector3(.20,DEPTH,d),METAL,true)
		site._box(Vector3(0,-DEPTH/2,side*(d/2-.1)),Vector3(w,DEPTH,.20),METAL,true)
	var gate := site.add_door(site,Vector3(0,-DEPTH,0),0,1.60,2.55) as Node3D
	gate.set_meta("bank_gate",true)
	for child in gate.door.get_children():
		if child is MeshInstance3D:
			child.hide()
	var steel := Props.material(METAL,.55)
	for i in 7:
		Props.box(gate.door,Vector3(.065,2.55,.09),Vector3(.07+i*.245,1.275,0),steel)
	for y in [.16,1.25,2.46]:
		Props.box(gate.door,Vector3(1.6,.09,.11),Vector3(.8,y,0),steel)
	for side in [-1,1]:
		var width := w/2-.8
		var mid: float = side*(.8+width/2)
		site._solid(Transform3D(Basis.IDENTITY,Vector3(mid,-DEPTH/2,0)),Vector3(width,DEPTH,.14))
		var bars := ceili(width/.32)
		for i in bars:
			site._box(Vector3(side*(.8+width*(i+.5)/bars),-DEPTH/2,0),Vector3(.075,DEPTH,.10),METAL)
	site._box(Vector3(0,-.40,0),Vector3(1.6,.80,.15),METAL,true)
	var vault := Fixture.new()
	vault.position = Vector3(0,-DEPTH,d*.32)
	vault.rotation.y = PI
	site.add_child(vault)
	vault.build("safe",0,"bank")
	site.set_meta("bank_vault",vault)
	vault.set_meta("gate",gate)
	vault.kind = "vault"
	vault.reward = &"briefcase"
	vault.scale = Vector3(3.1,2.55,2.0)
	var wheel := TorusMesh.new()
	wheel.inner_radius = .14
	wheel.outer_radius = .17
	Props.piece(vault.door,wheel,Vector3(.53,.53,.10),steel).rotation.x = PI/2
	Props.box(vault.door,Vector3(.12,.20,.06),Vector3(.85,.55,.09),Props.material(BRASS))
	for z in [-d*.26,d*.23]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0,-.42,z)
		lamp.light_color = Color("#ffe4bb")
		lamp.light_energy = 1.35
		lamp.omni_range = w*.65
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 20
		site.add_child(lamp)


static func locker_action(site: Node3D, number: int) -> StringName:
	return StringName("interior_deposit_%s_%02d" % [site.name,number])


static func furnish_lockers(room: Node3D, site: Node3D) -> void:
	var steel := Props.material(METAL,.55)
	var trim := Props.material(BRASS,.45)
	var cavity := Props.material("#263034")
	var state := site.get_tree().get_first_node_in_group("city_loot_state")
	var number := 0
	for side in [-1,1]:
		for column in LOCKER_COLUMNS:
			for row in LOCKER_ROWS:
				number += 1
				var locker := Fixture.new()
				var z: float = -site.footprint.y*.25+(column-(LOCKER_COLUMNS-1)*.5)*.84
				locker.position = Vector3(side*(site.footprint.x*.5-.51),.42+row*.58,z)
				locker.rotation.y = -side*PI/2
				room.add_child(locker)
				locker.kind = "deposit_locker"
				locker.action = locker_action(site,number)
				locker.reward = LOCKER_LOOT[posmod(hash([site.profile.seed,site.room_generation(),number]),LOCKER_LOOT.size())]
				locker.set_meta("interaction",locker.action)
				locker.set_meta("number",number)
				locker.add_to_group(locker.action)
				Props.solid_box(locker,Vector3(.82,.56,.58),Vector3.ZERO)
				Props.box(locker,Vector3(.82,.56,.55),Vector3.ZERO,cavity)
				locker.door = Props.pivot(locker,Vector3(-.395,0,.29))
				Props.box(locker.door,Vector3(.79,.52,.045),Vector3(.395,0,0),steel)
				Props.box(locker.door,Vector3(.115,.055,.05),Vector3(.66,0,.04),trim)
				locker.show_unsearched_loot(.44)
				if state and state.states.get(locker.action,0)==1:
					locker.apply(1)


static func sign_at(site, caption: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = at
	label.font_size = 48
	label.pixel_size = .012
	label.modulate = Color(BRASS)
	site.add_child(label)
