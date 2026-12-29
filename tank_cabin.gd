extends Node3D
## Innenraum des Panzers für den eigenen Spieler: enger Stahlkasten mit vier Bildschirmen (vorn, links, rechts, hinten). Die Ich-Kamera
## zeichnet hier drin nur diese Ebene, die Stadt kommt allein über die kleinen Kameras außen. Pro Bild wird nur eine davon
## gezeichnet, vorn jedes zweite. So kostet der Innenraum weniger als die normale Sicht.

const Props := preload("res://prop_mesh.gd")
const LAYER := 1<<17
## Name, Ort der Außenkamera, Drehung, Bildschirm: Mitte, Drehung, Breite, Höhe, Pixel
const VIEWS := [
	["VORN",Vector3(0,1.62,-3.10),0.0,Vector3(0,1.26,-1.62),0.0,1.52,0.76,Vector2i(640,320)],
	["LINKS",Vector3(-1.75,1.75,-0.3),PI*0.5,Vector3(-1.04,1.26,-0.40),PI*0.5,1.10,0.62,Vector2i(400,226)],
	["RECHTS",Vector3(1.75,1.75,-0.3),-PI*0.5,Vector3(1.04,1.26,-0.40),-PI*0.5,1.10,0.62,Vector2i(400,226)],
	["HINTEN",Vector3(0,1.85,3.15),PI,Vector3(0,1.26,1.42),PI,1.20,0.66,Vector2i(400,220)],
]
const ORDER := [0,1,0,2,0,3]

var tank: Node3D
var _ports: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _beat := 0
var _on := false
var _mask := 0
var _far := 0.0
var _crew := 0.0


func setup(owner_tank: Node3D) -> void:
	tank = owner_tank
	name = "Innenraum"
	var look := Node3D.new()
	add_child(look)
	var wall := Props.material("#6f7a68",0.1,0.8)
	var rib := Props.material("#596353",0.15,0.75)
	var dark := Props.material("#23272a",0.2,0.6)
	var steel := Props.material("#9da39c",0.6,0.35)
	var red := Props.material("#a8362a",0.1,0.5)
	var brass := Props.material("#c79a42",0.7,0.3)
	var rubber := Props.material("#1a1b1b",0.0,0.95)
	# Boden, Decke, Wände
	Props.box(look,Vector3(2.4,0.08,3.4),Vector3(0,0.22,-0.1),dark)
	Props.box(look,Vector3(2.4,0.08,3.4),Vector3(0,1.98,-0.1),wall)
	for side: float in [-1.0,1.0]:
		Props.box(look,Vector3(0.08,1.8,3.4),Vector3(side*1.12,1.10,-0.1),wall)
	Props.box(look,Vector3(2.4,1.8,0.08),Vector3(0,1.10,-1.72),wall)
	Props.box(look,Vector3(2.4,1.8,0.08),Vector3(0,1.10,1.52),wall)
	for z: float in [-1.15,0.35,1.10]:
		for side: float in [-1.0,1.0]:
			Props.box(look,Vector3(0.07,1.7,0.10),Vector3(side*1.05,1.10,z),rib)
		Props.box(look,Vector3(2.2,0.06,0.10),Vector3(0,1.92,z),rib)
	for x: float in [-0.92,0.92]:
		for i in 7:
			Props.box(look,Vector3(0.035,0.02,0.035),Vector3(x,1.935,-1.5+i*0.45),steel)
	# Rahmen um jeden Schirm
	for view: Array in VIEWS:
		var frame := Props.pivot(look,view[3])
		frame.rotation.y = view[4]
		Props.box(frame,Vector3(view[5]+0.12,view[6]+0.12,0.05),Vector3(0,0,-0.035),dark)
		for side: float in [-1.0,1.0]:
			Props.box(frame,Vector3(0.05,view[6]+0.12,0.08),Vector3(side*(view[5]*0.5+0.04),0,-0.01),rubber)
			Props.box(frame,Vector3(view[5]+0.12,0.05,0.08),Vector3(0,side*(view[6]*0.5+0.04),-0.01),rubber)
			for i in 3:
				Props.box(frame,Vector3(0.05,0.03,0.03),Vector3(side*(0.12+i*0.09),-view[6]*0.5-0.10,0.01),red if i==0 else steel)
	# Pult mit Lenkhebeln, Pedalen und Anzeigen
	var desk := Props.box(look,Vector3(1.7,0.10,0.42),Vector3(0,0.72,-1.38),rib)
	desk.rotation.x = 0.35
	for side: float in [-1.0,1.0]:
		var lever := Props.cylinder(look,0.018,0.42,Vector3(side*0.24,0.66,-0.95),steel)
		lever.rotation.x = 0.30
		Props.box(look,Vector3(0.05,0.13,0.05),Vector3(side*0.24,0.88,-0.885),rubber)
		Props.box(look,Vector3(0.14,0.03,0.18),Vector3(side*0.16,0.34,-1.30),steel)
		for i in 4:
			var dial := Props.cylinder(look,0.045,0.02,Vector3(side*(0.36+i*0.12),0.785,-1.36),Props.material("#e8e4d4") if i%2 else brass)
			dial.rotation.x = 0.35
	# Granaten im Gestell hinten rechts, Kästen, Rohre, Feuerlöscher
	for row in 2:
		for i in 3:
			var shell := Props.cylinder(look,0.052,0.42,Vector3(0.98-row*0.115,0.52,0.98+i*0.13),brass)
			shell.rotation.x = 0.0
			Props.taper(look,0.008,0.050,0.13,1.0,Vector3(0.98-row*0.115,0.795,0.98+i*0.13),Props.material("#4d5a3c"))
	Props.box(look,Vector3(0.24,0.34,0.44),Vector3(-0.97,0.47,1.12),rib)
	Props.cylinder(look,0.065,0.34,Vector3(-0.98,0.62,-1.12),red)
	for side: float in [-1.0,1.0]:
		var pipe := Props.cylinder(look,0.026,3.2,Vector3(side*0.99,1.82,-0.1),steel)
		pipe.rotation.x = PI*0.5
	# Sitze
	for seat: Vector3 in tank.SEATS.values():
		Props.box(look,Vector3(0.40,0.09,0.40),seat+Vector3(0,-0.06,0.10),rubber)
		Props.box(look,Vector3(0.38,0.48,0.08),seat+Vector3(0,0.20,0.32),rubber)
	Props.cylinder(look,0.34,0.05,Vector3(0.48,1.93,0.40),dark)
	preload("res://static_merge.gd").merge(look)
	var glow := Props.material("#ffe9c0")
	glow.emission_enabled = true
	glow.emission = Color("#ffe2ad")
	glow.emission_energy_multiplier = 1.6
	for x: float in [-0.55,0.55]:
		Props.box(look,Vector3(0.30,0.03,0.10),Vector3(x,1.925,-0.62),glow)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,1.70,-0.2)
	lamp.omni_range = 3.4
	lamp.light_energy = 0.75
	lamp.light_color = Color("#ffe6bd")
	lamp.light_cull_mask = LAYER
	add_child(lamp)
	for view: Array in VIEWS:
		_screen(view)
	for part: VisualInstance3D in find_children("*","VisualInstance3D",true,false):
		if not part is Light3D:
			part.layers = LAYER
			if part is GeometryInstance3D:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _screen(view: Array) -> void:
	var port := SubViewport.new()
	port.size = view[7]
	port.world_3d = tank.get_world_3d()
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	port.msaa_3d = Viewport.MSAA_DISABLED
	port.positional_shadow_atlas_size = 0
	add_child(port)
	var cam := Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.12
	cam.far = 190.0
	cam.cull_mask = 0xFFFFF & ~LAYER & ~(1<<18)
	port.add_child(cam)
	_ports.append(port)
	_cams.append(cam)
	var quad := QuadMesh.new()
	quad.size = Vector2(view[5],view[6])
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_texture = port.get_texture()
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var pane := MeshInstance3D.new()
	pane.mesh = quad
	pane.material_override = skin
	pane.position = view[3]
	pane.rotation.y = view[4]
	add_child(pane)
	pane.translate_object_local(Vector3(0,0,0.004))
	var label := Label3D.new()
	label.text = view[0]
	label.font_size = 40
	label.pixel_size = 0.0011
	label.outline_size = 8
	label.modulate = Color("#b8f0a4")
	label.position = view[3]
	label.rotation.y = view[4]
	add_child(label)
	label.translate_object_local(Vector3(-view[5]*0.5+0.12,view[6]*0.5-0.05,0.012))


func show_for(player: Node3D, on: bool) -> void:
	var camera: Camera3D = player.camera
	if on!=_on:
		_on = on
		visible = on
		if on:
			_mask = camera.cull_mask
			_far = camera.far
			camera.cull_mask = LAYER
			camera.far = 7.0
			for port in _ports:
				port.render_target_update_mode = SubViewport.UPDATE_ONCE
		else:
			camera.cull_mask = _mask
			camera.far = _far
			for port in _ports:
				port.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_mark_crew(false)


func _process(delta: float) -> void:
	if not _on:
		return
	for i in _cams.size():
		_cams[i].global_transform = tank.global_transform*Transform3D(Basis(Vector3.UP,VIEWS[i][2])*Basis(Vector3.RIGHT,-0.06),VIEWS[i][1])
	_beat = (_beat+1)%ORDER.size()
	_ports[ORDER[_beat]].render_target_update_mode = SubViewport.UPDATE_ONCE
	_crew -= delta
	if _crew<=0.0:
		_crew = 0.7
		_mark_crew(true)


## Mitfahrer sieht man innen: ihre Figuren bekommen zusätzlich diese Ebene.
func _mark_crew(on: bool) -> void:
	var world: Node = tank.world_site().get_parent()
	for player in world.players.get_children():
		if player.is_multiplayer_authority():
			continue
		var with: bool = on and tank.has_occupant(player.get_multiplayer_authority())
		for part: VisualInstance3D in player.model.find_children("*","VisualInstance3D",true,false):
			if not part is Light3D:
				part.layers = part.layers|LAYER if with else part.layers&~LAYER
