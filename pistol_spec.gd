extends RefCounted

const Props := preload("res://prop_mesh.gd")
const DEFAULT_CAPACITY := 12
const EXTENDED_CAPACITY := 18
const RELOAD_TIME := 1.10
const PICKUP_TIME := 1.52
const INSPECT_TIME := 1.35
const RANGE := 75.0
const PARTS := {&"sight": &"dot", &"magazine": &"extended", &"barrel": &"brake"}


static func build(root: Node3D) -> Dictionary:
	var polymer := Props.material("#292d31", 0.12)
	var steel := Props.material("#525e65", 0.65, 0.36)
	var dark := Props.material("#15181c", 0.3)
	var trim := Props.material("#aab1af", 0.65, 0.32)
	var slide := Props.pivot(root, Vector3.ZERO)
	Props.box(slide, Vector3(0.055, 0.051, 0.235), Vector3(0, 0.041, -0.10), steel)
	Props.box(root, Vector3(0.049, 0.029, 0.21), Vector3(0, 0.008, -0.085), polymer)
	var grip := Props.box(root, Vector3(0.054, 0.113, 0.064), Vector3(0, -0.051, 0.004), polymer)
	grip.rotation.x = deg_to_rad(13.0)
	Props.box(root, Vector3(0.022, 0.008, 0.08), Vector3(0, -0.042, -0.064), dark)
	Props.box(root, Vector3(0.020, 0.046, 0.009), Vector3(0, -0.020, -0.101), dark)
	Props.box(root, Vector3(0.011, 0.022, 0.014), Vector3(0, -0.024, -0.050), trim)
	Props.box(slide, Vector3(0.019, 0.012, 0.018), Vector3(0, 0.069, -0.178), trim)
	Props.box(slide, Vector3(0.030, 0.011, 0.015), Vector3(0, 0.067, 0.001), dark)
	for index in range(5):
		var z := -0.017 - index * 0.009
		for side in [-1, 1]:
			Props.box(slide, Vector3(0.002, 0.033, 0.003), Vector3(side * 0.028, 0.042, z), dark)
	var muzzle := Props.cylinder(slide, 0.012, 0.035, Vector3(0, 0.042, -0.216), dark)
	muzzle.rotation.x = PI * 0.5

	var mag := Props.pivot(root, Vector3(0, -0.105, 0.015))
	var stock_feed := Props.box(mag, Vector3(0.053, 0.024, 0.063), Vector3.ZERO, dark)
	var extended_mag := Props.box(mag, Vector3(0.050, 0.044, 0.059), Vector3(0, -0.022, 0), steel)
	extended_mag.hide()
	var sight := Props.pivot(slide, Vector3(0, 0.072, -0.035))
	Props.box(sight, Vector3(0.050, 0.013, 0.040), Vector3.ZERO, dark)
	for side in [-1, 1]:
		Props.box(sight, Vector3(0.006, 0.031, 0.038), Vector3(side * 0.021, 0.017, 0), dark)
	Props.box(sight, Vector3(0.049, 0.006, 0.038), Vector3(0, 0.034, 0), dark)
	Props.box(sight, Vector3(0.008, 0.008, 0.005), Vector3(0, 0.018, 0), Props.material("#e16847"))
	sight.hide()
	var brake := Props.box(slide, Vector3(0.054, 0.057, 0.063), Vector3(0, 0.041, -0.244), dark)
	for side in [-1, 1]:
		for index in range(3):
			Props.box(brake, Vector3(0.002, 0.011, 0.008), Vector3(side * 0.028, 0.006, index * 0.013 - 0.013), steel)
	brake.hide()
	return {"slide": slide, "magazine": mag, "stock_feed": stock_feed, "extended": extended_mag, "sight": sight, "barrel": brake}
