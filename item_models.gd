extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Clothes := preload("res://wearable_models.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Weapons := preload("res://weapon_models.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const Optics := preload("res://weapon_optics.gd")


static func _basketball(root: Node3D) -> void:
	var shape := SphereMesh.new()
	shape.radius = 0.12
	shape.height = 0.24
	shape.radial_segments = 24
	shape.rings = 12
	Props.piece(root,shape,Vector3.ZERO,Props.material("#d87332"))
	var seam := TorusMesh.new()
	seam.inner_radius = 0.1185
	seam.outer_radius = 0.1215
	seam.rings = 24
	seam.ring_segments = 4
	var black := Props.material("#302420")
	Props.piece(root,seam,Vector3.ZERO,black)
	Props.piece(root,seam,Vector3.ZERO,black).rotation.x = PI/2.0
	Props.piece(root,seam,Vector3.ZERO,black).rotation.z = PI/2.0


static func build(root: Node3D, id: StringName, held := false) -> void:
	if String(id).begins_with("vault_note_"):
		Props.box(root,Vector3(.16,.008,.11),Vector3.ZERO,Props.material("#eee2b8"))
		var ink := Label3D.new()
		ink.text = String(id).right(4)
		ink.font_size = 36
		ink.pixel_size = .0011
		ink.modulate = Color("#283245")
		ink.outline_size = 0
		ink.position.y = .005
		ink.rotation.x = -PI/2
		root.add_child(ink)
	elif id==&"dollar_coin":
		var gold := Props.material("#d5a649",0.67,0.34)
		Props.cylinder(root,0.032,0.008,Vector3.ZERO,gold)
		Props.cylinder(root,0.022,0.002,Vector3.UP*0.004,Props.material("#9b742d",0.52))
	elif id==&"loot_bag":
		var canvas := Props.material("#394b3b")
		Props.box(root,Vector3(0.49,0.23,0.31),Vector3.ZERO,canvas)
		Props.box(root,Vector3(0.42,0.07,0.27),Vector3.UP*0.12,canvas)
		var strap := Props.material("#252a25")
		for x in [-0.14,0.14]:
			Props.box(root,Vector3(0.036,0.23,0.019),Vector3(x,0,0.163),strap)
		Props.box(root,Vector3(0.16,0.028,0.05),Vector3.UP*0.17,strap)
	elif id==&"basketball":
		_basketball(root)
	elif Catalog.Valuables.ITEMS.has(id):
		Catalog.Valuables.model(root,id)
	elif Catalog.CarMods.is_mod(id):
		preload("res://car_mod_rig.gd").build_item(root,id)
	elif id == &"primary_ammo":
		_primary_ammo(root)
	elif Catalog.AMMO.has(id):
		_ammo(root, id)
	elif id == &"hawaiian_shirt":
		_shirt(root, held)
	elif Outfits.item(id).get("slot")==&"watch":
		var wrist := Props.pivot(root,Vector3.ZERO)
		wrist.scale = Vector3.ONE*1.5
		Clothes.watch(wrist,id)
	elif Outfits.item(id).get("slot")==&"headwear" and Outfits.item(id).has("form"):
		Clothes.hat(Props.pivot(root,Vector3(0,-0.30,0)),id)
	elif Outfits.item(id).get("slot")==&"pants":
		var denim := Props.material(Outfits.item(id).color)
		Props.box(root,Vector3(0.17,0.045,0.20),Vector3.ZERO,denim)
		Props.box(root,Vector3(0.165,0.030,0.12),Vector3(0,0.036,-0.035),denim)
		Props.box(root,Vector3(0.174,0.020,0.022),Vector3(0,0.030,0.092),Props.material("#3a2a1c"))
	elif Outfits.item(id).get("slot")==&"shoes":
		for side in [-1,1]:
			var shoe := Props.material(Outfits.item(id).color)
			Props.box(root,Vector3(0.068,0.050,0.090),Vector3(side*0.046,0.030,0.038),shoe)
			Props.box(root,Vector3(0.068,0.034,0.110),Vector3(side*0.046,0.020,-0.040),shoe)
			Props.box(root,Vector3(0.074,0.014,0.196),Vector3(side*0.046,-0.002,-0.002),Props.material(Outfits.item(id).sole))
	elif Outfits.item(id).get("slot")==&"shirt":
		var textile := Props.material(Outfits.item(id).color)
		Props.box(root,Vector3(0.20,0.07,0.15),Vector3.ZERO,textile)
		Props.box(root,Vector3(0.16,0.016,0.15),Vector3(0,0.037,0.01),textile)
	elif id==&"vespers_hat":
		var silk := Props.material("#20191e")
		Props.cylinder(root,0.15,0.024,Vector3.UP*-0.06,silk)
		Props.taper(root,0.105,0.098,0.19,1.0,Vector3.UP*0.04,silk)
		Props.cylinder(root,0.107,0.03,Vector3.UP*-0.03,Props.material("#542b36"))
	elif Outfits.item(id).get("slot")==&"mask":
		var face := Props.pivot(root,Vector3.ZERO)
		if not held:
			face.rotation.x = -PI*0.5
		var cloth := Clothes.mask(face,id)
		if not Outfits.item(id).get("full",false):
			Props.box(face,Vector3(0.246,0.091,0.086),Vector3.ZERO,cloth)
	elif Outfits.item(id).get("slot")==&"gloves":
		Clothes.gloves(root,id)
	elif Outfits.item(id).get("slot")==&"eyewear":
		if not held:
			root.rotation.x = PI * 0.5
		Clothes.glasses(root,id)
	elif Outfits.item(id).get("slot") == &"vest":
		var folded := Props.pivot(root, Vector3.ZERO)
		folded.scale = Vector3.ONE * (0.66 if held else 0.72)
		folded.rotation.x = PI * 0.5 if not held else -0.10
		folded.position.y = -0.106 if held else 0.0
		Clothes.vest(folded, id)
	elif id in Catalog.SLOT_PARTS[&"sight"]:
		Optics.build_loot(root, id)
	elif Catalog.PARTS.has(id):
		_attachment(root, id)
	elif VehicleParts.is_part(id):
		_vehicle_part(root, VehicleParts.base_id(id), held)
	elif id==&"smoke_grenade" or id==&"flashbang":
		var tin := Props.material("#6f8466" if id==&"smoke_grenade" else "#3c4246",0.35,0.5)
		Props.cylinder(root,0.034,0.125,Vector3.ZERO,tin)
		Props.cylinder(root,0.036,0.022,Vector3(0,0.028,0),Props.material("#e7e2d4" if id==&"smoke_grenade" else "#e0b23a"))
		Props.cylinder(root,0.017,0.030,Vector3(0,0.076,0),Props.material("#343737"))
		Props.box(root,Vector3(0.012,0.075,0.018),Vector3(0.034,0.040,0),Props.material("#9aa3a6",0.6,0.4))
	elif id==&"ammo_rocket":
		for side in [-1,1]:
			var shell := Props.cylinder(root,0.032,0.24,Vector3(side*0.045,0,0),Props.material("#4b5340",0.3,0.6))
			shell.rotation.x = PI*0.5
			Props.taper(root,0.005,0.038,0.11,1.0,Vector3(side*0.045,0,-0.17),Props.material("#7a2f22")).rotation.x = -PI*0.5
	elif id==&"ammo_arrow":
		for k in 3:
			var shaft := Node3D.new()
			root.add_child(shaft)
			shaft.position = Vector3((k-1)*0.022,0.004*(k%2),0)
			preload("res://more_guns.gd").bolt(shaft)
	elif id==&"ammo_flare":
		for side in [-1,1]:
			Props.cylinder(root,0.024,0.085,Vector3(side*0.028,0,0),Props.material("#d8442c",0.0,0.6))
			Props.cylinder(root,0.026,0.020,Vector3(side*0.028,-0.040,0),Props.material("#c79a45",0.7,0.3))
			Props.cylinder(root,0.0245,0.012,Vector3(side*0.028,0.022,0),Props.material("#efe6cf"))
	elif id==&"gas_cartridge":
		Props.cylinder(root,0.040,0.135,Vector3.ZERO,Props.material("#c8452e",0.35,0.45))
		Props.cylinder(root,0.041,0.030,Vector3(0,-0.018,0),Props.material("#efe6cf"))
		Props.taper(root,0.014,0.040,0.030,1.0,Vector3(0,0.082,0),Props.material("#c8452e",0.35,0.45))
		Props.cylinder(root,0.011,0.024,Vector3(0,0.106,0),Props.material("#b48a4a",0.7,0.35))
	elif id == &"molotov":
		var bottle := Props.material("#4f7a3a",0.1,0.12)
		Props.cylinder(root,0.040,0.150,Vector3(0,-0.02,0),bottle)
		Props.taper(root,0.015,0.040,0.050,1.0,Vector3(0,0.080,0),bottle)
		Props.cylinder(root,0.015,0.055,Vector3(0,0.130,0),bottle)
		Props.cylinder(root,0.041,0.055,Vector3(0,-0.02,0),Props.material("#e8ddc2"))
		var rag := Props.box(root,Vector3(0.020,0.075,0.016),Vector3(0.010,0.180,0),Props.material("#cfc3a6",0.0,0.95))
		rag.rotation.z = -0.35
		var ember := Props.material("#ffae3a")
		ember.emission_enabled = true
		ember.emission = Color("#ff8a2a")
		ember.emission_energy_multiplier = 1.8
		Props.box(root,Vector3(0.022,0.022,0.018),Vector3(0.026,0.220,0),ember)
	elif id == &"grenade":
		var body := Props.material("#626752", 0.23)
		Props.ellipsoid(root, Vector3(0.055, 0.068, 0.055), Vector3.ZERO, body)
		Props.box(root, Vector3(0.042, 0.023, 0.041), Vector3(0, 0.060, 0), Props.material("#343737"))
	elif Catalog.WEAPONS.has(id):
		Weapons.build(root, id)


static func _vehicle_part(root: Node3D, id: StringName, held: bool) -> void:
	var metal := Props.material("#858f8b", 0.62)
	var dark := Props.material("#333f41", 0.22)
	match id:
		&"tires":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.092
			ring.outer_radius = 0.156
			var wheel := Props.piece(root, ring, Vector3(0, 0.037, 0), dark)
			wheel.scale.y = 0.82
			Props.cylinder(root, 0.094, 0.056, Vector3(0, 0.037, 0), metal)
		&"fuel_can":
			var red := Props.material("#ab4133", 0.35)
			Props.box(root, Vector3(0.26, 0.34, 0.14), Vector3.UP * 0.10, red)
			Props.box(root, Vector3(0.12, 0.025, 0.035), Vector3(0.01, 0.31, 0), red)
			for x in [-0.054, 0.069]:
				Props.box(root, Vector3(0.019, 0.055, 0.033), Vector3(x, 0.284, 0), red)
			Props.cylinder(root, 0.032, 0.035, Vector3(-0.08, 0.285, 0), dark)
		&"engine_block":
			Props.box(root, Vector3(0.36, 0.20, 0.32), Vector3(0, 0.055, 0), dark)
			for x in [-0.13, 0.13]:
				Props.box(root, Vector3(0.11, 0.085, 0.30), Vector3(x, 0.18, 0), metal)
			for x in [-0.12, 0, 0.11]:
				var pulley := Props.cylinder(root, 0.045, 0.028, Vector3(x, 0.075, -0.171), metal)
				pulley.rotation.x = PI * 0.5
		&"fuel_line":
			var pipe := Props.cylinder(root, 0.019, 0.30, Vector3.ZERO, metal)
			pipe.rotation.z = PI * 0.5
			for x in [-0.14, 0.14]:
				Props.cylinder(root, 0.026, 0.07, Vector3(x, 0.025, 0), dark)
		&"windshield",&"windows":
			var clear := Props.material("#a9d3dc",0.0,0.1)
			clear.albedo_color.a = 0.42
			clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			for i in 1 if id==&"windshield" else 3:
				var sheet := Props.box(root,Vector3(0.40 if id==&"windshield" else 0.26,0.20,0.010),Vector3(0,0.09,(i-1)*0.045 if id==&"windows" else 0.0),clear)
				sheet.rotation.x = -0.25
				Props.box(root,Vector3(0.42 if id==&"windshield" else 0.28,0.012,0.016),Vector3(0,-0.012,0.024+((i-1)*0.045 if id==&"windows" else 0.0)),dark)
		&"spark_plug":
			var axle := Props.cylinder(root, 0.023, 0.15, Vector3.ZERO, metal)
			var ceramic := Props.cylinder(root, 0.025, 0.083, Vector3(0, 0.02, 0), Props.material("#eee3cd"))
			if not held:
				axle.rotation.x = PI * 0.5
				ceramic.rotation.x = PI * 0.5
				ceramic.position = Vector3(0, 0, 0.02)
		&"drive_belt":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.054
			ring.outer_radius = 0.075
			Props.piece(root, ring, Vector3.ZERO, dark)
		_:
			for x in [-0.057, 0.041]:
				var bolt := Props.cylinder(root, 0.018, 0.11, Vector3(x, 0, 0), metal)
				bolt.rotation.x = PI * 0.5
				Props.box(root, Vector3(0.049, 0.049, 0.026), Vector3(x, 0, 0.058), dark)


## Zwei Gewehrmagazine mit Klebeband verbunden, darüber ein leuchtender Ring zum Erkennen.
static func _primary_ammo(root: Node3D) -> void:
	var steel := Props.material("#2a2d30", 0.55, 0.4)
	var tape := Props.material("#c9a24b")
	var brass := Props.material("#d6a84a", 0.8, 0.3)
	for side in [-1.0, 1.0]:
		var mag := Props.box(root, Vector3(0.034, 0.20, 0.075), Vector3(side*0.019, 0.0, 0), steel)
		mag.rotation.x = 0.12
		Props.box(root, Vector3(0.028, 0.018, 0.055), Vector3(side*0.019, 0.105, 0.01), brass)
	Props.box(root, Vector3(0.078, 0.035, 0.08), Vector3(0, -0.02, 0), tape)
	Props.box(root, Vector3(0.078, 0.035, 0.08), Vector3(0, 0.05, 0.006), tape)


static func _ammo(root: Node3D, id: StringName) -> void:
	var shell := id == &"ammo_12g"
	var precision := id in [&"ammo_308", &"ammo_76251", &"ammo_50"]
	var wrap := Props.material("#a74937" if shell else "#677865" if precision else "#a28655")
	var strip := Props.material("#e3ce9c")
	var lid := Props.material("#404641")
	var size := Vector3(0.31, 0.130, 0.205)
	Props.box(root, size, Vector3.ZERO, wrap)
	Props.box(root, Vector3(0.32, 0.027, 0.211), Vector3(0, 0.065, 0), lid)
	Props.box(root, Vector3(0.27, 0.061, 0.005), Vector3(0, -0.012, 0.104), strip)
	var label := Label3D.new()
	label.text = Catalog.AMMO[id][0]
	label.font_size = 34
	label.pixel_size = 0.00106
	label.modulate = Color("#342a23")
	label.outline_size = 0
	root.add_child(label)
	label.position = Vector3(0, -0.012, 0.109)
	for index in range(3):
		var display := Props.cylinder(root, 0.012 if shell else 0.009, 0.079, Vector3(-0.063 + index * 0.058, 0.086, -0.013), wrap if shell else strip)
		display.rotation.x = PI * 0.5


static func _shirt(root: Node3D, held: bool) -> void:
	var panel := Props.pivot(root, Vector3(0, -0.113, 0) if held else Vector3.ZERO)
	panel.scale = Vector3.ONE * 0.78
	panel.rotation.x = 0 if held else PI * 0.5
	Props.box(panel, Vector3(0.32, 0.28, 0.092), Vector3(0, 0.165, 0), Props.material(Clothes.HAWAII))
	Clothes.floral_print(panel, 0.047)
	Props.box(panel, Vector3(0.050, 0.24, 0.01), Vector3(0, 0.169, -0.047), Props.material("#81a68a"))


static func _attachment(root: Node3D, id: StringName) -> void:
	var metal := Props.material("#465255", 0.54)
	var dark := Props.material("#272e33")
	if id == &"weapon_light":
		var tube := Props.cylinder(root, 0.030, 0.13, Vector3.ZERO, dark)
		tube.rotation.z = PI * 0.5
		var glass := Props.cylinder(root, 0.026, 0.006, Vector3(-0.067, 0, 0), Props.material("#eaf2ff"))
		glass.rotation.z = PI * 0.5
		Props.box(root, Vector3(0.070, 0.022, 0.034), Vector3(0.01, 0.034, 0), metal)
	elif id == &"piercer":
		for k in 3:
			var collar := Props.cylinder(root, 0.034 if k == 1 else 0.029, 0.030 if k == 1 else 0.055, Vector3((k-1)*0.040, 0, 0), Props.material("#c79a45", 0.7, 0.3) if k == 1 else metal)
			collar.rotation.z = PI * 0.5
	elif id in Catalog.SLOT_PARTS[&"barrel"] or id == &"drum":
		var ring := Props.cylinder(root, 0.073 if id == &"drum" else 0.030, 0.062 if id == &"drum" else 0.19 if id == &"suppressor" else 0.10, Vector3.ZERO, dark)
		ring.rotation.z = PI * 0.5
		Props.box(root, Vector3(0.046, 0.027, 0.061), Vector3(0, -0.031, 0.014), metal)
	else:
		Props.box(root, Vector3(0.16, 0.076, 0.09), Vector3.ZERO, dark)
		Props.box(root, Vector3(0.14, 0.015, 0.08), Vector3(0, 0.041, 0), metal)
