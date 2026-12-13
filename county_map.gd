extends Control

const MapShader := preload("res://county_map.gdshader")
const Bindings := preload("res://keybindings.gd")
const Tower := preload("res://county_tower_plan.gd")
const Pins := preload("res://county_map_pin.gd")
const WORLD_SPAN := 4096.0
const NEAR_SPAN := 240.0
const LEGEND_ROW_HEIGHT := 22.0
const LANDMARK_FOCUS_SPAN := 600.0
const LEGEND_ROWS := ["Du","Mitspieler","Fahrzeuge","Schießstand"]
const LEGEND_COLORS := [Color("#f6c371"),Color("#85cfec"),Color("#8ee0ad"),Color("#f3a978")]
const FIELD := preload("res://field_site.gd")
const Roads := preload("res://county_roads.gd")
const PANEL_COLOR := Color("#121b20fa")
const Ink := Color("#e6ebe2")
const Accent := Color("#f6c371")
const Ally := Color("#85cfec")

# Common shops appear at neighbourhood zoom; robbery targets stay visible county-wide.
const POIS := {
	"police":["Polizei","★",Color("#94b7ff")],
	"jeweler":["Juwelier","J",Color("#8be1ce")],
	"bank":["Bank","B",Color("#ebc97e")],
	"fuel":["Tankstelle","T",Color("#f5a889")],
	"parking":["Parkhaus","P",Color("#afb9ff")],
	"cafe":["Café","C",Color("#dda6ae")],
	"market":["Supermarkt","M",Color("#b7db84")],
	"garage":["Werkstatt","W",Color("#b3bfc4")],
	"dealer":["Autohaus","A",Color("#91beeb")],
	"hotel":["Luxushotel","H",Color("#efd6b5")],
	"guns":["Waffenladen","",Color("#ffb780")],
	"black_market":["Schwarzmarkt","",Color("#dca9fd")]
}
var landmarks := {}
var world: Node3D
var expanded := false
var show_county_view := false
var _surface: TextureRect
var _overlay: Control
var _canvas: ShaderMaterial
var _center := Vector2.ZERO
var _span := WORLD_SPAN
var _panning := false
var _interior: Node3D
var _floor := 0
var _interior_scan := 0.0
var _render_tick := 0.0
var _map_ground := []


const MapVehicle := preload("res://field_car.gd")
const MapSedan := preload("res://citizen_car.gd")
const VendorVan := preload("res://market_van.gd")
const MAP_INK := Color("#233335")
const FOOTPRINT_COLORS := {
	"house":Color("#8fb769"), "villa":Color("#9bbc73"), "cafe":Color("#d49e72"),
	"market":Color("#d5a974"), "parking":Color("#9cabae"), "hotel":Color("#849bc0"),
	"office":Color("#8dacc2"), "bank":Color("#a8a6c3"), "police":Color("#749dc7"),
	"garage":Color("#8d9f9e"), "dealer":Color("#8da8c0"), "jeweler":Color("#b69db6")
}
var _buildings: Array[Node] = []
var _vehicles: Array[Node] = []
var _scan_vehicles := 0.0
var _unloaded_cars: Array[Transform3D] = []


const RoomLayout := preload("res://county_room_layout.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if expanded else Control.MOUSE_FILTER_IGNORE
	_surface = TextureRect.new()
	_surface.texture = world.get_node("Landscape").road_texture
	_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas = ShaderMaterial.new()
	_canvas.shader = MapShader
	_canvas.set_shader_parameter("relief",world.get_node("Landscape").map_relief)
	_surface.material = _canvas
	add_child(_surface)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	_buildings = get_tree().get_nodes_in_group("county_property")
	for building in world.get_node("Landscape/City").get_children():
		var kind: String = building.get_meta("kind","")
		if POIS.has(kind):
			if not landmarks.has(kind):
				landmarks[kind] = PackedVector2Array()
			landmarks[kind].append(_xz(building.global_position))
	landmarks["guns"] = PackedVector2Array([_xz(world.market.shop.global_position)])
	resized.connect(_layout_square)
	_layout_square()


func _layout_square() -> void:
	var square := _square()
	_surface.position = square.position
	_surface.size = square.size
	queue_redraw()


func _square() -> Rect2:
	var side := maxf(1.0, minf(size.x - (68 if expanded else 12), size.y - (102 if expanded else 12)))
	var center := size * 0.5 + Vector2(0, 7.0 if expanded else 0.0)
	return Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_panning = false
		return
	_render_tick -= delta
	if not expanded and _render_tick>0.0:
		_interior_scan -= delta
		return
	_render_tick = 1.0/24.0
	_scan_vehicles -= delta if expanded else 1.0/24.0
	if _scan_vehicles <= 0.0:
		_scan_vehicles = 0.30
		_vehicles = get_tree().get_nodes_in_group("county_vehicle")
		_vehicles.append_array(get_tree().get_nodes_in_group("transit_vehicle"))
		for van in world.market.vans.values():
			if is_instance_valid(van) and not _vehicles.has(van):
				_vehicles.append(van)
		_unloaded_cars.clear()
		for record in world.population.fleet._records.values():
			if not is_instance_valid(record.car) and not record.state.get("wrecked",false):
				_unloaded_cars.append(world.population.map_vehicle_poses.get(record.id,record.pose))
		for helicopter in world.population._air_units.values():
			_vehicles.append(helicopter)
	var player := _local_player()
	_interior_scan -= delta
	if _interior_scan<=0.0:
		_interior_scan = 0.16
		var site: Node3D = world.city.nearest_building(player.global_position,6.0) if player else null
		if show_county_view or not site:
			site = null
		else:
			var local: Vector3 = site.to_local(player.global_position)
			var annex: Rect2 = site.garage_plan_rect()
			var in_annex := annex.has_point(_xz(local)) and local.y<2.8
			if local.y<0.0 or not (in_annex or site.pursuit_contains(player.global_position)):
				site = null
		var floor_index: int = site.floor_for(player.global_position-Vector3.UP*0.68) if site else 0
		if site!=_interior or floor_index!=_floor:
			_interior = site
			_floor = floor_index
			_map_ground.clear()
			if site and floor_index==0:
				site.ensure_ground_room()
				var room: StaticBody3D = site.ground_room
				for id in room.get_shape_owners():
					var pose: Transform3D = room.shape_owner_get_transform(id)
					for i in room.shape_owner_get_shape_count(id):
						var shape := room.shape_owner_get_shape(id,i) as BoxShape3D
						if shape and shape.size.y>1.0 and minf(shape.size.x,shape.size.z)<0.3:
							_map_ground.append([site.to_local(room.to_global(pose.origin)),shape.size])
	_surface.visible = _interior==null
	if not expanded and player != null:
		_center = _xz(player.global_position)
		_span = NEAR_SPAN
	_canvas.set_shader_parameter("center_m", _center)
	_canvas.set_shader_parameter("span_m", _span)
	_overlay.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PANEL_COLOR)


func _draw_overlay() -> void:
	var chart := _square()
	if chart.size.x < 32.0:
		return
	if is_instance_valid(_interior):
		_draw_interior(chart)
		return
	_overlay.draw_rect(chart, Color("#6a7c7c"), false, 1.0)
	_text(chart.position + Vector2(9, 20), "N", 14, MAP_INK)
	_draw_footprints(chart)
	_draw_route(chart)
	_draw_vehicles(chart)
	_draw_landmarks(chart)
	var player := _local_player()
	for peer in world.players.get_children():
		if peer != player:
			_marker(chart, _xz(peer.global_position), Ally, "Mitspieler" if expanded else "")
	_marker(chart, FIELD.RANGE_CENTER, Color("#f3a978"), "Schießstand" if expanded else "")
	_draw_security(chart)
	if expanded:
		for site in Roads.SITES.values():
			_marker(chart, site.get_center(), Color("#9cb5b6"), "")
		for id in world.crime.robbed_until:
			var abandoned := world.city.get_node_or_null(NodePath(id)) as Node3D
			if abandoned and world.crime.remaining(abandoned)>0.0:
				_marker(chart,_xz(abandoned.global_position),Color("#a3a8a6"),"")
		_text(Vector2(24, 31), "Landkreiskarte", 23, Ink)
		_text(Vector2(24,size.y-16),"%s Schließen  ·  Rechtsklick Marker  ·  Mausrad Zoom  ·  %s Beute" % [Bindings.display_name(&"world_map"),Bindings.display_name(&"property_info")],13,Ink)
		var building := pointed_property()
		if building:
			var status: String = world.crime.timer_text(building) if world.crime.remaining(building)>0.0 else "%.1f / 10" % building.profile.difficulty
			_text(Vector2(24,55),"%s  ·  %s" % [building.profile.title,status],14,Color("#a3a8a6") if world.crime.remaining(building)>0.0 else Accent)
		if _has_legend(chart):
			_draw_legend(chart)
	if player != null:
		var forward := Vector3.FORWARD.rotated(Vector3.UP, player.facing_heading())
		_marker(chart, _xz(player.global_position), Accent, "Du" if expanded else "", _xz(forward))
	var bar_m := 500.0 if _span > 1300.0 else 100.0 if expanded else 50.0
	var pixels := chart.size.x * bar_m / _span
	var start := chart.end - Vector2(13.0 + pixels, 12.0)
	_overlay.draw_line(start, start + Vector2(pixels, 0), MAP_INK, 2.0)
	_text(start - Vector2(0, 5), "%d m" % roundi(bar_m), 10, MAP_INK)


func _draw_footprints(chart: Rect2) -> void:
	var scale_factor := chart.size.x / _span
	for site in _buildings:
		if not is_instance_valid(site):
			continue
		var point := chart.get_center() + (_xz(site.global_position)-_center) * scale_factor
		var half: Vector2 = site.footprint * 0.5
		if not chart.grow(-minf(chart.size.x * 0.45, maxf(2.0, half.length() * scale_factor + 2.0))).has_point(point):
			continue
		var color: Color = FOOTPRINT_COLORS.get(site.get_meta("kind",""),Color("#96a582"))
		if world.crime.remaining(site) > 0.0:
			color = Color("#a3a6a0")
		var roof := PackedVector2Array()
		var shadow := PackedVector2Array()
		var depth := Vector2(2.0,2.0) * clampf(scale_factor * float(site.storeys + 1),0.35,2.0)
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var at := point + _xz(site.global_basis * Vector3(corner.x * half.x,0,corner.y * half.y)) * scale_factor
			roof.append(at)
			shadow.append(at + depth)
		_overlay.draw_colored_polygon(shadow,Color(0.19,0.22,0.17,0.24))
		_overlay.draw_colored_polygon(roof,color)
		if half.length() * scale_factor > 5.0:
			roof.append(roof[0])
			_overlay.draw_polyline(roof,color.darkened(0.25),1.0,true)


func _draw_vehicles(chart: Rect2) -> void:
	var scale_factor := chart.size.x / _span
	for pose in _unloaded_cars:
		var point := chart.get_center() + (_xz(pose.origin)-_center) * scale_factor
		if chart.grow(-6.0).has_point(point):
			var forward := _xz(-pose.basis.z).normalized()
			if not forward.is_zero_approx():
				_draw_vehicle_shape(point,forward,clampf(scale_factor*2.4,2.4,5.5),clampf(scale_factor*0.98,1.35,2.4),Color("#707d65"))

	for vehicle in _vehicles:
		if not is_instance_valid(vehicle) or vehicle is MapVehicle and vehicle.despawned:
			continue
		var point := chart.get_center() + (_xz(vehicle.global_position)-_center) * scale_factor
		if not chart.grow(-10.0).has_point(point):
			continue
		var forward := _xz(-vehicle.global_basis.z).normalized()
		if forward.is_zero_approx():
			forward = Vector2.UP
		var side := forward.orthogonal()
		var color := Color("#2874bb")
		var half_length := clampf(2.4 * scale_factor,3.8,7.0)
		var half_width := clampf(0.98 * scale_factor,2.0,3.5)
		var helicopter := false
		if vehicle is MapVehicle:
			color = vehicle.body_color.lightened(0.24)
			helicopter = vehicle.is_in_group("player_helicopter")
			if vehicle is MapSedan:
				if vehicle.emergency == "medical":
					color = Color("#d04e55")
				elif vehicle.emergency == "police":
					match vehicle.response_model:
						"swat": color = Color("#484b62")
						"military": color = Color("#647c43")
						_: color = Color("#3564bb")
			if vehicle.wrecked:
				color = Color("#784e40")
		elif vehicle.is_in_group("transit_vehicle"):
			half_length = clampf(vehicle.length_m * 0.5 * scale_factor,6.0,10.0)
			half_width += 0.75
			color = vehicle.map_color
		elif vehicle is VendorVan:
			half_length += 1.6
			color = Color("#40414b")
		else:
			helicopter = true
			half_length = 6.6
			half_width = 1.7
		_draw_vehicle_shape(point,forward,half_length,half_width,color)
		if helicopter:
			_overlay.draw_line(point-side*6.4,point+side*6.4,MAP_INK,1.2,true)


func _draw_vehicle_shape(point: Vector2, forward: Vector2, half_length: float, half_width: float, color: Color) -> void:
	var side := forward.orthogonal()
	var hood := point + forward * half_length
	var tail := point - forward * half_length
	var hull := PackedVector2Array([hood-side*half_width*0.70,hood+side*half_width*0.70,
		hood-forward+side*half_width,tail+side*half_width,tail-side*half_width,hood-forward-side*half_width])
	_overlay.draw_colored_polygon(hull,color)
	hull.append(hull[0])
	_overlay.draw_polyline(hull,color.darkened(0.45),0.9,true)
	_overlay.draw_line(hood-forward*1.65-side*half_width*0.67,hood-forward*1.65+side*half_width*0.67,Color("#d5eced"),1.1,true)


func _draw_route(chart: Rect2) -> void:
	var nav: Node3D = world.waypoints
	if not nav.marker.is_finite():
		return
	var color := Color("#61dbf1")
	var scale_factor := chart.size.x/_span
	var previous := Vector2.INF
	for index in range(nav.step,nav.route.size()):
		var point: Vector2 = chart.get_center()+(nav.route[index].at-_center)*scale_factor
		if previous.is_finite() and (chart.has_point(point) or chart.has_point(previous)):
			_overlay.draw_line(previous.clamp(chart.position,chart.end),point.clamp(chart.position,chart.end),Color("#163747"),5,true)
			_overlay.draw_line(previous.clamp(chart.position,chart.end),point.clamp(chart.position,chart.end),color,2.4,true)
		previous = point
	var pin: Vector2 = chart.get_center()+(nav.marker-_center)*scale_factor
	if chart.grow(-8.0).has_point(pin):
		_overlay.draw_colored_polygon(PackedVector2Array([pin+Vector2.UP*8,pin+Vector2.RIGHT*6,pin+Vector2.DOWN*8,pin+Vector2.LEFT*6]),color)


func _plan_scale(chart: Rect2) -> float:
	var annex := 10.2 if _floor==0 and _interior.garage_side!=0 else 0.0
	return chart.size.x/(maxf(_interior.footprint.x+annex,_interior.footprint.y)+4.0)


func _plan_point(chart: Rect2, point: Vector3) -> Vector2:
	return chart.get_center()+_xz(point)*_plan_scale(chart)


func _plan_box(chart: Rect2, from: Vector2, to: Vector2, color: Color) -> Rect2:
	var a := _plan_point(chart,Vector3(from.x,0,from.y))
	var b := _plan_point(chart,Vector3(to.x,0,to.y))
	var box := Rect2(a,b-a).abs()
	_overlay.draw_rect(box,color)
	return box


func _draw_interior(chart: Rect2) -> void:
	var site := _interior
	var half: Vector2 = site.footprint/2
	var bounds := _plan_box(chart,-half,half,Color("#26383c"))
	_overlay.draw_rect(bounds,Color("#a3b8b2"),false,1.4)
	var annex: Rect2 = site.garage_plan_rect()
	if _floor==0 and annex.has_area():
		var bay := _plan_box(chart,annex.position,annex.end,Color("#5b6869"))
		_overlay.draw_rect(bay,Color("#a3b8b2"),false,1.4)
		var entry := _plan_point(chart,Vector3(half.x*site.garage_side,0,half.y-3.1))
		_overlay.draw_line(entry-Vector2(0,0.615)*_plan_scale(chart),entry+Vector2(0,0.615)*_plan_scale(chart),Accent,2.4)
		if expanded:
			_text(bay.position+Vector2(4,14),"Garage",10,Ink)
	if site.uses_generated_rooms():
		_draw_generated_floor(chart,site.generated_floor(_floor))
		if site.has_room_duct():
			var shaft: Rect2 = site.room_duct()
			var icon := _plan_box(chart,shaft.position,shaft.end,Color("#106b66"))
			_overlay.draw_rect(icon,Color("#8ef4d4"),false,1.0)
			if expanded:
				_text(icon.position+Vector2(2,icon.size.y*.78),"↕",10,Ink)
		if _floor>0:
			_draw_stair_run(chart,site.tower_flight(_floor))
		if _floor<site.storeys and (site.tower_layout or _floor==0):
			_draw_stair_run(chart,site.tower_flight(_floor+1))
		for door in [site.front_door,site.rear_door] if _floor==0 else []:
			if is_instance_valid(door):
				var mark := _plan_point(chart,site.to_local(door.global_position))
				var amount: float = door.doorway_width*_plan_scale(chart)
				_overlay.draw_line(mark-Vector2(amount/2,0),mark+Vector2(amount/2,0),Accent,2.4)
	elif _floor>0 and site.tower_layout:
		_draw_tower_floor(chart,site)
	elif _floor>0:
		var partition: float = site._hall_partition()
		for spec in site._plan.floors[_floor]:
			var room := _plan_box(chart,Vector2(-half.x+0.12,spec.span.x+0.12),Vector2(partition-0.09,spec.span.y-0.12),Color("#455456"))
			_overlay.draw_rect(room,Color("#789093"),false,1.0)
			var door := _plan_point(chart,Vector3(partition,0,spec.door))
			_overlay.draw_line(door-Vector2(0,4),door+Vector2(0,4),Accent,2.2)
			if expanded:
				var translated := {"study":"Büro","meeting":"Besprechung","bedroom":"Schlafzimmer","kitchen":"Küche","lounge":"Aufenthalt"}
				_text(room.position+Vector2(6,17),translated.get(spec.use,"Raum"),12,Ink)
	else:
		for shape in _map_ground:
			var center := _xz(shape[0])
			var edges := _xz(shape[1])*0.5
			_plan_box(chart,center-edges,center+edges,Color("#94aaab"))
		for door in [site.front_door,site.rear_door]:
			if not is_instance_valid(door):
				continue
			var marker := _plan_point(chart,site.to_local(door.global_position))
			_overlay.draw_line(marker-Vector2(5,0),marker+Vector2(5,0),Accent,3)
	if not site.uses_generated_rooms() and site.storeys>0 and not site.tower_layout:
		var lane: float = site._stair_lane()
		var run: float = site.stair_run()/2
		var stair := _plan_box(chart,Vector2(lane-0.95,-run),Vector2(lane+0.95,run),Color("#6e7c77"))
		for tick in 8:
			var y := stair.position.y+stair.size.y*(tick+1)/9.0
			_overlay.draw_line(Vector2(stair.position.x,y),Vector2(stair.end.x,y),Color("#d3d9d4"),1.0)
	elif not site.uses_generated_rooms() and _floor==0 and site.tower_layout:
		_draw_stair_run(chart,site.tower_flight(1))
	_draw_security(chart)
	if world.crime.viable(site):
		for at in world.crime.raid_details(site,_floor).areas:
			var spot := _plan_point(chart,site.to_local(at))
			_overlay.draw_circle(spot,10,Color(1.0,0.82,0.12,0.32))
			_overlay.draw_arc(spot,10,0,TAU,24,Color("#ffdb4f"),1.7)
	for player in world.players.get_children():
		var location: Vector3 = site.to_local(player.global_position)
		var in_annex := _floor==0 and annex.has_point(_xz(location)) and location.y<2.8
		if not in_annex and (not site.pursuit_contains(player.global_position) or site.floor_for(player.global_position-Vector3.UP*0.68)!=_floor):
			continue
		var point := _plan_point(chart,location)
		var ratio := _plan_scale(chart)
		var width: float = maxf(2.0,2.0*player.collider.shape.radius*ratio)
		_overlay.draw_rect(Rect2(point-Vector2.ONE*width/2,Vector2.ONE*width),Accent if player==_local_player() else Ally)
	var label := "EG" if _floor==0 else "%d. OG" % _floor
	_text(chart.position+Vector2(8,16),label,13,Ink)
	if expanded:
		_text(Vector2(24,31),site.profile.title,23,Ink)
		_text(Vector2(24,size.y-16),"[%s] Stadtkarte" % Bindings.display_name(&"coop_menu"),13,Ink)


func _draw_generated_floor(chart: Rect2,layout: Dictionary) -> void:
	if layout.is_empty():
		return
	for spec in layout.rooms:
		var rect: Rect2 = spec.rect
		var tint := Color(RoomLayout.FINISH[spec.use][0]).darkened(0.52)
		var patch := _plan_box(chart,rect.position,rect.end,tint)
		var label: String = RoomLayout.LABELS[spec.use]
		if expanded and patch.size.x>maxf(30.0,label.length()*5.28) and patch.size.y>19.0:
			_text(patch.position+Vector2(4,14),label,10,Ink)
	for edge in layout.walls:
		var from := _plan_point(chart,Vector3(edge.from.x,0,edge.from.y))
		var to := _plan_point(chart,Vector3(edge.to.x,0,edge.to.y))
		if edge.kind=="wall":
			_overlay.draw_line(from,to,Color("#a3b8b2"),1.4)
			continue
		var middle := from.lerp(to,0.5)
		var fraction: float = edge.width/(edge.from.distance_to(edge.to)*2.0)
		var a := from.lerp(to,0.5-fraction)
		var b := from.lerp(to,0.5+fraction)
		_overlay.draw_line(from,a,Color("#a3b8b2"),1.4)
		_overlay.draw_line(b,to,Color("#a3b8b2"),1.4)
		if edge.kind!="open":
			var color := Color("#6fe3c0") if edge.kind=="vent" else Color("#dc6a60") if edge.get("secure",false) else Accent
			_overlay.draw_line(a,b,color,1.9)
		if edge.has("vent_at"):
			var vent: Vector2 = edge.vent_at
			var point := _plan_point(chart,Vector3(vent.x,0,vent.y))
			_overlay.draw_rect(Rect2(point-Vector2(2,2),Vector2(4,4)),Color("#6fe3c0"))


func _draw_tower_floor(chart: Rect2, site: Node3D) -> void:
	var plan: Dictionary = site.tower_floor(_floor)
	var unit: Vector2 = site.footprint/float(Tower.GRID)
	for tile: Vector2i in plan.rooms:
		var at := Tower.point(tile,site.footprint)
		_plan_box(chart,at-unit/2.0,at+unit/2.0,Color("#475757"))
	for edge: Dictionary in plan.edges:
		var a := Tower.point(edge.a,site.footprint)
		var b := Tower.point(edge.b,site.footprint)
		var side := (a+b)/2
		var across := Vector2(unit.x/2,0) if edge.a.y!=edge.b.y else Vector2(0,unit.y/2)
		var from := _plan_point(chart,Vector3(side.x-across.x,0,side.y-across.y))
		var target := _plan_point(chart,Vector3(side.x+across.x,0,side.y+across.y))
		var color := Color("#91a1a1") if edge.kind!="rail" else Color("#60777e")
		if edge.kind in ["door","vent","security_glass"]:
			_overlay.draw_line(from,from.lerp(target,0.31),color,1.5)
			_overlay.draw_line(from.lerp(target,0.69),target,color,1.5)
			if edge.kind=="vent":
				_overlay.draw_line(from.lerp(target,0.32),from.lerp(target,0.68),Color("#8ce5c5"),1.8)
			elif edge.kind=="security_glass":
				_overlay.draw_line(from.lerp(target,0.32),from.lerp(target,0.68),Color("#80cee8"),1.8)
		else:
			_overlay.draw_line(from,target,color,1.5)
	for flight in [plan.incoming,plan.outgoing]:
		_draw_stair_run(chart,flight)


func _draw_stair_run(chart: Rect2, flight: Dictionary) -> void:
	var a: Vector2 = flight.start
	var b: Vector2 = flight.end
	var start := _plan_point(chart,Vector3(a.x,0,a.y))
	var finish := _plan_point(chart,Vector3(b.x,0,b.y))
	_overlay.draw_line(start,finish,Color("#34434a"),9.0)
	var normal := start.direction_to(finish).orthogonal()*4.0
	for i in 12:
		var point := start.lerp(finish,i/11.0)
		_overlay.draw_line(point-normal,point+normal,Ink,1.0)


func _draw_security(chart: Rect2) -> void:
	var heist: bool = _interior!=null or world.crime.masked(multiplayer.get_unique_id())
	for source in world.security.vision_sources:
		if heist and not source.seen:
			continue
		var at: Vector3 = source.at
		var police: bool = source.kind in ["police","patrol"]
		if _interior:
			if not _interior.pursuit_contains(at) or _interior.floor_for(at)!=_floor:
				continue
		elif not police:
			continue
		var position := _plan_point(chart,_interior.to_local(at)) if _interior else chart.get_center()+(_xz(at)-_center)*chart.size.x/_span
		if not chart.has_point(position):
			continue
		var poly := PackedVector2Array()
		for vertex in source.path:
			var point := _plan_point(chart,_interior.to_local(vertex)) if _interior else chart.get_center()+(_xz(vertex)-_center)*chart.size.x/_span
			poly.append(point.clamp(chart.position,chart.end))
		if poly.size()>2:
			for index in range(1,poly.size()-1):
				var area := (poly[index]-poly[0]).cross(poly[index+1]-poly[0])
				if absf(area)>0.001:
					_overlay.draw_colored_polygon(PackedVector2Array([poly[0],poly[index],poly[index+1]]),Color(1.0,0.2,0.22,0.27))
		if _interior and source.kind=="civilian":
			_overlay.draw_circle(position,3.0,Color("#ebb686"))
		if police:
			_overlay.draw_circle(position,6.0,PANEL_COLOR)
			Pins.draw(_overlay,position,"police",Color("#91baff"),0.72)
			if source.kind=="patrol":
				_overlay.draw_arc(position,6.0,0,TAU,12,Color("#91baff"),1.0)


func _draw_landmarks(chart: Rect2) -> void:
	var hover := ""
	var cursor := get_local_mouse_position()
	# Draw stations last so the badge remains visible in a cluster.
	var kinds := POIS.keys()
	kinds.reverse()
	for kind in kinds:
		if _span > 850 and kind in ["cafe","market","garage"]:
			continue
		var style: Array = POIS[kind]
		for location: Vector2 in _poi_locations(kind):
			var point := chart.get_center() + (location-_center)*chart.size.x/_span
			if not chart.grow(-10).has_point(point):
				continue
			_overlay.draw_circle(point,8,PANEL_COLOR)
			_overlay.draw_arc(point,7.5,0,TAU,24,style[2],1.2,true)
			Pins.draw(_overlay,point,kind,style[2])
			if expanded and point.distance_to(cursor)<10:
				hover = style[0]
	if not hover.is_empty():
		var pos := cursor.clamp(chart.position+Vector2(4,24),chart.end-Vector2(88,4))
		_overlay.draw_rect(Rect2(pos+Vector2(5,-23),Vector2(82,20)),PANEL_COLOR)
		_text(pos+Vector2(10,-8),hover,12,Ink)


func _marker(chart: Rect2, position_m: Vector2, color: Color, label: String, forward := Vector2.ZERO) -> void:
	var point := chart.get_center() + (position_m - _center) * chart.size.x / _span
	if not chart.grow(-8.0).has_point(point):
		return
	if forward.is_zero_approx():
		_overlay.draw_circle(point, 5, PANEL_COLOR)
		_overlay.draw_circle(point, 3, color)
	else:
		var flank := forward.orthogonal()
		_overlay.draw_colored_polygon(PackedVector2Array([point + forward * 9.0,
			point - forward * 5.0 + flank * 5.0, point - forward * 2.0, point - forward * 5.0 - flank * 5.0]), color)
	if not label.is_empty() and point.x < chart.end.x - 75.0 and point.y > chart.position.y + 24.0:
		_text(point + Vector2(8, -8), label, 12, color)


func _text(at: Vector2, caption: String, font_size: int, color: Color) -> void:
	_overlay.draw_string(ThemeDB.fallback_font, at + Vector2.ONE, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PANEL_COLOR)
	_overlay.draw_string(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _has_legend(chart: Rect2) -> bool:
	return expanded and not is_instance_valid(_interior) and size.x-chart.end.x>146.0


func _legend_rect(chart: Rect2) -> Rect2:
	return Rect2(Vector2(chart.end.x+14.0,chart.position.y+6.0),
		Vector2(size.x-chart.end.x-24.0,LEGEND_ROW_HEIGHT*(LEGEND_ROWS.size()+POIS.size())))


func _draw_legend(chart: Rect2) -> void:
	var rect := _legend_rect(chart)
	var pointer := get_local_mouse_position()
	var kinds := POIS.keys()
	for row in LEGEND_ROWS.size()+kinds.size():
		var origin := rect.position+Vector2(0,row*LEGEND_ROW_HEIGHT)
		if Rect2(origin,Vector2(rect.size.x,LEGEND_ROW_HEIGHT)).has_point(pointer):
			_overlay.draw_rect(Rect2(origin,Vector2(rect.size.x,LEGEND_ROW_HEIGHT)),Color("#30424a"))
		var at := origin+Vector2(9,15)
		if row<LEGEND_ROWS.size():
			_overlay.draw_circle(at-Vector2(0,4),3.5,LEGEND_COLORS[row])
			_text(at+Vector2(11,0),LEGEND_ROWS[row],13,Ink)
		else:
			var kind: String = kinds[row-LEGEND_ROWS.size()]
			var style: Array = POIS[kind]
			Pins.draw(_overlay,at-Vector2(0,4),kind,style[2])
			_text(at+Vector2(11,0),style[0],13,Ink)


func _poi_locations(kind: String) -> PackedVector2Array:
	if kind=="black_market":
		var positions := PackedVector2Array()
		for van in world.market.vans.values():
			if is_instance_valid(van):
				positions.append(_xz(van.global_position))
		return positions
	return landmarks.get(kind,PackedVector2Array())


func _legend_target(row: int) -> Vector2:
	var player := _local_player()
	if not player:
		return Vector2.INF
	var origin := _xz(player.global_position)
	var positions := PackedVector2Array()
	match row:
		0: return origin
		1:
			for peer: Node3D in world.players.get_children():
				if peer!=player:
					positions.append(_xz(peer.global_position))
		2:
			for vehicle in _vehicles:
				if is_instance_valid(vehicle) and not (vehicle is MapVehicle and vehicle.despawned):
					positions.append(_xz(vehicle.global_position))
			for pose in _unloaded_cars:
				positions.append(_xz(pose.origin))
		3: return FIELD.RANGE_CENTER
		_: positions = _poi_locations(POIS.keys()[row-LEGEND_ROWS.size()])
	var best := Vector2.INF
	var shortest := INF
	for point in positions:
		var distance := origin.distance_squared_to(point)
		if distance<shortest:
			shortest = distance
			best = point
	return best


func _focus_legend_row(row: int, chart: Rect2) -> void:
	var target := _legend_target(row)
	if not target.is_finite():
		return
	_center = target
	_span = minf(_span,LANDMARK_FOCUS_SPAN)
	_limit_center()
	var cursor := chart.get_center()+(target-_center)*chart.size.x/_span
	warp_mouse(cursor)
	_overlay.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not expanded or _interior:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var chart := _square()
			_panning = event.pressed and chart.has_point(event.position)
			if event.pressed and _has_legend(chart):
				var legend := _legend_rect(chart)
				if legend.has_point(event.position):
					_focus_legend_row(floori((event.position.y-legend.position.y)/LEGEND_ROW_HEIGHT),chart)
					accept_event()
		elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and _square().has_point(event.position):
			var point: Vector2 = _center+(event.position-_square().get_center())*_span/_square().size.x
			if world.waypoints.marker.is_finite() and world.waypoints.marker.distance_squared_to(point)<pow(13.0*_span/_square().size.x,2):
				world.waypoints.clear()
			else:
				world.waypoints.place(point)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _square().has_point(event.position):
			var old_span := _span
			_span = clampf(_span * (0.73 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.37), 160.0, WORLD_SPAN)
			var relative: Vector2 = (event.position - _square().get_center()) / _square().size
			_center += relative * (old_span - _span)
			_limit_center()
		accept_event()
	elif event is InputEventMouseMotion and _panning:
		_center -= event.relative * _span / _square().size.x
		_limit_center()
		accept_event()


func _limit_center() -> void:
	var edge := Vector2.ONE * ((WORLD_SPAN - _span) * 0.5)
	_center = _center.clamp(-edge, edge)


func pointed_property() -> Node3D:
	if is_instance_valid(_interior):
		return _interior
	var cursor := get_local_mouse_position()
	var chart := _square()
	if not chart.has_point(cursor):
		return null
	var point := _center + (cursor-chart.get_center()) * _span / chart.size.x
	return world.city.nearest_building(Vector3(point.x,0,point.y),clampf(_span/chart.size.x*6.0,5.0,34.0))


func _local_player() -> Node3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id()))


func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
