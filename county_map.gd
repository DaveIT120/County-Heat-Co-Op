extends Control

signal destination_picked(point: Vector2)
signal destination_cleared
signal estate_picked(key: String)

const MapShader := preload("res://county_map.gdshader")
const Bindings := preload("res://keybindings.gd")
const Tower := preload("res://county_tower_plan.gd")
const Pins := preload("res://county_map_pin.gd")
const WORLD_SPAN := 4096.0
const NEAR_SPAN := 240.0
const DEALER_MARKER_RANGE := 80.0
const Remains := preload("res://county_remains.gd")
const LEGEND_ROW_HEIGHT := 22.0
const LANDMARK_FOCUS_SPAN := 600.0
const LEGEND_ROWS := ["Du","Mitspieler","Fahrzeuge","Schießstand","Letzter Tod"]
const LEGEND_COLORS := [Color("#f6c371"),Color("#85cfec"),Color("#8ee0ad"),Color("#f3a978"),Color("#f7f9f6")]
const FIELD := preload("res://field_site.gd")
const Roads := preload("res://county_roads.gd")
const PANEL_COLOR := Color("#121b20fa")
const Ink := Color("#e6ebe2")
const Accent := Color("#f6c371")
const Ally := Color("#85cfec")

# Common shops appear at neighbourhood zoom; robbery targets stay visible county-wide.
const POIS := {
	"heist_central":["Zentralamt für Statistik","",Color("#ebc97e")],
	"military_base":["Militärflugplatz","",Color("#afd19c")],
	"stash":["Stash-Haus","",Color("#cf92ea")],
	"police":["Polizei","★",Color("#94b7ff")],
	"hospital":["Krankenhaus","",Color("#ff8f86")],
	"firehouse":["Feuerwache","",Color("#ff7a52")],
	"jeweler":["Juwelier","J",Color("#8be1ce")],
	"bank":["Bank","B",Color("#ebc97e")],
	"casino":["Casino","♣",Color("#e0ad63")],
	"fuel":["Tankstelle","T",Color("#f5a889")],
	"parking":["Parkhaus","P",Color("#afb9ff")],
	"cafe":["Café","C",Color("#dda6ae")],
	"market":["Supermarkt","M",Color("#b7db84")],
	"garage":["Werkstatt","W",Color("#b3bfc4")],
	"dealer":["Autohaus","A",Color("#91beeb")],
	"hotel":["Luxushotel","H",Color("#efd6b5")],
	"guns":["Waffenladen","",Color("#ffb780")],
	"clothing":["Kleidungsladen","",Color("#ff9cc4")],
	"mod_garage":["Lackierwerkstatt","L",Color("#ff8fd6")],
	"black_market":["Schwarzmarkt","",Color("#dca9fd")]
}
var landmarks := {}
var world: Node3D
var expanded := false
var transit_mode := false
var estates_mode := false
## Große Karte: Landkreis, Underground Bar oder Banden.
enum View { COUNTY, BAR, GANGS, UNDER, CANALS }
const VIEW_NAMES := ["Landkreis","Underground Bar","Banden","Unterstadt","Kanäle"]
var view := View.COUNTY
var taxi_mode := false
var taxi_destination := Vector2.INF
var selected_estate := ""
var delivery_mode := false
var delivery := {}
var _transit_guide := {}
var _pressed_at := Vector2.INF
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
const MAP_INK := Color("#233335")
const FOOTPRINT_COLORS := {
	"house":Color("#8fb769"), "villa":Color("#9bbc73"), "cafe":Color("#d49e72"),
	"market":Color("#d5a974"), "parking":Color("#9cabae"), "hotel":Color("#849bc0"),
	"office":Color("#8dacc2"), "bank":Color("#a8a6c3"), "police":Color("#749dc7"),
	"garage":Color("#8d9f9e"), "dealer":Color("#8da8c0"), "jeweler":Color("#b69db6"), "hospital":Color("#d98f8a"), "firehouse":Color("#c96a4c")
}
var _view_clip := Control.new()
var _footprints := MultiMeshInstance2D.new()
var _vehicle_icons := MultiMeshInstance2D.new()
var _network := Control.new()
var _network_dirty := true
var _stop_texture: ImageTexture
var _vehicle_batches: Array[Transform2D] = []
var _vehicle_colors := PackedColorArray()
const MAX_ICONS := 144
var _chart := Rect2()
var _last_shader_center := Vector2.INF
var _last_shader_span := -1.0
var _vehicles: Array[Node] = []
var _scan_vehicles := 0.0


const VentPlan := preload("res://vent_plan.gd")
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
	_view_clip.clip_contents = true
	_view_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view_clip)
	_view_clip.add_child(_footprints)
	_build_footprints()
	_view_clip.add_child(_network)
	_network.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_network.draw.connect(_draw_network)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	# One textured instance batch for everything in motion.
	_view_clip.add_child(_vehicle_icons)
	_vehicle_icons.texture = _vehicle_texture()
	_stop_texture = _make_stop_texture()
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.use_colors = true
	batch.mesh = quad
	batch.instance_count = MAX_ICONS
	batch.visible_instance_count = 0
	_vehicle_icons.multimesh = batch
	for building in world.get_node("Landscape/City").get_children():
		var kind: String = building.get_meta("kind","")
		if POIS.has(kind):
			if not landmarks.has(kind):
				landmarks[kind] = PackedVector2Array()
			landmarks[kind].append(_xz(building.global_position))
	if not landmarks.has("guns"):
		landmarks["guns"] = PackedVector2Array([_xz(world.market.shop.global_position)])
	var heist_layout: Script = world.get_node("Landscape").heist_layout
	if heist_layout:
		landmarks["heist_central"] = PackedVector2Array([heist_layout.BUILDING.get_center()])
	if world.mod_garage and world.mod_garage.ready_to_use:
		landmarks["mod_garage"] = PackedVector2Array([_xz(world.mod_garage.approach())])
	landmarks["military_base"] = PackedVector2Array([preload("res://county_military_base.gd").SITE.get_center()])
	resized.connect(_layout_square)
	_layout_square()


func _layout_square() -> void:
	var square := _square()
	_chart = square
	_network_dirty = true
	_view_clip.position = square.position
	_view_clip.size = square.size
	_surface.position = square.position
	_surface.size = square.size
	queue_redraw()


func _square() -> Rect2:
	var borders := Vector2(30,46) if transit_mode else Vector2(68,102) if expanded else Vector2(12,12)
	var side := maxf(1.0,minf(size.x-borders.x,size.y-borders.y))
	var center := size * 0.5 + Vector2(0, 7.0 if expanded else 0.0)
	return Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_panning = false
		return
	_render_tick -= delta
	_interior_scan -= delta
	_scan_vehicles -= delta
	if _render_tick > 0.0:
		return
	_render_tick = 1.0/14.0 if expanded else 1.0/12.0
	if _scan_vehicles <= 0.0:
		_scan_vehicles = 0.65
		_vehicles.clear()
		if not transit_mode:
			_vehicles = get_tree().get_nodes_in_group("county_emergency_car" if expanded else "county_vehicle")
			if expanded:
				for helicopter in get_tree().get_nodes_in_group("player_helicopter"):
					if helicopter not in _vehicles:
						_vehicles.append(helicopter)
			for helicopter in world.population._air_units.values():
				_vehicles.append(helicopter)
	var player := _local_player()
	if _interior_scan<=0.0:
		_interior_scan = 0.16
		var tracking_taxi: bool = not expanded and (not world.taxi.pickup_on_map(multiplayer.get_unique_id()).is_empty() or world.taxi.dropoff_on_map(multiplayer.get_unique_id()).is_finite())
		var site: Node3D = world.city.nearest_building(_spot(player),6.0) if player and not show_county_view and not tracking_taxi else null
		if show_county_view or not site:
			site = null
		else:
			var local: Vector3 = site.to_local(_spot(player))
			var annex: Rect2 = site.garage_plan_rect()
			var in_annex := annex.has_point(_xz(local)) and local.y<2.8
			var ceiling: float = site.ground_height if site.storeys==0 else site.floor_height(site.storeys)+site.STOREY-0.035
			if local.y<0.0 or local.y>=ceiling or not (in_annex or site.pursuit_contains(_spot(player))):
				site = null
		var floor_index: int = site.floor_for(_spot(player)-Vector3.UP*0.68) if site else 0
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
	var flat := _interior!=null or expanded and not transit_mode and view in [View.BAR,View.UNDER,View.CANALS] or _below()
	_surface.visible = not flat
	if not expanded and player != null:
		_center = _xz(_spot(player))
		_span = NEAR_SPAN
	_view_clip.visible = not flat
	if _last_shader_center != _center or _last_shader_span != _span:
		_network_dirty = true
		_last_shader_center = _center
		_last_shader_span = _span
		_canvas.set_shader_parameter("center_m", _center)
		_canvas.set_shader_parameter("span_m", _span)
	var factor := _chart.size.x / _span
	_footprints.scale = Vector2.ONE * factor
	_footprints.position = _chart.size * 0.5 - _center * factor
	_footprints.visible = factor > 0.08
	_network.visible = expanded and not estates_mode and not taxi_mode
	if _network_dirty:
		_network_dirty = false
		_network.queue_redraw()
	if _interior == null:
		_update_vehicle_icons(_chart)
	_overlay.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PANEL_COLOR)


func _draw_overlay() -> void:
	var chart := _chart
	var diver := _local_player()
	# Der Kanalplan hat einen Punkt je Feld: scharfe Kanten statt verwischter.
	_overlay.texture_filter = TEXTURE_FILTER_NEAREST if world.get("canals") and (expanded and view==View.CANALS and not transit_mode or not expanded and diver and world.canals.contains(diver.global_position)) else TEXTURE_FILTER_PARENT_NODE
	if chart.size.x < 32.0:
		return
	if is_instance_valid(_interior):
		_draw_interior(chart)
		_draw_shady_dealers(chart,_local_player())
		_draw_remains(chart)
		return
	if not expanded and _below():
		_draw_under(chart)
		return
	if expanded and not transit_mode:
		_draw_tabs(chart)
		if view==View.UNDER:
			_draw_under(chart)
			return
		if view==View.CANALS:
			_draw_canals(chart,_local_player())
			return
		if view==View.BAR:
			_draw_bar(chart)
			return
		if view==View.GANGS:
			_draw_gangs(chart)
			return
	_overlay.draw_rect(chart, Color("#6a7c7c"), false, 1.0)
	_text(chart.position + Vector2(9, 20), "N", 14, MAP_INK)
	_draw_bridge(chart)
	if expanded and _span>1300.0:
		for town in [["COUNTY HEAT",Vector2(-150,-520)],["KUROGANE",Vector2(-560,650)]]:
			var at: Vector2 = chart.get_center()+(town[1]-_center)*chart.size.x/_span
			if chart.grow(-30.0).has_point(at):
				var wide := ThemeDB.fallback_font.get_string_size(town[0],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
				_text(at-Vector2(wide*0.5,0),town[0],17,MAP_INK)
	if expanded and _span<1150.0 and _center.y>500.0:
		for venue in world.kuro.venues:
			_marker(chart,_xz(venue.at),venue.tint,venue.name if _span<520.0 else "")
		_marker(chart,_xz(world.kuro.cage_at),Color("#ff5a3a"),"Drachenkäfig" if _span<900.0 else "")
		_marker(chart,_xz(world.kuro._shrine),Color("#e8604a"),"Schrein" if _span<900.0 else "")
		for story in world.kuro.stories:
			if story.has("spot") and world.kuro._story_open(story.id):
				_marker(chart,_xz(story.spot),Color("#ffe071"),"!" if _span<900.0 else "")
	if taxi_mode:
		if taxi_destination.is_finite():
			_marker(chart,taxi_destination,Accent,"Ziel")
		var passenger := _local_player()
		if passenger:
			_marker(chart,_xz(passenger.global_position),Ally,"Taxi")
		return
	if estates_mode:
		_draw_estates(chart)
		return
	if delivery_mode:
		_draw_owned_homes(chart)
		_draw_delivery(chart)
		return
	if not expanded:
		_draw_transit_stops(_overlay,chart)
	_marker(chart,Vector2(12,-36),Color("#a76a2a"),"Hauptbahnhof" if expanded and _span<1700 else "")
	if not transit_mode:
		_draw_route(chart)
		_pins.clear()
		_draw_landmarks(chart)
		_draw_owned_homes(chart)
		for job in world.business.jobs.values():
			_marker(chart,_xz(job.target),Color("#ffac40"),job.label if expanded else "")
	var player := _local_player()
	for peer in world.players.get_children():
		if peer != player:
			_marker(chart, _xz(peer.global_position), Ally, "Mitspieler" if expanded else "")
	if not transit_mode:
		_marker(chart,FIELD.RANGE_CENTER,Color("#f3a978"),"Schießstand" if expanded else "")
		_draw_security(chart)
		_draw_shady_dealers(chart,player)
		_draw_taxi_pickup(chart)
		_draw_remains(chart)
		_draw_quests(chart)
	if transit_mode:
		_text(Vector2(17,size.y-5),"Karte ziehen und zoomen  ·  Haltestelle anklicken oder Ziel mit Rechtsklick setzen",12,Ink)
	elif expanded:
		for site in Roads.SITES.values():
			_marker(chart, site.get_center(), Color("#9cb5b6"), "")
		for id in world.crime.robbed_until:
			var abandoned := world.city.get_node_or_null(NodePath(id)) as Node3D
			if abandoned and not abandoned.get_meta("private_property",false) and world.crime.remaining(abandoned)>0.0:
				_marker(chart,_xz(abandoned.global_position),Color("#a3a8a6"),"")
		_text(Vector2(24,size.y-16),"%s Schließen  ·  Rechtsklick Marker  ·  Mausrad Zoom  ·  %s Beute" % [Bindings.display_name(&"world_map"),Bindings.display_name(&"property_info")],13,Ink)
		var building := pointed_property()
		if building:
			var status: String = world.crime.timer_text(building) if world.crime.remaining(building)>0.0 else "%.1f / 10" % building.profile.difficulty
			var owner: Dictionary = world.property_owners.get(str(building.name),{})
			if not owner.is_empty():
				status = "Eigentum von "+str(owner.name)
			_text(Vector2(24,55),"%s  ·  %s" % [owner.get("title",building.profile.title),status],14,owner.get("color",Accent))
		if _has_legend(chart):
			_draw_legend(chart)
	if player != null:
		var forward := Vector3.FORWARD.rotated(Vector3.UP, player.facing_heading())
		_marker(chart, _xz(_spot(player)), Accent, "Du" if expanded else "", _xz(forward))
	var bar_m := 500.0 if _span > 1300.0 else 100.0 if expanded else 50.0
	var pixels := chart.size.x * bar_m / _span
	var start := chart.end - Vector2(13.0 + pixels, 12.0)
	_overlay.draw_line(start, start + Vector2(pixels, 0), MAP_INK, 2.0)
	_text(start - Vector2(0, 5), "%d m" % roundi(bar_m), 10, MAP_INK)


func _build_footprints() -> void:
	var buildings := get_tree().get_nodes_in_group("county_property")
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.use_colors = true
	batch.mesh = mesh
	var layout: Script = world.get_node("Landscape").heist_layout
	var old_town: Array = world.city.infill.houses if world.city.infill else []
	var first_old: int = buildings.size()+(2 if layout else 0)
	batch.instance_count = first_old+old_town.size()
	for i in old_town.size():
		var house: Array = old_town[i]
		var turn := Transform2D(-float(house[4]),Vector2(float(house[0]),float(house[1])))
		turn.x *= float(house[2])
		turn.y *= float(house[3])
		batch.set_instance_transform_2d(first_old+i,turn)
		batch.set_instance_color(first_old+i,Color("#a9a08c"))
	for i in buildings.size():
		var site := buildings[i] as Node3D
		var dimensions: Vector2 = site.footprint
		batch.set_instance_transform_2d(i,Transform2D(_xz(site.global_basis.x) * dimensions.x,_xz(site.global_basis.z) * dimensions.y,_xz(site.global_position)))
		batch.set_instance_color(i,FOOTPRINT_COLORS.get(site.get_meta("kind",""),Color("#96a582")))
	if layout:
		for i in 2:
			var rect: Rect2 = layout.BUILDING if i==0 else layout.TOWER
			var index := buildings.size()+i
			batch.set_instance_transform_2d(index,Transform2D(Vector2.RIGHT*rect.size.x,Vector2.DOWN*rect.size.y,rect.get_center()))
			batch.set_instance_color(index,Color("#9a8668") if i==0 else Color("#675a4b"))
	_footprints.multimesh = batch


func _draw_bridge(chart: Rect2) -> void:
	var scale_factor := chart.size.x / _span
	var span: Rect2 = Roads.CENTRAL
	var deck := Rect2(chart.get_center() + (span.position - _center) * scale_factor, span.size * scale_factor)
	deck = deck.intersection(chart)
	if not deck.has_area():
		return
	deck.size.y = maxf(2.0,deck.size.y)
	_overlay.draw_rect(deck,Color("#80888d"))
	if deck.size.y >= 5.0:
		_overlay.draw_rect(deck,Color("#536067"),false,1.0)


func _draw_network() -> void:
	if delivery_mode or estates_mode or taxi_mode:
		return
	if not expanded or _chart.size.x<32:
		return
	var unit := _chart.size.x/_span
	var origin := _chart.size*0.5
	for line in world.transit.lines:
		if _span>1750 and line.kind in ["bus","tram"] and not line.code.begins_with("R"):
			continue
		var pen := PackedVector2Array()
		var tint: Color = Color(line.car.map_color,0.65)
		if line.kind in ["regional","express"]:
			var ground := PackedVector2Array()
			var tunnel := PackedVector2Array()
			for i in range(3,line.route.size()/2,3):
				var a: Dictionary = line.route[i-3]
				var b: Dictionary = line.route[i]
				var from: Vector2 = origin+(a.at-_center)*unit
				var to: Vector2 = origin+(b.at-_center)*unit
				if b.height< -2.0:
					var direction := from.direction_to(to)
					var count := ceili(from.distance_to(to)/8.0)
					for j in count:
						tunnel.append(from+direction*float(j)*8.0)
						tunnel.append(from.move_toward(to,float(j)*8.0+4.4))
				else:
					ground.append(from)
					ground.append(to)
			if not ground.is_empty():
				_network.draw_multiline(ground,tint,2.1,true)
			if not tunnel.is_empty():
				_network.draw_multiline(tunnel,tint,1.8,true)
		else:
			for i in range(0,line.route.size()/(2 if line.tram else 1),4):
				var point: Vector2 = line.route[i].at
				pen.append(origin+(point-_center)*unit)
			if pen.size()>1:
				_network.draw_polyline(pen,tint,1.9 if line.tram else 1.15,true)

	for service in world.transit.station.services:
		var portal: Vector2 = origin+(service.portal-_center)*unit
		_network.draw_circle(portal,3.8,Color("#4b5357"),true,-1,true)
	var local_chart := Rect2(Vector2.ZERO,_chart.size)
	_draw_transit_stops(_network,local_chart)
	if transit_mode and not _transit_guide.is_empty():
		_draw_itinerary(local_chart)


func configure_delivery() -> void:
	configure_transit()
	delivery_mode = true


func update_delivery(status: Dictionary) -> void:
	delivery = status
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _draw_delivery(chart: Rect2) -> void:
	if delivery.is_empty() or not delivery.at.is_finite():
		return
	var unit := chart.size.x/_span
	var center := chart.get_center()
	var route: PackedVector2Array = delivery.path
	var tint := Color("#22746c")
	for i in range(1,route.size()):
		var first := center+(route[i-1]-_center)*unit
		var second := center+(route[i]-_center)*unit
		if chart.has_point(first) or chart.has_point(second):
			_overlay.draw_line(first.clamp(chart.position,chart.end),second.clamp(chart.position,chart.end),tint,2.4,true)
	var point: Vector2 = center+(delivery.at-_center)*unit
	if chart.grow(-10.0).has_point(point):
		_overlay.draw_circle(point,10.0,PANEL_COLOR)
		Pins.draw(_overlay,point,"delivery",Color("#7ce0c7"))


func configure_taxi() -> void:
	configure_transit()
	taxi_mode = true


func configure_estates() -> void:
	configure_transit()
	estates_mode = true
	_span = 3900.0


func _estate_point(chart: Rect2, site: Node3D) -> Vector2:
	return chart.get_center()+(_xz(site.global_position)-_center)*chart.size.x/_span


func _draw_estates(chart: Rect2) -> void:
	for key: String in world.city.estate_listings:
		if world.property_owners.has(key) and not world.furniture.can_order(multiplayer.get_unique_id(),key):
			continue
		var site: Node3D = world.city.estate_listings[key]
		var point := _estate_point(chart,site)
		if chart.grow(-10.0).has_point(point):
			var color := Accent if key == selected_estate else Color("#f0ba63") if world.property_owners.has(key) else Color("#ce99ed") if site.has_meta("stash_tier") else Color("#81e2bd")
			_overlay.draw_circle(point,9.0,PANEL_COLOR)
			Pins.draw(_overlay,point,"owned_home",color)


func _pick_estate(at: Vector2) -> void:
	var nearest := ""
	var distance := 13.0 * 13.0
	for key: String in world.city.estate_listings:
		if world.property_owners.has(key) and not world.furniture.can_order(multiplayer.get_unique_id(),key):
			continue
		var point := _estate_point(_chart,world.city.estate_listings[key])
		var next := point.distance_squared_to(at)
		if _chart.grow(-10.0).has_point(point) and next < distance:
			distance = next
			nearest = key
	if not nearest.is_empty():
		estate_picked.emit(nearest)


func configure_transit() -> void:
	transit_mode = true
	expanded = true
	show_county_view = true
	_span = 1480.0


## Wo der Spieler auf der Karte steht. In der Kellerbar (eigene Zelle abseits der Karte) zeigt die
## Karte den Bareingang an der Straße.
func _spot(player: Node3D) -> Vector3:
	var bar: Node = world.get("bar")
	if bar and bar.contains(player.global_position) and bar.get("outside") is Vector3:
		return bar.outside
	if world.get("undercity") and world.undercity.contains(player.global_position):
		return world.undercity._entry
	if world.get("canals") and world.canals.contains(player.global_position):
		return world.canals.surface(player)
	if world.get("secret") and world.secret.contains(player.global_position):
		return world.secret.door
	return world.vents.whereabouts(player) if world.get("vents") else player.global_position


func center_on_player() -> void:
	var player := _local_player()
	if player:
		_center = _xz(_spot(player))
		_limit_center()
		_network_dirty = true


func show_itinerary(guide: Dictionary) -> void:
	_transit_guide = guide
	_network_dirty = true


func _draw_itinerary(chart: Rect2) -> void:
	var scale_factor := chart.size.x/_span
	var origin := chart.get_center()
	for section in _transit_guide.paths:
		var points := PackedVector2Array()
		for position: Vector2 in section.points:
			points.append(origin+(position-_center)*scale_factor)
		for index in range(1,points.size()):
			var from := points[index-1]
			var to := points[index]
			if not chart.has_point(from) and not chart.has_point(to):
				continue
			from = from.clamp(chart.position,chart.end)
			to = to.clamp(chart.position,chart.end)
			if section.walk:
				_network.draw_dashed_line(from,to,Color("#344955"),2.9,5.0,true,true)
			else:
				_network.draw_line(from,to,Color("#f1f8f3"),5.9,true)
				_network.draw_line(from,to,section.color,3.7,true)
	var goal: Vector2 = origin+(_transit_guide.goal-_center)*scale_factor
	var board: Vector2 = origin+(_transit_guide.board-_center)*scale_factor
	if chart.grow(-8.0).has_point(board):
		_network.draw_arc(board,8.0,0,TAU,24,Color("#287342"),2.0,true)
	if chart.grow(-8.0).has_point(goal):
		_network.draw_arc(goal,8.0,0,TAU,24,Color("#a73343"),2.7,true)



func _draw_transit_stops(canvas: CanvasItem,chart: Rect2) -> void:
	var scale_factor := chart.size.x / _span
	var bounds := chart.grow(-8.0)
	var occupied := {}
	for location: Vector2 in world.transit.map_stops:
		var point := chart.get_center() + (location - _center) * scale_factor
		var cell := Vector2i((point / (24.0 if _span>1250.0 else 17.0)).floor())
		if bounds.has_point(point) and not occupied.has(cell):
			occupied[cell] = true
			var side := 13.0 if expanded else 10.0
			canvas.draw_texture_rect(_stop_texture,Rect2(point-Vector2.ONE*side*0.5,Vector2.ONE*side),false)



static func _make_stop_texture() -> ImageTexture:
	var image := Image.create(18,18,false,Image.FORMAT_RGBA8)
	var green := Color("#277646")
	var yellow := Color("#f4dd52")
	for row in 18:
		for col in 18:
			var distance := Vector2(col,row).distance_to(Vector2(8.5,8.5))
			if distance>8.3:
				continue
			var h := (col in [5,6,11,12] and row>=4 and row<=13) or (row in [8,9] and col>=5 and col<=12)
			image.set_pixel(col,row,green if h or distance>6.7 else yellow)
	return ImageTexture.create_from_image(image)


func _update_vehicle_icons(chart: Rect2) -> void:
	var scale_factor := chart.size.x / _span
	var center := chart.size * 0.5
	var bounds := Rect2(Vector2.ZERO,chart.size).grow(-8.0)
	var occupied := {}
	_vehicle_batches.clear()
	_vehicle_colors.clear()
	if bounds.size.x<=0.0 or bounds.size.y<=0.0:
		return
	# Emergency and transit markers are inserted before optional parked vehicles.
	for vehicle in _vehicles:
		if not is_instance_valid(vehicle) or not vehicle.is_inside_tree() or vehicle.is_queued_for_deletion() or vehicle is MapVehicle and vehicle.despawned:
			continue
		var point := center + (_xz(vehicle.global_position)-_center) * scale_factor
		if not bounds.has_point(point):
			continue
		var color := Color("#6a85ae")
		var length := clampf(2.4 * scale_factor,3.8,7.0)
		var width := clampf(0.98 * scale_factor,2.0,3.5)
		var helicopter := vehicle.is_in_group("player_helicopter") or not vehicle is MapVehicle
		var priority := helicopter
		if vehicle is MapVehicle:
			color = vehicle.body_color.lightened(0.24)
			if vehicle is MapSedan and vehicle.emergency!="" and vehicle.response_model!="undercover":
				priority = true
				if vehicle.emergency=="medical":
					color = Color("#d04e55")
				else:
					match vehicle.response_model:
						"swat": color = Color("#484b62")
						"military": color = Color("#647c43")
						_: color = Color("#3564bb")
			elif vehicle.get_meta("commuter",false):
				color = Color("#b8653c")
			if vehicle.wrecked:
				color = Color("#784e40")
		else:
			priority = true
		var direction := _xz(-vehicle.global_basis.z)
		_batch_icon(point,direction,length,width,color,occupied,priority)
		if helicopter:
			_batch_icon(point,direction.orthogonal(),5.8,0.82,MAP_INK,occupied,true)
	for line in world.transit.lines:
		var point: Vector2 = center+(line.display-_center)*scale_factor
		if bounds.has_point(point):
			var heading := _xz(Vector3.FORWARD.rotated(Vector3.UP,line.display_yaw))
			_batch_icon(point,heading,clampf(line.car.length_m*0.5*scale_factor,5.0,10.0),2.8,line.car.map_color,occupied,true)
	var batch := _vehicle_icons.multimesh
	batch.visible_instance_count = _vehicle_batches.size()
	for i in _vehicle_batches.size():
		batch.set_instance_transform_2d(i,_vehicle_batches[i])
		batch.set_instance_color(i,_vehicle_colors[i])


func _batch_icon(point: Vector2, heading: Vector2, length: float, width: float, color: Color, occupied: Dictionary, priority: bool) -> void:
	if _vehicle_batches.size() >= MAX_ICONS:
		return
	var cell := Vector2i((point / 9.0).floor())
	if not priority and occupied.has(cell):
		return
	occupied[cell] = true
	var forward := heading.normalized() if not heading.is_zero_approx() else Vector2.UP
	_vehicle_batches.append(Transform2D(forward.orthogonal()*width,-forward*length,point))
	_vehicle_colors.append(color)


static func _vehicle_texture() -> ImageTexture:
	var image := Image.create(12,20,false,Image.FORMAT_RGBA8)
	for y in range(1,19):
		var inset := 2 if y in [1,2,18] else 1
		for x in range(inset,12-inset):
			var shade := 0.37 if x in [inset,11-inset] or y in [1,18] else 0.75 if y in [5,6,13] else 1.0
			image.set_pixel(x,y,Color(shade,shade,shade,1.0))
	return ImageTexture.create_from_image(image)


func _draw_route(chart: Rect2) -> void:
	var track: PackedVector3Array = world.races.own_track()
	for i in track.size():
		var from: Vector2 = chart.get_center()+(_xz(track[i])-_center)*chart.size.x/_span
		var to: Vector2 = chart.get_center()+(_xz(track[(i+1)%track.size()])-_center)*chart.size.x/_span
		if chart.has_point(from) and chart.has_point(to):
			_overlay.draw_line(from,to,Color("#ff3f9a"),3.4,true)
	var nav: Node3D = world.waypoints
	if not nav.marker.is_finite():
		return
	var color := Color("#ffd23e") if nav.quest else Color("#61dbf1")
	var scale_factor := chart.size.x/_span
	var previous: Vector2 = chart.get_center()+(nav.position_xz-_center)*scale_factor
	for index in range(nav.step,nav.route.size()):
		var point: Vector2 = chart.get_center()+(nav.route[index].at-_center)*scale_factor
		if previous.is_finite() and (chart.has_point(point) or chart.has_point(previous)):
			_overlay.draw_line(previous.clamp(chart.position,chart.end),point.clamp(chart.position,chart.end),Color("#4a3a08") if nav.quest else Color("#163747"),5,true)
			_overlay.draw_line(previous.clamp(chart.position,chart.end),point.clamp(chart.position,chart.end),color,2.4,true)
		previous = point
	var pin: Vector2 = chart.get_center()+(nav.marker-_center)*scale_factor
	if previous.is_finite() and (chart.has_point(previous) or chart.has_point(pin)):
		_overlay.draw_dashed_line(previous.clamp(chart.position,chart.end),pin.clamp(chart.position,chart.end),color,2.0,4.0)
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
		_draw_vents(chart,site)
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
		var spot := _spot(player)
		var location: Vector3 = site.to_local(spot)
		var in_annex := _floor==0 and annex.has_point(_xz(location)) and location.y<2.8
		if not in_annex and (not site.pursuit_contains(spot) or site.floor_for(spot-Vector3.UP*0.68)!=_floor):
			continue
		var point := _plan_point(chart,location)
		var ratio := _plan_scale(chart)
		var width: float = maxf(2.0,2.0*player.collider.shape.radius*ratio)
		var icon := Rect2(point-Vector2.ONE*width/2,Vector2.ONE*width)
		var is_local: bool = player == _local_player()
		if is_local:
			_overlay.draw_rect(icon.grow(2.0),PANEL_COLOR)
		_overlay.draw_rect(icon,Accent if is_local else Ally)
	var label := "EG" if _floor==0 else "%d. OG" % _floor
	_text(chart.position+Vector2(8,16),label,13,Ink)
	if expanded:
		_text(Vector2(24,31),site.profile.title,23,Ink)
		var owner: Dictionary = world.property_owners.get(str(site.name),{})
		if not owner.is_empty():
			_text(Vector2(24,54),str(owner.get("title",site.profile.title))+" · "+str(owner.name),13,owner.get("color",Accent))
		_text(Vector2(24,size.y-16),"[%s] Stadtkarte" % Bindings.display_name(&"coop_menu"),13,Ink)


## Lüftung: die Einstiege immer, die Gänge nur, solange man selbst drinsteckt.
func _draw_vents(chart: Rect2, site: Node3D) -> void:
	if not VentPlan.has(site):
		return
	var player := _local_player()
	var crawling: bool = player!=null and world.vents.site_at(player.global_position)==site
	if not crawling:
		for spot in VentPlan.spots(site,_floor):
			if spot.low:
				_overlay.draw_rect(Rect2(_plan_point(chart,Vector3(spot.at.x,0,spot.at.y))-Vector2(2.5,2.5),Vector2(5,5)),Color("#7ee787"))
		return
	var plan: Dictionary = VentPlan.level(site,_floor)
	var wide := maxf(3.0,VentPlan.WIDE*_plan_scale(chart))
	var at := func(node: Vector2i) -> Vector2:
		var flat: Vector2 = VentPlan.place(site,node)
		return _plan_point(chart,Vector3(flat.x,0,flat.y))
	var pipes := Color("#4fd8f0",0.80)
	for key: Vector4i in plan.edges:
		_overlay.draw_line(at.call(Vector2i(key.x,key.y)),at.call(Vector2i(key.z,key.w)),pipes,wide)
	for node: Vector2i in plan.nodes:
		_overlay.draw_rect(Rect2(at.call(node)-Vector2.ONE*wide*0.5,Vector2.ONE*wide),pipes)
	for flight in [plan.up,plan.down]:
		if not flight.is_empty():
			_overlay.draw_line(at.call(flight.foot),at.call(flight.top),Color("#a06bff"),wide*0.8)
			_overlay.draw_circle(at.call(flight.foot if flight==plan.up else flight.top),wide*0.55,Color("#a06bff"))
	for grill in plan.grills:
		_overlay.draw_rect(Rect2(at.call(grill.node)-Vector2(4,4),Vector2(8,8)),Color("#7ee787") if grill.spot.low else Color("#ff86cf"))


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
			var color := Color("#dc6a60") if edge.get("secure",false) else Accent
			_overlay.draw_line(a,b,color,1.9)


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
		if edge.kind in ["door","security_glass"]:
			_overlay.draw_line(from,from.lerp(target,0.31),color,1.5)
			_overlay.draw_line(from.lerp(target,0.69),target,color,1.5)
			if edge.kind=="security_glass":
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


## Zivilstreifen verrät die Karte nicht, weder den Wagen noch die Leute darin.
static func hidden_police(body: Variant) -> bool:
	if not is_instance_valid(body):
		return false
	var car: Variant = body.get("seated_car") if "seated_car" in body and is_instance_valid(body.get("seated_car")) else body
	return str(car.get("response_model"))=="undercover" or body.has_meta("undercover")


func _draw_security(chart: Rect2) -> void:
	var heist: bool = _interior!=null or world.crime.masked(multiplayer.get_unique_id())
	for source in world.security.vision_sources:
		if heist and not source.seen:
			continue
		if hidden_police(source.get("body")):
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
		if _interior and source.kind in ["civilian","guest"]:
			_overlay.draw_circle(position,3.0,Color("#ebb686"))
		if police:
			_overlay.draw_circle(position,6.0,PANEL_COLOR)
			Pins.draw(_overlay,position,"police",Color("#91baff"),0.72)
			if source.kind=="patrol":
				_overlay.draw_arc(position,6.0,0,TAU,12,Color("#91baff"),1.0)


func _draw_owned_homes(chart: Rect2) -> void:
	for key in world.property_owners:
		var site := world.city.get_node_or_null(NodePath(key)) as Node3D
		if not site:
			continue
		var at := chart.get_center()+(_xz(site.global_position)-_center)*chart.size.x/_span
		if not chart.grow(-10).has_point(at):
			continue
		var owner: Dictionary = world.property_owners[key]
		var color: Color = owner.get("color",Accent)
		_overlay.draw_circle(at,10.0,PANEL_COLOR)
		Pins.draw(_overlay,at,"owned_home",color,1.15)
		_pins.append(at)
		if expanded and at.distance_to(get_local_mouse_position())<12.0:
			_text(at+Vector2(13,0),str(owner.get("title",site.profile.title))+" · "+str(owner.name),13,Ink)


## Wo auf der Karte schon ein Logo sitzt; Auftragszeichen weichen dorthin aus, wo frei ist.
var _pins := PackedVector2Array()


func _beside_pins(at: Vector2, frame: Rect2) -> Vector2:
	for ring in [0.0,17.0,24.0,32.0]:
		for step in (1 if ring==0.0 else 8):
			var spot: Vector2 = at+Vector2.from_angle(-PI*0.25+step*PI*0.25)*ring
			if frame.has_point(spot) and not Array(_pins).any(func(pin): return pin.distance_to(spot)<16.5):
				if ring>0.0:
					_overlay.draw_line(at,spot,Color("#ffd23e"),1.2,true)
				_pins.append(spot)
				return spot
	return at+Vector2(0,-17)


func _draw_landmarks(chart: Rect2) -> void:
	var hover := ""
	var cursor := get_local_mouse_position()
	# Keep the first category in each screen cell. Police and other services have priority.
	var kinds := POIS.keys()
	var used := {}
	var frame := chart.grow(-10)
	for kind in kinds:
		if _span > 850 and kind in ["cafe","market","garage"]:
			continue
		var style: Array = POIS[kind]
		for location: Vector2 in _poi_locations(kind):
			var point := chart.get_center() + (location-_center)*chart.size.x/_span
			var block := Vector2i((point/19.0).floor())
			if not frame.has_point(point) or used.has(block):
				continue
			used[block] = true
			_overlay.draw_circle(point,7.5,PANEL_COLOR)
			_overlay.draw_arc(point,7.5,0,TAU,24,style[2],1.2,true)
			Pins.draw(_overlay,point,kind,style[2])
			_pins.append(point)
			if expanded and point.distance_to(cursor)<10:
				hover = style[0]
	if not hover.is_empty():
		var pos := cursor.clamp(chart.position+Vector2(4,24),chart.end-Vector2(88,4))
		_overlay.draw_rect(Rect2(pos+Vector2(5,-23),Vector2(82,20)),PANEL_COLOR)
		_text(pos+Vector2(10,-8),hover,12,Ink)


func _shady_dealer_positions(player: Node3D) -> PackedVector3Array:
	var positions := PackedVector3Array()
	if not player:
		return positions
	var origin := _xz(_spot(player))
	for vendor in world.market.shady_dealers.values():
		var at: Vector3 = vendor.actor.global_position
		if not vendor.hours_open or origin.distance_squared_to(_xz(at))>DEALER_MARKER_RANGE*DEALER_MARKER_RANGE:
			continue
		if _interior:
			var local: Vector3 = _interior.to_local(at)
			if not _interior.inside_footprint(at) or local.y<0.0 or local.y>=_interior.ground_height+_interior.storeys*_interior.STOREY or _interior.floor_for(at)!=_floor:
				continue
		positions.append(at)
	return positions


func _draw_shady_dealers(chart: Rect2, player: Node3D) -> void:
	var purple := Color("#ce86f4")
	for at in _shady_dealer_positions(player):
		if _interior:
			var point := _plan_point(chart,_interior.to_local(at))
			if chart.grow(-5.0).has_point(point):
				_overlay.draw_circle(point,4.0,PANEL_COLOR)
				_overlay.draw_circle(point,2.5,purple)
		else:
			_marker(chart,_xz(at),purple,"")


## Letzter Tod: weiß, solange noch etwas daliegt, rot, wenn die Polizei alles hat. Auf der kleinen Karte bleibt
## der Totenkopf am Rand stehen und zeigt so die Richtung.
func _draw_remains(chart: Rect2) -> void:
	var remains: Node3D = world.remains
	if not remains or remains.state==0:
		return
	if _interior:
		if _interior.inside_footprint(remains.at) and _interior.floor_for(remains.at)==_floor:
			Remains.draw_skull(_overlay,_plan_point(chart,_interior.to_local(remains.at)),remains.tint(),0.9)
		return
	# Liegt es unter der Erde, zeigt die Karte den Eingang dorthin.
	var door: Vector3 = world.under_guide.entrance(remains.at)
	var point := chart.get_center()+(_xz(door)-_center)*chart.size.x/_span
	var inset := chart.grow(-13.0)
	if expanded and not inset.has_point(point):
		return
	point = point.clamp(inset.position,inset.end)
	Remains.draw_skull(_overlay,point,remains.tint(),1.25 if expanded else 1.0)
	if expanded and point.distance_to(get_local_mouse_position())<14.0:
		_text(point+Vector2(13,4),remains.caption(),13,remains.tint())


func _draw_taxi_pickup(chart: Rect2) -> void:
	var peer := multiplayer.get_unique_id()
	var pickup: Dictionary = world.taxi.pickup_on_map(peer)
	if pickup.is_empty():
		var dropoff: Vector3 = world.taxi.dropoff_on_map(peer)
		if dropoff.is_finite():
			_marker(chart,_xz(dropoff),Color("#ffe071"),"Taxi-Ziel")
		return
	var inset := chart.grow(-13.0)
	var scale_factor := chart.size.x / _span
	var center := chart.get_center()
	var yellow := Color("#ffe071")
	var live := center + (_xz(pickup.car)-_center)*scale_factor
	var pin := live.clamp(inset.position,inset.end)
	_overlay.draw_circle(pin,8.5,PANEL_COLOR)
	_overlay.draw_circle(pin,6.6,yellow)
	_overlay.draw_string(ThemeDB.fallback_font,pin+Vector2(-3.1,3.6),"T",HORIZONTAL_ALIGNMENT_LEFT,-1,10,PANEL_COLOR)


func _marker(chart: Rect2, position_m: Vector2, color: Color, label: String, forward := Vector2.ZERO) -> void:
	var point := chart.get_center() + (position_m - _center) * chart.size.x / _span
	if not chart.grow(-8.0).has_point(point):
		return
	if forward.is_zero_approx():
		_overlay.draw_circle(point, 5, PANEL_COLOR)
		_overlay.draw_circle(point, 3, color)
	else:
		var flank := forward.orthogonal()
		var arrow := PackedVector2Array([point + forward * 9.0,
			point - forward * 5.0 + flank * 5.0, point - forward * 2.0, point - forward * 5.0 - flank * 5.0])
		var outline := arrow.duplicate()
		outline.append(arrow[0])
		_overlay.draw_polyline(outline,PANEL_COLOR,4.0,true)
		_overlay.draw_colored_polygon(arrow,color)
	if not label.is_empty() and point.x < chart.end.x - 75.0 and point.y > chart.position.y + 24.0:
		_text(point + Vector2(8, -8), label, 12, color)


func _text(at: Vector2, caption: String, font_size: int, color: Color) -> void:
	_overlay.draw_string(ThemeDB.fallback_font, at + Vector2.ONE, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PANEL_COLOR)
	_overlay.draw_string(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _has_legend(chart: Rect2) -> bool:
	return expanded and not estates_mode and not taxi_mode and not is_instance_valid(_interior) and size.x-chart.end.x>146.0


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
			if row==4:
				Remains.draw_skull(_overlay,at-Vector2(0,4),world.remains.tint() if world.remains.state!=0 else Color("#7d8a8a"),0.8)
			else:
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
		3: return FIELD.RANGE_CENTER
		4: return _xz(world.remains.at) if world.remains.state!=0 else Vector2.INF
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
		if estates_mode and event.button_index == MOUSE_BUTTON_RIGHT:
			return
		if not transit_mode and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			for i in VIEW_NAMES.size():
				if _tab(i).has_point(event.position):
					show_view(i)
					accept_event()
					return
		if view==View.CANALS and not transit_mode:
			_canal_input(event)
			accept_event()
			return
		if view in [View.BAR,View.UNDER] and not transit_mode:
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var chart := _square()
			if view==View.GANGS and not transit_mode:
				if event.pressed:
					_gang_drag = event.position
				elif _gang_drag.is_finite() and _gang_drag.distance_to(event.position)<5.0 and _chart.has_point(event.position):
					_pick_area(event.position)
			if event.pressed and view==View.COUNTY and _has_legend(chart):
				var legend := _legend_rect(chart)
				if legend.has_point(event.position):
					_focus_legend_row(floori((event.position.y-legend.position.y)/LEGEND_ROW_HEIGHT),chart)
					accept_event()
					return
			if event.pressed and _chart.has_point(event.position):
				_pressed_at = event.position
			elif transit_mode and _pressed_at.is_finite() and _pressed_at.distance_squared_to(event.position)<25.0 and _chart.has_point(event.position):
				if estates_mode:
					_pick_estate(event.position)
				elif taxi_mode:
					destination_picked.emit(_world_at(event.position))
				else:
					var at := _world_at(event.position)
					var stop: Dictionary = world.transit.nearest_stop(at,12.0*_span/_chart.size.x)
					if not stop.is_empty():
						destination_picked.emit(stop.at)
			if not event.pressed:
				_pressed_at = Vector2.INF
			_panning = event.pressed and _chart.has_point(event.position)
		elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and _square().has_point(event.position):
			var point: Vector2 = _center+(event.position-_square().get_center())*_span/_square().size.x
			if transit_mode:
				if not _transit_guide.is_empty() and _transit_guide.goal.distance_squared_to(point)<pow(13.0*_span/_chart.size.x,2):
					destination_cleared.emit()
				else:
					destination_picked.emit(point)
			elif world.waypoints.marker.is_finite() and world.waypoints.marker.distance_squared_to(point)<pow(13.0*_span/_square().size.x,2):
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
	elif event is InputEventMouseMotion and _panning and view==View.CANALS and not transit_mode:
		_canal_input(event)
		accept_event()
	elif event is InputEventMouseMotion and _panning:
		if _pressed_at.is_finite() and event.position.distance_squared_to(_pressed_at)>25.0:
			_pressed_at = Vector2.INF
		_center -= event.relative * _span / _square().size.x
		_limit_center()
		accept_event()



## Tabulator: Gebäude, in dem man steht, dann Landkreis, Bar und Banden, dann von vorn.
func next_view() -> void:
	if is_instance_valid(_interior):
		show_view(View.COUNTY)
		return
	if view==View.size()-1:
		view = View.COUNTY
		show_county_view = false
		_interior_scan = 0.0
		return
	show_view(view+1)


func show_view(next: int) -> void:
	view = next as View
	_panning = false
	if view==View.CANALS:
		_canal_open(_local_player())
	if _gang_panel:
		_gang_panel.hide()
	if view==View.GANGS and _span>2200.0:
		_span = 2200.0
		_center = Vector2.ZERO
		_last_shader_span = -1.0
	show_county_view = true
	_interior_scan = 0.0
	_render_tick = 0.0
	_network_dirty = true
	_overlay.queue_redraw()


func _tab(index: int) -> Rect2:
	var wide := minf(150.0,(_chart.size.x-30.0)/VIEW_NAMES.size())
	return Rect2(_chart.position+Vector2(index*(wide+6.0),-34),Vector2(wide,27))


func _draw_tabs(_chart_area: Rect2) -> void:
	for i in VIEW_NAMES.size():
		var tab := _tab(i)
		_overlay.draw_rect(tab,Color("#2b4a4d") if i==view else Color("#1b2a2e"))
		_overlay.draw_rect(tab,Accent if i==view else Color("#526668"),false,1.4)
		_overlay.draw_string(ThemeDB.fallback_font,tab.position+Vector2(0,19),VIEW_NAMES[i],HORIZONTAL_ALIGNMENT_CENTER,tab.size.x,14,Ink if i==view else Color("#9db0ae"))


## Rundes Zeichen: ? für neue Aufträge, ! für laufende.
func _sign(at: Vector2, text: String, big := false) -> void:
	var yellow := Color("#ffd23e")
	var radius := 11.0 if big else 6.6 if text=="?" and _span>850.0 else 8.5
	_overlay.draw_circle(at,radius+1.6,Color("#17130a"))
	_overlay.draw_circle(at,radius,yellow if text=="!" else Color("#2a2410"))
	_overlay.draw_arc(at,radius,0,TAU,24,yellow,1.6,true)
	_overlay.draw_string(ThemeDB.fallback_font,at+Vector2(-radius,5.0 if not big else 6.0),text,HORIZONTAL_ALIGNMENT_CENTER,radius*2.0,14 if not big else 18,Color("#17130a") if text=="!" else yellow)


## Blauer Stern: Ereignis der offenen Welt
func _star(at: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at+Vector2.from_angle(-PI*0.5+i*PI/5.0)*(10.0 if i%2==0 else 4.4))
	_overlay.draw_circle(at,11.5,Color("#0d1a22"))
	_overlay.draw_colored_polygon(points,Color("#7fd4ff"))


func _draw_quests(chart: Rect2) -> void:
	var quests: Node3D = world.quests
	var book: RefCounted = quests.bonds()
	var cursor := get_local_mouse_position()
	var caption := ""
	if expanded and book:
		var used := {}
		for id: String in book.met:
			if not quests.has_offer(id):
				continue
			var place: Vector2 = quests.whereabouts(id)
			if not place.is_finite():
				continue
			var at := chart.get_center()+(place-_center)*chart.size.x/_span
			if not chart.grow(-10).has_point(at):
				continue
			# Mehrere Leute am selben Ort teilen sich ein Zeichen.
			var same: Variant = null
			for spot: Vector2 in used.keys():
				if used[spot].at.distance_to(at)<9.0:
					same = spot
			if same==null:
				same = _beside_pins(at,chart.grow(-10))
				used[same] = {"at":at,"names":[]}
				_sign(same,"?")
			used[same].names.append(quests.person(id).name)
			if same.distance_to(cursor)<12.0:
				caption = ", ".join(used[same].names)
	if expanded and world.undercity._entry.is_finite():
		var stairs := chart.get_center()+(Vector2(world.undercity._entry.x,world.undercity._entry.z)-_center)*chart.size.x/_span
		if chart.grow(-10).has_point(stairs):
			_overlay.draw_rect(Rect2(stairs-Vector2(8,8),Vector2(16,16)),Color("#17130a"))
			_overlay.draw_rect(Rect2(stairs-Vector2(7,7),Vector2(14,14)),Color("#8fd46a") if world.world_xp.unlocked("Unterstadt") else Color("#6d7473"))
			_overlay.draw_string(ThemeDB.fallback_font,stairs+Vector2(-7,5),"U",HORIZONTAL_ALIGNMENT_CENTER,14.0,13,Color("#17130a"))
			if stairs.distance_to(cursor)<12.0:
				caption = "Unterstadt" if world.world_xp.unlocked("Unterstadt") else "Unterstadt · öffnet mit Weltstufe 1"
	for event in world.events.active.values():
		if event.phase=="over":
			continue
		var at := chart.get_center()+(Vector2(event.x,event.z)-_center)*chart.size.x/_span
		if not chart.grow(-10).has_point(at):
			continue
		_star(at)
		if expanded and at.distance_to(cursor)<13.0:
			caption = "Ereignis: %s" % world.events.KINDS[event.type][0]
	for id: String in quests.active:
		var quest: Dictionary = quests.active[id]
		var goal: Vector2 = quests.whereabouts(id) if quest.ready else Vector2(quest.x,quest.z)
		if not goal.is_finite():
			continue
		var at := chart.get_center()+(goal-_center)*chart.size.x/_span
		var inset := chart.grow(-13.0)
		if not inset.has_point(at) and (expanded or id!=quests.tracked):
			continue
		at = at.clamp(inset.position,inset.end)
		at = _beside_pins(at,inset.grow(1.0))
		_sign(at,"!",id==quests.tracked)
		if expanded and at.distance_to(cursor)<13.0:
			caption = "%s · %s" % [quest.title,quests.state_text(quest)]
	if not caption.is_empty():
		var wide := ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+12.0
		var pos := cursor.clamp(chart.position+Vector2(4,30),chart.end-Vector2(wide+8.0,4))
		_overlay.draw_rect(Rect2(pos+Vector2(6,-26),Vector2(wide,21)),PANEL_COLOR)
		_text(pos+Vector2(12,-11),caption,13,Ink)


var _gang_panel: PanelContainer
var _gang_drag := Vector2.INF


## Wem gehört was: farbige Viertel, ein Klick zeigt den Boss.
func _draw_gangs(chart: Rect2) -> void:
	var gangs: Node3D = world.gangs
	_overlay.draw_rect(chart,Color("#6a7c7c"),false,1.0)
	if gangs.areas.is_empty():
		return
	var ratio := chart.size.x/_span
	var edge: float = gangs.CELL*ratio
	var hover := -1
	var cursor := get_local_mouse_position()
	if chart.has_point(cursor):
		hover = gangs.cells.get(Vector2i((_world_at(cursor)/gangs.CELL).floor()),-1)
	for cell: Vector2i in gangs.cells:
		var index: int = gangs.cells[cell]
		var area: Dictionary = gangs.areas[index]
		var at: Vector2 = chart.get_center()+(Vector2(cell)*float(gangs.CELL)-_center)*ratio
		var box := Rect2(at,Vector2.ONE*edge).intersection(chart)
		if not box.has_area():
			continue
		var tint := Color("#8d9894") if area.phase=="free" else Color(area.color)
		_overlay.draw_rect(box,Color(tint,0.62 if index==hover or _gang_panel and _gang_panel.visible and _gang_panel.area==index else 0.40))
		# Grenzen nur dort, wo ein anderes Viertel beginnt.
		for side in [[Vector2i(1,0),Vector2(edge,0),Vector2(edge,edge)],[Vector2i(-1,0),Vector2.ZERO,Vector2(0,edge)],[Vector2i(0,1),Vector2(0,edge),Vector2(edge,edge)],[Vector2i(0,-1),Vector2.ZERO,Vector2(edge,0)]]:
			if gangs.cells.get(cell+side[0],-1)!=index:
				var a: Vector2 = at+side[1]
				var b: Vector2 = at+side[2]
				if chart.has_point(a) and chart.has_point(b):
					_overlay.draw_line(a,b,tint.lightened(0.25),2.0)
	for area: Dictionary in gangs.areas:
		var at: Vector2 = chart.get_center()+(area.center-_center)*ratio
		if not chart.grow(-14.0).has_point(at):
			continue
		var free: bool = area.phase=="free"
		_overlay.draw_string_outline(ThemeDB.fallback_font,at+Vector2(-90,-2),"frei" if free else str(area.title),HORIZONTAL_ALIGNMENT_CENTER,180,14,6,PANEL_COLOR)
		_overlay.draw_string(ThemeDB.fallback_font,at+Vector2(-90,-2),"frei" if free else str(area.title),HORIZONTAL_ALIGNMENT_CENTER,180,14,Ink)
		var below: String = str(area.name)+("" if free or int(area.total)==0 else " · %d/%d" % [area.alive,area.total])
		_overlay.draw_string_outline(ThemeDB.fallback_font,at+Vector2(-90,14),below,HORIZONTAL_ALIGNMENT_CENTER,180,11,5,PANEL_COLOR)
		_overlay.draw_string(ThemeDB.fallback_font,at+Vector2(-90,14),below,HORIZONTAL_ALIGNMENT_CENTER,180,11,Color("#cfd9d3"))
	var player := _local_player()
	if player:
		_marker(chart,_xz(_spot(player)),Accent,"Du",_xz(Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())))
	_text(Vector2(24,size.y-16),"Viertel anklicken: wer dort das Sagen hat",13,Ink)


func _pick_area(at: Vector2) -> void:
	var index: int = world.gangs.cells.get(Vector2i((_world_at(at)/world.gangs.CELL).floor()),-1)
	if index<0 or index>=world.gangs.areas.size():
		if _gang_panel:
			_gang_panel.hide()
		return
	if not _gang_panel:
		_gang_panel = preload("res://gang_panel.gd").new()
		_gang_panel.world = world
		add_child(_gang_panel)
	_gang_panel.show_area(index)
	_gang_panel.reset_size()
	_gang_panel.position = Vector2(minf(_chart.end.x+14.0,size.x-264.0),_chart.position.y)


## Steht der Spieler in der Unterstadt? Dann zeigt die kleine Karte deren Plan.
func _below() -> bool:
	var player := _local_player()
	return not expanded and player!=null and world.undercity!=null and (world.undercity.contains(player.global_position) or world.canals.contains(player.global_position))


## Kanäle (canal_chart.gd): klein folgt sie dem Spieler, groß mit Zoom, Verschieben und Wahl der Ebene.
var _canal := {"level":0,"middle":Vector2.ZERO,"span":60.0}


## Wo man gerade unten ist: Kanäle oder Anlage (facility.gd)
func _deep() -> Node3D:
	return world.facility if world.facility.here>0 else world.canals


func _canal_open(player: Node3D) -> void:
	var canals: Node3D = _deep()
	var here: int = canals.level_at(player.global_position) if player else 0
	var level: int = here if here>0 else maxi(1,int(_canal.level))
	var there: RefCounted = canals.plan(level)
	_canal = {"level":level,"middle":Vector2(there.size)*0.5,"span":float(there.size.x)+2.0}
	if level==1:
		_canal.span = 150.0
		var at := player.global_position if player else Vector3.ZERO
		if here==0:
			at += there.UNDER
		_canal.middle = Vector2(at.x-there.base.x,at.z-there.base.z)/float(there.cell)


func _canal_zoom(factor: float, cursor: Vector2, chart: Rect2) -> void:
	var there: RefCounted = _deep().plan(_canal.level)
	var before: float = _canal.span
	_canal.span = clampf(before*factor,14.0,maxf(there.size.x,there.size.y)*1.15)
	_canal.middle += (cursor-chart.get_center())/chart.size.x*(before-float(_canal.span))
	_canal_limit()


func _canal_limit() -> void:
	_canal.middle = (_canal.middle as Vector2).clamp(Vector2.ZERO,Vector2(_deep().plan(_canal.level).size))


func _canal_input(event: InputEvent) -> void:
	var chart := _square()
	if event is InputEventMouseButton and event.pressed and chart.has_point(event.position):
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _canal_zoom(0.80,event.position,chart)
			MOUSE_BUTTON_WHEEL_DOWN: _canal_zoom(1.25,event.position,chart)
			MOUSE_BUTTON_LEFT:
				for level in range(1,9 if _deep()==world.canals else 4):
					if _deep().chart.level_button(chart,level).has_point(event.position):
						if _deep().chart.visited(level) and level!=int(_canal.level):
							var there: RefCounted = _deep().plan(level)
							_canal = {"level":level,"middle":_deep().chart.centre(level) if level==1 else Vector2(there.size)*0.5,"span":150.0 if level==1 else float(there.size.x)+2.0}
						return
				_panning = true
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_panning = false
	elif event is InputEventMouseMotion and _panning:
		_canal.middle -= event.relative*float(_canal.span)/chart.size.x
		_canal_limit()


func _draw_canals(chart: Rect2, player: Node3D) -> void:
	var canals: Node3D = _deep()
	var here: int = canals.level_at(player.global_position) if player else 0
	if expanded:
		if int(_canal.level)==0:
			_canal_open(player)
		canals.chart.draw(_overlay,chart,{"level":_canal.level,"middle":_canal.middle,"span":_canal.span,"big":true},player)
		canals.chart.draw_buttons(_overlay,chart,_canal.level,here)
		return
	var there: RefCounted = canals.plan(here)
	canals.chart.draw(_overlay,chart,{"level":here,"middle":Vector2(player.global_position.x-there.base.x,player.global_position.z-there.base.z)/float(there.cell),"span":26.0,"big":false},player)


## Plan der Unterstadt: Marktstraße, Ringhalle, Kai, Händler. Klein folgt er dem Spieler, groß zeigt er alles.
func _draw_under(chart: Rect2) -> void:
	var diver := _local_player()
	if not expanded and diver and world.canals.contains(diver.global_position):
		_draw_canals(chart,diver)
		return
	var under: Node3D = world.undercity
	_overlay.draw_rect(chart,Color("#17131a"))
	var player := _local_player()
	var inside: bool = player!=null and under.contains(player.global_position)
	var here: Vector3 = player.global_position-under.CELL if inside else Vector3.ZERO
	var ratio := chart.size.y/88.0 if expanded else chart.size.x/34.0
	var middle := Vector2.ZERO if expanded else Vector2(here.x,here.z)
	var place := func(at: Vector2) -> Vector2: return chart.get_center()+(at-middle)*ratio
	var room := func(area: Rect2, tint: Color, line := Color("#8d7a5a")) -> void:
		var box := Rect2(place.call(area.position),area.size*ratio).intersection(chart)
		if box.has_area():
			_overlay.draw_rect(box,tint)
			_overlay.draw_rect(box,line,false,1.4)
	var kai_open: bool = world.world_xp.unlocked("Schmugglerkai")
	room.call(Rect2(-9.4,-41,18.8,16.4),Color("#3b2526"))
	room.call(Rect2(-5.6,-24.2,11.2,48.4),Color("#3a343d"))
	room.call(Rect2(-9.4,24.6,18.8,16.4),Color("#2c3438") if kai_open else Color("#221f25"))
	if kai_open:
		room.call(Rect2(-1.2,25.0,9.8,15.8),Color("#1f4a55"),Color("#4f8a94"))
	room.call(Rect2(-4,-36,8,8),Color("#8a4a40"),Color("#e0605a"))
	for side in [-1,1]:
		room.call(Rect2(side*7.0-1.2,-35.9,2.4,8.6),Color("#54402f"),Color("#54402f"))
	room.call(Rect2(-1.3,-24.7,2.6,0.7),Accent,Accent)
	room.call(Rect2(-5.8,12.0,0.7,1.5),Color("#8ee0ad"),Color("#8ee0ad"))
	var label := func(at: Vector2, text: String, tint: Color) -> void:
		var spot: Vector2 = place.call(at)
		if chart.grow(-6).has_point(spot):
			var wide := ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
			_overlay.draw_string(ThemeDB.fallback_font,Vector2(clampf(spot.x-wide*0.5,chart.position.x+3,chart.end.x-wide-3),spot.y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,11,tint)
	label.call(Vector2(0,-31.6),"BOXRING",Color("#ffd9c0"))
	label.call(Vector2(0,33) if not kai_open else Vector2(-5.0,39.6),"KAI" if kai_open else "Kai · ab Weltstufe 2",Color("#a9d3dc"))
	label.call(Vector2(-3.6,14.6),"AUSGANG",Color("#8ee0ad"))
	var names := {"waffen":"Waffen","stoffe":"Kleidung","krimskrams":"Ausrüstung","schmuggler":"Schmuggler"}
	for key: String in under.STALLS:
		if key=="schmuggler" and not kai_open:
			continue
		var at := Vector2(under.STALLS[key][0].x,under.STALLS[key][0].z)
		var spot: Vector2 = place.call(at)
		if chart.grow(-4).has_point(spot):
			_overlay.draw_rect(Rect2(spot-Vector2(4,4),Vector2(8,8)),Accent)
			label.call(at+Vector2(0,2.4),names[key],Ink)
	for other in world.players.get_children():
		if under.contains(other.global_position):
			var local: Vector3 = other.global_position-under.CELL
			var spot: Vector2 = place.call(Vector2(local.x,local.z))
			if chart.has_point(spot):
				var tint := Accent if other==player else Ally
				_overlay.draw_circle(spot,5.5,tint)
				var ahead := Vector3.FORWARD.rotated(Vector3.UP,other.facing_heading())
				_overlay.draw_line(spot,spot+Vector2(ahead.x,ahead.z)*11.0,tint,2.4)
	_overlay.draw_rect(chart,Color("#8d7a5a"),false,1.0)
	if expanded and not inside:
		_text(chart.position+Vector2(10,chart.size.y-10),"Eingang im Landkreis: das grüne U in der Altstadt" if world.world_xp.unlocked("Unterstadt") else "Verschlossen bis Weltstufe 1. Eingang: das U in der Altstadt",12,Color("#b8a9b2"))


## Grundriss der Underground Bar mit allen Leuten, die gerade da sind.
func _draw_bar(chart: Rect2) -> void:
	_overlay.draw_rect(chart,Color("#1d1118"))
	_overlay.draw_rect(chart,Color("#6a4a52"),false,1.0)
	var bar: Node3D = world.bar
	if not is_instance_valid(bar.rooms):
		return
	const Bar := preload("res://underground_bar_config.gd")
	var sizes := {"E Lounge":Bar.LOUNGE,"Garderobe":Bar.COAT,"WC":Bar.RESTROOM,"Lager":Bar.STORE}
	var points := {}
	var bounds := Rect2()
	for label: String in bar.rooms.rooms:
		if label in ["Außenhülle","Oberer Absatz","C Wendeltreppenschacht"]:
			continue
		var room: Node3D = bar.rooms.rooms[label]
		var corners := PackedVector2Array()
		var half: Vector2 = Vector2(2.0,2.0)
		for key: String in sizes:
			if key.to_lower() in label.to_lower():
				half = sizes[key]*0.5
		if "Flur" in label or "Hall" in label:
			half = Bar.HALL*0.5
		var shape: Array = Bar.OCT if "Hauptraum" in label else [Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x,half.y)]
		for corner: Vector2 in shape:
			var spot: Vector3 = bar.rooms.to_local(room.to_global(Vector3(corner.x,0,corner.y)))
			corners.append(Vector2(spot.x,spot.z))
			bounds = Rect2(corners[0],Vector2.ZERO) if bounds.size==Vector2.ZERO and points.is_empty() and corners.size()==1 else bounds.expand(Vector2(spot.x,spot.z))
		points[label] = corners
	var ratio := minf(chart.size.x/(bounds.size.x+3.0),chart.size.y/(bounds.size.y+3.0))
	var place := func(at: Vector2) -> Vector2: return chart.get_center()+(at-bounds.get_center())*ratio
	for label: String in points:
		var plan := PackedVector2Array()
		for corner in points[label]:
			plan.append(place.call(corner))
		_overlay.draw_colored_polygon(plan,Color("#4a2b33") if "Hauptraum" in label else Color("#37252b"))
		plan.append(plan[0])
		_overlay.draw_polyline(plan,Color("#c9a05a"),2.0,true)
		var middle := Vector2.ZERO
		for i in plan.size()-1:
			middle += plan[i]/(plan.size()-1)
		var text := label.trim_prefix("A ").trim_prefix("B ").trim_prefix("C ").trim_prefix("D ").trim_prefix("E ").trim_prefix("F ").trim_prefix("G ").trim_prefix("H ").trim_prefix("I ").replace("Treppenhaus-Fuß","Ausgang")
		_overlay.draw_string(ThemeDB.fallback_font,middle-Vector2(60,-4),text,HORIZONTAL_ALIGNMENT_CENTER,120,12,Color("#d9c3a0"))
	if is_instance_valid(bar.cast):
		for id: String in bar.cast.members:
			var at3: Vector3 = bar.rooms.to_local(bar.cast.members[id].global_position)
			var at: Vector2 = place.call(Vector2(at3.x,at3.z))
			var known: bool = world.quests.met(id)
			var sign: String = world.quests.sign_for(id)
			if sign!="":
				_sign(at,sign)
			else:
				_overlay.draw_circle(at,5.0,Color("#e05a6e"))
			_text(at+Vector2(13,5),str(world.quests.person(id).name) if known else "?????",13,Ink if known else Color("#9b8c90"))
	for player in world.players.get_children():
		if bar.contains(player.global_position):
			var at3: Vector3 = bar.rooms.to_local(player.global_position)
			_overlay.draw_circle(place.call(Vector2(at3.x,at3.z)),5.5,Accent if player==_local_player() else Ally)
	if not is_instance_valid(bar.cast) or not bar.contains(_local_player().global_position):
		_text(chart.position+Vector2(10,chart.size.y-10),"Eingang im Landkreis: siehe Karte „Landkreis“",12,Color("#b09a9e"))


func _world_at(point: Vector2) -> Vector2:
	return _center+(point-_chart.get_center())*_span/_chart.size.x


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
