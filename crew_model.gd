extends Node3D

const Props := preload("res://prop_mesh.gd")
const Debris := preload("res://weapon_debris.gd")
const Motion := preload("res://gun_motion.gd")
const Models := preload("res://weapon_models.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Marks := preload("res://fight_marks.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Clothes := preload("res://wearable_models.gd")
const Items := preload("res://item_models.gd")

var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _mask: MeshInstance3D
var _mask_design: Node3D
var _mask_equipped := false
var _dealer_cash: Node3D
var _arms: Array[Node3D] = []
var _heist_hat: Node3D
var _forearms: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _phase := 0.0
var _breath := 0.0
var _walk_weight := 0.0
var _air_weight := 0.0
var _turn_weight := 0.0
var _step_direction := Vector2.UP
var _run_weight := 0.0
var _hold_weight := 0.0
var _aim_weight := 0.0
var _held_pistol: Node3D
var _held_parts: Dictionary
var _geometry: Node3D
var _weapon_id: StringName
var _weapon_style: StringName
var _mag_rest: Vector3
var _feed_rest: Vector3
var _slide_rest: Vector3
var _gun_dropped := false
var _kit := 0
var _plain_color: Color
var _shirt_material: StandardMaterial3D
var _flowers: Node3D
var _glasses: Node3D
var _vest_root: Node3D
var _vest_mesh: Node3D
var _outfit: Dictionary = {}
var _carry_anchor: Node3D
var _carry_model: Node3D
var _carried_id: StringName
var _carry_twin: Node3D
var _service_anchor: Node3D
var _service_model: Node3D
var _service_id: StringName
const Profiles := preload("res://county_profiles.gd")
const Face := preload("res://crew_face.gd")
const Fabric := preload("res://character_skin.gd")
const Coat := preload("res://crew_coat.gd")
const CrewBody := preload("res://crew_body_rig.gd")
const MerchantRig := preload("res://merchant_rig.gd")
const Merchants := preload("res://merchants.gd")
const Looks := preload("res://looks.gd")
const KranichRig := preload("res://heist_central/kranich_rig.gd")
var npc_render := false
## Trägt ein eigenes Körpermodell (facility/kits.gd); die Klotzfigur wird dann nicht gezeichnet.
var sculpted := false
## Einzeln gerenderte Figuren (Spieler, Bar, Zwischensequenzen) mit Stofftexturen; siehe texture_up().
var textured := true
## Bar-Figuren ziehen sich erst nach build() an; sie rufen texture_up() danach selbst auf.
var defer_texture := false
# Für crew_body_rig.gd: Grundmaterialien und Art der Figur.
var _skin_material: StandardMaterial3D
var _pants_material: StandardMaterial3D
var _leather_material: StandardMaterial3D
var _sole_material: StandardMaterial3D
var _seam_material: StandardMaterial3D
var _hair_material: StandardMaterial3D
var _glove_material: StandardMaterial3D
var _lapels: Node3D
var _uniformed := false
var _police_look := false
var _style := 0
## Gesichtszüge (Blinzeln, Stimmungen). expression leer = automatisch (Zielen → wütend).
var face: Node3D
var expression: StringName = &""


func build(jacket_color: Color, police := false, response_uniform := "", appearance := {}) -> void:
	_plain_color = jacket_color
	_shirt_material = _material(jacket_color)
	var pants := Props.material("#46533b" if response_uniform=="military" else "#101113" if response_uniform=="swat_shield" else "#4a1416" if response_uniform=="swat_medic" else "#252a30" if response_uniform=="swat" else "#2a2520" if response_uniform=="fire" else "#25272a" if response_uniform=="mafia" else "#1a1d22" if response_uniform=="fbi" else "#0b0c0e" if response_uniform=="ghost" else "#223347" if police else "#355880")
	var seam := Props.material("#36465a" if police else "#6984a0")
	var leather := Props.material("#272727")
	var sole := Props.material("#252622" if police else "#d2c8a9")
	var skin := Props.material("#c98e69")
	var tactical := response_uniform.begins_with("swat") or response_uniform in ["military","ghost"]
	var uniformed := police or not response_uniform.is_empty()
	Fabric.tag(_shirt_material, Fabric.NYLON if tactical else Fabric.WOOL if uniformed and response_uniform!="mafia" else Fabric.COTTON)
	Fabric.tag(pants, Fabric.NYLON if tactical else Fabric.WOOL if uniformed else Fabric.DENIM)
	Fabric.tag(leather, Fabric.LEATHER)
	Fabric.tag(sole, Fabric.RUBBER)
	Fabric.tag(skin, Fabric.SKIN)
	_skin_material = skin
	_pants_material = pants
	_leather_material = leather
	_sole_material = sole
	_seam_material = seam
	_uniformed = uniformed
	_police_look = police and response_uniform.is_empty()
	_style = int(appearance.get("style",0))
	if not appearance.is_empty():
		skin.albedo_color = Profiles.color(appearance,"skin")
		if (not police and response_uniform.is_empty()) or response_uniform.begins_with("office_") or response_uniform=="kranich":
			pants.albedo_color = Profiles.color(appearance,"pants")
			leather.albedo_color = Profiles.color(appearance,"shoes")

	_bare = appearance.has("boxers") and not uniformed
	if _bare:
		# Spieler: Unter der Kleidung ist Haut, nur die Boxershorts bleiben immer.
		_plain_color = skin.albedo_color
		for cloth in [_shirt_material,pants,leather,sole]:
			cloth.albedo_color = skin.albedo_color
			Fabric.tag(cloth,Fabric.SKIN)

	var merchant: StringName = appearance.get("merchant",&"")
	if merchant!=&"":
		skin.albedo_color = Color(Merchants.face(appearance).skin)

	_hips = _pivot(self, Vector3(0, -0.02, 0))
	_torso = _pivot(_hips, Vector3.ZERO)
	Props.box(_hips, Vector3(0.34, 0.19, 0.24), Vector3(0, -0.012, 0), pants)
	Props.box(_torso, Vector3(0.44, 0.39, 0.255), Vector3(0, 0.23, 0), _shirt_material)
	Props.box(_torso, Vector3(0.113, 0.079, 0.119), Vector3(0, 0.425, 0), skin)
	_flowers = Props.pivot(_torso, Vector3.ZERO)
	Clothes.floral_print(_flowers, 0.131)
	_flowers.hide()
	_vest_root = Props.pivot(_torso, Vector3.ZERO)

	_head = _pivot(_torso, Vector3(0, 0.45, 0))
	_build_face(skin, police and not (response_uniform.begins_with("office_") or response_uniform=="kranich"),appearance)
	if not police:
		var style := int(appearance.get("style",0))
		if style==2:
			# NPCs: direkt am Rumpf, damit alles in dessen MultiMesh landet.
			_build_lapels(_torso if npc_render else null)
	if not appearance.is_empty():
		_torso.scale = Looks.TORSO[clampi(int(appearance.get("build",0)),0,5)]
	_mask = Props.box(_head,Vector3(0.246,0.091,0.086),Vector3(0,0.086,-0.099),Props.material("#25292d"))
	_mask.hide()
	_mask_design = Node3D.new()
	_mask.add_child(_mask_design)
	_glasses = Props.pivot(_head, Vector3(0, 0.190, -0.134))
	Clothes.glasses(_glasses)
	_glasses.hide()
	if response_uniform in ["swat","military"]:
		_build_helmet(response_uniform=="military")
		_set_tactical_vest(response_uniform=="military")
	elif response_uniform=="swat_shield":
		_build_riot_gear()
	elif response_uniform=="swat_medic":
		_build_medic_gear()
	elif response_uniform=="fire":
		_build_firefighter()
	elif response_uniform=="mafia":
		_build_mafia_mask()
	elif response_uniform=="fbi":
		_build_fbi()
	elif response_uniform=="ghost":
		_build_ghost()
	elif response_uniform in ["office_guard","office_supervisor","office_porter","kranich"]:
		_dress_uhrwerk(response_uniform)
	elif police:
		_build_uniform()

	for side in [-1.0, 1.0]:
		var arm := _pivot(_torso, Vector3(side * 0.275, 0.35, 0))
		arm.rotation.z = side * 0.08
		Props.box(arm, Vector3(0.138, 0.167, 0.146), Vector3(0, -0.060, 0), _shirt_material)
		Props.box(arm, Vector3(0.117, 0.092, 0.119), Vector3(0, -0.154, 0), skin)
		var elbow := _pivot(arm, Vector3(0, -0.191, 0))
		Props.box(elbow, Vector3(0.108, 0.209, 0.112), Vector3(0, -0.101, 0), _shirt_material if int(appearance.get("style",0))>0 else skin)
		Props.box(elbow, Vector3(0.115, 0.101, 0.123), Vector3(0, -0.226, -0.005), skin)
		if int(appearance.get("build",0))>2:
			var thick: float = Looks.ARMS[clampi(int(appearance.build),0,5)]
			arm.scale = Vector3(thick/_torso.scale.x,1.0/_torso.scale.y,thick/_torso.scale.z)
		_arms.append(arm)
		_forearms.append(elbow)

		var thigh := _pivot(_hips, Vector3(side * 0.09, -0.09, 0))
		Props.box(thigh, Vector3(0.15, 0.35, 0.19), Vector3(0, -0.17, 0), pants)
		Props.box(thigh, Vector3(0.007, 0.166, 0.011), Vector3(side * 0.075, -0.137, -0.024), seam)
		var shin := _pivot(thigh, Vector3(0, -0.34, 0))
		Props.box(shin, Vector3(0.125, 0.31, 0.16), Vector3(0, -0.145, 0), pants)
		Props.box(shin, Vector3(0.15, 0.113, 0.25), Vector3(0, -0.353, -0.05), leather)
		Props.box(shin, Vector3(0.152, 0.024, 0.252), Vector3(0, -0.409, -0.050), sole)
		_thighs.append(thigh)
		_shins.append(shin)

	if _bare:
		_boxers = Clothes.boxers(_hips,_thighs,int(appearance.boxers))
		_chest = Clothes.bare_chest(_torso,skin.albedo_color)
	# Erst jetzt: Die Streifen am Ärmel gehören zum Arm.
	if (police or not response_uniform.is_empty()) and appearance.has("detail_seed"):
		_uniform_variety(int(appearance.detail_seed), response_uniform if not response_uniform.is_empty() else "police")
	_held_pistol = Props.pivot(_forearms[1], Vector3(0.012, -0.240, -0.032))
	_held_pistol.rotation.x = -1.40
	_held_pistol.hide()
	_carry_anchor = Props.pivot(_forearms[1], Vector3(0, -0.235, -0.067))
	_carry_anchor.rotation.x = -1.03
	_service_anchor = _pivot(_forearms[1], Vector3(0, -0.23, -0.067))
	for anchor in [_held_pistol,_carry_anchor,_service_anchor]:
		anchor.set_meta("zeigt",true)
	if response_uniform=="kranich" and KranichRig.available():
		KranichRig.new().dress(self)
	if Looks.fancy(appearance) and not uniformed:
		Looks.dress(self,appearance,skin.albedo_color,_hair_material.albedo_color)
	# Fit custom clothes and hair before replacing the base meshes and batching.
	if appearance.has("women_style"):
		_style_woman(int(appearance.women_style))
	var dressed: bool = merchant!=&"" and MerchantRig.available()
	if dressed:
		MerchantRig.new().dress(self,merchant,appearance)
	elif not defer_texture:
		CrewBody.dress(self)
	if npc_render:
		Fabric.compact(self, null, _vest_root)
		var shadow := Props.box(self,Vector3(0.39,1.52,0.22),Vector3(0,-0.05,0),Props.material("#373e40"))
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif textured and not defer_texture:
		texture_up()


func _style_woman(variant: int) -> void:
	const Style := preload("res://bar_cast/cast_style.gd")
	var hair := _hair_material.albedo_color
	var gold := Color("#e7bb67")
	Style.female_body(self, _plain_color, _pants_material.albedo_color)
	match variant % 4:
		0: Style.long_hair(_head, hair, 0.43)
		1: Style.bun(_head, hair)
		2: Style.ponytail(_head, hair, gold)
		3: Style.braids(_head, hair, gold)
	if variant%4 != 0:
		for side in [-1,1]:
			Style.box(_head, Vector3(0.038,0.19,0.055), Vector3(side*0.121,0.164,-0.072), hair, Vector3(0,0,side*0.12))
	Style.earrings(_head, gold, 0.032)
	Style.friendly_face(_head, ["#674331","#547b83","#647346","#754a32"][variant%4], hair, "#9d3950", false)


func _tick_face(delta: float) -> void:
	if not is_instance_valid(face) or not face.visible:
		return
	face.set_mood(expression if expression!=&"" else (&"angry" if _aim_weight>0.6 else &"neutral"))
	face.tick(delta)


func set_masked(masked: bool) -> void:
	_mask_equipped = masked
	_mask.visible = masked


## Kantiger Gefechtshelm statt Kugel: abgestufte Schale, Schirm, Seiten- und Nackenschutz, Kinnriemen.
## Militär: Tarnbezug mit Flecken und Helmband. SWAT: schwarz mit Visier.
func _build_helmet(military: bool) -> void:
	var shell := Props.material("#4a563c" if military else "#1f2327")
	var dark := Props.material("#343d2b" if military else "#15181b")
	var strap := Props.material("#262b22" if military else "#101214")
	var helmet := Props.pivot(_head, Vector3.ZERO)
	helmet.name = "Helmet"
	Props.box(helmet, Vector3(0.22, 0.030, 0.23), Vector3(0, 0.322, 0.008), shell)
	Props.box(helmet, Vector3(0.27, 0.045, 0.28), Vector3(0, 0.294, 0.008), shell)
	Props.box(helmet, Vector3(0.292, 0.050, 0.300), Vector3(0, 0.250, 0.008), shell)
	var brim := Props.box(helmet, Vector3(0.262, 0.016, 0.045), Vector3(0, 0.222, -0.148), shell)
	brim.rotation.x = 0.18
	for side in [-1.0, 1.0]:
		Props.box(helmet, Vector3(0.024, 0.085, 0.215), Vector3(side*0.150, 0.198, 0.030), shell)
		Props.box(helmet, Vector3(0.010, 0.120, 0.014), Vector3(side*0.124, 0.128, -0.040), strap)
	Props.box(helmet, Vector3(0.276, 0.085, 0.024), Vector3(0, 0.196, 0.152), shell)
	Props.box(helmet, Vector3(0.296, 0.014, 0.304), Vector3(0, 0.262, 0.008), strap)
	if military:
		var light := Props.material("#6b7652")
		var brown := Props.material("#5c4a32")
		for spot in [[Vector3(0.07, 0.30, -0.12), light], [Vector3(-0.09, 0.27, -0.13), brown], [Vector3(0.13, 0.25, 0.06), dark],
				[Vector3(-0.12, 0.30, 0.07), light], [Vector3(0.02, 0.33, 0.05), brown], [Vector3(-0.05, 0.25, 0.15), dark]]:
			var at: Vector3 = spot[0]
			var size := Vector3(0.05, 0.022, 0.006)
			if absf(at.x)>0.11:
				size = Vector3(0.006, 0.022, 0.05)
				at.x = signf(at.x)*0.147
			elif at.z>0.1:
				at.z = 0.157
			elif at.z<-0.1:
				at.z = -0.143
			else:
				size = Vector3(0.05, 0.006, 0.05)
				at.y = 0.338
			Props.box(helmet, size, at, spot[1])
	else:
		var visor := Props.material("#2c3a44", 0.6, 0.15)
		Props.box(helmet, Vector3(0.25, 0.034, 0.012), Vector3(0, 0.236, -0.158), visor)


## Schildträger: komplett schwarze Panzerung, Helm mit geschlossenem, schwarz verspiegeltem Visier.
func _build_riot_gear() -> void:
	var shell := Props.material("#0b0c0e", 0.35, 0.35)
	var visor := Props.material("#020304", 0.95, 0.04)
	var rim := Props.material("#1a1c1f", 0.4, 0.45)
	var helmet := Props.pivot(_head, Vector3.ZERO)
	helmet.name = "Helmet"
	Props.box(helmet, Vector3(0.23, 0.032, 0.24), Vector3(0, 0.324, 0.008), shell)
	Props.box(helmet, Vector3(0.28, 0.05, 0.29), Vector3(0, 0.294, 0.008), shell)
	Props.box(helmet, Vector3(0.30, 0.06, 0.31), Vector3(0, 0.248, 0.010), shell)
	for side in [-1.0, 1.0]:
		Props.box(helmet, Vector3(0.026, 0.20, 0.24), Vector3(side*0.152, 0.15, 0.03), shell)
		Props.box(helmet, Vector3(0.03, 0.03, 0.03), Vector3(side*0.158, 0.21, -0.11), rim)
	Props.box(helmet, Vector3(0.29, 0.20, 0.03), Vector3(0, 0.15, 0.155), shell)
	# Visier: deckt das ganze Gesicht, leicht nach vorn gewölbt (zwei Stufen), mit Rahmen.
	Props.box(helmet, Vector3(0.27, 0.205, 0.014), Vector3(0, 0.135, -0.155), visor)
	Props.box(helmet, Vector3(0.20, 0.15, 0.010), Vector3(0, 0.13, -0.166), visor)
	# Spiegelung im schwarzen Glas.
	var glint := Props.material("#3b4a5a", 0.95, 0.02)
	Props.box(helmet, Vector3(0.14, 0.014, 0.004), Vector3(0.03, 0.19, -0.172), glint).rotation.z = -0.25
	Props.box(helmet, Vector3(0.05, 0.010, 0.004), Vector3(-0.07, 0.10, -0.172), glint).rotation.z = -0.25
	Props.box(helmet, Vector3(0.29, 0.022, 0.03), Vector3(0, 0.243, -0.152), rim)
	Props.box(helmet, Vector3(0.24, 0.05, 0.05), Vector3(0, 0.035, -0.125), shell)
	_set_tactical_vest(false)
	for child in _vest_root.get_children():
		(child as MeshInstance3D).material_override = shell if child.mesh.size.x>0.3 else rim
	var pad := Props.material("#141518", 0.3, 0.5)
	Props.box(_torso, Vector3(0.50, 0.10, 0.28), Vector3(0, 0.40, 0), pad)


## Feuerwehr: breiter Helm mit Nackenschutz und Schild, schwere Jacke mit Leuchtstreifen, Atemschutzflasche, Handschuhe.
func _build_firefighter() -> void:
	var shell := Props.material("#c42a20", 0.1, 0.35)
	var gold := Props.material("#d8b24a", 0.6, 0.3)
	var coat := Props.material("#2c2a26", 0.0, 0.9)
	var glow := Props.material("#dfee4a", 0.0, 0.5)
	var silver := Props.material("#dfe3e2", 0.2, 0.4)
	var tank := Props.material("#e0b63a", 0.3, 0.4)
	var helmet := Props.pivot(_head, Vector3.ZERO)
	helmet.name = "Helmet"
	Props.box(helmet, Vector3(0.20, 0.035, 0.24), Vector3(0, 0.340, 0.005), shell)
	Props.box(helmet, Vector3(0.27, 0.075, 0.30), Vector3(0, 0.290, 0.005), shell)
	Props.box(helmet, Vector3(0.38, 0.022, 0.40), Vector3(0, 0.246, 0.020), shell)
	Props.box(helmet, Vector3(0.30, 0.10, 0.04), Vector3(0, 0.205, 0.200), shell).rotation.x = 0.35
	Props.box(helmet, Vector3(0.035, 0.030, 0.30), Vector3(0, 0.366, 0.005), gold)
	Props.box(helmet, Vector3(0.10, 0.12, 0.014), Vector3(0, 0.312, -0.160), gold)
	Props.box(helmet, Vector3(0.276, 0.016, 0.306), Vector3(0, 0.266, 0.005), glow)
	Props.box(_torso, Vector3(0.50, 0.43, 0.29), Vector3(0, 0.235, 0), coat)
	for y: float in [0.10, 0.27]:
		Props.box(_torso, Vector3(0.506, 0.045, 0.296), Vector3(0, y, 0), glow)
		Props.box(_torso, Vector3(0.510, 0.015, 0.300), Vector3(0, y, 0), silver)
	Props.box(_torso, Vector3(0.035, 0.40, 0.012), Vector3(0, 0.24, -0.149), silver)
	Props.cylinder(_torso, 0.075, 0.36, Vector3(0, 0.26, 0.215), tank)
	Props.box(_torso, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.47, 0.215), silver)
	for side in [-1.0, 1.0]:
		Props.box(_torso, Vector3(0.045, 0.40, 0.012), Vector3(side*0.15, 0.27, -0.150), Props.material("#15171a"))


## Sanitäter: rote Jacke und Weste, weiße Kreuze vorn, hinten und am Helm, rote Helmschale.
func _build_medic_gear() -> void:
	_build_helmet(false)
	var red := Props.material("#b3201f", 0.1, 0.5)
	var white := Props.material("#f4f1ea")
	var helmet := _head.get_node("Helmet")
	for mesh in helmet.get_children():
		if mesh is MeshInstance3D and (mesh.mesh as BoxMesh).size.x>0.2:
			mesh.material_override = red
	for z in [-0.158, 0.164]:
		Props.box(helmet, Vector3(0.075, 0.022, 0.006), Vector3(0, 0.285, z), white)
		Props.box(helmet, Vector3(0.022, 0.075, 0.006), Vector3(0, 0.285, z), white)
	Props.box(_vest_root, Vector3(0.40, 0.31, 0.30), Vector3(0, 0.223, 0), red)
	for z in [-0.153, 0.153]:
		Props.box(_vest_root, Vector3(0.15, 0.15, 0.006), Vector3(0, 0.25, z), white)
		Props.box(_vest_root, Vector3(0.10, 0.03, 0.008), Vector3(0, 0.25, z), red)
		Props.box(_vest_root, Vector3(0.03, 0.10, 0.008), Vector3(0, 0.25, z), red)
	for side in [-1.0, 1.0]:
		Props.box(_vest_root, Vector3(0.07, 0.12, 0.12), Vector3(side*0.21, 0.08, 0.02), Props.material("#7a1514"))
	var bag := Props.material("#8e1d1d")
	Props.box(_vest_root, Vector3(0.26, 0.20, 0.10), Vector3(0, 0.18, 0.20), bag)
	Props.box(_vest_root, Vector3(0.07, 0.02, 0.006), Vector3(0, 0.20, 0.252), white)
	Props.box(_vest_root, Vector3(0.02, 0.07, 0.006), Vector3(0, 0.20, 0.252), white)


func _set_tactical_vest(military: bool) -> void:
	var armor := Props.material("#485641" if military else "#252b30")
	var strap := Props.material("#30392d" if military else "#42474d")
	Props.box(_vest_root,Vector3(0.39,0.31,0.295),Vector3(0,0.223,0),armor)
	for side in [-1,1]:
		Props.box(_vest_root,Vector3(0.065,0.39,0.037),Vector3(side*0.11,0.23,-0.148),strap)
		Props.box(_vest_root,Vector3(0.096,0.105,0.067),Vector3(side*0.107,0.15,-0.17),strap)


func _build_face(skin: StandardMaterial3D, police: bool, appearance: Dictionary) -> void:
	var hair: StandardMaterial3D = Fabric.tag(Props.material("#392a24"), Fabric.HAIR)
	_hair_material = hair
	var cream := Props.material("#f3deca")
	var iris := Props.material("#493529", 0.05)
	var lips := Props.material("#844e43")
	var warm_skin: StandardMaterial3D = Fabric.tag(Props.material("#b87656"), Fabric.SKIN)
	if not appearance.is_empty():
		hair.albedo_color = Profiles.color(appearance,"hair")
		iris.albedo_color = Profiles.color(appearance,"eyes")
		warm_skin.albedo_color = skin.albedo_color.darkened(0.13)
		if appearance.has("merchant"):
			var who: Dictionary = Merchants.face(appearance)
			hair.albedo_color = Color(who.hair)
			iris.albedo_color = Color(who.eyes)
		_head.scale = Looks.HEAD_SCALE[clampi(int(appearance.get("face",0)),0,5)]
		if int(appearance.get("build",0))>2:
			_head.scale /= _torso.scale
	Props.box(_head, Vector3(0.237, 0.232, 0.219), Vector3(0, 0.156, 0), skin)
	Props.box(_head, Vector3(0.173, 0.059, 0.185), Vector3(0, 0.052, -0.020), skin)
	for side in [-1, 1]:
		Props.box(_head, Vector3(0.027, 0.058, 0.047), Vector3(side * 0.122, 0.147, 0.011), warm_skin)
		Props.box(_head, Vector3(0.044, 0.019, 0.006), Vector3(side * 0.051, 0.178, -0.113), cream)
		Props.box(_head, Vector3(0.016, 0.019, 0.007), Vector3(side * 0.050, 0.178, -0.117), iris)
		var brow := Props.box(_head, Vector3(0.049, 0.009, 0.009), Vector3(side * 0.051, 0.201, -0.114), hair)
		brow.rotation.z = side * -0.09
	Props.box(_head, Vector3(0.037, 0.041, 0.036), Vector3(0, 0.143, -0.124), skin)
	Props.box(_head, Vector3(0.061, 0.008, 0.007), Vector3(0, 0.091, -0.114), lips)
	face = Face.new()
	face.setup(_head, skin.albedo_color, hair.albedo_color, int(appearance.get("detail_seed", 1 if appearance.has("beard") else -1)), Looks.detail(appearance) if appearance.has("beard") else appearance.get("face_detail", {}))
	if int(appearance.get("cut",0))>2:
		# Frisur aus dem Baukasten, siehe unten in build().
		return
	if not police and int(appearance.get("cut",0))!=2:
		Props.box(_head, Vector3(0.244, 0.063, 0.246), Vector3(0, 0.257, 0.004), hair)
		if int(appearance.get("cut",0))==1:
			return
		Props.box(_head, Vector3(0.227, 0.043, 0.196), Vector3(0.005, 0.292, 0.019), hair)
		Props.box(_head, Vector3(0.071, 0.049, 0.023), Vector3(0.073, 0.238, -0.111), hair)
	Props.box(_head, Vector3(0.238, 0.084, 0.032), Vector3(0, 0.211, 0.103), hair)


func dress_dealer(style: int) -> void:
	var outfit := Props.pivot(_torso,Vector3.ZERO)
	outfit.name = "DealerOutfit"
	var headwear := Props.pivot(_head,Vector3.ZERO)
	headwear.name = "DealerHeadwear"
	var fabric := _material(_plain_color.darkened(0.18))
	var seam := _material(_plain_color.lightened(0.17))
	var trim := Props.material("#262627")
	match style:
		0:
			# The hood wraps around the sides and back and leaves the face open.
			Props.ellipsoid(headwear,Vector3(0.167,0.154,0.087),Vector3(0,0.169,0.067),fabric)
			Props.ellipsoid(headwear,Vector3(0.172,0.064,0.140),Vector3(0,0.285,0.015),fabric)
			for side in [-1,1]:
				var hood := Props.ellipsoid(headwear,Vector3(0.049,0.128,0.125),Vector3(side*0.135,0.159,0.007),fabric)
				hood.rotation.z = side*0.13
				var binding := Props.box(headwear,Vector3(0.026,0.173,0.025),Vector3(side*0.126,0.160,-0.109),seam)
				binding.rotation.z = side*0.15
				Props.box(outfit,Vector3(0.012,0.115,0.011),Vector3(side*0.057,0.338,-0.135),seam)
			Props.box(outfit,Vector3(0.215,0.086,0.027),Vector3(0,0.133,-0.135),fabric)
		1:
			var bill := Props.ellipsoid(headwear,Vector3(0.129,0.016,0.104),Vector3(0,0.251,-0.142),fabric)
			bill.rotation.x = 0.12
			Props.ellipsoid(headwear,Vector3(0.134,0.078,0.127),Vector3(0,0.268,0.003),fabric)
			Props.box(headwear,Vector3(0.053,0.027,0.010),Vector3(0.021,0.277,-0.121),Props.material("#d2b579"))
			Props.box(outfit,Vector3(0.018,0.34,0.016),Vector3(0,0.226,-0.133),trim)
			for side in [-1,1]:
				var pocket := Props.box(outfit,Vector3(0.074,0.021,0.016),Vector3(side*0.125,0.151,-0.133),seam)
				pocket.rotation.z = side*0.40
		2:
			Props.ellipsoid(headwear,Vector3(0.139,0.106,0.128),Vector3(0,0.266,0.006),trim)
			Props.box(headwear,Vector3(0.259,0.048,0.237),Vector3(0,0.236,0.003),fabric)
			for stripe in range(-3,4):
				Props.box(headwear,Vector3(0.007,0.035,0.009),Vector3(stripe*0.032,0.237,-0.119),seam)
			for band in 4:
				Props.box(outfit,Vector3(0.408,0.056,0.017),Vector3(0,0.108+band*0.077,-0.133),seam)
			_glasses.show()
		3:
			var collar := Props.box(outfit,Vector3(0.24,0.10,0.058),Vector3(0,0.371,0.098),fabric)
			collar.rotation.x = -0.21
			var strap := Props.box(outfit,Vector3(0.049,0.423,0.023),Vector3(0.017,0.211,-0.138),trim)
			strap.rotation.z = -0.69
			Props.box(outfit,Vector3(0.165,0.108,0.085),Vector3(-0.109,0.109,-0.183),trim)
			Props.box(outfit,Vector3(0.114,0.009,0.012),Vector3(-0.109,0.136,-0.227),seam)


func _build_mafia_mask() -> void:
	var cloth := Props.material("#1d1c20")
	var balaclava := Props.pivot(_head,Vector3.ZERO)
	balaclava.name = "Balaclava"
	Props.box(balaclava,Vector3(0.241,0.117,0.028),Vector3(0,0.104,-0.116),cloth)
	Props.box(balaclava,Vector3(0.246,0.061,0.241),Vector3(0,0.244,0.004),cloth)
	Props.ellipsoid(balaclava,Vector3(0.122,0.051,0.114),Vector3(0,0.258,0.006),cloth)
	Props.box(balaclava,Vector3(0.245,0.204,0.034),Vector3(0,0.156,0.112),cloth)
	for side in [-1,1]:
		Props.box(balaclava,Vector3(0.034,0.193,0.216),Vector3(side*0.112,0.150,0.012),cloth)


## Zufällige Uniform-Details aus dem Seed: Dienstgrad, Namensschild, Brille, Tarnfarbe, Schutzbrille.
## Die Uniform selbst (Farben, Mütze, Helm, Weste) bleibt immer gleich.
func _uniform_variety(seed_value: int, kind: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value*31+5
	var gold := Props.material("#d7b25e", 0.6)
	var olive := Props.material("#2f3a28")
	var rank := random.randi_range(0, 3)
	if kind in ["police", "military"] and rank>0:
		for arm_side in [-1.0, 1.0]:
			for i in rank:
				var stripe := Props.box(_arms[0 if arm_side<0.0 else 1], Vector3(0.012, 0.010, 0.11), Vector3(arm_side*0.336, 0.30-i*0.018, 0)-_arms[0 if arm_side<0.0 else 1].position, gold if kind=="police" else Props.material("#c9b98a"))
				stripe.rotation.z = arm_side*0.35
	if kind!="mafia":
		var tag := Props.box(_torso, Vector3(0.062, 0.016, 0.006), Vector3(0.098, 0.336, -0.130), Props.material("#e8e2d0" if kind=="police" else "#3a4630"))
		tag.rotation.z = 0.0
	match kind:
		"police":
			if random.randf()<0.18:
				var shades := Props.material("#151719", 0.4)
				for side in [-1.0, 1.0]:
					Props.box(_head, Vector3(0.055, 0.03, 0.008), Vector3(side*0.051, 0.180, -0.1235), shades)
				Props.box(_head, Vector3(0.16, 0.008, 0.008), Vector3(0, 0.196, -0.1235), shades)
		"military":
			if random.randf()<0.35:
				for side in [-1.0, 1.0]:
					Props.box(_head, Vector3(0.05, 0.009, 0.003), Vector3(side*0.058, 0.157, -0.1122), olive)
			if random.randf()<0.4:
				var strap := Props.material("#1f241c")
				Props.box(_head, Vector3(0.22, 0.040, 0.03), Vector3(0, 0.280, -0.150), strap)
				for side in [-1.0, 1.0]:
					Props.box(_head, Vector3(0.07, 0.030, 0.012), Vector3(side*0.050, 0.280, -0.167), Props.material("#7a8a6a", 0.5))
		"swat":
			if random.randf()<0.5:
				Props.box(_head, Vector3(0.22, 0.03, 0.018), Vector3(0, 0.300, -0.140), Props.material("#121416"))


## Windjacke mit gelber Schrift, Kappe, Weste und Funkkabel.
func _build_fbi() -> void:
	var navy := Props.material("#141d2b")
	var gold := Props.material("#f2c21c")
	var black := Props.material("#0f1114")
	Props.box(_torso,Vector3(0.40,0.27,0.022),Vector3(0,0.22,-0.137),black)
	for side: float in [-1.0,1.0]:
		Props.box(_torso,Vector3(0.11,0.075,0.03),Vector3(side*0.12,0.12,-0.155),black)
	_letters("FBI",_torso,Vector3(0,0.30,-0.150),0.013,gold,1.0)
	_letters("FBI",_torso,Vector3(0,0.28,0.132),0.030,gold,-1.0)
	var cap := Props.pivot(_head,Vector3.ZERO)
	Props.box(cap,Vector3(0.252,0.075,0.246),Vector3(0,0.292,0.004),navy)
	Props.box(cap,Vector3(0.200,0.014,0.105),Vector3(0,0.264,-0.160),navy)
	_letters("FBI",cap,Vector3(0,0.300,-0.122),0.009,gold,1.0)
	for side: float in [-1.0,1.0]:
		Props.box(_head,Vector3(0.056,0.032,0.009),Vector3(side*0.052,0.180,-0.1235),black)
	Props.box(_head,Vector3(0.016,0.085,0.016),Vector3(0.124,0.090,0.020),Props.material("#d8d2c4"))
	Props.box(_hips,Vector3(0.355,0.040,0.250),Vector3(0,0.030,0),black)
	Props.box(_hips,Vector3(0.050,0.056,0.012),Vector3(-0.100,0.010,-0.130),gold)


## Schatten des FBI: Sturmhaube, Nachtsichtgerät mit vier Rohren, schmale Weste, alles schwarz (county_fbi.gd).
func _build_ghost() -> void:
	var black := Props.material("#0d0e10")
	var cloth := Props.material("#141518")
	var steel := Props.material("#24272b",0.4)
	var glow := Props.material("#5dff8a")
	glow.emission_enabled = true
	glow.emission = Color("#38ff70")
	glow.emission_energy_multiplier = 1.4
	Props.box(_head,Vector3(0.250,0.118,0.246),Vector3(0,0.066,0.002),cloth)
	Props.box(_head,Vector3(0.252,0.110,0.250),Vector3(0,0.264,0.004),cloth)
	Props.box(_head,Vector3(0.250,0.150,0.120),Vector3(0,0.170,0.066),cloth)
	Props.box(_head,Vector3(0.262,0.030,0.258),Vector3(0,0.236,0.003),steel)
	Props.box(_head,Vector3(0.060,0.050,0.050),Vector3(0,0.236,-0.145),steel)
	Props.box(_head,Vector3(0.205,0.052,0.036),Vector3(0,0.180,-0.146),steel)
	for x: float in [-0.080,-0.029,0.029,0.080]:
		Props.box(_head,Vector3(0.042,0.044,0.070),Vector3(x,0.180,-0.186),black)
		Props.box(_head,Vector3(0.030,0.032,0.006),Vector3(x,0.180,-0.223),glow)
	Props.box(_torso,Vector3(0.452,0.300,0.030),Vector3(0,0.24,-0.140),black)
	Props.box(_torso,Vector3(0.452,0.300,0.030),Vector3(0,0.24,0.140),black)
	for x: float in [-0.13,0.0,0.13]:
		Props.box(_torso,Vector3(0.095,0.090,0.034),Vector3(x,0.155,-0.168),cloth)
	Props.box(_torso,Vector3(0.050,0.110,0.040),Vector3(0.150,0.320,-0.160),steel)
	for side: float in [-1.0,1.0]:
		Props.box(_torso,Vector3(0.070,0.030,0.290),Vector3(side*0.140,0.420,0),black)
	Props.box(_hips,Vector3(0.360,0.048,0.256),Vector3(0,0.032,0),steel)
	Props.box(_hips,Vector3(0.036,0.150,0.090),Vector3(0.188,-0.075,0.010),black)


## Blockbuchstaben, 3 x 5 Kästchen. facing 1: nach vorn lesbar, -1: auf dem Rücken.
func _letters(word: String, parent: Node3D, at: Vector3, size: float, paint: Material, facing: float) -> void:
	const GLYPHS := {"F":["111","100","110","100","100"],"B":["110","101","110","101","110"],"I":["111","010","010","010","111"]}
	for index in word.length():
		var rows: Array = GLYPHS[word[index]]
		for y in 5:
			for x in 3:
				if rows[y][x]=="1":
					var across := (index*4+x-(word.length()*4-2)*0.5)*size
					Props.box(parent,Vector3(size*1.02,size*1.02,0.006),at+Vector3(-across*facing,(2-y)*size,0),paint)


func _build_uniform() -> void:
	var navy := Props.material("#202c3a")
	var badge := Props.material("#e6bc72", 0.55)
	Props.box(_hips, Vector3(0.345, 0.041, 0.24), Vector3(0, 0.005, 0), navy)
	# Schlagstock am Gürtel
	Props.box(_hips, Vector3(0.030, 0.300, 0.030), Vector3(-0.185, -0.130, 0.030), Props.material("#15171a"))
	var chest_badge := Props.box(_torso, Vector3(0.045, 0.056, 0.010), Vector3(-0.102, 0.312, -0.117), badge)
	chest_badge.rotation.z = PI * 0.25
	var cap := Props.pivot(_head, Vector3.ZERO)
	cap.name = "PoliceCap"
	var band := Props.material("#172331")
	Props.box(cap, Vector3(0.265, 0.048, 0.247), Vector3(0, 0.268, 0.003), band)
	Props.taper(cap, 0.168, 0.145, 0.066, 0.92, Vector3(0, 0.306, 0.006), navy)
	var brim := Props.ellipsoid(cap, Vector3(0.127, 0.012, 0.073), Vector3(0, 0.261, -0.121), band)
	brim.rotation.x = 0.06
	Props.box(cap, Vector3(0.041, 0.033, 0.010), Vector3(0, 0.306, -0.140), badge)


func _dress_uhrwerk(role: String) -> void:
	var textile := Props.material("#2c3342" if role!="office_porter" else "#5d5851")
	var leather := Props.material("#221e1d")
	var brass := Props.material("#b08a3e",0.76,0.28)
	var red := Props.material("#742b32")
	if role=="kranich":
		Props.box(_torso,Vector3(0.268,0.333,0.022),Vector3(0,0.215,-0.139),red)
		var monocle := Props.cylinder(_head,0.036,0.011,Vector3(-0.051,0.178,-0.124),brass)
		monocle.rotation.x = PI*0.5
		Props.box(_head,Vector3(0.009,0.075,0.014),Vector3(-0.064,0.118,-0.132),brass)
		Props.box(_torso,Vector3(0.205,0.39,0.245),Vector3(-0.102,-0.12,0.030),textile)
		Props.box(_torso,Vector3(0.205,0.39,0.245),Vector3(0.102,-0.12,0.030),textile)
		return
	Props.ellipsoid(_head,Vector3(0.146,0.064,0.133),Vector3(0,0.297,0.007),textile)
	Props.box(_head,Vector3(0.257,0.030,0.235),Vector3(0,0.284,0.006),red)
	Props.ellipsoid(_head,Vector3(0.120,0.022,0.104),Vector3(0,0.257,-0.147),leather)
	Props.box(_torso,Vector3(0.444,0.056,0.259),Vector3(0,0.08,-0.002),leather)
	for y in [0.147,0.209,0.272,0.34]:
		Props.ellipsoid(_torso,Vector3(0.013,0.013,0.008),Vector3(0,y,-0.136),brass)
	if role=="office_supervisor":
		Props.box(_torso,Vector3(0.136,0.039,0.196),Vector3(-0.169,0.430,0),brass)
		Props.box(_torso,Vector3(0.038,0.062,0.014),Vector3(0.072,0.28,-0.14),red)


func _build_lapels(parent: Node3D = null) -> void:
	if parent==null:
		_lapels = Props.pivot(_torso,Vector3.ZERO)
		parent = _lapels
	var lapel := _material(_shirt_material.albedo_color.darkened(0.25))
	Props.box(parent,Vector3(0.10,0.12,0.012),Vector3(0,0.35,-0.133),Props.material("#ebe6de"))
	for side in [-1,1]:
		var edge := Props.box(parent,Vector3(0.04,0.16,0.014),Vector3(side*0.063,0.32,-0.14),lapel)
		edge.rotation.z = side*0.30
		edge.set_meta("lapel",lapel)


## Ärmel, Kragen, Revers und Handschuhe passend zur Kleidung.
func _dress_cut(outfit: Dictionary) -> void:
	var cut := Outfits.cut(outfit,_style)
	var suit := cut==&"suit"
	if not npc_render and not defer_texture:
		if suit and not is_instance_valid(_lapels):
			_build_lapels()
		if is_instance_valid(_lapels):
			_lapels.visible = suit
			for part in _lapels.get_children():
				if part.has_meta("lapel"):
					var cloth: StandardMaterial3D = part.get_meta("lapel")
					cloth.albedo_color = _shirt_material.albedo_color.darkened(0.25)
					Fabric.sync(cloth)
	CrewBody.torso_cut(self,cut in [&"suit",&"shirt"])
	var gloves := Outfits.item(outfit.get(&"gloves",&""))
	if not gloves.is_empty():
		_glove_material = _material(Outfits.color(outfit[&"gloves"],_dyes))
		Fabric.tag(_glove_material,Fabric.KNIT if outfit[&"gloves"]==&"knit_gloves" else Fabric.NYLON if outfit[&"gloves"]==&"tactical_gloves" else Fabric.LEATHER)
	CrewBody.sleeves(self,cut!=&"tee",suit,not gloves.is_empty())


## Blut am Körper mehren; negativ: abwaschen.
var soaked := 0.0


func stain(amount: float) -> void:
	soaked = 0.0 if amount<0.0 else minf(0.62,maxf(0.16,soaked)+amount)
	for key in ["crew_body","crew_body_female"]:
		if amount<0.0:
			wipe_face()
		if has_meta(key):
			var surface: ShaderMaterial = get_meta(key)
			var now: Variant = surface.get_shader_parameter("blood")
			surface.set_shader_parameter("blood",0.0 if amount<0.0 else minf(0.62,maxf(0.16,float(now) if now!=null else 0.0)+amount))


## Spuren einer Schlägerei im Gesicht und an den Fäusten, je 0 bis 1.
var gash := 0.0
var bruise := 0.0
var bloody_fists := 0.0


## Mehr Blut und blaue Flecken; Werte über dem bisherigen Stand zählen.
func batter(blood: float, bruised := 0.0, fists := 0.0) -> void:
	var before := Vector3(gash,bruise,bloody_fists)
	gash = clampf(maxf(gash,blood),0.0,1.0)
	bruise = clampf(maxf(bruise,bruised),0.0,1.0)
	bloody_fists = clampf(maxf(bloody_fists,fists),0.0,1.0)
	if before!=Vector3(gash,bruise,bloody_fists):
		_show_marks()


## Blut ab, blaue Flecken bleiben, wenn heal nicht gesetzt ist.
func wipe_face(heal := true) -> void:
	if gash+bloody_fists+(bruise if heal else 0.0)<=0.0:
		return
	gash = 0.0
	bloody_fists = 0.0
	if heal:
		bruise = 0.0
	_show_marks()


func _show_marks() -> void:
	if sculpted:
		return
	Marks.face(_head,gash,bruise)
	for i in 2:
		Marks.knuckles(_forearms[i],bloody_fists,Vector3(0,-0.262,-0.030),Vector3(0.100,0.050,0.115),3+i)


var _dyes := {}
var _base_pants := Color.WHITE
var _base_shoes := Color.WHITE
var _base_sole := Color.WHITE
var _hat_root: Node3D
var _watch_root: Node3D
var _shirt_extras: Array[Node] = []
var _pants_extras: Array[Node] = []
## Spieler ohne Grundkleidung: Haut und Boxershorts, siehe build().
var _bare := false
var _boxers: Array[Node] = []
var _chest: Node3D


## dyes: umgefärbte Stücke {Stück: Farbe}.
func set_outfit(outfit: Dictionary, dyes: Variant = null) -> void:
	var fresh: bool = dyes!=null and dyes!=_dyes
	if dyes!=null:
		_dyes = dyes.duplicate()
	if outfit == _outfit and not fresh:
		return
	if fresh:
		_outfit = {}
	var hawaiian: bool = outfit.get(&"shirt") == &"hawaiian_shirt"
	_flowers.visible = hawaiian
	_shirt_material.albedo_color = Color(Clothes.HAWAII) if hawaiian else Outfits.color(outfit.get(&"shirt",&""),_dyes,_plain_color)
	if _bare:
		_chest.visible = outfit.get(&"shirt",&"")==&""
		Fabric.tag(_shirt_material,Fabric.SKIN if outfit.get(&"shirt",&"")==&"" else Fabric.COTTON)
	Fabric.sync(_shirt_material)
	var specs: StringName = outfit.get(&"eyewear",&"")
	if specs!=&"" and specs!=_outfit.get(&"eyewear",&""):
		Clothes.glasses(_glasses,specs,_dyes)
	_glasses.visible = specs!=&""
	if outfit.get(&"shirt",&"")!=_outfit.get(&"shirt",&""):
		for part in _shirt_extras:
			if is_instance_valid(part):
				part.queue_free()
		_shirt_extras = Clothes.shirt_extra(_torso,_arms,outfit.get(&"shirt",&""),_dyes,_forearms,_skin_material)
	if outfit.get(&"pants",&"")!=_outfit.get(&"pants",&""):
		for part in _pants_extras:
			if is_instance_valid(part):
				part.queue_free()
		_pants_extras = Clothes.pants_extra(_thighs,_shins,outfit.get(&"pants",&""),_dyes,_skin_material)
	_dress_legs(outfit)
	var hat: StringName = outfit.get(&"headwear",&"")
	if hat!=_outfit.get(&"headwear",&""):
		if is_instance_valid(_hat_root):
			_hat_root.queue_free()
			_hat_root = null
		if Outfits.item(hat).has("form"):
			_hat_root = Props.pivot(_head,Vector3.ZERO)
			Clothes.hat(_hat_root,hat,_dyes)
	Looks.cover(self,Outfits.item(hat).has("form") or hat==&"vespers_hat",outfit.get(&"shirt",&"")!=&"" or not _bare,Outfits.cut(outfit,_style)!=&"tee")
	var clock: StringName = outfit.get(&"watch",&"")
	if clock!=_outfit.get(&"watch",&""):
		if is_instance_valid(_watch_root):
			_watch_root.queue_free()
			_watch_root = null
		if clock!=&"":
			# Linkes Handgelenk, Zifferblatt nach außen.
			_watch_root = Props.pivot(_forearms[0],Vector3(0,-0.150,0))
			_watch_root.basis = Basis(Vector3.FORWARD,Vector3.LEFT,Vector3.UP)
			Clothes.watch(_watch_root,clock,_dyes,Vector2(0.128,0.128))
	if not _uniformed:
		_dress_cut(outfit)
	var vest: StringName = outfit.get(&"vest", &"")
	if vest != _outfit.get(&"vest", &""):
		if is_instance_valid(_vest_mesh):
			_vest_root.remove_child(_vest_mesh)
			_vest_mesh.queue_free()
			_vest_mesh = null
		if Outfits.item(vest).get("slot") == &"vest":
			_vest_mesh = Props.pivot(_vest_root, Vector3.ZERO)
			Clothes.vest(_vest_mesh, vest, _dyes)
	var top_hat: bool = outfit.get(&"headwear",&"")==&"vespers_hat"
	if top_hat and not is_instance_valid(_heist_hat):
		_heist_hat = Props.pivot(_head,Vector3(0,0.275,0.016))
		var fabric := Props.material("#20191e")
		Props.cylinder(_heist_hat,0.18,0.032,Vector3.UP*0.046,fabric)
		Props.taper(_heist_hat,0.128,0.119,0.244,1.0,Vector3.UP*0.17,fabric)
		Props.cylinder(_heist_hat,0.126,0.038,Vector3.UP*0.085,Props.material("#542b36"))
	if is_instance_valid(_heist_hat):
		_heist_hat.visible = top_hat
	if outfit.get(&"mask",&"") != _outfit.get(&"mask",&""):
		_mask.material_override = Clothes.mask(_mask_design,outfit.get(&"mask",&""),_dyes)
	_outfit = outfit.duplicate()
	if textured and not npc_render:
		texture_up()
	elif has_meta("crew_body"):
		CrewBody.refresh(self)
	if not npc_render:
		Coat.apply(self,_outfit,_dyes)


var _dressed := {}

## Bis auf die Boxershorts ausziehen oder wieder anziehen (resting.gd). Darunter ist Haut in der eigenen Farbe.
func undress(bare: bool) -> void:
	if bare==(not _dressed.is_empty()):
		return
	if not bare:
		for material: StandardMaterial3D in _dressed.colors:
			material.albedo_color = _dressed.colors[material][0]
			Fabric.tag(material,_dressed.colors[material][1])
		for part in _dressed.shorts:
			part.queue_free()
		var clothes: Dictionary = _dressed.outfit
		_dressed = {}
		_outfit = {}
		set_outfit(clothes,_dyes)
		_refresh_cloth()
		return
	var worn := _outfit.duplicate()
	set_outfit({})
	if _bare:
		_dressed = {"outfit":worn,"colors":{},"shorts":[]}
		return
	_dressed = {"outfit":worn,"colors":{},"shorts":[]}
	CrewBody.sleeves(self,false,false,false)
	for material: StandardMaterial3D in [_shirt_material,_pants_material,_leather_material,_sole_material,_seam_material]:
		_dressed.colors[material] = [material.albedo_color,Fabric.layer_of(material)]
		material.albedo_color = _skin_material.albedo_color
		Fabric.tag(material,Fabric.SKIN)
	_refresh_cloth()
	var cotton := Props.material("#2f6fb0")
	var band := Props.material("#f1efe8")
	var parts: Array = _dressed.shorts
	parts.append(Props.box(_hips,Vector3(0.372,0.215,0.275),Vector3(0,-0.022,0),cotton))
	parts.append(Props.box(_hips,Vector3(0.380,0.034,0.283),Vector3(0,0.082,0),band))
	for leg in 2:
		parts.append(Props.box(_thighs[leg],Vector3(0.180,0.165,0.222),Vector3(0,-0.075,0),cotton))
		parts.append(Props.box(_thighs[leg],Vector3(0.184,0.020,0.226),Vector3(0,-0.150,0),band))


func _refresh_cloth() -> void:
	for material: StandardMaterial3D in [_shirt_material,_pants_material,_leather_material,_sole_material,_seam_material]:
		Fabric.sync(material)
	if has_meta("crew_body") or has_meta("crew_body_female"):
		CrewBody.refresh(self)


## Hose und Schuhe färben die Grundstoffe um; ohne Kleidungsstück gilt wieder das Aussehen aus dem Charaktereditor.
func _dress_legs(outfit: Dictionary) -> void:
	if not has_meta("base_legs"):
		set_meta("base_legs",true)
		_base_pants = _pants_material.albedo_color
		_base_shoes = _leather_material.albedo_color
		_base_sole = _sole_material.albedo_color
		set_meta("base_cloth",Fabric.layer_of(_pants_material))
	var trousers := Outfits.item(outfit.get(&"pants",&""))
	_pants_material.albedo_color = Outfits.color(outfit.get(&"pants",&""),_dyes,_base_pants)
	Fabric.tag(_pants_material,{&"denim":Fabric.DENIM,&"nylon":Fabric.NYLON,&"wool":Fabric.WOOL,&"cotton":Fabric.COTTON,&"leather":Fabric.LEATHER}.get(trousers.get("cloth",&""),get_meta("base_cloth")))
	var boots := Outfits.item(outfit.get(&"shoes",&""))
	_leather_material.albedo_color = Outfits.color(outfit.get(&"shoes",&""),_dyes,_base_shoes)
	_sole_material.albedo_color = Color(boots.get("sole",_base_sole))
	if _bare:
		Fabric.tag(_leather_material,Fabric.SKIN if boots.is_empty() else Fabric.LEATHER)
		Fabric.tag(_sole_material,Fabric.SKIN if boots.is_empty() else Fabric.RUBBER)
		CrewBody.barefoot(self,boots.is_empty())
		for part: Node3D in _boxers:
			part.visible = trousers.is_empty()
	for material: StandardMaterial3D in [_pants_material,_leather_material,_sole_material]:
		Fabric.sync(material)


func set_carried_item(item: StringName) -> void:
	if item == _carried_id:
		return
	if is_instance_valid(_carry_model):
		_carry_anchor.remove_child(_carry_model)
		_carry_model.queue_free()
		_carry_model = null
	if is_instance_valid(_carry_twin):
		_carry_twin.queue_free()
		_carry_twin = null
	_carry_anchor.position = Vector3(0,-0.235,-0.067)
	_carry_anchor.rotation = Vector3(-1.03,0,0)
	_carried_id = item
	if item != &"" and not Catalog.item(item).is_empty():
		_held_pistol.hide()
		_carry_model = Props.pivot(_carry_anchor, Vector3.ZERO)
		_carry_model.scale = Vector3.ONE * 0.72
		Items.build(_carry_model, item, true)
		if item in Catalog.Valuables.MELEE:
			_carry_model.scale = Vector3.ONE
			_carry_anchor.position = Vector3(0,-0.235,0)
		if item==&"brass_knuckles":
			# Über der Faust, eine an jeder Hand.
			_carry_anchor.position = Vector3(0,-0.292,0)
			_carry_anchor.rotation = Vector3(-PI*0.5,0,0)
			_carry_model.scale = Vector3.ONE*1.25
			_carry_twin = Props.pivot(_forearms[0],_carry_anchor.position)
			_carry_twin.rotation = _carry_anchor.rotation
			_carry_twin.scale = _carry_model.scale
			Items.build(_carry_twin,item,true)
		elif item==&"katanas":
			_carry_twin = Props.pivot(_forearms[0],Vector3(0,-0.235,0))
			_carry_twin.rotation = _carry_anchor.rotation
			Items.build(_carry_twin,item,true)
		elif item==&"spy_watch":
			# Um das linke Handgelenk statt in die rechte Hand.
			_carry_model.hide()
			_carry_twin = Props.pivot(_forearms[0],Vector3(0,-0.185,0))
			_carry_twin.basis = Basis(Vector3.FORWARD,Vector3.LEFT,Vector3.UP)
			preload("res://melee_arms.gd").watch(_carry_twin,Vector2(0.128,0.128))
	if is_instance_valid(_watch_root):
		_watch_root.visible = item!=&"spy_watch"


## Laseraustritt der Uhr in der Welt.
func watch_outlet() -> Vector3:
	return _carry_twin.to_global(Vector3(0,0.075,-0.035)) if _carried_id==&"spy_watch" and is_instance_valid(_carry_twin) else _forearms[0].to_global(Vector3(0,-0.24,-0.05))


func raise_hands() -> void:
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		_reach_hand(i,Vector3(side*0.40,0.70,-0.10),1.0)


func holster_sidearm(id: StringName) -> Node3D:
	var holster := Props.pivot(_hips, Vector3(0.183, -0.082, -0.015))
	holster.rotation.x = -PI * 0.47
	Props.box(holster, Vector3(0.087, 0.116, 0.142), Vector3(0.012, 0, -0.11), Props.material("#14191f"))
	Models.build(holster, id)
	return holster


func bar_pose(delta: float, phase: float, glass: StringName, glance: float) -> void:
	animate(delta,Vector2.ZERO,true,0.0,glance,0.0,0,0.0,&"",0.0,-1.0,
		Vector3.ZERO,Vector2(phase,-19.0),glass)
	stool_pose()
	_reach_hand(0,Vector3(-0.19,0.03,-0.23),1.0)


func stool_pose() -> void:
	for leg in 2:
		_thighs[leg].rotation.x = 1.37
		_shins[leg].rotation.x = -1.73


func slot_pose(elapsed: float, angry: bool) -> void:
	var result := elapsed - 1.65
	var excitement := smoothstep(0.0,0.35,elapsed) * (1.0-smoothstep(-0.08,0.18,result))
	var loss := smoothstep(0.0,0.42,result) * (1.0-smoothstep(1.4,2.2,result))
	var bounce := sin(elapsed*15.0)*excitement
	var slam := sin(clampf(result,0.0,0.6)*PI/0.6) if angry else 0.0
	_torso.rotation.x = -0.10 - excitement*0.16 - bounce*0.055 - loss*(0.14 if angry else 0.32)
	_head.rotation = Vector3(0.08+bounce*0.07-loss*0.36,sin(result*12.0)*loss*0.25 if angry else 0.0,0)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		_thighs[i].rotation.x = 1.46
		_shins[i].rotation.x = -1.69
		var hand := Vector3(side*0.21,0.17,-0.39)
		hand = hand.lerp(Vector3(side*0.24,0.46+side*bounce*0.10,-0.32),excitement)
		var frustrated := Vector3(side*0.24,0.16+slam*0.40,-0.39)
		var sad := Vector3(side*0.13,0.53,-0.21) if i==1 else Vector3(-0.24,0.03,-0.23)
		_reach_hand(i,hand.lerp(frustrated if angry else sad,loss),1.0)


func dealer_pose(lean: float, reach := 0.0, offering := false) -> void:
	_torso.rotation.x = lean*0.20
	_head.rotation.x = -lean*0.12
	for i in 2:
		_arms[i].rotation = Vector3(lerpf(-0.30,-1.19,lean),0.0,(0.13 if i==0 else -0.13)*lean)
		_forearms[i].rotation.x = lerpf(-0.92,-0.37,lean)
		_thighs[i].rotation.x = -1.35
		_shins[i].rotation.x = 1.43

	_arms[1].rotation.x = lerpf(_arms[1].rotation.x,-1.61,reach)
	_arms[1].rotation.y = -0.22*reach
	_forearms[1].rotation.x = lerpf(_forearms[1].rotation.x,-0.05,reach)
	if offering and not is_instance_valid(_dealer_cash):
		_dealer_cash = Props.pivot(_forearms[1],Vector3(0,-0.273,-0.043))
		_dealer_cash.rotation.x = PI/2.0
		_dealer_cash.scale = Vector3.ONE*0.68
		Items.build(_dealer_cash,&"cash_bundle")
	if is_instance_valid(_dealer_cash):
		_dealer_cash.visible = offering


## Ein Bein: Der Fuß läuft am Boden nach hinten, hebt dann ab (beim Rennen mit der Ferse Richtung Po) und schwingt
## vor. Das Knie ergibt sich aus der Beinlänge. Liefert Oberschenkel nicken, Oberschenkel spreizen, Knie.
const THIGH := 0.34
const SHIN := 0.41
var _gait := 0.0


func _step_leg(index: int, reach: float, planted: float, crouch: float, upright: Basis) -> Vector3:
	var out := -1.0 if index==0 else 1.0
	var turn := fposmod(_phase/TAU-planted*0.02-0.22+0.5*index,1.0)
	var along := 0.0
	var lift := 0.0
	if turn<planted:
		along = lerpf(reach,-reach,turn/planted)
	else:
		var swing := (turn-planted)/(1.0-planted)
		along = lerpf(-reach,reach,swing*swing*(3.0-2.0*swing))
		lift = sin(PI*pow(swing,0.72))*reach*lerpf(lerpf(0.34,0.80,_run_weight),0.42,crouch)
	var wide := out*(0.128+0.075*crouch)
	var foot := Vector3(wide+_step_direction.x*along,-0.86+lift-_hips.position.y,_step_direction.y*along)
	if _split!=0.0:
		# Kampfstellung: ein Fuß vor, einer zurück, breiter Stand.
		foot += Vector3(out*0.045*absf(_split),0,out*0.17*_split)
	if _air_weight>0.0:
		foot += Vector3(0,0.16 if index==0 else 0.07,-0.16 if index==0 else 0.12)*_air_weight
	if _far_lean!=0.0:
		foot.x += (_far_lean*0.58 if out==signf(_far_lean) else 0.0)-_hips.position.x
	foot = upright*foot-Vector3(out*0.09,-0.09,0)
	foot = foot.rotated(Vector3.UP,out*0.38*crouch)
	var far := clampf(foot.length(),0.20,THIGH+SHIN-0.0015)
	var bend := acos(clampf((THIGH*THIGH+SHIN*SHIN-far*far)/(2.0*THIGH*SHIN),-1.0,1.0))
	var lead := acos(clampf((THIGH*THIGH+far*far-SHIN*SHIN)/(2.0*THIGH*far),-1.0,1.0))
	return Vector3(atan2(-foot.z,-foot.y)+lead,asin(clampf(foot.x/far,-0.8,0.8)),bend-PI)


## Die Hüfte hat sich nach animate() noch bewegt: Beide Füße bleiben, wo sie am Boden standen.
func _plant_feet() -> void:
	var upright := _hips.basis.inverse()
	for index in 2:
		var out := -1.0 if index==0 else 1.0
		var foot := upright*(Vector3(out*0.128,-0.86,0.0)-_hips.position)-Vector3(out*0.09,-0.09,0)
		var far := clampf(foot.length(),0.20,THIGH+SHIN-0.0015)
		var bend := acos(clampf((THIGH*THIGH+SHIN*SHIN-far*far)/(2.0*THIGH*SHIN),-1.0,1.0))
		var lead := acos(clampf((THIGH*THIGH+far*far-SHIN*SHIN)/(2.0*THIGH*far),-1.0,1.0))
		_thighs[index].rotation = Vector3(atan2(-foot.z,-foot.y)+lead,0.0,asin(clampf(foot.x/far,-0.8,0.8)))
		_shins[index].rotation.x = bend-PI


var limp := 0.0
var _guard_lift := 0.0
## Setzen Spieler und Polizisten vor animate(): liegen 0 bis 1, lehnen -2 (links, mit Ausfallschritt) bis 2.
var prone := 0.0
var tilt := 0.0
## Schwimmen: Anteil, Richtung nach oben oder unten (Bogenmaß) und Tempo (player.gd _pose_swim).
var swim := 0.0
var swim_aim := 0.0
var swim_speed := 0.0
var _swim_phase := 0.0
var _far_lean := 0.0
var _lay := false
var _limp := 0.0


func animate(delta: float, planar_motion: Vector2, grounded: bool, pitch: float, head_yaw: float, turn_rate: float, kit := 0, seat := 0.0, weapon: StringName = &"", progress := 0.0, charge := -1.0,
		fists := Vector3.ZERO, service := Vector2(-1, 0), service_item: StringName = &"", posture := Vector2.ZERO, car_look := 0.0,
		passenger_aim := false, weapon_hand := 1) -> void:
	_tick_face(delta)
	shove = maxf(0.0,shove-delta/0.46)
	_guard_lift = 0.0
	var duel := Vector3.ZERO
	if Fight.active(fists):
		# Kampfmodus: fight_motion.gd legt sich am Ende über alles andere.
		duel = fists
		fists = Vector3(0,0,0.6)
	if fists.z>1.5:
		# Faustkampf: Deckung nach oben (-) oder unten (+).
		_guard_lift = fists.z-3.0
		fists.z = 1.0
	# Tritt (county_brawl.gd CODE): das Bein statt der Faust, die Arme bleiben oben.
	var kick := fists.y if absf(fists.x)>0.1 and absf(fists.x)<0.3 else 0.0
	if kick!=0.0:
		fists = Vector3(0,0,0.75)
	if _held_pistol.get_parent()!=_forearms[weapon_hand]:
		_held_pistol.reparent(_forearms[weapon_hand],false)
		_held_pistol.position = Vector3(0.012 if weapon_hand==1 else -0.012,-0.240,-0.032)
	var speed := planar_motion.length()
	# Blend the stride in body space while the movement direction leads the body.
	var direction := planar_motion / speed if speed > 0.05 else Vector2.UP
	_step_direction = _step_direction.lerp(direction, 1.0 - exp(-16.0 * delta))
	_walk_weight = move_toward(_walk_weight, clampf(speed / 5.0, 0.0, 1.0), delta * 6.0)
	_run_weight = move_toward(_run_weight, smoothstep(6.1, 9.5, speed), delta * 6.8)
	_air_weight = move_toward(_air_weight, 0.0 if grounded else 1.0, delta * 8.0)
	_turn_weight = move_toward(_turn_weight, clampf(absf(turn_rate) / 5.0, 0.0, 1.0), delta * 9.0)
	# Spieler tragen die Waffe locker und schwingen die Arme wie sonst. Angelegt wird nur beim Zielen, Schießen,
	# Nachladen und Ansehen.
	var busy_hands: bool = (kit & (14 | Catalog.AIM_KIT))!=0 or passenger_aim or seat>0.04 or charge>=0.0 or shove>0.0
	_loose_gun = relaxed and (kit & 1)!=0 and _carried_id==&"" and not busy_hands
	var idle_melee: bool = relaxed and _carried_id in Catalog.Valuables.MELEE and absf(fists.y)<0.003 and fists.z<0.003 and charge<0.0 and service.x<0.0
	_melee_ready = move_toward(_melee_ready,float(not idle_melee),delta*9.0)
	_hold_weight = move_toward(_hold_weight, float(((kit & 1) != 0 or _carried_id != &"") and not _loose_gun and not idle_melee), delta * (14.0 if relaxed else 8.0))
	if (quick or shove>0.0) and not _loose_gun and (kit & 1)!=0:
		_hold_weight = 1.0
	_aim_weight = move_toward(_aim_weight, float((kit & Catalog.AIM_KIT) != 0), delta * 9.0)
	_mask.visible = _mask_equipped
	var executing := service.x>=0.0 and service.y<=-20.0
	var servicing := not executing and service.x>=0.0 and (seat<0.04 or service.y in [-8.0,-11.0,-12.0,-13.0,-14.0,-15.0,-16.0])
	_held_pistol.visible = not servicing and swim<0.35 and (kit & 1) != 0 and _carried_id == &"" and (seat < 0.4 or passenger_aim) and Catalog.WEAPONS.has(weapon)
	if _held_pistol.visible and (_weapon_id != weapon or _kit != kit):
		_show_weapon(weapon, kit)
	_carry_anchor.visible = not servicing and _carried_id != &"" and seat < 0.4
	_set_service_item(service_item if servicing and (service.x>=0.30 or service.y<0.0) else &"")
	_gait = move_toward(_gait,sqrt(clampf(speed/2.2,0.0,1.0)),delta*6.0)
	var pace := lerpf(lerpf(0.36,0.47,_run_weight),0.25,posture.x)*maxf(_gait,_turn_weight*0.3)*(1.0-_air_weight)
	var planted := lerpf(0.60,0.42,_run_weight)
	# So viele Schritte, dass der Fuß am Boden möglichst nicht rutscht.
	var cycle_speed := maxf(minf(TAU*speed*planted/maxf(0.12,pace*2.0),lerpf(11.0,14.5,_run_weight)),_turn_weight*10.0)
	_phase = fposmod(_phase + delta * cycle_speed, TAU)
	var crouch := posture.x * (1.0 - seat)
	var slide := posture.y * (1.0 - seat)
	var stride := sin(_phase) * maxf(maxf(_walk_weight,_gait*0.62), _turn_weight * 0.27) * (1.0 - _air_weight) * (1.0 - slide)
	_breath = fposmod(_breath + delta * 2.4, TAU)
	var breathing := sin(_breath) * 0.007 * (1.0 - _walk_weight) * (1.0 - _air_weight)
	_hips.position.y = -0.02 - _gait*lerpf(0.030,0.075,_run_weight)*(1.0-crouch)*(1.0-_air_weight) + absf(stride) * lerpf(-0.022,0.060,_run_weight) + breathing - lerpf(crouch * 0.36, 0.51, slide)
	_hips.position.z = 0.0
	_hips.rotation.z = -_step_direction.x * _walk_weight * lerpf(0.13, 0.045, _aim_weight)
	_hips.rotation.x = lerpf(lerpf(_run_weight * -0.20 * (1.0 - seat) * (1.0 - _aim_weight), lerpf(-0.46,-0.29,_hold_weight), crouch), 0.23, slide)
	_hips.rotation.y = 0.0
	# Gebrochenes Bein: Er knickt zur Seite ein.
	_limp = move_toward(_limp,limp*minf(1.0,speed),delta*5.0)
	if _limp!=0.0:
		_hips.rotation.z -= _limp*0.20
		_hips.position.y -= absf(_limp)*(0.07+0.05*sin(_phase))
	var seated_passenger := service.y == -12.0
	var seat_arms := 0.0 if passenger_aim or seated_passenger else seat
	var over_shoulder := smoothstep(0.30, 2.45, absf(car_look)) * seat_arms
	_torso.rotation = Vector3(0.16 * over_shoulder, car_look * (0.86 if passenger_aim else 0.55) * seat, -signf(car_look) * over_shoulder * 0.09)
	# Schultern drehen gegen die Hüfte, der Blick bleibt vorn.
	var sway := -stride*lerpf(0.08,0.24,_run_weight)*(1.0-_hold_weight)*(1.0-seat)*_step_direction.y*-1.0
	_torso.rotation.y += sway
	_head.rotation.x = clampf(pitch-_hips.rotation.x*0.6*maxf(crouch,_run_weight*(1.0-seat)), -0.65, 0.65)
	var seated_head := clampf(car_look - _torso.rotation.y, -1.53, 1.53)
	# Eigener Wert statt _head.rotation.y: Was andere nach animate() dazudrehen (Treffer, Gesten), darf sich nicht aufsummieren.
	_head_turn = move_toward(_head_turn, lerpf(head_yaw-sway, seated_head, seat), delta * 13.0)
	_head.rotation.y = _head_turn
	_head.rotation.z = 0.0
	if tilt!=0.0 or _far_lean!=0.0:
		var near := clampf(tilt,-1.0,1.0)
		_far_lean = tilt-near
		_torso.rotation.z -= near*0.40+_far_lean*0.22
		_head.rotation.z = near*0.20+_far_lean*0.12
		_hips.position.x = _far_lean*0.25
		_hips.position.y -= absf(_far_lean)*0.12
		if tilt==0.0:
			_far_lean = 0.0
			_hips.position.x = 0.0
			_head.rotation.z = 0.0
	var upright := _hips.basis.inverse()

	for index in range(_arms.size()):
		var side := 1.0 if index == 0 else -1.0
		var step := stride * side
		var forward_step := -step * _step_direction.y
		var side_step := step * _step_direction.x
		var swing := -forward_step * lerpf(0.45, 0.88, _run_weight) - _air_weight * 0.35
		var aim := (0.63 if _carried_id != &"" else 1.04) + pitch * 0.30
		if (kit & 2) != 0:
			aim += 0.24
		aim = lerpf(aim, 1.19 + pitch * 0.70, _aim_weight)
		var pitch_arm := lerpf(lerpf(swing, aim, _hold_weight), 0.95, seat_arms)
		var spread := -side * 0.08 - side_step * 0.14
		var roll_arm := lerpf(spread, side * lerpf(0.29, 0.38, _aim_weight), _hold_weight) * (1.0 - seat_arms)
		var shoulder_turn := over_shoulder if side == signf(car_look) else 0.0
		_arms[index].rotation = Vector3(lerpf(pitch_arm, 0.47, shoulder_turn), -side * shoulder_turn * 0.16, roll_arm + side * shoulder_turn * 0.27)
		var bend := 0.09 + absf(step) * 0.17 + _run_weight * 1.30 - forward_step*0.30*_run_weight
		_forearms[index].rotation = Vector3(lerpf(lerpf(bend, lerpf(0.36, 0.22 + pitch * 0.25, _aim_weight), _hold_weight), 0.39, seat_arms), 0.0, 0.0)
		# Geduckt und ohne etwas in der Hand: Unterarme vor dem Körper.
		var ready := crouch*(1.0-_hold_weight)*(1.0-seat)*(1.0-slide)
		if ready>0.0:
			_arms[index].rotation = _arms[index].rotation.lerp(Vector3(0.62+forward_step*0.18,-side*0.10,-side*0.42),ready)
			_forearms[index].rotation = _forearms[index].rotation.lerp(Vector3(1.15,-side*0.85,side*0.30),ready)
		var leg := _step_leg(index,pace,planted,crouch,upright)
		_thighs[index].rotation = Vector3(lerpf(lerpf(leg.x, 1.42 + side * 0.17, slide), 1.48, seat),side*0.38*crouch*(1.0-slide)*(1.0-seat),leg.y*(1.0-slide)*(1.0-seat))
		_shins[index].rotation.x = lerpf(lerpf(leg.z, -0.56 + side * 0.19, slide), -1.57, seat)
	if prone>0.0 or _lay:
		_lie_down(prone,pitch,head_yaw,speed,delta)
	if swim>0.0:
		_swim(smoothstep(0.0,1.0,swim),pitch,head_yaw,delta)
	if _carry_anchor.visible and Catalog.Valuables.bulky(_carried_id):
		var left := _forearms[1].to_global(Vector3(0,-0.23,0))
		var right := _forearms[0].to_global(Vector3(0,-0.23,0))
		_carry_model.global_transform = Transform3D(_hips.global_basis,(left+right)*0.5-_hips.global_basis.z*0.06)
	if _held_pistol.visible:
		_pose_weapon_action(kit, progress)
		if (kit & 12)==0 and weapon_hand==1 and seat<0.04 and not executing and slide<0.2:
			_shoulder_gun(pitch,stride,_hold_weight*(1.0-prone))
		if _weapon_style == &"mounted":
			var deployment := crouch if (kit & Catalog.DEPLOY_KIT) != 0 else 0.0
			Models.pose_mount(_held_parts,deployment)
			_held_pistol.rotation.x -= sin(deployment*PI)*0.27
		if is_instance_valid(_twin):
			_twin.visible = not executing and not (passenger_aim and seat>0.5)
			if (kit & 12)==0:
				_twin.rotation = _held_pistol.rotation*Vector3(1,-1,-1)
		if relaxed and seat<0.04 and not executing and prone<=0.0 and _hold_weight<1.0:
			_carry_low(1.0-_hold_weight,stride)
		if _weapon_style==&"revolver" and not _loose_gun and (kit & 14)==0 and seat<0.04 and not executing and slide<0.2:
			_raise_revolver(stride)
		_seat_grips(weapon_hand)
	else:
		if is_instance_valid(_twin):
			_twin.hide()
		_gun_dropped = false
	if seated_passenger:
		for i in 2:
			var side := -1.0 if i==0 else 1.0
			_reach_hand(i,Vector3(side*0.14,0.035,-0.23),0.94)
	if servicing and service.y==-19.0 and is_instance_valid(_service_model) and _service_model.has_meta("drink"):
		const Drinks := preload("res://casino_drinks.gd")
		var index: int = _service_model.get_meta("drink")
		var motion := Drinks.sip(index,service.x)
		var height: float = Drinks.MENU[index].height
		var tilt := Basis(Vector3.RIGHT,motion.y)
		var rim := Vector3(0.24,0.25+height*0.6,-0.32).lerp(Vector3(0.02,0.53,-0.19),motion.x)
		rim.x += motion.z*0.04
		var bottom := rim-tilt.y*height
		if _service_model.has_meta("straw_tip"):
			_head.rotation.x = -0.15*motion.x
			var lips := _torso.to_local(_head.to_global(Vector3(0,0.091,-0.119)))
			var pose := Drinks.straw_pose(_service_model,motion,Vector3(0.24,0.25-height*0.4,-0.32),lips)
			tilt = pose.basis
			bottom = pose.origin
		else:
			_head.rotation.x = motion.y*0.24
		_reach_hand(1,bottom+tilt.y*height*0.4+Vector3.RIGHT*0.06,1.0)
		_service_model.global_transform = _torso.global_transform*Transform3D(tilt,bottom)
	elif servicing and service.y in [-17.0,-18.0]:
		_pose_blunt(service.x,service.y==-18.0)
	elif servicing and service.y==-11.0:
		_reach_hand(1,Vector3(0.10,0.57,-0.33),1.0)
		_reach_hand(0,Vector3(-0.12,0.57,-0.33),0.74)
		if is_instance_valid(_service_model):
			_service_model.global_basis = _torso.global_basis
			_service_model.global_position = _torso.to_global(Vector3(0.0,0.60,-0.36))
	elif servicing and service.y in [-1.0,-2.0]:
		var phase := service.x if service.y == -1.0 else 1.0 - service.x
		var raise := smoothstep(0.04, 0.43, phase)
		var lower := smoothstep(0.46, 0.76, phase)
		var release := smoothstep(0.77, 0.99, phase)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var grip := Vector3(side * (0.17 + raise * 0.045 - lower * 0.07), 0.49 + raise * 0.28 - lower * 0.20, -0.29 + raise * 0.14)
			_reach_hand(i, grip, 1.0 - release)
		_head.rotation.x = lerpf(_head.rotation.x, 0.15, raise * (1.0 - release))
		if is_instance_valid(_service_model):
			_service_model.visible = phase < 0.77
			_mask.visible = phase >= 0.77
			_service_model.global_basis = _torso.global_basis * Basis(Vector3.RIGHT, lerpf(-0.75, 0.0, lower)) * 0.64
			_service_model.global_position = _torso.to_global(Vector3(0, 0.49 + raise * 0.30 - lower * 0.25, -0.29 + raise * 0.13))
	elif servicing and service.y==-13.0:
		_pose_phone(service.x,_service_model)
	elif servicing and service.y==-14.0:
		var weight := sin(PI*service.x)
		_reach_hand(0,Vector3(-0.15,0.22,-0.27),weight)
		_reach_hand(1,Vector3(0.13,0.27,-0.29),weight)
		_head.rotation.x -= weight*0.29
	elif servicing and service.y==-15.0:
		var weight := sin(PI*service.x)
		_reach_hand(1,Vector3(0.12,0.43,-0.17),weight)
		_head.rotation.y += weight*0.37
		_torso.rotation.z -= weight*0.09
	elif servicing and service.y==-16.0:
		var weight := sin(PI*service.x)
		_head.rotation.x += weight*0.24
		_head.rotation.y -= weight*0.51
		_torso.rotation.y += weight*0.25
	elif servicing and service.y==-6.0:
		var sip := smoothstep(0.04,0.34,service.x)*(1.0-smoothstep(0.57,0.89,service.x))
		_reach_hand(1,Vector3(0.10,0.34+sip*0.43,-0.27),1.0)
		_head.rotation.x -= sip*0.23
	elif servicing and service.y==-7.0:
		var stretch := sin(service.x*PI)
		_reach_hand(0,Vector3(-0.49,0.40+stretch*0.45,-0.10),0.90)
		_reach_hand(1,Vector3(0.49,0.40+stretch*0.45,-0.10),0.90)
		_torso.rotation.z = (service.x-0.5)*0.45
	elif servicing and service.y==-8.0:
		_reach_hand(0,Vector3(-0.15,0.36,-0.36),0.92)
		_reach_hand(1,Vector3(0.15,0.38,-0.35),0.92)
		_head.rotation.x = -0.55
	elif servicing and service.y in [-9.0,-10.0]:
		var reach := sin(PI*clampf(service.x*1.25,0.0,1.0))
		var pocket := smoothstep(0.68,1.0,service.x)
		# Bis zum Boden: in die Knie und aus der Hüfte beugen.
		var low := 1.0 if service.y==-10.0 else 0.0
		_hips.position.y -= reach*(0.33*low+0.03)
		_hips.position.z += reach*(0.16*low+0.05)
		_reach_hand(1,Vector3(lerpf(0.22,-0.08,service.x)+pocket*0.24,0.34-reach*(0.29 if service.y==-10.0 else 0.12)-pocket*0.19,-0.19-reach*0.40),0.94)
		_hips.rotation.x = -reach*(0.98 if service.y==-10.0 else 0.26)
		_plant_feet()
		_head.rotation.x -= reach*0.37
	elif servicing and service.y==-3.0:
		var insert := smoothstep(0.03,0.50,service.x)
		var twist := sin(service.x*TAU*4.0)
		_reach_hand(0,Vector3(-0.13,0.36,-0.45),0.94)
		_reach_hand(1,Vector3(0.12+twist*0.02,0.36,-0.30-insert*0.18),0.96)
		_forearms[1].rotation.z += twist*0.17
		_head.rotation.x = -0.36
	elif servicing and service.y==-4.0:
		var grip := smoothstep(0.0,0.43,service.x)
		var pull := smoothstep(0.49,0.97,service.x)
		_reach_hand(1,Vector3(0.21+pull*0.15,0.36,-0.26-grip*0.26+pull*0.21),0.94)
		_hips.rotation.y = -pull*0.31
	elif servicing:
		var work := sin(service.x * TAU * (3.0 + service.y * 0.18))
		_hips.rotation.x = -0.36
		_head.rotation.x = -0.45
		_arms[0].rotation = Vector3(0.76 + work * 0.16, -0.1, 0.39)
		_arms[1].rotation = Vector3(0.93 - work * 0.27, 0.16, -0.43 + work * 0.13)
		_forearms[0].rotation.x = 0.81 - work * 0.24
		_forearms[1].rotation.x = 0.76 + work * 0.36
		if service.y >= 5.5:
			_hips.position.y -= 0.19
			_hips.rotation.x = -0.49
			_thighs[0].rotation.x = 0.89
			_thighs[1].rotation.x = 0.95
			_shins[0].rotation.x = -1.33
			_shins[1].rotation.x = -1.39
	elif _carry_anchor.visible and _carried_id in Catalog.Valuables.MELEE and seat<0.04 and not executing and charge<0.0:
		_pose_melee(fists)
	elif not _held_pistol.visible and not _carry_anchor.visible and seat < 0.04 and (absf(fists.y) > 0.003 or fists.z > 0.003):
		_pose_fists(fists,posture.x)
	_pose_fight(delta,duel if seat<0.04 and swim<0.35 and prone<=0.0 and not _lay and not servicing and not executing and not _held_pistol.visible else Vector3.ZERO,kick,pace,planted,crouch)
	if kick!=0.0:
		_pose_kick(kick)
	if executing:
		_pose_execution(service.x,int(-service.y)-20)
	if is_instance_valid(_carry_twin):
		_carry_twin.visible = _carry_anchor.visible
	if _carry_anchor.visible and charge >= 0.0:
		var draw_back := lerpf(0.25, 1.0, charge)
		_arms[1].rotation = _arms[1].rotation.lerp(Vector3(0.39, 0.22, 0.59), draw_back)
		_forearms[1].rotation.x = lerpf(_forearms[1].rotation.x, 1.65, draw_back)


## Hinrichtung (county_execution.gd): Waffe im Gesicht des Opfers, Kolbenstoß, Messer oder Fäuste.
var _crawl_phase := 0.0


## Bäuchlings am Boden: Kopf und Waffe nach vorn, beim Kriechen ziehen Ellbogen und Knie abwechselnd.
## Brustzüge mit Beinschlag, im Stillstand Wassertreten.
func _swim(share: float, pitch: float, yaw: float, delta: float) -> void:
	var fast := clampf(swim_speed,0.0,1.5)
	var flat := clampf(fast*1.3,0.0,1.0)
	_swim_phase = fposmod(_swim_phase+delta*lerpf(2.2,4.6,clampf(fast,0.0,1.0))*(1.0+maxf(0.0,fast-1.0)*0.6),TAU*4.0)
	var lying := lerpf(-0.20,-(PI*0.5-0.16)+swim_aim,flat)
	var stroke := fposmod(_swim_phase,TAU)/TAU
	# Zug: 0–0,45 nach außen und hinten, dann eng am Körper wieder nach vorn.
	var pull := smoothstep(0.0,0.45,stroke)*(1.0-smoothstep(0.55,1.0,stroke))
	var wide := sin(clampf(stroke/0.5,0.0,1.0)*PI)
	_hips.position = _hips.position.lerp(Vector3(0,lerpf(0.03*sin(_swim_phase),0.28,flat),0.34*flat),share)
	_hips.rotation = _hips.rotation.lerp(Vector3(lying,0,0.05*sin(_swim_phase*0.5)*flat),share)
	_torso.rotation = _torso.rotation.lerp(Vector3(0.10*flat*(1.0-pull),0,0),share)
	_head.rotation = _head.rotation.lerp(Vector3(clampf(pitch*0.6-lying*0.62,-0.5,1.05),yaw*(1.0-flat*0.5),0),share)
	for index in 2:
		var side := 1.0 if index==0 else -1.0
		var kick := sin(_swim_phase*2.0+(0.0 if index==0 else PI))
		var tread := sin(_swim_phase+(0.0 if index==0 else PI))
		_thighs[index].rotation = _thighs[index].rotation.lerp(Vector3(lerpf(0.42+0.30*tread,0.04+0.30*kick,flat),0,-side*lerpf(0.16,0.05,flat)),share)
		_shins[index].rotation = _shins[index].rotation.lerp(Vector3(lerpf(-0.75+0.35*tread,-0.22-0.20*kick,flat),0,0),share)
		var scull := Vector3(0.62+0.12*sin(_swim_phase),0,-side*(0.72+0.22*sin(_swim_phase*1.0+0.6)))
		var arm := Vector3(lerpf(2.85,0.35,pull),0,-side*(0.10+0.95*wide))
		_arms[index].rotation = _arms[index].rotation.lerp(scull.lerp(arm,flat),share)
		_forearms[index].rotation = _forearms[index].rotation.lerp(Vector3(lerpf(0.55,0.12+0.85*pull,flat),0,0),share)


func _lie_down(amount: float, pitch: float, yaw: float, speed: float, delta: float) -> void:
	_lay = amount>0.0
	if not _lay:
		_hips.position.z = 0.0
		for shin in _shins:
			shin.rotation = Vector3(shin.rotation.x,0,0)
		return
	var share := smoothstep(0.0,1.0,amount)
	_crawl_phase = fposmod(_crawl_phase+speed*delta*4.2,TAU)
	var moving := clampf(speed/0.7,0.0,1.0)
	var stroke := sin(_crawl_phase)
	_hips.position = _hips.position.lerp(Vector3(0,-0.72,0.55),share)
	_hips.rotation = _hips.rotation.lerp(Vector3(-1.50,0,stroke*0.10*moving),share)
	_torso.rotation = _torso.rotation.lerp(Vector3(0.34+pitch*0.15,0,-stroke*0.12*moving),share)
	var turned := yaw*lerpf(0.55,1.0,_aim_weight)*share
	_torso.basis = (_hips.basis.inverse()*Basis(Vector3.UP,turned)*_hips.basis*_torso.basis).orthonormalized()
	var chest := _hips.basis*_torso.basis
	_head.basis = _head.basis.orthonormalized().slerp((chest.inverse()*Basis.from_euler(Vector3(clampf(pitch,-0.4,0.9),yaw,0))).orthonormalized(),share)
	var upper := (_hips.transform*_torso.transform).affine_inverse()
	for index in 2:
		var side := -1.0 if index==0 else 1.0
		var pull := maxf(0.0,stroke*side)*moving
		_thighs[index].rotation = _thighs[index].rotation.lerp(Vector3(0.02,0,side*(0.16+pull*0.62)),share)
		_shins[index].rotation = _shins[index].rotation.lerp(Vector3(-0.03,0,-side*pull*0.95),share)
		_arms[index].rotation.x += 1.16*share*_hold_weight
		if _hold_weight<0.99:
			var hand := upper*(Basis(Vector3.UP,turned)*Vector3(side*0.20,-0.80,-0.42-0.20*stroke*side*moving))
			_reach_hand(index,hand,share*(1.0-_hold_weight))


func _pose_execution(share: float, style: int) -> void:
	if style==6:
		_pose_killer(share,style)
		return
	var height := _hips.position.y
	_pose_killer(share,style)
	_hips.position.y = height
	# Vorbeugen soll sich nur der Oberkörper. Die Beine hängen an der Hüfte und kippten sonst mit wie eine Rampe.
	_torso.rotation.x += _hips.rotation.x
	_hips.rotation.x = 0.0
	if style==13:
		return
	if style==19:
		# Kniet sich über den Liegenden.
		_hips.position.y -= 0.30*smoothstep(0.0,0.35,share*2.35)*(1.0-smoothstep(1.95,2.35,share*2.35))
		_torso.rotation.x -= 0.30
	# Beine gerade, Füße am Boden; nur wer eben noch geduckt war, richtet sich aus den Knien auf. Beim
	# Herantreten laufen sie.
	var sunk := clampf(-0.02-_hips.position.y,0.0,0.45)
	var bend := acos(clampf(1.0-sunk/0.75,-1.0,1.0))
	var still := 1.0-clampf(_walk_weight*2.5,0.0,1.0)
	for index in 2:
		_thighs[index].rotation = _thighs[index].rotation.lerp(Vector3(bend,0,(-1.0 if index==0 else 1.0)*0.045),still)
		_shins[index].rotation = _shins[index].rotation.lerp(Vector3(-bend*1.9,0,0),still)


func _pose_killer(share: float, style: int) -> void:
	if style==6:
		# Trägt eine Leiche: Hände unter ihren Achseln, etwas nach hinten gelehnt.
		_held_pistol.hide()
		_carry_anchor.hide()
		_torso.rotation.x += 0.10
		_reach_hand(0,Vector3(-0.23,0.13,-0.33),1.0)
		_reach_hand(1,Vector3(0.23,0.13,-0.33),1.0)
		return
	const Execution := preload("res://county_execution.gd")
	if style==Execution.STOW:
		# Leiche hochheben, über den Rand schieben und fallen lassen.
		_held_pistol.hide()
		_carry_anchor.hide()
		var lift := smoothstep(0.10,0.36,share)
		var push := smoothstep(0.36,0.53,share)
		var drop := smoothstep(0.55,0.72,share)
		_hips.rotation.x = 0.10+0.12*lift*(1.0-push)-0.34*push*(1.0-drop)
		var at := Vector3(0.23,0.13,-0.33).lerp(Vector3(0.22,0.30,-0.40),lift).lerp(Vector3(0.18,0.36,-0.60),push)
		_reach_hand(0,Vector3(-at.x,at.y,at.z),1.0-drop)
		_reach_hand(1,at,1.0-drop)
		return
	var time := Execution.seconds(style,share)
	if style==Execution.CHOKE:
		# Von hinten: rechter Arm um den Hals, linke Hand dahinter; am Ende sinkt er mit dem Opfer.
		var hold := smoothstep(0.0,0.28,time)*(1.0-smoothstep(2.62,2.95,time))
		_held_pistol.hide()
		_carry_anchor.hide()
		_hips.rotation.x = 0.10*hold
		_torso.rotation.y = sin(time*8.0)*0.05*hold
		_reach_hand(1,Vector3(0.02,0.46,-0.62),hold)
		_reach_hand(0,Vector3(-0.06,0.60,-0.44),hold)
		return
	if style==Execution.BURN:
		# Rechte Hand am Kragen, das linke Handgelenk mit der Uhr vor dem Gesicht.
		var near := smoothstep(0.10,0.55,time)*(1.0-smoothstep(2.25,2.70,time))
		_hips.rotation.x = -0.14*near
		_reach_hand(1,Vector3(0.10,0.02,-0.46),near)
		_reach_hand(0,Vector3(-0.06,0.30+sin(time*37.0)*0.004,-0.30),near)
		return
	if style in [Execution.SEAR,Execution.IMPALE]:
		var part := Execution.sneak(style,time)
		_hips.rotation.x = -0.05-part.z*0.10
		if style==Execution.SEAR:
			_reach_hand(1,Vector3(0.05,0.58,-0.42),part.x)
			_reach_hand(0,Vector3(-0.09,0.44,-0.22).lerp(Vector3(-0.03,0.50,-0.25),part.y),part.x)
			return
		_reach_hand(0,Vector3(-0.05,0.58,-0.40),part.x)
		_reach_hand(1,Vector3(0.22,0.16,-0.20).lerp(Vector3(0.30,0.12,0.02),part.y).lerp(Vector3(0.10,0.16,-0.30),part.z),1.0)
		_torso.rotation.y = part.y*(1.0-part.z)*-0.35+part.z*0.20
		_carry_anchor.global_basis = _torso.global_basis.orthonormalized()*Basis.looking_at(Vector3(-0.05*part.z,0.05,-1.0).normalized(),Vector3.UP)
		return
	if style in [Execution.SLIT,Execution.SLASH,Execution.CRACK,Execution.CLUB,Execution.JOLT]:
		var part := Execution.sneak(style,time)
		var right := Vector3(0.22,0.16,-0.24)
		var toward := Vector3(0.1,0.55,-0.8)
		if style==Execution.SLIT:
			# Linke Hand auf den Mund, die Klinge von vorn in den Hals.
			right = right.lerp(Vector3(0.40,0.45,-0.40),part.y).lerp(Vector3(0.21,0.43,-0.47),part.z)
			toward = toward.lerp(Vector3(-1.0,-0.05,-0.12),part.y)
			_reach_hand(0,Vector3(-0.05,0.55,-0.38),part.x)
		elif style==Execution.SLASH:
			right = right.lerp(Vector3(0.24,0.44,-0.38),part.y).lerp(Vector3(0.27,0.36,-0.14),part.z)
			toward = toward.lerp(Vector3(-0.42,0.06,-1.0),part.y)
			_reach_hand(0,Vector3(-0.02,0.76,-0.42),part.x)
		else:
			right = right.lerp(Vector3(0.30,0.74,-0.02) if style in [Execution.CLUB,Execution.JOLT] else Vector3(0.36,0.46,-0.04),part.y).lerp(Vector3(0.02,0.58,-0.46),part.z)
			toward = toward.lerp(Vector3(0.05,0.75,0.65),part.y).lerp(Vector3(-0.05,-0.15,-1.0),part.z)
			if style==Execution.CRACK:
				var jab := Execution.swing(style,time)
				if time<0.80:
					right = Vector3(0.24,0.05,-0.12+minf(0.0,jab.y)*-0.12).lerp(Vector3(0.08,0.02,-0.44),clampf(jab.y,0.0,1.0))
			_reach_hand(0,Vector3(-0.12,0.42,-0.40),part.x*0.95)
		_reach_hand(1,right,1.0)
		_torso.rotation.y = part.y*(1.0-part.z)*-0.30+part.z*0.22
		_hips.rotation.x = -0.06-part.z*0.12
		if style!=Execution.CRACK:
			_carry_anchor.global_basis = _torso.global_basis.orthonormalized()*Basis.looking_at(toward.normalized(),Vector3.BACK if absf(toward.normalized().z)<0.93 else Vector3.UP)
		return
	if style==Execution.STOMP:
		_held_pistol.hide()
		var kick := Execution.stomp(time)
		var raised := maxf(0.0,-kick)
		var down := maxf(0.0,kick)
		_hips.rotation.x = 0.06*raised-0.14*down
		_thighs[1].rotation.x = 1.35*raised+0.42*down
		_shins[1].rotation.x = -1.55*raised-0.30*down
		_thighs[0].rotation.x = -0.10*raised-0.20*down
		_shins[0].rotation.x = -0.12*raised-0.25*down
		_reach_hand(0,Vector3(-0.42,0.18+0.12*raised,-0.10),0.9)
		_reach_hand(1,Vector3(0.42,0.20+0.12*raised,0.05),0.9)
		return
	if style==Execution.FINISH:
		# Von oben auf den Liegenden zielen.
		var point := Execution.level(style,time)
		_hips.rotation.x = -0.16*point
		_reach_hand(1,Vector3(0.10,-0.10,-0.36),point)
		_reach_hand(0,Vector3(-0.04,-0.10,-0.36),point*0.9)
		return
	if Execution.SWINGS.has(style):
		var fists := Execution.swing(style,time)
		if _carried_id in Catalog.Valuables.MELEE:
			_pose_melee(fists)
		else:
			_pose_fists(fists)
		_hips.rotation.x = -0.16-maxf(0.0,fists.y)*0.22
		_hips.position.y -= 0.05+maxf(0.0,fists.y)*0.06
		if fists.x>0.0:
			# Die linke Hand hält das Opfer am Kragen.
			_reach_hand(0,Vector3(-0.10,0.02,-0.44),0.9)
		return
	var strike := Execution.butt(style,time)
	var aim := Execution.level(style,time)
	_hips.rotation.x = -0.10*aim-maxf(0.0,strike)*0.26
	_torso.rotation.y += strike*0.45
	if absf(strike)>0.001:
		# Kolben voran: Die Waffe liegt quer vor der Brust und stößt nach vorn.
		_reach_hand(1,Vector3(0.20,0.20+minf(0.0,strike)*-0.12,-0.26-maxf(0.0,strike)*0.24-minf(0.0,strike)*0.22),0.95)
		_held_pistol.rotation = Vector3(-1.40,lerpf(0.0,1.5,minf(1.0,absf(strike)*1.6)),0.0)
		_reach_hand(0,Vector3(-0.12,0.30,-0.28-maxf(0.0,strike)*0.18),0.95)
	elif style==Execution.PISTOL:
		_reach_hand(0,Vector3(-0.12,-0.02,-0.45),aim*0.9)


## Wird von hinten gewürgt: greift nach dem Arm am Hals, strampelt und erschlafft.
func pose_choked(delta: float, time: float, style := 5) -> void:
	animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
	const Execution := preload("res://county_execution.gd")
	if style!=Execution.CHOKE:
		var held := smoothstep(0.05,0.30,time)
		if style==Execution.JOLT and time>0.86:
			# Der Strom schüttelt ihn durch.
			var buzz := sin(time*83.0)*0.09
			_head.rotation = Vector3(-0.35,buzz,buzz)
			_torso.rotation = Vector3(-0.16,-buzz,buzz*0.6)
			for index in 2:
				_reach_hand(index,Vector3((-0.34 if index==0 else 0.34)+buzz*0.3,0.16+buzz*0.4,-0.10),1.0)
			return
		if style in [Execution.CLUB,Execution.IMPALE,Execution.JOLT]:
			# Merkt nur noch die Hand auf der Schulter.
			_head.rotation = Vector3(0,0.55*smoothstep(0.35,0.80,time),0)
			_torso.rotation = Vector3(0.05*held,0.12*held,0)
			return
		var hurt := 0.0
		for beat: float in Execution.STYLES[style][2]:
			hurt += exp(-(time-beat)*3.0) if time>beat else 0.0
		var shiver := sin(time*19.0)*0.05*held
		_head.rotation = Vector3(0.20*held+0.25*hurt,shiver*1.5,shiver)
		_torso.rotation = Vector3(0.16*held+0.38*hurt,shiver,0)
		_reach_hand(0,Vector3(-0.07,0.44,-0.20),held)
		if style in [Execution.SLIT,Execution.SLASH]:
			_reach_hand(1,Vector3(0.24,0.12+shiver,-0.26),held*0.8)
		else:
			_reach_hand(1,Vector3(0.10,0.42+shiver,-0.20),held)
		_hips.position.y -= 0.05*held+0.10*hurt
		for index in 2:
			_thighs[index].rotation = Vector3(0.22*held+0.25*hurt,0,0)
			_shins[index].rotation = Vector3(-0.42*held-0.45*hurt,0,0)
		return
	var caught := smoothstep(0.0,0.25,time)
	var limp := smoothstep(1.75,2.55,time)
	var fight := caught*(1.0-limp)
	_torso.rotation = Vector3(0.22*fight,sin(time*9.0)*0.10*fight,sin(time*7.0)*0.07*fight)
	_head.rotation = Vector3(lerpf(0.30*fight,-0.55,limp),sin(time*11.0)*0.16*fight,0.18*limp)
	_reach_hand(0,Vector3(-0.07,0.40,-0.17),fight)
	_reach_hand(1,Vector3(0.09,0.40+sin(time*14.0)*0.03,-0.18),fight)
	_hips.position.y -= limp*0.30
	for index in 2:
		var kick := maxf(0.0,sin(time*10.0+index*PI))*fight
		_thighs[index].rotation = Vector3(kick*0.75+limp*0.95,0,0)
		_shins[index].rotation = Vector3(-kick*0.9-limp*1.75,0,0)


## Schwer verletzt auf den Knien. execution: Sekunden seit Beginn der Hinrichtung und Art, sonst x<0.
func pose_kneeling(delta: float, idle: float, execution: Vector2, kneels := false) -> void:
	const Execution := preload("res://county_execution.gd")
	animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
	var sway := sin(idle*1.7)
	# Wer noch stand (eingeschüchtert), geht erst in die Knie.
	var drop := 1.0 if execution.x<0.0 else smoothstep(0.0,0.32,execution.x) if kneels else 1.0
	_hips.position.y = -0.35*drop+sin(idle*3.1)*0.006
	_hips.rotation = Vector3(-0.10,0,sway*0.03)
	_torso.rotation = Vector3(-0.30+sway*0.03,0,0.05)
	_head.rotation = Vector3(-0.22+sway*0.05,sin(idle*0.8)*0.2,0)
	var lying := 0.0
	if execution.x>=0.0:
		var style := int(execution.y)
		var time := execution.x
		var fear := smoothstep(0.0,0.35,time)
		_torso.rotation = _torso.rotation.lerp(Vector3(-0.02,0,0),fear)
		_head.rotation = _head.rotation.lerp(Vector3(0.30,sin(time*13.0)*0.05,0),fear)
		var beats: Array = Execution.STYLES[style][2]
		for i in beats.size():
			var since: float = time-float(beats[i])
			if since>0.0:
				var jolt := exp(-since*6.0)
				var side := 1.0 if i%2==0 else -1.0
				_head.rotation += Vector3(0.45,side*0.85,side*0.30)*jolt
				_torso.rotation += Vector3(0.30,side*0.30,side*0.12)*jolt
		if style==Execution.LONG:
			lying = smoothstep(0.60,0.98,time)
		var plea := (1.0-lying)*fear
		_reach_hand(0,Vector3(-0.17,0.34,-0.34),plea*0.9)
		_reach_hand(1,Vector3(0.17,0.34,-0.34),plea*0.9)
	else:
		_reach_hand(1,Vector3(0.02,0.16,-0.17),0.95)
		_reach_hand(0,Vector3(-0.17,-0.10,-0.22),0.8)
	for index in 2:
		_thighs[index].rotation = Vector3(lerpf(0.10,0.45+index*0.25,lying)+sin(drop*PI)*0.55,0,(-0.09 if index==0 else 0.09))
		_shins[index].rotation = Vector3(lerpf(-1.62,-0.75,lying)*drop-sin(drop*PI)*0.5,0,0)
	if lying>0.0:
		_hips.position.y = lerpf(_hips.position.y,-0.02,lying)
		rotation.x = lying*1.45
		position.y = lerpf(0.84,0.20,lying)
		_reach_hand(0,Vector3(-0.20,0.52,-0.26),lying*0.8)
		_reach_hand(1,Vector3(0.20,0.52,-0.26),lying*0.8)


func _pose_blunt(phase: float, idle: bool) -> void:
	var lift := smoothstep(0.10,0.32,phase) if idle else smoothstep(0.02,0.24,phase)
	var release := smoothstep(0.43,0.57,phase) if idle else smoothstep(0.25,0.39,phase)
	var rest := Vector3(0.24,0.21,-0.24)
	var lips := _head.to_global(Vector3(0.015,0.091,-0.119))
	var head_basis := _head.global_basis.orthonormalized()
	var mouth_roll := lips-head_basis.z*0.063
	var hand_at := to_local(mouth_roll+head_basis*Vector3(0.035,-0.03,-0.022))
	if _service_id == &"vip_cigar":
		hand_at = _torso.to_local(mouth_roll + head_basis * Vector3(0.012,-0.024,0.014))
	var hand := rest.lerp(hand_at,lift).lerp(rest,release)
	_reach_hand(1,hand,0.98)
	var lighter_at := mouth_roll+head_basis*Vector3(-0.012,-0.076,-0.050)
	var ignite := smoothstep(0.20,0.42,phase)*(1.0-smoothstep(0.57,0.74,phase))
	if not idle:
		_reach_hand(0,Vector3(-0.18,0.18,-0.24).lerp(to_local(lighter_at),ignite),0.98)
	if is_instance_valid(_service_model):
		var at_lips := lift*(1.0-release) if idle else lift
		var roll_at := to_global(rest+Vector3(0,0.03,-0.02)).lerp(mouth_roll,at_lips)
		var orientation := global_basis.orthonormalized().slerp(head_basis,at_lips)
		if _service_id == &"vip_cigar":
			var grip := _forearms[1].to_global(Vector3(0,-0.23,0))
			roll_at = grip + orientation * Vector3(-0.012,0.024,-0.014)
		preload("res://activity_prop.gd").pose_smoking(_service_model,orientation,roll_at,lighter_at,phase,idle,lips)


func _set_service_item(item: StringName) -> void:
	if item == _service_id:
		return
	if is_instance_valid(_service_model):
		_service_anchor.remove_child(_service_model)
		_service_model.queue_free()
		_service_model = null
	_service_id = item
	if item!=&"" and (item in [&"face_mask",&"wire_cutters",&"water_bottle",&"park_book",&"county_phone",&"vip_cigar",&"beer_bottle",&"spray_can",&"coffee_cup"] or String(item).begins_with("lounge_") or String(item).begins_with("bar_drink_") or not Catalog.item(item).is_empty()):
		_service_model = Props.pivot(_service_anchor, Vector3.ZERO)
		_service_model.scale = Vector3.ONE * 0.64
		preload("res://activity_prop.gd").build(_service_model,item)


## Setzt player.gd: Diese Figur trägt Waffen locker, solange sie nichts damit tut.
var relaxed := false
## Setzt player.gd beim Schuss: ohne Übergang anlegen, sonst käme die Leuchtspur aus der hängenden Hand.
var quick := false
var _loose_gun := false
var _melee_ready := 1.0


## Lange Waffen quer vor dem Körper, Mündung schräg nach unten; Pistolen hängen in der schwingenden Hand.
func _carry_low(share: float, stride: float) -> void:
	if is_instance_valid(_twin) or _weapon_style in [&"pistol",&"revolver"]:
		return
	var bob := Vector3(-stride*0.035,absf(stride)*0.022,-stride*0.030)
	var way := Vector3(-0.60,-0.46+stride*0.05,-0.62).normalized()
	_reach_hand(1,Vector3(0.20,0.10,-0.20)+bob,share)
	var frame := _torso.global_basis.orthonormalized()*Basis.looking_at(way,Vector3.UP)
	_held_pistol.global_basis = _held_pistol.global_basis.orthonormalized().slerp(frame,share)
	_reach_hand(0,_torso.to_local(_held_pistol.to_global(_held_parts.support)),share)


## Nahkampfwaffe: Haltungen in melee_input.gd.
func _pose_melee(fists: Vector3) -> void:
	if _carried_id==&"spy_watch":
		if fists.x==0.0 and fists.y>0.0:
			# Zielt über das linke Handgelenk, die rechte Hand stützt es.
			_reach_hand(0,Vector3(-0.02,0.53,-0.44),fists.y)
			_reach_hand(1,Vector3(0.09,0.40,-0.28),fists.y*0.95)
		elif absf(fists.y)>0.003 or fists.z>0.003:
			_pose_fists(fists)
		return
	if _melee_ready>=1.0:
		_ready_melee(fists)
		return
	# Locker in der Hand: Die Arme schwingen beim Gehen, die Waffe hängt nach vorn unten.
	var swing := [_arms[0].basis,_arms[1].basis,_forearms[0].basis,_forearms[1].basis]
	var turned := _hips.rotation
	_ready_melee(fists)
	var share := smoothstep(0.0,1.0,_melee_ready)
	var raised := _carry_anchor.global_basis.orthonormalized()
	var joints := [_arms[0],_arms[1],_forearms[0],_forearms[1]]
	for i in 4:
		joints[i].basis = (swing[i] as Basis).orthonormalized().slerp(joints[i].basis.orthonormalized(),share)
	_hips.rotation = turned.lerp(_hips.rotation,share)
	if _carried_id!=&"brass_knuckles":
		var hanging := _forearms[1].global_basis.orthonormalized()*Basis(Vector3.RIGHT,-1.12)
		_carry_anchor.global_basis = hanging.slerp(raised,share)
		if _carried_id==&"katanas" and is_instance_valid(_carry_twin):
			var other := _forearms[0].global_basis.orthonormalized()*Basis(Vector3.RIGHT,-1.12)
			_carry_twin.global_basis = other.slerp(_carry_twin.global_basis.orthonormalized(),share)


func _ready_melee(fists: Vector3) -> void:
	const Melee := preload("res://melee_input.gd")
	if _carried_id==&"brass_knuckles":
		for index in 2:
			_reach_hand(index,Melee.boxing(-1.0 if index==0 else 1.0,fists,true),1.0)
		_hips.rotation.y = -fists.x*fists.y*0.30
		return
	var left_blow := fists.x<0.0 and fists.y!=0.0
	var held := Melee.grip(_carried_id,Vector3(0,0,fists.z) if left_blow else fists,true)
	_reach_hand(1,held[0],1.0)
	var toward: Vector3 = held[1]
	if left_blow:
		if fists.y>0.0 and absf(fists.x)<0.95:
			_swing_arm(0,-1.0,minf(1.0,fists.y),absf(fists.x))
		else:
			_reach_hand(0,Vector3(-0.16+maxf(0.0,fists.y)*0.11,0.50,-0.28-maxf(0.0,fists.y)*0.26-minf(0.0,fists.y)*0.14),1.0)
	elif _carried_id==&"katanas":
		_reach_hand(0,held[0]*Vector3(-1,1,1),1.0)
		if is_instance_valid(_carry_twin):
			_carry_twin.global_basis = _torso.global_basis.orthonormalized()*Melee.hold(_carried_id,toward*Vector3(-1,1,1))
	elif Melee.two_handed(_carried_id):
		_reach_hand(0,held[0]-toward*Melee.SPACING,1.0)
	else:
		_reach_hand(0,Vector3(-0.21,0.20,-0.30).lerp(Vector3(-0.12,0.42,-0.30),fists.z),0.85)
	_carry_anchor.global_basis = _torso.global_basis.orthonormalized()*Melee.hold(_carried_id,toward)
	_hips.rotation.y = -fists.y*0.22
	_hips.rotation.x -= maxf(0.0,fists.y)*0.14


const Fight := preload("res://fight_motion.gd")
const Trail := preload("res://blade_trail.gd")
var _fight := []
var _fight_weight := 0.0
var _head_rest := 0.45
var _fight_time := 0.0
## Läuft von 1 nach 0, während die Schusswaffe wegstößt (gun_shove.gd).
var shove := 0.0
var _trails := []
var _edges := [Vector3.INF,Vector3.INF]
## Fußstellung im Kampf: links vor, rechts zurück.
var _split := 0.0
## 1 = Ellbogen am Körper statt nach außen (Boxhaltung).
var _elbows := 0.0


## Haltung und Schläge des Kampfmodus. Alles läuft durch einen Filter: Jede Haltung geht mit Schwung in die nächste über,
## auch wenn die Werte eines Mitspielers nur in Schritten ankommen.
func _pose_fight(delta: float, fists: Vector3, kick: float, pace: float, planted: float, crouch: float) -> void:
	var on := fists!=Vector3.ZERO
	if kick!=0.0 and _fight_weight>0.0:
		on = true
		fists = Vector3(0,0,0.8)
	_fight_weight = move_toward(_fight_weight,float(on),delta*(9.0 if on else 5.0))
	if _fight_weight<=0.0:
		if not _fight.is_empty():
			_head.position.y = _head_rest
		_fight = []
		_split = 0.0
		if not _trails.is_empty():
			for trail in _trails:
				trail.queue_free()
			_trails = []
		return
	_fight_time += delta
	var before := _fight
	var goal := Fight.sample(_carried_id,fists if on else Vector3(0,0,0.8),_fight_time)
	if _fight.is_empty():
		_fight = goal
	else:
		var blow := fists.y>=1.5
		_fight = Fight._mix(_fight,goal,1.0-exp(-delta*(44.0 if blow else 17.0)))
	var share := smoothstep(0.0,1.0,_fight_weight)
	if not goal[3].is_finite():
		_fight[3] = Vector3.INF
		_fight[4] = Vector3.INF
	var now := _fight
	_hips.rotation.y += now[5]*share
	_hips.rotation.x += now[7]*0.45*share
	_hips.position.y -= now[8]*share
	_torso.rotation.y += now[6]*share
	_torso.rotation.x += now[7]*0.55*share
	_head.rotation.y = clampf(_head.rotation.y-(now[5]+now[6])*0.9*share,-1.2,1.2)
	_head.rotation.x = clampf(_head.rotation.x-(now[7]*0.8+0.07)*share,-0.65,0.65)
	# Die Füße bleiben am Boden, während die Hüfte dreht und sinkt.
	_split = share*(1.0 if Fight.family(_carried_id) not in [&"blade",&"icepick",&"single"] else -1.0)
	var upright := _hips.basis.inverse()
	for index in 2:
		var leg := _step_leg(index,pace,planted,crouch,upright)
		_thighs[index].rotation = Vector3(leg.x,(0.30 if index==1 else -0.10)*-share,leg.y)
		_shins[index].rotation.x = leg.z
	var bare := Fight.family(_carried_id)==&"fists"
	_elbows = 2.0 if bare and fists.z>1.5 else 1.0 if bare else 0.55
	_reach_hand(1,now[1],share)
	var armed := _carry_anchor.visible and _carried_id in Catalog.Valuables.MELEE and _carried_id not in [&"brass_knuckles",&"spy_watch"]
	if now[3].is_finite():
		_reach_hand(0,now[3],share)
	elif armed:
		_reach_hand(0,now[1]-now[2]*Fight.SPACING,share)
	_elbows = 0.0
	if bare:
		# Kinn runter, Blick von unten herauf.
		_head.rotation.x = clampf(_head.rotation.x-0.13*share,-0.65,0.65)
		_head.position.y = _head_rest-0.022*share
	if not armed:
		return
	var frame := _torso.global_basis.orthonormalized()
	for i in 2:
		var hand: Node3D = _carry_anchor if i==0 else _carry_twin
		if not is_instance_valid(hand) or not now[2+i*2].is_finite():
			continue
		var held := Fight.turn(_carried_id,now[2+i*2],before[2+i*2] if not before.is_empty() else Vector3.INF,_edges[i],delta)
		_edges[i] = held[1]
		hand.global_basis = hand.global_basis.orthonormalized().slerp(frame*held[0],share)
	_trace(delta,fists)


## Schweif der Waffe, solange der Schlag schneidet.
func _trace(delta: float, fists: Vector3) -> void:
	if npc_render and not is_visible_in_tree():
		return
	var p := fists.y-2.0
	var hot := p>0.36 and p<0.66 and (fists.x>0.0 or fists.z>0.2 or Fight.Arms.in_hand(_carried_id,0).size()>0)
	if hot and _trails.is_empty():
		for anchor in [_carry_anchor,_carry_twin]:
			if is_instance_valid(anchor):
				var trail := Trail.new()
				trail.top_level = true
				add_child(trail)
				trail.global_transform = Transform3D.IDENTITY
				_trails.append(trail)
	for i in _trails.size():
		var anchor: Node3D = _carry_anchor if i==0 else _carry_twin
		if is_instance_valid(anchor):
			var length: float = Fight.Arms.length(_carried_id)
			_trails[i].feed(delta,anchor.global_transform*Vector3(0,0,-length*0.30),anchor.global_transform*Vector3(0,0,-length),hot,Fight.Arms.blade(_carried_id))


func _pose_fists(fists: Vector3, crouch := 0.0) -> void:
	var weight := clampf(maxf(fists.z, absf(fists.y)) + 0.23, 0.0, 1.0)
	for index in range(2):
		var side := -1.0 if index == 0 else 1.0
		var swing := fists.y if side == signf(fists.x) else 0.0
		var extension := maxf(0.0, swing)
		var windup := minf(0.0, swing)
		_arms[index].rotation = _arms[index].rotation.lerp(Vector3(0.58 + extension * 0.81 + windup * 0.56, -side * extension * 0.24, -side * (0.32 + extension * 0.22)), weight)
		_forearms[index].rotation.x = lerpf(_forearms[index].rotation.x, 1.31 + fists.z * 0.35 - extension * 0.79, weight)
		if extension > 0.0 and absf(fists.x) < 0.95:
			_swing_arm(index, side, minf(1.0, extension), absf(fists.x))
			continue
		if fists.z > 0.0:
			var held := fists.x * 0.17 if fists.y == 0.0 and fists.z > 0.9 else 0.0
			_reach_hand(index, Vector3(side * 0.14 + held, 0.595 + side * 0.028 - crouch * 0.12 - maxf(0.0,_guard_lift) * 0.42 - minf(0.0,_guard_lift) * 0.16, -0.21 - absf(_guard_lift) * 0.08), fists.z)
	_hips.rotation.y = -fists.x * fists.y * 0.18


var _head_turn := 0.0


## Tritt nach vorn mit rechts: negativ zieht er das Knie an, positiv streckt er durch.
func _pose_kick(out: float) -> void:
	var lift := smoothstep(0.0,0.45,absf(out))
	var push := clampf(out,0.0,1.0)
	_hips.rotation.x += 0.16*lift+0.10*push
	_hips.rotation.y += 0.28*push
	_hips.position.y -= 0.03*lift
	_torso.rotation.x += 0.10*lift+0.18*push
	_head.rotation.x -= 0.20*lift
	_thighs[1].rotation = Vector3(lerpf(1.35*lift,1.42,push),0,-0.05)
	_shins[1].rotation.x = lerpf(-1.75*lift,-0.10,push)
	_thighs[0].rotation = Vector3(-0.22*lift-0.10*push,0,-0.06)
	_shins[0].rotation.x = -0.16*lift


## Faustkampf (county_brawl.gd CODE): Haken von der Seite, Aufwärtshaken von unten, Schlag von oben.
func _swing_arm(index: int, side: float, out: float, kind: float) -> void:
	var arc := sin(PI * out)
	var rest := Vector3(side * 0.16, 0.48, -0.26)
	if kind > 0.7:
		_reach_hand(index, rest.lerp(Vector3(-side * 0.05, 0.53, -0.47), out) + Vector3(side * 0.20 * arc, 0, 0), 1.0)
		_torso.rotation.y += side * 0.45 * out
	elif kind > 0.5:
		_reach_hand(index, rest.lerp(Vector3(side * 0.02, 0.66, -0.42), out) + Vector3(side * 0.03 * arc, -0.36 * arc, 0.03 * arc), 1.0)
		_torso.rotation.x += 0.14 * out - 0.26 * arc
		_torso.rotation.y += side * 0.22 * out
	else:
		_reach_hand(index, rest.lerp(Vector3(side * 0.02, 0.50, -0.50), out) + Vector3(0, 0.36 * arc, 0.05 * arc), 1.0)
		_torso.rotation.x -= 0.15 * out


func _pose_weapon_action(kit: int, progress: float) -> void:
	var chamber: Node3D = _held_parts.magazine
	var feed: Node3D = _held_parts.feed_mount
	var slide: Node3D = _held_parts.slide
	var front: Node3D = _held_parts.get("front")
	feed.show()
	chamber.position = _mag_rest
	chamber.rotation = Vector3.ZERO
	slide.position = _slide_rest
	for joint: String in _held_parts.rests:
		if joint != "magazine" and (joint != "slide" or _weapon_style != &"revolver"):
			_held_parts[joint].transform = _held_parts.rests[joint]
	for i in _held_parts.rounds.size() if _held_parts.has("rounds") else 0:
		_held_parts.rounds[i].transform = _held_parts.round_rests[i]
		_held_parts.rounds[i].visible = _weapon_style == &"break" and not npc_render
	_held_pistol.rotation = Vector3(-1.40, 0.0, 0.0)
	if is_instance_valid(_twin):
		_twin_parts.magazine.transform = chamber.transform
	if (kit & 12) == 0:
		_gun_dropped = false
		return
	if is_instance_valid(_twin):
		_pose_pair(kit,progress,chamber)
		return
	# Dieselbe Bewegung wie in der Ich-Ansicht (gun_motion.gd), vor der Brust ausgeführt.
	var worn: StringName = Catalog.decode_parts(kit >> 4).magazine if (kit & 4) != 0 else &""
	var what := Motion.kind(_weapon_id, _weapon_style, worn, _weapon_style in Catalog.BOX_PROFILES)
	var act: StringName = &"inspect" if (kit & 4) == 0 else &"reload_shell" if worn == &"" and _weapon_style in [&"pump",&"tube"] else &"reload"
	var plan := Motion.plan(what, act)
	var lift := smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.90, 1.0, progress))
	_head.rotation.x -= 0.20 * lift
	var at: Vector3 = Motion.sample(plan.at, progress) if plan.has("at") else Motion.SHELL_AT
	var turn: Vector3 = Motion.sample(plan.turn, progress) if plan.has("turn") else Motion.SHELL_TURN
	var sidearm := _weapon_style in [&"pistol",&"revolver"]
	_reach_hand(1, (Vector3(0.12,0.30,-0.36) if sidearm else Vector3(0.09,0.19,-0.20)) + at * 0.7, lift)
	var aimed := _torso.global_basis.orthonormalized() * Basis.from_euler(turn)
	if plan.has("spin"):
		aimed = aimed * Basis(Vector3.RIGHT, Motion.sample(plan.spin, progress))
	_held_pistol.global_basis = _held_pistol.global_basis.orthonormalized().slerp(aimed, smoothstep(0.0, 0.7, lift))
	var back := _geometry.global_transform.affine_inverse() * _torso.global_transform
	var hand := Motion.drive(_held_parts, _geometry, plan, progress, {&"rest": _held_parts.support, &"pocket": back * Vector3(-0.23, -0.063, 0.035), &"away": back * Vector3(-0.20, 0.06, -0.22)})
	_reach_hand(0, _torso.to_local(_geometry.to_global(hand)), lift)
	if progress < 0.1:
		_gun_dropped = false
	elif not _gun_dropped and act == &"reload" and plan.has("drop") and progress >= plan.drop:
		_gun_dropped = true
		var falling: Array = [feed] if plan.get("take", Motion.FEED) == Motion.FEED else _held_parts.rounds if not npc_render else []
		for part: Node3D in falling:
			var copy := part.duplicate() as Node3D
			copy.show()
			Debris.spawn(get_parent().get_parent().get_parent(), copy, part.global_transform, -global_basis.x * 0.65 + Vector3.DOWN * 0.78,
				Vector3(6, 3, 5), Vector3(0.08, 0.15, 0.09) if part == feed else Vector3(0.03,0.03,0.06), Debris.MAGAZINE_LIFETIME, "DiscardedMagazine")


## Zwei Waffen: beide Hände vor die Brust, Bewegung wie in der Ich-Ansicht (pair_motion.gd).
func _pose_pair(kit: int, progress: float, chamber: Node3D) -> void:
	const Pair := preload("res://pair_motion.gd")
	var move := Pair.pose(&"reload" if (kit & 4)!=0 else &"inspect",progress)
	var lift: float = move.weight
	chamber.position.x -= 0.066*float(move.open)
	chamber.rotation.z = move.roll
	var other: Node3D = _twin_parts.magazine
	other.position = Vector3(_mag_rest.x*2.0-chamber.position.x,chamber.position.y,chamber.position.z)
	other.rotation.z = -chamber.rotation.z
	_head.rotation.x -= 0.16*lift
	for hand in [1,0]:
		var side := 1.0 if hand==1 else -1.0
		_reach_hand(hand,Vector3(side*(0.19+move.at.x),0.30+move.at.y,-0.36+move.at.z),lift)
		var gun: Node3D = _held_pistol if hand==1 else _twin
		var aimed := _torso.global_basis.orthonormalized()*Basis.from_euler(Vector3(move.turn.x,side*move.turn.y,side*move.turn.z))*Basis(Vector3.RIGHT,move.spin)
		if hand==0:
			_twin.rotation = Vector3(-1.40,0,0)
		gun.global_basis = gun.global_basis.orthonormalized().slerp(aimed,smoothstep(0.0,0.6,lift))


static func build_phone_prop(root: Node3D) -> void:
	preload("res://activity_prop.gd").build(root,&"county_phone")


func _pose_phone(progress: float,prop: Node3D) -> void:
	var lift := smoothstep(0.0,0.18,progress)*(1.0-smoothstep(0.78,1.0,progress))
	var swipe := sin(progress*TAU*4.0)
	var grip := Vector3(-0.13,0.12,-0.19).lerp(Vector3(-0.10,0.33,-0.31),lift)
	_reach_hand(0,grip,lift)
	_reach_hand(1,Vector3(-0.025+swipe*0.029,grip.y+0.03,grip.z-0.007),lift*0.81)
	_head.rotation.x = lerpf(_head.rotation.x,-0.39,lift*0.83)
	if is_instance_valid(prop):
		prop.visible = lift>0.065
		prop.global_position = _forearms[0].to_global(Vector3(0,-0.234,0))
		prop.global_basis = global_basis*Basis(Vector3.RIGHT,0.48)*0.84


func pose_train_passenger(delta: float, activity: int, lift: float, prop: Node3D) -> void:
	if activity==3:
		animate(delta,Vector2.ZERO,true,0.0,0.0,0.0,0,1.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(-1,-12))
		_pose_phone(0.20+lift*0.58,prop)
		return
	var reading := activity==2
	var drinking := activity==0
	animate(delta,Vector2.ZERO,true,(-0.26 if reading else 0.0)+lift*(0.16 if drinking else -0.07),
		0.0,0.0,0,1.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(-1,-12))
	var lap := Vector3(-0.14,0.07,-0.23)
	var mouth := Vector3(-0.045,0.46,-0.20)
	var reach := lap.lerp(Vector3(-0.11,0.22,-0.27) if reading else mouth,lift)
	_reach_hand(0,reach,1.0)
	_reach_hand(1,Vector3(0.10,reach.y,reach.z) if reading else Vector3(0.15,0.03,-0.25),0.94)
	var grip := _forearms[0].to_global(Vector3(0,-0.234,0))
	if reading:
		grip = (grip+_forearms[1].to_global(Vector3(0,-0.234,0)))*0.5
	var tilt := lerpf(0.05,1.25,lift) if drinking else -0.22-lift*0.23
	prop.global_transform = Transform3D(global_basis*Basis(Vector3.RIGHT,tilt),grip)



func pose_mafia_rider(delta: float, side: float, aim: Vector2, firing: bool, weapon: StringName) -> void:
	var kit := (1|Catalog.AIM_KIT) if firing else 0
	var grip := 0 if side>0.0 else 1
	animate(delta,Vector2.ZERO,true,aim.x,aim.y,0.0,kit,0.0,weapon,0.0,-1.0,
		Vector3.ZERO,Vector2(-1,0),&"",Vector2.ZERO,0.0,false,1-grip)
	_reach_hand(grip,Vector3(-side*0.20,0.31,0.02),1.0)
	if firing:
		_reach_hand(1-grip,Vector3(side*0.27,0.29,-0.32),0.93)
		_held_pistol.global_basis = global_basis*Basis.from_euler(Vector3(aim.x,aim.y,-side*0.08))
	else:
		_reach_hand(1-grip,Vector3(side*0.13,0.15,-0.23),0.72)
	_torso.rotation.z = -side*0.10
	_thighs[0].rotation.x = 0.12
	_thighs[1].rotation.x = 0.12


func _reach_hand(index: int, target: Vector3, weight: float) -> void:
	var arm := _arms[index]
	var forearm := _forearms[index]
	var shoulder := arm.position
	var ray := target - shoulder
	var inward := ray.normalized()
	if inward.is_zero_approx():
		return
	var upper_length := absf(forearm.position.y)
	var lower_length := 0.226
	var distance := clampf(ray.length(), 0.06, upper_length + lower_length - 0.005)
	var projection := (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var flank := -1.0 if index==0 else 1.0
	# Ellbogen nach außen, am Körper oder (Block) vor der Brust zusammen.
	var out := Vector3(flank,-0.45,0.15).lerp(Vector3(flank*0.42,-1.0,0.10),minf(1.0,_elbows)).lerp(Vector3(-flank*0.95,-0.85,-0.75),clampf(_elbows-1.0,0.0,1.0)).slide(inward).normalized()
	var elbow := shoulder + inward * projection + out * sqrt(maxf(0.0, upper_length * upper_length - projection * projection))
	var shoulder_pose := _arm_basis(elbow - shoulder)
	var forearm_pose := _arm_basis(shoulder + inward * distance - elbow)
	arm.basis = arm.basis.orthonormalized().slerp(shoulder_pose, weight)
	forearm.basis = forearm.basis.orthonormalized().slerp(shoulder_pose.inverse() * forearm_pose, weight)


## Nur noch ein Arm: ausgestreckt zielen, ohne stützende Hand.
func aim_one_handed(hand: int, aim: Vector2) -> void:
	var side := -1.0 if hand==0 else 1.0
	var way := Basis.from_euler(Vector3(aim.x,aim.y,0))*Vector3.FORWARD
	_reach_hand(hand,Vector3(side*0.10,0.36,0.0)+way*0.60,1.0)
	_held_pistol.global_basis = global_basis.orthonormalized()*Basis.from_euler(Vector3(aim.x,aim.y,0))
	_seat_grips(hand)


## Mitte des Griffs an jeder Waffe (gleich für alle Modelle) und die Faust am Unterarm.
const GRIP := Vector3(0,-0.052,0.018)
const FIST := Vector3(0,-0.236,-0.012)


## Waffe gerade in Blickrichtung: Langwaffen mit dem Schaft an der Schulter, Raketenwerfer darauf, Pistolen beidhändig
## vor dem Körper. Die rechte Hand greift den Griff, die linke den Vorderschaft, so weit der Arm reicht.
func _shoulder_gun(pitch: float, stride: float, share: float) -> void:
	if share<=0.001:
		return
	var face := global_basis.orthonormalized()
	var aim := _aim_weight
	var rush := _run_weight*(1.0-aim)
	var sidearm := _weapon_style in [&"pistol",&"revolver"]
	var bob := Vector3(-stride*0.012,absf(stride)*0.014,0)*(1.0-aim*0.7)
	if is_instance_valid(_twin):
		for hand in [1,0]:
			var side := 1.0 if hand==1 else -1.0
			var way := face*Basis.from_euler(Vector3(lerpf(-0.22,pitch,aim),0,0))
			_reach_hand(hand,Vector3(side*lerpf(0.20,0.15,aim),lerpf(0.30,0.47,aim),lerpf(-0.34,-0.50,aim))+bob,share)
			var gun: Node3D = _held_pistol if hand==1 else _twin
			gun.global_basis = gun.global_basis.orthonormalized().slerp(way,share)
		return
	var turn: Vector3
	var at: Vector3
	if sidearm:
		turn = Vector3(lerpf(-0.30,pitch,aim),0,0)
		at = Vector3(0.09,0.33,-0.36).lerp(Vector3(0.045,0.52,-0.47),aim)
	elif _weapon_style==&"launcher":
		turn = Vector3(lerpf(0.22,pitch,aim),0,0)
		at = Vector3(0.215,0.545,-0.19)
	else:
		turn = Vector3(-0.34,0.30,0).lerp(Vector3(pitch,0,0),aim)
		at = Vector3(0.150,0.36,-0.245).lerp(Vector3(0.118,0.478,-0.285),aim)
	if rush>0.0 and _weapon_style!=&"launcher":
		turn = turn.lerp(Vector3(-0.42,0.95,0) if not sidearm else Vector3(-0.55,0.35,0),rush)
		at = at.lerp(Vector3(0.17,0.24,-0.25),rush)
	at += bob
	if shove>0.0:
		# Wegstoßen: Waffe quer vor die Brust und mit beiden Armen nach vorn, der Oberkörper geht mit.
		var past := 1.0-shove
		var out := smoothstep(0.10,0.32,past)*(1.0-smoothstep(0.42,1.0,past))
		turn = turn.lerp(Vector3(0.10,1.15,0.0),out)
		at = at.lerp(Vector3(0.10,0.44,-0.50),out)
		_torso.rotation.x -= 0.24*out
		_torso.rotation.y += 0.20*out
	var way := face*Basis.from_euler(turn)
	var frame := Transform3D(way,_torso.to_global(at))
	_reach_hand(1,_torso.to_local(frame*GRIP),share)
	var hold := Vector3(-0.026,-0.056,-0.012)
	if not sidearm:
		# So weit vorn, wie der linke Arm noch reicht.
		var far: float = _held_parts.support.z
		var shoulder := _arms[0].position
		var reach := absf(_forearms[0].position.y)+0.215
		hold = Vector3(-0.008,0.012 if _weapon_style!=&"launcher" else -0.045,far)
		while hold.z<-0.12 and _torso.to_local(frame*hold).distance_to(shoulder)>reach:
			hold.z += 0.02
	_reach_hand(0,_torso.to_local(frame*hold),share)
	_held_pistol.global_basis = _held_pistol.global_basis.orthonormalized().slerp(way,share)
	if not sidearm:
		_head.rotation.z -= 0.13*aim*share


## Der Griff sitzt immer genau in der Faust, egal wie die Waffe gerade gedreht ist.
func _seat_grips(hand := 1) -> void:
	_held_pistol.global_position = _forearms[hand].to_global(FIST)-_held_pistol.global_basis*GRIP
	if is_instance_valid(_twin):
		_twin.global_position = _forearms[0].to_global(FIST)-_twin.global_basis*GRIP


func _arm_basis(toward: Vector3) -> Basis:
	var up := -toward.normalized()
	var axis := Vector3.RIGHT if absf(up.dot(Vector3.BACK)) > 0.98 else Vector3.BACK
	var back := axis.slide(up).normalized()
	return Basis(up.cross(back), up, back)


func muzzle_position(fallback: Vector3, weapon: StringName, suppressed: bool) -> Vector3:
	if _held_pistol.visible and weapon == _weapon_id and is_instance_valid(_geometry):
		return _geometry.to_global(Models.muzzle_offset(_held_parts, suppressed))
	return fallback


func ejection_position(fallback: Vector3, weapon: StringName) -> Vector3:
	if _held_pistol.visible and weapon == _weapon_id and is_instance_valid(_geometry):
		return _geometry.to_global(Vector3(0.039, 0.069, -0.095))
	return fallback


var _taser: Node3D


## Gelber Taser statt der Dienstwaffe in der Hand (county_traffic_stop.gd).
func show_taser(drawn: bool) -> void:
	if drawn and not _taser:
		_taser = Props.pivot(_held_pistol,Vector3.ZERO)
		var yellow := Props.material("#f2c21d",0.05,0.5)
		var black := Props.material("#1b1d20",0.1,0.6)
		Props.box(_taser,Vector3(0.036,0.046,0.150),Vector3(0,0.034,-0.050),yellow)
		Props.box(_taser,Vector3(0.034,0.105,0.044),Vector3(0,-0.030,0.012),black)
		Props.box(_taser,Vector3(0.042,0.040,0.034),Vector3(0,0.034,-0.138),black)
		for part: MeshInstance3D in _taser.find_children("*","MeshInstance3D",true,false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _taser:
		_taser.visible = drawn
		if is_instance_valid(_geometry):
			_geometry.visible = not drawn


var _finish := {}
var _twin: Node3D
var _twin_geometry: Node3D
var _twin_parts := {}


## Lackierung der Waffe in der Hand. Beim nächsten Bild wird das Modell neu gebaut, wenn sie sich ändert.
func set_finish(paint: Dictionary) -> void:
	if paint!=_finish:
		_finish = paint.duplicate()
		_weapon_id = &""


## Revolver beim Rennen: Mündung in den Himmel. Einzeln schwingt der linke Arm frei mit.
func _raise_revolver(stride: float) -> void:
	var up := _run_weight*(1.0-_aim_weight)*(1.0-_air_weight*0.4)
	if up<0.01:
		return
	var sky := _torso.global_basis.orthonormalized()*Basis.looking_at(Vector3(0,1,0.10),Vector3.BACK)
	for hand in [1,0]:
		if hand==0 and not is_instance_valid(_twin):
			var swing := -stride*_step_direction.y
			_arms[0].rotation = _arms[0].rotation.lerp(Vector3(-swing*0.91,0,-0.08),up)
			_forearms[0].rotation.x = lerpf(_forearms[0].rotation.x,0.75,up)
			continue
		var side := 1.0 if hand==1 else -1.0
		_reach_hand(hand,Vector3(side*0.42,0.47+absf(stride)*0.03,-0.15),up)
		var gun: Node3D = _held_pistol if hand==1 else _twin
		gun.global_basis = gun.global_basis.orthonormalized().slerp(sky,up)


func _show_weapon(weapon: StringName, kit: int) -> void:
	if _weapon_id != weapon:
		if is_instance_valid(_geometry):
			_held_pistol.remove_child(_geometry)
			_geometry.queue_free()
		_geometry = Props.pivot(_held_pistol, Vector3.ZERO)
		_held_parts = Models.build(_geometry, weapon, _finish)
		_weapon_id = weapon
		if is_instance_valid(_twin):
			_twin.get_parent().remove_child(_twin)
			_twin.queue_free()
			_twin = null
		if weapon in Catalog.PAIRS:
			_twin = Props.pivot(_forearms[0], Vector3(-0.012,-0.240,-0.032))
			_twin_geometry = Props.pivot(_twin, Vector3.ZERO)
			_twin_parts = Models.build(_twin_geometry, weapon, _finish)
		_weapon_style = Catalog.weapon(weapon).style
		_mag_rest = _held_parts.magazine.position
		_feed_rest = _held_parts.feed_mount.position
		_slide_rest = _held_parts.slide.position
	_kit = kit
	Models.show_parts(_held_parts, Catalog.decode_parts(kit >> 4))
	if is_instance_valid(_twin):
		Models.show_parts(_twin_parts, Catalog.decode_parts(kit >> 4))
	if npc_render and not _geometry.has_meta("batched"):
		# Die Waffe einer NPC-Figur ist ein einziges Mesh, das sich alle Träger derselben Waffe teilen.
		var look := "npc/%s/%d/%s" % [weapon,kit,str(_finish) if not _finish.is_empty() else ""]
		Props.fuse(_geometry,look)
		if is_instance_valid(_twin):
			Props.fuse(_twin_geometry,look)
		_geometry.set_meta("batched",true)


## Ersetzt die Box-Materialien durch die Stofftexturen (character_skin.gd). Mehrfach aufrufbar,
## z. B. nachdem neue Kleidung angehängt wurde. Waffen in der Hand bleiben unverändert.
func texture_up() -> void:
	textured = true
	if not has_meta("joint_rest"):
		Coat.remember(self)
	CrewBody.dress(self)
	Fabric.apply(self, _held_pistol, _vest_root)


func _pivot(parent: Node3D, placement: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = placement
	return joint


func _material(color: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.85
	return surface
