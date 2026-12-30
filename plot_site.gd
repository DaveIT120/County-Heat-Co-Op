extends Node3D
## Ein Grundstück: Boden zum Ausheben, alles Gebaute in Blöcken (ein Mesh und ein Körper je Block), Türen, Tore, Aufzüge,
## Lampen und Wege für Figuren. Gleicht nach außen einem Haus der Stadt, damit Möbel, Lieferung und Licht funktionieren.
## Wem es gehört und was gebaut wird, entscheidet plots.gd.

const Parts := preload("res://plot_parts.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const CHUNK := 12.0
const HIGH := 6.4
const CELL := 2.0
const NEAR := 330.0
const FAR := 420.0
const APRON := 5.0
const DEEP := 14.0

var world: Node3D
var plot := {}
var half := 32.0
var footprint := Vector2.ONE*64.0
var storeys := 40
## 0: Hier gibt es keine berechneten Zimmer (Licht, Grundriss, Beute fragen danach).
var ground_height := 0.0
var rear_door: Node3D
var balcony_doors := {}
var player_owned_layout := false
var plan_revision := 0
var _plan := {}
var profile := {}
var front_door: Marker3D
var base_height := 3.0
## Nummer -> Teil
var parts := {}
## Tiefe je Bodenzelle in halben Metern, Zeile für Zeile
var pit := PackedByteArray()
var cells := 32
var lawn: Array = [10,Color("#6f8c4d"),0,Color.WHITE,1.0]
## Offene Türen, Tore und Fahrstuhlziele: "Teil:Loch" -> Wert
var states := {}

var _chunks := {}
var _homes := {}
var _dirty := {}
var _cutters := {}
var _ducts := {}
var _movers := {}
var _lamps := {}
var _jobs := {}
var _ground: Node3D
var _ground_dirty := true
var _built := false
var _sale: Node3D
var _outer := PackedFloat32Array()
static var _skins := {}


func prepare(host: Node3D, row: Dictionary) -> void:
	world = host
	plot = row
	name = row.key
	half = float(row.size)*0.5
	footprint = Vector2.ONE*float(row.size)
	cells = int(float(row.size)/CELL)
	pit.resize(cells*cells)
	profile = {"title":row.title,"difficulty":3.0,"owner":""}
	set_meta("kind","plot")
	set_meta("plot",true)
	front_door = Marker3D.new()
	front_door.position = Vector3(0,0,half-1.5)


func _ready() -> void:
	add_child(front_door)


# ---------------------------------------------------------------- Wie ein Haus der Stadt

func floor_height(index: int) -> float:
	return index*Parts.LEVEL


func floor_for(at: Vector3) -> int:
	return maxi(0,floori((to_local(at).y+0.4)/Parts.LEVEL))


func inside_footprint(at: Vector3, tolerance := 0.35) -> bool:
	var local := to_local(at)
	return absf(local.x)<=half+tolerance and absf(local.z)<=half+tolerance


## Auf, über oder unter dem Grundstück.
func holds(at: Vector3, margin := 0.0) -> bool:
	var local := to_local(at)
	return absf(local.x)<=half+margin and absf(local.z)<=half+margin and local.y>-DEEP-2.0 and local.y<230.0


func uses_generated_rooms() -> bool:
	return false


func can_remodel() -> bool:
	return false


func room_generation() -> int:
	return 0


func layout_seed() -> int:
	return 0


func generated_floor(_index: int) -> Dictionary:
	return {}


# ---------------------------------------------------------------- Bestand

func index_of(at: Vector2) -> Vector2i:
	return Vector2i(((at+Vector2.ONE*half)/CELL).floor())


func depth_at(local: Vector3) -> float:
	var cell := index_of(Vector2(local.x,local.z))
	if cell.x<0 or cell.y<0 or cell.x>=cells or cell.y>=cells:
		return 0.0
	return pit[cell.y*cells+cell.x]*0.5


func set_parts(list: Dictionary) -> void:
	for id in parts.keys():
		_forget(id)
	parts.clear()
	for id: int in list:
		put(id,list[id])


func put(id: int, part: Dictionary) -> void:
	if parts.has(id):
		_forget(id)
	parts[id] = part
	var keys := {}
	var pieces := Parts.tiles(part)
	for n in pieces.size():
		var key := _key(Parts.pose(part)*Vector3(pieces[n][0],minf(part.size.y*0.5,HIGH*0.5),pieces[n][1]))
		if not keys.has(key):
			keys[key] = []
		keys[key].append(n)
	_homes[id] = keys
	for key in keys:
		if not _chunks.has(key):
			_chunks[key] = {"parts":{},"node":null}
		_chunks[key].parts[id] = keys[key]
		_dirty[key] = true
	if part.k in ["elevator","duct","stairs","ramp","pool","ladder"]:
		_cutters[id] = part
		if part.k=="duct":
			_ducts[Parts.duct_cell(part.at)] = id
		_touch(part)
	if part.k in ["gate","rollup","barrier","elevator","lamp","neon","lantern","sign","pool"] or part.get("holes",[]).any(func(hole): return Parts.OPENINGS[hole[0]].has("leaf")):
		_movers[id] = null


func take(id: int) -> void:
	_forget(id)
	parts.erase(id)


func _forget(id: int) -> void:
	if not parts.has(id):
		return
	var part: Dictionary = parts[id]
	for key in _homes.get(id,{}):
		_chunks[key].parts.erase(id)
		_dirty[key] = true
	_homes.erase(id)
	if _cutters.erase(id):
		if part.k=="duct":
			_ducts.erase(Parts.duct_cell(part.at))
		_touch(part)
	if _movers.has(id):
		_drop_mover(id)
		_movers.erase(id)
	for state in states.keys():
		if str(state).get_slice(":",0)==str(id):
			states.erase(state)


## Alle Blöcke rundherum neu, weil sich ein Durchbruch geändert hat.
func _touch(part: Dictionary) -> void:
	var box := Parts.bounds(part).grow(1.4)
	for id: int in parts:
		if parts[id].k in ["wall","halfwall","glasswall","slab","slab_glass","path","duct"] and Parts.bounds(parts[id]).intersects(box):
			for key in _homes.get(id,{}):
				_dirty[key] = true


static func _key(at: Vector3) -> Vector3i:
	return Vector3i(floori(at.x/CHUNK),floori((at.y+0.3)/HIGH),floori(at.z/CHUNK))


func dig(area: Rect2i, depth: int) -> void:
	for z in range(maxi(0,area.position.y),mini(cells,area.end.y)):
		for x in range(maxi(0,area.position.x),mini(cells,area.end.x)):
			pit[z*cells+x] = clampi(depth,0,int(DEEP*2.0))
	_ground_dirty = true


func refresh_ground() -> void:
	_ground_dirty = true


# ---------------------------------------------------------------- Ablauf

func update(viewer: Vector3, delta: float) -> void:
	var gap := Vector2(viewer.x-global_position.x,viewer.z-global_position.z).length()-half
	if not _built and gap<NEAR:
		_built = true
		_ground_dirty = true
		for key in _chunks:
			_dirty[key] = true
	elif _built and gap>FAR:
		_unload()
	if not _built:
		return
	if _ground_dirty:
		_ground_dirty = false
		_build_ground()
	_run_jobs(viewer)
	_run_movers(delta,gap)


func ready_to_walk() -> bool:
	return _built and _dirty.is_empty() and _jobs.is_empty()


func _unload() -> void:
	_built = false
	for key in _jobs.keys():
		WorkerThreadPool.wait_for_task_completion(_jobs[key].task)
	_jobs.clear()
	for key in _chunks:
		if is_instance_valid(_chunks[key].node):
			_chunks[key].node.queue_free()
		_chunks[key].node = null
	for id in _movers.keys():
		_drop_mover(id)
	if is_instance_valid(_ground):
		_ground.queue_free()
	_ground = null


func _exit_tree() -> void:
	for key in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[key].task)
	_jobs.clear()


## Geänderte Blöcke rechnen Nebenfäden aus, höchstens zwei je Bild kommen fertig zurück.
func _run_jobs(viewer: Vector3) -> void:
	var taken := 0
	for key: Vector3i in _jobs.keys():
		if taken<2 and WorkerThreadPool.is_task_completed(_jobs[key].task):
			WorkerThreadPool.wait_for_task_completion(_jobs[key].task)
			var batch: Parts.Batch = _jobs[key].batch
			_jobs.erase(key)
			_show_chunk(key,batch)
			taken += 1
	if _dirty.is_empty() or _jobs.size()>=4:
		return
	var local := to_local(viewer)
	var order := []
	for key: Vector3i in _dirty:
		if not _jobs.has(key):
			order.append([Vector3((key.x+0.5)*CHUNK,(key.y+0.5)*HIGH,(key.z+0.5)*CHUNK).distance_squared_to(local),key])
	order.sort()
	for entry in order.slice(0,4-_jobs.size()):
		var key: Vector3i = entry[1]
		_dirty.erase(key)
		var chunk: Dictionary = _chunks[key]
		if chunk.parts.is_empty():
			if is_instance_valid(chunk.node):
				chunk.node.queue_free()
			_chunks.erase(key)
			continue
		var list := []
		for id: int in chunk.parts:
			var part: Dictionary = parts[id].duplicate(true)
			list.append([part,id,chunk.parts[id].duplicate(),_near(part)])
		var batch := Parts.Batch.new()
		var ducts := _ducts.duplicate()
		_jobs[key] = {"batch":batch,"task":WorkerThreadPool.add_task(_work.bind(batch,list,ducts),false,"Grundstück")}


static func _work(batch: Parts.Batch, list: Array, ducts: Dictionary) -> void:
	for entry: Array in list:
		Parts.build(batch,entry[0],entry[1],entry[2],entry[3],ducts)


func _near(part: Dictionary) -> Array:
	var found := []
	if part.k in ["wall","halfwall","glasswall","slab","slab_glass","path"]:
		var box := Parts.bounds(part).grow(0.05)
		for id: int in _cutters:
			if Parts.bounds(_cutters[id]).grow(1.0 if _cutters[id].k=="ladder" else 0.3).intersects(box):
				found.append(_cutters[id].duplicate(true))
	return found


static func skin(kind: String) -> Material:
	if not _skins.has(kind):
		if kind=="solid":
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://plot_surface.gdshader")
			_skins[kind] = paint
		elif kind=="glass":
			var pane := StandardMaterial3D.new()
			pane.albedo_color = Color(0.62,0.82,0.90,0.24)
			pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pane.roughness = 0.08
			pane.metallic = 0.2
			_skins[kind] = pane
		else:
			var print := StandardMaterial3D.new()
			print.albedo_texture = load("res://textures/stickers.png")
			print.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			print.alpha_scissor_threshold = 0.4
			_skins[kind] = print
	return _skins[kind]


func _show_chunk(key: Vector3i, batch: Parts.Batch) -> void:
	if not _chunks.has(key):
		return
	var chunk: Dictionary = _chunks[key]
	if is_instance_valid(chunk.node):
		chunk.node.queue_free()
	var body := StaticBody3D.new()
	body.set_meta("plot_owners",batch.shapes.map(func(entry): return entry[2]))
	body.set_meta("plot_key",String(name))
	body.add_to_group("plot_body")
	_fill_body(body,batch.shapes)
	var lists := batch.mesh_arrays()
	if not lists.is_empty():
		var mesh := ArrayMesh.new()
		for entry: Array in lists:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,entry[1],[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if entry[0]=="solid" else 0)
			mesh.surface_set_material(mesh.get_surface_count()-1,skin(entry[0]))
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.visibility_range_end = 480.0
		body.add_child(visual)
	add_child(body)
	chunk.node = body


func _fill_body(body: StaticBody3D, shapes: Array) -> void:
	var known := {}
	for entry: Array in shapes:
		var size: Vector3 = (entry[1] as Vector3).max(Vector3.ONE*0.01)
		var shape: BoxShape3D = known.get(size)
		if not shape:
			shape = BoxShape3D.new()
			shape.size = size
			known[size] = shape
		var owner_id := body.create_shape_owner(body)
		body.shape_owner_set_transform(owner_id,entry[0])
		body.shape_owner_add_shape(owner_id,shape)


## Welches Teil ein Strahl getroffen hat, -1 für keins.
func part_hit(hit: Dictionary) -> int:
	if hit.is_empty() or not is_instance_valid(hit.collider):
		return -1
	if hit.collider.has_meta("plot_part"):
		return int(hit.collider.get_meta("plot_part"))
	if hit.collider.get_meta("plot_key","")!=String(name) or not hit.collider.has_meta("plot_owners"):
		return -1
	var owners: Array = hit.collider.get_meta("plot_owners")
	return owners[hit.shape] if hit.shape>=0 and hit.shape<owners.size() else -1


# ---------------------------------------------------------------- Boden

func _outside(x: float, z: float) -> float:
	var at := to_global(Vector3(x,0,z))
	return world.get_node("Landscape")._ground_y(at.x,at.z)-global_position.y


func _build_ground() -> void:
	if is_instance_valid(_ground):
		_ground.queue_free()
	var batch := Parts.Batch.new()
	var earth := [11,Color("#7a5c40"),0,Color.WHITE,1.0]
	var stone := [2,Color("#aaa69a"),0,Color.WHITE,1.0]
	# Oberseiten: gleiche Tiefe wird zu großen Rechtecken zusammengefasst, höchstens 12 m breit wegen der Lampen.
	var used := PackedByteArray()
	used.resize(cells*cells)
	var most := 6
	for z in cells:
		for x in cells:
			if used[z*cells+x]:
				continue
			var level := pit[z*cells+x]
			var wide := 1
			while wide<most and x+wide<cells and not used[z*cells+x+wide] and pit[z*cells+x+wide]==level:
				wide += 1
			var deep := 1
			while deep<most and z+deep<cells:
				var same := true
				for i in wide:
					if used[(z+deep)*cells+x+i] or pit[(z+deep)*cells+x+i]!=level:
						same = false
						break
				if not same:
					break
				deep += 1
			for j in deep:
				for i in wide:
					used[(z+j)*cells+x+i] = 1
			var from := Vector3(x*CELL-half,-level*0.5,z*CELL-half)
			var size := Vector3(wide*CELL,0,deep*CELL)
			_flat(batch,from,size,lawn if level==0 else earth)
	# Senkrechte Wände zwischen Zellen verschiedener Tiefe.
	for z in cells:
		for x in cells:
			var here := pit[z*cells+x]*-0.5
			for way in [Vector2i(1,0),Vector2i(0,1)]:
				var other: Vector2i = Vector2i(x,z)+way
				if other.x>=cells or other.y>=cells:
					continue
				var there := pit[other.y*cells+other.x]*-0.5
				if is_equal_approx(here,there):
					continue
				var a := Vector3((x+way.x)*CELL-half,0,(z+way.y)*CELL-half)
				var b := a+Vector3(way.y,0,way.x)*CELL
				_side(batch,a,b,maxf(here,there),maxf(here,there),minf(here,there),Vector3(way.x,0,way.y)*(1.0 if here>there else -1.0),earth)
	# Rand zum Gelände: Stützmauer nach innen, Sockel nach außen; vorn läuft ein Streifen zur Straße aus.
	for edge in 4:
		var out: Vector3 = [Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT][edge]
		var along: Vector3 = [Vector3.RIGHT,Vector3.RIGHT,Vector3.BACK,Vector3.BACK][edge]
		for i in cells:
			var a := out*half+along*(i*CELL-half)
			var b := a+along*CELL
			var cell := index_of(Vector2((a.x+b.x)*0.5-out.x,(a.z+b.z)*0.5-out.z))
			var inner := pit[cell.y*cells+cell.x]*-0.5
			var ta := _outside(a.x,a.z)
			var tb := _outside(b.x,b.z)
			if edge==0:
				_strip(batch,a,b)
				ta = 0.0
				tb = 0.0
			# Innenseite, wo es draußen höher ist als die Zelle
			if maxf(ta,tb)>inner+0.01:
				_side(batch,a,b,maxf(ta+0.05,inner),maxf(tb+0.05,inner),inner,-out,earth if inner<-0.1 and edge==0 else stone)
			if minf(ta,tb)<-0.01:
				_side(batch,a,b,0.0,0.0,minf(minf(ta,tb)-0.4,-0.4),out,stone)
			if maxf(ta,tb)>0.12:
				# Mauerkrone, damit man nicht durch die Kante sieht
				_flat_quad(batch,a+Vector3.UP*(ta+0.05),b+Vector3.UP*(tb+0.05),b+Vector3.UP*(tb-0.3)+out*0.5,a+Vector3.UP*(ta-0.3)+out*0.5,stone)
	_ground = StaticBody3D.new()
	_ground.set_meta("plot_ground",String(name))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,batch.mesh_arrays()[0][1],[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0,skin("solid"))
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	_ground.add_child(visual)
	var faces := PackedVector3Array()
	for index in batch.order:
		faces.append(batch.verts[index])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_ground.add_child(collision)
	add_child(_ground)


func _flat(batch: Parts.Batch, from: Vector3, size: Vector3, look: Array) -> void:
	_flat_quad(batch,from,from+Vector3(size.x,0,0),from+size,from+Vector3(0,0,size.z),look)


func _flat_quad(batch: Parts.Batch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, look: Array) -> void:
	var normal := (d-a).cross(b-a).normalized()
	if normal.y<0.0:
		normal = -normal
		var keep := b
		b = d
		d = keep
	batch.quad(a,b,c,d,normal,look,Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z),Vector2(d.x,d.z))


func _side(batch: Parts.Batch, a: Vector3, b: Vector3, top_a: float, top_b: float, low: float, normal: Vector3, look: Array) -> void:
	var along := a.distance_to(b)
	var pa := Vector3(a.x,top_a,a.z)
	var pb := Vector3(b.x,top_b,b.z)
	var pc := Vector3(b.x,low,b.z)
	var pd := Vector3(a.x,low,a.z)
	var start := a.x+a.z
	if (pd-pa).cross(pb-pa).dot(normal)<0.0:
		batch.quad(pb,pa,pd,pc,normal,look,Vector2(start+along,top_b),Vector2(start,top_a),Vector2(start,low),Vector2(start+along,low))
	else:
		batch.quad(pa,pb,pc,pd,normal,look,Vector2(start,top_a),Vector2(start+along,top_b),Vector2(start+along,low),Vector2(start,low))


## Vorn: von der Grundstückskante bis auf das Gelände an der Straße.
func _strip(batch: Parts.Batch, a: Vector3, b: Vector3) -> void:
	var look := [12,Color("#8a8073"),0,Color.WHITE,1.0]
	var far_a := a+Vector3.BACK*APRON
	var far_b := b+Vector3.BACK*APRON
	far_a.y = _outside(far_a.x,far_a.z)+0.02
	far_b.y = _outside(far_b.x,far_b.z)+0.02
	_flat_quad(batch,a,b,far_b,far_a,look)
	for side in [-1.0,1.0]:
		var edge := a if side<0 else b
		if absf(edge.x)>half-0.01 and signf(edge.x)==side:
			var out := far_a if side<0 else far_b
			var other := _outside(edge.x,edge.z)
			var stone := [2,Color("#aaa69a"),0,Color.WHITE,1.0]
			for way in [-1.0,1.0]:
				var points := [Vector3(edge.x,0,edge.z),out,Vector3(out.x,_outside(out.x,out.z)-0.4,out.z),Vector3(edge.x,minf(other,0.0)-0.4,edge.z)] if way*side>0 else [Vector3(edge.x,maxf(other,0.0)+0.05,edge.z),Vector3(out.x,out.y+0.03,out.z),out,Vector3(edge.x,0,edge.z)]
				var normal := Vector3(way,0,0)
				if (points[3]-points[0]).cross(points[1]-points[0]).dot(normal)<0.0:
					points = [points[1],points[0],points[3],points[2]]
				batch.quad(points[0],points[1],points[2],points[3],normal,stone,Vector2(points[0].z,points[0].y),Vector2(points[1].z,points[1].y),Vector2(points[2].z,points[2].y),Vector2(points[3].z,points[3].y))


## Schild und Pfosten auf einem Grundstück, das noch zu haben ist.
func show_sale(on: bool, price := 0) -> void:
	if on and not is_instance_valid(_sale):
		_sale = Node3D.new()
		add_child(_sale)
		_sale.position = Vector3(minf(6.0,half-3.0),0,half-1.2)
		var wood := Props.material("#6d5138")
		for side in [-1.0,1.0]:
			Props.box(_sale,Vector3(0.1,2.4,0.1),Vector3(side*1.2,1.2,0),wood)
		Props.box(_sale,Vector3(2.8,1.3,0.06),Vector3(0,1.85,0.06),Props.material("#f3efe2"))
		var label := Label3D.new()
		label.text = "ZU VERKAUFEN\n%d × %d m\n$%s" % [plot.size,plot.size,_thousands(price)]
		label.font_size = 64
		label.pixel_size = 0.0052
		label.outline_size = 0
		label.modulate = Color("#9c1f1f")
		label.position = Vector3(0,1.85,0.10)
		label.visibility_range_end = 90.0
		_sale.add_child(label)
		for x in [-1.0,1.0]:
			for z in [-1.0,1.0]:
				var stake := Props.box(self,Vector3(0.12,1.2,0.12),Vector3(x*(half-0.2),0.6,z*(half-0.2)),Props.material("#e8542f"))
				stake.reparent(_sale)
	elif not on and is_instance_valid(_sale):
		_sale.queue_free()
		_sale = null


static func _thousands(value: int) -> String:
	var text := str(value)
	var out := ""
	while text.length()>3:
		out = "."+text.right(3)+out
		text = text.left(-3)
	return text+out


# ---------------------------------------------------------------- Türen, Tore, Aufzüge, Lampen

func _drop_mover(id: int) -> void:
	var mover: Variant = _movers.get(id)
	if mover is Dictionary and is_instance_valid(mover.root):
		mover.root.queue_free()
	_movers[id] = null
	_lamps.erase(id)


func _solid(parent: Node3D, size: Vector3, at: Vector3, id: int, look: Array) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.set_meta("plot_part",id)
	parent.add_child(body)
	var batch := Parts.Batch.new()
	batch.box(Transform3D.IDENTITY,at,size,[look,look,look,look,look,look])
	_visual(body,batch)
	var shape := BoxShape3D.new()
	shape.size = size
	var owner_id := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner_id,Transform3D(Basis.IDENTITY,at))
	body.shape_owner_add_shape(owner_id,shape)
	return body


func _visual(parent: Node3D, batch: Parts.Batch) -> void:
	var mesh := ArrayMesh.new()
	for entry: Array in batch.mesh_arrays():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,entry[1],[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if entry[0]=="solid" else 0)
		mesh.surface_set_material(mesh.get_surface_count()-1,skin(entry[0]))
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.visibility_range_end = 220.0
	parent.add_child(visual)


func _make_mover(id: int) -> void:
	var part: Dictionary = parts[id]
	var root := Node3D.new()
	add_child(root)
	root.transform = Parts.pose(part)
	var size: Vector3 = part.size
	var look: Array = part.look
	var mover := {"root":root,"part":part,"leaves":[]}
	_movers[id] = mover
	match part.k:
		"gate":
			var leaf := _solid(root,Vector3(size.x-0.4,0.08,size.z*0.6),Vector3(0,0.12,0),id,look)
			var batch := Parts.Batch.new()
			for y in [0.12,size.y*0.5,size.y-0.05]:
				batch.box(Transform3D.IDENTITY,Vector3(0,y,0),Vector3(size.x-0.4,0.09,size.z*0.7),[look,look,look,look,look,look])
			for i in int(size.x/0.2):
				batch.box(Transform3D.IDENTITY,Vector3(-size.x*0.5+0.25+i*(size.x-0.5)/maxi(1,int(size.x/0.2)-1),size.y*0.5,0),Vector3(0.03,size.y-0.1,0.03),[look,look,null,null,look,look])
			_visual(leaf,batch)
			var shape := BoxShape3D.new()
			shape.size = Vector3(size.x-0.4,size.y,0.12)
			var owner_id := leaf.create_shape_owner(leaf)
			leaf.shape_owner_set_transform(owner_id,Transform3D(Basis.IDENTITY,Vector3(0,size.y*0.5,0)))
			leaf.shape_owner_add_shape(owner_id,shape)
			mover.leaves.append({"node":leaf,"key":"%d:0" % id,"kind":"slide","reach":size.x-0.5,"now":0.0})
		"rollup":
			var leaf := _solid(root,Vector3(size.x-0.1,size.y-0.1,size.z*0.5),Vector3(0,(size.y-0.1)*0.5,0),id,look)
			mover.leaves.append({"node":leaf,"key":"%d:0" % id,"kind":"roll","reach":size.y-0.35,"now":0.0})
		"barrier":
			var pivot := Node3D.new()
			root.add_child(pivot)
			pivot.position = Vector3(-size.x*0.5+0.15,0.95,0.2)
			var leaf := _solid(pivot,Vector3(size.x-0.3,0.1,0.06),Vector3(size.x*0.5-0.15,0,0),id,look)
			mover.leaves.append({"node":pivot,"body":leaf,"key":"%d:0" % id,"kind":"lift","reach":1.35,"now":0.0})
		"elevator":
			_make_lift(id,part,root,mover)
		"lamp","neon","lantern":
			_lamps[id] = root.to_global(Vector3(0,size.y-0.25 if part.k=="lantern" else -0.12,0))
		"sign":
			for side in [1.0,-1.0]:
				var label := Label3D.new()
				label.text = str(part.get("text","MEIN HAUS"))
				label.font_size = 128
				label.outline_size = 0
				label.modulate = look[3]
				label.pixel_size = minf(size.y*0.62/128.0,size.x*0.92/maxf(1.0,label.text.length()*72.0))
				label.position = Vector3(0,size.y*0.5,side*(size.z*0.5+0.012))
				label.rotation.y = 0.0 if side>0 else PI
				label.visibility_range_end = 160.0
				root.add_child(label)
		"pool":
			var water := preload("res://water_body.gd").new()
			root.add_child(water)
			water.position.y = 0.16
			water.above = 1.6
			water.build(Vector3(size.x-0.32,size.y-0.36,size.z-0.32),Color("#2f9db8"))
	var holes: Array = part.get("holes",[])
	for n in holes.size():
		var hole: Array = holes[n]
		var row: Dictionary = Parts.OPENINGS[hole[0]]
		if not row.has("leaf"):
			continue
		var tone := [4 if hole[0] in ["door","door_double"] else 8,Color(row.leaf),0,Color.WHITE,1.0]
		var wide: float = hole[3]-0.12
		var leaves := 2 if row.get("pair",false) else 1
		for i in leaves:
			var pivot := Node3D.new()
			root.add_child(pivot)
			var side := 1.0 if i==0 else -1.0
			pivot.position = Vector3(hole[1]-side*wide*0.5,hole[2]+0.01,0)
			var leaf_wide := wide/leaves
			var middle := Vector3(side*leaf_wide*0.5,(hole[4]-0.08)*0.5,0)
			var leaf := _solid(pivot,Vector3(leaf_wide-0.01,hole[4]-0.08,0.05),middle,id,tone)
			var handle := Parts.Batch.new()
			var brass := [8,Color("#c8ad74"),0,Color.WHITE,1.0]
			for out in [-1.0,1.0]:
				handle.box(Transform3D.IDENTITY,Vector3(side*(leaf_wide-0.12),1.02,out*0.055),Vector3(0.12,0.03,0.05),[brass,brass,brass,brass,brass,brass])
			_visual(leaf,handle)
			mover.leaves.append({"node":pivot,"body":leaf,"key":"%d:%d" % [id,n],"kind":"swing","reach":1.62*side,"now":0.0,"door":true})


func _make_lift(id: int, part: Dictionary, root: Node3D, mover: Dictionary) -> void:
	var size: Vector3 = part.size
	var inner := Vector3(size.x-0.34,2.35,size.z-0.34)
	var wood := [5,Color("#8a5f3c"),0,Color.WHITE,1.0]
	var steel := [8,Color("#b9c0c4"),0,Color.WHITE,1.0]
	var cab := AnimatableBody3D.new()
	cab.sync_to_physics = false
	cab.set_meta("plot_part",id)
	root.add_child(cab)
	var batch := Parts.Batch.new()
	var plates := [[Vector3(0,0.0,0),Vector3(inner.x,0.10,inner.z),wood],[Vector3(0,inner.y,0),Vector3(inner.x,0.06,inner.z),steel],
		[Vector3(-inner.x*0.5+0.02,inner.y*0.5,0),Vector3(0.04,inner.y,inner.z),steel],[Vector3(inner.x*0.5-0.02,inner.y*0.5,0),Vector3(0.04,inner.y,inner.z),steel],[Vector3(0,inner.y*0.5,-inner.z*0.5+0.02),Vector3(inner.x,inner.y,0.04),steel]]
	for plate: Array in plates:
		batch.box(Transform3D.IDENTITY,plate[0],plate[1],[plate[2],plate[2],plate[2],plate[2],plate[2],plate[2]])
		var shape := BoxShape3D.new()
		shape.size = plate[1]
		var owner_id := cab.create_shape_owner(cab)
		cab.shape_owner_set_transform(owner_id,Transform3D(Basis.IDENTITY,plate[0]))
		cab.shape_owner_add_shape(owner_id,shape)
	var glow := [14,Color("#fff4dc"),0,Color.WHITE,1.0]
	batch.box(Transform3D.IDENTITY,Vector3(0,inner.y-0.05,0),Vector3(inner.x*0.5,0.03,inner.z*0.5),[glow,glow,glow,glow,glow,glow])
	_visual(cab,batch)
	mover.cab = cab
	mover.stops = Parts.lift_stops(size.y)
	mover.gates = []
	for i in mover.stops:
		for side in [-1.0,1.0]:
			var leaf := _solid(root,Vector3(0.6,2.18,0.04),Vector3.ZERO,id,steel)
			leaf.position = Vector3(side*0.30,i*Parts.LEVEL+1.1,size.z*0.5-0.06)
			mover.gates.append({"node":leaf,"stop":i,"side":side,"now":0.0})


## Fahrstuhl: Zustand [Ziel, von Höhe, seit wann]. Alle Rechner leiten daraus dieselbe Lage ab.
func lift_state(id: int) -> Array:
	return states.get("%d:lift" % id,[0,0.0,-100.0])


const LIFT_SPEED := 3.4


func lift_height(id: int) -> float:
	var now: Array = lift_state(id)
	var goal := int(now[0])*Parts.LEVEL
	var since := maxf(0.0,world.clock.seconds()-float(now[2])-1.1)
	return move_toward(float(now[1]),goal,since*LIFT_SPEED)


func lift_still(id: int) -> bool:
	return is_equal_approx(lift_height(id),int(lift_state(id)[0])*Parts.LEVEL)


func _run_movers(delta: float, gap: float) -> void:
	if gap>190.0:
		for id in _movers:
			if _movers[id] is Dictionary:
				_drop_mover(id)
		return
	var fresh := 0
	for id: int in _movers.keys():
		if not _movers[id] is Dictionary:
			if fresh<4:
				_make_mover(id)
				fresh += 1
			continue
		var mover: Dictionary = _movers[id]
		for leaf: Dictionary in mover.leaves:
			var goal := 1.0 if bool(states.get(leaf.key,false)) else 0.0
			if leaf.now==goal:
				continue
			if absf(leaf.now-goal)==1.0:
				Sounds.play_at(self,&"repair",mover.root.global_position+Vector3.UP,18.0,-16.0,0.8 if leaf.kind!="swing" else 1.4)
			leaf.now = move_toward(leaf.now,goal,delta/(0.35 if leaf.kind=="swing" else 1.8))
			var share := smoothstep(0.0,1.0,float(leaf.now))
			match leaf.kind:
				"swing":
					leaf.node.rotation.y = -share*leaf.reach
					# Ein offener Flügel steht niemandem im Weg, sonst klemmen Figuren schräg dahinter.
					leaf.body.collision_layer = 0 if leaf.now>0.1 else 1
				"slide": leaf.node.position.x = -share*leaf.reach
				"roll":
					# Der Körper fährt hoch, sichtbar rollt es sich im Kasten auf.
					leaf.node.position.y = share*leaf.reach
					leaf.node.get_child(0).scale.y = 1.0-share*0.88
				"lift": leaf.node.rotation.z = share*leaf.reach
		if mover.has("cab"):
			var y := lift_height(id)
			mover.cab.position.y = y+0.02
			var still := lift_still(id)
			var here := int(lift_state(id)[0])
			for gate: Dictionary in mover.gates:
				var goal := 1.0 if still and gate.stop==here and world.clock.seconds()-float(lift_state(id)[2])>0.0 else 0.0
				if gate.now!=goal:
					gate.now = move_toward(gate.now,goal,delta/0.7)
					gate.node.position.x = gate.side*(0.30+0.58*smoothstep(0.0,1.0,gate.now))


## Lichtpunkte aller Lampen: [[Ort, Farbe, Reichweite, gerichtet]] für plots.gd.
func lamps() -> Array:
	var list := []
	for id: int in _lamps:
		if parts.has(id):
			var part: Dictionary = parts[id]
			list.append([_lamps[id],Color("#ffdca0") if part.k=="lantern" else part.look[1],clampf(6.0+part.size.x*1.6,6.5,13.0),part.k])
	return list


# ---------------------------------------------------------------- Wege für Figuren (nur Host)

var _map := RID()
var _region := RID()
var _nav: NavigationMesh
var _nav_wait := 0.0
var _nav_stale := true
var _nav_busy := false


func stale_paths() -> void:
	_nav_stale = true
	_nav_wait = 1.5


func has_paths() -> bool:
	return _nav!=null and not _nav_busy


## Aus allem Gebauten ein Wegenetz backen, im Nebenfaden. want: Es braucht gerade jemand.
func keep_paths(delta: float) -> void:
	_nav_wait -= delta
	if not _nav_stale or _nav_busy or _nav_wait>0.0 or not ready_to_walk():
		return
	_nav_stale = false
	_nav_busy = true
	var source := NavigationMeshSourceGeometryData3D.new()
	var faces := PackedVector3Array()
	for key in _chunks:
		var node: Node3D = _chunks[key].node
		if not is_instance_valid(node):
			continue
		for owner_id: int in node.get_shape_owners():
			var pose: Transform3D = node.shape_owner_get_transform(owner_id)
			_box_faces(faces,pose,(node.shape_owner_get_shape(owner_id,0) as BoxShape3D).size)
	source.add_faces(faces,Transform3D.IDENTITY)
	if is_instance_valid(_ground):
		source.add_faces((_ground.get_child(1).shape as ConcavePolygonShape3D).get_faces(),Transform3D.IDENTITY)
	# Umland, damit der Weg von draußen hineinführt.
	var round := PackedVector3Array()
	var ring := 14.0
	var step := 2.0
	var count := int((half+ring)*2.0/step)
	for i in count:
		for j in count:
			var x := -half-ring+i*step
			var z := -half-ring+j*step
			if absf(x+1.0)<half and absf(z+1.0)<half or absf(x+1.0)<half and z+1.0>0.0 and z<half+APRON-0.1:
				continue
			var a := Vector3(x,_outside(x,z),z)
			var b := Vector3(x+step,_outside(x+step,z),z)
			var c := Vector3(x+step,_outside(x+step,z+step),z+step)
			var d := Vector3(x,_outside(x,z+step),z+step)
			round.append_array([a,b,c,a,c,d])
	source.add_faces(round,Transform3D.IDENTITY)
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.16
	mesh.cell_height = 0.12
	mesh.agent_radius = 0.32
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.36
	mesh.agent_max_slope = 48.0
	mesh.region_min_size = 4.0
	NavigationServer3D.bake_from_source_geometry_data_async(mesh,source,_baked.bind(mesh))


func _baked(mesh: NavigationMesh) -> void:
	_take_paths.call_deferred(mesh)


func _take_paths(mesh: NavigationMesh) -> void:
	_nav_busy = false
	_nav = mesh
	if not _map.is_valid():
		_map = NavigationServer3D.map_create()
		NavigationServer3D.map_set_active(_map,true)
		_region = NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(_region,_map)
	NavigationServer3D.map_set_cell_size(_map,mesh.cell_size)
	NavigationServer3D.map_set_cell_height(_map,mesh.cell_height)
	NavigationServer3D.region_set_navigation_mesh(_region,mesh)


static func _box_faces(faces: PackedVector3Array, pose: Transform3D, size: Vector3) -> void:
	var h := size*0.5
	var p := []
	for i in 8:
		p.append(pose*Vector3(h.x if i&1 else -h.x,h.y if i&2 else -h.y,h.z if i&4 else -h.z))
	for f in [[2,3,7,6],[0,4,5,1],[4,6,7,5],[0,1,3,2],[1,5,7,3],[0,2,6,4]]:
		faces.append_array([p[f[0]],p[f[1]],p[f[2]],p[f[0]],p[f[2]],p[f[3]]])


## Weg zwischen zwei Orten der Welt. Leer, wenn es (noch) keinen gibt.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	if _nav==null or not _map.is_valid():
		return result
	# map_get_path hört nach 4096 Flächen auf, das reicht bei einem Hochhaus nicht.
	var query := NavigationPathQueryParameters3D.new()
	query.map = _map
	query.start_position = to_local(from)
	query.target_position = to_local(to)
	query.path_search_max_polygons = 0
	var answer := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query,answer)
	for point in answer.path:
		result.append(to_global(point))
	return result


## Nächster begehbarer Ort.
func walkable(at: Vector3) -> Vector3:
	return to_global(NavigationServer3D.map_get_closest_point(_map,to_local(at))) if _nav!=null and _map.is_valid() else at


func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:
		if _region.is_valid():
			NavigationServer3D.free_rid(_region)
		if _map.is_valid():
			NavigationServer3D.free_rid(_map)
