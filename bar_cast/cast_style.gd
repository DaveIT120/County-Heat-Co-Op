extends RefCounted
## Bausteine für die Bar-Figuren. Alles wird an die Gelenke von crew_model.gd gehängt,
## damit die Figuren im selben Block-Stil bleiben und sich mit dem Körper mitbewegen.
## Achsen wie im Crew-Modell: Vorderseite ist -Z, Rücken +Z.

const P := preload("res://prop_mesh.gd")
static var _materials := {}
static var _serial := 0
## Verkleidung in der offenen Welt: Hörner, Flügel, Schwanz und Spitzohren bleiben weg.
static var disguise := false
## Stoffart (character_skin.gd) für die Teile, die gerade entstehen; -1 = vom Körper übernehmen.
static var layer := -1


static func mat(color: Variant, glow := 0.0, gloss := 0.0) -> StandardMaterial3D:
	var tint: Color = color if color is Color else Color(str(color))
	var key := "%s/%s/%s" % [tint.to_html(), glow, gloss]
	if not _materials.has(key):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = tint
		surface.roughness = 0.82-gloss*0.5
		surface.metallic = gloss*0.4
		surface.cull_mode = BaseMaterial3D.CULL_DISABLED
		if tint.a<0.99:
			surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow>0.0:
			surface.emission_enabled = true
			surface.emission = tint
			surface.emission_energy_multiplier = glow
		_materials[key] = surface
	return _materials[key]


## Alle Zusatzteile sind 3 mm größer als angegeben, damit sie nie deckungsgleich mit
## den Quadern des Crew-Körpers liegen (sonst flackern sie).
static func box(root: Node3D, size: Vector3, at: Vector3, color: Variant, turn := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	_serial += 1
	var pad := 0.003+float(_serial%3)*0.0015
	var part := P.box(root, size+Vector3.ONE*pad, at, mat(color, glow))
	part.rotation = turn
	if layer>=0:
		part.set_meta("char_layer", layer)
	return part


## Quader von a nach b mit der Dicke thick – für Hörner, Flügelknochen, Schwänze, Ketten.
static func segment(root: Node3D, a: Vector3, b: Vector3, thick: float, color: Variant, glow := 0.0) -> MeshInstance3D:
	var direction := b-a
	var length := direction.length()
	var part := P.box(root, Vector3(thick, length+thick*0.35, thick), (a+b)*0.5, mat(color, glow))
	if layer>=0:
		part.set_meta("char_layer", layer)
	var axis := direction/length
	part.basis = Basis(Vector3.RIGHT, PI) if axis.dot(Vector3.UP)<-0.999 else Basis(Quaternion(Vector3.UP, axis))
	return part


static func chain(root: Node3D, points: Array, start: float, end: float, color: Variant, glow_tip := "") -> void:
	for i in points.size()-1:
		var t := float(i)/maxf(1.0, points.size()-2.0)
		var tip := not glow_tip.is_empty() and i==points.size()-2
		segment(root, points[i], points[i+1], lerpf(start, end, t), glow_tip if tip else color)


## Ersetzt eine Farbe auf allen Teilen des Körpers (z. B. Hautton außerhalb der Profilpalette).
static func recolor(body: Node3D, from: Color, to: Color) -> void:
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var surface := (node as MeshInstance3D).material_override as StandardMaterial3D
		if surface and surface.albedo_color.is_equal_approx(from):
			surface.albedo_color = to
		var source: StandardMaterial3D = (node as MeshInstance3D).get_meta("char_source") if (node as MeshInstance3D).has_meta("char_source") else null
		if source and source.albedo_color.is_equal_approx(from):
			source.albedo_color = to
			preload("res://character_skin.gd").sync(source)


static func horns(head: Node3D, kind: String, color: Variant, tip := "") -> void:
	if disguise:
		return
	for side in [-1.0, 1.0]:
		var s: float = side
		var points: Array = []
		var thick := Vector2(0.040, 0.016)
		match kind:
			"straight":
				points = [Vector3(s*0.070,0.262,0.00), Vector3(s*0.088,0.345,0.02), Vector3(s*0.100,0.420,0.06), Vector3(s*0.104,0.470,0.11)]
			"side":
				points = [Vector3(s*0.105,0.235,0.00), Vector3(s*0.170,0.270,0.02), Vector3(s*0.205,0.340,0.04), Vector3(s*0.215,0.410,0.07)]
				thick = Vector2(0.042, 0.016)
			"curled":
				points = [Vector3(s*0.100,0.258,0.01), Vector3(s*0.160,0.300,0.04), Vector3(s*0.190,0.270,0.10), Vector3(s*0.170,0.210,0.12), Vector3(s*0.140,0.195,0.07)]
				thick = Vector2(0.046, 0.020)
			"heavy":
				points = [Vector3(s*0.105,0.255,0.02), Vector3(s*0.200,0.300,0.01), Vector3(s*0.275,0.335,-0.04), Vector3(s*0.305,0.405,-0.10)]
				thick = Vector2(0.062, 0.022)
			"goat":
				points = [Vector3(s*0.060,0.262,-0.01), Vector3(s*0.080,0.335,0.05), Vector3(s*0.090,0.360,0.14), Vector3(s*0.090,0.330,0.22)]
				thick = Vector2(0.044, 0.018)
			_:
				points = [Vector3(s*0.070,0.262,0.00), Vector3(s*0.082,0.322,0.01)]
				thick = Vector2(0.034, 0.014)
		chain(head, points, thick.x, thick.y, color, tip)


## Fledermausflügel am Rücken. Knochen als Quader, Flughaut als doppelseitige Fläche.
static func wings(torso: Node3D, bone: Variant, skin: Variant, span := 1.0) -> void:
	if disguise:
		return
	var pivots: Array = []
	for side in [-1.0, 1.0]:
		var s: float = side
		var wing := P.pivot(torso, Vector3(s*0.10, 0.34, 0.14))
		wing.name = "Flügel"
		wing.set_meta("side", s)
		var root := Vector3.ZERO
		var elbow := Vector3(s*0.28*span, 0.20*span, 0.07)
		var tip := Vector3(s*0.52*span, 0.08*span, 0.11)
		var low_a := Vector3(s*0.40*span, -0.14*span, 0.10)
		var low_b := Vector3(s*0.22*span, -0.08*span, 0.07)
		var low_c := Vector3(s*0.02, -0.22*span, 0.04)
		segment(wing, root, elbow, 0.030, bone)
		segment(wing, elbow, tip, 0.022, bone)
		segment(wing, elbow, low_a, 0.014, bone)
		segment(wing, elbow, low_b, 0.014, bone)
		fan(wing, [root, elbow, tip, low_a, low_b, low_c], skin)
		pivots.append(wing)
	torso.get_parent().get_parent().set_meta("wings", pivots)


static func fan(root: Node3D, points: Array, color: Variant) -> MeshInstance3D:
	var faces := PackedVector3Array()
	for i in range(1, points.size()-1):
		faces.append_array([points[0], points[i], points[i+1]])
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat(color)
	root.add_child(part)
	return part


static func tail(hips: Node3D, color: Variant, tip: Variant, ribbon := "") -> void:
	if disguise:
		return
	var root := P.pivot(hips, Vector3(0,-0.04,0.12))
	root.name = "Schwanz"
	var points := [Vector3.ZERO, Vector3(0.02,-0.12,0.10), Vector3(0.05,-0.30,0.18), Vector3(0.09,-0.50,0.15), Vector3(0.12,-0.64,0.06)]
	chain(root, points, 0.034, 0.018, color)
	box(root, Vector3(0.075, 0.075, 0.018), Vector3(0.13,-0.69,0.03), tip, Vector3(0.55,0,PI*0.25))
	if not ribbon.is_empty():
		for side in [-1.0, 1.0]:
			box(root, Vector3(0.05,0.032,0.012), Vector3(0.05+side*0.035,-0.30,0.19), ribbon, Vector3(0.4,0,side*0.5))
		box(root, Vector3(0.022,0.026,0.020), Vector3(0.05,-0.30,0.19), ribbon)
	hips.get_parent().set_meta("tail", root)


## Langes Haar über den Rücken, Seitensträhnen und Pony.
static func long_hair(head: Node3D, color: Variant, length := 0.40, fringe := true) -> void:
	layer = 2
	box(head, Vector3(0.262, length, 0.055), Vector3(0, 0.275-length*0.5, 0.118), color)
	for side in [-1.0, 1.0]:
		box(head, Vector3(0.040, length*0.78, 0.090), Vector3(side*0.128, 0.255-length*0.39, 0.035), color)
		box(head, Vector3(0.046, length*0.62, 0.060), Vector3(side*0.124, 0.250-length*0.31, -0.075), color)
	box(head, Vector3(0.252, 0.070, 0.250), Vector3(0, 0.262, 0.004), color)
	if fringe:
		box(head, Vector3(0.236, 0.048, 0.030), Vector3(0.012, 0.246, -0.112), color, Vector3(0,0,-0.06))
	layer = -1


static func bob(head: Node3D, color: Variant) -> void:
	layer = 2
	box(head, Vector3(0.256, 0.075, 0.252), Vector3(0, 0.262, 0.004), color)
	box(head, Vector3(0.262, 0.17, 0.055), Vector3(0, 0.175, 0.118), color)
	for side in [-1.0, 1.0]:
		box(head, Vector3(0.042, 0.17, 0.17), Vector3(side*0.128, 0.175, 0.025), color)
	box(head, Vector3(0.232, 0.042, 0.030), Vector3(0, 0.248, -0.112), color)
	layer = -1


static func bun(head: Node3D, color: Variant, at := Vector3(0, 0.345, 0.08)) -> void:
	layer = 2
	box(head, Vector3(0.250, 0.068, 0.250), Vector3(0, 0.262, 0.004), color)
	box(head, Vector3(0.11, 0.09, 0.10), at, color, Vector3(0.3,0.785,0))
	layer = -1


static func braids(head: Node3D, color: Variant, band: Variant) -> void:
	layer = 2
	box(head, Vector3(0.250, 0.066, 0.250), Vector3(0, 0.262, 0.004), color)
	box(head, Vector3(0.262, 0.12, 0.05), Vector3(0, 0.21, 0.118), color)
	for side in [-1.0, 1.0]:
		var s: float = side
		for i in 4:
			box(head, Vector3(0.048, 0.07, 0.048), Vector3(s*0.122, 0.13-i*0.065, 0.06-i*0.012), color, Vector3(0,0.4*s,0))
		box(head, Vector3(0.052, 0.022, 0.052), Vector3(s*0.122, -0.13, 0.012), band)
	layer = -1


static func ponytail(head: Node3D, color: Variant, band: Variant) -> void:
	layer = 2
	box(head, Vector3(0.250, 0.062, 0.250), Vector3(0, 0.262, 0.004), color)
	box(head, Vector3(0.05, 0.04, 0.05), Vector3(0, 0.26, 0.135), band)
	chain(head, [Vector3(0,0.26,0.15), Vector3(0,0.18,0.20), Vector3(0,0.03,0.20), Vector3(0,-0.10,0.17)], 0.075, 0.04, color)
	layer = -1


## Rock: Bund an der Hüfte, je ein Stoffteil pro Oberschenkel. So folgt der Rock den Beinen
## beim Stehen und beim Sitzen.
static func skirt(body: Node3D, color: Variant, length := 0.26, flare := 0.06, trim := "") -> void:
	layer = 5
	var hips: Node3D = body._hips
	box(hips, Vector3(0.36+flare*0.4, 0.07, 0.26+flare*0.3), Vector3(0, 0.035, 0), color)
	box(hips, Vector3(0.10, length*0.55, 0.24), Vector3(0, -0.05-length*0.27, 0), color)
	for index in body._thighs.size():
		var side := 1.0 if index==0 else -1.0
		var thigh: Node3D = body._thighs[index]
		box(thigh, Vector3(0.19+flare, length, 0.23+flare*0.7), Vector3(side*flare*0.25, 0.08-length*0.5, 0), color)
		if not trim.is_empty():
			box(thigh, Vector3(0.20+flare, 0.025, 0.24+flare*0.7), Vector3(side*flare*0.25, 0.08-length, 0), trim)
	layer = -1


## Mantelschöße, die wie der Rock den Oberschenkeln folgen.
static func coat_tails(body: Node3D, color: Variant, lining: Variant, length := 0.48) -> void:
	layer = 5
	box(body._hips, Vector3(0.40, 0.12, 0.28), Vector3(0, -0.01, 0), color)
	for index in body._thighs.size():
		var side := 1.0 if index==0 else -1.0
		var thigh: Node3D = body._thighs[index]
		box(thigh, Vector3(0.20, length, 0.25), Vector3(side*0.02, 0.06-length*0.5, 0.005), color)
		box(thigh, Vector3(0.012, length*0.95, 0.22), Vector3(-side*0.095, 0.06-length*0.5, 0.0), lining)
	layer = -1


static func high_collar(torso: Node3D, color: Variant, lining: Variant) -> void:
	layer = 5
	for side in [-1.0, 1.0]:
		box(torso, Vector3(0.05, 0.16, 0.20), Vector3(side*0.105, 0.47, 0.03), color, Vector3(0,0,side*-0.25))
		box(torso, Vector3(0.012, 0.14, 0.18), Vector3(side*0.08, 0.47, 0.03), lining, Vector3(0,0,side*-0.25))
	box(torso, Vector3(0.24, 0.15, 0.05), Vector3(0, 0.47, 0.12), color)
	layer = -1


## Gerade Schulterpartie für Figuren mit Jacke über dem Oberteil.
static func jacket(torso: Node3D, color: Variant, inner: Variant, open_width := 0.10) -> void:
	layer = 5
	box(torso, Vector3(0.455, 0.40, 0.268), Vector3(0, 0.23, 0.002), color)
	box(torso, Vector3(open_width, 0.30, 0.012), Vector3(0, 0.26, -0.136), inner)
	layer = -1


static func stockings(body: Node3D, color: Variant, stripe := "") -> void:
	layer = 9
	for shin in body._shins:
		box(shin, Vector3(0.130, 0.27, 0.165), Vector3(0, -0.13, 0), color)
		if not stripe.is_empty():
			for i in 3:
				box(shin, Vector3(0.134, 0.022, 0.169), Vector3(0, -0.04-i*0.08, 0), stripe)
	for thigh in body._thighs:
		box(thigh, Vector3(0.152, 0.18, 0.192), Vector3(0, -0.25, 0), color)
	layer = -1


static func boots(body: Node3D, color: Variant, buckle := "") -> void:
	layer = 6
	for shin in body._shins:
		box(shin, Vector3(0.140, 0.20, 0.175), Vector3(0, -0.25, 0), color)
		box(shin, Vector3(0.154, 0.115, 0.255), Vector3(0, -0.353, -0.05), color)
		if not buckle.is_empty():
			box(shin, Vector3(0.05, 0.03, 0.012), Vector3(0, -0.22, -0.09), buckle, Vector3.ZERO, 0.2)
	layer = -1


static func earrings(head: Node3D, color: Variant, drop := 0.04) -> void:
	for side in [-1.0, 1.0]:
		box(head, Vector3(0.016, drop, 0.016), Vector3(side*0.128, 0.105-drop*0.5, 0.01), color, Vector3.ZERO, 0.3)


static func pointy_ears(head: Node3D, skin: Variant) -> void:
	if disguise:
		return
	for side in [-1.0, 1.0]:
		box(head, Vector3(0.022, 0.035, 0.06), Vector3(side*0.13, 0.17, 0.0), skin, Vector3(0.35,0,side*-0.55))


static func round_glasses(head: Node3D, frame: Variant, lens: Variant) -> void:
	for side in [-1.0, 1.0]:
		box(head, Vector3(0.056, 0.046, 0.010), Vector3(side*0.051, 0.178, -0.121), frame)
		box(head, Vector3(0.042, 0.034, 0.012), Vector3(side*0.051, 0.178, -0.124), lens)
	box(head, Vector3(0.03, 0.008, 0.01), Vector3(0, 0.183, -0.122), frame)


static func lashes(head: Node3D, color: Variant) -> void:
	for side in [-1.0, 1.0]:
		box(head, Vector3(0.050, 0.010, 0.008), Vector3(side*0.051, 0.190, -0.118), color, Vector3(0,0,side*0.18))
	box(head, Vector3(0.050, 0.010, 0.006), Vector3(0, 0.091, -0.116), Color("#8d2d3d"))


static func scale_body(body: Node3D, factor: Vector3) -> void:
	body.scale = factor


static func _find_box(root: Node3D, size: Vector3) -> Array:
	var found := []
	for child in root.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh and (child.mesh as BoxMesh).size.is_equal_approx(size):
			found.append(child)
	return found


## Sanduhr-Figur im Block-Stil: schmalere Schultern, Brust, Taille, breitere Hüfte, schlankere Glieder.
## shirt ist die Oberteilfarbe, lower die Farbe von Hüfte/Rock-Bund.
static func female_body(body: Node3D, shirt: Variant, lower: Variant, bust := 1.0, frame := 1.0) -> void:
	var torso: Node3D = body._torso
	for part in _find_box(torso, Vector3(0.44, 0.39, 0.255)):
		part.hide()
	for part in _find_box(body._hips, Vector3(0.34, 0.19, 0.24)):
		part.hide()
	box(torso, Vector3(0.35*frame, 0.15, 0.225), Vector3(0, 0.345, 0), shirt)
	box(torso, Vector3(0.25*frame, 0.12, 0.18), Vector3(0, 0.215, 0), shirt)
	box(torso, Vector3(0.30*frame, 0.10, 0.205), Vector3(0, 0.105, 0), shirt)
	# Brust als zwei weiche Blöcke, deutlich vor dem Oberkörper.
	for side in [-1.0, 1.0]:
		box(torso, Vector3(0.140, 0.120, 0.11*bust), Vector3(side*0.070, 0.300, -0.105-0.05*bust), shirt, Vector3(0.18,0,0))
		box(torso, Vector3(0.120, 0.06, 0.08*bust), Vector3(side*0.070, 0.245, -0.10-0.04*bust), shirt, Vector3(-0.35,0,0))
	box(body._hips, Vector3(0.40, 0.17, 0.25), Vector3(0, -0.012, 0.012), lower)
	box(body._hips, Vector3(0.34, 0.10, 0.08), Vector3(0, -0.04, 0.12), lower)
	for index in body._arms.size():
		var side := -1.0 if index==0 else 1.0
		var arm: Node3D = body._arms[index]
		arm.position.x = side*0.225*frame
		# Nur die Teile verschlanken: die Gelenke selbst müssen unskaliert bleiben,
		# sonst kann das Crew-Modell die Arme nicht mehr ausrichten.
		for joint in [arm, body._forearms[index]]:
			for part in joint.get_children():
				if part is MeshInstance3D:
					part.scale = Vector3(0.80, 1.0, 0.85)
	for thigh in body._thighs:
		thigh.scale = Vector3(0.86, 1.0, 0.90)
		thigh.position.x = signf(thigh.position.x)*0.095
	for shin in body._shins:
		shin.scale = Vector3(0.84, 1.0, 0.90)
	torso.scale.x = 1.0


## Gesichtszüge: große Augen mit Glanzpunkt, Wimpern, Mund und Brauen je nach Stimmung.
## iris darf eine Farbe oder ein Array [rechts, links] für zwei verschiedene Augenfarben sein.
## mood: "friendly" (Lächeln), "serious" (gerade Brauen, gerader Mund), "smirk" (schiefes Grinsen).
static func friendly_face(head: Node3D, iris: Variant, lashes_color: Variant, lips: Variant, blush := true, mood := "friendly") -> void:
	# Eigene Gesichter ersetzen die automatischen Gesichtszüge (crew_face.gd).
	var detail := head.get_node_or_null("FaceDetail")
	if detail:
		detail.hide()
	for brow in _find_box(head, Vector3(0.049, 0.009, 0.009)):
		var outer := -1.0 if brow.position.x>0 else 1.0
		match mood:
			"serious":
				brow.rotation.z = -outer*0.10
				brow.position.y = 0.199
				brow.scale = Vector3(1.1, 1.5, 1.0)
			"smirk":
				brow.rotation.z = outer*(0.20 if brow.position.x>0 else 0.02)
				brow.position.y = 0.209 if brow.position.x>0 else 0.203
			_:
				brow.rotation.z = outer*0.16
				brow.position.y = 0.207
	for eye in _find_box(head, Vector3(0.044, 0.019, 0.006)) + _find_box(head, Vector3(0.016, 0.019, 0.007)):
		eye.hide()
	for mouth in _find_box(head, Vector3(0.061, 0.008, 0.007)):
		mouth.hide()
	var eye_height := 0.026 if mood=="serious" else 0.034
	for side in [-1.0, 1.0]:
		var x: float = side*0.051
		var tint: Variant = iris[0 if side<0 else 1] if iris is Array else iris
		box(head, Vector3(0.050, eye_height, 0.006), Vector3(x, 0.176, -0.114), "#f6ece6")
		box(head, Vector3(0.026, eye_height-0.002, 0.007), Vector3(x-side*0.002, 0.174, -0.117), tint)
		box(head, Vector3(0.008, 0.008, 0.008), Vector3(x+0.006, 0.172+eye_height*0.3, -0.120), "#ffffff", Vector3.ZERO, 0.4)
		box(head, Vector3(0.056, 0.007, 0.008), Vector3(x, 0.176+eye_height*0.5+0.002, -0.118), lashes_color, Vector3(0,0,-side*0.08))
		box(head, Vector3(0.014, 0.007, 0.008), Vector3(x+side*0.031, 0.179+eye_height*0.5, -0.118), lashes_color, Vector3(0,0,-side*0.55))
		if blush:
			box(head, Vector3(0.030, 0.014, 0.004), Vector3(side*0.074, 0.138, -0.112), Color(0.93,0.45,0.52,0.55))
	match mood:
		"serious":
			box(head, Vector3(0.050, 0.009, 0.006), Vector3(0, 0.092, -0.115), lips)
		"smirk":
			box(head, Vector3(0.040, 0.009, 0.006), Vector3(0.004, 0.092, -0.115), lips, Vector3(0,0,0.10))
			box(head, Vector3(0.013, 0.008, 0.006), Vector3(-0.024, 0.098, -0.115), lips, Vector3(0,0,0.5))
		_:
			for side in [-1.0, 1.0]:
				box(head, Vector3(0.012, 0.008, 0.006), Vector3(side*0.025, 0.096, -0.115), lips, Vector3(0,0,side*-0.45))
			box(head, Vector3(0.036, 0.010, 0.006), Vector3(0, 0.091, -0.115), lips)


## Kantige Kapuze aus Blöcken mit Öffnungen für die Hörner (statt der runden Dealer-Kapuze).
static func hood(head: Node3D, cloth: Variant, lining: Variant) -> void:
	layer = 5
	box(head, Vector3(0.30, 0.065, 0.29), Vector3(0, 0.305, 0.02), cloth)
	for side in [-1.0, 1.0]:
		box(head, Vector3(0.045, 0.25, 0.27), Vector3(side*0.148, 0.165, 0.025), cloth)
		box(head, Vector3(0.012, 0.23, 0.035), Vector3(side*0.124, 0.17, -0.113), lining)
		segment(head, Vector3(side*0.05, 0.05, -0.13), Vector3(side*0.055, -0.07, -0.135), 0.010, lining)
	box(head, Vector3(0.30, 0.28, 0.06), Vector3(0, 0.15, 0.148), cloth)
	box(head, Vector3(0.24, 0.018, 0.035), Vector3(0, 0.265, -0.113), lining)
	box(head, Vector3(0.20, 0.10, 0.05), Vector3(0, 0.02, 0.17), cloth, Vector3(0.35,0,0))
	layer = -1


## Große, kantige Schildmütze. Seitlich kommen die Hörner durch.
static func cap(head: Node3D, crown: Variant, brim: Variant, patch: Variant) -> void:
	layer = 3
	box(head, Vector3(0.285, 0.11, 0.285), Vector3(0, 0.300, 0.01), crown)
	box(head, Vector3(0.18, 0.04, 0.18), Vector3(0, 0.37, 0.02), crown)
	box(head, Vector3(0.27, 0.022, 0.17), Vector3(0, 0.262, -0.20), brim, Vector3(-0.12,0,0))
	box(head, Vector3(0.035, 0.02, 0.035), Vector3(0, 0.395, 0.02), brim)
	box(head, Vector3(0.07, 0.05, 0.01), Vector3(0.05, 0.31, -0.135), patch, Vector3.ZERO, 0.2)
	layer = -1


static func top_hat(head: Node3D, color: Variant, band: Variant, tilt := -0.10) -> void:
	layer = 5
	var hat := P.pivot(head, Vector3(0.0, 0.29, 0.0))
	hat.name = "Zylinder"
	hat.rotation.z = tilt
	box(hat, Vector3(0.34, 0.018, 0.32), Vector3(0, 0.0, 0.0), color)
	box(hat, Vector3(0.22, 0.20, 0.21), Vector3(0, 0.105, 0.0), color)
	box(hat, Vector3(0.226, 0.035, 0.216), Vector3(0, 0.03, 0.0), band)
	box(hat, Vector3(0.04, 0.05, 0.01), Vector3(0.07, 0.035, -0.112), "#c21f3a", Vector3(0,0,0.785), 0.6)

	layer = -1