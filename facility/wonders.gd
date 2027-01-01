extends Node3D
## Was in der Anlage außer Kreaturen noch passiert (facility.gd): Tesla-Tore, 079 der Rechner, 914 das Uhrwerk,
## 087 das Treppenhaus, 1471 die Handyfotos, und wer gerade laut ist (für 939 und 2521).

const Plan := preload("res://facility/plan.gd")
const Build := preload("res://facility/build.gd")
const Beast := preload("res://facility/beast.gd")
const Sounds := preload("res://field_audio.gd")
const Catalog := preload("res://weapon_catalog.gd")
## Uhrwerk: Stellungen des Reglers
const DIAL := ["SEHR GROB","GROB","1:1","FEIN","SEHR FEIN"]
## Verfeinern: je Stufe besser. Mit „fein" eine Stufe weiter, mit „grob" eine zurück.
const LADDERS := [[&"card_2",&"card_3",&"card_4",&"card_5"],[&"bandage",&"first_aid",&"stim_health",&"stim_full"],[&"stim_pain",&"stim_regen",&"stim_tough",&"stim_second"],[&"knife",&"hatchet",&"machete",&"katana"],
	[&"compact_pistol",&"pistol",&"machine_pistol",&"pdw",&"light_carbine",&"full_rifle",&"light_mg"],[&"pump_shotgun",&"auto_shotgun",&"drum_shotgun"],[&"flashbang",&"grenade",&"frostglocke",&"flummi",&"schlund"],
	[&"cash_bundle",&"gold_watch",&"gold_ingot"],[&"relic_dose",&"relic_wuerfel",&"relic_auge",&"relic_buch",&"relic_herz"]]
const FLOORS := 26
const DROP := 4.0
## Abstände der Handyfotos hinter einem
const STEPS := [15.0,10.5,7.0,4.5,2.6]
const NOTES := ["Neues Foto · gerade eben","Neues Foto · von: unbekannt","Neues Foto · Standort: hier","Neues Foto · nicht umdrehen","Neues Foto · :)"]

var world: Node3D
var facility: Node3D
## Host: wer zuletzt geredet oder geschossen hat (Sekunden)
var talked := {}
var shot := {}
var chatter := {}
## Tür -> bis wann der Rechner sie sperrt (überall)
var locked := {}
var _gates := {}
var _next := 0.0
var _tower: StaticBody3D
var _laid := 0
var _arcs: Array = []
var _report := 0.0
var _rounds := -1
var _stage := 0
var _photo := 60.0
var _turn := 0.0
var _heading := 0.0
var _card: Control
var _clip := 0
var _ear := 0.0
var _follows := 0.0
var _near := 0
var _marked: Variant = null


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	facility = home
	name = "Wunder"


func reset() -> void:
	talked.clear()
	shot.clear()
	chatter.clear()
	locked.clear()
	_gates.clear()
	_next = 0.0
	_stage = 0
	_photo = randf_range(50.0,90.0)
	_turn = 0.0
	_ear = 0.0
	_follows = 0.0
	_marked = null
	if is_instance_valid(_card):
		_card.queue_free()


## Beim Auswürfeln (Host): was es in diesem Durchgang gibt
func roll(run: Dictionary, rng: RandomNumberGenerator) -> void:
	var four: Array = run.get("four",[])
	run.ai = "an" if facility.plan(1).spots.has("ai") and "079" in four else ""
	run.dial = rng.randi_range(0,4)
	run.photo = Beast.has_model("1471") and "1471" in four
	run.listener = Beast.has_model("2521") and "2521" in four


# ---------------------------------------------------------------- Lärm

@rpc("any_peer","call_remote","unreliable_ordered")
func _heard(talking: bool, fired: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	_note(peer if peer>0 else multiplayer.get_unique_id(),talking,fired)


func _note(peer: int, talking: bool, fired: bool) -> void:
	var now: float = facility.now()
	if talking:
		talked[peer] = now
		chatter[peer] = float(chatter.get(peer,0.0))+0.3
	if fired:
		shot[peer] = now


## Wie weit man diesen Spieler gerade hört, in Metern.
func loudness(player: CharacterBody3D) -> float:
	var peer := player.get_multiplayer_authority()
	var now: float = facility.now()
	var speed := player.velocity.slide(Vector3.UP).length()
	var far := 1.6
	if speed>0.6:
		far = 3.0 if player._crouched else 9.0 if speed<4.4 else 21.0
	if now-float(talked.get(peer,-99.0))<1.0:
		far = maxf(far,25.0)
	if now-float(shot.get(peer,-99.0))<2.0:
		far = maxf(far,45.0)
	return far


# ---------------------------------------------------------------- Jeder Rechner

## Das Handylicht der Stadt (county_lighting.gd) leuchtet nur nachts und nur oben. Hier unten sind es echte Lampen.
var _phones: Array[OmniLight3D] = []


func _process(_delta: float) -> void:
	var lit := []
	if facility and facility.here>0:
		var me: CharacterBody3D = facility._me()
		for player: CharacterBody3D in facility.inside():
			if player.phone_lit() and me and player.global_position.distance_to(me.global_position)<30.0:
				lit.append(player)
		lit.sort_custom(func(a,b): return a==me)
	for i in mini(3,maxi(lit.size(),_phones.size())):
		if i>=_phones.size():
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("#dfeaff")
			lamp.light_energy = 2.6
			lamp.omni_range = 8.5
			lamp.omni_attenuation = 1.1
			add_child(lamp)
			_phones.append(lamp)
		_phones[i].visible = i<lit.size()
		if i<lit.size():
			_phones[i].global_position = lit[i].global_position+Vector3.UP*0.45+lit[i].view_direction()*0.35


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	for arc: Array in _arcs.duplicate():
		arc[1] -= delta
		if arc[1]<=0.0:
			arc[0].queue_free()
			_arcs.erase(arc)
	if facility.run.is_empty() or not facility.run.get("on",false):
		return
	var me: CharacterBody3D = facility._me()
	if me and facility.here>0:
		_report -= delta
		if _report<=0.0:
			_report = 0.3
			var talking: bool = world.voice!=null and world.voice.talking
			var rounds: int = me.gear.loaded
			var fired := _rounds>rounds and rounds>=0
			_rounds = rounds
			if talking or fired:
				if multiplayer.is_server():
					_note(multiplayer.get_unique_id(),talking,fired)
				else:
					_heard.rpc_id(1,talking,fired)
		if facility.here==4:
			tower()
			world.bestiary.meet_scp("087")
		elif facility.here==1:
			var there: Plan = facility.plan(1)
			for key: String in ["ai","clock"]:
				if there.spots.has(key) and there.place(there.spots[key]).distance_to(me.global_position)<7.0:
					world.bestiary.meet_scp({"ai":"079","clock":"914"}[key])
		if me.gear.inventory.count(&"flummi")>0:
			world.bestiary.meet_scp("018")
		if facility.run.get("photo",false):
			_photos(me,delta)
	if multiplayer.is_server():
		_host(delta)


func _host(delta: float) -> void:
	for peer in chatter:
		chatter[peer] = maxf(0.0,float(chatter[peer])-delta*0.35)
	var on_stairs: Array = facility.inside().filter(func(player): return facility.level_at(player.global_position)==4)
	if not on_stairs.is_empty():
		tower()
		_stairs(on_stairs)
	_teslas()
	if facility.run.get("ai","")=="an" and facility.now()>float(facility.run.get("breach",INF)):
		if _next==0.0:
			_next = facility.now()+randf_range(8.0,20.0)
			facility.announce("ai_on",{})
		elif facility.now()>_next:
			_next = facility.now()+randf_range(13.0,30.0)
			_scheme()
	if facility.run.get("listener",false):
		_listen()
	if facility.run.get("photo",false):
		_haunt()


# ---------------------------------------------------------------- Tesla-Tore

## Entladen sich, wenn jemand hineinläuft. Man hört sie laden und kann zurück. Wachen haben einen Sender und werden
## verschont. Hat 079 die Kontrolle, zünden sie fast sofort. Ist er abgeschaltet, sind sie tot.
func _teslas() -> void:
	if facility.run.get("ai","")=="aus":
		return
	var there: Plan = facility.plan(1)
	var now: float = facility.now()
	var quick: bool = facility.run.get("ai","")=="an"
	for i in there.teslas.size():
		if now<float(_gates.get(i,0.0)):
			continue
		var at := there.place(there.teslas[i][0])
		var close: bool = facility.inside().any(func(player): return player.health>0 and player.global_position.distance_to(at+Vector3.UP*0.9)<(2.3 if quick else 2.7))
		if not close:
			close = facility.near(at,2.2).any(func(record): return record.actor.health>0 and record.data.get("side","") not in ["stiftung","klein"])
		if not close:
			continue
		var wait := 0.38 if quick else 0.95
		_gates[i] = now+wait+2.4
		facility.tell(&"_spark",[i,wait])
		facility.later(wait,func():
			for record in facility.near(at,1.9):
				if record.actor.health>0 and record.data.get("side","") not in ["stiftung","klein"]:
					record.actor.suffer(420,at,0))


func spark(i: int, wait: float) -> void:
	var there: Plan = facility.plan(1)
	if i<0 or i>=there.teslas.size():
		return
	var gate: Array = there.teslas[i]
	var at := there.place(gate[0])
	Sounds.play_at(facility,&"facility_charge",at+Vector3.UP,26.0,2.0,1.0 if wait>0.6 else 1.7)
	get_tree().create_timer(wait).timeout.connect(func():
		if facility.here!=1:
			return
		Sounds.play_at(facility,&"facility_zap",at+Vector3.UP,44.0,6.0)
		_arc(at,gate[1])
		var me: CharacterBody3D = facility._me()
		if me and me.health>0 and me.global_position.distance_to(at+Vector3.UP*0.9)<1.9:
			facility.horror.effect("schreck",0.4)
			me.apply_damage(130,at))


func _arc(at: Vector3, way: Vector2i) -> void:
	var out := Vector3(absf(way.x),0,absf(way.y))
	var side := Vector3(out.z,0,out.x)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var from := side*-1.1+Vector3.UP*randf_range(0.4,2.9)+out*randf_range(-0.3,0.3)
		var to := side*1.1+Vector3.UP*randf_range(0.4,2.9)+out*randf_range(-0.3,0.3)
		var last := from
		for step in 9:
			var next := from.lerp(to,(step+1)/9.0)+(Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*0.17 if step<8 else Vector3.ZERO)
			for lift: Vector3 in [Vector3.UP*0.022,out*0.022]:
				for spot: Vector3 in [last-lift,last+lift,next+lift,last-lift,next+lift,next-lift]:
					mesh.surface_add_vertex(spot)
			last = next
	mesh.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var paint: StandardMaterial3D = Build.light("#bfe4ff",5.0)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = paint
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#9fd0ff")
	lamp.light_energy = 6.0
	lamp.omni_range = 11.0
	lamp.position = Vector3.UP*1.6
	node.add_child(lamp)
	add_child(node)
	node.global_position = at
	_arcs.append([node,0.32])


# ---------------------------------------------------------------- 079

func _scheme() -> void:
	var victims: Array = facility.inside().filter(func(player): return player.health>0 and facility.level_at(player.global_position)==1)
	if victims.is_empty():
		return
	var there: Plan = facility.plan(1)
	var victim: CharacterBody3D = victims.pick_random()
	var at := victim.global_position
	match randi()%6:
		0,1:
			# Türen zu und sperren
			var near: Array = there.doors.filter(func(door): return door.kind=="knopf" and str(facility.opened[1].get(door.id,""))!="kaputt" and there.place(door.cell).distance_to(at)<17.0)
			near.sort_custom(func(a,b): return there.place(a.cell).distance_squared_to(at)<there.place(b.cell).distance_squared_to(at))
			var until: float = facility.now()+8.0
			for door in near.slice(0,3):
				if facility.opened[1].has(door.id) and not facility.someone_near(there.place(door.cell),1.3):
					facility.tell(&"_shut",[1,door.id])
				facility.tell(&"_bar",[door.id,until])
			facility.announce("ai_door",{})
		2: facility.blackout(6.0)
		3,4:
			var room := there.room_at(there.cell_of(at))
			facility.announce("ai_spot",{"where":there.kinds[room].name if room>=0 else "Gang"})
			for record in facility.cast():
				if record.data.get("side","")=="stiftung" and record.actor.health>0 and not is_instance_valid(record.data.get("foe")) and record.actor.global_position.distance_to(at)<70.0:
					record.data.goal = at-Vector3.UP*0.92
					record.data.goal_until = facility.now()+16.0
					record.data.pause = 0.0
		5:
			var shut: Array = there.doors.filter(func(door): return door.kind=="halt" and not facility.is_open(1,door.id))
			if not shut.is_empty() and randf()<0.5:
				facility.open_door(1,shut.pick_random().id,"kaputt")
				facility.announce("ai_free",{})
			else:
				facility.announce("ai_taunt",{})


func is_barred(id: int) -> bool:
	return facility.now()<float(locked.get(id,0.0)) and facility.run.get("ai","")=="an"


func silence_machine() -> void:
	if not multiplayer.is_server() or facility.run.get("ai","")!="an":
		return
	facility.run.ai = "aus"
	facility._share()
	facility.announce("ai_off",{})
	var there: Plan = facility.plan(1)
	facility.drop(facility.relic(randf()<0.5),there.place(there.spots.ai)+Vector3(0,0.6,1.3))


# ---------------------------------------------------------------- 914

## Was man hineinlegen würde: die Waffe in der Hand, sonst der beste Ausweis, sonst das erste Stück.
func offering(player: CharacterBody3D) -> StringName:
	var gear: Node = player.gear
	if gear.equipped and gear.weapon_id!=&"":
		return gear.weapon_id
	for card: StringName in [&"card_4",&"card_3",&"card_2"]:
		if gear.inventory.count(card)>0:
			return card
	return gear.inventory.slots[0].item if not gear.inventory.slots.is_empty() else &""


func feed(player: CharacterBody3D) -> void:
	var item := offering(player)
	if item==&"":
		return
	var gear: Node = player.gear
	for index in gear.inventory.slots.size():
		if gear.inventory.slots[index].item==item:
			if Catalog.WEAPONS.has(item):
				gear.set_equipped(false)
				gear.remove_for_transfer(index)
			else:
				gear.inventory.remove_from_slot(index,1)
			facility._to_host(&"_ask_grind",[item])
			return


func grind(item: StringName) -> void:
	var there: Plan = facility.plan(1)
	if not multiplayer.is_server() or not there.spots.has("clock"):
		return
	var at := there.place(there.spots.clock)
	var made := refine(item,int(facility.run.get("dial",2)))
	facility.noise(&"facility_gears",at,40.0,5.0)
	facility.later(5.0,func():
		facility.noise(&"facility_chime",at,24.0,0.0)
		if made==&"":
			facility.noise(&"facility_crack",at,24.0,2.0)
		else:
			facility.drop(made,at+Vector3(1.9,0.5,1.2),{"loaded":Catalog.weapon(made).capacity,"parts":Catalog.factory_parts(made)} if Catalog.WEAPONS.has(made) else {}))


## Ergebnis des Uhrwerks. &"": nur noch Späne.
static func refine(item: StringName, dial: int) -> StringName:
	var ladder: Array = []
	for list: Array in LADDERS:
		if item in list:
			ladder = list
	var dice := randf()
	match dial:
		0: return &"" if dice<0.6 else &"rounds"
		1:
			if ladder.is_empty():
				return &"bandage" if dice<0.4 else &""
			return ladder[ladder.find(item)-1] if ladder.find(item)>0 else &"rounds"
		2:
			if ladder.is_empty() or dice<0.45:
				return item
			var other: Array = LADDERS.pick_random()
			return other[mini(ladder.find(item),other.size()-1)] if not str(item).begins_with("card_") else item
		3:
			if ladder.is_empty():
				return &"cash_bundle" if dice<0.5 else &"first_aid"
			return &"" if dice<0.14 else ladder[mini(ladder.find(item)+1,ladder.size()-1)]
	# Sehr fein: alles oder nichts
	if dice<0.55:
		return &""
	if dice>0.94:
		return [&"lament",&"last_word",&"schlund",&"relic_herz"].pick_random()
	return ladder[mini(ladder.find(item)+2,ladder.size()-1)] if not ladder.is_empty() else &"gold_ingot"


# ---------------------------------------------------------------- 087

func top() -> Vector3:
	var there: Plan = facility.plan(4)
	return there.place(there.spots.lift)-Vector3(0,0,2.0)


## Alle Stockwerke sind dasselbe Mesh. Unten ist wirklich Schluss, aber das glaubt einem oben keiner.
func tower() -> void:
	if is_instance_valid(_tower):
		return
	_tower = StaticBody3D.new()
	_tower.collision_mask = 0
	_tower.name = "Treppenhaus"
	add_child(_tower)
	_tower.global_position = top()
	var floor_mesh := _piece(func(kit): _storey(kit))
	for k in FLOORS:
		var down := Vector3.DOWN*DROP*k
		_show(floor_mesh,down)
		for part: Array in [[Vector3(0,-2,2.75),Vector3(5.8,4,0.3)],[Vector3(0,-2,-2.75),Vector3(5.8,4,0.3)],[Vector3(2.75,-2,0),Vector3(0.3,4,5.8)],[Vector3(-2.75,-2,0),Vector3(0.3,4,5.8)],[Vector3(0,-2,0),Vector3(0.4,4,2.8)],[Vector3(0,-0.1,2.0),Vector3(5.2,0.2,1.2)],[Vector3(0,-2.1,-2.0),Vector3(5.2,0.2,1.2)]]:
			_solid(part[0]+down,part[1],0.0)
		var slope := atan2(2.0,2.8)
		_solid(Vector3(-1.4,-1.11,0)+down,Vector3(2.4,0.2,3.6),-slope)
		_solid(Vector3(1.4,-3.11,0)+down,Vector3(2.4,0.2,3.6),slope)
	# Deckel, Ausgang und der Boden ganz unten
	var low := -DROP*FLOORS
	_show(_piece(func(kit):
		kit.box(Vector3(0,2.75,0),Vector3(5.8,0.3,5.8),Build.tone("#3a3c3e",0.5))
		for part: Array in [[Vector3(0,1.3,2.75),Vector3(5.8,2.8,0.3)],[Vector3(0,1.3,-2.75),Vector3(5.8,2.8,0.3)],[Vector3(2.75,1.3,0),Vector3(0.3,2.8,5.8)],[Vector3(-2.75,1.3,0),Vector3(0.3,2.8,5.8)],[Vector3(1.4,1.3,1.35),Vector3(2.4,2.8,0.2)],[Vector3(0,1.3,0),Vector3(0.4,2.8,2.8)]]:
			kit.box(part[0],part[1],Build.tone("#6a6c68",0.5))
		kit.box(Vector3(0,1.1,2.57),Vector3(1.3,2.2,0.08),Build.tone("#3c4246",0.0))
		kit.box(Vector3(0,2.36,2.55),Vector3(0.9,0.2,0.05),Build.tone("#30ff70",1.0))),Vector3.ZERO)
	for part: Array in [[Vector3(0,2.75,0),Vector3(5.8,0.3,5.8)],[Vector3(0,1.3,2.75),Vector3(5.8,2.8,0.3)],[Vector3(0,1.3,-2.75),Vector3(5.8,2.8,0.3)],[Vector3(2.75,1.3,0),Vector3(0.3,2.8,5.8)],[Vector3(-2.75,1.3,0),Vector3(0.3,2.8,5.8)],[Vector3(1.4,1.3,1.35),Vector3(2.4,2.8,0.2)],[Vector3(0,1.3,0),Vector3(0.4,2.8,2.8)]]:
		_solid(part[0],part[1],0.0)
	_show(_piece(func(kit):
		kit.box(Vector3(0,-0.1,0),Vector3(5.8,0.2,5.8),Build.tone("#2c2a28",0.5))
		kit.box(Vector3(-1.4,1.0,1.2),Vector3(2.4,2.4,0.3),Build.tone("#4a4844",0.5))),Vector3.UP*low)
	_solid(Vector3(0,low-0.1,0),Vector3(5.8,0.2,5.8),0.0)
	for wall: Array in [[Vector3(0,1.5,2.75),Vector3(5.8,4,0.3)],[Vector3(0,1.5,-2.75),Vector3(5.8,4,0.3)],[Vector3(2.75,1.5,0),Vector3(0.3,4,5.8)],[Vector3(-2.75,1.5,0),Vector3(0.3,4,5.8)]]:
		_solid(wall[0]+Vector3.UP*(low-3.0),wall[1],0.0)
	for k in 3:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffdca8")
		lamp.light_energy = [2.2,1.1,0.45][k]
		lamp.omni_range = 5.0
		lamp.position = Vector3(1.4,1.9-DROP*k,2.0)
		_tower.add_child(lamp)


func _storey(kit: Build) -> void:
	var wall := Build.tone("#5c5e5a",0.5)
	var step := Build.tone("#6e6c64",0.75)
	for part: Array in [[Vector3(0,-2,2.75),Vector3(5.8,4,0.3)],[Vector3(0,-2,-2.75),Vector3(5.8,4,0.3)],[Vector3(2.75,-2,0),Vector3(0.3,4,5.8)],[Vector3(-2.75,-2,0),Vector3(0.3,4,5.8)],[Vector3(0,-2,0),Vector3(0.4,4,2.8)]]:
		kit.box(part[0],part[1],wall)
	kit.box(Vector3(0,-0.1,2.0),Vector3(5.2,0.2,1.2),step)
	kit.box(Vector3(0,-2.1,-2.0),Vector3(5.2,0.2,1.2),step)
	for i in 10:
		kit.box(Vector3(-1.4,-0.2-i*0.2,1.26-i*0.28),Vector3(2.4,0.2,0.30),step)
		kit.box(Vector3(1.4,-2.2-i*0.2,-1.26+i*0.28),Vector3(2.4,0.2,0.30),step)
	kit.box(Vector3(-0.26,-0.55,0),Vector3(0.06,0.06,3.4),Build.tone("#2a2c2e",0.0),Basis(Vector3.RIGHT,-atan2(2.0,2.8)))
	kit.box(Vector3(0.26,-2.55,0),Vector3(0.06,0.06,3.4),Build.tone("#2a2c2e",0.0),Basis(Vector3.RIGHT,atan2(2.0,2.8)))


func _piece(draw: Callable) -> ArrayMesh:
	var kit := Build.new()
	draw.call(kit)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = kit._v
	arrays[Mesh.ARRAY_NORMAL] = kit._n
	arrays[Mesh.ARRAY_COLOR] = kit._c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


func _show(mesh: ArrayMesh, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = facility._paint
	node.position = at
	node.visibility_range_end = 26.0
	_tower.add_child(node)


func _solid(at: Vector3, size: Vector3, slope: float) -> void:
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	shape.position = at
	shape.rotation.x = slope
	_tower.add_child(shape)


## Laufweg im Treppenhaus: vier Punkte je Stockwerk. s zählt Meter von oben.
static func spiral(index: int) -> Vector3:
	var down := -DROP*(index/4)
	match index%4:
		0: return Vector3(1.4,down,1.95)
		1: return Vector3(-1.4,down,1.95)
		2: return Vector3(-1.4,down-2.0,-1.95)
	return Vector3(1.4,down-2.0,-1.95)


static func along(s: float) -> Vector3:
	var index := 0
	while index<FLOORS*4-1:
		var long := spiral(index).distance_to(spiral(index+1))
		if s<=long:
			return spiral(index).lerp(spiral(index+1),s/long)
		s -= long
		index += 1
	return spiral(index)


func depth_of(at: Vector3) -> float:
	var feet := at-top()
	var from := clampi(int(-feet.y/DROP)*4-3,0,FLOORS*4-2)
	var best := 0.0
	var gap := INF
	var s := 0.0
	for index in FLOORS*4-1:
		var a := spiral(index)
		var b := spiral(index+1)
		if index>=from and index<from+9:
			var near := Geometry3D.get_closest_point_to_segment(feet,a,b)
			if near.distance_to(feet)<gap:
				gap = near.distance_to(feet)
				best = s+a.distance_to(near)
		s += a.distance_to(b)
	return best


func _stairs(players: Array) -> void:
	# Beute wird mit der Tiefe besser
	if _laid!=int(facility.run.id):
		_laid = int(facility.run.id)
		for k in range(1,FLOORS):
			if randf()<0.55:
				var tier := clampi(k/5,0,3)
				var item: StringName = facility.relic(k>14) if randf()<0.02+0.03*k else facility.LOOT[tier].pick_random()
				facility.drop(item,top()+spiral(k*4+[1,3].pick_random())+Vector3(0,0.3,0),{"loaded":Catalog.weapon(item).capacity,"parts":Catalog.factory_parts(item)} if Catalog.WEAPONS.has(item) else {})
		for i in 3:
			facility.drop(facility.relic(true),top()+Vector3(randf_range(-1.6,1.6),-DROP*FLOORS+0.3,randf_range(-1.2,0.6)))
	if Beast.has_model("087") and not facility.run.get("calm",false) and not facility.crew.locals().any(func(record): return record.data.get("id","")=="objekt/087"):
		for player in players:
			var s := depth_of(player.global_position-Vector3.UP*0.92)
			if player.health>0 and s>70.0:
				var record: Dictionary = facility.crew.object("087",4,top()+along(s+30.0))
				if not record.is_empty():
					record.data.s = s+30.0


## 087: zieht sich die Stufen hinauf. Im Lichtkegel hält es an, dann kommt man daran vorbei.
func climb(record: Dictionary, delta: float, now: float) -> void:
	var actor: Node3D = record.actor
	var data: Dictionary = record.data
	var prey: CharacterBody3D = null
	var gap := INF
	for player: CharacterBody3D in facility.inside():
		if player.health>0 and facility.level_at(player.global_position)==4:
			var there: float = depth_of(player.global_position-Vector3.UP*0.92)-float(data.s)
			if absf(there)<absf(gap):
				gap = there
				prey = player
	if now>float(data.get("moan",0.0)):
		data.moan = now+randf_range(4.0,9.0)
		facility.noise([&"facility_groan",&"facility_choir"].pick_random() if randf()<0.7 else &"facility_laugh",actor.global_position,46.0,0.0)
	var seen: bool = facility.crew._watched(actor.global_position+Vector3.UP*0.8,0.80,13.0)!=null and facility.inside().any(func(player): return facility.lit(player))
	var step := 0.0
	if prey and not seen:
		step = signf(gap)*minf(absf(gap),(1.9+absf(float(data.s))*0.006)*delta)
	elif not prey and not seen:
		step = 1.2*delta
	data.s = maxf(24.0,float(data.s)+step)
	var before := actor.global_position
	actor.global_position = top()+along(float(data.s))+Vector3.UP*0.03
	var way := actor.global_position-before
	if way.slide(Vector3.UP).length()>0.0005:
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-way.x,-way.z),minf(1.0,delta*5.0))
	record.label = ""
	actor.pose(delta,way,"",false)
	if prey and not seen and prey.global_position.distance_to(actor.global_position+Vector3.UP*0.9)<1.5:
		facility.noise(&"facility_scream_3",actor.global_position,60.0,8.0)
		facility.crew._strike(record,prey,9999,3.0)


# ---------------------------------------------------------------- 2521

## Wer zu viel redet, wird abgeholt.
func _listen() -> void:
	if facility.now()<_ear or facility.cast().any(func(record): return record.data.get("id","")=="objekt/2521"):
		return
	for record in facility.cast():
		# Wer von den anderen laut ist, wird genauso geholt.
		if record.actor.health>0 and _person(record) and facility.now()-float(record.data.get("spoke",-99.0))<0.6 and randf()<0.03:
			var site: Plan = facility.plan(1)
			var spot := site.somewhere(site.cell_of(record.actor.global_position),3,6)
			if spot.x>=0:
				var hunter: Dictionary = facility.crew.object("2521",1,site.place(spot))
				if not hunter.is_empty():
					hunter.data.soul = record.actor
					hunter.data.quiet = facility.now()+14.0
					_ear = facility.now()+randf_range(25.0,50.0)
					facility.noise(&"facility_static",hunter.actor.global_position,50.0,4.0)
				return
	for player: CharacterBody3D in facility.inside():
		var peer := player.get_multiplayer_authority()
		if player.health>0 and facility.level_at(player.global_position)==1 and float(chatter.get(peer,0.0))>3.2:
			var there: Plan = facility.plan(1)
			var cell := there.somewhere(there.cell_of(player.global_position),4,7)
			if cell.x>=0:
				chatter[peer] = 0.0
				var record: Dictionary = facility.crew.object("2521",1,there.place(cell))
				if not record.is_empty():
					record.data.prey = peer
					record.data.quiet = facility.now()+7.0
					facility.noise(&"facility_static",record.actor.global_position,50.0,4.0)
					facility.effect(peer,"text:Es hat dich reden hören.",3.0)
			return


## Kommt durch Wände, solange der Gemeinte redet. Schweigen hält es an, langes Schweigen vertreibt es.
func hunt_voice(record: Dictionary, delta: float, now: float) -> void:
	var actor: Node3D = record.actor
	var data: Dictionary = record.data
	if data.has("soul"):
		var soul: Variant = data.soul
		if not is_instance_valid(soul) or soul.health<=0 or now>float(data.quiet):
			facility.noise(&"facility_static",actor.global_position,30.0,0.0)
			facility.dismiss(record.id)
			return
		var way: Vector3 = (soul.global_position-actor.global_position).slide(Vector3.UP)
		var pace := way.limit_length(4.6*delta)
		actor.global_position += pace
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-way.x,-way.z),minf(1.0,delta*6.0))
		record.label = ""
		actor.pose(delta,pace,"",false)
		if way.length()<1.2:
			soul.suffer(9999,actor.global_position,0)
			data.quiet = 0.0
		return
	var prey := world.players.get_node_or_null(str(data.get("prey",0))) as CharacterBody3D
	if not prey or prey.health<=0 or facility.level_at(prey.global_position)!=int(data.level) or now>float(data.quiet):
		facility.noise(&"facility_static",actor.global_position,30.0,0.0)
		world.extras.remove(record.id)
		return
	var hears: bool = now-float(talked.get(int(data.prey),-99.0))<1.0
	if hears:
		data.quiet = now+7.0
	var to: Vector3 = prey.global_position-Vector3.UP*0.92-actor.global_position
	var step := to.slide(Vector3.UP).limit_length((6.4 if hears else 0.35)*delta)
	actor.global_position += step
	actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-to.x,-to.z),minf(1.0,delta*6.0))
	record.label = ""
	actor.pose(delta,step,"",false)
	if to.length()<1.2:
		var home: Plan = facility.plan(int(data.level))
		var cell := home.somewhere(home.cell_of(actor.global_position),24,60)
		facility.drag_under(int(data.prey),home.place(cell) if cell.x>=0 else actor.global_position,55,"text:Mitgenommen.")
		world.extras.remove(record.id)


# ---------------------------------------------------------------- 1471

func _person(record: Dictionary) -> bool:
	return record.data.get("side","") not in ["objekt","klein","gruppe/049"] and int(record.data.get("level",0))==1 and not record.data.get("jailed",false)


## Alle anderen bekommen auch Fotos. Beim dritten steht es direkt hinter ihnen.
func _haunt() -> void:
	var now: float = facility.now()
	if now<_follows or now<float(facility.run.get("breach",INF))+30.0:
		return
	_follows = now+randf_range(18.0,34.0)
	if not is_instance_valid(_marked) or _marked.health<=0:
		var all: Array = facility.cast().filter(func(record): return record.actor.health>0 and _person(record))
		_marked = all.pick_random().actor if not all.is_empty() else null
		_near = 0
		return
	_near += 1
	facility.noise(&"facility_ping",_marked.global_position,18.0,-2.0)
	if _near>=3:
		facility.noise(&"facility_sting_2",_marked.global_position,26.0,2.0)
		_marked.suffer(9999,_marked.global_position+_marked.global_basis.z,0)


## Fotos vom eigenen Rücken. Wer sich danach schnell umdreht, sieht es kurz und hat es ein Stück vertrieben. Wer nicht
## hinsieht, bekommt das nächste Foto, und darauf steht es näher.
func _photos(me: CharacterBody3D, delta: float) -> void:
	if me.health<=0 or facility.here!=1:
		return
	if _turn>0.0:
		_turn -= delta
		if absf(wrapf(me._view_yaw-_heading,-PI,PI))>1.9:
			_turn = 0.0
			_glimpse(me)
			_stage = maxi(0,_stage-2)
		elif _turn<=0.0:
			_stage += 1
			if _stage>=STEPS.size():
				_stage = 0
				facility.horror.effect("schreck",0.6)
				facility.horror.lunge("1471")
				me.apply_damage(65,me.global_position)
	_photo -= delta
	if _photo>0.0:
		return
	_photo = randf_range(34.0,70.0)
	_heading = me._view_yaw
	_turn = 6.0
	_shoot(me)


func _behind(me: CharacterBody3D, far: float) -> Vector3:
	var back := -Vector3.FORWARD.rotated(Vector3.UP,_heading)
	var eye := me.global_position+Vector3.UP*0.5
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+back*(far+0.6),1))
	if not hit.is_empty():
		far = maxf(1.2,eye.distance_to(hit.position)-0.6)
	return me.global_position-Vector3.UP*0.92+back*far


func _model(me: CharacterBody3D, far: float) -> Node3D:
	var thing := Beast.new()
	add_child(thing)
	thing.build("1471",[0.3,2.2])
	thing.global_position = _behind(me,far)
	var way := me.global_position-thing.global_position
	thing.rotation.y = atan2(-way.x,-way.z)
	thing.tick(0.016,false,false)
	return thing


func _glimpse(me: CharacterBody3D) -> void:
	var thing := _model(me,STEPS[mini(_stage,STEPS.size()-1)])
	Sounds.play_effect(world,&"facility_sting_2",0.0)
	facility.horror.fear = 1.0
	get_tree().create_timer(0.38).timeout.connect(func():
		if is_instance_valid(thing):
			thing.queue_free()
			Sounds.play_effect(world,&"facility_static",-6.0))


func _shoot(me: CharacterBody3D) -> void:
	world.bestiary.meet_scp("1471")
	Sounds.play_effect(world,&"facility_ping",0.0)
	_clip += 1
	var mine := _clip
	var view := SubViewport.new()
	view.size = Vector2i(270,360)
	view.world_3d = get_viewport().find_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var camera := Camera3D.new()
	camera.fov = 62.0
	camera.far = 40.0
	camera.environment = facility._environment
	view.add_child(camera)
	camera.global_position = me.global_position+Vector3.UP*0.62
	camera.look_at(camera.global_position-Vector3.FORWARD.rotated(Vector3.UP,_heading)*4.0-Vector3.UP*0.25)
	camera.make_current()
	var thing := _model(me,STEPS[mini(_stage,STEPS.size()-1)])
	var flash := OmniLight3D.new()
	flash.light_energy = 2.6
	flash.omni_range = 14.0
	add_child(flash)
	flash.global_position = camera.global_position
	for i in 3:
		await get_tree().process_frame
	var shot_image: Image = view.get_texture().get_image() if DisplayServer.get_name()!="headless" else null
	for node in [view,thing,flash]:
		if is_instance_valid(node):
			node.queue_free()
	if mine==_clip:
		_present(shot_image)


## Das Handy fährt unten rechts herein und zeigt das Bild.
func _present(picture: Image) -> void:
	if is_instance_valid(_card):
		_card.queue_free()
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0c0d10")
	style.set_corner_radius_all(18)
	style.set_content_margin_all(10)
	style.border_color = Color("#2c2f36")
	style.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel",style)
	var list := VBoxContainer.new()
	frame.add_child(list)
	var line := Label.new()
	line.text = NOTES[mini(_stage,NOTES.size()-1)]
	line.add_theme_font_size_override("font_size",13)
	list.add_child(line)
	var image := TextureRect.new()
	image.custom_minimum_size = Vector2(198,264)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if picture and not picture.is_empty():
		image.texture = ImageTexture.create_from_image(picture)
	list.add_child(image)
	facility.horror.add_child(frame)
	_card = frame
	var room := get_viewport().get_visible_rect().size
	frame.size = Vector2(220,310)
	frame.position = Vector2(room.x-248.0,room.y+20.0)
	var flow := frame.create_tween()
	flow.tween_property(frame,"position:y",room.y-440.0,0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	flow.tween_interval(4.6)
	flow.tween_property(frame,"position:y",room.y+30.0,0.3)
	flow.tween_callback(frame.queue_free)
