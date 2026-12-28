extends SceneTree
# exports the free-space mask and the lots for the offline packer; plus a street picture
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var w=load("res://world.tscn").instantiate(); root.add_child(w); current_scene=w
	for i in 30: await physics_frame
	var city=w.city; var land=w.get_node("Landscape"); var r=land.roads; var H:int=int(r.HALF)
	var img:=Image.create(1700,1300,false,Image.FORMAT_L8)
	for x in 1700:
		for y in 1300:
			var c=r.atlas.get_pixel(x-850+H,y-650+H)
			img.set_pixel(x,y,Color.WHITE if c.r>0.5 else Color(0.6,0.6,0.6) if c.g>0.4 else Color(0.2,0.2,0.2) if c.b>0.1 else Color.BLACK)
	img.save_png("/tmp/perf/atlas.png")
	var out:={"occupied":[],"public":[],"keep":[],"spans":[],"sites":[],"buildings":[],"front":[],"bodies":[]}
	var R=func(q): return [q.position.x,q.position.y,q.size.x,q.size.y]
	for q in city.occupied: out.occupied.append(R.call(q))
	for q in r.public_lots: out["public"].append(R.call(q))
	for q in r.keep_clear: out.keep.append(R.call(q))
	for q in r.SPANS: out.spans.append(R.call(q))
	for q in r.SITES.values(): out.sites.append(R.call(q))
	for q in [load("res://county_station.gd").SITE,load("res://county_station.gd").PLAZA,load("res://county_station.gd").NORTH_PLAZA,load("res://county_station.gd").UPPER,Rect2(load("res://field_site.gd").RANGE_CENTER-load("res://field_site.gd").RANGE_SIZE/2,load("res://field_site.gd").RANGE_SIZE).grow(5),r.CITY_BOUNDS]: out.sites.append(R.call(q))
	if land.heist_layout: out.sites.append(R.call(land.heist_layout.SITE.grow(15)))
	for b in city.buildings: out.buildings.append([b.name,b.get_meta("kind",""),b.position.x,b.position.z,b.rotation.y,b.footprint.x,b.footprint.y,b.storeys,b.garage_side,b.basement_side,R.call(b.parking_ramp)])
	for f in r.frontages: if f.urban: out.front.append([f.point.x,f.point.y,f.normal.x,f.normal.y,f.radius])
	# every solid thing standing around at ground level
	var space=w.get_world_3d().direct_space_state
	var box:=BoxShape3D.new(); box.size=Vector3(4,2.2,4)
	var q:=PhysicsShapeQueryParameters3D.new(); q.shape=box; q.collision_mask=0xFFFFFFFF
	for x in range(-800,800,4):
		for z in range(-600,600,4):
			q.transform.origin=Vector3(x+2,1.75,z+2)
			for h in space.intersect_shape(q,6):
				var n:Node=h.collider
				var p=n; var tag=""
				while p and p!=w: tag=str(p.name)+"/"+tag; p=p.get_parent()
				if tag.begins_with("Landscape/") and city.is_ancestor_of(n) and n.get_parent().is_in_group("county_property"): continue
				out.bodies.append([x,z,tag.left(70)])
	out["rail"]=[]
	for x in range(-800,800,4):
		for z in range(-600,600,4):
			if land._blocks_woodland(Vector2(x+2,z+2)): out.rail.append([x,z])
	FileAccess.open("/tmp/perf/city.json",FileAccess.WRITE).store_string(JSON.stringify(out))
	print("ok ",out.bodies.size()); quit()
