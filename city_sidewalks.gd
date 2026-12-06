extends RefCounted

# A continuous height field gives the curb a walkable bevel on both edges.
# Split the surface into tiles so distant districts can be culled individually.
const STEP := 2
const TILE := 64
const HEIGHT := 0.22

func build(land: Node3D, roads, material: ShaderMaterial) -> void:
	var mask: Image = roads.atlas
	var concrete := ShaderMaterial.new()
	concrete.shader = preload("res://sidewalk_concrete.gdshader")
	concrete.set_shader_parameter("road_atlas",material.get_shader_parameter("road_atlas"))
	for z in range(-512,512,TILE):
		for x in range(-704,704,TILE):
			var heights := PackedFloat32Array()
			var stride := TILE / STEP + 1
			heights.resize(stride * stride)
			var active := false
			for row in stride:
				for col in stride:
					var px := x + col*STEP + int(roads.HALF)
					var pz := z + row*STEP + int(roads.HALF)
					var c := mask.get_pixel(px,pz)
					if c.g < 0.4 or c.r > 0.1 or c.b < 0.9:
						continue
					var h := HEIGHT
					for d in [Vector2i(-3,0),Vector2i(3,0),Vector2i(0,-3),Vector2i(0,3)]:
						var near := mask.get_pixel(px+d.x,pz+d.y)
						if near.r > 0.9 and near.b > 0.9:
							h = 0.035
					heights[row*stride+col] = h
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
							mesh.add_vertex(Vector3(x+(v%stride)*STEP, heights[v], z+(v/stride)*STEP))
			mesh.generate_normals()
			mesh.index()
			var surface := MeshInstance3D.new()
			surface.name = "Sidewalk_%d_%d" % [x,z]
			surface.mesh = mesh.commit()
			surface.material_override = concrete
			land.add_child(surface)
			surface.create_trimesh_collision()
