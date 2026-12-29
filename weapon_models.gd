extends RefCounted

const Catalog := preload("res://weapon_catalog.gd")
const Props := preload("res://prop_mesh.gd")
const Pistol := preload("res://pistol_spec.gd")
const Optics := preload("res://weapon_optics.gd")
const Kit := preload("res://paint_kit.gd")

const WOOD_STYLES := [&"lever", &"bolt", &"break", &"pump"]
const LONG_STYLES := [&"launcher", &"flamethrower", &"carbine", &"rifle", &"bolt", &"lever", &"pump", &"tube", &"break", &"belt", &"mounted"]
const WOOD_RIFLES := [&"full_rifle", &"battle_rifle", &"marksman_rifle"]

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
		result = Pistol.build(root)
		# Korn auf dem Schlitten, damit die Kimme nicht mehr in der Luft schwebt.
		Props.box(result.slide, Vector3(0.012, 0.010, 0.016), Vector3(0, 0.068, -0.205), mat.dark)
		Props.box(result.slide, Vector3(0.046, 0.009, 0.018), Vector3(0, 0.068, 0.004), mat.dark)
		if id == &"compact_pistol":
			root.scale = Vector3(0.94, 0.88, 0.86)
		elif id == &"glock_auto":
			# Kantiger schwarzer Schlitten mit Fenstern, langes Magazin, Umschalter.
			Props.box(result.slide, Vector3(0.057, 0.046, 0.245), Vector3(0, 0.043, -0.102), mat.black)
			for side in [-1, 1]:
				Props.box(result.slide, Vector3(0.0585, 0.012, 0.030), Vector3(0, 0.052, -0.150 - 0.022 * side), mat.steel)
			Props.box(root, Vector3(0.050, 0.020, 0.070), Vector3(0, 0.006, -0.165), mat.black)
			Props.cylinder(result.slide, 0.007, 0.062, Vector3(0, 0.050, 0.006), mat.steel).rotation.z = PI * 0.5
			for child: Node3D in result.magazine.get_children():
				if child == result.stock_feed:
					Props.box(child, Vector3(0.044, 0.120, 0.052), Vector3(0, -0.060, 0), mat.black)
					Props.box(child, Vector3(0.050, 0.012, 0.060), Vector3(0, -0.124, 0), mat.poly)
		elif id == &"deagle":
			# Schwerer, dreieckiger Lauf aus blankem Stahl.
			var bright := Props.material("#b9bec2", 0.78, 0.26)
			Props.box(result.slide, Vector3(0.060, 0.056, 0.250), Vector3(0, 0.043, -0.105), bright)
			Props.box(result.slide, Vector3(0.038, 0.012, 0.246), Vector3(0, 0.076, -0.105), bright)
			Props.box(result.slide, Vector3(0.020, 0.006, 0.246), Vector3(0, 0.084, -0.105), mat.steel)
			Props.box(root, Vector3(0.054, 0.034, 0.215), Vector3(0, 0.004, -0.090), bright)
			Props.cylinder(result.slide, 0.015, 0.020, Vector3(0, 0.052, -0.236), mat.black).rotation.x = PI * 0.5
			for side in [-1, 1]:
				Props.box(root, Vector3(0.005, 0.085, 0.052), Vector3(side * 0.029, -0.050, 0.004), mat.wood_dark).rotation.x = deg_to_rad(13.0)
			muzzle = -0.246
			top = 0.085
			root.scale = Vector3(1.14, 1.16, 1.20)
		elif id == &"heavy_pistol":
			root.scale = Vector3(1.08, 1.0, 1.14)
	elif style == &"revolver":
		result = _revolver(root, id, mat)
		muzzle = -0.245 if id==&"double_revolver" else -0.27 if id==&"single_revolver" else -0.30
		result.revolver = true
		top = 0.0615
	else:
		var built := _launcher(root,style,mat) if style in [&"launcher",&"flamethrower"] else _long_gun(root, id, style, mat)
		result = built.parts
		length = built.length
		muzzle = built.muzzle
		top = built.top

	# Anbauteile sitzen auf einem gemeinsamen Sockel. Interne Zuführungen behalten ihre Animation.
	var feed_mount: Node3D = result.magazine
	if style not in Catalog.BOX_PROFILES:
		var mount_offset := Vector3(0, -0.046, -0.065 if style == &"revolver" else -0.19)
		feed_mount = Props.pivot(root, mount_offset)
		result.extended = Props.box(feed_mount, Vector3(0.054, 0.135, 0.073), Vector3(0, -0.051, 0), mat.steel)
	elif not result.has("extended"):
		result.extended = Props.box(feed_mount, Vector3(0.052, 0.047, 0.062), Vector3(0, -0.128, 0), mat.steel)
	result.feed_mount = feed_mount
	var drum := Props.pivot(feed_mount, Vector3(0, -0.078, 0.02))
	_tube(drum, 0.086, 0.071, Vector3.ZERO, mat.dark)
	_tube(drum, 0.063, 0.076, Vector3.ZERO, mat.steel)
	_tube(drum, 0.022, 0.081, Vector3.ZERO, mat.dark)
	Props.box(drum, Vector3(0.051, 0.081, 0.063), Vector3(0, 0.072, -0.019), mat.steel)
	result.drum = drum
	var quick := Props.pivot(feed_mount, Vector3.ZERO)
	Props.box(quick, Vector3(0.055, 0.115, 0.071), Vector3(0, -0.047, 0), mat.dark)
	Props.box(quick, Vector3(0.064, 0.025, 0.082), Vector3(0, -0.108, 0), Props.material("#ab7951", 0.25))
	Props.box(quick, Vector3(0.035, 0.023, 0.044), Vector3(0, -0.127, 0.007), mat.steel)
	result.quick_mag = quick
	var sidearm := style in [&"pistol", &"revolver"]
	result.optics = Optics.build(root, top, muzzle, sidearm, mat.dark, mat.steel)
	result.sight = result.optics.mounts[&"dot"]
	result.scope = result.optics.mounts[&"scope"]
	result.compact_scope = result.optics.mounts[&"compact_scope"]
	result.support = Vector3(-0.035, -0.022, -0.070 if sidearm else -length * 0.41)
	var barrel_root: Node3D = result.get("front", result.slide if style == &"pistol" else root)
	var muzzle_y := 0.042 if style == &"pistol" else 0.045 if style == &"revolver" else 0.064
	var barrel_at := Vector3(0, muzzle_y, muzzle) - (barrel_root.position if barrel_root != root else Vector3.ZERO)
	if not result.has("barrel"):
		result.barrel = Props.box(barrel_root, Vector3(0.046, 0.047, 0.068), barrel_at - Vector3.BACK * 0.021, mat.dark)
	result.suppressor = _tube(barrel_root, 0.030, 0.20, barrel_at - Vector3.BACK * 0.092, mat.dark)
	result.choke = _tube(barrel_root, 0.021, 0.047, barrel_at - Vector3.BACK * 0.016, mat.steel)
	var lamp := Props.pivot(root, Vector3(0, -0.006 if sidearm else 0.016, muzzle + (0.060 if sidearm else 0.17)))
	Props.box(lamp, Vector3(0.026, 0.020, 0.060), Vector3(0, 0.004, 0.012), mat.dark)
	_tube(lamp, 0.017, 0.074, Vector3(0, -0.012, 0), mat.black)
	var glass := Props.material("#f2f6ff")
	glass.emission_enabled = true
	glass.emission = Color("#eaf2ff")
	_tube(lamp, 0.0145, 0.004, Vector3(0, -0.012, -0.038), glass)
	result.lamp = lamp
	result.muzzle = Vector3(0, muzzle_y, muzzle - 0.027)
	Kit.apply(root,paint)
	show_parts(result, Catalog.factory_parts(id))
	return result


## Name eines Teils für die Lackiererei: Baugruppe und laufende Nummer.
static func piece_name(model: Dictionary, part: Node3D) -> String:
	for row in [["lamp","Lampe"],["suppressor","Schalldämpfer"],["choke","Choke"],["barrel","Kompensator"],["drum","Trommelmagazin"],["quick_mag","Schnellmagazin"],["extended","Großes Magazin"],["bipod","Zweibein"],["lever","Unterhebel"],["magazine","Magazin"],["slide","Verschluss"],["front","Lauf und Handschutz"]]:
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


## Revolver: Rahmen, drehbare Trommel (magazine), Lauf mit Laufschiene und Korn, Abzugsbügel, Hahn, Holzgriff.
static func _revolver(root: Node3D, id: StringName, mat: Dictionary) -> Dictionary:
	var golden := id==&"gold_revolvers"
	if golden:
		# Kranichs Paar: poliertes Gold, dunkle Griffschalen, Gravuren in tieferem Gold.
		mat = mat.duplicate()
		mat.steel = Props.material("#f0c04c", 0.42, 0.24)
		mat.dark = Props.material("#b57f1e", 0.45, 0.30)
		mat.wood = Props.material("#432525", 0.08, 0.45)
		mat.wood_dark = Props.material("#dca737", 0.42, 0.26)
	var frontier := id==&"single_revolver"
	var barrel_length := 0.205 if frontier else 0.235 if golden else 0.17
	var finish: Material = mat.steel if frontier or golden else mat.dark
	Props.box(root, Vector3(0.042, 0.062, 0.105), Vector3(0, 0.030, -0.040), finish)
	Props.box(root, Vector3(0.038, 0.030, 0.040), Vector3(0, 0.012, 0.025), finish)
	# Lauf in einem eigenen Gelenk: Die Rig-Animationen setzen die Drehung von "slide" zurück –
	# ohne Gelenk stellte sich das liegende Laufrohr dabei senkrecht ("knickt nach oben").
	var barrel := Props.pivot(root, Vector3.ZERO)
	_tube(barrel, 0.016, barrel_length, Vector3(0, 0.045, -0.092-barrel_length*0.5), mat.steel)
	if not frontier:
		Props.box(root, Vector3(0.024, 0.026, barrel_length), Vector3(0, 0.032, -0.092-barrel_length*0.5), finish)
		_tube(root, 0.0055, barrel_length*0.75, Vector3(0, 0.022, -0.092-barrel_length*0.38), mat.dark)
	else:
		_tube(root, 0.008, barrel_length*0.55, Vector3(0, 0.026, -0.092-barrel_length*0.27), mat.steel)
	Props.box(root, Vector3(0.012, 0.022, 0.018), Vector3(0, 0.062, -0.092-barrel_length+0.012), mat.dark)
	var hammer := Props.box(root, Vector3(0.014, 0.034, 0.020), Vector3(0, 0.064, 0.020), mat.dark)
	hammer.rotation.x = -0.45
	var grip := Props.box(root, Vector3(0.042, 0.112, 0.056), Vector3(0, -0.045, 0.040), mat.wood)
	grip.rotation.x = 0.30
	Props.box(root, Vector3(0.046, 0.018, 0.060), Vector3(0, -0.100, 0.058), mat.wood_dark).rotation.x = 0.30
	Props.box(root, Vector3(0.012, 0.010, 0.060), Vector3(0, -0.035, -0.010), finish)
	Props.box(root, Vector3(0.012, 0.035, 0.010), Vector3(0, -0.020, -0.040), finish)
	Props.box(root, Vector3(0.006, 0.026, 0.008), Vector3(0, -0.012, -0.012), mat.steel)
	if golden:
		for side in [-1.0, 1.0]:
			Props.box(root, Vector3(0.003, 0.010, barrel_length*0.74), Vector3(side*0.0125, 0.033, -0.092-barrel_length*0.5), mat.dark)
			for notch in 5:
				Props.box(root, Vector3(0.004, 0.016, 0.004), Vector3(side*0.0215, 0.030, -0.012-notch*0.017), mat.dark)
			var seal := Props.cylinder(root, 0.013, 0.004, Vector3(side*0.0225, -0.028, 0.034), mat.wood_dark)
			seal.rotation.z = PI*0.5
			Props.box(root, Vector3(0.0035, 0.012, 0.003), Vector3(side*0.0245, -0.025, 0.034), mat.black)
		Props.box(root, Vector3(0.018, 0.008, barrel_length*0.92), Vector3(0, 0.0625, -0.092-barrel_length*0.48), mat.steel)
	var hinge := Props.pivot(root, Vector3(0, 0.037, -0.069))
	_tube(hinge, 0.034, 0.058, Vector3.ZERO, finish)
	for ring in range(6):
		var angle := TAU * ring / 6.0
		_tube(hinge, 0.0075, 0.060, Vector3(cos(angle) * 0.022, sin(angle) * 0.022, 0), mat.black)
		Props.box(hinge, Vector3(0.006, 0.006, 0.050), Vector3(cos(angle+PI/6.0) * 0.033, sin(angle+PI/6.0) * 0.033, 0), mat.dark)
	return {"slide": barrel, "magazine": hinge}


## Langwaffen und MPs: jede Bauart bekommt eine eigene, zusammenhängende Silhouette.
static func _long_gun(root: Node3D, id: StringName, style: StringName, mat: Dictionary) -> Dictionary:
	var is_long := style in LONG_STYLES
	var length := 0.88 if is_long else 0.52
	if id == &"machine_pistol":
		length = 0.38
	elif id == &"bullpup_smg":
		length = 0.54
	elif id == &"bolt_rifle" or id == &"heavy_mg":
		length = 1.05
	var heavy := style in [&"belt", &"mounted"]
	var width := 0.090 if heavy else 0.066
	var wooden := style in WOOD_STYLES or id in WOOD_RIFLES
	var body: Material = mat.dark if not wooden else mat.steel
	var furniture: Material = mat.wood if wooden else mat.poly
	var bullpup := style == &"bullpup"
	var receiver_center := -0.18 if not bullpup else -0.06
	var muzzle := -length + 0.10
	# Gehäuse: reicht immer bis an den Griff heran, damit Schaft und Griff angesetzt sind.
	var recv_back := 0.012
	var recv_front := -0.18-length*0.21
	if style==&"smg":
		recv_front = -0.29 if id!=&"machine_pistol" else -0.215
	elif bullpup:
		recv_back = 0.27 if length>0.6 else 0.20
		recv_front = -0.27 if length>0.6 else -0.22
	elif style==&"break":
		recv_front = -0.13
	elif style in [&"lever", &"pump", &"tube"]:
		recv_front = -0.32
	var recv_height := 0.094 if not heavy else 0.104
	var recv_top := 0.103 if not heavy else 0.112
	var recv_y := recv_top-recv_height*0.5
	var recv_len := recv_back-recv_front
	var receiver_box: MeshInstance3D
	if style==&"bolt":
		receiver_box = _tube(root, 0.030, recv_len, Vector3(0, 0.070, (recv_back+recv_front)*0.5), mat.steel)
		Props.box(root, Vector3(0.050, 0.040, recv_len), Vector3(0, 0.032, (recv_back+recv_front)*0.5), mat.wood)
	else:
		receiver_box = Props.box(root, Vector3(width, recv_height, recv_len), Vector3(0, recv_y, (recv_back+recv_front)*0.5), body)
		# Auswurffenster und Kante auf der rechten Seite.
		Props.box(root, Vector3(0.006, 0.020, minf(0.075, recv_len*0.35)), Vector3(width*0.5+0.002, recv_y+0.012, receiver_center+0.04), mat.black)
	var rail_top := recv_top
	if style in [&"carbine", &"belt", &"bullpup", &"smg"] or id==&"marksman_rifle":
		Props.box(root, Vector3(width*0.55, 0.012, recv_len*0.92), Vector3(0, recv_top+0.006, (recv_back+recv_front)*0.5), mat.black)
		for i in floori(recv_len*0.92/0.018):
			Props.box(root, Vector3(width*0.62, 0.005, 0.006), Vector3(0, recv_top+0.0105, recv_front+recv_len*0.04+i*0.018), mat.dark)
		rail_top = recv_top+0.012
	# Pistolengriff mit Abzugsbügel.
	if style!=&"break" and style!=&"lever" and style!=&"bolt" and not (style==&"pump" or id==&"auto_shotgun"):
		var handle := Props.box(root, Vector3(0.042, 0.110, 0.060), Vector3(0, -0.035, 0.012), furniture if not wooden else mat.poly)
		handle.rotation.x = 0.24
		Props.box(root, Vector3(0.045, 0.012, 0.072), Vector3(0, -0.090, 0.025), furniture if not wooden else mat.poly).rotation.x = 0.24
	Props.box(root, Vector3(0.012, 0.008, 0.080), Vector3(0, -0.032, -0.040), body)
	Props.box(root, Vector3(0.012, 0.040, 0.008), Vector3(0, -0.012, -0.080), body)
	Props.box(root, Vector3(0.005, 0.024, 0.007), Vector3(0, -0.008, -0.030), mat.steel)
	# Schaft je nach Bauart, immer direkt am Gehäuse angesetzt.
	var stock_start := recv_back
	match style:
		&"carbine":
			_tube(root, 0.016, 0.20, Vector3(0, 0.066, stock_start+0.10), mat.black)
			Props.box(root, Vector3(0.050, 0.085, 0.12), Vector3(0, 0.048, stock_start+0.16), mat.poly)
			Props.box(root, Vector3(0.054, 0.098, 0.020), Vector3(0, 0.040, stock_start+0.225), mat.black)
		&"smg":
			if id==&"machine_pistol":
				Props.box(root, Vector3(0.012, 0.012, 0.10), Vector3(0.025, 0.06, stock_start+0.05), mat.steel)
				Props.box(root, Vector3(0.012, 0.012, 0.10), Vector3(-0.025, 0.06, stock_start+0.05), mat.steel)
				Props.box(root, Vector3(0.060, 0.060, 0.010), Vector3(0, 0.045, stock_start+0.10), mat.steel)
			else:
				for side in [-1.0, 1.0]:
					Props.box(root, Vector3(0.010, 0.012, 0.19), Vector3(side*0.022, 0.075, stock_start+0.095), mat.steel)
					Props.box(root, Vector3(0.010, 0.012, 0.19), Vector3(side*0.022, 0.025, stock_start+0.095), mat.steel)
				Props.box(root, Vector3(0.056, 0.078, 0.016), Vector3(0, 0.050, stock_start+0.19), mat.black)
		&"bullpup":
			Props.box(root, Vector3(width+0.004, 0.090, 0.020), Vector3(0, recv_y-0.004, recv_back+0.010), mat.black)
			Props.box(root, Vector3(width*0.9, 0.050, recv_len*0.55), Vector3(0, recv_y-recv_height*0.5-0.02, recv_back-recv_len*0.30), mat.poly)
		_:
			var stock_len := 0.26 if style!=&"bolt" else 0.28
			var drop := -0.012 if style in [&"pump", &"lever", &"break", &"bolt"] or wooden else 0.0
			var stock := Props.box(root, Vector3(width*0.78, 0.072, stock_len), Vector3(0, recv_y-0.012+drop, stock_start+stock_len*0.5), furniture)
			stock.rotation.x = -0.10 if drop<0.0 else -0.04
			Props.box(root, Vector3(width*0.80, 0.11, 0.070), Vector3(0, recv_y-0.035+drop*2.0, stock_start+stock_len-0.035), furniture).rotation.x = -0.10
			Props.box(root, Vector3(width*0.84, 0.118, 0.016), Vector3(0, recv_y-0.038+drop*2.0, stock_start+stock_len+0.002), mat.black).rotation.x = -0.10
			if style in [&"pump", &"lever", &"break", &"bolt"] or id==&"auto_shotgun":
				var wrist := Props.box(root, Vector3(0.040, 0.075, 0.09), Vector3(0, -0.012, 0.035), furniture)
				wrist.rotation.x = 0.55
	# Vorderer Teil (bewegliche Baugruppe für Pumpe und Kipplauf): Handschutz, Lauf, Kornträger.
	var front := Props.pivot(root, Vector3(0, 0, -length * 0.25 if style!=&"break" else recv_front))
	var front_z := front.position.z
	var barrel_start := recv_front
	var barrel_radius := 0.013 if not is_long else 0.015
	if heavy:
		barrel_radius = 0.022
	elif style in [&"pump", &"tube", &"break"]:
		barrel_radius = 0.019
	var pipe_length := absf(muzzle-barrel_start)
	var barrel_center := barrel_start-pipe_length*0.5
	var guard_len := 0.0
	var guard_front := barrel_start
	match style:
		&"carbine":
			guard_len = length*0.30
		&"rifle":
			guard_len = length*(0.30 if id!=&"marksman_rifle" else 0.34)
		&"belt", &"mounted":
			guard_len = length*0.34
		&"smg":
			guard_len = 0.0 if id==&"machine_pistol" else 0.06
		&"bullpup":
			guard_len = 0.10
		&"pump":
			guard_len = 0.0
		&"tube", &"lever":
			guard_len = length*0.20
		&"bolt":
			guard_len = length*0.36
		&"break":
			guard_len = 0.20
	if guard_len>0.0:
		guard_front = barrel_start-guard_len
		var guard_height := 0.062 if style!=&"bolt" else 0.050
		var guard_y := 0.052 if style!=&"bolt" else 0.040
		var guard := Props.box(front, Vector3(width*0.92, guard_height, guard_len), Vector3(0, guard_y, barrel_start-guard_len*0.5-front_z), furniture if style!=&"carbine" else mat.black)
		guard.name = "Handschutz"
		if style==&"carbine" or heavy:
			for i in floori(guard_len/0.03):
				for side in [-1.0, 1.0]:
					Props.box(front, Vector3(0.004, 0.026, 0.012), Vector3(side*width*0.47, guard_y, barrel_start-0.02-i*0.03-front_z), mat.dark)
		if style==&"break":
			guard.position.y = 0.030
	if style==&"break":
		for side in [-1.0, 1.0]:
			_tube(front, barrel_radius, pipe_length, Vector3(side*0.019, 0.064, barrel_center-front_z), mat.steel)
		Props.box(front, Vector3(0.012, 0.010, pipe_length), Vector3(0, 0.084, barrel_center-front_z), mat.dark)
	else:
		_tube(front, barrel_radius, pipe_length, Vector3(0, 0.064, barrel_center-front_z), mat.steel)
	if heavy:
		# Lochmantel um den schweren Lauf und Tragegriff.
		_tube(front, barrel_radius+0.009, pipe_length*0.45, Vector3(0, 0.064, guard_front-pipe_length*0.18-front_z), mat.dark)
		var shroud_center := guard_front-pipe_length*0.18
		for i in 6:
			Props.box(front, Vector3(0.006, 0.010, 0.012), Vector3(barrel_radius+0.010, 0.064, shroud_center+pipe_length*0.18-i*pipe_length*0.07-front_z), mat.black)
		Props.box(root, Vector3(0.016, 0.050, 0.016), Vector3(0, recv_top+0.026, receiver_center-0.06), mat.dark)
		Props.box(root, Vector3(0.016, 0.016, 0.12), Vector3(0, recv_top+0.050, receiver_center-0.02), mat.dark)
	if style in [&"pump", &"tube", &"lever"]:
		_tube(front, 0.015, pipe_length*0.80, Vector3(0, 0.030, barrel_start-pipe_length*0.40-front_z), mat.dark)
		Props.box(front, Vector3(0.020, 0.024, 0.016), Vector3(0, 0.044, muzzle+0.06-front_z), mat.dark)
	if style==&"pump":
		var pump := Props.box(front, Vector3(0.062, 0.058, 0.16), Vector3(0, 0.032, -0.12-front_z+front_z*0.0), mat.wood)
		pump.position.z = barrel_start-0.11-front_z
		for index in range(6):
			Props.box(front, Vector3(0.066, 0.062, 0.008), Vector3(0, 0.032, barrel_start-0.05-index*0.024-front_z), mat.wood_dark)
	if id==&"full_rifle":
		_tube(front, 0.012, guard_len*0.9, Vector3(0, 0.094, barrel_start-guard_len*0.45-front_z), mat.wood_dark)
	# Kornträger: verbindet Lauf und Visierkorn, damit das Korn nicht schwebt.
	var sight_z := muzzle+0.049
	var post_top := rail_top+0.0075
	var post_bottom := 0.064+barrel_radius-0.004
	if post_top>post_bottom:
		var post := Props.box(front, Vector3(0.018, post_top-post_bottom, 0.022), Vector3(0, (post_top+post_bottom)*0.5, sight_z-front_z), mat.dark)
		post.name = "Kornträger"
		Props.box(front, Vector3(0.030, 0.016, 0.026), Vector3(0, post_bottom+0.004, sight_z-front_z), mat.dark)
	# Kimmenträger hinten: trägt die Kimme (bei z = 0.05), die sonst hinter dem Gehäuse schweben würde.
	if not bullpup:
		var base_bottom := recv_top-0.03 if style!=&"bolt" else 0.085
		Props.box(root, Vector3(0.030, rail_top-base_bottom, 0.040), Vector3(0, (rail_top+base_bottom)*0.5, 0.048), body if style!=&"bolt" else mat.steel)
	# Spannhebel bzw. Kammerstängel (slide), bewegt sich beim Schuss und Nachladen.
	var slide := Props.pivot(root, Vector3(width * 0.50, 0.065, receiver_center))
	if style==&"bolt":
		slide.position = Vector3(0.030, 0.070, -0.02)
		Props.box(slide, Vector3(0.060, 0.012, 0.012), Vector3(0.030, -0.006, 0), mat.steel)
		var knob := Props.cylinder(slide, 0.011, 0.018, Vector3(0.062, -0.010, 0), mat.steel)
		knob.rotation.z = PI*0.5
	elif style==&"lever" or style==&"break":
		Props.box(slide, Vector3(0.010, 0.010, 0.040), Vector3(-width*0.5, 0.0, 0.03), mat.steel)
	else:
		Props.box(slide, Vector3(0.022, 0.018, 0.050), Vector3(0.004, 0.0, 0.0), mat.black)
		Props.box(slide, Vector3(0.030, 0.012, 0.014), Vector3(0.016, 0.0, 0.022), mat.steel)
	var result := {"slide": slide, "front": front}
	if style==&"lever":
		var lever := Props.pivot(root, Vector3(0, -0.025, -0.045))
		Props.box(lever, Vector3(0.012, 0.010, 0.10), Vector3(0, -0.005, 0.03), mat.steel)
		Props.box(lever, Vector3(0.012, 0.060, 0.010), Vector3(0, -0.035, 0.08), mat.steel)
		Props.box(lever, Vector3(0.012, 0.010, 0.07), Vector3(0, -0.065, 0.05), mat.steel)
		Props.box(lever, Vector3(0.012, 0.035, 0.010), Vector3(0, -0.048, 0.013), mat.steel)
		result.lever = lever
	# Magazin.
	var mag_at := Vector3(0, -0.038, -0.20)
	if bullpup:
		mag_at.z = 0.075
	elif id==&"machine_pistol":
		mag_at = Vector3(0, -0.040, 0.004)
	var magazine := Props.pivot(root, mag_at)
	var stock_feed := Props.pivot(magazine, Vector3.ZERO)
	if style in Catalog.BOX_PROFILES:
		var belt := heavy
		if belt:
			Props.box(stock_feed, Vector3(0.092, 0.110, 0.16), Vector3(0, -0.035, 0), mat.tan if style==&"belt" else mat.dark)
			Props.box(stock_feed, Vector3(0.096, 0.014, 0.164), Vector3(0, 0.023, 0), mat.dark)
			for index in range(6):
				_tube(stock_feed, 0.006, 0.063, Vector3(-0.05 - 0.009 * index, 0.044+index*0.004, -0.015), mat.brass)
		elif id == &"bullpup_smg":
			Props.box(stock_feed, Vector3(0.077, 0.038, 0.32), Vector3(0, 0.15, -0.16), mat.poly)
		elif id==&"machine_pistol":
			Props.box(stock_feed, Vector3(0.036, 0.20, 0.046), Vector3(0, -0.06, 0.012), mat.black).rotation.x = 0.24
		elif id==&"full_rifle":
			for i in 4:
				var piece := Props.box(stock_feed, Vector3(0.040, 0.050, 0.070), Vector3(0, -0.005-i*0.040, -0.01-i*0.014), mat.dark)
				piece.rotation.x = -0.22-i*0.07
		elif style==&"smg" or style==&"bullpup":
			var stick := Props.box(stock_feed, Vector3(0.034, 0.150, 0.048), Vector3(0, -0.048, -0.008), mat.black)
			stick.rotation.x = -0.10
		else:
			var box := Props.box(stock_feed, Vector3(0.040, 0.125, 0.070), Vector3(0, -0.045, 0.004), mat.dark)
			box.rotation.x = -0.10 if id!=&"battle_rifle" else -0.04
			Props.box(stock_feed, Vector3(0.044, 0.012, 0.074), Vector3(0, -0.106, 0.010), mat.black).rotation.x = -0.10
		# Magazinschacht am Gehäuse.
		if not belt and not bullpup and id!=&"machine_pistol":
			Props.box(root, Vector3(width*0.86, 0.030, 0.080), Vector3(0, recv_y-recv_height*0.5-0.010, mag_at.z), body)
	result.magazine = magazine
	result.stock_feed = stock_feed
	if style == &"mounted":
		var bipod := Props.pivot(root, Vector3(0, -0.025, -0.44))
		for side in [-1, 1]:
			var foot := Props.box(bipod, Vector3(0.037, 0.42, 0.048), Vector3(side * 0.095, -0.19, 0), mat.dark)
			foot.rotation.z = side * 0.41
		result.bipod = bipod
		pose_mount(result,0.0)
	return {"parts": result, "length": length, "muzzle": muzzle, "top": rail_top-0.0015}


## Raketenwerfer (Rohr mit Trichter und Rakete) und Flammenwerfer (Lanze mit Zündflamme, Kartusche unten).
static func _launcher(root: Node3D, style: StringName, mat: Dictionary) -> Dictionary:
	var rocket := style==&"launcher"
	var green := Props.material("#4d5a3c",0.10,0.75)
	Props.box(root,Vector3(0.042,0.110,0.060),Vector3(0,-0.035,0.012),mat.poly).rotation.x = 0.24
	Props.box(root,Vector3(0.012,0.008,0.080),Vector3(0,-0.032,-0.040),mat.dark)
	Props.box(root,Vector3(0.012,0.040,0.008),Vector3(0,-0.012,-0.080),mat.dark)
	Props.box(root,Vector3(0.005,0.024,0.007),Vector3(0,-0.008,-0.030),mat.steel)
	var front := Props.pivot(root,Vector3(0,0,-0.25))
	var slide := Props.pivot(root,Vector3(0.035,0.065,-0.10))
	var magazine := Props.pivot(root,Vector3(0,-0.030,-0.22))
	var feed := Props.pivot(magazine,Vector3.ZERO)
	var muzzle := -0.72 if rocket else -0.66
	if rocket:
		_tube(root,0.052,1.02,Vector3(0,0.070,-0.13),green)
		_tube(root,0.058,0.05,Vector3(0,0.070,-0.62),mat.dark)
		Props.taper(root,0.090,0.052,0.12,1.0,Vector3(0,0.070,0.43),mat.dark).rotation.x = -PI*0.5
		Props.box(root,Vector3(0.050,0.030,0.20),Vector3(0,0.010,-0.05),mat.poly)
		Props.box(front,Vector3(0.040,0.095,0.045),Vector3(0,-0.020,-0.06),mat.wood)
		Props.box(root,Vector3(0.090,0.060,0.13),Vector3(0,0.055,0.20),mat.wood)
		for z in [-0.35,0.05]:
			_tube(root,0.056,0.020,Vector3(0,0.070,z),mat.black)
		Props.box(slide,Vector3(0.020,0.030,0.060),Vector3(0.022,0.0,0.0),mat.black)
		# Visier auf einem Steg über dem Rohr: Beim Zielen bleiben Rohr und Sprengkopf unter der Blickachse.
		for z in [-0.42,0.0]:
			Props.box(root,Vector3(0.012,0.070,0.030),Vector3(0,0.155,z),mat.dark)
		Props.box(root,Vector3(0.022,0.010,0.46),Vector3(0,0.187,-0.21),mat.dark)
		# Die Rakete steckt vorn im Rohr.
		_tube(feed,0.040,0.10,Vector3(0,0.100,-0.46),mat.steel)
		Props.taper(feed,0.062,0.008,0.17,1.0,Vector3(0,0.100,-0.58),Props.material("#7a2f22",0.1,0.7)).rotation.x = -PI*0.5
	else:
		Props.box(root,Vector3(0.062,0.085,0.30),Vector3(0,0.052,-0.12),mat.dark)
		_tube(root,0.021,0.44,Vector3(0,0.066,-0.44),mat.steel)
		_tube(root,0.034,0.09,Vector3(0,0.066,-0.63),mat.black)
		_tube(root,0.008,0.30,Vector3(0,0.034,-0.47),mat.brass)
		Props.box(front,Vector3(0.050,0.070,0.16),Vector3(0,0.036,-0.08),mat.poly)
		Props.box(root,Vector3(0.050,0.080,0.17),Vector3(0,0.040,0.11),mat.poly)
		Props.box(slide,Vector3(0.016,0.016,0.050),Vector3(0.006,0.0,0.0),mat.brass)
		# Kleine Gaskartusche, so groß wie eine Pistole.
		var red := Props.material("#c8452e",0.35,0.45)
		var can := Props.cylinder(feed,0.040,0.135,Vector3(0,-0.055,0),red)
		can.rotation.x = 0.0
		Props.cylinder(feed,0.041,0.030,Vector3(0,-0.070,0),Props.material("#efe6cf"))
		Props.cylinder(feed,0.016,0.030,Vector3(0,0.022,0),mat.brass)
		var pilot := Props.material("#ffb347")
		pilot.emission_enabled = true
		pilot.emission = Color("#ff8a2a")
		pilot.emission_energy_multiplier = 1.6
		Props.taper(root,0.010,0.002,0.045,1.0,Vector3(0,0.034,-0.665),pilot).rotation.x = -PI*0.5
	return {"parts":{"slide":slide,"front":front,"magazine":magazine,"stock_feed":feed},"length":0.72,"muzzle":muzzle,"top":0.192 if rocket else 0.098}


static func pose_mount(model: Dictionary, weight: float) -> void:
	if model.has("bipod"):
		model.bipod.rotation.x = lerpf(PI/2.0,0.0,weight)


static func show_parts(model: Dictionary, parts: Dictionary) -> void:
	var sight: StringName = parts.get(&"sight", &"")
	for id in model.optics.mounts:
		model.optics.mounts[id].visible = id == (sight if sight != &"" else &"iron")
	var magazine: StringName = parts.get(&"magazine", &"")
	model.extended.visible = magazine == &"extended"
	model.drum.visible = magazine == &"drum"
	model.quick_mag.visible = magazine == &"quick_mag"
	if model.has("stock_feed"):
		model.stock_feed.visible = magazine not in [&"drum", &"quick_mag"]
	model.barrel.visible = parts.get(&"barrel") == &"brake"
	model.suppressor.visible = parts.get(&"barrel") == &"suppressor"
	model.choke.visible = parts.get(&"barrel") == &"choke"
	model.lamp.visible = parts.get(&"light") == &"weapon_light"


static func muzzle_offset(model: Dictionary, suppressed: bool) -> Vector3:
	var muzzle: Vector3 = model.muzzle
	if suppressed:
		muzzle.z -= 0.17
	return muzzle


static func _tube(parent: Node3D, radius: float, length: float, at: Vector3, surface: Material) -> MeshInstance3D:
	var part := Props.cylinder(parent, radius, length, at, surface)
	part.rotation.x = PI * 0.5
	return part
