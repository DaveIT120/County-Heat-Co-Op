extends RefCounted

const Catalog := preload("res://weapon_catalog.gd")
const Props := preload("res://prop_mesh.gd")
const Sidearms := preload("res://sidearm_models.gd")
const LongGuns := preload("res://long_gun_models.gd")
const Optics := preload("res://weapon_optics.gd")
const Kit := preload("res://paint_kit.gd")

const LONG_STYLES := [&"launcher", &"flamethrower", &"carbine", &"rifle", &"bolt", &"lever", &"pump", &"tube", &"break", &"belt", &"mounted"]

## Alle Modelle sind zusammenhängend gebaut: Gehäuse, Schaft, Griff, Handschutz und Lauf berühren sich.
## Achsen: Mündung zeigt nach -Z, oben ist +Y, der Pistolengriff sitzt am Ursprung.
## Die zurückgegebenen Teile (slide, magazine, stock_feed, front, feed_mount, ...) und ihre
## Ruhepositionen bleiben für die Animationen in first_person_rig.gd und crew_model.gd gleich.


## paint: {Nummer des Teils: Farbe}, siehe paint_kit.gd. Die Nummern gelten nur, solange die Bauanleitung gleich bleibt.
static func build(root: Node3D, id: StringName, paint := {}) -> Dictionary:
	var style: StringName = Catalog.weapon(id).style
	var mat := {
		"dark": Props.material("#202629", 0.27),
		"steel": Props.material("#525d63", 0.64, 0.42),
		"wood": Props.material("#72503b", 0.04, 0.56),
		"wood_dark": Props.material("#4e3527", 0.04, 0.6),
		"poly": Props.material("#2b2f33", 0.10, 0.8),
		"black": Props.material("#14171a", 0.3, 0.6),
		"brass": Props.material("#b48a4a", 0.7, 0.35),
		"tan": Props.material("#6d6450", 0.05, 0.8),
	}
	var result: Dictionary
	var muzzle := -0.219
	var top := 0.065
	var length := 0.33
	if style == &"pistol":
		result = Sidearms.build(root, id)
		muzzle = result.muzzle_at
		top = result.top_at
	elif style == &"revolver":
		result = Sidearms.revolver(root, id)
		muzzle = -0.170 if id==&"double_revolver" else -0.27 if id==&"single_revolver" else -0.30
		result.revolver = true
		top = 0.0715
	else:
		var built := LongGuns.launcher(root,style) if style in [&"launcher",&"flamethrower"] else LongGuns.build(root,id,style)
		result = built.parts
		length = built.length
		muzzle = built.muzzle
		top = built.top

	# Anbauteile sitzen auf einem gemeinsamen Sockel. Interne Zuführungen behalten ihre Animation.
	var feed_mount: Node3D = result.magazine
	var charge := style in [&"launcher", &"flamethrower"]
	if style not in Catalog.BOX_PROFILES and not charge:
		var mount_offset := Vector3(0, -0.046 if style == &"revolver" else -0.012 if style == &"break" else -0.030, -0.065 if style == &"revolver" else -0.19)
		feed_mount = Props.pivot(root, mount_offset)
		result.extended = Props.box(feed_mount, Vector3(0.046, 0.165, 0.073), Vector3(0, -0.036, 0), mat.steel)
	elif not result.has("extended"):
		result.extended = Props.box(feed_mount, Vector3(0.046, 0.165, 0.073), Vector3(0, -0.018, 0), mat.steel)
	result.feed_mount = feed_mount
	var lift := 0.020 if charge else 0.0
	var drum := Props.pivot(feed_mount, Vector3(0, -0.078 + lift, 0.02))
	_tube(drum, 0.086, 0.071, Vector3.ZERO, mat.dark)
	_tube(drum, 0.063, 0.076, Vector3.ZERO, mat.steel)
	_tube(drum, 0.022, 0.081, Vector3.ZERO, mat.dark)
	Props.box(drum, Vector3(0.051, 0.081, 0.063), Vector3(0, 0.072, -0.019), mat.steel)
	result.drum = drum
	var quick := Props.pivot(feed_mount, Vector3(0, lift, 0))
	Props.box(quick, Vector3(0.040, 0.158, 0.071), Vector3(0, -0.026, 0), mat.dark)
	Props.box(quick, Vector3(0.064, 0.025, 0.082), Vector3(0, -0.108, 0), Props.material("#ab7951", 0.25))
	Props.box(quick, Vector3(0.035, 0.023, 0.044), Vector3(0, -0.127, 0.007), mat.steel)
	result.quick_mag = quick
	var sidearm := style in [&"pistol", &"revolver"]
	result.optics = Optics.build(root, top, muzzle, sidearm, mat.dark, mat.steel, true)
	result.sight = result.optics.mounts[&"dot"]
	result.scope = result.optics.mounts[&"scope"]
	result.compact_scope = result.optics.mounts[&"compact_scope"]
	result.support = Vector3(-0.035, -0.022, -0.070 if sidearm else -length * 0.41)
	var barrel_root: Node3D = result.barrel_in if result.has("barrel_in") else result.get("front", result.slide if style == &"pistol" else root)
	var muzzle_y: float = result.muzzle_y if result.has("muzzle_y") else 0.042 if style == &"pistol" else 0.046 if style == &"revolver" else 0.064
	var barrel_at := Vector3(0, muzzle_y, muzzle) - (barrel_root.position if barrel_root != root else Vector3.ZERO)
	if not result.has("barrel"):
		result.barrel = Props.box(barrel_root, Vector3(0.046, 0.047, 0.068), barrel_at - Vector3.BACK * 0.021, mat.dark)
	result.suppressor = _tube(barrel_root, 0.030, 0.20, barrel_at - Vector3.BACK * 0.092, mat.dark)
	result.choke = _tube(barrel_root, 0.021, 0.047, barrel_at - Vector3.BACK * 0.016, mat.steel)
	# Verstärkte Mündung: dicker Stahlkragen mit Messingring.
	result.piercer = _tube(barrel_root, 0.027, 0.084, barrel_at - Vector3.BACK * 0.034, mat.steel)
	for ring in 3:
		_tube(result.piercer, 0.0295, 0.010, Vector3(0, -0.026 + ring * 0.026, 0), mat.brass if ring == 1 else mat.black).rotation.x = 0.0
	var lamp := Props.pivot(root, result.get("lamp_at", Vector3(0, -0.006 if sidearm else 0.036, muzzle + (0.060 if sidearm else 0.10))))
	Props.box(lamp, Vector3(0.026, 0.020, 0.060), Vector3(0, 0.004, 0.012), mat.dark)
	_tube(lamp, 0.017, 0.074, Vector3(0, -0.012, 0), mat.black)
	var glass := Props.material("#f2f6ff")
	glass.emission_enabled = true
	glass.emission = Color("#eaf2ff")
	_tube(lamp, 0.0145, 0.004, Vector3(0, -0.012, -0.038), glass)
	result.lamp = lamp
	result.muzzle = Vector3(0, muzzle_y, muzzle - 0.027)
	result.style = style
	result.own_grab = result.get("grab",Vector3(-0.034, -0.046, 0.012))
	# Ruhestellungen für gun_motion.gd
	result.rests = {}
	for joint in ["slide","front","lever","cover","magazine","feed_mount"]:
		if result.has(joint):
			result.rests[joint] = result[joint].transform
	result.round_rests = result.get("rounds",[]).map(func(n: Node3D): return n.transform)
	Kit.apply(root,paint)
	show_parts(result, Catalog.factory_parts(id))
	return result


## Name eines Teils für die Lackiererei: Baugruppe und laufende Nummer.
static func piece_name(model: Dictionary, part: Node3D) -> String:
	for row in [["lamp","Lampe"],["suppressor","Schalldämpfer"],["choke","Choke"],["piercer","Verstärkte Mündung"],["barrel","Kompensator"],["drum","Trommelmagazin"],["quick_mag","Schnellmagazin"],["extended","Großes Magazin"],["bipod","Zweibein"],["lever","Unterhebel"],["magazine","Magazin"],["slide","Verschluss"],["front","Lauf und Handschutz"]]:
		var group := model.get(row[0]) as Node
		if group and (group==part or group.is_ancestor_of(part)):
			if row[0]=="magazine" and model.get("revolver",false):
				return "Trommel"
			if row[0]=="slide" and model.get("revolver",false):
				return "Lauf"
			return row[1]
	for mount: Node in model.optics.mounts.values():
		if mount.is_ancestor_of(part) or mount==part:
			return "Visier"
	return "Gehäuse und Griff"


## Zum Ansehen, am Boden und im Regal: Bei Waffenpaaren liegt die zweite daneben ("twin" im Ergebnis).
static func build_set(root: Node3D, id: StringName, paint := {}, parts := {}) -> Dictionary:
	var first := Props.pivot(root,Vector3.ZERO)
	var result := build(first,id,paint)
	if not parts.is_empty():
		show_parts(result,parts)
	result.root = first
	if id in Catalog.PAIRS:
		var second := Props.pivot(root,Vector3(-0.07,-0.115,0.105))
		second.rotation.x = -0.10
		var other := build(second,id,paint)
		if not parts.is_empty():
			show_parts(other,parts)
		result.twin = second
	return result


static func pose_mount(model: Dictionary, weight: float) -> void:
	if model.has("bipod"):
		model.bipod.rotation.x = lerpf(PI/2.0,0.0,weight)


## So weit steht die verstärkte Mündung vor.
const COLLAR := 0.062


static func show_parts(model: Dictionary, parts: Dictionary) -> void:
	var sight: StringName = parts.get(&"sight", &"")
	for id in model.optics.mounts:
		model.optics.mounts[id].visible = id == (sight if sight != &"" else &"iron")
	var magazine: StringName = parts.get(&"magazine", &"")
	model.scoped = sight != &""
	model.grab = model.own_grab if magazine == &"" or model.style == &"pistol" else Vector3(-0.034, -0.046, 0.012)
	model.extended.visible = magazine == &"extended"
	model.drum.visible = magazine == &"drum"
	model.quick_mag.visible = magazine == &"quick_mag"
	if model.has("stock_feed"):
		model.stock_feed.visible = model.style in [&"launcher", &"flamethrower"] or magazine not in [&"drum", &"quick_mag"]
	model.barrel.visible = parts.get(&"barrel") == &"brake"
	model.suppressor.visible = parts.get(&"barrel") == &"suppressor"
	model.choke.visible = parts.get(&"barrel") == &"choke"
	model.piercer.visible = parts.get(&"pierce") == &"piercer" or parts.get(&"barrel") == &"piercer"
	# Beides zugleich: Der Laufaufsatz sitzt vorn auf der verstärkten Mündung.
	for name: String in ["barrel","suppressor","choke"]:
		var part: Node3D = model[name]
		if not part.has_meta("rest"):
			part.set_meta("rest",part.position)
		part.position = part.get_meta("rest")-Vector3.BACK*(COLLAR if model.piercer.visible else 0.0)
	model.lamp.visible = parts.get(&"light") == &"weapon_light"


static func muzzle_offset(model: Dictionary, suppressed: bool) -> Vector3:
	var muzzle: Vector3 = model.muzzle
	if suppressed:
		muzzle.z -= 0.17
	if model.piercer.visible:
		muzzle.z -= COLLAR
	return muzzle


static func _tube(parent: Node3D, radius: float, length: float, at: Vector3, surface: Material) -> MeshInstance3D:
	var part := Props.cylinder(parent, radius, length, at, surface)
	part.rotation.x = PI * 0.5
	return part
