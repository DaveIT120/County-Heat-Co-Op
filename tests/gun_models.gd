extends SceneTree
## Jede Waffe mit jedem Anbauteil: Alle sichtbaren Teile hängen zusammen, keins schwebt.
const Guns := preload("res://weapon_models.gd")
const Catalog := preload("res://weapon_catalog.gd")
var fails := 0
var checked := 0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var setups := [{},{&"barrel":&"brake"},{&"barrel":&"suppressor"},{&"barrel":&"choke"},{&"pierce":&"piercer"},{&"pierce":&"piercer",&"barrel":&"suppressor"},{&"pierce":&"piercer",&"barrel":&"brake"},{&"pierce":&"piercer",&"barrel":&"choke"},{&"light":&"weapon_light"},{&"magazine":&"extended"},{&"magazine":&"drum"},{&"magazine":&"quick_mag"}]
	for sight in [&"dot",&"holo",&"compact_scope",&"scope_4x",&"scope",&"scope_16x"]:
		setups.append({&"sight":sight})
	var seen := {}
	for id: StringName in Catalog.WEAPONS.keys()+Catalog.COLLECTORS.keys():
		if seen.has(id):
			continue
		seen[id] = true
		var holder := Node3D.new()
		root.add_child(holder)
		holder.position = Vector3(3,2,1)
		var model := Guns.build(holder,id)
		for parts: Dictionary in setups:
			if parts.keys().any(func(slot): return Catalog.choices(id,slot).is_empty()): continue
			Guns.show_parts(model,parts)
			var loose := _loose(holder)
			checked += 1
			if loose!="":
				fails += 1
				print("FAIL ",id," ",parts," ",loose)
		var shapes := {}
		for part: MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
			if part.is_visible_in_tree():
				shapes[part] = true
		print("  ",id,": ",shapes.size()," Teile")
		holder.free()
	print("gun_models: ",checked," geprüft, ",fails," fehlgeschlagen")
	quit(1 if fails else 0)


## Oberfläche eines Teils als Punktwolke im Abstand von rund 4 mm.
func _cloud(part: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var faces := part.mesh.get_faces()
	var pose := part.global_transform
	for i in range(0,faces.size(),3):
		var a := pose*faces[i]
		var b := pose*faces[i+1]
		var c := pose*faces[i+2]
		var n := clampi(ceili(maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))/0.006),1,60)
		for u in n+1:
			for v in n+1-u:
				out.append(a+(b-a)*(float(u)/n)+(c-a)*(float(v)/n))
	return out


func _loose(holder: Node3D) -> String:
	var parts := []
	for part: MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
		# Leuchtpunkte in Reflexvisieren schweben mit Absicht.
		var light := part.material_override as StandardMaterial3D
		if light and light.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		if part.is_visible_in_tree() and part.mesh:
			parts.append(part)
	var boxes := parts.map(func(p: MeshInstance3D): return p.global_transform*p.get_aabb())
	var open := range(1,parts.size())
	var edge := [0]
	while not edge.is_empty():
		var at: int = edge.pop_back()
		for other: int in open.duplicate():
			if _touch(parts[at],parts[other],boxes[at],boxes[other]):
				open.erase(other)
				edge.append(other)
	return ", ".join(open.map(func(i: int): return "%s %s" % [boxes[i].get_center().snappedf(0.001),boxes[i].size.snappedf(0.001)]))


var _clouds := {}


func _touch(a: MeshInstance3D, b: MeshInstance3D, box_a: AABB, box_b: AABB) -> bool:
	if not box_a.grow(0.001).intersects(box_b.grow(0.001)):
		return false
	# Teile, die in ein anderes hineinragen: ein Punkt des einen liegt im Hüllkörper des anderen (konvex je Teil genügt nicht,
	# deshalb Zellen von 7 mm, die beide Oberflächen berühren), oder das eine steckt ganz im anderen.
	var one := _cells(a)
	var two := _cells(b)
	if one.size()>two.size():
		var swap := one
		one = two
		two = swap
	for cell: Vector3i in one:
		for x in [-1,0,1]:
			if two.has(cell+Vector3i(x,0,0)) or two.has(cell+Vector3i(0,x,0)) or two.has(cell+Vector3i(0,0,x)):
				return true
	return box_a.grow(0.002).encloses(box_b) or box_b.grow(0.002).encloses(box_a)


func _cells(part: MeshInstance3D) -> Dictionary:
	if not _clouds.has(part):
		var cells := {}
		for p in _cloud(part):
			cells[Vector3i((p/0.004).round())] = true
		_clouds[part] = cells
	return _clouds[part]
