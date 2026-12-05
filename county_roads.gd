extends Node3D

const HALF := 2048
const BRIDGE_Z := -40
# Rectangles define the full footprint of each level construction site.
const SITES := {
	"WestQuarry": Rect2(-1080, -235, 85, 60),
	"EastDepot": Rect2(965, 244, 115, 77),
	"NorthMarket": Rect2(460, -700, 75, 58),
	"SouthYard": Rect2(-445, 955, 100, 74),
	"WestLanding": Rect2(-278, -132, 65, 50),
	"EastLanding": Rect2(218, -21, 54, 46)
}

var atlas := Image.create(HALF * 2, HALF * 2, false, Image.FORMAT_RGB8)


func build() -> void:
	for site_name in SITES:
		var site: Rect2 = SITES[site_name]
		atlas.fill_rect(Rect2i(site.position + Vector2.ONE * HALF, site.size), Color.BLUE)
		var lot := Marker3D.new()
		lot.name = site_name
		lot.position = Vector3(site.get_center().x, 0, site.get_center().y)
		lot.set_meta("footprint_metres", site.size)
		add_child(lot)
	# Trunk road and regional branches share explicit junctions.
	_route([Vector2(-620,-2048), Vector2(-380,-1610), Vector2(260,-1230), Vector2(510,-620), Vector2(0,-400), Vector2(0,-40), Vector2(0,40), Vector2(-260,440), Vector2(-400,920), Vector2(210,1440), Vector2(520,2048)], 6)
	_route([Vector2(-2048,430), Vector2(-1630,310), Vector2(-1410,-10), Vector2(-1040,-150), Vector2(-760,-350), Vector2(-440,-170), Vector2(-245,-40), Vector2(-180,-40)], 7)
	_route([Vector2(180,-40), Vector2(250,-40), Vector2(460,110), Vector2(700,20), Vector2(970,210), Vector2(1400,540), Vector2(1710,380), Vector2(2048,580)], 7)
	_route([Vector2(-1040,-150), Vector2(-860,190), Vector2(-810,410), Vector2(-590,530), Vector2(-260,440)], 4)
	_route([Vector2(510,-620), Vector2(875,-890), Vector2(1320,-720), Vector2(1170,-510), Vector2(1380,-370), Vector2(1150,-250), Vector2(970,210)], 4)
	_route([Vector2(-400,920), Vector2(-960,1130), Vector2(-1100,1510), Vector2(-1720,1770)], 3)
	_route([Vector2(1400,540), Vector2(1200,980), Vector2(840,1220), Vector2(210,1440)], 5)
	_build_viaduct()


func _route(points: Array, radius: int) -> void:
	var curve := Curve2D.new()
	curve.bake_interval = 2.0
	for i in points.size():
		var before: Vector2 = points[maxi(0, i - 1)]
		var after: Vector2 = points[mini(points.size() - 1, i + 1)]
		var tangent := before.direction_to(after)
		curve.add_point(points[i], -tangent * before.distance_to(points[i]) / 3, tangent * after.distance_to(points[i]) / 3)
	var samples := curve.get_baked_points()
	for point in samples:
		_stamp(Vector2i(point.round()) + Vector2i.ONE * HALF, radius, Color.RED)
	if radius >= 5:
		for i in samples.size() - 1:
			if i % 8 < 3:
				var pixel := Vector2i(samples[i].round()) + Vector2i.ONE * HALF
				atlas.fill_rect(Rect2i(pixel, Vector2i(1, 2)), Color.YELLOW)


func _stamp(center: Vector2i, radius: int, color: Color) -> void:
	for y in range(-radius, radius + 1):
		var span := roundi(sqrt(radius * radius - y * y))
		atlas.fill_rect(Rect2i(center.x - span, center.y + y, span * 2 + 1, 1), color)


func reserved(p: Vector2) -> bool:
	if absf(p.x) < 190 and absf(p.y - BRIDGE_Z) < 14:
		return true
	for offset in [Vector2i.ZERO, Vector2i(5,0), Vector2i(-5,0), Vector2i(0,5), Vector2i(0,-5)]:
		var pixel := (Vector2i(p) + Vector2i.ONE * HALF + Vector2i(offset)).clamp(Vector2i.ZERO, Vector2i.ONE * (HALF * 2 - 1))
		var c := atlas.get_pixelv(pixel)
		if c.r > 0.5 or c.b > 0.5:
			return true
	return false


func _build_viaduct() -> void:
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-180, 180, 4):
		deck.set_color(Color("#434b50"))
		var left := _deck_height(x)
		var right := _deck_height(x + 4)
		# Box sections meet at shared edges, including through the ramp transitions.
		var a := Vector3(x, left, BRIDGE_Z - 7)
		var b := Vector3(x + 4, right, BRIDGE_Z - 7)
		var c := a + Vector3.BACK * 14
		var d := b + Vector3.BACK * 14
		var drop := Vector3.DOWN * 0.65
		for vertex in [a,b,c, b,d,c, c+drop,b+drop,a+drop, c+drop,d+drop,b+drop, a+drop,b,a, a+drop,b+drop,b, c,d,c+drop, d,d+drop,c+drop]:
			deck.add_vertex(vertex)
		if abs(x) < 152:
			# Double-sided parapets give the elevated section a visible, solid edge.
			deck.set_color(Color("#a2a094"))
			for edge in [Vector3.ZERO, Vector3.BACK * 14]:
				var start: Vector3 = a + edge
				var end: Vector3 = b + edge
				var rise := Vector3.UP * 0.9
				for vertex in [start,end,end+rise, start,end+rise,start+rise, end,start,end+rise, end+rise,start,start+rise]:
					deck.add_vertex(vertex)
	deck.generate_normals()
	var surface := MeshInstance3D.new()
	surface.name = "Viaduct"
	surface.mesh = deck.commit()
	var concrete := StandardMaterial3D.new()
	concrete.vertex_color_use_as_albedo = true
	surface.material_override = concrete
	add_child(surface)
	surface.create_trimesh_collision()
	var pier := BoxMesh.new()
	pier.size = Vector3(2.4, 10.1, 10)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#89877e")
	pier.material = material
	for x in [-52, -22, 22, 52]:
		var support := MeshInstance3D.new()
		support.mesh = pier
		support.position = Vector3(x, 5, BRIDGE_Z)
		add_child(support)
		support.create_trimesh_collision()


func _deck_height(x: float) -> float:
	return 0.035 + 10.5 * smoothstep(0, 110, 180 - absf(x))
