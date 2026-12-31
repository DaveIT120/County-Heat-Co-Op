extends Node3D
## Die Unterstadt: Nachtmarkt unter der Altstadt, öffnet mit Weltstufe 1. Drei Händler mit täglich wechselnder Ware, ein
## Faustkampf-Ring und ab Weltstufe 2 der Schmugglerkai mit Lieferfahrten nach oben. Waffen bleiben stecken, mit Sternen
## kommt man nicht hinein. Der ganze Ort sind fünf Aufrufe (Würfel in MultiMeshes) und steht weit weg von der Stadt.

const Catalog := preload("res://weapon_catalog.gd")
const Dressing := preload("res://alley_dressing.gd")
const Sounds := preload("res://field_audio.gd")
const Voices := preload("res://voice_bank.gd")
const CELL := Vector3(3400,-90,700)
const BOUNDS := AABB(Vector3(-22,-13,-42),Vector3(44,26,84))
## Hafenbecken am Kai: x und z vom Loch im Boden, Tiefe; dahinter unten ein Gang zur Grotte unter dem Markt.
const DOCK := Rect2(-1.3,25.2,9.8,15.6)
const DOCK_DEEP := 9.5
const DOCK_TOP := -0.10
const GROTTO := Rect2(-4.0,7.0,8.0,10.0)
const GROTTO_TOP := -4.7
const TUNNEL := Rect2(0.4,17.0,2.6,8.2)
const HALF := 5.6
const LONG := 24.0
const HIGH := 7.6
const RING := Vector3(0,0,-32)
const KAI := Vector3(0,0,33)
const ENTRY_REACH := 2.6
const STAKE := 50
const PRIZE := [150,320,700]
const FIGHTER := [100,150,210]
const RUN_TIME := 240.0
const RUN_PAY := 420
## Stand: [Figur, Ort, Blickrichtung, Ware]
const STALLS := {
	"waffen":[Vector3(-4.3,0,9),-PI*0.5,[&"pistol",&"heavy_pistol",&"deagle",&"glock_auto",&"sawed_shotgun",&"vector_smg",&"flare_pistol",&"crossbow",&"police_smg",&"pump_shotgun",&"light_carbine",&"molotov",&"grenade",&"smoke_grenade",&"flashbang"],0.85],
	"stoffe":[Vector3(4.3,0,3),PI*0.5,[&"event_jacket",&"event_cap",&"event_sneakers",&"leather_jacket",&"cowboy_hat",&"heart_glasses",&"gold_sneakers",&"leather_pants"],1.0],
	"krimskrams":[Vector3(-4.3,0,-6),-PI*0.5,[&"knife",&"brass_knuckles",&"machete",&"bat",&"crowbar",&"hatchet",&"baton",&"katana",&"katanas",&"combat_knife",&"sledge",&"cleaver",&"prod",&"bandage",&"first_aid",&"lockpick",&"light_vest",&"patrol_vest",&"heavy_vest"],0.8],
	"schmuggler":[Vector3(-3.4,0,31),-PI*0.5,[&"heavy_vest",&"grenade",&"light_carbine",&"gold_watch",&"dive_mask",&"air_tank",&"air_tank_twin"],0.7],
}
const GUESTS := [[Vector3(3.6,0,-9),-2.4],[Vector3(2.9,0,-10.2),0.6],[Vector3(-3.4,0,15),1.2],[Vector3(3.2,0,14),-1.5],[Vector3(3.7,0,-3),1.7]]

var world: Node3D
var _root: Node3D
var _entry := Vector3.INF
var _entry_yaw := 0.0
var _environment := Environment.new()
var _fade := ColorRect.new()
var _moving := false
var _inside := false
var _gate: StaticBody3D
var _tick := 0.0
var _lamps: Array[OmniLight3D] = []
var _ring_lamp: OmniLight3D
var _staff := {}
var _far := Vector2(4000,4000)
## Kampf: {peer, round, id, since}, Lieferung: {peer, x, z, until}. Der Host schickt Änderungen an alle.
var bout := {}
var run := {}
var ring: Node3D
var _shown := ""


func setup(owner: Node3D) -> void:
	world = owner
	name = "Undercity"
	ring = preload("res://undercity_ring.gd").new()
	add_child(ring)
	ring.setup(world)
	world.brawl.lost.connect(_knocked_out)
	world.extras.brains[&"under"] = _think
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("#0b0a0d")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("#8d7a86")
	_environment.ambient_light_energy = 0.62
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("#2a1f2c")
	_environment.fog_density = 0.012
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(_fade)
	_fade.color = Color.TRANSPARENT
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_entry()
	world.world_xp.changed.connect(_refresh_gate)


func reset_session() -> void:
	bout = {}
	run = {}
	_staff.clear()
	_shown = ""
	ring.finish()


func contains(at: Vector3) -> bool:
	return BOUNDS.has_point(at-CELL)


## Treppe in der Altstadt: der Platz an einer Hauswand, der der Stadtmitte am nächsten ist.
func _place_entry() -> void:
	var best := []
	var gap := INF
	for spot in world.city.infill.spots.slice(0,world.city.infill.county_spots):
		var there := Vector2(float(spot[0]),float(spot[1])).length()
		if float(spot[3])>=3.0 and there<gap and there>40.0:
			gap = there
			best = spot
	if best.is_empty():
		return
	_entry = Vector3(float(best[0]),0,float(best[1]))
	_entry_yaw = float(best[2])
	var turn := Basis(Vector3.UP,_entry_yaw)
	var boxes := [[Vector3(0,1.25,0.28),Vector3(1.9,2.5,0.5),Color("#4b4038")],[Vector3(0,1.08,0.55),Vector3(1.16,2.16,0.06),Color("#0c0b0d")],[Vector3(0,2.62,0.36),Vector3(2.2,0.22,0.8),Color("#2f2823")],
		[Vector3(0,0.05,0.86),Vector3(1.4,0.10,0.6),Color("#8b877c")],[Vector3(0,0.72,0.60),Vector3(1.1,0.05,0.10),Color("#6d655a")],[Vector3(0,0.40,0.62),Vector3(1.1,0.05,0.12),Color("#857b6d")],[Vector3(-0.80,2.05,0.72),Vector3(0.05,0.30,0.30),Color("#24282b")]]
	add_child(_batch(boxes,Transform3D(turn,_entry),false))
	add_child(_batch([[Vector3(-0.80,1.82,0.86),Vector3(0.22,0.30,0.22),Color("#ffd23e")]],Transform3D(turn,_entry),true))
	var sign := Label3D.new()
	sign.text = "UNTERSTADT"
	sign.font_size = 54
	sign.pixel_size = 0.0034
	sign.modulate = Color("#ffd98a")
	sign.outline_size = 10
	add_child(sign)
	sign.global_transform = Transform3D(turn,_entry+turn*Vector3(0,2.62,0.78))
	sign.visibility_range_end = 45.0


# ---------------------------------------------------------------- Bauen (erst beim ersten Betreten)

static func _batch(boxes: Array, place: Transform3D, glow: bool) -> MultiMeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.9
	if glow:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = BoxMesh.new()
	batch.instance_count = boxes.size()
	for i in boxes.size():
		var turn: Vector3 = boxes[i][3] if boxes[i].size()>3 else Vector3.ZERO
		batch.set_instance_transform(i,Transform3D(Basis.from_euler(turn)*Basis.from_scale(boxes[i][1]),boxes[i][0]))
		batch.set_instance_color(i,boxes[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = paint
	node.transform = place
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if glow else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end = 160.0
	return node


func _build() -> void:
	if _root:
		return
	_root = Node3D.new()
	add_child(_root)
	_root.global_position = CELL
	var solid := StaticBody3D.new()
	_root.add_child(solid)
	var rock := []
	var glow := []
	var wall := func(at: Vector3, size: Vector3, tint: Color, blocks := true, turn := Vector3.ZERO) -> void:
		rock.append([at,size,tint,turn])
		if blocks:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = size
			shape.shape = box
			shape.position = at
			shape.rotation = turn
			solid.add_child(shape)
	var stone := Color("#655a5e")
	# Boden, Decke, Hülle
	var ground := Color("#5a5358")
	wall.call(Vector3(0,-0.25,(DOCK.position.y-42.0)*0.5),Vector3(44,0.5,DOCK.position.y+42.0),ground)
	wall.call(Vector3(0,-0.25,(DOCK.end.y+42.0)*0.5),Vector3(44,0.5,42.0-DOCK.end.y),ground)
	wall.call(Vector3((DOCK.position.x-22.0)*0.5,-0.25,DOCK.get_center().y),Vector3(DOCK.position.x+22.0,0.5,DOCK.size.y),ground)
	wall.call(Vector3((DOCK.end.x+22.0)*0.5,-0.25,DOCK.get_center().y),Vector3(22.0-DOCK.end.x,0.5,DOCK.size.y),ground)
	_dig_dock(wall,rock,glow)
	wall.call(Vector3(0,HIGH+2.2,0),Vector3(44,0.6,84),Color("#231f24"))
	for side in [-1,1]:
		wall.call(Vector3(side*21.5,5,0),Vector3(1,11,84),stone)
		wall.call(Vector3(0,5,side*41.5),Vector3(44,11,1),stone)
	# Pflastermuster
	for x in range(-5,6):
		for z in range(-24,25,2):
			if (x*7+z*3)%5!=0:
				rock.append([Vector3(x*1.05+(0.5 if z%4==0 else 0.0),0.006,z*1.0),Vector3(0.98,0.012,1.9),Color("#6a6166").darkened(float((x*x+z*5)%7)*0.025)])
	# Zwei Reihen Fassaden unter dem Fels
	var fronts := ["#7d5a4a","#8a7a58","#4f6470","#7a4a50","#5f6e58","#8a6a4a"]
	var number := 0
	for side in [-1,1]:
		var z := -LONG
		while z<LONG-1.0:
			number += 1
			var wide := 5.0+float(number*37%5)*0.5
			wide = minf(wide,LONG-z)
			var deep := 5.0
			var at := Vector3(side*(HALF+deep*0.5+0.5),HIGH*0.5+0.6,z+wide*0.5)
			var tint := Color(fronts[number%fronts.size()])
			wall.call(at,Vector3(deep,HIGH+1.4,wide-0.08),tint)
			var face: float = side*(HALF+0.5)
			rock.append([Vector3(face,0.45,at.z),Vector3(0.10,0.9,wide-0.1),tint.darkened(0.4)])
			rock.append([Vector3(face,3.4,at.z),Vector3(0.16,0.16,wide-0.1),tint.lightened(0.2)])
			for floor_index in 2:
				for k in int(wide/1.7):
					var window := Vector3(face,1.75+floor_index*2.9,z+0.95+k*1.7)
					if floor_index==0 and k==1:
						# Tür
						rock.append([Vector3(face,1.1,window.z),Vector3(0.14,2.2,1.1),Color("#33261f")])
						continue
					var lit: bool = (number*5+k*3+floor_index)%3!=0
					rock.append([window,Vector3(0.12,1.45,1.12),Color("#d9cfbd").darkened(0.35)])
					(glow if lit else rock).append([window,Vector3(0.16,1.22,0.90),Color("#ffb45e").darkened(float((number+k)%3)*0.13) if lit else Color("#1d2126")])
					rock.append([window,Vector3(0.18,0.06,0.90),Color("#3a2f28")])
					rock.append([window,Vector3(0.18,1.22,0.06),Color("#3a2f28")])
			z += wide
	# Stützen und Balken aus Fels
	for z in [-18,-6,6,18]:
		wall.call(Vector3(0,HIGH+1.2,z),Vector3(2*HALF+1.0,1.0,1.1),stone.darkened(0.15),false)
	# Leinen mit Lichtern
	for z in range(-22,23,4):
		rock.append([Vector3(0,5.1+sin(z)*0.2,z),Vector3(2*HALF,0.025,0.025),Color("#1a171a")])
		for x in range(-4,5,2):
			glow.append([Vector3(x+0.4*sin(z*1.7),4.92+sin(z)*0.2,z),Vector3(0.15,0.20,0.15),Color(["#ffd07a","#ff8a5c","#8fd4ff","#ffd07a","#c79aff"][absi(x+z)%5])])
	# Marktstände
	for key in STALLS:
		var stall: Array = STALLS[key]
		if key=="schmuggler":
			continue
		var turn := Basis(Vector3.UP,float(stall[1]))
		var cloth := Color({"waffen":"#7a2f2a","stoffe":"#6a3f8a","krimskrams":"#2f6a5a"}[key])
		var middle: Vector3 = stall[0]+turn*Vector3(0,0,-1.25)
		wall.call(middle+Vector3.UP*0.48,(turn*Vector3(2.6,0.96,0.7)).abs(),Color("#6b4f36"))
		for i in 6:
			rock.append([middle+turn*Vector3(-1.1+i*0.44,2.55,-0.1),(turn*Vector3(0.43,0.05,1.6)).abs(),cloth if i%2==0 else Color("#d9cfbd")])
		for x in [-1.25,1.25]:
			rock.append([middle+turn*Vector3(x,1.28,-0.7),Vector3(0.07,2.56,0.07),Color("#3a2a20")])
			rock.append([middle+turn*Vector3(x,1.28,0.45),Vector3(0.07,2.56,0.07),Color("#3a2a20")])
		for i in 7:
			rock.append([middle+turn*Vector3(-1.0+i*0.33,1.04,0.1*sin(i*2.0)),Vector3(0.22,0.14+0.05*(i%3),0.24),Color(Dressing.JUNK[i%5]).darkened(0.25),Vector3(0,i*0.4,0)])
		glow.append([middle+turn*Vector3(1.1,1.75,-0.55),Vector3(0.18,0.26,0.18),Color("#ffd07a")])
	# Kleinkram aus den Gassen
	for thing in [[Dressing.CRATES,Vector3(-5.2,0,3),PI*0.5],[Dressing.SACK,Vector3(5.2,0,-15),-PI*0.5],[Dressing.BARREL,Vector3(-5.0,0,-13),PI*0.5],[Dressing.BOXES,Vector3(5.2,0,10),-PI*0.5],[Dressing.SOFA,Vector3(5.2,0,-9.5),-PI*0.5],[Dressing.POTS,Vector3(-5.2,0,20),PI*0.5],
			[Dressing.TABLE,Vector3(5.1,0,16),-PI*0.5],[Dressing.PALLETS,Vector3(-5.2,0,-18),PI*0.5],[Dressing.VENDING,Vector3(5.2,0,-20),-PI*0.5]]:
		var turn := Basis(Vector3.UP,float(thing[2]))
		for part in Dressing.parts(thing[0],int(thing[1].z)+90):
			rock.append([thing[1]+turn*part[0],part[1],part[2].linear_to_srgb(),(turn*Basis.from_euler(part[3])).get_euler()])
		if Dressing.SOLID.has(thing[0]):
			var block: Array = Dressing.SOLID[thing[0]]
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = block[1]
			shape.shape = box
			solid.add_child(shape)
			shape.transform = Transform3D(turn,thing[1]+turn*block[0])
	# Seitenwände der Ringhalle und des Kais
	for side in [-1,1]:
		wall.call(Vector3(side*(HALF+4.6),5,-LONG-0.4),Vector3(8.2,11,0.8),stone.lightened(0.04))
		wall.call(Vector3(side*(HALF+4.6),5,LONG+0.4),Vector3(8.2,11,0.8),stone.lightened(0.04))
		wall.call(Vector3(side*9.8,5,-33),Vector3(0.8,11,17),stone)
		wall.call(Vector3(side*9.8,5,33),Vector3(0.8,11,17),stone)
	# Ring: Podest, Pfosten, Seile, Zuschauerbänke
	wall.call(RING+Vector3(0,0.10,0),Vector3(8.4,0.20,8.4),Color("#7a3a34"))
	rock.append([RING+Vector3(0,0.205,0),Vector3(7.8,0.012,7.8),Color("#b8a582")])
	for x in [-4.0,4.0]:
		for z in [-4.0,4.0]:
			wall.call(RING+Vector3(x,0.85,z),Vector3(0.20,1.5,0.20),Color("#c9b26a"))
	for h in [0.75,1.12,1.5]:
		for x in [-4.0,4.0]:
			rock.append([RING+Vector3(x,h,0),Vector3(0.05,0.05,8.0),Color("#c9473b")])
		rock.append([RING+Vector3(0,h,-4.0),Vector3(8.0,0.05,0.05),Color("#c9473b")])
	ring.build(_root,rock,glow,wall)
	glow.append([RING+Vector3(0,5.6,0),Vector3(1.8,0.10,1.8),Color("#fff0cf")])
	# Kai: Wasser, Steg, Boot
	wall.call(KAI+Vector3(-1.42,0.16,0),Vector3(0.24,0.32,16.4),Color("#6d655a"))
	for i in 4:
		wall.call(KAI+Vector3(-1.42,0.45,-6+i*4),Vector3(0.26,0.9,0.26),Color("#3a2a20"))
	wall.call(KAI+Vector3(2.4,0.10,1.0),Vector3(2.2,1.0,6.0),Color("#5b3a28"))
	rock.append([KAI+Vector3(2.4,-0.50,1.0),Vector3(1.4,0.4,5.0),Color("#4a2f20")])
	rock.append([KAI+Vector3(2.4,0.62,1.0),Vector3(1.8,0.03,5.4),Color("#8a6b45")])
	rock.append([KAI+Vector3(2.4,1.15,2.6),Vector3(1.5,1.1,1.6),Color("#c9b89a")])
	rock.append([KAI+Vector3(2.4,1.75,2.6),Vector3(1.8,0.10,1.9),Color("#7a2f2a")])
	glow.append([KAI+Vector3(2.4,1.25,1.79),Vector3(0.7,0.4,0.03),Color("#ffd07a")])
	_root.add_child(_batch(rock,Transform3D.IDENTITY,false))
	_root.add_child(_batch(glow,Transform3D.IDENTITY,true))
	# Wenige Lichter ohne Schatten
	for spot in [[Vector3(-2.5,3.9,9),"#ffb566"],[Vector3(2.8,3.9,2),"#e09aff"],[Vector3(-2.6,3.9,-7),"#8fe0c0"],[Vector3(1.5,3.9,-17),"#ffb566"],[Vector3(0,3.9,18),"#ffc98a"],[RING+Vector3(0,5.2,0),"#fff0cf"],[KAI+Vector3(-1.5,4.2,-3),"#8fd4ff"],[KAI+Vector3(4.5,3.6,4),"#ffb566"],[RING+Vector3(-7,3.6,4),"#ffb566"],[RING+Vector3(7,3.6,-4),"#e09aff"]]:
		var light := OmniLight3D.new()
		light.position = spot[0]
		light.light_color = Color(spot[1])
		light.omni_range = 13.0
		light.light_energy = 1.7
		light.shadow_enabled = false
		_root.add_child(light)
		_lamps.append(light)
	for text in [["ZUM RING",Vector3(0,3.95,-LONG+0.05),0.0],["SCHMUGGLERKAI",Vector3(0,4.6,LONG-0.4),PI],["AUSGANG",Vector3(-HALF+0.12,3.05,12.7),PI*0.5]]:
		var label := Label3D.new()
		label.text = text[0]
		label.font_size = 72
		label.pixel_size = 0.0055
		label.outline_size = 14
		label.modulate = Color("#ffd98a")
		_root.add_child(label)
		label.position = text[1]
		label.rotation.y = text[2]
	# Ausgangstür
	rock.clear()
	_gate = StaticBody3D.new()
	_root.add_child(_gate)
	var bars := []
	for i in 14:
		bars.append([Vector3(-HALF+0.4+i*0.83,2.4,LONG+0.2),Vector3(0.09,4.8,0.09),Color("#3a3f42")])
	for h in [0.6,2.4,4.4]:
		bars.append([Vector3(0,h,LONG+0.2),Vector3(2*HALF+0.8,0.10,0.10),Color("#4a5053")])
	_gate.add_child(_batch(bars,Transform3D.IDENTITY,false))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2*HALF+1.4,5,0.3)
	shape.shape = box
	shape.position = Vector3(0,2.5,LONG+0.2)
	_gate.add_child(shape)
	_refresh_gate()


## Becken, Unterwassergang und Grotte. Alles Kästen wie der Rest, dazu zwei Wasserkörper (water_body.gd).
func _dig_dock(wall: Callable, rock: Array, glow: Array) -> void:
	var stone := Color("#4c5458")
	var dark := Color("#3a4246")
	var middle := DOCK.get_center()
	var tall := DOCK_DEEP-0.5
	var half := -0.5-tall*0.5
	wall.call(Vector3(middle.x,-DOCK_DEEP-0.3,middle.y),Vector3(DOCK.size.x+2.0,0.6,DOCK.size.y+2.0),Color("#574f40"))
	for side in [-1,1]:
		wall.call(Vector3(middle.x+side*(DOCK.size.x*0.5+0.5),half,middle.y),Vector3(1.0,tall,DOCK.size.y+2.0),stone)
	wall.call(Vector3(middle.x,half,DOCK.end.y+0.5),Vector3(DOCK.size.x,tall,1.0),stone)
	# Vorderwand mit dem Loch zum Gang
	var hole := TUNNEL
	var low := -DOCK_DEEP+0.6
	var high := low+2.5
	var front := DOCK.position.y-0.5
	wall.call(Vector3(middle.x,(high-0.5)*0.5,front),Vector3(DOCK.size.x,-0.5-high,1.0),stone)
	wall.call(Vector3((DOCK.position.x+hole.position.x)*0.5,(low+high)*0.5,front),Vector3(hole.position.x-DOCK.position.x,2.5,1.0),stone)
	wall.call(Vector3((DOCK.end.x+hole.end.x)*0.5,(low+high)*0.5,front),Vector3(DOCK.end.x-hole.end.x,2.5,1.0),stone)
	wall.call(Vector3(middle.x,(low-DOCK_DEEP)*0.5,front),Vector3(DOCK.size.x,0.6,1.0),stone)
	# Gang
	var way := hole.get_center()
	var long := hole.size.y-1.0
	way.y -= 0.5
	wall.call(Vector3(way.x,low-0.3,way.y),Vector3(hole.size.x+1.0,0.6,long),dark)
	wall.call(Vector3(way.x,high+0.3,way.y),Vector3(hole.size.x+1.0,0.6,long),dark)
	for side in [-1,1]:
		wall.call(Vector3(way.x+side*(hole.size.x*0.5+0.3),(low+high)*0.5,way.y),Vector3(0.6,2.5,long),dark)
	# Grotte: Wasser bis GROTTO_TOP, darüber Luft, hinten ein trockener Absatz
	var cave := GROTTO.get_center()
	var roof := -1.3
	wall.call(Vector3(cave.x,low-0.3,cave.y),Vector3(GROTTO.size.x+1.2,0.6,GROTTO.size.y+1.2),Color("#4d463a"))
	wall.call(Vector3(cave.x,roof+0.2,cave.y),Vector3(GROTTO.size.x+1.2,0.4,GROTTO.size.y+1.2),Color("#2c2a2e"))
	for side in [-1,1]:
		wall.call(Vector3(cave.x+side*(GROTTO.size.x*0.5+0.3),(low+roof)*0.5,cave.y),Vector3(0.6,roof-low,GROTTO.size.y),dark)
	wall.call(Vector3(cave.x,(low+roof)*0.5,GROTTO.position.y-0.3),Vector3(GROTTO.size.x+1.2,roof-low,0.6),dark)
	var gate := GROTTO.end.y+0.3
	wall.call(Vector3(cave.x,(high+roof)*0.5,gate),Vector3(GROTTO.size.x+1.2,roof-high,0.6),dark)
	wall.call(Vector3((GROTTO.position.x-0.6+hole.position.x)*0.5,(low+high)*0.5,gate),Vector3(hole.position.x-GROTTO.position.x+0.6,2.5,0.6),dark)
	wall.call(Vector3((GROTTO.end.x+0.6+hole.end.x)*0.5,(low+high)*0.5,gate),Vector3(GROTTO.end.x+0.6-hole.end.x,2.5,0.6),dark)
	var shelf := GROTTO_TOP+0.12
	wall.call(Vector3(cave.x,(low+shelf)*0.5,GROTTO.position.y+1.5),Vector3(GROTTO.size.x,shelf-low,3.0),Color("#5c564c"))
	for i in 15:
		# Felsbrocken und Zapfen
		var turn := i*2.1
		var at := Vector3((-1.0 if i%2==0 else 1.0)*(3.3+0.4*sin(turn)),0,GROTTO.position.y+0.4+i*0.64)
		var size := 0.5+0.35*absf(sin(turn*1.7))
		rock.append([Vector3(at.x,(shelf if at.z<GROTTO.position.y+3.0 else low)+size*0.3,at.z),Vector3(size,size*0.9,size*1.1),Color("#5a5650").darkened(0.05*(i%4)),Vector3(turn,turn*1.3,0.4)])
		rock.append([Vector3(3.4*sin(turn*2.3),roof-size*0.35,at.z),Vector3(0.22,size*0.9,0.22),Color("#4a474a"),Vector3(0.1*sin(turn),turn,0.1*cos(turn))])
	# Versunkenes, Tang und ein paar leuchtende Algen
	for thing in [[Vector3(6.2,-8.9,37.6),Vector3(1.3,1.2,1.3),"#5b4a34",0.5],[Vector3(5.0,-9.1,38.6),Vector3(0.9,0.8,0.9),"#6a5638",0.1],[Vector3(0.6,-9.0,36.0),Vector3(1.1,1.0,1.1),"#4f4030",-0.4]]:
		wall.call(thing[0],thing[1],Color(thing[2]),true,Vector3(0,thing[3],0.08))
	# Wrack eines kleinen Kahns
	wall.call(Vector3(4.6,-8.95,31.2),Vector3(2.0,1.1,5.4),Color("#463528"),true,Vector3(0,0.5,0.22))
	rock.append([Vector3(4.75,-8.2,30.9),Vector3(1.5,0.9,1.5),Color("#6b6658"),Vector3(0,0.5,0.22)])
	rock.append([Vector3(4.2,-7.6,32.6),Vector3(0.12,2.6,0.12),Color("#3a2c20"),Vector3(0.5,0.5,0.4)])
	for i in 34:
		var turn := i*2.399
		var at := Vector3(clampf(middle.x+cos(turn)*(1.2+i*0.115),DOCK.position.x+0.25,DOCK.end.x-0.25),0,clampf(middle.y+sin(turn)*(1.8+i*0.18),DOCK.position.y+0.3,DOCK.end.y-0.3))
		var size := 0.5+float(i*7%10)*0.16
		rock.append([Vector3(at.x,-DOCK_DEEP+size*0.5,at.z),Vector3(0.07,size,0.16),Color(["#2f5a3c","#3a6b3a","#27503f"][i%3]),Vector3(sin(turn)*0.18,turn,cos(turn)*0.18)])
	for i in 11:
		var spot: Vector3 = [Vector3(-1.2,-7.2,27),Vector3(8.4,-6.3,30),Vector3(-1.2,-8.6,33),Vector3(8.4,-8.4,36),Vector3(2.0,-8.8,40.7),Vector3(0.45,-8.2,24.6),Vector3(2.95,-7.2,22.5),Vector3(0.45,-7.0,20),Vector3(2.95,-8.4,18.2),Vector3(-3.9,-3.6,13),Vector3(3.9,-3.2,10)][i]
		glow.append([spot,Vector3(0.16,0.22+0.05*(i%3),0.30),Color("#59d6c2").darkened(0.12*(i%3))])
	for spot in [[Vector3(3.6,-5.0,33),"#5cc3cf",16.0],[Vector3(0,-2.6,11),"#7fe0cf",9.0],[Vector3(1.7,-7.4,24.0),"#59d6c2",6.0]]:
		var light := OmniLight3D.new()
		light.position = spot[0]
		light.light_color = Color(spot[1])
		light.omni_range = spot[2]
		light.light_energy = 2.4
		light.shadow_enabled = false
		_root.add_child(light)
		_lamps.append(light)
	var water := preload("res://water_body.gd")
	var dock := water.new()
	_root.add_child(dock)
	dock.position = Vector3(middle.x,-DOCK_DEEP,middle.y)
	dock.build(Vector3(DOCK.size.x,DOCK_DEEP+DOCK_TOP,DOCK.size.y),Color("#1d5b66"))
	for area: Rect2 in [GROTTO,Rect2(hole.position,Vector2(hole.size.x,hole.size.y))]:
		var pond := water.new()
		_root.add_child(pond)
		pond.position = Vector3(area.get_center().x,low,area.get_center().y)
		pond.above = 2.6
		pond.build(Vector3(area.size.x,GROTTO_TOP-low,area.size.y),Color("#1f7468"))


func in_grotto(at: Vector3) -> bool:
	var here := at-CELL
	return GROTTO.has_point(Vector2(here.x,here.z)) and here.y<-1.3 and here.y>GROTTO_TOP-1.0


func grotto_shelf() -> Vector3:
	return CELL+Vector3(GROTTO.get_center().x,GROTTO_TOP+0.12,GROTTO.position.y+1.3)


## Zum Testen (/tauchen): an den Rand des Beckens.
func show_dock(player: CharacterBody3D) -> void:
	_build()
	player.teleport_on_foot(CELL+Vector3(-2.6,0.95,34.0))
	player._view_yaw = -PI*0.5
	player.rotation.y = -PI*0.5
	player._sync_cameras()


func _refresh_gate() -> void:
	if not is_instance_valid(_gate):
		return
	var open: bool = world.world_xp.unlocked("Schmugglerkai")
	_gate.visible = not open
	for child in _gate.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled",open)


func start_point() -> Vector3:
	return CELL+Vector3(-3.9,0.95,12.7)


# ---------------------------------------------------------------- Hinein und hinaus

func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func _travel(player: CharacterBody3D, down: bool) -> void:
	if _moving:
		return
	_moving = true
	player.input_enabled = false
	_build()
	Sounds.play_effect(player,&"latch",-8.0,0.8)
	var tween := create_tween()
	tween.tween_property(_fade,"color",Color.BLACK,0.35)
	tween.tween_callback(func():
		if is_instance_valid(player):
			var turn := Basis(Vector3.UP,_entry_yaw)
			player.teleport_on_foot(start_point() if down else _entry+turn*Vector3(0,0.95,1.9))
			player._view_yaw = -PI*0.5 if down else _entry_yaw+PI
			player.rotation.y = player._view_yaw
			player.camera.rotation.x = 0.0
			player._sync_cameras())
	tween.tween_interval(0.25)
	tween.tween_property(_fade,"color",Color.TRANSPARENT,0.45)
	tween.tween_callback(func():
		_moving = false
		if is_instance_valid(player):
			player.input_enabled = world._active_panel==null)


## Kameras auf das Licht hier unten umstellen. true = Spieler ist hier (die Bar lässt dann die Finger davon).
func view(player: Node3D) -> bool:
	var inside := contains(player.global_position)
	if inside!=_inside:
		_inside = inside
		if inside:
			_build()
			_far = Vector2(player.camera.far,player.third_person_camera.far)
			player.camera.far = 150.0
			player.third_person_camera.far = 150.0
		else:
			player.camera.far = _far.x
			player.third_person_camera.far = _far.y
			player.camera.environment = null
			player.third_person_camera.environment = null
	if inside:
		player.camera.environment = _environment
		player.third_person_camera.environment = _environment
	return inside


# ---------------------------------------------------------------- Angebote am Ort

func ware(key: String) -> Array:
	var stall: Array = STALLS[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key,world.clock.day_index()])
	var pool: Array = stall[2].duplicate()
	var out := []
	for i in 3:
		var item: StringName = pool.pop_at(rng.randi()%pool.size())
		out.append([item,price(item,float(stall[3]))])
	return out


static func price(item: StringName, share: float) -> int:
	var info: Dictionary = Catalog.item(item)
	var rarity := int(info.get("rarity",1))
	var value := int(info.get("value",0))
	value = maxi(value,int({&"light_vest":180,&"patrol_vest":320,&"heavy_vest":600,&"dive_mask":140,&"air_tank":380,&"air_tank_twin":950}.get(item,0)))
	# Nie unter dem, was die Seltenheit wert ist.
	value = maxi(value,520 if String(item).begins_with("event_") else [30,35,160,420,900,1800][clampi(rarity,0,5)]*(2 if Catalog.WEAPONS.has(item) else 1))
	return maxi(10,roundi(value*share/10.0)*10)


## Zeilen für die Auswahl beim Spieler: {id, text, sign}
func offers(player: CharacterBody3D) -> Array:
	var here := player.global_position
	if _entry.is_finite() and here.distance_to(_entry+Vector3.UP*0.9)<ENTRY_REACH:
		if not world.world_xp.unlocked("Unterstadt"):
			return [{"id":"locked","text":"Verschlossen · öffnet mit Weltstufe 1","sign":"alert"}]
		return [{"id":"down","text":"In die Unterstadt","sign":"down"}]
	if not contains(here):
		return []
	var local := here-CELL
	if local.distance_to(Vector3(-5.2,0.9,12.7))<2.2:
		return [{"id":"up","text":"Hinauf in die Altstadt","sign":"hand"}]
	for key: String in STALLS:
		if key=="schmuggler" and not world.world_xp.unlocked("Schmugglerkai"):
			continue
		if local.distance_to(STALLS[key][0]+Vector3.UP*0.9)<3.1:
			var rows := []
			if key=="schmuggler" and run.is_empty():
				rows.append({"id":"run","text":"Lieferung nach oben · $%d" % RUN_PAY,"sign":"box"})
			var goods := ware(key)
			for i in goods.size():
				rows.append({"id":"buy/%s/%d" % [key,i],"text":"%s · $%d" % [str(Catalog.item(goods[i][0]).get("name",goods[i][0])),goods[i][1]],"sign":"note"})
			return rows
	if local.distance_to(ring.DOOR+Vector3(0,0.9,1.0))<2.6 and local.z>ring.DOOR.z:
		var rows := []
		if bout.is_empty():
			rows.append({"id":"fight","text":"Durch die Tür in den Ring · Einsatz $%d" % STAKE,"sign":"alert"})
		rows.append({"id":"watch","text":"Nur zuschauen","sign":"hand"})
		return rows
	if local.distance_to(ring.DOOR+Vector3(0,0.9,-1.0))<2.4 and int(bout.get("peer",0))!=player.get_multiplayer_authority():
		return [{"id":"watch","text":"Zurück auf den Markt","sign":"hand"}]
	return []


func act(player: CharacterBody3D, id: String) -> void:
	var known := offers(player).map(func(row): return row.id)
	if id not in known:
		return
	match id:
		"locked":
			player.gear.notice("Noch %d Welt-XP. Hilf bei Ereignissen (★) und erledige Quests." % world.world_xp.bar().left)
		"down":
			if world.crime.wanted(multiplayer.get_unique_id())>0:
				player.gear.notice("Der Türsteher will keine Polizei hier. Werd erst die Sterne los.")
			else:
				_travel(player,true)
		"up":
			_travel(player,false)
		"watch":
			ring.pass_through()
		_:
			if multiplayer.is_server():
				_serve(multiplayer.get_unique_id(),id)
			else:
				_ask.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _ask(id: String) -> void:
	if multiplayer.is_server():
		_serve(multiplayer.get_remote_sender_id(),id)


func _serve(peer: int, id: String) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or not contains(player.global_position):
		return
	if id.begins_with("buy/"):
		var key := id.get_slice("/",1)
		var goods := ware(key)
		var index := int(id.get_slice("/",2))
		if index<0 or index>=goods.size():
			return
		if not world.market.pay(peer,goods[index][1]):
			world.quests._tell(peer,"Dafür fehlt dir das Geld.")
			return
		_hand_over(peer,goods[index][0])
		_speak(key,"kauf")
	elif id=="fight" and bout.is_empty():
		if not world.market.pay(peer,STAKE):
			world.quests._tell(peer,"Ohne Einsatz kein Kampf.")
			return
		_speak("ringrichter","kauf")
		_round(peer,0)
	elif id=="run" and run.is_empty() and world.world_xp.unlocked("Schmugglerkai"):
		if world.alleys._grid.is_empty():
			world.alleys._index()
		var spot: Array = world.events._place(_entry,160.0,420.0,2.0)
		if spot.is_empty():
			return
		run = {"peer":peer,"x":float(spot[0])+sin(float(spot[2])),"z":float(spot[1])+cos(float(spot[2])),"until":world.clock.seconds()+RUN_TIME}
		_share()
		_speak("schmuggler","kauf")
		world.events._lead(peer,Vector2(run.x,run.z))
		world.quests._tell(peer,"Bring das Paket nach oben zum gelben Punkt. Du hast vier Minuten.")


func _hand_over(peer: int, item: StringName) -> void:
	if peer==multiplayer.get_unique_id():
		_receive_item(item)
	else:
		_receive_item.rpc_id(peer,item)


@rpc("authority","call_remote","reliable")
func _receive_item(item: StringName) -> void:
	var player := _me()
	if not player:
		return
	if player.gear.receive_stack(item,1,{})==0:
		player.gear.notice("Kein Platz im Inventar: liegt vor dir.")
		world.quests._request_gift.rpc_id(1,item) if not multiplayer.is_server() else world.quests._drop_gift(multiplayer.get_unique_id(),item)


func _share() -> void:
	if not multiplayer.get_peers().is_empty():
		_receive_state.rpc(bout,run)


@rpc("authority","call_remote","reliable")
func _receive_state(next_bout: Dictionary, next_run: Dictionary) -> void:
	bout = next_bout
	run = next_run


func sync_peer(peer: int) -> void:
	_receive_state.rpc_id(peer,bout,run)


# ---------------------------------------------------------------- Leute und Kämpfe (Host)

func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	_watch_show()
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.4
	if _inside:
		var me := _me()
		if me:
			for lamp in _lamps:
				lamp.visible = lamp.global_position.distance_squared_to(me.global_position)<34.0*34.0
			_disarm(me)
	if not multiplayer.is_server():
		return
	var crowd: Array = world.players.get_children().filter(func(player): return contains(player.global_position))
	if crowd.is_empty():
		for id in _staff.values():
			world.extras.remove(id)
		_staff.clear()
		if not bout.is_empty():
			_end_bout()
	else:
		_build()
		_fill()
		_small_talk(crowd)
	_watch_bout()
	_watch_run()


func _disarm(player: CharacterBody3D) -> void:
	if player.gear.equipped:
		player.gear.set_equipped(false)
		player.gear.notice("In der Unterstadt bleiben Waffen stecken.")
	elif Catalog.THROWN.has(player.gear.held_item) or player.gear.held_item in preload("res://city_valuables.gd").MELEE:
		player.gear.hold_item(&"")


func _fill() -> void:
	var wanted := {}
	for key: String in STALLS:
		wanted[key] = [STALLS[key][0],float(STALLS[key][1])]
	if not world.world_xp.unlocked("Schmugglerkai"):
		wanted.erase("schmuggler")
	wanted["ringrichter"] = [RING+Vector3(2.9,0.2,-2.2),PI-0.9]
	for i in 8:
		var side := -1.0 if i%2==0 else 1.0
		wanted["fan%d" % i] = [RING+Vector3(side*(6.4+(i/2%2)*1.2),0.44+(i/2%2)*0.56,-2.9+i*0.85),side*PI*0.5]
	for i in GUESTS.size():
		wanted["gast%d" % (i+1)] = GUESTS[i]
	for key: String in wanted:
		if not _staff.has(key):
			_staff[key] = _person(key,wanted[key][0],wanted[key][1],100)
		elif not world.extras.all.has(_staff[key]):
			_staff.erase(key)


func _person(key: String, at: Vector3, yaw: float, health: int) -> int:
	var role: Dictionary = world.alleys.talk["un_gast%d" % (int(key)%5+1) if key.begins_with("fan") else "un_"+key].roles[0]
	var look := {"seed":randi(),"title":role.title,"voice":role.voice,"outfit":world.alleys._dress(role),"health":health,"meta":{}}
	if role.voice in ["frau_1","frau_2","granny"]:
		look.appearance = {"women_style":randi()%3,"cut":0,"hair":4 if role.voice=="granny" else randi()%4,"skin":randi()%4,"pants":1,"face":1}
	if key.begins_with("boxer"):
		# Nackter Oberkörper und Boxershorts, jeder Gegner breiter als der letzte.
		var rank := int(key)
		look.appearance = {"skin":[2,0,1][rank%3],"hair":[1,4,0][rank%3],"cut":[0,1,2][rank%3],"face":1,"build":1,"shirt":5,"pants":1,"shoes":0,"style":0,"boxers":rank%3}
		look.outfit = {}
	return world.extras.spawn(&"under",CELL+at,yaw,look,{"role":role,"key":key,"yaw":yaw,"act":0,"until":0.0,"next":0.0}).id


func _speak(key: String, what: String) -> void:
	var record: Dictionary = world.extras.all.get(_staff.get(key,-1),{})
	if not record.is_empty() and not record.data.role.says[what].is_empty():
		world.extras.say(record,record.data.role.says[what].pick_random(),4.5)


func _small_talk(crowd: Array) -> void:
	for record in world.extras.of(&"under"):
		if record.data.key.begins_with("boxer") or record.data.key.begins_with("fan") or not bout.is_empty() or world.clock.seconds()<float(record.data.get("talk",0.0)):
			continue
		if crowd.any(func(player): return player.global_position.distance_to(record.actor.global_position)<5.5) and Voices.may_talk(record.actor.global_position,4.0,false):
			record.data.talk = world.clock.seconds()+randf_range(22.0,40.0)
			_speak(record.data.key,"gruss")
			return


func _think(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	if not data.key.begins_with("boxer"):
		if now>float(data.until):
			data.act = randi()%data.role.acts.size()
			data.until = now+randf_range(6.0,14.0)
		record.label = "Feuert an" if data.key.begins_with("fan") else str(data.role.acts[data.act])
		var guest: CharacterBody3D = world.extras.nearest_player(actor.global_position,4.5)
		actor.response_look = guest.global_position if guest else Vector3.INF
		if not guest:
			actor.rotation.y = lerp_angle(actor.rotation.y,float(data.yaw),1.0-exp(-5.0*delta))
		actor.pose(delta,Vector3.ZERO,record.label,false)
		return
	var foe := world.players.get_node_or_null(str(bout.get("peer",0))) as CharacterBody3D
	if not foe:
		world.extras.stand(record,delta,"Lauert")
		return
	# Gekämpft wird nur im Faustkampf-Modus: county_brawl.gd führt ihn, sobald die Szene vorbei ist.
	actor.response_look = foe.global_position
	world.extras.stand(record,delta,"Lauert")


## Der Boxer steckt mehrere Schläge ein, bevor er liegen bleibt (city_resident.gd fragt).
func _round(peer: int, number: int) -> void:
	bout = {"peer":peer,"round":number,"since":world.clock.seconds()}
	var id := _person("boxer%d" % (number+1),RING+Vector3(0,0.2,-1.3),PI,FIGHTER[number])
	bout.id = id
	world.extras.all[id].actor.set_meta("boxer",true)
	_share()
	world.quests._tell(peer,"Runde %d von 3 · Gewinn $%d" % [number+1,PRIZE[number]])


func _watch_bout() -> void:
	if bout.is_empty():
		return
	var player := world.players.get_node_or_null(str(bout.peer)) as CharacterBody3D
	var record: Dictionary = world.extras.all.get(int(bout.id),{})
	if not player or player.health<=0 or not contains(player.global_position) or player.global_position.distance_to(CELL+RING)>12.0:
		if player and player.health>0:
			world.quests._tell(int(bout.peer),"Den Ring verlassen: Einsatz verloren.")
		_end_bout()
		return
	if not record.is_empty() and record.actor.ko==0 and record.actor.health>0:
		# Nach der Szene (und falls der Modus je abbricht): zwei gegeneinander, keiner kommt raus.
		var number := int(bout.round)
		if world.clock.seconds()-float(bout.since)>(ring.FULL if number==0 else ring.SHORT)+0.5 and not world.brawl.fights.has(int(bout.peer)):
			world.brawl._begin(int(bout.peer),world.get_path_to(record.actor),float(FIGHTER[number])*float(bout.get("left",1.0)),[0.42,0.62,0.82][number],true)
		return
	if record.is_empty() or record.actor.health<=0 or record.actor.ko!=0:
		if not bout.has("won"):
			_cheer()
			if not multiplayer.get_peers().is_empty():
				_cheer.rpc()
			bout.won = world.clock.seconds()
			world.market.reward(int(bout.peer),PRIZE[int(bout.round)],[10,18,30][int(bout.round)],"Runde %d gewonnen" % (int(bout.round)+1))
			world.world_xp.gain([5,8,14][int(bout.round)],"Faustkampf gewonnen")
		elif world.clock.seconds()-float(bout.won)>4.0:
			var peer := int(bout.peer)
			var number := int(bout.round)+1
			world.extras.remove(int(bout.id))
			if number<3:
				_round(peer,number)
			else:
				bout = {}
				_share()
				world.quests._tell(peer,"Champion der Unterstadt!")


@rpc("authority","call_remote","unreliable")
func _cheer() -> void:
	if _inside:
		ring.ring_bell()
		ring.cheer()
		var record: Dictionary = world.extras.all.get(_staff.get("ringrichter",-1),{})
		if not record.is_empty():
			Voices.speak(record.actor,"bande_2",ring.WON)


## Verloren (nur Host): Man wird auf den Markt hinausgetragen, der Einsatz ist weg.
func _knocked_out(peer: int) -> void:
	if not multiplayer.is_server() or int(bout.get("peer",0))!=peer:
		return
	world.quests._tell(peer,"K. o.! Einsatz verloren.")
	_end_bout()
	if peer==multiplayer.get_unique_id():
		_carried_out()
	else:
		_carried_out.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _carried_out() -> void:
	var player := _me()
	if not player or _moving:
		return
	_moving = true
	ring.ring_bell()
	player.input_enabled = false
	var tween := create_tween()
	tween.tween_property(_fade,"color",Color.BLACK,0.7)
	tween.tween_callback(func():
		if is_instance_valid(player) and player.health>0:
			player.teleport_on_foot(CELL+ring.DOOR+Vector3(1.2,0.95,3.0))
			player._view_yaw = PI
			player.rotation.y = PI)
	tween.tween_interval(0.9)
	tween.tween_property(_fade,"color",Color.TRANSPARENT,0.9)
	tween.tween_callback(func():
		_moving = false
		if is_instance_valid(player):
			player.input_enabled = world._active_panel==null)


## Neue Runde: Beim Kämpfer läuft die Szene.
func _watch_show() -> void:
	var token := "" if bout.is_empty() else "%s/%s/%s" % [bout.peer,bout.round,bout.id]
	if token==_shown:
		return
	if token=="":
		_shown = ""
		return
	if int(bout.peer)!=multiplayer.get_unique_id():
		_shown = token
		return
	var record: Dictionary = world.extras.all.get(int(bout.id),{})
	if record.is_empty() or not is_instance_valid(record.actor):
		return
	_shown = token
	var judge: Dictionary = world.extras.all.get(_staff.get("ringrichter",-1),{})
	ring.play(int(bout.round),record.actor,record.actor if judge.is_empty() else judge.actor,str(record.data.get("role",{}).get("title","Gegner")))


func _end_bout() -> void:
	world.extras.remove(int(bout.get("id",-1)))
	bout = {}
	_share()


func _watch_run() -> void:
	if run.is_empty():
		return
	var player := world.players.get_node_or_null(str(run.peer)) as CharacterBody3D
	if not player or world.clock.seconds()>float(run.until):
		if player:
			world.quests._tell(int(run.peer),"Zu spät. Der Abnehmer ist weg.")
		run = {}
		_share()
	elif absf(player.global_position.y)<6.0 and Vector2(player.global_position.x-run.x,player.global_position.z-run.z).length()<4.5:
		world.market.reward(int(run.peer),RUN_PAY,25,"Lieferung angekommen")
		world.world_xp.gain(12,"Schmuggelfahrt")
		run = {}
		_share()
