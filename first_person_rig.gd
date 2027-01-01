extends CanvasLayer

signal action_finished(action: StringName)
signal animation_cue(action: StringName)

const Props := preload("res://prop_mesh.gd")
const Debris := preload("res://weapon_debris.gd")
const Pair := preload("res://pair_motion.gd")
const Pistol := preload("res://pistol_spec.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Models := preload("res://weapon_models.gd")
const Items := preload("res://item_models.gd")
const Clothes := preload("res://wearable_models.gd")
const BLUR := preload("res://customize_blur.gdshader")
const Melee := preload("res://melee_input.gd")
const Execution := preload("res://county_execution.gd")
const Motion := preload("res://gun_motion.gd")
const SCOPE_VIEW := preload("res://scope_view.gdshader")
## Waffe nah am Körper. Lange Waffen reichen mit dem Schaft neben die Kamera; das aufgebaute MG bleibt weiter vorn.
const READY_PISTOL := Vector3(0.150, -0.172, -0.455)
const READY_LONG := Vector3(0.150, -0.168, -0.405)
const READY_MOUNTED := Vector3(0.145, -0.195, -0.60)
## Haltung an der Hüfte: Mündung leicht zur Mitte gedreht, Waffe etwas verkantet.
const TILT_PISTOL := Vector3(0.035, 0.085, -0.055)
## Lange Waffen zeigen leicht nach oben, der Schaft läuft unten rechts zur Schulter aus dem Bild.
const TILT_LONG := Vector3(0.135, 0.120, -0.060)
const INSPECT := Vector3(0.045, -0.115, -0.50)
const CENTER := Vector3(0.035, -0.105, -0.72)
## Handmitten an der Waffe: rechts am Griff, links bei Pistolen davor bzw. unter dem Handschutz.
const GRIP_AT := Vector3(0.012, -0.064, 0.030)
const CUP_AT := Vector3(-0.060, -0.074, -0.006)
const PISTOL_GRIP_AT := Vector3(0.026, -0.064, 0.026)
const SUPPORT_AT := Vector3(-0.012, -0.022, 0.0)
## Halber Durchmesser des Scharfschützenbilds, gemessen an der Bildschirmhöhe.
const SNIPER_VIEW := 0.475
const UPPER_ARM := 0.31
const EVADE := Vector3(-0.96, -0.27, 0.0)
const FOREARM := 0.30
const VIEWMODEL_FOV := 69.0

var action: StringName
var _surface: SubViewportContainer
var _blur: ColorRect
var _scope_copy: BackBufferCopy
## 0 bis 1: wie sehr das Auge am Zielfernrohr ist. Dann kippt beim Lehnen das ganze Bild mit (player.gd).
var scoped := 0.0
## Tempo beim Nachladen (Stim „Flinke Finger“)
var haste := 1.0
var _scope_view: ColorRect
var _scope_lens: ColorRect
var _scope_material: ShaderMaterial
var _lens_material: ShaderMaterial
var _rig: Node3D
var _weapon: Node3D
var _geometry: Node3D
var _carried: Node3D
var _carried_id: StringName
var _carried_twin: Node3D
var _service_prop: Node3D
var _service_id: StringName
var _sleeve: StandardMaterial3D
var _skin: Array[StandardMaterial3D] = []
var _glove: StandardMaterial3D
var _band: StandardMaterial3D
var _print: Texture2D
var _bands: Array[MeshInstance3D] = []
var _cut: StringName = &"tee"
var _gloved := false
var _upper_arms: Array[MeshInstance3D] = []
var _forearms: Array[MeshInstance3D] = []
var _cuffs: Array[MeshInstance3D] = []
var _left: Node3D
var _right: Node3D
var _parts: Dictionary
const Blast := preload("res://muzzle_blast.gd")
var _flash: MeshInstance3D
var _blast: MultiMeshInstance3D
var _letterbox: Array[ColorRect] = []
var _timeline: Tween
var _phase := 0.0
var _motion := 0.0
var _running := 0.0
var _ads_weight := 0.0
var _pistol_held := false
var _customizing := false
var _crouching := 0.0
## Lehnen (player.gd tilt): die Waffe oder die Fäuste kippen sichtbar mit.
var lean := 0.0
## Faustkampf: Hand (-1/1), die gerade mit der Maus geführt wird, und wie weit.
var hand_drag := Vector3.ZERO
var _recoil := 0.0
## 1 = linke Hand hat die Waffe losgelassen.
var _release := 0.0
var _weapon_id: StringName
var _style: StringName = &"pistol"
var _sight: StringName
var _mag_rest: Vector3
var _feed_rest: Vector3
var _magazine_part: StringName
var _slide_rest: Vector3
var _front_rest: Vector3
var _reload_time := 1.10
## Wie viele Patronen beim Nachladen hineinkommen (Kippflinte: nur die abgeschossenen).
var fresh := 2
## Laufende Bewegung aus gun_motion.gd, leer ohne Aktion.
var _plan := {}
## Flinte zum Laden gekippt: bleibt es zwischen zwei Patronen.
var _shell_ready := 0.0
var _dropped := false
var _action_duration := 1.0
## Rückstoß je Bauart: x = Hochschlag, y = Seitenruck, z = Verkippen, w = Rückweg (m).
const RECOIL := {
	&"pistol": Vector4(0.30, 0.05, 0.07, 0.050), &"revolver": Vector4(0.44, 0.06, 0.09, 0.060),
	&"smg": Vector4(0.11, 0.03, 0.03, 0.034), &"bullpup": Vector4(0.12, 0.03, 0.03, 0.045),
	&"carbine": Vector4(0.15, 0.04, 0.05, 0.058), &"rifle": Vector4(0.19, 0.05, 0.06, 0.066),
	&"pump": Vector4(0.42, 0.06, 0.10, 0.110), &"tube": Vector4(0.36, 0.06, 0.09, 0.100),
	&"break": Vector4(0.46, 0.07, 0.11, 0.120), &"lever": Vector4(0.30, 0.05, 0.06, 0.085),
	&"bolt": Vector4(0.34, 0.04, 0.05, 0.095), &"belt": Vector4(0.10, 0.05, 0.03, 0.040),
	&"mounted": Vector4(0.08, 0.04, 0.02, 0.030), &"launcher": Vector4(0.50, 0.08, 0.10, 0.140), &"flamethrower": Vector4(0.03, 0.02, 0.01, 0.012),
}
## Minigun: wie schnell sich die Läufe drehen (0 bis 1, von player_gear.gd).
var spin := 0.0
var _spun := 0.0
var _kick_side := 0.0
var _cycle := 1.0
var _geometry_scale := Vector3.ONE


var _view_light: Environment
var _view_key: DirectionalLight3D
var _view_fill: DirectionalLight3D


func _ready() -> void:
	layer = 2
	_blur = ColorRect.new()
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur_material := ShaderMaterial.new()
	blur_material.shader = BLUR
	_blur.material = blur_material
	_blur.hide()
	add_child(_blur)
	_scope_copy = BackBufferCopy.new()
	_scope_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_scope_copy.hide()
	add_child(_scope_copy)
	_scope_view = ColorRect.new()
	_scope_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope_material = ShaderMaterial.new()
	_scope_material.shader = SCOPE_VIEW
	_scope_view.material = _scope_material
	_scope_view.hide()
	add_child(_scope_view)
	_surface = SubViewportContainer.new()
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.stretch = true
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_surface)
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	_surface.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = VIEWMODEL_FOV
	camera.near = 0.035
	viewport.add_child(camera)
	camera.make_current()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#d1dce7")
	environment.environment.ambient_light_energy = 0.7
	viewport.add_child(environment)
	_view_light = environment.environment
	var key := DirectionalLight3D.new()
	_view_key = key
	key.rotation_degrees = Vector3(-35, -30, 0)
	key.light_energy = 1.1
	viewport.add_child(key)
	_view_fill = DirectionalLight3D.new()
	_view_fill.hide()
	viewport.add_child(_view_fill)
	_rig = Props.pivot(viewport, Vector3.ZERO)
	var floor := StaticBody3D.new()
	viewport.add_child(floor)
	Props.solid_box(floor, Vector3(16, 0.16, 16), Vector3(0, -1.60, 0))
	_sleeve = StandardMaterial3D.new()
	_sleeve.albedo_color = Color("#ce833c")
	_sleeve.roughness = 0.85
	_glove = _sleeve.duplicate()
	_band = _sleeve.duplicate()
	_left = _hand(-1.0)
	_right = _hand(1.0)
	_weapon = Props.pivot(_rig, READY_PISTOL)
	var orange := Props.material("#ffc552")
	orange.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash = Props.box(_weapon, Vector3(0.075, 0.065, 0.11), Vector3(0, 0.042, -0.30), orange)
	_flash.hide()
	set_weapon(&"pistol")
	_scope_lens = ColorRect.new()
	_scope_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lens_material = ShaderMaterial.new()
	_lens_material.shader = SCOPE_VIEW
	_lens_material.set_shader_parameter("lens_pass", true)
	_scope_lens.material = _lens_material
	_scope_lens.hide()
	add_child(_scope_lens)
	for bounds in [Vector2(0, 0.076), Vector2(0.924, 1)]:
		var bar := ColorRect.new()
		bar.color = Color("#070b0e")
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = bounds.x
		bar.anchor_bottom = bounds.y
		add_child(bar)
		bar.hide()
		_letterbox.append(bar)
	set_equipped(false)


func _hand(side: float) -> Node3D:
	var hand := Props.pivot(_rig, Vector3(side * 0.19, -0.30, -0.59))
	var skin := Props.material("#c98e69")
	_skin.append(skin)
	Props.box(hand, Vector3(0.087, 0.074, 0.097), Vector3.ZERO, skin)
	_upper_arms.append(Props.box(_rig, Vector3(0.088, 0.083, 1.0), Vector3.ZERO, skin))
	_forearms.append(Props.box(_rig, Vector3(0.077, 0.070, 1.0), Vector3.ZERO, skin))
	_cuffs.append(Props.box(_rig, Vector3(0.108, 0.098, 1.0), Vector3.ZERO, _sleeve))
	_bands.append(Props.box(_rig, Vector3(0.100, 0.092, 1.0), Vector3.ZERO, _band))
	hand.set_meta("palm",hand.get_child(0))
	return hand


## Schulter, Ellbogen, Handgelenk: Ober- und Unterarm behalten ihre Länge, der Ellbogen ergibt sich daraus.
func _joints(hand: Node3D, side: float, spread: float) -> PackedVector3Array:
	var shoulder := Vector3(side*0.20,-0.27,0.0)
	var wrist: Vector3 = hand.position+hand.basis.z*0.038
	var gap := wrist-shoulder
	var span := gap.length()
	var axis := gap/span
	# Sehr weite Griffe: Die Schulter geht mit nach vorn.
	var most := (UPPER_ARM+FOREARM)*0.985
	if span>most:
		shoulder = wrist-axis*most
		span = most
	var along := (span*span+UPPER_ARM*UPPER_ARM-FOREARM*FOREARM)/(2.0*span)
	var out := sqrt(maxf(0.0,UPPER_ARM*UPPER_ARM-along*along))
	var elbow := shoulder+axis*along+Vector3(side*(0.42+spread*2.0),-0.80,0.0).slide(axis).normalized()*out
	return PackedVector3Array([shoulder,elbow,wrist,hand.position-hand.basis.z*0.012])


## Hält die Arme in jeder Haltung auseinander: Kommen sie sich zu nah, weicht die linke Hand aus.
func _keep_apart(spread: float) -> void:
	var room := arm_room()
	var home := _left.position
	if _arm_gap(spread)>=room:
		return
	# Immer in dieselbe Richtung und nur so weit wie nötig, sonst zuckt die Hand.
	var short := 0.0
	var far := 0.0
	while far<0.42:
		far += 0.03
		_left.position = home+EVADE*far
		if _arm_gap(spread)>=room:
			break
		short = far
	for step in 5:
		var middle := (short+far)*0.5
		_left.position = home+EVADE*middle
		if _arm_gap(spread)>=room:
			far = middle
		else:
			short = middle
	_left.position = home+EVADE*far


func _arm_gap(spread: float) -> float:
	var a := _joints(_left,-1.0,spread)
	var b := _joints(_right,1.0,spread)
	var nearest := INF
	for i in 3:
		for k in 3:
			var pair := Geometry3D.get_closest_points_between_segments(a[i],a[i+1],b[k],b[k+1])
			nearest = minf(nearest,pair[0].distance_to(pair[1]))
	return nearest


func arm_room() -> float:
	return 0.082 if _cut==&"tee" else 0.106 if _cut==&"suit" else 0.098


## Aus dem Autofenster: nur die rechte Hand, die linke bleibt drinnen.
var one_handed := false
var armless := false


func _connect_arms(spread: float) -> void:
	if one_handed and (armless or action==&""):
		_left.position = Vector3(-0.34,-1.5,-0.1)
	# Beide Hände an einem Griff liegen absichtlich dicht beieinander.
	if _both_hands:
		_both_hands = false
	else:
		_keep_apart(spread)
	var hands := [_left, _right]
	for index in hands.size():
		var joints := _joints(hands[index],-1.0 if index==0 else 1.0,spread)
		var shoulder := joints[0]
		var elbow := joints[1]
		var wrist := joints[2]
		if index==0:
			_place_watch(elbow,wrist)
			if _carried_id==&"spy_watch" and is_instance_valid(_carried):
				var along := (elbow-wrist).normalized()
				var up := (Vector3.UP*0.8+Vector3.BACK*0.6).slide(along).normalized()
				_carried.transform = Transform3D(Basis(up.cross(along),up,along),wrist+along*0.050)
		if _cut==&"tee":
			_segment(_upper_arms[index], shoulder, elbow)
			_segment(_forearms[index], elbow, wrist)
			_segment(_cuffs[index], shoulder, shoulder.lerp(elbow, 0.62))
			if _gloved:
				_segment(_bands[index], elbow.lerp(wrist,0.80), wrist, 0.92)
		else:
			# Langer Ärmel bis zum Handgelenk, am Ende die Manschette (beim Anzug schaut das Hemd heraus).
			var suit := _cut==&"suit"
			_segment(_cuffs[index], shoulder, elbow)
			_segment(_forearms[index], elbow, elbow.lerp(wrist,0.93 if suit else 0.98), 1.34 if suit else 1.22)
			_segment(_bands[index], elbow.lerp(wrist,0.90 if suit else 0.82), wrist, 0.93 if suit else 1.0)


## Uhr am linken Handgelenk, Zifferblatt zum Auge.
func _place_watch(elbow: Vector3, wrist: Vector3) -> void:
	if not is_instance_valid(_wrist_watch):
		return
	var along := (elbow-wrist).normalized()
	var up := (Vector3.UP*0.8+Vector3.BACK*0.6).slide(along).normalized()
	_wrist_watch.transform = Transform3D(Basis(up.cross(along),up,along),wrist+along*0.055)


## Laseraustritt der Uhr, umgerechnet wie barrel_in_world().
func watch_in_world(view: Camera3D) -> Vector3:
	if _carried_id!=&"spy_watch" or not is_instance_valid(_carried) or not _surface.visible:
		return Vector3.INF
	var at: Vector3 = _carried.global_transform*Vector3(0,0.062,-0.050)
	var widen := tan(deg_to_rad(view.fov*0.5))/tan(deg_to_rad(VIEWMODEL_FOV*0.5))
	return view.global_transform*Vector3(at.x*widen,at.y*widen,at.z)


func _segment(segment: MeshInstance3D, start: Vector3, end: Vector3, thickness := 1.0) -> void:
	var axis := end - start
	var up := Vector3.RIGHT if absf(axis.normalized().y) > 0.97 else Vector3.UP
	segment.position = (start + end) * 0.5
	segment.basis = Basis.looking_at(axis, up) * Basis.from_scale(Vector3(thickness, thickness, axis.length() + 0.024))


## Hände und Waffe haben ihre eigene kleine Bühne und bekämen sonst nichts vom Licht der Welt mit.
## county_lighting.gd reicht darum Sonne/Mond (0, wenn der Spieler im Schatten steht), Umgebungslicht und
## die Summe der Lampen in der Nähe weiter. sun und lamp: Richtung zum Licht aus Sicht der Kamera.
func set_light(ambient: Color, ambient_energy: float, sun: Vector3, sun_color: Color, sun_energy: float,
		lamp: Vector3, lamp_color: Color, lamp_energy: float) -> void:
	if _customizing:
		# An der Werkbank muss man etwas sehen.
		ambient_energy = maxf(ambient_energy,0.7)
		ambient = ambient.lerp(Color.WHITE,0.5)
	if _recoil > 0.79 and _weapon.visible:
		ambient_energy += 0.55
		ambient = ambient.lerp(Color("#ffc983"),0.6)
	_view_light.ambient_light_color = ambient
	_view_light.ambient_light_energy = ambient_energy
	_shine(_view_key,sun,sun_color,sun_energy)
	_shine(_view_fill,lamp,lamp_color,lamp_energy)


static func _shine(light: DirectionalLight3D, toward: Vector3, color: Color, energy: float) -> void:
	light.visible = energy>0.004
	if light.visible:
		light.light_color = color
		light.light_energy = energy
		light.basis = Basis.looking_at(-toward,Vector3.RIGHT if absf(toward.y)>0.98 else Vector3.UP)


func set_equipped(equipped: bool) -> void:
	_pistol_held = equipped
	_weapon.visible = equipped
	if is_instance_valid(_twin):
		_twin.visible = equipped


var _red := 0.0
var _guard_lift := 0.0


## Blut an den eigenen Knöcheln nach einer Schlägerei.
func redden(amount: float) -> void:
	if absf(amount-_red)<0.02 and (amount>0.0)==(_red>0.0):
		return
	_red = amount
	for hand: Node3D in [_left,_right]:
		preload("res://fight_marks.gd").knuckles(hand,amount,Vector3(0,0.012,-0.036),Vector3(0.090,0.054,0.030),5 if hand==_left else 9,(hand.get_meta("palm") as MeshInstance3D).layers)


## So blutig wie der Körper (crew_model.stain) sind auch die eigenen Hände und Ärmel.
var _soak: ShaderMaterial
var _soaked := 0.0


func soak(amount: float) -> void:
	if is_equal_approx(amount,_soaked):
		return
	_soaked = amount
	if not _soak:
		_soak = ShaderMaterial.new()
		_soak.shader = preload("res://arm_blood.gdshader")
	_soak.set_shader_parameter("blood",amount)
	for paint: StandardMaterial3D in _skin+[_sleeve,_glove,_band]:
		paint.next_pass = _soak if amount>0.0 else null


func set_skin(tint: Color) -> void:
	for material in _skin:
		material.albedo_color = tint


## Kleidung in der Ich-Ansicht: Ärmellänge, Manschetten, Muster und Handschuhe.
var _wrist_watch: Node3D
var _watch_shown := ""


func set_shirt(outfit: Dictionary, plain_color: Color, style := 0, dyes := {}, model: Node3D = null) -> void:
	const Coat := preload("res://crew_coat.gd")
	const Kit := preload("res://paint_kit.gd")
	const Outfits := preload("res://outfit_catalog.gd")
	var hawaiian: bool = outfit.get(&"shirt")==&"hawaiian_shirt"
	var tint := Color(Clothes.HAWAII) if hawaiian else Outfits.color(outfit.get(&"shirt",&""),dyes,plain_color)
	var clock: StringName = outfit.get(&"watch",&"")
	if _watch_shown!=str([clock,dyes.get(clock)]):
		_watch_shown = str([clock,dyes.get(clock)])
		if is_instance_valid(_wrist_watch):
			_wrist_watch.queue_free()
			_wrist_watch = null
		if clock!=&"":
			_wrist_watch = Props.pivot(_rig,Vector3.ZERO)
			Clothes.watch(_wrist_watch,clock,dyes,Vector2(0.108,0.098))
	_sleeve.albedo_color = Color.WHITE if hawaiian else tint
	_sleeve.albedo_texture = _floral() if hawaiian else null
	_sleeve.uv1_triplanar = hawaiian
	_sleeve.uv1_scale = Vector3(8.0,8.0,1.6)
	_cut = Outfits.cut(outfit,style)
	var gloves := Outfits.item(outfit.get(&"gloves",&""))
	_gloved = not gloves.is_empty()
	if _gloved:
		_glove.albedo_color = Outfits.color(outfit[&"gloves"],dyes)
		_glove.roughness = 0.5 if outfit[&"gloves"]==&"leather_gloves" else 0.9
	var long := _cut!=&"tee"
	_band.albedo_color = Color("#efe9de") if _cut==&"suit" else tint.darkened(0.16) if long else _glove.albedo_color.darkened(0.15)
	for i in 2:
		_forearms[i].material_override = _sleeve if long else _skin[i]
		_upper_arms[i].visible = not long
		_bands[i].visible = long or _gloved
		var palm := [_left,_right][i].get_meta("palm") as MeshInstance3D
		palm.material_override = _glove if _gloved else _skin[i]
		if model:
			Coat.sleeve(_forearms[i],Coat.design(dyes,outfit.get(&"shirt",&"")) if long else {},1+i,i,model)
			Coat.palm(palm,Coat.design(dyes,outfit.get(&"gloves",&"")) if _gloved else {},i,model)
	var trousers: StringName = outfit.get(&"pants",&"")
	var shoes: StringName = outfit.get(&"shoes",&"")
	_leg_cloth.albedo_color = Coat.design(dyes,trousers).get(1,Outfits.color(trousers,dyes)) if trousers!=&"" else _skin[0].albedo_color
	_leg_shoe.albedo_color = Coat.design(dyes,shoes).get(0,Outfits.color(shoes,dyes)) if shoes!=&"" else _skin[0].albedo_color
	if is_instance_valid(_wrist_watch):
		Kit.dress(_wrist_watch,Coat.design(dyes,clock),true)


## Blüten auf Grün als kleine Textur: kein einziger Draw Call mehr.
func _floral() -> Texture2D:
	if not _print:
		var image := Image.create(64,64,false,Image.FORMAT_RGB8)
		image.fill(Color(Clothes.HAWAII))
		for flower in [Vector2(15,17),Vector2(47,44),Vector2(46,11),Vector2(14,50)]:
			for y in 64:
				for x in 64:
					var off: Vector2 = Vector2(x,y)-flower
					var petal := 5.5+2.6*cos(off.angle()*5.0)
					if off.length()<2.2:
						image.set_pixel(x,y,Color("#f7d593"))
					elif off.length()<petal:
						image.set_pixel(x,y,Color("#e98051"))
					elif (off-Vector2(9,6)).length()<3.0:
						image.set_pixel(x,y,Color("#94b586"))
		image.generate_mipmaps()
		_print = ImageTexture.create_from_image(image)
	return _print


func set_carried_item(item: StringName) -> void:
	if item == _carried_id:
		return
	if is_instance_valid(_carried):
		_rig.remove_child(_carried)
		_carried.queue_free()
		_carried = null
	if is_instance_valid(_carried_twin):
		_carried_twin.queue_free()
		_carried_twin = null
	_carried_id = item
	if item != &"":
		_carried = Props.pivot(_rig, Vector3(0.11, -0.23, -0.69))
		_carried.rotation_degrees = Vector3(8, -15, 2)
		if item==&"spy_watch":
			preload("res://melee_arms.gd").watch(_carried,Vector2(0.108,0.098))
		else:
			Items.build(_carried, item, true)
		if item in [&"brass_knuckles",&"katanas"]:
			_carried_twin = Props.pivot(_rig, Vector3.ZERO)
			Items.build(_carried_twin, item, true)


var _finish := {}
## Zweite Waffe eines Paars in der linken Hand.
var _twin: Node3D
var _twin_geometry: Node3D
var _twin_parts := {}
var _shot_side := 1
var _loaders: Array[Node3D] = []
var _pair_dumped := false


func set_weapon(id: StringName, paint := {}) -> void:
	if id == _weapon_id and paint == _finish:
		return
	_finish = paint.duplicate()
	_weapon_id = id
	var spec := Catalog.weapon(id)
	_style = spec.style
	_reload_time = spec.reload
	if is_instance_valid(_geometry):
		_weapon.remove_child(_geometry)
		_geometry.queue_free()
	_geometry = Props.pivot(_weapon, Vector3.ZERO)
	_parts = Models.build(_geometry, id, paint)
	_geometry_scale = _geometry.scale
	_low_known = false
	if is_instance_valid(_twin):
		_rig.remove_child(_twin)
		_twin.queue_free()
		_twin = null
	if id in Catalog.PAIRS:
		_twin = Props.pivot(_rig, Vector3.ZERO)
		_twin_geometry = Props.pivot(_twin, Vector3.ZERO)
		_twin_parts = Models.build(_twin_geometry, id, paint)
		_shot_side = 1
	_flash.transform = Transform3D.IDENTITY
	_cycle = 1.0
	_sight = Catalog.factory_parts(id).sight
	_flash.position = _parts.muzzle
	_mag_rest = _parts.magazine.position
	_feed_rest = _parts.feed_mount.position
	_magazine_part = &""
	_slide_rest = _parts.slide.position
	if _parts.has("front"):
		_front_rest = _parts.front.position
	_reset_weapon_pose()


func set_parts(parts: Dictionary) -> void:
	Models.show_parts(_parts, parts)
	if is_instance_valid(_twin):
		Models.show_parts(_twin_parts, parts)
	_low_known = false
	_sight = parts.get(&"sight", &"")
	_magazine_part = parts.get(&"magazine", &"")
	_reload_time = Catalog.reload_duration(_weapon_id, _magazine_part)
	_flash.position = _geometry.transform * Models.muzzle_offset(_parts, parts.get(&"barrel") == &"suppressor")


func set_customizing(active: bool) -> void:
	_customizing = active
	_blur.visible = active
	_release = float(active)
	if active:
		_weapon.position = CENTER + Vector3(0.20, 0.02, 0)
		_weapon.rotation_degrees = Vector3(7, -45, 13)
	else:
		_reset_weapon_pose()


var _holdout: Array[MeshInstance3D] = []
var _held_body: Node3D
var _neck := Transform3D.IDENTITY
var _neck_known := false


## Hände und Waffe liegen in einer eigenen Bühne über dem Bild. Damit ein Arm bei einer Hinrichtung hinter
## Kopf oder Schultern des Opfers verschwindet, stehen dort unsichtbare Klötze, die ihn ausradieren.
func hold_out(body: Node3D, view: Camera3D) -> void:
	_neck_known = is_instance_valid(body) and body.is_visible_in_tree() and view!=null
	if not _neck_known:
		_held_body = null
		for block in _holdout:
			block.hide()
		return
	if _holdout.is_empty():
		var eraser := ShaderMaterial.new()
		eraser.shader = preload("res://view_holdout.gdshader")
		for i in 2:
			var block := MeshInstance3D.new()
			block.mesh = BoxMesh.new()
			block.material_override = eraser
			block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_rig.get_parent().add_child(block)
			_holdout.append(block)
	if body!=_held_body:
		_held_body = body
		for i in 2:
			var bounds := _bounds(body._head if i==0 else body._torso,[body._head,body._arms[0],body._arms[1]] if i==1 else [])
			(_holdout[i].mesh as BoxMesh).size = bounds.size*Vector3(0.93,0.97,0.93)
			_holdout[i].set_meta("at",bounds.get_center())
	var widen := tan(deg_to_rad(view.fov*0.5))/tan(deg_to_rad(VIEWMODEL_FOV*0.5))
	var stage := Transform3D(Basis.from_scale(Vector3(1.0/widen,1.0/widen,1.0)),Vector3.ZERO)*view.global_transform.affine_inverse()
	_neck = stage*body._head.global_transform
	for i in 2:
		var pose: Transform3D = _neck if i==0 else stage*body._torso.global_transform
		_holdout[i].transform = pose.translated_local(_holdout[i].get_meta("at"))
		_holdout[i].show()


static func _bounds(root: Node3D, skip: Array) -> AABB:
	var result := AABB()
	var first := true
	var pending: Array = [[root,Transform3D.IDENTITY]]
	while not pending.is_empty():
		var entry: Array = pending.pop_back()
		for child in entry[0].get_children():
			if not child is Node3D or child in skip or not child.visible:
				continue
			var pose: Transform3D = entry[1]*child.transform
			if child is MeshInstance3D or child is MultiMeshInstance3D:
				var box: AABB = pose*child.get_aabb()
				result = box if first else result.merge(box)
				first = false
			pending.append([child,pose])
	return result if not first else AABB(Vector3(-0.12,0,-0.12),Vector3(0.24,0.27,0.24))


## Vom Spieler gesetzt: wo im Doppelschritt die Füße gerade sind (0 bis TAU, -1 = steht) und Umläufe je Meter.
var step_phase := -1.0
var step_rate := 1.67


## Wie weit diese Hand gerade vorn ist, 0 bis 1. Die Arme schwingen gegengleich, weich an den Umkehrpunkten.
func _swing_of(side: float) -> float:
	return 0.5 + 0.5 * sin(_phase + (PI if side > 0.0 else 0.0))


## Freie Hände: im Stand locker im Bild, beim Gehen hängen sie tiefer und pendeln, beim Rennen pumpen sie angewinkelt:
## vorn bis vor die Brust, hinten aus dem Bild.
func _free_hand(side: float, low: float) -> Vector3:
	var ahead := _swing_of(side)
	var idle := Vector3(side * 0.21, -0.325 + low * 0.047, -0.57)
	var walk := Vector3(side * lerpf(0.25, 0.20, ahead), lerpf(-0.425, -0.350, ahead * ahead) + low * 0.04, lerpf(-0.42, -0.60, ahead))
	var run := Vector3(side * lerpf(0.30, 0.150, ahead), lerpf(-0.46, -0.215, smoothstep(0.0, 1.0, ahead)), lerpf(-0.33, -0.55, ahead))
	return idle.lerp(walk, minf(_motion * 1.15, 1.0)).lerp(run, smoothstep(0.0, 1.0, _running))


func _free_turn(side: float) -> Vector3:
	var ahead := _swing_of(side)
	var walk := Vector3(lerpf(-0.16, 0.10, ahead), side * 0.10, side * 0.06) * _motion
	var run := Vector3(lerpf(-0.30, 0.52, ahead), side * lerpf(0.10, 0.34, ahead), side * lerpf(0.10, 0.26, ahead))
	return (Vector3(0, side * 0.07, 0) * (1.0 - _motion) + walk).lerp(run, smoothstep(0.0, 1.0, _running))


func update_view(delta: float, visible_view: bool, planar_speed: float, grounded: bool, sprinting := false, aiming := false, throw_charge := -1.0, magnification := 1, fists := Vector3.ZERO, service := Vector2(-1, 0), service_item: StringName = &"", posture := Vector2.ZERO, deployment := 0.0) -> void:
	_surface.visible = visible_view
	_guard_lift = 0.0
	var duel := Vector3.ZERO
	if Fight.active(fists):
		duel = fists
		fists = Vector3(0,0,0.6)
	if fists.z>1.5:
		_guard_lift = fists.z-3.0
		fists.z = 1.0
	var kick := fists.y if absf(fists.x)>0.1 and absf(fists.x)<0.3 else 0.0
	if kick>0.0:
		fists = Vector3(0,0,0.75)
	_show_kick(kick)
	var executing := service.x >= 0.0 and service.y <= -20.0
	var servicing := service.x >= 0.0 and not executing
	var style := int(-service.y)-20 if executing else -1
	if (servicing or executing) and _duel_weight>0.0:
		_pose_duel(1.0,Vector3.ZERO,0.0)
	if executing:
		fists = Execution.swing(style, Execution.seconds(style, service.x)) if Execution.SWINGS.has(style) else Vector3.ZERO
	var stowing := executing and service.y==-30.0
	var stomping := executing and service.y==-33.0
	var sneaking := executing and style!=Execution.CHOKE and style in Execution.SILENT
	var choking := style in [Execution.CHOKE,Execution.CARRY]
	_weapon.visible = _pistol_held and not servicing and not choking and not stowing and not stomping
	# Die zweite Waffe verschwindet immer zusammen mit der ersten.
	if is_instance_valid(_twin):
		_twin.visible = _weapon.visible and not executing and not _customizing and not one_handed
	for loader in _loaders:
		loader.hide()
	if is_instance_valid(_carried):
		_carried.visible = not servicing and not choking and not stowing
	if is_instance_valid(_carried_twin):
		_carried_twin.visible = _carried.visible
	if is_instance_valid(_wrist_watch):
		_wrist_watch.visible = _carried_id!=&"spy_watch"
	_update_service_prop(service_item if servicing and (service.x>=0.30 or service.y<0.0) else &"")
	_crouching = posture.x
	var can_aim := visible_view and _pistol_held and action == &"" and not _customizing
	_ads_weight = move_toward(_ads_weight, float(aiming and can_aim), delta * 8.5)
	var unsteady := 1.0 - _ads_weight
	var target := clampf(planar_speed / 6.0, 0.0, 1.0) * (1.0 - posture.y * 0.85) if grounded and not _customizing else 0.0
	_motion = lerpf(_motion, target, 1.0 - exp(-10.0 * delta))
	_running = move_toward(_running, 1.0 if sprinting and target > 0.0 else 0.0, delta * 6.5)
	# Ein Umlauf sind zwei Schritte. Beim Gehen führt der hörbare Schritt (player.gd), sonst schwingt es langsam aus.
	if step_phase >= 0.0 and target > 0.0:
		_phase = fposmod(_phase + delta * planar_speed * step_rate, TAU)
		_phase = fposmod(_phase + angle_difference(_phase, step_phase) * minf(1.0, delta * 7.0), TAU)
	else:
		_phase = fposmod(_phase + delta * (1.6 + planar_speed * 1.1), TAU)
	# Tiefster Punkt, wenn der Fuß aufsetzt. Quer eine liegende Acht statt nur auf und ab.
	_rig.position.y = -cos(_phase * 2.0) * _motion * lerpf(0.007, 0.015, _running) * unsteady
	_rig.rotation.z = sin(_phase) * _motion * lerpf(0.007, 0.017, _running) * unsteady
	_rig.position.x = sin(_phase) * _motion * lerpf(0.005, 0.011, _running) * unsteady
	if lean != 0.0:
		# Um die Blickachse gedreht bleibt das Visier in der Mitte; aus der Hüfte bleibt die Waffe an ihrem Platz.
		var cant := -clampf(lean, -1.0, 1.0) * 0.36 - (lean - clampf(lean, -1.0, 1.0)) * 0.14
		var rest := Vector2(0.10, -0.20) * unsteady
		var moved := rest - rest.rotated(cant)
		_rig.rotation.z += cant
		_rig.position.x += moved.x
		_rig.position.y += moved.y
	if _timeline and _timeline.is_valid():
		_timeline.set_speed_scale(haste if action in [&"reload",&"reload_shell"] else 1.0)
	scoped = 0.0
	var optical := can_aim and not is_instance_valid(_twin) and _ads_weight > 0.66 and Catalog.OPTICAL_ZOOM.has(_sight)
	var sniper := _sight in Catalog.SNIPER_OPTICS
	_scope_view.visible = optical and sniper
	_scope_lens.visible = optical
	_scope_copy.visible = optical
	if optical:
		var radius: float = _parts.optics.radii[_sight] * _geometry.scale.y
		var lens_distance := _aim_distance() - _recoil * 0.012
		var aperture := radius / (2.0 * lens_distance * tan(deg_to_rad(VIEWMODEL_FOV * 0.5)))
		var fade := smoothstep(0.66, 0.96, _ads_weight)
		if sniper:
			# Auge am Okular: Das Bild füllt fast die ganze Höhe, außen herum bleibt es schwarz.
			aperture = lerpf(aperture, SNIPER_VIEW, fade)
		_scope_material.set_shader_parameter("aperture", aperture)
		_scope_material.set_shader_parameter("opacity", fade)
		_lens_material.set_shader_parameter("aperture", aperture)
		_lens_material.set_shader_parameter("opacity", fade)
		_lens_material.set_shader_parameter("sniper", sniper)
		_lens_material.set_shader_parameter("cant", _rig.rotation.z)
		scoped = fade
		_lens_material.set_shader_parameter("lens_zoom", 1.0 if sniper else float(magnification))
	if servicing and service.y==-19.0 and is_instance_valid(_service_prop) and _service_prop.has_meta("drink"):
		const Drinks := preload("res://casino_drinks.gd")
		var index: int = _service_prop.get_meta("drink")
		var motion := Drinks.sip(index,service.x)
		var height: float = Drinks.MENU[index].height
		var tilt := Basis(Vector3.RIGHT,motion.y)
		var rim := Vector3(0.155,-0.175+height*0.65,-0.54).lerp(Vector3(0.015,-0.048,-0.165),motion.x)
		rim.x += 0.035*motion.z
		var bottom := rim-tilt.y*height
		if _service_prop.has_meta("straw_tip"):
			var rest := Vector3(0.155,-0.175-height*0.35,-0.54)
			var pose := Drinks.straw_pose(_service_prop,motion,rest,Vector3(0,-0.058,-0.135))
			tilt = pose.basis
			bottom = pose.origin
		_right.position = bottom+tilt.y*height*0.40+Vector3(0.064,0,0)
		_right.rotation = Vector3(tilt.get_euler().x,-0.31,0.12+motion.z*0.13)
		_service_prop.transform = Transform3D(_right.basis.inverse()*tilt,_right.basis.inverse()*(bottom-_right.position))
		_left.position = Vector3(-0.25,-0.40,-0.46)
		_left.rotation = Vector3.ZERO
		_connect_arms(0.26)
		return
	if stowing:
		# Hochheben, über den Rand schieben, loslassen.
		var lift := smoothstep(0.10,0.36,service.x)
		var push := smoothstep(0.36,0.53,service.x)
		var drop := smoothstep(0.55,0.72,service.x)
		var strain := sin(service.x*70.0)*0.004*lift*(1.0-push)
		var at := Vector3(0.225,-0.335,-0.42).lerp(Vector3(0.21,-0.215+strain,-0.47),lift).lerp(Vector3(0.17,-0.145,-0.70),push).lerp(Vector3(0.27,-0.42,-0.42),drop)
		_right.position = at
		_left.position = Vector3(-at.x,at.y-strain*2.0,at.z)
		_right.rotation = Vector3(0.55-push*0.75,0.35-push*0.25,-0.25)
		_left.rotation = Vector3(_right.rotation.x,-_right.rotation.y,0.25)
		_connect_arms(0.24)
		return
	if is_instance_valid(_boot):
		_boot.visible = stomping and visible_view
	if stomping:
		_pose_stomp(Execution.stomp(Execution.seconds(Execution.STOMP, service.x)))
		return
	if style==Execution.BURN:
		# Kragen in der rechten Hand, das linke Handgelenk vor dem Gesicht.
		var time := Execution.seconds(style, service.x)
		var near := smoothstep(0.10,0.55,time)*(1.0-smoothstep(2.25,2.70,time))
		var shake := Vector3(sin(time*43.0),cos(time*37.0),0)*0.002*near
		_left.position = Vector3(-0.26,-0.36,-0.44).lerp(Vector3(-0.075,-0.155,-0.44),near)+shake
		_left.rotation = Vector3(0.12,0.10,0)*near
		_right.position = Vector3(0.27,-0.36,-0.44).lerp(Vector3(0.12,-0.27,-0.66),near)
		_right.rotation = Vector3(0.35,-0.25,0.35)*near
		_connect_arms(0.16)
		return
	if sneaking:
		_pose_sneak(int(-service.y)-20, Execution.seconds(int(-service.y)-20, service.x))
		return
	if choking:
		if service.y==-26.0:
			# Leiche unter den Achseln gefasst.
			var bob := sin(_phase)*_motion*0.012
			_right.position = Vector3(0.225,-0.335+bob,-0.42)
			_left.position = Vector3(-0.225,-0.335-bob,-0.42)
			_right.rotation = Vector3(0.55,0.35,-0.25)
			_left.rotation = Vector3(0.55,-0.35,0.25)
			_connect_arms(0.24)
			return
		# Von hinten: rechter Unterarm um den Hals, die linke Hand zieht am Handgelenk.
		var time := Execution.seconds(Execution.CHOKE, service.x)
		var hold := smoothstep(0.0, 0.28, time)*(1.0-smoothstep(2.62, 2.95, time))
		var tug := sin(time*17.0)*0.006*hold
		var grasp := _neck*Vector3(-0.03, -0.035+tug, -0.125) if _neck_known else Vector3(-0.055, -0.150+tug, -0.50)
		var press := _neck*Vector3(0.0, 0.15+tug, 0.17) if _neck_known else Vector3(-0.135, -0.135+tug, -0.46)
		_right.position = Vector3(0.27, -0.36, -0.42).lerp(grasp, hold)
		_right.rotation = Vector3(0.10, 1.05, -0.20)*hold
		_left.position = Vector3(-0.27, -0.36, -0.42).lerp(press, hold)
		_left.rotation = Vector3(0.05, -0.30, 0.35)*hold
		_connect_arms(0.20)
		return
	if servicing and service.y==-17.0:
		_pose_blunt(service.x)
		return
	if servicing and service.y==-11.0:
		_right.position = Vector3(0.085,-0.15,-0.57)
		_left.position = Vector3(-0.085,-0.16,-0.59)
		_right.rotation = Vector3(-0.2,-0.56,0.26)
		_left.rotation = Vector3(-0.12,0.42,-0.12)
		if is_instance_valid(_service_prop):
			_service_prop.position = _right.basis.inverse()*Vector3(-0.09,0.126,0.005)
			_service_prop.basis = _right.basis.inverse()*Basis(Vector3.RIGHT,0.05)
		_connect_arms(0.23)
		return
	if servicing and service.y in [-1.0,-2.0]:
		var phase := service.x if service.y == -1.0 else 1.0 - service.x
		var raise := smoothstep(0.04, 0.43, phase)
		var lower := smoothstep(0.46, 0.76, phase)
		var release := smoothstep(0.77, 0.99, phase)
		var grip := Vector3(0.17 + raise * 0.10 - lower * 0.05, -0.29 + raise * 0.52 - lower * 0.25, -0.55 + raise * 0.26 + lower * 0.12)
		_right.position = grip.lerp(Vector3(0.27,-0.36,-0.40),release)
		_left.position = Vector3(-_right.position.x,_right.position.y,_right.position.z)
		_right.rotation = Vector3(-0.16 - raise * 0.75 + lower * 0.56,-0.36,0.31)
		_left.rotation = Vector3(_right.rotation.x,0.36,-0.31)
		if is_instance_valid(_service_prop):
			_service_prop.visible = phase < 0.77
			_service_prop.position = _right.basis.inverse() * Vector3(-grip.x, 0.025, -0.015)
			_service_prop.basis = _right.basis.inverse() * Basis(Vector3.RIGHT, lerpf(-0.75, 0.0, lower)) * 0.65
		_connect_arms(0.15)
		return
	if servicing and service.y in [-9.0,-10.0]:
		var phase := service.x
		var reach := sin(PI*clampf(phase*1.25,0.0,1.0))
		var pocket := smoothstep(0.68,1.0,phase)
		_right.position = Vector3(lerpf(0.27,-0.05,phase)+pocket*0.27,-0.26-reach*(0.30 if service.y==-10.0 else 0.13)-pocket*0.24,-0.51-reach*0.29)
		_left.position = Vector3(-0.19,-0.40,-0.52)
		_right.rotation = Vector3(-0.24-reach*0.52,-0.28,sin(phase*PI)*0.4)
		_left.rotation = Vector3.ZERO
		_connect_arms(0.16)
		return
	if servicing and service.y==-3.0:
		var insert := smoothstep(0.05,0.42,service.x)
		var twist := sin(service.x*TAU*4.0)
		_right.position = Vector3(0.105,-0.23,-0.53-insert*0.17)
		_left.position = Vector3(-0.15,-0.24,-0.68)
		_right.rotation = Vector3(0.38,0.1+twist*0.16,twist*0.31)
		_left.rotation = Vector3(0.41,0.12,-0.09)
		_connect_arms(0.15)
		return
	if servicing and service.y==-4.0:
		var grip := smoothstep(0.0,0.43,service.x)
		var pull := smoothstep(0.51,0.96,service.x)
		_right.position = Vector3(0.26+pull*0.11,-0.31+grip*0.11,-0.53-grip*0.21+pull*0.19)
		_left.position = Vector3(-0.20,-0.33,-0.57)
		_right.rotation = Vector3(0.32,-0.21-pull*0.42,0.15)
		_left.rotation = Vector3(0.21,0.15,-0.15)
		_connect_arms(0.15)
		return
	if servicing:
		var phase := service.x * TAU * (3.0 + service.y * 0.18)
		var motion := sin(phase)
		var lower := -0.085 if service.y >= 5.5 else 0.0
		var set_in := lerpf(0.0, -0.09, smoothstep(0.33, 0.78, service.x))
		_right.position = Vector3(0.13 - motion * 0.035, -0.23 + motion * 0.055 + lower, -0.61 + set_in)
		_left.position = Vector3(-0.15, -0.24 - motion * 0.04 + lower, -0.63 + set_in)
		var tilt := 0.85 if is_equal_approx(service.y, 5.0) else 0.64
		_right.rotation = Vector3(0.31, -0.22, motion * tilt)
		_left.rotation = Vector3(0.33, 0.20, -motion * 0.26)
		_connect_arms(0.14)
		return
	if not _pistol_held:
		if _carried_id != &"":
			_carried.position = Vector3(0.105 + sin(_phase) * _motion * 0.008, -0.23 - absf(sin(_phase)) * _motion * 0.010, -0.69 + sin(_phase) * _motion * 0.014)
			_right.position = _carried.position + Vector3(0.083, -0.059, 0.042)
			_left.position = _carried.position + Vector3(-0.13, -0.065, 0.055)
			_right.rotation = Vector3(0.12, -0.18, 0.17)
			_left.rotation = Vector3(0.12, 0.20, -0.18)
			if Catalog.Valuables.bulky(_carried_id):
				_carried.position = Vector3(0,-0.27,-0.73) + Vector3(0,0.12,0.20)*maxf(0.0,throw_charge)
				_carried.rotation = Vector3.ZERO
				var grip := 0.39 if _carried_id == &"painting" else 0.25
				if Catalog.Valuables.DRINK_CASES.has(_carried_id):
					grip = 0.35
					_carried.position.y -= 0.13
				_right.position = _carried.position + Vector3(grip,-0.08,0.05)
				_left.position = _carried.position + Vector3(-grip,-0.08,0.05)
			elif _carried_id in Catalog.Valuables.MELEE and action in [&"pickup",&"inspect"]:
				_pose_show(action_progress())
			elif _carried_id in Catalog.Valuables.MELEE:
				_pose_melee(fists,executing)
				_pose_duel(delta,duel if not executing else Vector3.ZERO,kick)
			elif throw_charge >= 0.0:
				var draw_back := lerpf(0.16, 1.0, throw_charge)
				var pull := Vector3(0.21, 0.20, 0.22) * draw_back
				_carried.position += pull
				_carried.rotation_degrees = Vector3(-16.0, -26.0, 25.0) * draw_back
				_right.position += pull
				_right.rotation = _carried.rotation
				_left.position = _left.position.lerp(Vector3(-0.25, -0.34, -0.60), draw_back)
			else:
				_carried.rotation_degrees = Vector3(8, -15, 2)
			_connect_arms(0.119)
			return
		_left.position = _free_hand(-1.0, posture.y)
		_right.position = _free_hand(1.0, posture.y)
		_left.rotation = _free_turn(-1.0)
		_right.rotation = _free_turn(1.0)
		if absf(fists.y) > 0.003 or fists.z > 0.003:
			_pose_fists(fists)
		_pose_duel(delta,duel,kick)
		_connect_arms(lerpf(0.10, 0.20, _running))
		return
	_recoil = move_toward(_recoil, 0.0, delta * 7.5)
	# Der alte Blitzklotz bleibt nur noch als Ort der Mündung, das Feuer malt muzzle_blast.gd.
	_flash.hide()
	if _shot_due:
		_shot_due = false
		if _surface.visible and _weapon_id not in Catalog.HUSHED:
			if not is_instance_valid(_blast):
				_blast = Blast.new()
				_blast.staged()
				_rig.get_parent().add_child(_blast)
			_blast.burst(_flash.global_position, -_flash.global_basis.z, _weapon_id, _parts.suppressor.visible, true, false)
	# Rückstoß: schneller Hochschlag mit weichem Auslaufen, je Bauart verschieden stark.
	var snap := _recoil * _recoil * (3.0 - 2.0 * _recoil)
	var profile: Vector4 = Vector4(0.62, 0.09, 0.12, 0.085) if _weapon_id == &"deagle" else Vector4(0.13, 0.06, 0.04, 0.030) if _weapon_id == &"glock_auto" else Vector4(0.80, 0.10, 0.12, 0.130) if _weapon_id == &"anti_rifle" else Vector4(0.10, 0.02, 0.02, 0.030) if _weapon_id == &"crossbow" else Vector4(0.05, 0.05, 0.03, 0.018) if _weapon_id == &"minigun" else RECOIL.get(_style, Vector4(0.21, 0.03, 0.04, 0.065))
	var since := 1.0 - _recoil
	var blow := smoothstep(0.0, 0.18, since) * (1.0 - smoothstep(0.30, 1.0, since)) if _recoil > 0.0 else 0.0
	if _style == &"revolver":
		_parts.magazine.rotation.z += _recoil * delta * 6.0
	elif _style not in [&"bolt", &"lever", &"break", &"pump"]:
		_parts.slide.position.z = _slide_rest.z + blow * (0.043 if _style == &"pistol" else 0.06)
	if spin > 0.0 and _parts.has("front"):
		_spun = fposmod(_spun + delta * spin * 26.0, TAU)
		_parts.front.rotation.z = _spun
	if _style == &"pump":
		_parts.front.position.z = _front_rest.z + sin((1.0 - _recoil) * PI) * 0.085
	# Repetieren nach dem Schuss: Kammerstängel hoch, zurück, vor, runter bzw. Unterhebel auf und zu.
	var cycling := 0.0
	if _cycle < 1.0:
		_cycle = minf(1.0, _cycle + delta / 0.78)
		cycling = sin(_cycle * PI)
		if _style == &"bolt":
			var lift := smoothstep(0.05, 0.22, _cycle) * (1.0 - smoothstep(0.78, 0.95, _cycle))
			var pull := smoothstep(0.22, 0.45, _cycle) * (1.0 - smoothstep(0.55, 0.78, _cycle))
			_parts.slide.rotation.z = lift * 1.15
			_parts.slide.position.z = _slide_rest.z + pull * 0.075
		elif _style == &"lever" and _parts.has("lever"):
			_parts.lever.rotation.x = -sin(smoothstep(0.08, 0.85, _cycle) * PI) * 0.95
	_apply_feel(delta, cycling)
	var pair := is_instance_valid(_twin)
	var twin_snap := snap if pair and _shot_side == 1 else 0.0
	if pair and _shot_side == 1:
		snap = 0.0
	if action == &"" and not _customizing:
		# Die Waffe folgt den Schultern: quer im Schritt, beim Rennen etwas vor und zurück.
		var sway := sin(_phase) * _motion
		var hip := _hold() + Vector3(sway * lerpf(0.007, 0.020, _running), -0.050 * _running - posture.y * 0.055 - absf(sway) * lerpf(0.003, 0.012, _running), snap * profile.w + _running * 0.071 + sway * 0.012 * _running)
		var eye: Vector3 = _geometry.transform * _parts.optics.eyes.get(_sight, _parts.optics.eyes[&"iron"])
		var sighted := Vector3(0.0, 0.0, -_aim_distance() + _recoil * 0.012) - eye
		if pair:
			# Zwei Läufe nebeneinander, dazwischen freie Sicht.
			sighted += Vector3(0.078, -0.030, -0.06)
		_weapon.position = hip.lerp(sighted, _ads_weight)
		_weapon.rotation = Vector3(snap * profile.x - _running * 0.38 - posture.y * 0.16, _running * 0.18 + sway * 0.05 * _running + _kick_side * snap * profile.y, -_running * 0.27 + sway * lerpf(0.006, 0.045, _running) + posture.y * 0.13 + _kick_side * snap * profile.z) * unsteady
		_weapon.rotation += _lean()*unsteady
		if _style == &"mounted":
			var planting := sin(deployment * PI)
			_weapon.position += Vector3(-0.09, -0.04, -0.12) * deployment + Vector3.DOWN * planting * 0.15
			_weapon.rotation.x -= planting * 0.29
		if _style == &"revolver" and _running > 0.0 and not executing:
			# Beim Rennen zeigt der Revolver in den Himmel.
			var up := smoothstep(0.0, 1.0, _running) * unsteady
			var bounce := Vector3(sin(_phase) * 0.012, absf(cos(_phase)) * 0.020, 0.0) * _motion
			_weapon.position = _weapon.position.lerp(Vector3(0.235, -0.195, -0.47) + bounce, up)
			_weapon.rotation = _weapon.rotation.lerp(Vector3(1.36, -0.06, 0.10 + sin(_phase) * 0.05), up)
	# Wirbelt die Waffe um den Finger, bleibt die Hand ruhig.
	var spun := 0.0
	_shell_ready = move_toward(_shell_ready, 1.0 if action == &"reload_shell" else 0.0, delta * 6.0)
	if _shell_ready > 0.0 and action in [&"", &"reload_shell"] and not _customizing:
		var ready := smoothstep(0.0, 1.0, _shell_ready)
		if action != &"":
			_weapon.position = _hold()
			_weapon.rotation = _lean()
		_weapon.position += Motion.SHELL_AT * ready
		_weapon.rotation += Motion.SHELL_TURN * ready
	elif not _plan.is_empty():
		var p := action_progress()
		_weapon.position = _hold() + Motion.sample(_plan.at, p)
		_weapon.rotation = _lean() + Motion.sample(_plan.turn, p)
		if _plan.has("spin"):
			spun = Motion.sample(_plan.spin, p)
	var whirl := 0.0
	if pair and action != &"":
		var move := Pair.pose(action, action_progress())
		_weapon.position = _hold() + move.at
		_weapon.rotation = _lean() * (1.0 - float(move.weight)) + move.turn
		if action == &"pickup":
			_weapon.position.y -= 0.42 * (1.0 - smoothstep(0.0, 0.16, action_progress()))
		_parts.magazine.position.x = _mag_rest.x - 0.066 * float(move.open)
		_parts.magazine.rotation.z = move.roll
		whirl = move.spin
	if executing:
		_pose_execution(int(-service.y)-20, service.x, snap * profile.w, snap * profile.x)
	if shove>0.0:
		# Wegstoßen (gun_shove.gd): kurz angezogen, dann die Waffe quer mit beiden Händen nach vorn.
		shove = maxf(0.0,shove-delta/0.46)
		var past := 1.0-shove
		var pulled := sin(PI*clampf(past/0.20,0.0,1.0))
		var out := smoothstep(0.10,0.32,past)*(1.0-smoothstep(0.42,1.0,past))
		_weapon.position += Vector3(-0.02,-0.02,0.08)*pulled
		_weapon.position = _weapon.position.lerp(Vector3(0.10,-0.11,-0.74),out)
		_weapon.rotation = _weapon.rotation.lerp(Vector3(0.16,1.12,0.10),out)
	Models.pose_mount(_parts, deployment)
	_right.rotation = _weapon.rotation
	_left.rotation = _weapon.rotation
	var sidearm := _style in [&"pistol", &"revolver"]
	_right.position = _weapon.position + _weapon.basis * (_geometry.transform * (PISTOL_GRIP_AT if sidearm else GRIP_AT))
	if spun > 0.0:
		_weapon.transform = Pair.spun(_weapon.transform, spun)
	var hand_rest: Vector3 = CUP_AT if sidearm else SUPPORT_AT + Vector3(0, 0, _parts.support.z)
	var reload_offset: Vector3 = _parts.magazine.position - _mag_rest
	_left.position = _weapon.position + _weapon.basis * (_geometry.transform * (hand_rest + reload_offset))
	if sidearm:
		# Handgelenke nach außen, damit die Unterarme auseinanderlaufen.
		_right.basis = _right.basis*Basis(Vector3.UP,0.34)
		_left.basis = _left.basis*Basis(Vector3.UP,-0.34)
	if pair and _twin.visible:
		_twin.position = _weapon.position * Vector3(-1, 1, 1) + Vector3(0, 0, (twin_snap - snap) * profile.w * unsteady)
		_twin.rotation = _weapon.rotation * Vector3(1, -1, -1) + Vector3((twin_snap - snap) * profile.x * unsteady, 0, 0)
		_twin_parts.magazine.position = _parts.magazine.position * Vector3(-1, 1, 1)
		_twin_parts.magazine.rotation = _parts.magazine.rotation * Vector3(1, 1, -1)
		_left.position = _twin.position + _twin.basis * (PISTOL_GRIP_AT * Vector3(-1, 1, 1))
		_left.basis = _twin.basis * Basis(Vector3.UP, -0.34)
		if action != &"":
			# Beim Kreuzen liegt die linke Waffe näher am Auge, damit sich die Läufe nicht durchdringen.
			var nearer := Vector3(0, 0, 0.055) * smoothstep(0.1, 0.6, _weapon.rotation.y)
			_twin.position += nearer
			_left.position += nearer
		if action == &"reload":
			_pose_loaders(action_progress(), visible_view)
		if whirl > 0.0:
			_weapon.transform = Pair.spun(_weapon.transform, whirl)
			_twin.transform = Pair.spun(_twin.transform, whirl)
		_flash.transform = _weapon.transform.affine_inverse() * _twin.transform if _shot_side == 1 else Transform3D.IDENTITY
		_flash.transform = _flash.transform * Transform3D(Basis.IDENTITY, Models.muzzle_offset(_parts, _parts.suppressor.visible))
	elif _style == &"revolver" and action == &"" and not executing and not _customizing:
		# Die freie Hand schwingt beim Rennen mit.
		var free := smoothstep(0.0, 1.0, _running) * unsteady
		_left.position = _left.position.lerp(Vector3(-0.225, -0.27 + sin(_phase) * 0.06, -0.47 - sin(_phase) * 0.07), free)
		_left.basis = _left.basis.orthonormalized().slerp(Basis.from_euler(Vector3(-0.1, -0.15, -0.2)), free)
	if executing and service.y==-20.0:
		# Die linke Hand packt das Opfer.
		var grab := Execution.level(Execution.PISTOL, Execution.seconds(Execution.PISTOL, service.x))
		_left.position = _left.position.lerp(Vector3(-0.17, -0.25, -0.66), grab)
		_left.basis = _left.basis.slerp(Basis(Vector3.RIGHT, -0.25)*Basis(Vector3.BACK, -0.5), grab)
	# Dreht sich die Mündung nach rechts (Ansehen, Anpassen), müssten sich die Arme kreuzen: links loslassen.
	var turning := action == &"pickup" or _customizing
	_release = move_toward(_release,smoothstep(0.02,0.25,-_weapon.rotation.y) if turning and not pair else 0.0,delta*4.2)
	_left.position = _left.position.lerp(Vector3(-0.25,-0.37,-0.40),smoothstep(0.0,1.0,_release))
	if not _plan.is_empty():
		_drive_plan(visible_view, hand_rest)
	_connect_arms(lerpf(0.105, 0.146, _running))


var _boot: Node3D


## Tritt auf jemanden am Boden: das eigene Bein kommt von unten ins Bild.
func _pose_stomp(kick: float) -> void:
	if not is_instance_valid(_boot):
		_boot = Node3D.new()
		_left.get_parent().add_child(_boot)
		var cloth := Props.material("#2c3646")
		var leather := Props.material("#1d1a18")
		for part in [Props.box(_boot, Vector3(0.115, 0.52, 0.125), Vector3(0, 0.34, 0.03), cloth), Props.box(_boot, Vector3(0.12, 0.10, 0.34), Vector3(0, 0.05, -0.09), leather), Props.box(_boot, Vector3(0.13, 0.03, 0.36), Vector3(0, -0.015, -0.09), Props.material("#0f0e0d"))]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.layers = _left_layers()
	var raised := maxf(0.0, -kick)
	var down := maxf(0.0, kick)
	# Die Kamera schaut schräg nach unten, das Bein steht senkrecht zum Boden.
	_boot.position = Vector3(0.14, -1.05, -0.75).lerp(Vector3(0.10, -0.26, -0.80), raised).lerp(Vector3(0.05, -0.10, -1.30), down)
	_boot.rotation = Vector3(1.95 - 0.25*raised, 0.0, 0.05)
	_left.position = Vector3(-0.36, -0.30 + raised*0.05, -0.48)
	_right.position = Vector3(0.38, -0.32 + raised*0.05, -0.46)
	_left.rotation = Vector3(0.2, -0.3, 0.3)
	_right.rotation = Vector3(0.2, 0.3, -0.3)
	_connect_arms(0.24)


func _left_layers() -> int:
	for node in _left.find_children("*", "GeometryInstance3D", true, false):
		return node.layers
	return 1


## Hinrichtung (county_execution.gd): Waffe vor das Gesicht des Opfers oder Stoß mit dem Kolben.
func _pose_execution(style: int, share: float, back: float, rise: float) -> void:
	var time := Execution.seconds(style, share)
	var aim := Execution.level(style, time)
	var strike := Execution.butt(style, time)
	var long := _style not in [&"pistol", &"revolver"]
	var reach := Vector3(0.035, -0.125, -0.52 if long else -0.60)
	_weapon.position = _hold().lerp(reach, aim) + Vector3(0, sin(time * 31.0) * 0.0016 * aim, back)
	_weapon.rotation = _lean().lerp(Vector3.ZERO, aim) + Vector3(rise, 0, 0)
	if absf(strike) > 0.001:
		var turn := minf(1.0, absf(strike) * 1.7)
		var push := maxf(0.0, strike)
		var pull := maxf(0.0, -strike)
		_weapon.position = _weapon.position.lerp(Vector3(0.10 - push * 0.09, -0.16 + pull * 0.05 + push * 0.05, -0.42 + pull * 0.12 - push * 0.24), turn)
		_weapon.rotation = _weapon.rotation.lerp(Vector3(0.35, 1.25, 0.25), turn)


## Leere Hülsen fallen aus beiden Trommeln, dann fliegen zwei Schnelllader hinein.
func _pose_loaders(progress: float, visible_view: bool) -> void:
	if progress >= Pair.DUMP and not _pair_dumped:
		_pair_dumped = true
		if visible_view:
			for gun: Node3D in [_weapon, _twin]:
				var chamber: Node3D = (_parts if gun == _weapon else _twin_parts).magazine
				for i in 6:
					var angle := TAU * i / 6.0
					var fall := Vector3(cos(angle) * 0.35, -0.90, 0.25 + sin(angle) * 0.25).normalized()
					Debris.casing(_rig.get_parent(), Transform3D(Basis(Quaternion(Vector3.RIGHT, fall)), chamber.to_global(Vector3(cos(angle) * 0.022, sin(angle) * 0.022, 0.04))), false, 0.85)
	if _loaders.is_empty():
		for side in 2:
			var loader := Props.pivot(_rig, Vector3.ZERO)
			var brass := Props.material("#dca737", 0.45, 0.3)
			Props.cylinder(loader, 0.029, 0.012, Vector3(0, 0, 0.030), Props.material("#23282b", 0.3, 0.5)).rotation.x = PI * 0.5
			Props.cylinder(loader, 0.011, 0.024, Vector3(0, 0, 0.046), Props.material("#432525", 0.1, 0.45)).rotation.x = PI * 0.5
			for i in 6:
				Props.cylinder(loader, 0.0068, 0.045, Vector3(cos(TAU * i / 6.0) * 0.022, sin(TAU * i / 6.0) * 0.022, 0.004), brass).rotation.x = PI * 0.5
			_loaders.append(loader)
	for side in 2:
		var gun: Node3D = _weapon if side == 0 else _twin
		var chamber: Node3D = (_parts if side == 0 else _twin_parts).magazine
		var seat := gun.transform * Transform3D(Basis.IDENTITY, chamber.position + Vector3(0, 0, 0.020))
		var at: Variant = Pair.loader(progress, seat, 1.0 if side == 0 else -1.0)
		_loaders[side].visible = at != null
		if at != null:
			_loaders[side].transform = at


func _aim_distance() -> float:
	return 0.225 if Catalog.OPTICAL_ZOOM.has(_sight) else 0.43


func _pose_blunt(phase: float) -> void:
	var lift := smoothstep(0.02,0.24,phase)
	var release := smoothstep(0.25,0.39,phase)
	var ignite := smoothstep(0.20,0.42,phase)*(1.0-smoothstep(0.57,0.74,phase))
	var mouth := Vector3(0.045,-0.18,-0.36)
	_right.position = Vector3(0.19,-0.37,-0.56).lerp(mouth,lift).lerp(Vector3(0.24,-0.44,-0.53),release)
	_left.position = Vector3(-0.22,-0.42,-0.54).lerp(mouth+Vector3(0.012,-0.079,-0.062),ignite)
	_right.rotation = Vector3(-0.21,-0.46,0.21)
	_left.rotation = Vector3(-0.09,0.11,-0.17)
	if is_instance_valid(_service_prop):
		var roll := _right.position.lerp(mouth,release)
		preload("res://activity_prop.gd").pose_smoking(_service_prop,_rig.global_basis,_rig.to_global(roll),
			_rig.to_global(_left.position+Vector3.UP*0.016),phase,false,_rig.to_global(mouth))
	_connect_arms(0.17)


func _update_service_prop(item: StringName) -> void:
	if item == _service_id:
		return
	if is_instance_valid(_service_prop):
		_right.remove_child(_service_prop)
		_service_prop.queue_free()
		_service_prop = null
	_service_id = item
	if item != &"":
		_service_prop = Props.pivot(_right, Vector3(0, 0.05, -0.055))
		_service_prop.scale = Vector3.ONE * 0.65
		preload("res://activity_prop.gd").build(_service_prop,item)


var _both_hands := false


## Faust um einen Griff: Der Griff geht oben und unten aus der Faust, der Unterarm zeigt zum Ellbogen.
func _fist(at: Vector3, grip: Vector3, side: float) -> Basis:
	var back := (Vector3(side*0.34,-0.46,-0.10)-at).normalized()
	var up := grip.normalized()
	# Zeigt die Waffe nach vorn, verlängert sie den Arm: Die Faust knickt nur so weit, wie ein Handgelenk kann.
	var flat := back.slide(up)
	if flat.length()<0.55:
		up = (up-back*up.dot(back)*0.75).normalized()
		flat = back.slide(up)
	back = flat.normalized()
	return Basis(up.cross(back),up,back)


const Fight := preload("res://fight_motion.gd")
const Trail := preload("res://blade_trail.gd")
var _duel := []
var _duel_weight := 0.0
var _duel_time := 0.0
var _edges := [Vector3.INF,Vector3.INF]
var _trails := []
## Rückstoß in den Händen, wenn der eigene Schlag trifft oder abprallt (county_brawl.gd).
var jar := 0.0
## Läuft von 1 nach 0, während die Waffe wegstößt.
var shove := 0.0


## Kampfmodus: dieselben Bewegungen wie an der Figur (fight_motion.gd), in den Kameraraum geschoben.
func _pose_duel(delta: float, fists: Vector3, kick: float) -> void:
	var on := fists!=Vector3.ZERO
	if kick!=0.0 and _duel_weight>0.0:
		on = true
		fists = Vector3(0,0,0.8)
	_duel_weight = move_toward(_duel_weight,float(on),delta*(8.0 if on else 6.0))
	if _duel_weight<=0.0:
		_duel = []
		for trail in _trails:
			trail.queue_free()
		_trails = []
		return
	_duel_time += delta
	jar = move_toward(jar,0.0,delta*6.0)
	var before := _duel
	var goal := Fight.sample(_carried_id,fists if on else Vector3(0,0,0.8),_duel_time)
	var blow := fists.y>=1.5
	_duel = goal if _duel.is_empty() else Fight._mix(_duel,goal,1.0-exp(-delta*(48.0 if blow else 16.0)))
	if not goal[3].is_finite():
		_duel[3] = Vector3.INF
		_duel[4] = Vector3.INF
	var now := _duel
	var share := smoothstep(0.0,1.0,_duel_weight)
	var kind := Fight.family(_carried_id)
	var p := clampf(fists.y-2.0,0.0,1.0) if blow else 0.0
	var snap := smoothstep(0.30,Fight.HIT,p)*(1.0-smoothstep(0.62,0.95,p))
	var shake := Vector3(sin(_duel_time*83.0),cos(_duel_time*97.0),0.0)*0.012*jar+Vector3(0,0,0.05)*jar
	var spots := [Vector3.INF,Vector3.INF]
	spots[1] = Fight.to_view(now[1],now[6],kind==&"fists")+shake
	spots[0] = Fight.to_view(now[3],now[6],kind==&"fists")+shake if now[3].is_finite() else spots[1]-now[2]*Fight.SPACING
	if hand_drag.x!=0.0:
		var hand := 1 if hand_drag.x>0.0 or not now[3].is_finite() else 0
		spots[hand] += Vector3(hand_drag.y*0.05,-hand_drag.z*0.05,0.02)
		if not now[3].is_finite():
			spots[0] = spots[1]-now[2]*Fight.SPACING
	_both_hands = not now[3].is_finite() or kind==&"dual"
	for i in 2:
		var hand := _left if i==0 else _right
		var side := -1.0 if i==0 else 1.0
		var way: Vector3 = now[2] if i==1 or not now[3].is_finite() else now[4]
		var frame: Basis
		if kind!=&"fists" and way.is_finite() and kind!=&"icepick":
			frame = _fist(spots[i],way,side)
		else:
			# Faust: in der Haltung schräg vor dem Gesicht, im Schlag dreht sie ein.
			var mine: bool = blow and signf(fists.x)==side
			var ready := Vector3(0.62,side*0.30,side*0.30)
			if mine:
				var type := absf(fists.x)
				var hit := Vector3(-0.05,side*0.10,side*1.10) if type>0.9 else Vector3(0.05,side*1.05,side*1.25) if type>0.7 else Vector3(1.10,side*0.10,side*2.2) if type>0.5 else Vector3(-0.55,side*0.10,side*0.35)
				ready = ready.lerp(hit,snap)
			elif fists.z>1.5:
				ready = Vector3(0.95,side*0.12,side*0.42-fists.x*0.25)
			frame = Basis.from_euler(ready)
		hand.position = hand.position.lerp(spots[i],share)
		hand.basis = hand.basis.orthonormalized().slerp(frame.orthonormalized(),share)
	if kind==&"fists":
		if _carried_id==&"brass_knuckles":
			_carried.transform = _right.transform*Transform3D(Basis.IDENTITY,Vector3(0,0.010,-0.052))
			_carried_twin.transform = _left.transform*Transform3D(Basis.IDENTITY,Vector3(0,0.010,-0.052))
		return
	for i in 2:
		var arm: Node3D = _carried if i==0 else _carried_twin
		var way: Vector3 = now[2+i*2]
		if not is_instance_valid(arm) or not way.is_finite():
			continue
		var held := Fight.turn(_carried_id,way,before[2+i*2] if not before.is_empty() else Vector3.INF,_edges[i],delta)
		_edges[i] = held[1]
		# Zeigt die Klinge vom Auge weg, steht sie ein wenig auf, sonst sähe man nur den Knauf.
		var up := 0.30*maxf(0.0,-way.z)
		held[0] = Basis(Vector3.RIGHT,up)*held[0]
		way = Basis(Vector3.RIGHT,up)*way
		var at: Vector3 = (_right if i==0 else _left).position
		arm.position = arm.position.lerp(at-(way*0.045 if not now[3].is_finite() else Vector3.ZERO),share)
		arm.basis = arm.basis.orthonormalized().slerp(held[0],share)
		if _trails.size()<=i:
			var trail := Trail.new(true)
			_rig.add_child(trail)
			_trails.append(trail)
		var length: float = Fight.Arms.length(_carried_id)
		var hot := blow and p>0.36 and p<0.68 and (fists.x>0.0 or Fight.Arms.in_hand(_carried_id,0).size()>0)
		_trails[i].feed(delta,arm.transform*Vector3(0,0,-length*0.25),arm.transform*Vector3(0,0,-length),hot,Fight.Arms.blade(_carried_id))


## Nahkampfwaffe in der Hand: Haltungen in melee_input.gd.
func _pose_melee(fists: Vector3, executing: bool) -> void:
	var sway := Vector3(sin(_phase)*0.010,cos(_phase*2.0)*0.007,0.0)*_motion
	if _carried_id==&"spy_watch":
		_left.position = Vector3(-0.19,-0.215,-0.50)+sway
		_right.position = Vector3(0.215,-0.29,-0.56)-sway
		_left.rotation = Vector3(0.25,-0.45,-0.10)
		_right.rotation = Vector3(0.10,0.07,0.10)
		if fists.x==0.0 and fists.y>0.0:
			# Über das Zifferblatt hinweg gezielt, die rechte Hand stützt das Gelenk von unten.
			_both_hands = true
			_left.position = _left.position.lerp(Vector3(-0.015,-0.135,-0.56),fists.y)
			_left.rotation = _left.rotation.lerp(Vector3(-0.05,0.0,0.0),fists.y)
			_right.position = _right.position.lerp(Vector3(0.075,-0.215,-0.44),fists.y)
			_right.rotation = _right.rotation.lerp(Vector3(0.30,0.75,0.45),fists.y)
		elif absf(fists.y)>0.003 or fists.z>0.003:
			_pose_fists(fists)
		return
	if _carried_id==&"brass_knuckles":
		for index in 2:
			var side := -1.0 if index==0 else 1.0
			var hand := _left if index==0 else _right
			var push := maxf(0.0,fists.y) if side==signf(fists.x) else 0.0
			hand.position = Melee.boxing(side,fists,false)+sway*side
			hand.rotation = Vector3(0.50-push*0.45+fists.z*0.35,side*(0.24-push*0.16),side*(0.16+push*0.35))
			var ring := _carried_twin if index==0 else _carried
			ring.transform = hand.transform*Transform3D(Basis.IDENTITY,Vector3(0,0.010,-0.052))
		return
	# Im Faustkampf schlägt auch die leere linke Hand.
	var left_blow := fists.x<0.0 and fists.y!=0.0
	var held := Melee.grip(_carried_id,Vector3(0,0,fists.z) if left_blow else fists,false)
	if hand_drag.x>0.0:
		held[0] += Vector3(hand_drag.y*0.17,-hand_drag.z*0.17,0.05)
	_right.position = held[0]+sway
	_right.rotation = Vector3(lerpf(0.95,0.35,clampf(fists.y,0.0,1.0)),-0.12,0.10)
	_carried.position = _right.position
	_carried.basis = Melee.hold(_carried_id,held[1])
	_both_hands = false
	if not Melee.GRIPS.has(_carried_id):
		_right.basis = _fist(_right.position,held[1],1.0)
	# Die linke Hand bleibt offen vor dem Körper; bei der Hinrichtung packt sie das Opfer.
	_left.position = Vector3(-0.23,-0.24,-0.52).lerp(Vector3(-0.12,-0.09,-0.43),fists.z)-sway
	if _carried_id==&"katanas":
		# Ruhe: in jeder Hand eine, beide schräg nach vorn oben.
		_left.position = _right.position*Vector3(-1,1,1)
		var away: Vector3 = held[1]*Vector3(-1,1,1)
		_left.basis = _fist(_left.position,away,-1.0)
		if is_instance_valid(_carried_twin):
			_carried_twin.position = _left.position
			_carried_twin.basis = Melee.hold(_carried_id,away)
		return
	if Melee.two_handed(_carried_id) and not left_blow and not executing:
		_both_hands = true
		_carried.position = _right.position-held[1]*0.045
		_left.position = _right.position-held[1]*Melee.SPACING
		_left.basis = _fist(_left.position,held[1],-1.0)
	if executing:
		_left.position = Vector3(-0.13,-0.20,-0.68)
	_left.rotation = Vector3(0.40,0.22,-0.25)
	if left_blow:
		if fists.y>0.0 and absf(fists.x)<0.95:
			_swing_hand(_left,-1.0,fists.y,absf(fists.x))
		else:
			_left.position = Vector3(-0.21+maxf(0.0,fists.y)*0.13,-0.17+maxf(0.0,fists.y)*0.05,-0.50-maxf(0.0,fists.y)*0.42-minf(0.0,fists.y)*0.20)
	elif hand_drag.x<0.0:
		_left.position += Vector3(hand_drag.y*0.17,-hand_drag.z*0.17,0.05)


## Zum ersten Mal aufgehoben oder ausgiebig angesehen: hochnehmen, drehen, einmal wirbeln, in die Kampfhaltung.
func _pose_show(p: float) -> void:
	var up := smoothstep(0.0,0.15,p)
	var out := smoothstep(0.84,1.0,p)
	var shown := up*(1.0-out)
	var breath := Vector3(sin(p*9.0)*0.004,cos(p*7.0)*0.004,0)
	if _carried_id==&"spy_watch":
		# Handgelenk vors Gesicht, zweimal antippen, die Linse glimmt auf, Faust ballen.
		var tap := maxf(sin(PI*clampf((p-0.30)/0.10,0.0,1.0)),sin(PI*clampf((p-0.43)/0.10,0.0,1.0)))
		var stretch := smoothstep(0.56,0.64,p)*(1.0-smoothstep(0.76,0.84,p))
		_left.position = Vector3(-0.27,-0.42,-0.46).lerp(Vector3(0.045,-0.075,-0.40),up).lerp(Vector3(-0.02,-0.12,-0.60),stretch).lerp(Vector3(-0.19,-0.215,-0.50),out)+breath
		_left.rotation = Vector3(0.10,-0.9*shown*(1.0-stretch),-0.10)
		_right.position = Vector3(0.27,-0.38,-0.46).lerp(Vector3(0.125,-0.035,-0.325)+Vector3(-0.02,-0.018,0)*tap,smoothstep(0.18,0.28,p)*(1.0-smoothstep(0.52,0.60,p)))
		_right.rotation = Vector3(0.15,0.75,0.35)*shown
		_both_hands = true
		return
	if _carried_id==&"brass_knuckles":
		# Fäuste gegeneinander, dass es klirrt, dann beide Seiten zeigen.
		var clap := maxf(sin(PI*clampf((p-0.24)/0.14,0.0,1.0)),sin(PI*clampf((p-0.42)/0.14,0.0,1.0)))
		var roll := sin(PI*clampf((p-0.58)/0.26,0.0,1.0))
		for index in 2:
			var side := -1.0 if index==0 else 1.0
			var hand := _left if index==0 else _right
			var guard := Melee.boxing(side,Vector3(1,0,0),false)
			hand.position = Vector3(side*0.27,-0.42,-0.46).lerp(Vector3(side*(0.165-0.092*clap),-0.085,-0.45),up).lerp(guard,out)+breath*side
			hand.rotation = Vector3(0.5,side*(0.24+0.95*clap),side*(0.16+roll*1.15))
			var ring := _carried_twin if index==0 else _carried
			if is_instance_valid(ring):
				ring.transform = hand.transform*Transform3D(Basis.IDENTITY,Vector3(0,0.010,-0.052))
		_both_hands = clap>0.05
		return
	var rest := Melee.grip(_carried_id,Vector3.ZERO,false)
	var two := Melee.two_handed(_carried_id)
	# Quer vor das Gesicht gelegt und langsam um die eigene Achse gedreht.
	var hold_at := Vector3(0.20,-0.115,-0.47) if two else Vector3(0.145,-0.095,-0.46)
	var across := Vector3(-0.93,0.33,-0.16).normalized()
	var at: Vector3 = Vector3(0.24,-0.46,-0.42).lerp(hold_at,up)
	var toward: Vector3 = Vector3(-0.1,0.35,-0.93).slerp(across,up).normalized()
	var roll := (smoothstep(0.16,0.34,p)-smoothstep(0.36,0.50,p))*1.9
	var cut := smoothstep(0.52,0.58,p)
	var spin := 0.0
	if two:
		# Ausholen und einmal quer durchziehen.
		at = at.lerp(Vector3(0.27,-0.02,-0.40),cut).lerp(Vector3(-0.03,-0.17,-0.52),smoothstep(0.62,0.70,p))
		toward = toward.slerp(Vector3(0.55,0.70,0.45).normalized(),cut).slerp(Vector3(-0.80,0.12,-0.58).normalized(),smoothstep(0.62,0.70,p)).normalized()
	else:
		# Einmal überschlagen lassen und wieder auffangen.
		at = at.lerp(Vector3(0.16,-0.13,-0.48),cut)
		toward = toward.slerp(rest[1],cut).normalized()
		spin = TAU*smoothstep(0.58,0.76,p)
	at = at.lerp(rest[0],out)
	toward = toward.slerp(rest[1],out).normalized()
	_right.position = at+breath*shown
	var toss := sin(PI*clampf((p-0.58)/0.18,0.0,1.0)) if not two else 0.0
	_carried.position = _right.position+Vector3(0,0.085,0)*toss
	_carried.basis = Melee.hold(_carried_id,toward)*Basis(Vector3.FORWARD,roll)*Basis(Vector3.RIGHT,-spin)
	_right.basis = _fist(_right.position,toward,1.0) if not Melee.GRIPS.has(_carried_id) else Basis.from_euler(Vector3(0.95,-0.12,0.10))
	if two:
		_both_hands = true
		_carried.position = _right.position-toward*0.045
		_left.position = _right.position-toward*Melee.SPACING
		_left.basis = _fist(_left.position,toward,-1.0)
		if is_instance_valid(_carried_twin):
			# Die zweite Klinge hält die Linke solange gesenkt.
			_left.position = Vector3(-0.25,-0.27,-0.50)
			_left.basis = _fist(_left.position,Vector3(0.15,0.45,-0.88).normalized(),-1.0)
			_carried_twin.position = _left.position
			_carried_twin.basis = Melee.hold(_carried_id,Vector3(0.15,0.45,-0.88).normalized())
	else:
		# Die linke Hand fährt über die Waffe.
		var stroke := smoothstep(0.18,0.44,p)*(1.0-smoothstep(0.46,0.56,p))
		_left.position = Vector3(-0.24,-0.34,-0.50).lerp(Vector3(-0.155,-0.155,-0.47),stroke)
		_left.rotation = Vector3(0.25,-0.35,0.30)


## Lautlos von hinten: Messer am Hals, Schlagring in Niere und Schläfe, Taschenlampe auf den Hinterkopf.
func _pose_sneak(style: int, time: float) -> void:
	var part := Execution.sneak(style, time)
	var right := Vector3(0.26, -0.28, -0.44)
	var toward := Vector3(0.05, 0.75, -0.65)
	var left := Vector3(-0.14, -0.13, -0.50)
	if style==Execution.SLIT:
		# Das Opfer ist zur Seite gedreht: linke Hand auf dem Mund, die Klinge sticht von vorn in den Hals.
		var throat := _neck*Vector3(0.03, -0.015, -0.055) if _neck_known else Vector3(0.05, -0.12, -0.50)
		var out := (_neck.basis*Vector3(0.20, 0.10, -1.0)).normalized() if _neck_known else Vector3(0.95, 0.10, 0.1)
		right = right.lerp(throat+out*0.36, part.y).lerp(throat+out*0.155, part.z)
		toward = toward.lerp(-out, part.y)
		left = _neck*Vector3(0.12, 0.075, -0.06) if _neck_known else Vector3(-0.075, -0.045, -0.50)
	elif style==Execution.SEAR:
		# Rechte Hand auf dem Mund, die Uhr dicht am Nacken.
		right = _neck*Vector3(0.05,0.075,-0.07) if _neck_known else Vector3(0.09,-0.06,-0.50)
		left = Vector3(-0.17,-0.17,-0.36).lerp(Vector3(-0.075,-0.145,-0.36),part.y)+Vector3(sin(time*41.0),cos(time*35.0),0)*0.002*part.y
	elif style==Execution.IMPALE:
		# Weit zurück, dann mit dem ganzen Gewicht durch den Rücken.
		right = Vector3(0.24,-0.25,-0.42).lerp(Vector3(0.30,-0.24,-0.24),part.y).lerp(Vector3(0.10,-0.27,-0.56),part.z)
		toward = Vector3(-0.16*part.y,0.05,-1.0)
		left = _neck*Vector3(-0.05,0.075,-0.07) if _neck_known else Vector3(-0.09,-0.06,-0.50)
	elif style==Execution.SLASH:
		# Die Klinge liegt quer am Hals und wird zum eigenen Körper hin durchgezogen.
		var frame := _neck if _neck_known else Transform3D(Basis(Vector3.UP,-1.2),Vector3(0.0,-0.10,-0.52))
		right = right.lerp(frame*Vector3(0.16, -0.10, -0.36), smoothstep(0.0, 0.6, part.y)).lerp(frame*Vector3(0.06, -0.060, -0.195), smoothstep(0.55, 1.0, part.y)).lerp(frame*Vector3(0.28, -0.085, -0.165), part.z)
		toward = toward.lerp((frame.basis*Vector3(-0.42, 0.18, 0.95)).normalized(), part.y)
		left = frame*Vector3(-0.02, 0.275, -0.03)
	else:
		right = right.lerp(Vector3(0.25, 0.06, -0.33) if style in [Execution.CLUB, Execution.JOLT] else Vector3(0.33, -0.08, -0.34), part.y).lerp(Vector3(0.045, -0.035, -0.62), part.z)
		toward = toward.lerp(Vector3(0.10, 0.80, 0.60), part.y).lerp(Vector3(-0.10, 0.10, -1.0), part.z)
		if style==Execution.CRACK and time<0.80:
			var jab := Execution.swing(style, time).y
			right = Vector3(0.27, -0.27, -0.40 - minf(0.0, jab) * 0.10).lerp(Vector3(0.10, -0.25, -0.66), clampf(jab, 0.0, 1.0))
	if style==Execution.SEAR:
		_right.position = Vector3(0.27,-0.34,-0.44).lerp(right,part.x)
		_right.rotation = Vector3(0.25,0.55,-0.20)*part.x
		_left.position = left
		_left.rotation = Vector3(-0.05,-0.05,0)
		_connect_arms(0.18)
		return
	if style in [Execution.SLIT, Execution.SLASH] and not _neck_known and time>1.0:
		# Er ist tot und wird schon unter den Armen gehalten.
		right = Vector3(0.225, -0.335, -0.42)
		left = Vector3(-0.225, -0.335, -0.42)
	_right.position = right
	_right.rotation = Vector3(lerpf(0.95, 0.30, part.z), -0.12, 0.10) if style not in [Execution.SLIT, Execution.SLASH] else Vector3(0.45, 0.95*part.y, 0.15)
	_left.position = Vector3(-0.27, -0.34, -0.44).lerp(left, part.x)
	_left.rotation = Vector3(0.25, -0.40, 0.40)*part.x
	if not is_instance_valid(_carried) or _carried_id==&"spy_watch":
		pass
	elif style==Execution.CRACK:
		_carried.transform = _right.transform*Transform3D(Basis.IDENTITY, Vector3(0, 0.010, -0.052))
		if is_instance_valid(_carried_twin):
			_carried_twin.transform = _left.transform*Transform3D(Basis.IDENTITY, Vector3(0, 0.010, -0.052))
	else:
		toward = toward.normalized()
		_carried.position = right
		_carried.basis = Basis.looking_at(toward, Vector3.BACK if absf(toward.z)<0.93 else Vector3.UP)
	_connect_arms(0.18)


## Das eigene Bein beim Tritt: kommt von unten ins Bild und streckt sich nach vorn.
var _leg: Node3D
var _leg_cloth := StandardMaterial3D.new()
var _leg_shoe := StandardMaterial3D.new()


func _show_kick(out: float) -> void:
	if out<=0.02:
		if is_instance_valid(_leg):
			_leg.hide()
		return
	if not is_instance_valid(_leg):
		_leg = Props.pivot(_rig,Vector3.ZERO)
		var shin := Props.box(_leg,Vector3(0.135,0.150,0.62),Vector3(0,0,0.34),_leg_cloth)
		var ankle := Props.pivot(_leg,Vector3.ZERO)
		ankle.rotation.x = -0.62
		var foot := Props.box(ankle,Vector3(0.118,0.265,0.095),Vector3(0,0.050,-0.018),_leg_shoe)
		var sole := Props.box(ankle,Vector3(0.126,0.275,0.026),Vector3(0,0.050,-0.076),Props.material("#1a1a1c"))
		for part in [shin,foot,sole]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leg.show()
	var push := smoothstep(0.0,1.0,out)
	_leg.position = Vector3(0.14,-0.70,-0.50).lerp(Vector3(0.05,-0.20,-1.02),push)
	_leg.rotation = Vector3(lerpf(1.35,0.66,push),0.12*push,0.05)


## Haken, Aufwärtshaken und Schlag von oben: eigener Weg der Faust (kind wie county_brawl.gd CODE).
func _swing_hand(hand: Node3D, side: float, reach: float, kind: float) -> void:
	var out := minf(1.0, reach)
	var arc := sin(PI * out)
	var rest := Vector3(side * 0.22, -0.18, -0.47)
	if kind > 0.7:
		hand.position = rest.lerp(Vector3(-side * 0.09, -0.035, -0.70), out) + Vector3(side * 0.17 * arc, 0.02 * arc, 0.0)
		hand.rotation = Vector3(-0.10, side * 1.15 * out, side * 0.75 * out)
	elif kind > 0.5:
		hand.position = rest.lerp(Vector3(side * 0.01, 0.13, -0.66), out) + Vector3(0, -0.26 * arc, 0.02 * arc)
		hand.rotation = Vector3(1.05 * out - 0.35 * arc, side * 0.18, side * (0.55 + 0.75 * out))
	else:
		hand.position = rest.lerp(Vector3(side * 0.02, -0.10, -0.76), out) + Vector3(0, 0.36 * arc, 0.06 * arc)
		hand.rotation = Vector3(0.95 * arc - 0.75 * out, side * 0.12, side * 0.12)


func _pose_fists(fists: Vector3) -> void:
	var strength := maxf(absf(fists.y), fists.z)
	for index in range(2):
		var side := -1.0 if index == 0 else 1.0
		var hand := _left if index == 0 else _right
		var reach := fists.y if side == signf(fists.x) else 0.0
		if reach > 0.0 and absf(fists.x) < 0.95:
			_swing_hand(hand, side, reach, absf(fists.x))
			continue
		var windup := minf(0.0, reach)
		var push := maxf(0.0, reach)
		var at := Vector3(side * (0.25 + push * -0.13 - windup * 0.13), -0.21 + push * 0.07, -0.50 - push * 0.44 - windup * 0.21)
		at = at.lerp(Vector3(side * 0.13, 0.018 + side * 0.022, -0.38), fists.z)
		hand.position = hand.position.lerp(at, clampf(strength + 0.26, 0.0, 1.0))
		hand.rotation = Vector3(-0.18 + windup - fists.z * 0.55, side * (0.10 + push * 0.32), side * (0.27 - push * 0.18 + fists.z * 0.42))
		if fists.y == 0.0 and fists.z > 0.9:
			# Block: Die Arme gehen dorthin, wohin die Maus sie führt; geduckt vor den Bauch.
			hand.position += Vector3(fists.x * 0.17, -0.02 * absf(fists.x) - _guard_lift * 0.15, -0.03)
			hand.rotation.z -= fists.x * 0.35
		if hand_drag.x == side:
			hand.position += Vector3(hand_drag.y * 0.17, -hand_drag.z * 0.23, 0.05 + maxf(0.0, -hand_drag.z) * 0.05)


## Mündung der Ich-Waffe als Ort in der Welt. Die Waffe hat ihre eigene Kamera mit anderem Blickwinkel;
## umgerechnet liegt der Punkt genau dort im Bild, wo die Mündung zu sehen ist.
func barrel_in_world(view: Camera3D, suppressed: bool) -> Vector3:
	if not _pistol_held or not is_instance_valid(_geometry):
		return Vector3.INF
	# Bei zwei Waffen feuert als Nächstes die andere Hand.
	var barrel := _twin_geometry if is_instance_valid(_twin) and _shot_side==0 else _geometry
	var at: Vector3 = barrel.global_transform*Models.muzzle_offset(_parts,suppressed)
	var widen := tan(deg_to_rad(view.fov*0.5))/tan(deg_to_rad(VIEWMODEL_FOV*0.5))
	return view.global_transform*Vector3(at.x*widen,at.y*widen,at.z)


var _shot_due := false


func kick() -> void:
	_shot_due = true
	_recoil = 1.0
	_shot_side = 1 - _shot_side
	_kick_side = randf_range(-1.0, 1.0)
	if _style in [&"bolt", &"lever"]:
		_cycle = 0.0
	if _surface.visible and _weapon_id not in [&"crossbow", &"flare_pistol"] and _style not in [&"launcher", &"flamethrower"]:
		var outlet := _geometry.global_transform.translated_local(Vector3(0.035, 0.069, -0.095))
		Debris.casing(_rig.get_parent(), outlet, _style in [&"pump", &"tube", &"break"], 0.85)


func action_progress() -> float:
	return clampf(_timeline.get_total_elapsed_time() / _action_duration, 0.0, 1.0) if action != &"" and _timeline != null else 0.0


func play_action(next: StringName) -> void:
	if _timeline:
		_timeline.kill()
	action = next
	_reset_weapon_pose()
	_timeline = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(_twin):
		# Paar: Die Haltung kommt jedes Bild aus pair_motion.gd, hier laufen nur Zeit und Geräusche.
		_action_duration = _reload_time if action == &"reload" else Pair.INSPECT_TIME
		if action == &"pickup":
			for bar in _letterbox:
				bar.show()
		var cue := Pair.SHUT if action == &"reload" else 0.60
		_timeline.tween_interval(_action_duration * 0.10)
		_timeline.tween_callback(animation_cue.emit.bind(action))
		_timeline.tween_interval(_action_duration * (cue - 0.10))
		_timeline.tween_callback(animation_cue.emit.bind(&"pair_latch"))
		_timeline.tween_interval(_action_duration * (1.0 - cue))
		_timeline.finished.connect(_finish_action.bind(next))
		return
	if not _pistol_held and _carried_id!=&"":
		# Nahkampfwaffe: Die Haltung kommt aus _pose_show(), hier laufen Zeit und Geräusche.
		_action_duration = 2.9
		if action==&"pickup":
			for bar in _letterbox:
				bar.show()
		var at := 0.0
		for cue: Array in {&"spy_watch":[[0.08,&"cloth"],[0.35,&"latch"],[0.48,&"latch"],[0.60,&"laser_on"]],&"brass_knuckles":[[0.08,&"cloth"],[0.31,&"coin_impact"],[0.49,&"coin_impact"]]}.get(_carried_id,[[0.08,&"cloth"],[0.60,&"swish"],[0.76,&"latch"]]):
			_timeline.tween_interval((float(cue[0])-at)*_action_duration)
			_timeline.tween_callback(animation_cue.emit.bind(cue[1]))
			at = cue[0]
		_timeline.tween_interval((1.0-at)*_action_duration)
		_timeline.finished.connect(_finish_action.bind(next))
		return
	match action:
		&"pickup":
			_action_duration = Pistol.PICKUP_TIME
			for bar in _letterbox:
				bar.show()
			_weapon.position = _hold() + Vector3(0.10, -0.42, 0.10)
			_weapon.rotation_degrees = Vector3(-39, 20, -23)
			_pose(INSPECT, Vector3(12, -35, 18), 0.49)
			_timeline.tween_callback(animation_cue.emit.bind(action))
			_pose(INSPECT + Vector3(0, 0.02, -0.025), Vector3(6, 28, -14), 0.49)
			_pose(_hold(), _tilt(), Pistol.PICKUP_TIME - 0.98)
		_:
			var worn: StringName = _magazine_part if action != &"inspect" else &""
			var what := Motion.kind(_weapon_id, _style, worn, _style in Catalog.BOX_PROFILES)
			_plan = Motion.plan(what, action)
			_dropped = false
			_action_duration = Motion.seconds(what, action, _reload_time)
			var at := 0.0
			for cue: Array in _plan.cues:
				_timeline.tween_interval((float(cue[0]) - at) * _action_duration)
				_timeline.tween_callback(animation_cue.emit.bind(cue[1]))
				at = cue[0]
			_timeline.tween_interval((1.0 - at) * _action_duration)
	_timeline.finished.connect(_finish_action.bind(next))


## Zusätzliche Bewegung des Modells in der Hand: Klaps beim Magazinwechsel, Spannhebel ziehen,
## offener Pistolenschlitten beim Nachladen, Verkanten beim Repetieren. Wird jedes Bild absolut gesetzt.
func _apply_feel(_delta: float, cycling: float) -> void:
	var rot := Vector3(0.0, 0.0, -cycling * (0.22 if _style == &"bolt" else 0.12))
	var pos := Vector3(0.0, cycling * 0.012, 0.0)
	_geometry.transform = Transform3D(Basis.from_euler(rot).scaled(_geometry_scale), pos)


## Bewegliche Teile und linke Hand nach der Tafel in gun_motion.gd, dazu fallen Magazin und Hülsen zu Boden.
func _drive_plan(visible_view: bool, hand_rest: Vector3) -> void:
	var p := action_progress()
	var frame := _weapon.transform * _geometry.transform
	var back := frame.affine_inverse()
	var hand := Motion.drive(_parts, _geometry, _plan, p, {&"rest": hand_rest, &"pocket": back * Vector3(-0.31, -0.78, -0.47), &"away": back * Vector3(-0.27, -0.46, -0.42)}, fresh)
	_left.position = frame * hand
	if _dropped or p < float(_plan.get("spill", _plan.get("drop", 9.0))):
		return
	_dropped = true
	if not visible_view:
		return
	if _plan.has("spill"):
		_drop_brass(_parts.magazine, 6)
	elif _plan.get("take", Motion.FEED) == Motion.ROUND:
		for shell: Node3D in _parts.rounds.slice(-fresh):
			_drop(shell, shell.global_basis.z * 1.5 + Vector3(0, 0.5, 0), Vector3(0.03, 0.03, 0.05))
	else:
		_drop(_parts.feed_mount, Vector3(-0.42, -1.0, -0.31), Vector3(0.075, 0.14, 0.08))


func _drop(part: Node3D, push: Vector3, size: Vector3) -> void:
	var copy := part.duplicate() as Node3D
	copy.show()
	Debris.spawn(_rig.get_parent(), copy, part.global_transform, push, Vector3(6, 3, 5), size, 0.75, "ViewMagazine")


func _drop_brass(from: Node3D, count: int) -> void:
	var brass := Props.material("#c79a45", 0.7, 0.3)
	for i in count:
		var shell := Node3D.new()
		Props.cylinder(shell, 0.0062, 0.034, Vector3.ZERO, brass).rotation.x = PI * 0.5
		var at := from.global_transform * Transform3D(Basis.IDENTITY, Vector3(cos(i * TAU / count) * 0.022, sin(i * TAU / count) * 0.022, 0.04))
		Debris.spawn(_rig.get_parent(), shell, at, from.global_basis.z * 0.6 + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.1, 0.1)), Vector3(randf_range(-9, 9), 4, 5), Vector3(0.013, 0.013, 0.034), 0.75, "ViewMagazine")


## Ungezielt bleibt jede Waffe im unteren Teil des Bilds: Kein Teil ragt über LOW_LINE (Anteil der Bildhöhe von oben).
## Wie weit sie dafür sinkt und die Mündung sich senkt, wird je Waffe samt Anbauteilen einmal ausgerechnet.
const LOW_LINE := 0.61
const LOW_PITCH := 0.215
const LOW_DROP := 0.065
const LOW_REACH := 0.085
var _low := Vector3.ZERO
var _low_known := false


## (tiefer in Metern, Mündung runter in Bogenmaß, weiter vor in Metern)
func _lowered() -> Vector3:
	if not _low_known and is_instance_valid(_geometry) and _geometry.is_inside_tree():
		_low_known = true
		_low = _find_low()
	if action==&"":
		return _low
	# Bei Nachladen und Ansehen kommt sie hoch und sinkt am Ende wieder.
	var p := action_progress()
	return _low*(1.0-smoothstep(0.0,0.14,p)*(1.0-smoothstep(0.84,1.0,p)))


func _find_low() -> Vector3:
	var points := PackedVector3Array()
	var back := _weapon.global_transform.affine_inverse()
	for mesh: MeshInstance3D in _geometry.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or not mesh.is_visible_in_tree() and _weapon.is_visible_in_tree():
			continue
		var there := back*mesh.global_transform
		var box := mesh.mesh.get_aabb()
		for corner in 8:
			points.append(there*box.get_endpoint(corner))
	var limit := (1.0-2.0*LOW_LINE)*tan(deg_to_rad(VIEWMODEL_FOV*0.5))
	var hold := _base_hold()
	var lean := _base_lean()
	var share := 0.0
	while share<3.0:
		var low := Vector3(LOW_DROP*share,LOW_PITCH*minf(share*1.4,1.0),LOW_REACH*minf(share,1.0))
		var turn := Basis.from_euler(lean-Vector3(low.y,0,0))
		var clear := true
		for point in points:
			var at := turn*point+hold-Vector3(0,low.x,low.z)
			if at.z< -0.12 and at.y> -at.z*limit:
				clear = false
				break
		if clear:
			return low
		share += 0.05
	return Vector3(LOW_DROP*3.0,LOW_PITCH,LOW_REACH)


func _hold() -> Vector3:
	var low := _lowered()
	return _base_hold()-Vector3(0,low.x,low.z)


func _base_hold() -> Vector3:
	return READY_PISTOL if _style in [&"pistol", &"revolver"] else READY_MOUNTED if _style==&"mounted" else READY_LONG


func _tilt() -> Vector3:
	return _lean()*(180.0/PI)


func _lean() -> Vector3:
	return _base_lean()-Vector3(_lowered().y,0,0)


func _base_lean() -> Vector3:
	return Vector3.ZERO if _style==&"mounted" else TILT_PISTOL if _style in [&"pistol", &"revolver"] else TILT_LONG


func _pose(at: Vector3, angles: Vector3, duration: float) -> void:
	_timeline.tween_property(_weapon, "position", at, duration)
	_timeline.parallel().tween_property(_weapon, "rotation_degrees", angles, duration)


func _reset_weapon_pose() -> void:
	_plan = {}
	for i in _parts.rounds.size() if _parts.has("rounds") else 0:
		_parts.rounds[i].transform = _parts.round_rests[i]
		_parts.rounds[i].visible = _style == &"break"
	if _parts.has("cover"):
		_parts.cover.transform = _parts.rests.cover
	_pair_dumped = false
	for loader in _loaders:
		loader.hide()
	_parts.feed_mount.show()
	_weapon.position = _hold()
	_weapon.rotation = Vector3.ZERO
	_parts.magazine.position = _mag_rest
	_parts.magazine.rotation = Vector3.ZERO
	_parts.feed_mount.transform = _parts.rests.feed_mount
	_parts.slide.position = _slide_rest
	_parts.slide.rotation = Vector3.ZERO
	if _parts.has("lever"):
		_parts.lever.rotation = Vector3.ZERO
	_geometry.transform = Transform3D(Basis.IDENTITY.scaled(_geometry_scale), Vector3.ZERO)
	if _parts.has("front"):
		_parts.front.position = _front_rest
		_parts.front.rotation = Vector3.ZERO
	_left.rotation = Vector3.ZERO
	_right.rotation = Vector3.ZERO


func _finish_action(finished: StringName) -> void:
	action = &""
	for bar in _letterbox:
		bar.hide()
	_reset_weapon_pose()
	action_finished.emit(finished)


func cancel_action() -> void:
	if _timeline:
		_timeline.kill()
	action = &""
	for bar in _letterbox:
		bar.hide()
	_reset_weapon_pose()


func cancel_shell_reload() -> void:
	if action!=&"reload_shell":
		return
	_timeline.kill()
	action = &""
	_reset_weapon_pose()
