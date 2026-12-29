extends RefCounted

const Props := preload("res://prop_mesh.gd")
const TUBES := {
	&"compact_scope": Vector3(0.130, 0.028, 0.029),
	&"scope_4x": Vector3(0.175, 0.031, 0.034),
	&"scope": Vector3(0.225, 0.027, 0.0215),
	&"scope_16x": Vector3(0.265, 0.031, 0.0235),
}


static func build(root: Node3D, top: float, muzzle: float, sidearm: bool, dark: Material, trim: Material, fine := false) -> Dictionary:
	var mounts := {}
	var eyes := {}
	var radii := {}
	var iron := Props.pivot(root, Vector3.ZERO)
	var iron_rear := Vector3(0, top + (0.008 if fine else 0.021), 0.005 if sidearm or fine else 0.05)
	if fine:
		# Flache Kimme und schmales Korn direkt auf dem Verschluss.
		for side in [-1, 1]:
			Props.box(iron, Vector3(0.0095, 0.010, 0.011), iron_rear + Vector3(side * 0.0098, -0.004, 0), dark)
			Props.box(iron, Vector3(0.003, 0.003, 0.002), iron_rear + Vector3(side * 0.0098, -0.002, 0.006), Props.material("#e9efe9"))
		var post := Vector3(0, top + 0.004, muzzle + 0.030)
		Props.box(iron, Vector3(0.0048, 0.009, 0.010), post, dark)
		Props.box(iron, Vector3(0.003, 0.003, 0.002), post + Vector3(0, 0.002, 0.0055), Props.material("#ff7a45"))
	else:
		for side in [-1, 1]:
			Props.box(iron, Vector3(0.010, 0.021, 0.018), iron_rear + Vector3(side * 0.017, -0.003, 0), dark)
		Props.box(iron, Vector3(0.046, 0.007, 0.019), iron_rear + Vector3.DOWN * 0.016, dark)
		var blade := Vector3(0, iron_rear.y - 0.012, muzzle + 0.049)
		Props.box(iron, Vector3(0.010, 0.023, 0.018), blade, trim)
		Props.box(iron, Vector3(0.005, 0.004, 0.003), blade + Vector3(0, 0.008, 0.011), Props.material("#e6bc76"))
	mounts[&"iron"] = iron
	eyes[&"iron"] = iron_rear

	for sight in [&"dot", &"holo"]:
		var holo: bool = sight == &"holo"
		var window := Props.pivot(root, Vector3(0, top + (0.048 if holo else 0.036), -0.064))
		_open_sight(window, holo, dark, trim)
		mounts[sight] = window
		eyes[sight] = window.position

	for id in TUBES:
		var dimensions: Vector3 = TUBES[id]
		# Der hintere Ring steht immer noch auf dem Gehäuse, sonst hinge das Glas dahinter in der Luft.
		var rear := Vector3(0, top + dimensions.z + 0.015, 0.008 + dimensions.x * 0.335)
		var tube := Props.pivot(root, rear)
		_scope_tube(tube, dimensions, dark, trim)
		mounts[id] = tube
		eyes[id] = rear
		radii[id] = dimensions.z * 0.92
	return {"mounts": mounts, "eyes": eyes, "radii": radii}


static func build_loot(root: Node3D, id: StringName) -> void:
	var dark := Props.material("#202629", 0.27)
	var trim := Props.material("#526065", 0.64)
	if TUBES.has(id):
		var dimensions: Vector3 = TUBES[id]
		_scope_tube(Props.pivot(root, Vector3(0, 0.015, dimensions.x * 0.5)), dimensions, dark, trim)
	else:
		_open_sight(root, id == &"holo", dark, trim)


static func _open_sight(parent: Node3D, holo: bool, dark: Material, trim: Material) -> void:
	var width := 0.081 if holo else 0.058
	var height := 0.066 if holo else 0.048
	var depth := 0.048 if holo else 0.030
	Props.box(parent, Vector3(width + 0.012, 0.023, depth + 0.022), Vector3(0, -height * 0.5 - 0.011, -0.005), dark)
	Props.box(parent, Vector3(width, 0.010, depth), Vector3(0, height * 0.5, 0), trim)
	for side in [-1, 1]:
		Props.box(parent, Vector3(0.011, height, depth), Vector3(side * width * 0.5, 0, 0), dark)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.30, 0.70, 0.78, 0.13)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Props.box(parent, Vector3(width, height, 0.002), Vector3(0, 0, -0.01), glass)
	var light := Props.material("#ff594b")
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dot := Props.cylinder(parent, 0.00155, 0.0007, Vector3(0, 0, -0.006), light)
	dot.rotation.x = PI * 0.5
	if holo:
		_ring(parent, 0.0145, 0.00066, Vector3(0, 0, -0.006), light)
		for side in [-1, 1]:
			Props.box(parent, Vector3(0.004, 0.0010, 0.001), Vector3(side * 0.017, 0, -0.006), light)
			Props.box(parent, Vector3(0.0010, 0.004, 0.001), Vector3(0, side * 0.017, -0.006), light)


static var _housings := {}


## Zielfernrohr wie im echten Leben: Okular, schlankes Rohr mit zwei Verstelltürmen und Ringen, vorn das
## geriffelte Objektiv. Gehäuse und Anbauteile sind ein einziges Mesh.
static func _scope_tube(parent: Node3D, dimensions: Vector3, dark: Material, trim: Material) -> void:
	var length := dimensions.x
	var bell := dimensions.y
	var eyepiece := dimensions.z
	var slim := minf(bell,eyepiece)*0.60
	# Einmal je Maß gebaut: Jeder Polizist mit Zielfernrohr rechnete es sonst neu.
	if not _housings.has(dimensions):
		var turned := Turned.new()
		var ribs := 0.0016
		# Von hinten nach vorn: Abstand (Anteil der Länge), Radius, Riffelung.
		turned.lathe([[0.0,eyepiece*0.94,0.0],[0.012,eyepiece,0.0],[0.17,eyepiece,0.0],[0.19,eyepiece*0.90,0.0],[0.195,eyepiece*1.02,ribs],[0.25,eyepiece*1.02,ribs],
			[0.255,eyepiece*0.86,0.0],[0.30,slim,0.0],[0.60,slim,0.0],[0.68,bell*0.92,0.0],[0.685,bell,ribs*1.5],[0.95,bell,ribs*1.5],[0.955,bell*0.97,0.0],[1.0,bell*0.97,0.0]],length)
		var middle := -length*0.45
		turned.box(Vector3(slim*2.3,slim*2.3,length*0.10),Vector3(0,0,middle))
		turned.knob(Vector3(0,slim*1.05,middle),Vector3.UP,slim*0.92,slim*1.55)
		turned.knob(Vector3(slim*1.05,0,middle),Vector3.RIGHT,slim*0.92,slim*1.35)
		var foot := eyepiece+0.015
		for at in [-length*0.335,-length*0.565]:
			turned.band(at,slim*1.24,0.012)
			turned.box(Vector3(slim*1.5,foot-slim*0.9,0.012),Vector3(0,-(foot+slim*0.9)*0.5,at))
		_housings[dimensions] = turned.finish()
	var housing := MeshInstance3D.new()
	housing.mesh = _housings[dimensions]
	# Auch von innen zeichnen, sonst sieht man schräg durch die Rohrwand.
	var wall: StandardMaterial3D = dark.duplicate()
	wall.cull_mode = BaseMaterial3D.CULL_DISABLED
	housing.material_override = wall
	parent.add_child(housing)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.17, 0.24, 0.80)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.12
	glass.metallic_specular = 0.9
	for lens in [Vector2(bell, -length+0.007), Vector2(eyepiece, -0.005)]:
		var pane := Props.cylinder(parent, lens.x*0.95, 0.002, Vector3(0, 0, lens.y), glass)
		(pane.mesh as CylinderMesh).radial_segments = 24
		pane.rotation.x = PI * 0.5


## Drehteile und Klötze in einem Mesh, flach schattiert.
class Turned:
	const SIDES := 40
	var points := PackedVector3Array()
	var normals := PackedVector3Array()

	func lathe(profile: Array, length: float) -> void:
		for i in profile.size()-1:
			_ring_strip(_circle(-profile[i][0]*length,profile[i][1],profile[i][2]),_circle(-profile[i+1][0]*length,profile[i+1][1],profile[i+1][2]))

	func band(at: float, radius: float, width: float) -> void:
		var back := _circle(at+width*0.5,radius,0.0)
		var front := _circle(at-width*0.5,radius,0.0)
		_ring_strip(_circle(at+width*0.5,radius*0.75,0.0),back)
		_ring_strip(back,front)
		_ring_strip(front,_circle(at-width*0.5,radius*0.75,0.0))

	func knob(at: Vector3, up: Vector3, radius: float, height: float) -> void:
		var turn := Basis(Quaternion(Vector3.FORWARD,up))
		var start := points.size()
		var rings := [[0.0,radius*0.8,0.0],[0.30,radius*0.8,0.0],[0.32,radius,0.0011],[0.92,radius,0.0011],[1.0,radius*0.86,0.0],[1.0,0.0001,0.0]]
		for i in rings.size()-1:
			_ring_strip(_circle(-rings[i][0]*height,rings[i][1],rings[i][2]),_circle(-rings[i+1][0]*height,rings[i+1][1],rings[i+1][2]))
		for i in range(start,points.size()):
			points[i] = at+turn*points[i]
			normals[i] = turn*normals[i]

	func box(size: Vector3, at: Vector3) -> void:
		var arrays := BoxMesh.new()
		arrays.size = size
		var data := arrays.get_mesh_arrays()
		for index in data[Mesh.ARRAY_INDEX]:
			points.append(at+data[Mesh.ARRAY_VERTEX][index])
			normals.append(data[Mesh.ARRAY_NORMAL][index])

	func _circle(z: float, radius: float, groove: float) -> PackedVector3Array:
		var ring := PackedVector3Array()
		for k in SIDES:
			var angle := TAU*k/SIDES
			var out := radius-(groove if k%2==1 else 0.0)
			ring.append(Vector3(cos(angle)*out,sin(angle)*out,z))
		return ring

	func _ring_strip(back: PackedVector3Array, front: PackedVector3Array) -> void:
		for k in SIDES:
			var n := (k+1)%SIDES
			for corners in [[back[k],back[n],front[n]],[back[k],front[n],front[k]]]:
				var normal: Vector3 = (corners[1]-corners[0]).cross(corners[2]-corners[0])
				if normal.length_squared()<1e-18:
					continue
				normal = normal.normalized()
				var middle: Vector3 = (corners[0]+corners[1]+corners[2])/3.0
				var outward := Vector3(middle.x,middle.y,0.0)
				if normal.dot(outward)<-1e-9:
					normal = -normal
				if (corners[2]-corners[0]).cross(corners[1]-corners[0]).dot(normal)<0.0:
					corners = [corners[0],corners[2],corners[1]]
				points.append_array(PackedVector3Array(corners))
				normals.append_array([normal,normal,normal])

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return mesh


static func _ring(parent: Node3D, radius: float, thickness: float, at: Vector3, material: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness * 0.5
	mesh.outer_radius = radius + thickness * 0.5
	mesh.rings = 28
	mesh.ring_segments = 8
	var ring := Props.piece(parent, mesh, at, material)
	ring.rotation.x = PI * 0.5
