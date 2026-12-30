extends Node3D

const HALF := 2048
# Bridge corridors include both ramp landings. The long axis is the travel direction.
const CENTRAL := Rect2(-112, -51, 224, 22)
const NORTHERN := Rect2(-508, -1618, 256, 16)
const SOUTHERN := Rect2(1191, 836, 18, 288)
const WEST_LINK := Rect2(-1020,111,280,18)
const EAST_LINK := Rect2(768,151,280,18)
const SPANS := [CENTRAL, NORTHERN, SOUTHERN, WEST_LINK, EAST_LINK]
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
const BUS_LINES := [[11,-315,true],[12,-206,true],[13,-125,true],[14,34,true],[15,220,true],[16,320,true],
		[17,-478,false],[18,-235,false],[19,151,false],[20,510,false]]
const BUS_X := [-610,-478,-370,-235,-140,-65,64,151,257,392,510,612]
const BUS_Z := [-411,-315,-206,-125,-65,34,117,220,320,416]
var bus_bays := {}
const STOP_LINE_OFFSET := 16.4
const STOP_CENTER_OFFSET := 19.0
var paved_routes: Array[Dictionary] = []
var frontages: Array[Dictionary] = []
var crossings: Array[Dictionary] = []
var public_lots: Array[Rect2] = []
## Hier darf nichts auf dem Gehweg stehen (Einfahrt der Lackierwerkstatt).
var keep_clear: Array[Rect2] = []
var signal_junctions: Array[Dictionary] = []
var travel := preload("res://city_routes.gd").new()
const CITY_BOUNDS := Rect2(-690,-490,1380,980)
## Zweite Stadt im Süden: Kurogane, drei Viertel so groß wie County Heat (kurogane.gd). Nur ein grober Rahmen, der
## wahre Umriss beider Städte ist unregelmäßig: assets/town_plan.json und town_gap.png (tools/city/plan_towns.py).
const KURO := Rect2(-1260,650,1700,1060)
const PLAN := "res://assets/town_plan.json"
## Bahnlinien, die durch Kurogane laufen (county_station.gd): Anfang, Ende
const KURO_RAILS := [[Vector2(100,575),Vector2(230,2012)],[Vector2(-690,540),Vector2(-1950,1500)]]
static var _gap := PackedByteArray()


## Meter bis zum Stadtrand, innen negativ (höchstens 254).
static func town_gap(at: Vector2) -> float:
	if _gap.is_empty():
		var picture: Image = (load("res://assets/town_gap.png") as Texture2D).get_image()
		if picture.is_compressed():
			picture.decompress()
		picture.convert(Image.FORMAT_L8)
		_gap = picture.get_data()
	var x := clampf((at.x+HALF)*0.25-0.5,0.0,1022.99)
	var z := clampf((at.y+HALF)*0.25-0.5,0.0,1022.99)
	var i := int(z)*1024+int(x)
	var u := x-int(x)
	return (lerpf(lerpf(_gap[i],_gap[i+1],u),lerpf(_gap[i+1024],_gap[i+1025],u),z-int(z))-128.0)*2.0


## 0 County Heat, 1 Kurogane, -1 draußen
static func town_at(at: Vector2, margin := 0.0) -> int:
	return (1 if at.y>640.0 else 0) if in_city(at,margin) else -1


## Liegt das ganze Grundstück in dieser Stadt? 0 alter Kern von County Heat, 1 Kurogane, 2 Vororte
static func town_holds(city: int, lot: Rect2) -> bool:
	if city==0:
		return CITY_BOUNDS.encloses(lot)
	for corner in [lot.position,lot.end,Vector2(lot.end.x,lot.position.y),Vector2(lot.position.x,lot.end.y)]:
		if town_gap(corner)>-2.0 or (corner.y>640.0)!=(city==1):
			return false
	return true


static func in_city(at: Vector2, margin := 0.0) -> bool:
	return CITY_BOUNDS.grow(margin).has_point(at) or town_gap(at)<=margin


func build(heist_layout: Script = null) -> void:
	for site_name in SITES:
		var site: Rect2 = SITES[site_name]
		atlas.fill_rect(Rect2i(site.position + Vector2.ONE * HALF, site.size), Color.BLUE)
		var lot := Marker3D.new()
		lot.name = site_name
		lot.position = Vector3(site.get_center().x, 0, site.get_center().y)
		lot.set_meta("footprint_metres", site.size)
		add_child(lot)
	travel.stop_center_offset = STOP_CENTER_OFFSET
	_city_streets()
	travel.build_sidewalks()
	# Trunk road and regional branches share explicit junctions.
	_route([Vector2(-620,-2048), Vector2(-380,-1610), Vector2(260,-1230), Vector2(510,-620), Vector2(0,-400), Vector2(0,-40), Vector2(0,40), Vector2(-260,440), Vector2(-400,920), Vector2(210,1440), Vector2(520,2048)], 9)
	_route([Vector2(-2048,430), Vector2(-1630,310), Vector2(-1410,-10), Vector2(-1040,-150), Vector2(-760,-350), Vector2(-440,-170), Vector2(-245,-40), Vector2(-112,-40)], 11)
	_route([Vector2(112,-40), Vector2(250,-40), Vector2(460,110), Vector2(700,20), Vector2(970,210), Vector2(1400,540), Vector2(1710,380), Vector2(2048,580)], 11)
	_route([Vector2(-1040,-150), Vector2(-860,190), Vector2(-810,410), Vector2(-590,530), Vector2(-260,440)], 7)
	_route([Vector2(510,-620), Vector2(875,-890), Vector2(1320,-720), Vector2(1170,-510), Vector2(1380,-370), Vector2(1150,-250), Vector2(970,210)], 7)
	_route([Vector2(-400,920), Vector2(-960,1130), Vector2(-1100,1510), Vector2(-1720,1770)], 5)
	_route([Vector2(1400,540), Vector2(1200,980), Vector2(840,1220), Vector2(210,1440)], 8)
	_route([Vector2(-2048,430), Vector2(-1770,-450), Vector2(-1580,-1060), Vector2(-860,-1480), Vector2(-575,-1610), Vector2(-508,-1610)], 8)
	_route([Vector2(-252,-1610), Vector2(-170,-1610), Vector2(460,-1740), Vector2(780,-1380), Vector2(875,-890)], 8)
	_route([Vector2(970,210), Vector2(1020,460), Vector2(1180,640), Vector2(1200,770), Vector2(1200,836)], 9)
	_route([Vector2(1200,1124), Vector2(1200,1200), Vector2(1460,1580), Vector2(1010,1820), Vector2(520,2048)], 9)
	if heist_layout:
		_route(heist_layout.ACCESS,7)
		_route(heist_layout.SERVICE,5,false,false,true)
	# Both bypasses cross an existing county road and connect back to the city grid.
	_route([Vector2(-1410,-10),Vector2(-1190,100),Vector2(-1080,120),Vector2(-1020,120)],9)
	_route([Vector2(-740,120),Vector2(-710,120),_junction(-610,117)],9)
	_route([_junction(612,220),Vector2(714,160),Vector2(768,160)],9)
	_route([Vector2(1048,160),Vector2(1120,160),Vector2(1250,20),Vector2(1150,-250)],9)
	_route([_junction(510,-411),Vector2(536,-503),Vector2(510,-620)],9)
	_route([Vector2(875,-890),Vector2(1010,-1020),Vector2(1150,-1150),Vector2(1248,-1310),Vector2(1248,-1379),Vector2(1248,-1410)],10)
	_link_bridge(Vector2(-1020,120),Vector2(-740,120),9)
	_link_bridge(Vector2(768,160),Vector2(1048,160),9)
	_link_bridge(Vector2(-112,-40),Vector2(112,-40),11)
	_link_bridge(Vector2(-508,-1610),Vector2(-252,-1610),8)
	_link_bridge(Vector2(1200,836),Vector2(1200,1124),9)
	_lay_towns()
	_plan_bus_bays()
	travel.join_crossings(SPANS)
	_build_viaduct("WestLink",WEST_LINK,10.5)
	_build_viaduct("EastLink",EAST_LINK,11.0)
	_build_viaduct("CentralViaduct", CENTRAL, 10.5)
	_build_viaduct("NorthPass", NORTHERN, 13.0)
	_build_viaduct("SouthCrossing", SOUTHERN, 9.0)


# ---------------------------------------------------------------- Kurogane und Vororte

var plan := {}
var _new_streets: Array[Dictionary] = []


static func _spot(pair: Array) -> Vector2:
	return Vector2(float(pair[0]),float(pair[1]))


## Straßen anmelden, damit Wege, Busse und Kreuzungen sie kennen. Auf den Boden kommen sie erst mit stamp_towns(),
## sonst verschöben sich beim Bebauen die alten Häuser (und mit ihnen die Namen in den Spielständen).
func _lay_towns() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	var first: int = travel.street_segments.size()
	for town in ["kurogane","county"]:
		for entry in plan[town].streets:
			_new_streets.append({"points":entry.points.map(_spot),"radius":int(entry.radius),"city":1 if town=="kurogane" else 2})
	for street in _new_streets:
		street.curve = _smooth(street.points)
		travel.add_street(street.points,street.curve,street.radius,false)
		paved_routes.append({"curve":street.curve,"radius":street.radius,"urban":true,"gravel":false})
	for junction in plan.kurogane.junctions:
		travel.intersections[_spot(junction.centre)] = true
	travel.build_sidewalks(first)
	travel.join_walks()


func stamp_towns() -> void:
	for route in paved_routes:
		if not route.urban:
			for point in route.curve.get_baked_points():
				if town_gap(point)<0.0:
					_stamp_free(Vector2i(point.round())+Vector2i.ONE*HALF,route.radius+4)
	for street in _new_streets:
		for point in street.curve.get_baked_points():
			_stamp_free(Vector2i(point.round())+Vector2i.ONE*HALF,street.radius+4)
	for street in _new_streets:
		var curve: Curve2D = street.curve
		for point in curve.get_baked_points():
			_stamp(Vector2i(point.round())+Vector2i.ONE*HALF,street.radius,Color.RED)
		_dash(curve.get_baked_points())
		var distance := 18.0
		while distance<curve.get_baked_length()-15.0:
			var tangent := curve.sample_baked(distance-2).direction_to(curve.sample_baked(distance+2))
			frontages.append({"point":curve.sample_baked(distance),"normal":tangent.orthogonal(),"radius":street.radius,"urban":true,"city":street.city})
			distance += 23.0
	for junction in plan.kurogane.junctions:
		var centre := _spot(junction.centre)
		var east := _spot(junction.east)
		var south := _spot(junction.south)
		crossings.append({"centre":centre,"along":east,"width":int(junction.row),"offset":13})
		crossings.append({"centre":centre,"along":south,"width":int(junction.col),"offset":13})
		signal_junctions.append({"centre":centre,"east":east,"south":south,"city":1})


## Gehweg nur dort, wo noch keine Fahrbahn liegt.
func _stamp_free(center: Vector2i, radius: int) -> void:
	for y in range(-radius,radius+1):
		var span := roundi(sqrt(radius*radius-y*y))
		for x in range(-span,span+1):
			var pixel := center+Vector2i(x,y)
			if atlas.get_pixelv(pixel).r<0.1:
				atlas.set_pixelv(pixel,Color(0,0.5,1))


func _dash(samples: PackedVector2Array) -> void:
	for i in samples.size()-1:
		if i%8<3:
			atlas.fill_rect(Rect2i(Vector2i(samples[i].round())+Vector2i.ONE*HALF,Vector2i(1,2)),Color.YELLOW)


func _smooth(points: Array) -> Curve2D:
	var curve := Curve2D.new()
	curve.bake_interval = 2.0
	for i in points.size():
		var before: Vector2 = points[maxi(0,i-1)]
		var after: Vector2 = points[mini(points.size()-1,i+1)]
		var tangent := before.direction_to(after)
		curve.add_point(points[i],-tangent*before.distance_to(points[i])/3,tangent*after.distance_to(points[i])/3)
	return curve


func _link_bridge(start: Vector2, end: Vector2, width: int) -> void:
	var curve := Curve2D.new()
	curve.add_point(start)
	curve.add_point(end)
	travel.add_street([start,end],curve,width,true)


func _plan_bus_bays() -> void:
	for spec in BUS_LINES:
		var positions: Array = BUS_X if spec[2] else BUS_Z
		var width := 8.0 if spec[2] and spec[1] in [-206,34,320] else 7.0 if not spec[2] and spec[1] in [151,510] else 5.0
		for i in positions.size()-1:
			var start := _junction(positions[i],spec[1]) if spec[2] else _junction(spec[1],positions[i])
			var end := _junction(positions[i+1],spec[1]) if spec[2] else _junction(spec[1],positions[i+1])
			for pair in [[start,end],[end,start]]:
				var key := Vector2i(travel.point_ids[pair[0]],travel.point_ids[pair[1]])
				var lane: PackedVector2Array = travel.lanes[key]
				var middle := lane.size()/2
				_register_bus_bay(key,lane[middle],lane[middle-1].direction_to(lane[middle+1]),width,pair[0].distance_to(pair[1]))
	for road in paved_routes:
		if road.urban:
			continue
		var curve: Curve2D = road.curve
		var length := curve.get_baked_length()
		var a := curve.sample_baked(0)
		var b := curve.sample_baked(length)
		if maxf(maxf(absf(a.x),absf(a.y)),maxf(absf(b.x),absf(b.y))) < 2035.0:
			continue
		var intervals := maxi(2,floori(length/440.0))
		for step in range(1,intervals):
			var at := length*step/intervals
			var heading := curve.sample_baked(at-2).direction_to(curve.sample_baked(at+2))
			for side in [1,-1]:
				_register_bus_bay("%d/%d/%d" % [curve.get_instance_id(),step,side],curve.sample_baked(at),heading*float(side),float(road.radius),100.0)


func _register_bus_bay(key: Variant, center: Vector2, axis: Vector2, width: float, length: float) -> void:
	if length<92.0 or axis.is_zero_approx():
		return
	var right := -axis.orthogonal()
	var edge := width+4.0
	for along in [-23.0,-13.0,0.0,13.0,23.0]:
		var curb := center+axis*float(along)+right*(edge+0.9)
		if _bay_conflict(curb):
			return
	var platform := center+right*(edge+1.55)
	var bounds := Rect2(platform,Vector2.ZERO)
	for along in [-24.0,24.0]:
		for side in [-6.25,1.25]:
			bounds = bounds.expand(platform+axis*along+right*side)
	public_lots.append(bounds)
	bus_bays[key] = {"center":center,"axis":axis,"right":right,"width":width,"edge":edge,"platform":platform,"bounds":bounds}
	for y in range(floori(bounds.position.y),ceili(bounds.end.y)+1):
		for x in range(floori(bounds.position.x),ceili(bounds.end.x)+1):
			var relative := Vector2(x+0.5,y+0.5)-center
			var along := absf(relative.dot(axis))
			var lateral := relative.dot(right)
			var outer := lerpf(edge,width,clampf((along-11.0)/13.0,0.0,1.0))
			var pixel := Vector2i(x+HALF,y+HALF)
			if not Rect2i(Vector2i.ZERO,atlas.get_size()).has_point(pixel):
				continue
			if lateral>=width-0.65 and lateral<=outer:
				atlas.set_pixelv(pixel,Color.RED)
			elif along<=11.0 and lateral>outer and lateral<=edge+2.6:
				atlas.set_pixelv(pixel,Color(0.0,0.66,0.63))


func _bay_conflict(at: Vector2) -> bool:
	var pixel := Vector2i(at.round())+Vector2i.ONE*HALF
	if not Rect2i(Vector2i.ZERO,atlas.get_size()).has_point(pixel):
		return true
	if town_gap(at)<30.0 and _new_streets.any(func(street): return street.curve.get_closest_point(at).distance_to(at)<street.radius+3.0):
		return true
	var colour := atlas.get_pixelv(pixel)
	if colour.r>0.7 or colour.b>0.8:
		return true
	for span: Rect2 in SPANS:
		if span.grow(6.0).has_point(at):
			return true
	if preload("res://county_station.gd").SITE.grow(4.0).has_point(at) or preload("res://county_station.gd").PLAZA.grow(5.0).has_point(at):
		return true
	return false


func _city_streets() -> void:
	# All streets interpolate the same junctions. Unequal block depths and shifts
	# in the riverward end of the plan give the avenues distinct sight lines.
	var xs := [-610,-478,-370,-235,-140,-65,64,151,257,392,510,612]
	var zs := [-411,-315,-206,-125,-65,34,117,220,320,416]
	var streets: Array[Array] = []
	var widths: Array[int] = []
	for row in zs.size():
		var avenue := []
		for col in xs.size():
			avenue.append(_junction(xs[col], zs[row]))
			if row > 0 and row < zs.size()-1 and col > 0 and col < xs.size()-1:
				var centre := _junction(xs[col],zs[row])
				var east := _junction(xs[col]-2,zs[row]).direction_to(_junction(xs[col]+2,zs[row]))
				var south := _junction(xs[col],zs[row]-2).direction_to(_junction(xs[col],zs[row]+2))
				var junction := {"centre":centre,"east":east,"south":south}
				crossings.append({"centre":centre,"along":east,"width":8 if row in [2,5,8] else 5,"offset":13})
				crossings.append({"centre":centre,"along":south,"width":7 if col in [2,7,10] else 5,"offset":13})
				signal_junctions.append(junction)
				travel.intersections[centre] = true
		streets.append(avenue)
		widths.append(8 if row in [2,5,8] else 5)
	for col in xs.size():
		var lane := []
		for row in zs.size():
			lane.append(_junction(xs[col], zs[row]))
		streets.append(lane)
		widths.append(7 if col in [2,7,10] else 5)
	for i in streets.size():
		_route(streets[i], widths[i], true, true)
	for i in streets.size():
		_route(streets[i], widths[i], true)


func _junction(x: float, z: float) -> Vector2:
	var bend := 36*sin(x/180.0 + z/270.0)
	# Keep the avenue north of the bridge, with room for its sidewalks.
	if absf(z + 65) < 3:
		bend = lerpf(minf(bend, -9), bend, smoothstep(150, 260, absf(x)))
	return Vector2(x + 27*sin(z/160.0 + x/310.0), z + bend)


func _route(points: Array, radius: int, urban := false, sidewalks_only := false, gravel := false) -> void:
	var curve := _smooth(points)
	var samples := curve.get_baked_points()
	if not sidewalks_only:
		travel.add_street(points,curve,radius,not urban)
	if sidewalks_only:
		for point in samples:
			_stamp(Vector2i(point.round()) + Vector2i.ONE * HALF, radius + 4, Color(0,0.5,1))
		return
	paved_routes.append({"curve": curve, "radius": radius, "urban": urban, "gravel": gravel})
	if not urban:
		# Extend the sidewalk through trunk-road junctions while preserving existing asphalt.
		for point in samples:
			if not CITY_BOUNDS.has_point(point):
				continue
			var center := Vector2i(point.round()) + Vector2i.ONE * HALF
			for y in range(-radius-4, radius+5):
				var span := roundi(sqrt((radius+4)*(radius+4)-y*y))
				for x in range(-span, span+1):
					var pixel := center + Vector2i(x,y)
					if atlas.get_pixelv(pixel).r < 0.1:
						atlas.set_pixelv(pixel,Color(0,0.5,1))
	var distance := 18.0
	while distance < curve.get_baked_length() - 15.0:
		var point := curve.sample_baked(distance)
		var tangent := curve.sample_baked(distance - 2).direction_to(curve.sample_baked(distance + 2))
		frontages.append({"point": point, "normal": tangent.orthogonal(), "radius": radius, "urban": urban})
		distance += 23.0 if urban else 34.0 + 5.0 * sin(distance * 0.19)
	for point in samples:
		_stamp(Vector2i(point.round()) + Vector2i.ONE * HALF, radius, Color.RED)
	if radius >= 5 and not gravel:
		_dash(samples)


func _stamp(center: Vector2i, radius: int, color: Color) -> void:
	for y in range(-radius, radius + 1):
		var span := roundi(sqrt(radius * radius - y * y))
		atlas.fill_rect(Rect2i(center.x - span, center.y + y, span * 2 + 1, 1), color)


func paved_at(at: Vector2) -> bool:
	var pixel := Vector2i(at.floor())+Vector2i.ONE*HALF
	return Rect2i(Vector2i.ZERO,atlas.get_size()).has_point(pixel) and atlas.get_pixelv(pixel).r>0.7


func reserved(p: Vector2) -> bool:
	for lot in public_lots:
		if lot.has_point(p):
			return true
	for span: Rect2 in SPANS:
		if span.grow(6.0).has_point(p):
			return true
	for offset in [Vector2i.ZERO, Vector2i(5,0), Vector2i(-5,0), Vector2i(0,5), Vector2i(0,-5)]:
		var pixel := (Vector2i(p) + Vector2i.ONE * HALF + Vector2i(offset)).clamp(Vector2i.ZERO, Vector2i.ONE * (HALF * 2 - 1))
		var c := atlas.get_pixelv(pixel)
		if c.r > 0.5 or c.b > 0.5:
			return true
	return false


var _decks: Array[Dictionary] = []


func navigation_height(point: Vector2, direction: Vector2, ground: float) -> float:
	for deck in _decks:
		var corridor: Rect2 = deck.rect
		if not corridor.has_point(point):
			continue
		var vertical := corridor.size.y > corridor.size.x
		if vertical != (absf(direction.y) > absf(direction.x)):
			continue
		var offset := point - corridor.get_center()
		return _deck_height(offset.y if vertical else offset.x, deck.half_length, deck.height)
	return ground


func _build_viaduct(bridge_name: String, corridor: Rect2, height: float) -> void:
	var length := int(maxf(corridor.size.x, corridor.size.y))
	var half_length := length / 2
	_decks.append({"rect":corridor,"half_length":half_length,"height":height})
	var width := minf(corridor.size.x, corridor.size.y)
	var bridge := Node3D.new()
	bridge.name = bridge_name
	bridge.position = Vector3(corridor.get_center().x, 0, corridor.get_center().y)
	if corridor.size.y > corridor.size.x:
		bridge.rotation.y = PI / 2
	add_child(bridge)
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-half_length, half_length, 4):
		deck.set_color(Color("#434b50"))
		var left := _deck_height(x, half_length, height)
		var right := _deck_height(x + 4, half_length, height)
		# Box sections meet at shared edges, including through the ramp transitions.
		var a := Vector3(x, left, -width * 0.5)
		var b := Vector3(x + 4, right, -width * 0.5)
		_deck_mark(paint, x, left, right, -width * 0.5 + 0.32, 0.12, Color("#e9e6d9"))
		_deck_mark(paint, x, left, right, width * 0.5 - 0.32, 0.12, Color("#e9e6d9"))
		if posmod(x + half_length,12) == 0:
			_deck_mark(paint, x, left, right, 0.0, 0.14, Color("#eab746"))
		var c := a + Vector3.BACK * width
		var d := b + Vector3.BACK * width
		var drop := Vector3.DOWN * 0.65
		for vertex in [a,b,c, b,d,c, c+drop,b+drop,a+drop, c+drop,d+drop,b+drop, a+drop,b,a, a+drop,b+drop,b, c,d,c+drop, d,d+drop,c+drop]:
			deck.add_vertex(vertex)
		var rail_offset := 0.0
		if corridor == CENTRAL:
			rail_offset = 4.0
			deck.set_color(Color("#a9a69c"))
			for side in [-1,1]:
				var inner_start := Vector3(x,left,side*width*0.5)
				var inner_end := Vector3(x+4,right,side*width*0.5)
				var curb := Vector3.UP*0.18
				var outer: Vector3 = Vector3.BACK*side*rail_offset
				var near := inner_start+curb
				var far := inner_end+curb
				var strip := [near,far,near+outer, far,far+outer,near+outer,
					inner_start,inner_end,near, inner_end,far,near]
				# Close the outer fascia and soffit of the projecting walkway.
				var lower_start := inner_start+outer+drop
				var lower_end := inner_end+outer+drop
				strip.append_array([near+outer,far+outer,lower_start,far+outer,lower_end,lower_start,
					lower_start,lower_end,inner_start+drop,lower_end,inner_end+drop,inner_start+drop])
				if side < 0:
					strip.reverse()
				for vertex in strip:
					deck.add_vertex(vertex)
		if abs(x) < half_length * 0.85:
			# Double-sided parapets give the elevated section a visible, solid edge.
			deck.set_color(Color("#a2a094"))
			for edge in [Vector3.FORWARD * rail_offset, Vector3.BACK * (width + rail_offset)]:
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
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.material_override = concrete
	bridge.add_child(surface)
	surface.create_trimesh_collision()
	paint.generate_normals()
	var markings := MeshInstance3D.new()
	markings.name = "DeckMarkings"
	markings.mesh = paint.commit()
	markings.material_override = concrete
	markings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bridge.add_child(markings)
	if corridor==CENTRAL:
		# Independent columns preserve the public station concourse under the bridge.
		var pillars := StaticBody3D.new()
		pillars.name = "StationBridgeSupports"
		bridge.add_child(pillars)
		var props := preload("res://prop_mesh.gd")
		var metal: StandardMaterial3D = props.material("#68767c",0.23)
		for position_x in [-41.8,41.8]:
			var top := _deck_height(position_x,float(half_length),height)
			for offset_z in [-8.7,8.7]:
				var at := Vector3(position_x,top*0.5,offset_z)
				props.cylinder(pillars,0.83,top,at,metal)
				props.solid_box(pillars,Vector3(1.48,top,1.48),at)
		return
	var pier := BoxMesh.new()
	pier.size = Vector3(2.4, height - 0.4, width - 3.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#89877e")
	pier.material = material
	for fraction in [-0.31, -0.21, 0.21, 0.31]:
		var world_x: float = bridge.position.x + half_length * fraction
		if corridor in [CENTRAL,WEST_LINK,EAST_LINK] and reserved_road_under_pier(world_x, bridge.position.z, width):
			continue
		var support := MeshInstance3D.new()
		support.mesh = pier
		support.position = Vector3(half_length * fraction, (height - 0.4) * 0.5, 0)
		bridge.add_child(support)
		support.create_trimesh_collision()


func _deck_mark(paint: SurfaceTool, x: float, left: float, right: float, lane: float, width: float, color: Color) -> void:
	var a := Vector3(x, left + 0.011, lane - width * 0.5)
	var b := Vector3(x + 4.0, right + 0.011, lane - width * 0.5)
	var c := a + Vector3.BACK * width
	var d := b + Vector3.BACK * width
	paint.set_color(color)
	for point in [a,b,c,b,d,c]:
		paint.add_vertex(point)


func reserved_road_under_pier(x: float, z: float, width: float) -> bool:
	for dz in range(-ceili(width/2), ceili(width/2)+1):
		for dx in range(-2,3):
			if atlas.get_pixel(roundi(x)+dx+HALF, roundi(z)+dz+HALF).r > 0.5:
				return true
	return false


func _deck_height(x: float, half_length: float, height: float) -> float:
	return 0.035 + height * smoothstep(0, half_length * (0.44 if half_length == CENTRAL.size.x / 2 else 0.62), half_length - absf(x))
