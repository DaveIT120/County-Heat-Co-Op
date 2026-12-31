extends Node3D
## Die beiden Eingänge: Gate A, ein Bunkertor in den Westbergen ohne Eintrag auf der Karte, und eine Stahltür mit
## fremdem Zeichen in den tiefen Kanälen. Wer davorsteht, wird festgenommen (facility.gd enter).

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const SITE := Vector2(-1620,-340)
const TRAP := 10.5
const DEPTHS := [4,6]

var world: Node3D
var facility: Node3D
var door := Vector3.INF
var hatches: Array = []
var _caught := false
var _tick := 0.0


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	facility = home
	name = "Eingang"
	_build_gate()
	for depth: int in DEPTHS:
		var there: RefCounted = world.canals.plan(depth)
		var room: Rect2i = there.rooms[there.rooms.size()/2]
		var taken := {}
		for spot in [there.up,there.ladder]+there.downs:
			if not spot.is_empty():
				taken[spot[0]] = true
		var spot: Array = there.wall_near(room.position+Vector2i(1,room.size.y/2),8,taken)
		if spot.is_empty():
			continue
		var out := Vector3(spot[1].x,0,spot[1].y)
		var at: Vector3 = there.place(spot[0])+out*(there.cell*0.5-0.04)
		hatches.append(at)
		var frame := Node3D.new()
		add_child(frame)
		frame.global_position = at
		frame.rotation.y = atan2(-out.x,-out.z)
		_steel_door(frame,1.5,2.3)


func _ground(at: Vector2) -> float:
	return world.get_node("Landscape")._ground_y(at.x,at.y)


## Eigenes Zeichen: Schlüsselloch in einem offenen Ring.
static func emblem(root: Node3D, at: Vector3, size: float) -> void:
	var white := Props.material("#cfd2cc")
	for i in 10:
		if i in [2,7]:
			continue
		var turn := TAU*i/10.0
		var piece := Props.box(root,Vector3(size*0.30,size*0.10,0.02),at+Vector3(cos(turn),sin(turn),0)*size*0.5,white)
		piece.rotation.z = turn+PI*0.5
	Props.ellipsoid(root,Vector3(size*0.14,size*0.14,0.012),at+Vector3(0,size*0.08,0),white)
	Props.box(root,Vector3(size*0.10,size*0.32,0.02),at+Vector3(0,-size*0.12,0),white)


func _steel_door(root: Node3D, wide: float, high: float) -> void:
	var steel := Props.material("#3a3f43",0.5,0.5)
	var dark := Props.material("#17191b",0.4,0.5)
	Props.box(root,Vector3(wide+0.4,high+0.25,0.16),Vector3(0,(high+0.25)*0.5,0),dark)
	Props.box(root,Vector3(wide,high,0.12),Vector3(0,high*0.5,0.06),steel)
	Props.box(root,Vector3(0.05,high,0.02),Vector3(0,high*0.5,0.125),dark)
	for i in 6:
		Props.box(root,Vector3(0.10,0.10,0.04),Vector3((wide*0.5-0.12)*(1 if i%2 else -1),0.35+(i/2)*(high-0.7)*0.5,0.13),dark)
	emblem(root,Vector3(0,high*0.62,0.135),minf(0.62,wide*0.36))


func _build_gate() -> void:
	var land: Node3D = world.get_node("Landscape")
	# Das Tor schaut bergab.
	var way := Vector2.RIGHT
	var low := INF
	for i in 12:
		var test := Vector2.from_angle(TAU*i/12.0)
		var there: float = land._ground_y(SITE.x+test.x*26.0,SITE.y+test.y*26.0)
		if there<low:
			low = there
			way = test
	var floor_y := -INF
	for x in range(-2,3):
		for z in range(-2,3):
			floor_y = maxf(floor_y,_ground(SITE+Vector2(x,z)*4.0))
	var root := StaticBody3D.new()
	root.name = "GateA"
	add_child(root)
	root.collision_mask = 0
	root.global_position = Vector3(SITE.x,floor_y,SITE.y)
	root.rotation.y = atan2(way.x,way.y)
	var stone := Props.material("#6a6d6b",0.0,0.9)
	var dark := Props.material("#3f4241",0.0,0.9)
	var yellow := Props.material("#b8941e")
	var solid := func(size: Vector3, at: Vector3, paint: Material) -> void:
		Props.box(root,size,at,paint)
		Props.solid_box(root,size,at)
	# Betonfront im Hang, davor eine Platte
	solid.call(Vector3(22,2.4,22),Vector3(0,-1.2,2),dark)
	solid.call(Vector3(15,7.0,6),Vector3(0,3.5,-6.0),stone)
	solid.call(Vector3(17,1.0,7),Vector3(0,7.3,-6.0),dark)
	for side: float in [-1.0,1.0]:
		solid.call(Vector3(1.2,5.4,9),Vector3(side*7.6,2.7,0.5),stone)
		for i in 5:
			Props.box(root,Vector3(0.10,2.3,0.10),Vector3(side*10.6,1.15,-6.0+i*4.2),Props.material("#5a5e60",0.4))
			Props.box(root,Vector3(0.03,0.03,4.2),Vector3(side*10.6,0.6+0.4*(i%4),-4.0+minf(i,3)*4.2),Props.material("#7a7f82",0.4))
		Props.box(root,Vector3(0.5,0.22,0.3),Vector3(side*3.4,5.0,-2.9),Props.material("#1d1f20"))
		Props.box(root,Vector3(0.4,0.12,0.06),Vector3(side*3.4,4.96,-2.73),preload("res://facility/build.gd").light("#ff5a3a",2.4))
		for i in 5:
			Props.box(root,Vector3(0.45,0.16,0.02),Vector3(side*2.9,0.4+i*0.9,-2.98),yellow).rotation.z = side*0.6
	var leaf := Node3D.new()
	root.add_child(leaf)
	leaf.position = Vector3(0,0,-2.98)
	_steel_door(leaf,4.6,4.4)
	for text: Array in [["MILITÄRISCHES SPERRGEBIET",Vector3(0,6.1,-2.96),0.0085,"#d8d6cc"],["GATE A",Vector3(0,5.25,-2.96),0.011,"#d8b84a"],["Betreten verboten. Es wird sofort betäubt.",Vector3(0,5.72,-2.96),0.0042,"#b8b6ac"]]:
		var label := Label3D.new()
		label.text = text[0]
		label.font_size = 56
		label.pixel_size = text[2]
		label.modulate = Color(text[3])
		label.outline_size = 0
		label.position = text[1]
		label.visibility_range_end = 90.0
		root.add_child(label)
	for part in root.find_children("*","GeometryInstance3D",true,false):
		if part is MeshInstance3D:
			part.visibility_range_end = 420.0
	Props.compact_boxes(root)
	door = root.to_global(Vector3(0,0.95,-2.0))
	set_meta("front",root.global_basis.z)


## Hier kommt man wieder heraus: ein Stück den Hang hinunter.
func outside() -> Vector3:
	var front: Vector3 = get_meta("front")
	var at := Vector2(door.x,door.z)+Vector2(front.x,front.z)*34.0
	return Vector3(at.x,_ground(at)+1.1,at.y)


func offers(player: CharacterBody3D) -> Array:
	if _caught:
		return []
	for at: Vector3 in hatches:
		if player.global_position.distance_to(at+Vector3.UP*0.9)<2.3:
			return [{"id":"hatch","text":"Stahltür mit fremdem Zeichen öffnen","sign":"lift"}]
	return []


func act(player: CharacterBody3D, id: String) -> void:
	if id=="hatch":
		_take(player,false)


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0 or not world.in_game:
		return
	_tick = 0.2
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not me or _caught or me.health<=0 or me.noclip or facility.here>0 or is_instance_valid(me.vehicle):
		return
	if me.global_position.distance_squared_to(door)<TRAP*TRAP:
		_take(me,true)


func _take(player: CharacterBody3D, guards: bool) -> void:
	_caught = true
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	if guards:
		facility._to_host(&"_ask_guards",[player.global_position])
		facility.horror.announce("halt",{})
	Sounds.play_effect(world,&"facility_alarm" if guards else &"facility_door",-4.0)
	var flow := create_tween()
	flow.tween_interval(3.2 if guards else 0.6)
	flow.tween_callback(func(): facility.horror.knock_out(guards,func():
		if is_instance_valid(player) and player.health>0:
			facility.enter(player)
		_caught = false))
