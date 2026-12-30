extends Node3D
## Geheimer Raum. Eine Metalltür in einer Gasse der Altstadt, daneben eine Codetafel; auf keiner Karte. Die vier Ziffern stehen
## an der nördlichsten, östlichsten, südlichsten und westlichsten Gassenwand. Dahinter wartet Agent Null mit der Laseruhr.
## Alles hier rechnet nur der eigene Rechner: Jeder Spieler hat seinen eigenen Code, seinen Raum und seinen Gegner.

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const Sounds := preload("res://field_audio.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Weapons := preload("res://weapon_models.gd")
const Arms := preload("res://melee_arms.gd")
const Book := preload("res://encyclopedia.gd")
const Under := preload("res://county_undercity.gd")
const FILE := "user://secret_room.cfg"
const ACTION := &"secret_door"
const CELL := Vector3(3400,-90,900)
const BOUNDS := AABB(Vector3(-10,-3,-14),Vector3(20,10,28))
const HALF := Vector2(8.0,11.0)
const HIGH := 4.4
## Eigene Ebene: Den Agenten treffen nur Strahlen von hier, der Spieler bleibt nicht an ihm hängen.
const BODY_LAYER := 1<<14
const WAY := ["NORD","OST","SÜD","WEST"]
const REACH := 2.4
const HEALTH := 640.0
const TITLE := "Agent Null"
const GUN := &"pistol"
const PAINT := {}
const CHAIR := Vector3(0,0,-7.7)
const PILLARS := [Vector3(-3.6,0,-2.6),Vector3(3.6,0,-2.6),Vector3(-3.6,0,3.4),Vector3(3.6,0,3.4)]

var world: Node3D
var code := ""
var door := Vector3.INF
var door_yaw := 0.0
## Ort und Drehung der vier Ziffern
var clues: Array = []
var _root: Node3D
var _screens: ShaderMaterial
var _lamps: Array[OmniLight3D] = []
var _environment := Environment.new()
var _inside := false
var _far := Vector2(4000,4000)
var _fade := ColorRect.new()
var _moving := false
var _caption := Label.new()
var _caption_left := 0.0
var _bar: Control

# Der Agent
var agent: CharacterBody3D
var model: Node3D
var _uhr: Node3D
var phase := "off"
var health := HEALTH
var _since := 0.0
var _goal := Vector3.ZERO
var _next_shot := 0.0
var _burst := 0
var _tell := 0.0
var _slack := 0.0
var _dodges := 3.0
var _lean := 0.0
var _lean_side := 1.0
var _hurt := 0.0
var _rage := false
var _dash := 0.0
var _kick := -1.0
var _walk := Vector3.ZERO
var _aimed := Vector3.ZERO
var _sight: MeshInstance3D
var _ghosts: Array = []
var _next_ghost := 0.0
var _taking := false


func setup(owner: Node3D) -> void:
	world = owner
	name = "SecretRoom"
	var saved := ConfigFile.new()
	saved.load(FILE)
	code = str(saved.get_value("room","code",""))
	if code.length()!=4:
		code = "%04d" % randi_range(1000,9999)
		saved.set_value("room","code",code)
		saved.save(FILE)
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("#050807")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("#7f9a8c")
	_environment.ambient_light_energy = 1.05
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.draw.connect(_paint)
	_bar.hide()
	layer.add_child(_bar)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_top = -215
	_caption.offset_bottom = -175
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size",22)
	_caption.add_theme_color_override("font_outline_color",Color.BLACK)
	_caption.add_theme_constant_override("outline_size",7)
	_caption.hide()
	layer.add_child(_caption)
	_fade.color = Color.TRANSPARENT
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_place()


func reset_session() -> void:
	_drop_agent()


func contains(at: Vector3) -> bool:
	return BOUNDS.has_point(at-CELL)


func here() -> bool:
	var player := _me()
	return player!=null and contains(player.global_position)


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


# ---------------------------------------------------------------- Draußen: Tür und Ziffern

func _place() -> void:
	var spots: Array = world.city.infill.spots
	var ends := [[],[],[],[]]
	var county: Array = spots.slice(0,world.city.infill.county_spots)
	for spot in county:
		var far := [-float(spot[1]),float(spot[0]),float(spot[1]),-float(spot[0])]
		for i in 4:
			if ends[i].is_empty() or far[i]>float(ends[i][1]):
				ends[i] = [spot,far[i]]
	# Die Tür: ein stiller Hof, weder in der Mitte noch am Rand, immer derselbe.
	var best := []
	var least := INF
	for spot in county:
		var there := Vector2(float(spot[0]),float(spot[1])).length()
		if float(spot[3])<3.2 or float(spot[3])>5.0 or there<150.0 or there>280.0 or str(spot[4]) not in ["sauber","verlassen"]:
			continue
		var order := absf(sin(float(spot[0])*12.9898+float(spot[1])*78.233))
		if order<least:
			least = order
			best = spot
	if best.is_empty():
		return
	door = Vector3(float(best[0]),0,float(best[1]))
	door_yaw = float(best[2])
	for entry in ends:
		clues.append([Vector3(float(entry[0][0]),0,float(entry[0][1])),float(entry[0][2])])
		spots.erase(entry[0])
	spots.erase(best)
	var steel := Color("#4a5257")
	var dark := Color("#1c2022")
	var boxes := [[Vector3(0,1.16,0.10),Vector3(1.40,2.32,0.20),dark],[Vector3(0,1.10,0.21),Vector3(1.10,2.12,0.06),steel],
		[Vector3(0,1.62,0.245),Vector3(0.94,0.05,0.02),steel.darkened(0.25)],[Vector3(0,0.62,0.245),Vector3(0.94,0.05,0.02),steel.darkened(0.25)],
		[Vector3(0.40,1.10,0.26),Vector3(0.05,0.34,0.05),Color("#8f999d")],[Vector3(0,2.40,0.20),Vector3(1.5,0.10,0.40),dark],
		[Vector3(0.98,1.28,0.09),Vector3(0.30,0.42,0.18),Color("#2b3134")],[Vector3(0.98,1.41,0.185),Vector3(0.22,0.08,0.01),Color("#0c1410")]]
	for i in 12:
		boxes.append([Vector3(0.91+(i%3)*0.07,1.32-(i/3)*0.06,0.185),Vector3(0.050,0.042,0.02),Color("#aeb6b8")])
	for x in [-0.46,0.46]:
		for i in 5:
			boxes.append([Vector3(x,0.2+i*0.45,0.25),Vector3(0.035,0.035,0.02),Color("#7c868a")])
	add_child(Under._batch(boxes,Transform3D(Basis(Vector3.UP,door_yaw),door),false))
	add_child(Under._batch([[Vector3(1.07,1.41,0.192),Vector3(0.018,0.018,0.012),Color("#ff3b2e")]],Transform3D(Basis(Vector3.UP,door_yaw),door),true))
	_text(door,door_yaw,Vector3(0,1.87,0.245),"NORD · OST · SÜD · WEST\nwo die Altstadt endet",0.0011,Color("#aab4b6"),14.0)
	for i in 4:
		var spot: Array = clues[i]
		var turn := Transform3D(Basis(Vector3.UP,spot[1]),spot[0])
		# Kleines graues Schild mit roter Leuchte, darauf die Ziffer.
		add_child(Under._batch([[Vector3(0,1.55,0.06),Vector3(0.34,0.44,0.05),Color("#2b3134")],[Vector3(0,1.55,0.09),Vector3(0.30,0.40,0.02),Color("#c9ced0")]],turn,false))
		add_child(Under._batch([[Vector3(0,1.70,0.105),Vector3(0.028,0.028,0.014),Color("#ff3b2e")]],turn,true))
		_text(spot[0],spot[1],Vector3(0,1.56,0.108),code[i],0.0042,Color("#15181a"),26.0)
		_text(spot[0],spot[1],Vector3(0,1.40,0.108),WAY[i],0.0011,Color("#15181a"),14.0)


func _text(at: Vector3, yaw: float, shift: Vector3, text: String, size: float, tint: Color, reach: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = size
	label.modulate = tint
	label.outline_size = 0
	label.visibility_range_end = reach
	add_child(label)
	var turn := Basis(Vector3.UP,yaw)
	label.global_transform = Transform3D(turn,at+turn*shift)


# ---------------------------------------------------------------- Angebote am Ort (player_gear.gd)

func offers(player: CharacterBody3D) -> Array:
	var at := player.global_position
	if contains(at):
		if phase=="dead" and is_instance_valid(agent) and not _taking and _uhr.visible and at.distance_to(agent.global_position+Vector3.UP*0.9)<REACH:
			return [{"id":"watch","text":"Armbanduhr abnehmen","sign":"hand"}]
		if (at-CELL).distance_to(Vector3(0,0.9,HALF.y-0.6))<2.2:
			return [{"id":"out","text":"Hinaus in die Gasse","sign":"hand"}]
		return []
	if not door.is_finite():
		return []
	if at.distance_to(door+Vector3.UP*0.9)<REACH:
		return [{"id":"keys","text":"Codetafel benutzen","sign":"key"}]
	for i in clues.size():
		if at.distance_squared_to(clues[i][0]+Vector3.UP*0.9)<REACH*REACH:
			return [{"id":"clue","text":"%s · %s" % [WAY[i].capitalize(),code[i]],"sign":"note"}]
	return []


func act(player: CharacterBody3D, id: String) -> void:
	if not offers(player).any(func(row): return row.id==id):
		return
	match id:
		"keys":
			if world.crime.wanted(multiplayer.get_unique_id())>0:
				player.gear.notice("Die Tafel bleibt dunkel. Werd erst die Sterne los.")
				Sounds.play_effect(world,&"heist_keypad_error",-10.0)
				return
			world._show_panel(world.keypad)
			world.keypad.begin(ACTION,"Metalltür · vierstelligen Code eingeben")
		"clue":
			player.gear.notice("Eine Ziffer, sonst nichts. Wozu sie wohl gehört?")
		"out":
			if phase in ["fight","rise"]:
				_say("Sie gehen nirgendwohin.",2.0)
			_travel(player,false)
		"watch":
			_take(player)


## Aus der Codetafel (county_security.submit_vault).
func enter(digits: String) -> void:
	var player := _me()
	if not player or player.global_position.distance_to(door+Vector3.UP*0.9)>REACH+1.0:
		return
	if digits!=code:
		world.keypad.message.text = "Falscher Code."
		world.keypad.entry.clear()
		Sounds.play_effect(world,&"heist_keypad_error",-6.0)
		return
	world._show_panel(null)
	Sounds.play_effect(world,&"heist_keypad_ok",-5.0)
	_travel(player,true)


func _travel(player: CharacterBody3D, into: bool) -> void:
	if _moving:
		return
	_moving = true
	player.input_enabled = false
	if into:
		_build()
	Sounds.play_effect(player,&"heist_vault_door",-9.0,1.15)
	var tween := create_tween()
	tween.tween_property(_fade,"color",Color.BLACK,0.45)
	tween.tween_callback(func():
		if is_instance_valid(player):
			var turn := Basis(Vector3.UP,door_yaw)
			player.teleport_on_foot(CELL+Vector3(0,0.95,HALF.y-1.4) if into else door+turn*Vector3(0,0.95,1.5))
			player._view_yaw = 0.0 if into else door_yaw+PI
			player.rotation.y = player._view_yaw
			player.camera.rotation.x = 0.0
			player._sync_cameras())
	tween.tween_interval(0.3)
	tween.tween_property(_fade,"color",Color.TRANSPARENT,0.6)
	tween.tween_callback(func():
		_moving = false
		if is_instance_valid(player):
			player.input_enabled = world._active_panel==null)


## Kameras auf das Licht hier drin umstellen (county_underground_bar.gd).
func view(player: Node3D) -> bool:
	var inside := contains(player.global_position)
	if inside!=_inside:
		_inside = inside
		if inside:
			_build()
			_far = Vector2(player.camera.far,player.third_person_camera.far)
			player.camera.far = 80.0
			player.third_person_camera.far = 80.0
			_settle(player)
		else:
			player.camera.far = _far.x
			player.third_person_camera.far = _far.y
			player.camera.environment = null
			player.third_person_camera.environment = null
			_drop_agent()
		if _root:
			_root.visible = inside
	if inside:
		player.camera.environment = _environment
		player.third_person_camera.environment = _environment
	return inside


# ---------------------------------------------------------------- Der Raum

func _build() -> void:
	if _root:
		return
	_root = Node3D.new()
	add_child(_root)
	_root.global_position = CELL
	var solid := StaticBody3D.new()
	_root.add_child(solid)
	var plain := []
	var glow := []
	var block := func(at: Vector3, size: Vector3, tint: Color, hard := true) -> void:
		plain.append([at,size,tint])
		if hard:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = size
			shape.shape = box
			shape.position = at
			solid.add_child(shape)
	var wall := Color("#39433f")
	var steel := Color("#59645f")
	var ink := Color("#171c1a")
	block.call(Vector3(0,-0.25,0),Vector3(HALF.x*2+1,0.5,HALF.y*2+1),Color("#1f2523"))
	block.call(Vector3(0,HIGH+0.2,0),Vector3(HALF.x*2+1,0.4,HALF.y*2+1),Color("#202725"))
	for side in [-1,1]:
		block.call(Vector3(side*(HALF.x+0.2),HIGH*0.5,0),Vector3(0.4,HIGH,HALF.y*2+1),wall)
		block.call(Vector3(0,HIGH*0.5,side*(HALF.y+0.2)),Vector3(HALF.x*2+1,HIGH,0.4),wall)
		# Wandpaneele mit Fugen und einem Lichtband
		for i in 9:
			plain.append([Vector3(side*(HALF.x-0.02),1.35,-9.6+i*2.4),Vector3(0.05,2.5,2.28),steel.darkened(0.12*(i%2))])
		glow.append([Vector3(side*(HALF.x-0.03),2.86,0),Vector3(0.05,0.06,HALF.y*2),Color("#7dffb0")])
	# Bodenplatten und Teppich zum Schreibtisch
	for x in range(-4,4):
		for z in range(-5,6):
			plain.append([Vector3(x*2.0+1.0,0.006,z*2.0),Vector3(1.94,0.012,1.94),Color("#2b3330").lightened(0.03*((x+z)%2))])
	plain.append([Vector3(0,0.016,1.6),Vector3(1.7,0.012,16.0),Color("#141a18")])
	for x in [-0.88,0.88]:
		glow.append([Vector3(x,0.018,1.6),Vector3(0.03,0.012,16.0),Color("#3f8f63")])
	# Deckenlampen
	for z in [-7.0,-1.0,5.0]:
		for x in [-3.6,3.6]:
			glow.append([Vector3(x,HIGH-0.03,z),Vector3(0.5,0.05,2.6),Color("#e8fff2")])
	for at: Vector3 in PILLARS:
		block.call(at+Vector3.UP*HIGH*0.5,Vector3(0.9,HIGH,0.9),steel.darkened(0.2))
		for h in [0.35,HIGH-0.35]:
			plain.append([at+Vector3.UP*h,Vector3(1.0,0.16,1.0),ink])
		glow.append([at+Vector3(0,1.7,0.455),Vector3(0.05,1.8,0.01),Color("#7dffb0")])
		glow.append([at+Vector3(0,1.7,-0.455),Vector3(0.05,1.8,0.01),Color("#7dffb0")])
	# Serverschränke links
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in 6:
		var z := -7.4+i*1.12
		block.call(Vector3(-HALF.x+0.5,1.1,z),Vector3(0.9,2.2,1.0),ink)
		for row in 9:
			plain.append([Vector3(-HALF.x+0.96,0.25+row*0.22,z),Vector3(0.02,0.17,0.90),Color("#2c3532")])
			for k in 3:
				glow.append([Vector3(-HALF.x+0.975,0.25+row*0.22,z-0.36+k*0.09+dice.randf()*0.4),Vector3(0.01,0.025,0.025),Color(["#7dffb0","#7dffb0","#ffd23e","#ff5a46"][dice.randi()%4])])
	# Schreibtisch und die Bildschirmwand dahinter
	block.call(Vector3(0,0.74,-6.3),Vector3(3.2,0.08,1.1),Color("#20262a"))
	for x in [-1.45,1.45]:
		block.call(Vector3(x,0.36,-6.3),Vector3(0.12,0.72,1.0),ink)
	plain.append([Vector3(0,0.40,-5.82),Vector3(2.8,0.62,0.04),ink])
	for x in [-0.95,0.95]:
		plain.append([Vector3(x,1.06,-6.45),Vector3(0.74,0.46,0.04),ink])
		plain.append([Vector3(x,0.82,-6.45),Vector3(0.10,0.10,0.10),ink])
	plain.append([Vector3(0.05,0.795,-6.15),Vector3(0.62,0.02,0.20),Color("#3a4340")])
	plain.append([Vector3(-1.25,0.80,-6.1),Vector3(0.24,0.03,0.32),Color("#d8dcd2")])
	# Stuhl
	plain.append([CHAIR+Vector3(0,0.46,0.05),Vector3(0.58,0.10,0.56),ink])
	plain.append([CHAIR+Vector3(0,0.98,0.35),Vector3(0.56,0.95,0.09),ink])
	plain.append([CHAIR+Vector3(0,0.22,0.05),Vector3(0.08,0.42,0.08),steel])
	plain.append([CHAIR+Vector3(0,0.04,0.05),Vector3(0.60,0.05,0.60),steel])
	for i in 5:
		plain.append([Vector3(-5.0+i*2.5,2.35,-HALF.y+0.06),Vector3(2.36,1.62,0.10),ink])
	# Tische mit Spionagekram rechts
	for z in [-7.0,-3.6,0.0]:
		block.call(Vector3(HALF.x-0.75,0.45,z),Vector3(1.1,0.90,2.5),Color("#2a322f"))
		plain.append([Vector3(HALF.x-0.75,0.915,z),Vector3(1.16,0.03,2.56),Color("#10151a")])
		glow.append([Vector3(HALF.x-1.32,0.86,z),Vector3(0.02,0.03,2.4),Color("#7dffb0")])
	_gadgets(plain,glow)
	# Weltkarte mit Fäden links vorn
	plain.append([Vector3(-HALF.x+0.05,1.75,5.4),Vector3(0.05,1.9,4.0),Color("#8a7350")])
	for i in 14:
		plain.append([Vector3(-HALF.x+0.09,1.05+dice.randf()*1.4,3.7+dice.randf()*3.4),Vector3(0.02,0.16+dice.randf()*0.14,0.20+dice.randf()*0.22),Color(["#efeade","#c9d2c4","#e0d0a8"][i%3])])
	for i in 7:
		plain.append([Vector3(-HALF.x+0.11,1.15+dice.randf()*1.2,3.9+dice.randf()*3.0),Vector3(0.012,0.012,1.2),Color("#c0332a"),Vector3(dice.randf_range(-0.8,0.8),0,0)])
	# Kisten, Schleuse
	for at: Vector3 in [Vector3(6.6,0.35,7.6),Vector3(6.8,0.30,8.7),Vector3(-6.6,0.35,9.3)]:
		block.call(at,Vector3(1.0,at.y*2,0.8),Color("#39433a"))
		plain.append([at+Vector3(0,at.y+0.01,0),Vector3(1.04,0.03,0.84),ink])
	plain.append([Vector3(0,1.15,HALF.y-0.04),Vector3(1.5,2.3,0.08),steel])
	plain.append([Vector3(0,1.15,HALF.y-0.09),Vector3(1.2,2.1,0.04),steel.darkened(0.35)])
	plain.append([Vector3(0.45,1.1,HALF.y-0.13),Vector3(0.05,0.34,0.05),Color("#9fa9a5")])
	glow.append([Vector3(0,2.45,HALF.y-0.06),Vector3(0.7,0.14,0.04),Color("#7dffb0")])
	_root.add_child(Under._batch(plain,Transform3D.IDENTITY,false))
	_root.add_child(Under._batch(glow,Transform3D.IDENTITY,true))
	# Bildschirme: grüner Zeichenregen, ein Aufruf
	_screens = ShaderMaterial.new()
	_screens.shader = preload("res://spy_screens.gdshader")
	var screens := MultiMesh.new()
	screens.transform_format = MultiMesh.TRANSFORM_3D
	screens.use_custom_data = true
	screens.mesh = QuadMesh.new()
	screens.instance_count = 7
	for i in 5:
		screens.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(2.26,1.52,1)),Vector3(-5.0+i*2.5,2.35,-HALF.y+0.12)))
	for i in 2:
		screens.set_instance_transform(5+i,Transform3D(Basis(Vector3.UP,PI)*Basis.from_scale(Vector3(0.70,0.42,1)),Vector3(-0.95+i*1.9,1.06,-6.475)))
	for i in 7:
		screens.set_instance_custom_data(i,Color(i*0.37,2.26/1.52 if i<5 else 1.6,float(i==2),0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = screens
	node.material_override = _screens
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(node)
	# Waffenwand rechts vorn
	var rack := [&"quiet_smg",&"bolt_rifle",&"heavy_pistol",&"pump_shotgun",&"light_carbine"]
	var hung := 0
	for id: StringName in rack:
		if not Catalog.WEAPONS.has(id):
			continue
		var peg := Props.pivot(_root,Vector3(HALF.x-0.14,1.05+hung*0.42,5.0))
		peg.rotation.y = PI
		Weapons.build(peg,id)
		hung += 1
	for i in 5:
		var lamp := OmniLight3D.new()
		lamp.position = [Vector3(-3.6,3.6,-6.5),Vector3(3.6,3.6,-6.5),Vector3(-3.6,3.6,1.0),Vector3(3.6,3.6,1.0),Vector3(0,3.4,7.5)][i]
		lamp.light_color = Color("#d9ffe9") if i!=4 else Color("#ffe9c9")
		lamp.omni_range = 9.5
		lamp.light_energy = 2.6
		lamp.shadow_enabled = false
		_root.add_child(lamp)
		_lamps.append(lamp)


## Füller mit Klinge, Schirm, Schuh mit Funkgerät, Feuerzeugkamera, Koffer mit Zielfernrohr, Drohne, Enterhaken, Pillendose.
func _gadgets(plain: Array, glow: Array) -> void:
	var x := HALF.x-0.75
	var top := 0.94
	var dark := Color("#1a1d20")
	var chrome := Color("#c4ccd0")
	var gold := Color("#c9a14a")
	# Koffer mit zerlegtem Gewehr
	plain.append([Vector3(x,top+0.05,-7.6),Vector3(0.62,0.10,0.95),Color("#2b2320")])
	plain.append([Vector3(x+0.34,top+0.32,-7.6),Vector3(0.06,0.58,0.95),Color("#2b2320"),Vector3(0,0,-0.18)])
	plain.append([Vector3(x,top+0.105,-7.6),Vector3(0.54,0.02,0.87),Color("#5a1f26")])
	for i in 3:
		plain.append([Vector3(x-0.17+i*0.16,top+0.13,-7.6),Vector3(0.05,0.05,0.62-i*0.12),dark])
	plain.append([Vector3(x+0.22,top+0.14,-7.35),Vector3(0.05,0.05,0.24),chrome])
	# Regenschirm mit Lauf
	plain.append([Vector3(x,top+0.03,-6.6),Vector3(0.06,0.06,0.86),dark,Vector3(0,0.35,0)])
	plain.append([Vector3(x-0.17,top+0.03,-6.15),Vector3(0.16,0.04,0.04),Color("#6a3f26"),Vector3(0,0.35,0)])
	# Schuh mit Funkgerät in der Sohle
	plain.append([Vector3(x-0.1,top+0.05,-4.5),Vector3(0.12,0.09,0.32),dark])
	plain.append([Vector3(x-0.1,top+0.12,-4.40),Vector3(0.12,0.10,0.14),dark])
	plain.append([Vector3(x+0.12,top+0.02,-4.5),Vector3(0.11,0.03,0.31),Color("#4a3322")])
	glow.append([Vector3(x+0.12,top+0.045,-4.45),Vector3(0.07,0.02,0.10),Color("#ffb347")])
	# Füller, Feuerzeug, Pillendose, Manschettenknöpfe auf Samt
	plain.append([Vector3(x,top+0.01,-3.6),Vector3(0.70,0.02,0.80),Color("#5a1f26")])
	plain.append([Vector3(x-0.2,top+0.035,-3.7),Vector3(0.022,0.022,0.20),gold])
	plain.append([Vector3(x-0.2,top+0.035,-3.86),Vector3(0.008,0.014,0.13),chrome])
	plain.append([Vector3(x,top+0.05,-3.7),Vector3(0.05,0.075,0.035),gold])
	glow.append([Vector3(x,top+0.06,-3.68),Vector3(0.014,0.014,0.01),Color("#ff4a3a")])
	plain.append([Vector3(x+0.18,top+0.035,-3.7),Vector3(0.10,0.03,0.07),chrome])
	for i in 2:
		plain.append([Vector3(x-0.12+i*0.09,top+0.03,-3.40),Vector3(0.03,0.02,0.03),gold])
	# Leeres Uhrenkissen unter Glas: Das Stück trägt er selbst.
	plain.append([Vector3(x+0.06,top+0.07,-2.85),Vector3(0.20,0.10,0.20),Color("#5a1f26")])
	glow.append([Vector3(x-0.10,top+0.03,-2.85),Vector3(0.01,0.05,0.24),Color("#ff4a3a")])
	# Drohne und Enterhaken
	plain.append([Vector3(x,top+0.08,-0.5),Vector3(0.18,0.07,0.18),dark])
	for sx in [-1,1]:
		for sz in [-1,1]:
			plain.append([Vector3(x+sx*0.17,top+0.09,-0.5+sz*0.17),Vector3(0.16,0.012,0.022),chrome,Vector3(0,sx*sz*0.7,0)])
			plain.append([Vector3(x+sx*0.12,top+0.07,-0.5+sz*0.12),Vector3(0.14,0.02,0.02),dark,Vector3(0,-sx*sz*PI*0.25,0)])
	glow.append([Vector3(x-0.09,top+0.08,-0.5),Vector3(0.01,0.02,0.04),Color("#7dffb0")])
	plain.append([Vector3(x,top+0.06,0.45),Vector3(0.08,0.10,0.42),dark])
	plain.append([Vector3(x,top+0.06,0.18),Vector3(0.03,0.03,0.18),chrome])
	for i in 3:
		var a := TAU*i/3.0
		plain.append([Vector3(x+cos(a)*0.045,top+0.06+sin(a)*0.045,0.11),Vector3(0.02,0.02,0.12),chrome,Vector3(sin(a)*0.7,-cos(a)*0.7,0)])


# ---------------------------------------------------------------- Der Agent

## Beim Betreten: Wer die Uhr nicht bei sich hat, trifft ihn an. So kann sie niemand für immer verlieren.
func _settle(player: Node3D) -> void:
	_drop_agent()
	if player.gear.inventory.count(&"spy_watch")>0:
		phase = "empty"
		return
	agent = CharacterBody3D.new()
	agent.collision_layer = BODY_LAYER
	agent.collision_mask = 1
	_root.add_child(agent)
	var shape := CollisionShape3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.78
	shape.shape = body
	shape.position.y = 0.90
	agent.add_child(shape)
	model = Crew.new()
	agent.add_child(model)
	model.position.y = 0.84
	model.build(Color("#23272c"),false,"",{"skin":1,"hair":0,"cut":0,"face":0,"eyes":1})
	model.set_outfit({&"shirt":&"navy_suit",&"pants":&"suit_pants",&"shoes":&"dress_shoes",&"eyewear":&"sunglasses"},{&"navy_suit":"#23272c",&"suit_pants":"#23272c"})
	_uhr = Props.pivot(model._forearms[0],Vector3(0,-0.185,0))
	_uhr.basis = Basis(Vector3.FORWARD,Vector3.LEFT,Vector3.UP)
	Arms.watch(_uhr,Vector2(0.128,0.128))
	# Knopf im Ohr mit Spiralkabel
	var clear := Props.material("#d9d6cc")
	Props.box(model._head,Vector3(0.012,0.022,0.022),Vector3(0.128,0.135,0.0),clear)
	for i in 4:
		Props.box(model._head,Vector3(0.008,0.020,0.010),Vector3(0.128,0.105-i*0.022,0.018+(i%2)*0.010),clear)
	agent.position = CHAIR+Vector3(0,0,-0.05)
	agent.rotation.y = PI
	phase = "sit"
	health = HEALTH
	_since = 0.0
	_rage = false
	_dodges = 3.0
	_taking = false
	if not is_instance_valid(_sight):
		_sight = MeshInstance3D.new()
		var line := BoxMesh.new()
		line.size = Vector3(0.006,0.006,1.0)
		_sight.mesh = line
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(1.0,0.12,0.08,0.75)
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sight.material_override = paint
		_sight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(_sight)
	_sight.hide()


func _drop_agent() -> void:
	if is_instance_valid(agent):
		agent.queue_free()
	agent = null
	model = null
	phase = "off"
	if _bar:
		_bar.hide()
	if is_instance_valid(_sight):
		_sight.hide()
	if _screens:
		_screens.set_shader_parameter("alarm",0.0)
	for ghost in _ghosts:
		if is_instance_valid(ghost[0]):
			ghost[0].queue_free()
	_ghosts.clear()


func _say(text: String, seconds := 3.0) -> void:
	_caption.text = "%s:  %s" % [TITLE,text]
	_caption_left = seconds
	_caption.show()


func _turn_to(next: String) -> void:
	phase = next
	_since = 0.0


func _physics_process(delta: float) -> void:
	if _caption_left>0.0:
		_caption_left -= delta
		_caption.visible = _caption_left>0.0
	if not is_instance_valid(agent) or not _inside:
		return
	var player := _me()
	if not player:
		return
	_since += delta
	_hurt = maxf(0.0,_hurt-delta*3.0)
	_lean = move_toward(_lean,0.0,delta*2.1) if phase!="dodge" else move_toward(_lean,1.0,delta*8.0)
	var gap := (player.global_position-agent.global_position).slide(Vector3.UP)
	match phase:
		"sit":
			if gap.length()<9.0 or _since>14.0:
				_wake()
		"rise":
			if _since>2.4:
				_turn_to("walk")
				_say("Ein Name. Eine Tür. Vier Ziffern. Und doch stehen Sie hier.",3.6)
		"walk":
			_go(CELL+Vector3(0,0,-3.6),2.1,delta)
			_face(gap,delta,6.0)
			if _since>3.4:
				_begin()
		"fight","dodge","stagger":
			_fight(player,gap,delta)
		"kneel":
			if _since>2.3:
				_fall()
	_pose(player,gap,delta)
	_fade_ghosts(delta)
	_bar.queue_redraw()


func _wake() -> void:
	_turn_to("rise")
	_say("Sie sollten nicht hier sein.",2.4)
	Sounds.play_effect(world,&"heist_sting_reveal",-10.0)


func _begin() -> void:
	_turn_to("fight")
	_say("Sie sind ein Rundungsfehler. Ich korrigiere das.",2.8)
	Sounds.play_effect(world,&"heist_sting_boss",-9.0)
	_bar.show()
	_next_shot = 0.9
	_pick_goal()


func _pick_goal() -> void:
	var player := _me()
	var from: Vector3 = player.global_position-CELL
	var best := Vector3.ZERO
	var score := -INF
	for i in 10:
		var at := Vector3(randf_range(-6.0,5.4),0,randf_range(-5.0,8.6))
		if PILLARS.any(func(pillar): return Vector2(at.x-pillar.x,at.z-pillar.z).length()<1.1):
			continue
		var gap := Vector2(at.x-from.x,at.z-from.z).length()
		var value := -absf(gap-(4.2 if _rage else 6.0))-Vector2(at.x,at.z).distance_to(Vector2(agent.position.x,agent.position.z))*0.25+randf()*1.5
		if value>score:
			score = value
			best = at
	_goal = CELL+best


func _go(goal: Vector3, speed: float, delta: float) -> void:
	var way := (goal-agent.global_position).slide(Vector3.UP)
	var want := way.limit_length(1.0)*speed if way.length()>0.15 else Vector3.ZERO
	_walk = _walk.move_toward(want,delta*speed*5.0)
	agent.velocity = _walk+Vector3.DOWN*2.0
	agent.move_and_slide()
	agent.global_position.y = maxf(agent.global_position.y,CELL.y)


func _face(gap: Vector3, delta: float, speed: float) -> void:
	if gap.length()>0.05:
		agent.rotation.y = lerp_angle(agent.rotation.y,atan2(-gap.x,-gap.z),1.0-exp(-speed*delta))


func _sees(player: CharacterBody3D) -> bool:
	return world.field_site._ray(_muzzle(),player.global_position+Vector3.UP*0.25).is_empty()


func _muzzle() -> Vector3:
	return agent.global_position+Vector3.UP*1.38+agent.global_basis*Vector3(0.10,0,-0.62)


func _fight(player: CharacterBody3D, gap: Vector3, delta: float) -> void:
	if player.health<=0:
		_sight.hide()
		_walk = Vector3.ZERO
		return
	_dodges = minf(4.0 if _rage else 3.0,_dodges+delta*(0.65 if _rage else 0.45))
	_face(gap,delta,9.0)
	if phase=="dodge":
		_go(agent.global_position+agent.global_basis.x*_lean_side*2.0,2.6,delta)
		if _since>0.46:
			_turn_to("fight")
		return
	if phase=="stagger":
		_go(agent.global_position,1.0,delta)
		if _since>0.55:
			_turn_to("fight")
		return
	# Tritt, wenn jemand zu nah kommt: erst das Bein hoch, dann die Wucht.
	if _kick>=0.0:
		_kick += delta
		_go(agent.global_position,1.0,delta)
		if _kick>=0.34 and _kick-delta<0.34 and gap.length()<2.1:
			player.apply_damage(11,agent.global_position,&"",&"torso")
			player.dash = gap.normalized()*8.5
			Sounds.play_effect(world,&"land",-4.0,0.8)
		if _kick>0.75:
			_kick = -1.0
			_slack = 1.1
			_pick_goal()
		return
	_slack = maxf(0.0,_slack-delta)
	if gap.length()<1.7 and _slack<=0.0 and _burst==0:
		_kick = 0.0
		_tell = 0.0
		_sight.hide()
		return
	# Im Zorn wechselt er blitzschnell die Stellung.
	if _dash>0.0:
		_dash -= delta
		_go(_goal,13.0,delta)
		_next_ghost -= delta
		if _next_ghost<=0.0:
			_next_ghost = 0.05
			_ghost()
		return
	var aiming := _tell>0.0 or _burst>0
	_go(_goal,(1.0 if aiming else 4.4 if _rage else 3.1),delta)
	if (_goal-agent.global_position).slide(Vector3.UP).length()<0.5 and not aiming:
		_pick_goal()
	_next_shot -= delta
	if _burst>0:
		if _next_shot<=0.0:
			_burst -= 1
			_shoot(player)
			_next_shot = 0.15 if _burst>0 else randf_range(0.8,1.3) if _rage else randf_range(1.3,2.0)
			if _burst==0:
				_sight.hide()
				if _rage and randf()<0.6:
					_pick_goal()
					_dash = 0.38
					Sounds.play_effect(world,&"swish",-6.0,0.6)
	elif _tell>0.0:
		_tell -= delta
		_aimed = _aimed.lerp(player.global_position+Vector3.UP*0.22,1.0-exp(-7.0*delta))
		_draw_sight()
		if _tell<=0.0:
			_burst = 4 if _rage else 3
			_next_shot = 0.0
	elif _next_shot<=0.0:
		if _sees(player):
			_tell = 0.42 if _rage else 0.55
			_aimed = player.global_position+Vector3.UP*0.22+gap.cross(Vector3.UP).normalized()*randf_range(-0.9,0.9)
			Sounds.play_at(world,&"aim",agent.global_position,20.0,-8.0,1.3)
		else:
			_next_shot = 0.3
			_pick_goal()


func _draw_sight() -> void:
	var from := _muzzle()
	var way := from.direction_to(_aimed)
	var hit: Dictionary = world.field_site._ray(from,from+way*30.0)
	var to: Vector3 = hit.get("position",from+way*30.0)
	_sight.show()
	_sight.global_transform = Transform3D(Basis.looking_at(way)*Basis.from_scale(Vector3(1,1,from.distance_to(to))),from.lerp(to,0.5))


## Die Kugel fliegt dahin, wohin der rote Strich zeigte: Wer zur Seite springt, wird nicht getroffen.
func _shoot(player: CharacterBody3D) -> void:
	var from := _muzzle()
	_aimed = _aimed.lerp(player.global_position+Vector3.UP*0.22,0.35)
	var way := (from.direction_to(_aimed)+Vector3(randf_range(-1,1),randf_range(-0.5,0.5),randf_range(-1,1))*0.018).normalized()
	var hit: Dictionary = world.field_site._ray(from,from+way*40.0)
	var to: Vector3 = hit.get("position",from+way*40.0)
	var middle := player.global_position+Vector3.UP*0.1
	var near := Geometry3D.get_closest_point_to_segment(middle,from,to)
	var normal: Vector3 = hit.get("normal",Vector3.ZERO)
	if near.distance_to(middle)<0.44:
		to = near
		normal = Vector3.ZERO
		player.apply_damage(9 if _rage else 8,from,&"rounds",&"torso")
	_draw_sight()
	world.field_site._shot_effect(from,PackedVector3Array([to]),PackedVector3Array([normal]),PackedInt32Array([-1]),true,true,from,way,0,false,GUN)


# ---------------------------------------------------------------- Was der Spieler ihm antut

## Schuss des eigenen Spielers (field_site.fire).
func shot(from: Vector3, way: Vector3, weapon: StringName) -> void:
	if phase in ["off","empty","dead","kneel"] or not _inside:
		return
	var spec := Catalog.weapon(weapon)
	if spec.style==&"launcher":
		return
	var power := 95.0 if weapon in Catalog.CANNONS else 5.0 if spec.style==&"flamethrower" else 70.0 if int(spec.pellets)>1 or spec.style==&"bolt" else 31.0
	strike(from,way,float(spec.range),power,true)


## Trifft der Strahl den Agenten? Kugeln weicht er aus, solange er noch Kraft dafür hat. true = der Schlag ging an ihn.
func strike(from: Vector3, way: Vector3, reach: float, power: float, bullet := false) -> bool:
	if phase in ["off","empty","dead","kneel"] or not is_instance_valid(agent) or not _inside:
		return false
	var query := PhysicsRayQueryParameters3D.create(from,from+way*reach,1|BODY_LAYER)
	var player := _me()
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.get("collider")!=agent:
		return false
	if phase in ["sit","rise","walk"]:
		if phase=="sit":
			_wake()
		if phase=="rise":
			return true
		_begin()
	var open: bool = phase=="stagger" or _burst>0 or _kick>=0.0 or _tell>0.0 and _tell<0.25
	if bullet and phase=="dodge":
		return true
	if bullet and not open and _dodges>=1.0:
		_dodges -= 1.0
		_lean_side = 1.0 if randf()<0.5 else -1.0
		_tell = 0.0
		_burst = 0
		_dash = 0.0
		_sight.hide()
		_next_shot = maxf(_next_shot,0.7)
		_turn_to("dodge")
		for i in 3:
			_ghost(Vector3(_lean_side*(i-1)*0.16,0,0))
		Sounds.play_at(world,&"swish",agent.global_position,20.0,-5.0,0.7)
		return true
	var head: bool = bullet and float(hit.position.y)-agent.global_position.y>1.46
	_wound(power*(1.7 if head else 1.0),hit.position,way,bullet)
	player.hud.confirm_hit(&"headshot" if head else &"shot" if bullet else &"melee")
	return true


func blast(at: Vector3, reach: float) -> void:
	if phase in ["fight","dodge","stagger","walk"] and is_instance_valid(agent) and _inside:
		var gap := agent.global_position.distance_to(at)
		if gap<reach:
			if phase=="walk":
				_begin()
			_wound(260.0*(1.0-gap/reach*0.6),agent.global_position+Vector3.UP,at.direction_to(agent.global_position),false)


func _wound(loss: float, at: Vector3, way: Vector3, bullet: bool) -> void:
	# Ein einziger Treffer nimmt nie mehr als ein Viertel.
	health = maxf(0.0,health-minf(loss,HEALTH*0.25))
	_hurt = 1.0
	if loss>6.0:
		world.gore.hit(at,way,1)
	if not bullet and loss>6.0:
		Sounds.play_at(world,&"object_impact",at,16.0,-6.0,1.1)
	if health<=0.0:
		_turn_to("kneel")
		_say("Endlich … eine Abweichung.",3.0)
		_sight.hide()
		_bar.hide()
		_walk = Vector3.ZERO
		_screens.set_shader_parameter("alarm",0.0)
		Sounds.play_effect(world,&"heist_time_stop",-9.0,1.2)
		return
	if health<HEALTH*0.5 and not _rage:
		_rage = true
		_dodges = 4.0
		_screens.set_shader_parameter("alarm",1.0)
		for lamp in _lamps:
			lamp.light_color = Color("#ffb0a0")
		_say("Genug simuliert.",2.4)
		Sounds.play_effect(world,&"heist_alarm",-16.0)
		_turn_to("stagger")
	elif loss>26.0 and phase!="stagger" and randf()<0.22:
		_tell = 0.0
		_burst = 0
		_sight.hide()
		_turn_to("stagger")


func _fall() -> void:
	_turn_to("dead")
	world.bestiary.award(multiplayer.get_unique_id(),&"agent_null")
	Sounds.play_at(world,&"land",agent.global_position,24.0,-3.0,0.8)
	for lamp in _lamps:
		lamp.light_color = Color("#d9ffe9")


func _take(player: CharacterBody3D) -> void:
	_taking = true
	var gear: Node = player.gear
	if gear.inventory._find_place(gear.inventory._occupied(),Vector2i.ONE).size==Vector2i.ZERO and gear.belt_item(3)!=&"":
		gear.notice("Kein Platz im Inventar.")
		_taking = false
		return
	# Zu ihm hinunter greifen, dann die Uhr anlegen.
	gear._small_pickup = &"spy_watch"
	gear._pickup_time = gear.SMALL_PICKUP_TIME
	gear._pickup_height = -10.0
	Sounds.play_effect(world,&"cloth",-5.0)
	await get_tree().create_timer(gear.SMALL_PICKUP_TIME+0.1).timeout
	if not is_instance_valid(player) or player.health<=0 or not is_instance_valid(_uhr):
		_taking = false
		return
	gear._seen.erase(&"spy_watch")
	if gear.take_loot(&"spy_watch",1)==0:
		_taking = false
		return
	_uhr.hide()
	Book.find(&"spy_watch")
	await get_tree().create_timer(3.1).timeout
	gear.notice("Rechte Maustaste: zielen und zoomen · linke dazu: Laser")


# ---------------------------------------------------------------- Bild

func _pose(player: CharacterBody3D, gap: Vector3, delta: float) -> void:
	var speed := agent.global_basis.inverse()*_walk
	var armed: bool = phase not in ["sit","rise","kneel","dead"]
	var kit := 1|Catalog.encode_parts({&"barrel":&"suppressor"})<<4 if armed else 0
	if armed and (phase=="fight" or phase=="dodge") and _dash<=0.0:
		kit |= Catalog.AIM_KIT
	var pitch := clampf(atan2(player.global_position.y+0.2-agent.global_position.y-1.4,maxf(0.5,gap.length())),-0.7,0.5)
	model.animate(delta,Vector2(speed.x,speed.z),true,pitch,0.0,0.0,kit,0.0,GUN,0.0,-1.0,Vector3.ZERO,Vector2(-1,0),&"",Vector2.ZERO)
	model.position = Vector3(0,0.84,0)
	model.rotation = Vector3.ZERO
	match phase:
		"sit":
			model.position.y = 0.50
			model.stool_pose()
			model._reach_hand(0,Vector3(-0.07,0.12,-0.30),1.0)
			model._reach_hand(1,Vector3(0.07,0.12,-0.30),1.0)
		"rise":
			# Steht auf, richtet die Brille, knöpft das Sakko zu.
			var up := smoothstep(0.1,0.9,_since)
			agent.position = (CHAIR+Vector3(0,0,-0.05)).lerp(CHAIR+Vector3(-1.9 if up>0.0 else 0.0,0,0),smoothstep(0.8,2.4,_since))
			_walk = Vector3.LEFT*1.2 if _since>0.8 else Vector3.ZERO
			model.position.y = lerpf(0.50,0.84,up)
			for i in 2:
				model._thighs[i].rotation.x = lerpf(1.37,model._thighs[i].rotation.x,up)
				model._shins[i].rotation.x = lerpf(-1.73,model._shins[i].rotation.x,up)
			var fix := sin(PI*clampf((_since-1.0)/0.9,0.0,1.0))
			model._reach_hand(1,Vector3(0.05,0.60,-0.20),fix)
			_face(gap,delta,4.0)
		"kneel":
			var down := smoothstep(0.0,0.5,_since)
			model.position.y = 0.84-0.36*down
			model._torso.rotation.x = -0.25*down+sin(_since*3.0)*0.03
			model._head.rotation.x = -0.30*down
			for i in 2:
				model._thighs[i].rotation = Vector3(0.10,0,(-0.09 if i==0 else 0.09))
				model._shins[i].rotation = Vector3(-1.62*down,0,0)
			model._reach_hand(1,Vector3(0.02,0.24,-0.18),down)
		"dead":
			# Kippt nach hinten auf den Rücken, der linke Arm mit der Uhr bleibt ausgestreckt.
			var over := minf(1.0,_since/0.62)
			over *= over
			model.rotation.x = PI*0.5*over
			model.position = Vector3(0,lerpf(0.48,0.16,over),0.45*over)
			for i in 2:
				model._thighs[i].rotation = Vector3(lerpf(0.10,0.05,over),0,(-0.14 if i==0 else 0.18)*over)
				model._shins[i].rotation = Vector3(lerpf(-1.62,-0.12,over),0,0)
			model._arms[0].rotation = Vector3(0,0,-1.35*over)
			model._forearms[0].rotation = Vector3(0.15,0,0)
			model._arms[1].rotation = Vector3(0,0,0.55*over)
			model._forearms[1].rotation = Vector3(0.5,0,0)
			model._head.rotation = Vector3(0.10,0.5*over,0)
	if _lean>0.0 and phase in ["fight","dodge"]:
		# Weit nach hinten und zur Seite gebogen, die Arme fliegen auseinander.
		var bend := smoothstep(0.0,1.0,_lean)
		model._hips.rotation.x += 0.55*bend
		model._torso.rotation.x += 0.75*bend
		model._torso.rotation.z -= _lean_side*0.45*bend
		model._head.rotation.x -= 0.55*bend
		model._hips.position.y -= 0.24*bend
		for i in 2:
			model._thighs[i].rotation = Vector3(0.25*bend,0,(-0.30 if i==0 else 0.30)*bend)
			model._shins[i].rotation = Vector3(-0.95*bend,0,0)
		model._reach_hand(0,Vector3(-0.62,0.30,0.10),bend)
		model._reach_hand(1,Vector3(0.62,0.38,0.05),bend)
	if _kick>=0.0:
		var lift := smoothstep(0.0,0.24,_kick)*(1.0-smoothstep(0.45,0.75,_kick))
		var out := smoothstep(0.24,0.34,_kick)*(1.0-smoothstep(0.45,0.70,_kick))
		model._thighs[1].rotation.x = 1.45*lift
		model._shins[1].rotation.x = lerpf(-1.7,-0.1,out)*lift
		model._torso.rotation.x += 0.35*lift
	if _hurt>0.0 or phase=="stagger":
		var jolt := maxf(_hurt*0.35,0.5*(1.0-smoothstep(0.0,0.55,_since)) if phase=="stagger" else 0.0)
		model._torso.rotation += Vector3(-0.5,0.4,0.0)*jolt
		model._head.rotation.x -= 0.4*jolt


## Nachbild: grüne Umrisse aus drei Klötzen, die verblassen.
func _ghost(shift := Vector3.ZERO) -> void:
	if _ghosts.size()>=12:
		return
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(0.25,1.0,0.55,0.34)
	var ghost := Node3D.new()
	_root.add_child(ghost)
	ghost.global_transform = agent.global_transform.translated_local(shift)
	for part: Node3D in [model._head,model._torso,model._hips]:
		var size: Vector3 = {model._head:Vector3(0.24,0.26,0.24),model._torso:Vector3(0.52,0.58,0.28),model._hips:Vector3(0.38,0.80,0.26)}[part]
		var lift: float = {model._head:0.12,model._torso:0.28,model._hips:-0.40}[part]
		var bit := Props.box(ghost,size,Vector3.ZERO,paint)
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bit.global_transform = Transform3D(part.global_basis.orthonormalized(),part.global_position+agent.global_basis*shift).translated_local(Vector3.UP*lift)
	_ghosts.append([ghost,paint,0.0])


func _fade_ghosts(delta: float) -> void:
	for i in range(_ghosts.size()-1,-1,-1):
		var ghost: Array = _ghosts[i]
		ghost[2] += delta
		ghost[1].albedo_color.a = 0.34*(1.0-float(ghost[2])/0.45)
		if ghost[2]>=0.45:
			ghost[0].queue_free()
			_ghosts.remove_at(i)


func _paint() -> void:
	var wide := 420.0
	var at := Vector2((_bar.size.x-wide)*0.5,118)
	_bar.draw_rect(Rect2(at-Vector2(10,26),Vector2(wide+20,46)),Color("#0a1410d8"))
	_bar.draw_string(ThemeDB.fallback_font,at-Vector2(0,8),TITLE.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#a8ffc9"))
	for i in floori(_dodges):
		_bar.draw_rect(Rect2(at+Vector2(wide-14-i*16,-18),Vector2(10,10)),Color("#7dffb0"))
	_bar.draw_rect(Rect2(at,Vector2(wide,9)),Color("#23302a"))
	_bar.draw_rect(Rect2(at,Vector2(wide*health/HEALTH,9)),Color("#ff6a55") if _rage else Color("#7dffb0"))
