extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Outfits := preload("res://outfit_catalog.gd")
const HAWAII := "#24776c"


static func floral_print(root: Node3D, depth := 0.132) -> void:
	var coral := Props.material("#e98051")
	var cream := Props.material("#f7d593")
	var leaf := Props.material("#94b586")
	for side in [-1, 1]:
		for spot in [Vector2(-0.104, 0.30), Vector2(0.048, 0.26), Vector2(0.112, 0.15), Vector2(-0.074, 0.09)]:
			var z: float = side * depth
			var flower := Props.pivot(root, Vector3(spot.x, spot.y, z))
			for petal in range(5):
				var angle := TAU * float(petal) / 5.0
				var oval := Props.ellipsoid(flower, Vector3(0.014, 0.008, 0.0025), Vector3(cos(angle) * 0.014, sin(angle) * 0.014, 0), coral)
				oval.rotation.z = angle
			Props.ellipsoid(flower, Vector3(0.009, 0.009, 0.003), Vector3(0, 0, side * 0.002), cream)
			var sprig := Props.ellipsoid(flower, Vector3(0.018, 0.007, 0.002), Vector3(0.030, -0.024, 0), leaf)
			sprig.rotation.z = -0.58


static func gloves(root: Node3D, id: StringName) -> void:
	var cloth := Props.material(Outfits.item(id).color)
	var hem := Props.material(Color(Outfits.item(id).color).darkened(0.3).to_html(false))
	for side in [-1, 1]:
		var pair := Props.pivot(root, Vector3(side * 0.058, 0, 0))
		pair.rotation.y = side * 0.13
		Props.box(pair, Vector3(0.082, 0.028, 0.085), Vector3.ZERO, cloth)
		Props.box(pair, Vector3(0.074, 0.024, 0.062), Vector3(0, 0, -0.070), cloth)
		Props.box(pair, Vector3(0.026, 0.024, 0.055), Vector3(-side * 0.050, 0, -0.012), cloth).rotation.y = side * 0.45
		Props.box(pair, Vector3(0.076, 0.032, 0.036), Vector3(0, 0, 0.058), hem)


## Maske vor dem Gesicht, um die Mitte des Mundtuchs gebaut. Liefert den Stoff des Tuchs; &"" ist die normale.
static func mask(root: Node3D, id: StringName) -> Material:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	var look := Outfits.item(id)
	var cloth := Props.material(look.get("color","#25292d"))
	if look.get("full",false):
		var hole := Props.material("#15181a")
		var shade := Props.material(Color(look.color).darkened(0.16).to_html(false))
		Props.box(root, Vector3(0.232, 0.222, 0.022), Vector3(0, 0.070, -0.036), cloth)
		Props.box(root, Vector3(0.036, 0.068, 0.018), Vector3(0, 0.062, -0.052), shade)
		for side in [-1, 1]:
			Props.box(root, Vector3(0.056, 0.026, 0.006), Vector3(side * 0.053, 0.104, -0.047), hole)
			Props.box(root, Vector3(0.060, 0.012, 0.010), Vector3(side * 0.053, 0.130, -0.049), shade)
			Props.box(root, Vector3(0.014, 0.034, 0.170), Vector3(side * 0.119, 0.070, 0.045), hole)
		Props.box(root, Vector3(0.082, 0.010, 0.006), Vector3(0, 0.000, -0.047), hole)
	return cloth


static func glasses(root: Node3D) -> void:
	var frame := Props.material("#2c2524", 0.4)
	var lens := Props.material("#302b36", 0.45, 0.25)
	for side in [-1, 1]:
		Props.box(root, Vector3(0.082, 0.048, 0.011), Vector3(side * 0.051, 0, 0), frame)
		Props.box(root, Vector3(0.069, 0.035, 0.011), Vector3(side * 0.051, 0, -0.006), lens)
		Props.box(root, Vector3(0.009, 0.008, 0.115), Vector3(side * 0.103, 0.011, 0.052), frame)
	Props.box(root, Vector3(0.025, 0.008, 0.014), Vector3(0, 0.007, 0), frame)


static func vest(root: Node3D, id: StringName) -> void:
	var data := Outfits.item(id)
	var cloth := Props.material(data.color)
	var webbing := Props.material("#292e2d")
	var edge := Props.material("#a29c82" if id == &"light_vest" else "#5c6969")
	var depth := 0.080 if id == &"heavy_vest" else 0.055
	Props.box(root, Vector3(0.39, 0.31, depth), Vector3(0, 0.20, -0.127), cloth)
	Props.box(root, Vector3(0.37, 0.28, depth), Vector3(0, 0.21, 0.125), cloth)
	for side in [-1, 1]:
		Props.box(root, Vector3(0.084, 0.055, 0.29), Vector3(side * 0.124, 0.367, 0), cloth)
		Props.box(root, Vector3(0.043, 0.11, 0.237), Vector3(side * 0.182, 0.14, 0), webbing)
		Props.box(root, Vector3(0.039, 0.066, 0.023), Vector3(side * 0.124, 0.31, -0.166), edge)
	if id != &"light_vest":
		for column in range(3):
			Props.box(root, Vector3(0.075, 0.092, 0.040), Vector3((column - 1) * 0.094, 0.149, -0.169), webbing)
	else:
		Props.box(root, Vector3(0.26, 0.018, 0.026), Vector3(0, 0.142, -0.163), edge)
