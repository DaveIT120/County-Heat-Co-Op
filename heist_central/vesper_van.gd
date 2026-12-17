extends Node3D
## Vespers schwarzer Kastenwagen (Neubau). Vorne ist -Z, Ursprung am Boden in der Fahrzeugmitte.
## Lackschwarz mit roter Zierlinie, Chrom, kleinem goldenen Uhren-Emblem. Echte Schiebetür rechts
## (die Wand hat dort eine Öffnung), zwei Hecktüren, Laderaum mit Bänken, Planungstisch und Licht.
## Räder drehen sich und die Vorderräder lenken, sobald der Van fährt.
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Sounds := preload("res://field_audio.gd")
const Models := preload("res://heist_central/blender_models.gd")
## Blender-Modell (art/blender/heist_van.blend). Fehlt es, wird der Van aus Boxen gebaut.
const F := "heist_van"

const LENGTH := 5.3
const WIDTH := 2.04
const FLOOR := 0.64
const BELT := 1.38
const ROOF := 2.26
const FRONT := -2.65
const BACK := 2.65
const CAB := -0.85
const SLIDE_FROM := -0.62
const SLIDE_TO := 1.18
const WHEEL_Z := [-1.72,1.72]
const WHEEL_R := 0.38
const STEER_Z := -1.62

var left_door: Node3D
var right_door: Node3D
var slider: Node3D
var driver: Node3D
var body: StaticBody3D
var wheels: Array[Node3D] = []
var opened := false
var paint := P.material("#0c0c0f",0.55,0.16)
var trim := P.material("#16161a",0.35,0.45)
var stripe := P.material("#7a1c18",0.45,0.30)
var chrome := P.material("#a3a39e",0.85,0.16)
var glass := P.material("#3a4a52",0.30,0.04)
var rubber := P.material("#1b1a1b",0.0,0.92)
var rim := P.material("#5a1a16",0.55,0.30)
var gold := P.material("#c8a45a",0.85,0.25)
var leather := P.material("#3a2722",0.05,0.70)
var floor_mat := P.material("#2a2624",0.05,0.85)
var lamp := P.material("#f3ead0",0.1,0.3)
var tail := P.material("#8c1712",0.2,0.3)
var _last_position := Vector3.INF
var _last_yaw := 0.0
var _steer := 0.0
var _slide := 0.0
var _doors := 0.0


func build() -> void:
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.32
	var model := P.pivot(self,Vector3.ZERO)
	body = StaticBody3D.new()
	add_child(body)
	P.solid_box(body,Vector3(WIDTH,ROOF-0.35,LENGTH-0.1),Vector3(0,0.35+(ROOF-0.35)*0.5,0))
	P.area(self,Vector3(0.9,1.8,2.3),Vector3(WIDTH*0.5+0.1,1.17,(SLIDE_FROM+SLIDE_TO)*0.5),&"heist_board")
	P.area(self,Vector3(2.18,0.64,0.79),Vector3(0,1.47,BACK+0.1),&"heist_van_rear")
	var shell := Models.part(F,"Karosserie")
	if shell:
		model.add_child(shell)
		_cargo_light()
	else:
		_chassis(model)
		_cab(model)
		_cargo(model)
		_details(model)
		_interior(model)
	for side in [-1,1]:
		for z in WHEEL_Z:
			wheels.append(_wheel(side,z))
	slider = _slider()
	left_door = _rear(-1)
	right_door = _rear(1)
	_make_driver()
	Materials.compact(model,110.0,false)


## Unterboden, Schweller, Radkästen, Stoßstangen.
func _chassis(model: Node3D) -> void:
	P.box(model,Vector3(WIDTH-0.12,0.22,LENGTH-0.3),Vector3(0,0.42,0),trim)
	P.box(model,Vector3(WIDTH-0.04,0.05,LENGTH-0.5),Vector3(0,FLOOR-0.02,0.05),floor_mat)
	for side in [-1,1]:
		var x: float = side*(WIDTH*0.5)
		# Schweller zwischen den Rädern und vor/hinter ihnen.
		P.box(model,Vector3(0.06,0.30,2.3),Vector3(x,0.66,0),paint)
		P.box(model,Vector3(0.06,0.30,0.4),Vector3(x,0.66,FRONT+0.25),paint)
		P.box(model,Vector3(0.06,0.30,0.4),Vector3(x,0.66,BACK-0.25),paint)
		for z in WHEEL_Z:
			# Radlauf: Bogen aus drei Stücken, darunter dunkle Radhausschale.
			P.box(model,Vector3(0.10,0.08,1.02),Vector3(x*1.01,0.98,z),paint)
			P.box(model,Vector3(0.10,0.22,0.12),Vector3(x*1.01,0.86,z-0.48),paint).rotation.x = -0.6
			P.box(model,Vector3(0.10,0.22,0.12),Vector3(x*1.01,0.86,z+0.48),paint).rotation.x = 0.6
			P.box(model,Vector3(0.02,0.5,0.95),Vector3(x*0.86,0.72,z),P.material("#060607"))
	P.box(model,Vector3(WIDTH+0.08,0.16,0.18),Vector3(0,0.55,FRONT-0.02),chrome)
	P.box(model,Vector3(WIDTH+0.06,0.16,0.18),Vector3(0,0.55,BACK+0.02),chrome)
	P.box(model,Vector3(0.40,0.05,0.30),Vector3(0,0.47,BACK+0.12),chrome)


## Motorhaube, Kühlergrill, Windschutzscheibe, Fahrerhaus mit Seitenfenstern.
func _cab(model: Node3D) -> void:
	var hood_z := (FRONT+CAB)*0.5-0.32
	P.box(model,Vector3(WIDTH,0.66,1.0),Vector3(0,0.95,FRONT+0.5),paint)
	var hood := P.box(model,Vector3(WIDTH-0.04,0.06,1.08),Vector3(0,1.30,FRONT+0.52),paint)
	hood.rotation.x = 0.06
	# Grill: Chromrahmen, schwarze Lamellen.
	P.box(model,Vector3(1.14,0.40,0.03),Vector3(0,0.98,FRONT-0.01),chrome)
	P.box(model,Vector3(1.06,0.34,0.03),Vector3(0,0.98,FRONT-0.025),trim)
	for row in 5:
		P.box(model,Vector3(1.02,0.022,0.035),Vector3(0,0.84+row*0.07,FRONT-0.035),chrome)
	for side in [-1,1]:
		var lamp_mesh := P.cylinder(model,0.13,0.05,Vector3(side*0.77,1.02,FRONT-0.02),lamp)
		lamp_mesh.rotation.x = PI*0.5
		P.cylinder(model,0.15,0.035,Vector3(side*0.77,1.02,FRONT-0.005),chrome).rotation.x = PI*0.5
		P.box(model,Vector3(0.18,0.06,0.03),Vector3(side*0.77,0.80,FRONT-0.02),P.material("#d98a2a"))
	# Fahrerhaus-Unterteil zwischen Haube und Laderaum.
	P.box(model,Vector3(WIDTH,BELT-0.62,CAB-(FRONT+1.0)),Vector3(0,(BELT+0.62)*0.5,(FRONT+1.0+CAB)*0.5),paint)
	# Windschutzscheibe, geneigt, mit Rahmen.
	var shield_h := ROOF-BELT
	var screen := P.pivot(model,Vector3(0,BELT,FRONT+0.86))
	screen.rotation.x = 0.36
	P.box(screen,Vector3(WIDTH-0.16,shield_h*1.08,0.04),Vector3(0,shield_h*0.54,0),glass)
	for side in [-1,1]:
		P.box(screen,Vector3(0.09,shield_h*1.1,0.07),Vector3(side*(WIDTH*0.5-0.05),shield_h*0.55,0),paint)
	P.box(screen,Vector3(WIDTH,0.08,0.08),Vector3(0,shield_h*1.09,0),paint)
	var roof_front := FRONT+0.86+sin(0.36)*shield_h*1.08
	# Seitenfenster vorne (beide Seiten) mit Rahmen.
	for side in [-1,1]:
		var x: float = side*WIDTH*0.5
		var span := CAB-roof_front
		P.box(model,Vector3(0.05,ROOF-BELT-0.14,span-0.12),Vector3(x,(BELT+ROOF)*0.5,(roof_front+CAB)*0.5),glass)
		P.box(model,Vector3(0.07,0.07,span),Vector3(x,ROOF-0.04,(roof_front+CAB)*0.5),paint)
		P.box(model,Vector3(0.07,ROOF-BELT,0.1),Vector3(x,(BELT+ROOF)*0.5,CAB),paint)
		# Außenspiegel.
		P.box(model,Vector3(0.05,0.05,0.24),Vector3(x+side*0.1,BELT+0.18,roof_front+0.15),chrome)
		P.box(model,Vector3(0.06,0.22,0.15),Vector3(x+side*0.2,BELT+0.22,roof_front+0.15),paint)
		# Türgriff Fahrerhaus.
		P.box(model,Vector3(0.03,0.04,0.18),Vector3(x+side*0.02,BELT-0.12,CAB-0.35),chrome)
	P.box(model,Vector3(WIDTH,0.08,CAB-roof_front+0.02),Vector3(0,ROOF-0.04,(roof_front+CAB)*0.5),paint)


## Laderaum: geschlossene Wände (rechts mit Türöffnung), Dach, Heckrahmen.
func _cargo(model: Node3D) -> void:
	var left := -WIDTH*0.5
	var right := WIDTH*0.5
	P.box(model,Vector3(0.05,ROOF-0.62,BACK-CAB),Vector3(left,(ROOF+0.62)*0.5,(CAB+BACK)*0.5),paint)
	# Rechte Wand: Stück vor und hinter der Schiebetür, Sturz darüber.
	P.box(model,Vector3(0.05,ROOF-0.62,SLIDE_FROM-CAB),Vector3(right,(ROOF+0.62)*0.5,(CAB+SLIDE_FROM)*0.5),paint)
	P.box(model,Vector3(0.05,ROOF-0.62,BACK-SLIDE_TO),Vector3(right,(ROOF+0.62)*0.5,(SLIDE_TO+BACK)*0.5),paint)
	P.box(model,Vector3(0.05,0.14,SLIDE_TO-SLIDE_FROM),Vector3(right,ROOF-0.07,(SLIDE_FROM+SLIDE_TO)*0.5),paint)
	P.box(model,Vector3(0.012,0.03,BACK-SLIDE_FROM+0.2),Vector3(right+0.035,ROOF-0.18,(SLIDE_FROM+BACK)*0.5),chrome)
	P.box(model,Vector3(WIDTH+0.02,0.08,BACK-CAB),Vector3(0,ROOF-0.04,(CAB+BACK)*0.5),paint)
	# Dachkante und Regenrinne.
	for side in [-1,1]:
		P.box(model,Vector3(0.035,0.035,BACK-FRONT-1.0),Vector3(side*(WIDTH*0.5+0.02),ROOF-0.07,(CAB+BACK)*0.5-0.4),trim)
	# Heckrahmen um die Türen.
	P.box(model,Vector3(WIDTH,0.12,0.08),Vector3(0,ROOF-0.06,BACK),paint)
	for side in [-1,1]:
		P.box(model,Vector3(0.08,ROOF-0.62,0.08),Vector3(side*(WIDTH*0.5-0.04),(ROOF+0.62)*0.5,BACK),paint)
		P.box(model,Vector3(0.10,0.34,0.06),Vector3(side*(WIDTH*0.5-0.05),1.02,BACK+0.03),tail)
		P.box(model,Vector3(0.10,0.10,0.06),Vector3(side*(WIDTH*0.5-0.05),0.78,BACK+0.03),P.material("#d98a2a"))


## Zierlinie, Emblem, Kennzeichen, Dachlampe.
func _details(model: Node3D) -> void:
	for side in [-1,1]:
		var x: float = side*(WIDTH*0.5+0.03)
		P.box(model,Vector3(0.012,0.05,LENGTH-0.3),Vector3(x,BELT-0.05,0.02),stripe)
		P.box(model,Vector3(0.012,0.018,LENGTH-0.4),Vector3(x,BELT-0.11,0.02),stripe)
		# Goldene Taschenuhr als Emblem am Laderaum (rechts auf dem hinteren Wandstück).
		var emblem_z := (SLIDE_TO+BACK)*0.5 if side>0 else 0.9
		var emblem := P.pivot(model,Vector3(x+side*0.004,1.78,emblem_z))
		emblem.rotation.z = PI*0.5*side
		P.cylinder(emblem,0.19,0.012,Vector3.ZERO,gold)
		P.cylinder(emblem,0.16,0.016,Vector3.ZERO,P.material("#111013"))
		P.box(emblem,Vector3(0.012,0.02,0.11),Vector3(0,0.012,0.05),gold)
		P.box(emblem,Vector3(0.08,0.02,0.012),Vector3(0.035,0.012,0),gold)
		P.box(emblem,Vector3(0.05,0.02,0.05),Vector3(0,0,0.21),gold)
	P.box(model,Vector3(0.52,0.12,0.02),Vector3(0,0.70,BACK+0.12),P.material("#e9e4d4"))
	P.box(model,Vector3(0.52,0.12,0.02),Vector3(0,0.70,FRONT-0.11),P.material("#e9e4d4"))
	P.box(model,Vector3(0.36,0.05,0.12),Vector3(0,ROOF+0.025,CAB+0.4),P.material("#8a1c16",0.3,0.4))


## Innenraum: Fahrersitze, Lenkrad, Armaturenbrett, Trennwand, Bänke, Tisch, Licht.
func _interior(model: Node3D) -> void:
	P.box(model,Vector3(WIDTH-0.1,0.35,0.30),Vector3(0,1.15,FRONT+0.98),trim)
	for x in [-0.5,0.5]:
		P.box(model,Vector3(0.5,0.12,0.5),Vector3(x,0.98,CAB-0.42),leather)
		P.box(model,Vector3(0.5,0.62,0.1),Vector3(x,1.32,CAB-0.15),leather)
	var wheel := P.pivot(model,Vector3(-0.5,1.30,STEER_Z))
	wheel.rotation.x = -1.0
	P.cylinder(wheel,0.18,0.025,Vector3.ZERO,trim)
	P.box(wheel,Vector3(0.05,0.05,0.30),Vector3(0,-0.05,0.15),trim)
	# Trennwand mit Durchreiche zum Laderaum.
	P.box(model,Vector3(WIDTH-0.1,0.55,0.04),Vector3(0,0.92,CAB+0.02),trim)
	P.box(model,Vector3(0.45,ROOF-1.2,0.04),Vector3(-0.72,(ROOF+1.2)*0.5,CAB+0.02),trim)
	P.box(model,Vector3(0.45,ROOF-1.2,0.04),Vector3(0.72,(ROOF+1.2)*0.5,CAB+0.02),trim)
	# Bänke an beiden Wänden (Sitzhöhe passt zu seat()).
	for side in [-1,1]:
		var x: float = side*0.74
		var length := 2.6 if side<0 else 1.22
		var center := 1.15 if side<0 else 1.84
		P.box(model,Vector3(0.40,0.30,length),Vector3(x,0.80,center),trim)
		P.box(model,Vector3(0.44,0.09,length),Vector3(x,0.98,center),leather)
		P.box(model,Vector3(0.08,0.55,length),Vector3(side*0.95,1.35,center),leather)
		for z in ([0.25,1.0,1.75] if side<0 else [1.75]):
			P.box(model,Vector3(0.05,0.05,0.34),Vector3(side*0.9,1.75,z),chrome)
	# Planungstisch mit Grundriss des Zentralamts.
	var table := P.pivot(model,Vector3(0,1.0,1.0))
	P.box(table,Vector3(0.55,0.05,1.1),Vector3.ZERO,leather)
	P.box(table,Vector3(0.48,0.006,1.0),Vector3.UP*0.03,P.material("#3e5b74"))
	for i in 7:
		P.box(table,Vector3(0.40,0.008,0.012),Vector3(0,0.036,(i-3)*0.13),P.material("#d5e1e6"))
	P.box(table,Vector3(0.10,0.02,0.10),Vector3(0.12,0.04,-0.32),gold)
	P.box(table,Vector3(0.06,0.42,0.06),Vector3(0,-0.21,0),chrome)
	_cargo_light()
	P.box(model,Vector3(0.3,0.03,0.12),Vector3(0,ROOF-0.1,1.0),P.material("#ffcf9a"))


func _cargo_light() -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("#ff9a6a")
	light.light_energy = 0.9
	light.omni_range = 3.2
	light.shadow_enabled = false
	light.position = Vector3(0,ROOF-0.25,1.0)
	add_child(light)


func _wheel(side: int,z: float) -> Node3D:
	var pivot := P.pivot(self,Vector3(side*(WIDTH*0.5-0.08),WHEEL_R,z))
	var spin := P.pivot(pivot,Vector3.ZERO)
	spin.name = "Spin"
	var tyre := Models.part(F,"Rad")
	if tyre:
		spin.add_child(tyre)
		tyre.rotation.y = 0.0 if side>0 else PI
		return pivot
	P.cylinder(spin,WHEEL_R,0.26,Vector3.ZERO,rubber).rotation.z = PI*0.5
	P.cylinder(spin,0.24,0.27,Vector3(side*0.005,0,0),rim).rotation.z = PI*0.5
	P.cylinder(spin,0.10,0.29,Vector3(side*0.01,0,0),chrome).rotation.z = PI*0.5
	for i in 5:
		var angle := i*TAU/5
		P.box(spin,Vector3(0.29,0.03,0.03),Vector3(side*0.01,sin(angle)*0.16,cos(angle)*0.16),chrome)
	return pivot


func _slider() -> Node3D:
	var pivot := P.pivot(self,Vector3(WIDTH*0.5+0.035,0.0,0.0))
	var span := SLIDE_TO-SLIDE_FROM
	var mid := (SLIDE_FROM+SLIDE_TO)*0.5
	var panel := Models.part(F,"Schiebetuer")
	if panel:
		pivot.add_child(panel)
		return pivot
	P.box(pivot,Vector3(0.05,ROOF-0.78,span),Vector3(0,(ROOF+0.62)*0.5-0.08,mid),paint)
	P.box(pivot,Vector3(0.012,0.05,span),Vector3(0.03,BELT-0.05,mid),stripe)
	P.box(pivot,Vector3(0.03,0.05,0.22),Vector3(0.04,BELT-0.2,SLIDE_FROM+0.18),chrome)
	return pivot


func _rear(side: int) -> Node3D:
	var pivot := P.pivot(self,Vector3(side*(WIDTH*0.5-0.08),0,BACK+0.05))
	var height := ROOF-0.74
	var center := (ROOF+0.62)*0.5-0.03
	var leaf := Models.part(F,"Hecktuer_R" if side>0 else "Hecktuer_L")
	if leaf:
		pivot.add_child(leaf)
		return pivot
	P.box(pivot,Vector3(0.92,height,0.06),Vector3(-side*0.46,center,0),paint)
	P.box(pivot,Vector3(0.62,0.42,0.065),Vector3(-side*0.48,ROOF-0.42,0.002),glass)
	P.box(pivot,Vector3(0.92,0.05,0.07),Vector3(-side*0.46,BELT-0.05,0.003),stripe)
	P.box(pivot,Vector3(0.04,0.18,0.06),Vector3(-side*0.85,1.25,0.04),chrome)
	return pivot


func _make_driver() -> void:
	driver = preload("res://crew_model.gd").new()
	add_child(driver)
	driver.position = Vector3(-0.5,0.92,CAB-0.42)
	var source := "res://bar_cast/characters/vesper.gd"
	if ResourceLoader.exists(source):
		var script: GDScript = load(source)
		driver.build(script.JACKET,false,"",script.APPEARANCE)
		script.dress(driver)
		_fold_wings()
	else:
		driver.build(Color("#222027"),false)


## Im Fahrerhaus ist kein Platz: Flügel eng an den Rücken falten, sonst ragen sie durch die Tür.
func _fold_wings() -> void:
	for wing in driver.find_children("Flügel*","Node3D",true,false):
		var side := float(wing.get_meta("side",1.0))
		wing.scale = Vector3(0.38,0.55,0.38)
		wing.rotation = Vector3(0.25,side*1.25,0.0)
		wing.position.z += 0.06


var _was_open := false


func _process(delta: float) -> void:
	if opened!=_was_open:
		_was_open = opened
		Sounds.play_at(self,&"heist_van_slide",to_global(Vector3(WIDTH*0.5,1.2,0.3)),28.0,-6.0,1.0 if opened else 0.9)
		Sounds.play_at(self,&"heist_van_rear",to_global(Vector3(0,1.2,BACK)),28.0,-8.0,1.0 if opened else 0.85)
	var target := 1.0 if opened else 0.0
	_slide = move_toward(_slide,target,delta*1.4)
	_doors = move_toward(_doors,target,delta*1.8)
	var slide := smoothstep(0.0,1.0,_slide)
	# Schiebetür: erst 6 cm nach außen, dann nach hinten an der Wand entlang.
	slider.position = Vector3(WIDTH*0.5+0.035+minf(slide*4.0,1.0)*0.06,0,slide*(SLIDE_TO-SLIDE_FROM+0.1))
	var swing := smoothstep(0.0,1.0,_doors)*1.9
	left_door.rotation.y = -swing
	right_door.rotation.y = swing
	_roll(delta)
	driver.animate(delta,Vector2.ZERO,true,0.0,_steer*-0.6,0.0,0,1.0)
	if is_instance_valid(driver._arms) and driver._arms.size()>=2:
		var hold := to_global(Vector3(-0.5,1.30,STEER_Z))
		var turn := global_basis.x*(0.12+_steer*0.05)
		driver._reach_hand(0,driver._torso.to_local(hold-turn),0.9)
		driver._reach_hand(1,driver._torso.to_local(hold+global_basis.x*0.12-global_basis.x*_steer*0.05),0.9)


## Räder drehen mit der gefahrenen Strecke, Vorderräder folgen der Kurve.
func _roll(delta: float) -> void:
	var here := global_position
	if _last_position==Vector3.INF:
		_last_position = here
		_last_yaw = global_rotation.y
		return
	var moved := here-_last_position
	var forward := -global_basis.z
	var distance := moved.dot(forward)
	var yaw_rate := angle_difference(_last_yaw,global_rotation.y)/maxf(delta,0.001)
	_last_position = here
	_last_yaw = global_rotation.y
	var speed := moved.length()/maxf(delta,0.001)
	# Gedämpft, damit Netz-Updates (Van-Position alle paar Bilder) nicht Lenkrad und Kopf zittern lassen.
	_steer = lerpf(_steer,clampf(yaw_rate*0.35,-0.5,0.5) if speed>0.5 else 0.0,minf(1.0,delta*2.0))
	for wheel in wheels:
		var spin: Node3D = wheel.get_node("Spin")
		spin.rotation.x -= distance/WHEEL_R
		if wheel.position.z<0.0:
			wheel.rotation.y = _steer


func seat(index: int) -> Vector3:
	# Rechts ist vorn die Schiebetür: die rechte Bank beginnt erst hinter der Öffnung.
	if index%2==0:
		return to_global(Vector3(-0.72,1.02,0.45+float(index/2)*0.8))
	return to_global(Vector3(0.72,1.02,1.55+float(index/2)*0.55))
