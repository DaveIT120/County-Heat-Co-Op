extends SceneTree
## Findet Flächen in der Bar, die deckungsgleich übereinanderliegen (Z-Fighting / Flackern).
const EPS := 0.0004

func _initialize():
	run.call_deferred()

func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	world._start_solo("SCAN")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	var targets: Array = [world.bar.rooms, world.bar.building]
	var groups := {}
	for target in targets:
		for node in target.find_children("*","MeshInstance3D",true,false):
			var mi := node as MeshInstance3D
			if not mi.is_visible_in_tree():
				continue
			var size := Vector3.ZERO
			if mi.mesh is BoxMesh:
				size = (mi.mesh as BoxMesh).size
			elif mi.mesh is CylinderMesh:
				var cyl := mi.mesh as CylinderMesh
				var r := maxf(cyl.top_radius, cyl.bottom_radius)
				size = Vector3(r*2.0, cyl.height, r*2.0)
			else:
				continue
			var xf := mi.global_transform
			var basis := xf.basis.orthonormalized()
			var key := ""
			for v in [basis.x, basis.y, basis.z]:
				key += "%.2f,%.2f,%.2f|" % [absf(v.x), absf(v.y), absf(v.z)]
			var half := size*0.5*xf.basis.get_scale()
			var center := basis.inverse()*xf.origin
			var entry := {"node":mi,"min":center-half.abs(),"max":center+half.abs(),"cyl":mi.mesh is CylinderMesh}
			if not groups.has(key):
				groups[key] = []
			groups[key].append(entry)
	var hits := 0
	var report := []
	for key in groups:
		var list: Array = groups[key]
		for i in list.size():
			var a: Dictionary = list[i]
			for j in range(i+1, list.size()):
				var b: Dictionary = list[j]
				for axis in 3:
					for face in ["min","max"]:
						if absf(a[face][axis]-b[face][axis])>EPS:
							continue
						var overlap := true
						var area := 1.0
						for other in 3:
							if other==axis:
								continue
							var lo := maxf(a.min[other], b.min[other])
							var hi := minf(a.max[other], b.max[other])
							if hi-lo<0.004:
								overlap = false
								break
							area *= hi-lo
						if overlap and (a.cyl==false or axis==1) and (b.cyl==false or axis==1):
							hits += 1
							var pa: String = str(world.bar.rooms.get_path_to(a.node)) if world.bar.rooms.is_ancestor_of(a.node) else str(a.node.get_path())
							var pb: String = str(world.bar.rooms.get_path_to(b.node)) if world.bar.rooms.is_ancestor_of(b.node) else str(b.node.get_path())
							report.append("%s | %s | axis %d %s | area %.3f | A %s..%s | B %s..%s" % [pa, pb, axis, face, area, a.min.snapped(Vector3.ONE*0.001), a.max.snapped(Vector3.ONE*0.001), b.min.snapped(Vector3.ONE*0.001), b.max.snapped(Vector3.ONE*0.001)])
	print("ZFIGHT ", hits)
	for line in report:
		print(line)
	quit()
