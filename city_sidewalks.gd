extends RefCounted

# A sample at each atlas pixel keeps the sidewalk full-height up to its bevel.
# Split the surface into tiles so distant districts can be culled individually.
const TILE := 64
const HEIGHT := 0.22

func build(land: Node3D, roads) -> void:
	var mask: Image = roads.atlas
	var level_city: Rect2 = roads.CITY_BOUNDS.grow(45.0)
	var concrete := ShaderMaterial.new()
	concrete.shader = preload("res://sidewalk_concrete.gdshader")
	for z in range(-512,512,TILE):
		for x in range(-704,704,TILE):
			var heights := PackedFloat32Array()
			var stride := TILE + 1
			heights.resize(stride * stride)
			var active := false
			for row in stride:
				for col in stride:
					var px := x + col + int(roads.HALF)
					var pz := z + row + int(roads.HALF)
					var c := mask.get_pixel(px,pz)
					if c.g < 0.4 or c.r > 0.1 or c.b < 0.9:
						continue
					heights[row*stride+col] = HEIGHT
					active = true
			if not active:
				continue
			var mesh := SurfaceTool.new()
			mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
			for row in stride-1:
				for col in stride-1:
					var i := row*stride+col
					for triangle in [[i,i+1,i+stride],[i+1,i+stride+1,i+stride]]:
						if heights[triangle[0]] + heights[triangle[1]] + heights[triangle[2]] <= 0:
							continue
						for v: int in triangle:
							var at := Vector2(x + v % stride + 0.5, z + v / stride + 0.5)
							var base: float = 0.0 if level_city.has_point(at) else land._ground_y(at.x,at.y)
							mesh.add_vertex(Vector3(at.x, base + heights[v], at.y))
			mesh.generate_normals()
			mesh.index()
			var surface := MeshInstance3D.new()
			surface.name = "Sidewalk_%d_%d" % [x,z]
			surface.mesh = mesh.commit()
			surface.material_override = concrete
			land.add_child(surface)
			surface.create_trimesh_collision()
