extends RefCounted
## Grundriss einer Kanal-Ebene als Raster (CELL Meter je Feld). Ebene 1 liegt genau unter den Straßen beider Städte,
## die tieferen sind ausgewürfelt, aber für alle Spieler und für immer gleich. Gebaut wird in county_canals.gd.

const CELL := 2.5
enum { ROCK, FLOOR, WATER, PILLAR, VOID }
## Ebene 1: dieser Versatz liegt zwischen Straße und Kanal.
const UNDER := Vector3(9000,-90,0)
const CITY := Rect2(-1290,-730,2200,2450)
const DEPTHS := 8
## Name, Wand, Boden, Lampe, Höhe, Deko: Fass, Pilz, Rohr, Säule
const THEMES := [
	{"name":"Kanalisation","wall":"#6f6a58","floor":"#5a574c","lamp":"#ffd9a0","high":3.7,"brick":1.0},
	{"name":"Alter Sammler","wall":"#6d4f40","floor":"#55493f","lamp":"#ffc27a","high":4.2,"brick":1.0},
	{"name":"Vergessene Tiefgarage","wall":"#69736c","floor":"#7a766b","lamp":"#e8f2e0","high":5.0,"brick":0.0},
	{"name":"Pilzgewölbe","wall":"#4d4a5c","floor":"#4a4550","lamp":"#c08aff","high":4.6,"brick":0.0},
	{"name":"Geisterbahnhof","wall":"#9aa29a","floor":"#6d6f6b","lamp":"#d8f0ff","high":4.6,"brick":1.0},
	{"name":"Pumpwerk","wall":"#6b4a36","floor":"#4f4b46","lamp":"#ffb884","high":5.4,"brick":0.0},
	{"name":"Versunkene Krypta","wall":"#5d6660","floor":"#4b524e","lamp":"#8affc8","high":5.0,"brick":1.0},
	{"name":"Thron des Abflusskönigs","wall":"#8a5a58","floor":"#6a5a58","lamp":"#ff9a84","high":6.4,"brick":1.0},
]

var depth := 1
## Feldgröße dieses Plans, in den Kanälen CELL (facility/plan.gd baut breiter).
var cell := CELL
var size := Vector2i.ZERO
var cells := PackedByteArray()
## Weltort der Ecke (Feld 0,0), Boden auf y
var base := Vector3.ZERO
## [Feld, Richtung zur Wand, Ort an der Oberfläche, Blickrichtung oben]
var shafts: Array = []
## Treppen hinab und hinauf, Leiter mit Abkürzung: [Feld, Richtung zur Wand]
var downs: Array = []
var up := []
var ladder := []
var rooms: Array[Rect2i] = []
var loot: Array[Vector2i] = []
var throne := Vector2i.ZERO
## Feld -> Einrichtung mitten im Raum (county_canals.gd _scene). Steht im Weg, Wege führen außen herum.
var scenes := {}
const SCENES := ["lager","labor","schrein","waffen","schrott","karten","kaefig","garten"]


func title() -> String:
	return THEMES[depth-1].name


func theme() -> Dictionary:
	return THEMES[depth-1]


func at(cell: Vector2i) -> int:
	return cells[cell.y*size.x+cell.x] if cell.x>=0 and cell.y>=0 and cell.x<size.x and cell.y<size.y else ROCK


func open(cell: Vector2i) -> bool:
	var kind := at(cell)
	return kind==FLOOR or kind==WATER


func roomy(cell: Vector2i) -> bool:
	return open(cell) and not scenes.has(cell)


func cell_of(world: Vector3) -> Vector2i:
	return Vector2i(floori((world.x-base.x)/cell),floori((world.z-base.z)/cell))


func place(spot: Vector2i) -> Vector3:
	return base+Vector3((spot.x+0.5)*cell,0,(spot.y+0.5)*cell)


func contains(world: Vector3) -> bool:
	var there := world-base
	return there.y>-6.0 and there.y<16.0 and there.x>-4.0 and there.z>-4.0 and there.x<size.x*cell+4.0 and there.z<size.y*cell+4.0


func _put(cell: Vector2i, kind: int) -> void:
	if cell.x>0 and cell.y>0 and cell.x<size.x-1 and cell.y<size.y-1:
		cells[cell.y*size.x+cell.x] = kind


## Freies Feld mit Wand daneben, möglichst nah bei cell: [Feld, Richtung zur Wand]
func wall_near(cell: Vector2i, reach := 9, taken := {}) -> Array:
	for ring in reach:
		for y in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(y))!=ring:
					continue
				var here := cell+Vector2i(x,y)
				if at(here)!=FLOOR or taken.has(here):
					continue
				for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
					if at(here+way)==ROCK and at(here-way)!=ROCK:
						return [here,way]
	return []


# ---------------------------------------------------------------- Ebene 1: unter den Straßen

func trace(roads: Node3D) -> void:
	depth = 1
	size = Vector2i(ceili(CITY.size.x/CELL),ceili(CITY.size.y/CELL))
	cells.resize(size.x*size.y)
	base = Vector3(CITY.position.x,0,CITY.position.y)+UNDER
	var streets: Array = []
	for segment in roads.travel.street_segments:
		var line: PackedVector2Array = segment.curve
		if roads.in_city(line[line.size()/2],8.0) or _trunk(line):
			streets.append(segment)
			for i in line.size()-1:
				_tunnel(line[i],line[i+1])
	# Rinne in der Mitte erst danach, sonst liefe an Kreuzungen Gehweg über das Wasser.
	for segment in streets:
		var line: PackedVector2Array = segment.curve
		for i in line.size()-1:
			var steps := maxi(1,ceili(line[i].distance_to(line[i+1])/1.2))
			for step in steps:
				_put(_flat(line[i].lerp(line[i+1],float(step)/steps)),WATER)
	var taken := {}
	var number := 0
	for segment in streets:
		var line: PackedVector2Array = segment.curve
		var length := 0.0
		for i in line.size()-1:
			length += line[i].distance_to(line[i+1])
		if length<34.0 or not roads.in_city(line[line.size()/2]):
			continue
		var middle := line[line.size()/2]
		var way := line[line.size()/2-1].direction_to(line[mini(line.size()-1,line.size()/2+1)])
		var side: float = 1.0 if number%2==0 else -1.0
		number += 1
		var out := way.orthogonal()*side
		var foot := middle+out*(float(segment.width)+2.3)
		if roads.paved_at(foot) or roads.keep_clear.any(func(area: Rect2): return area.grow(2.0).has_point(foot)):
			continue
		var spot := wall_near(_flat(middle+out*2.4),7,taken)
		if spot.is_empty():
			continue
		taken[spot[0]] = true
		shafts.append([spot[0],spot[1],Vector3(foot.x,0,foot.y),atan2(out.x,out.y)])
	# Abstiege in Nischen: vier unter County Heat, drei unter Kurogane.
	for near: Vector2 in [Vector2(-60,-120),Vector2(380,120),Vector2(-430,210),Vector2(150,-310),Vector2(-250,1160),Vector2(-760,900),Vector2(60,1330)]:
		var spot := wall_near(_flat(near),40,taken)
		if not spot.is_empty():
			taken[spot[0]] = true
			downs.append(spot)


func _trunk(line: PackedVector2Array) -> bool:
	# Verbindung zwischen den Städten: unter der Landstraße nach Süden.
	var middle := line[line.size()/2]
	return middle.y>430.0 and middle.y<700.0 and middle.x>-450.0 and middle.x<-230.0


func _flat(at_street: Vector2) -> Vector2i:
	return Vector2i(((at_street-CITY.position)/CELL).floor())


func _tunnel(a: Vector2, b: Vector2) -> void:
	var steps := maxi(1,ceili(a.distance_to(b)/2.0))
	for step in steps+1:
		var middle := _flat(a.lerp(b,float(step)/steps))
		for y in range(-1,2):
			for x in range(-1,2):
				_put(middle+Vector2i(x,y),FLOOR)


# ---------------------------------------------------------------- Tiefere Ebenen

func dig(level: int) -> void:
	depth = level
	size = Vector2i.ONE*(38+level*3)
	cells.resize(size.x*size.y)
	base = Vector3(12000,-90,-1600+level*360)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5512+level*97
	var last := level==DEPTHS
	var goal := 9+level
	for attempt in 400:
		if rooms.size()>=goal:
			break
		var span := Vector2i(rng.randi_range(5,9),rng.randi_range(5,9))
		if last and rooms.is_empty():
			span = Vector2i(17,15)
		elif rng.randf()<0.18+level*0.02:
			span += Vector2i(4,3)
		var room := Rect2i(Vector2i(rng.randi_range(2,size.x-span.x-3),rng.randi_range(2,size.y-span.y-3)),span)
		if rooms.any(func(other: Rect2i): return other.grow(2).intersects(room)):
			continue
		rooms.append(room)
	for room in rooms:
		for y in range(room.position.y,room.end.y):
			for x in range(room.position.x,room.end.x):
				_put(Vector2i(x,y),FLOOR)
	# Jeder Raum hängt am nächsten schon verbundenen, dazu ein paar Rundwege.
	var joined := [0]
	while joined.size()<rooms.size():
		var pair := [0,0]
		var gap := INF
		for i in rooms.size():
			if i in joined:
				continue
			for k in joined:
				var there: float = rooms[i].get_center().distance_squared_to(rooms[k].get_center())
				if there<gap:
					gap = there
					pair = [k,i]
		_corridor(rooms[pair[0]].get_center(),rooms[pair[1]].get_center(),rng)
		joined.append(pair[1])
	for i in 3+level/2:
		_corridor(rooms[rng.randi_range(0,rooms.size()-1)].get_center(),rooms[rng.randi_range(0,rooms.size()-1)].get_center(),rng)
	for i in rooms.size():
		_shape(rooms[i],rng,last and i==0)
	# Ankunft weit weg vom Abstieg; die Leiter liegt auf halbem Weg.
	var steps := _flood(rooms[0].get_center())
	var start := 0
	for i in rooms.size():
		if int(steps.get(rooms[i].get_center(),0))>int(steps.get(rooms[start].get_center(),0)):
			start = i
	if last:
		throne = rooms[0].get_center()
	steps = _flood(_near_floor(rooms[start].get_center()))
	var order := range(rooms.size())
	var away := {}
	for i in rooms.size():
		away[i] = int(steps.get(_near_floor(rooms[i].get_center()),0))
	order.sort_custom(func(a,b): return away[a]<away[b] or away[a]==away[b] and a<b)
	var taken := {}
	up = wall_near(rooms[order[0]].get_center(),9,taken)
	taken[up[0]] = true
	ladder = wall_near(rooms[order[(order.size()*3)/5]].get_center(),9,taken)
	taken[ladder[0]] = true
	if not last:
		downs.append(wall_near(rooms[order[-1]].get_center(),9,taken))
		taken[downs[0][0]] = true
	for i in rooms.size():
		if i==start:
			continue
		for piece in (2 if rng.randf()<0.45 else 1):
			var spot := wall_near(rooms[i].position+Vector2i(rng.randi_range(1,rooms[i].size.x-2),rng.randi_range(1,rooms[i].size.y-2)),6,taken)
			if not spot.is_empty():
				taken[spot[0]] = true
				loot.append(spot[0])
	# Einrichtung: höchstens ein Feld je Raum, nie dort, wo es eng ist oder etwas anderes steht.
	var number := level
	for i in rooms.size():
		var spot := rooms[i].get_center()
		if last and i==0 or taken.has(spot) or at(spot)!=FLOOR:
			continue
		var wide := true
		for y in range(-1,2):
			for x in range(-1,2):
				wide = wide and open(spot+Vector2i(x,y)) and not taken.has(spot+Vector2i(x,y))
		if wide:
			scenes[spot] = SCENES[number%SCENES.size()]
			number += 3


func _corridor(a: Vector2i, b: Vector2i, rng: RandomNumberGenerator) -> void:
	var bend := Vector2i(b.x,a.y) if rng.randf()<0.5 else Vector2i(a.x,b.y)
	for leg in [[a,bend],[bend,b]]:
		var from: Vector2i = leg[0]
		var to: Vector2i = leg[1]
		var way := (to-from).sign()
		var here := from
		while true:
			for y in 2:
				for x in 2:
					if at(here+Vector2i(x,y))==ROCK:
						_put(here+Vector2i(x,y),FLOOR)
			if here==to or way==Vector2i.ZERO:
				break
			here += way


## Becken, Säulen, Schutt
func _shape(room: Rect2i, rng: RandomNumberGenerator, hall: bool) -> void:
	var inner := room.grow(-2)
	if hall or mini(room.size.x,room.size.y)>=8 and rng.randf()<0.7:
		for y in range(room.position.y+2,room.end.y-2,3):
			for x in range(room.position.x+2,room.end.x-2,3):
				if Vector2i(x,y).distance_to(room.get_center())>2.5:
					_put(Vector2i(x,y),PILLAR)
	elif depth!=3 and inner.size.x>=2 and inner.size.y>=2 and rng.randf()<0.55:
		for y in range(inner.position.y,inner.end.y):
			for x in range(inner.position.x,inner.end.x):
				_put(Vector2i(x,y),WATER)


func _near_floor(cell: Vector2i) -> Vector2i:
	for ring in 6:
		for y in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(y))==ring and roomy(cell+Vector2i(x,y)):
					return cell+Vector2i(x,y)
	return cell


func _flood(from: Vector2i) -> Dictionary:
	var steps := {from:0}
	var edge := [from]
	while not edge.is_empty():
		var next := []
		for cell: Vector2i in edge:
			for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				var there := cell+way
				if open(there) and not steps.has(there):
					steps[there] = int(steps[cell])+1
					next.append(there)
		edge = next
	return steps


# ---------------------------------------------------------------- Wege

const PATCH := 96
const STRIDE := 40
var _grids := {}
var _order: Array = []


func _grid(middle: Vector2i) -> AStarGrid2D:
	var key := Vector2i((Vector2(middle)/STRIDE).round())
	if _grids.has(key):
		return _grids[key]
	var grid := AStarGrid2D.new()
	var low := (key*STRIDE-Vector2i.ONE*PATCH/2).clamp(Vector2i.ZERO,size)
	var high := (key*STRIDE+Vector2i.ONE*PATCH/2).clamp(Vector2i.ZERO,size)
	grid.region = Rect2i(low,high-low)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in range(low.y,high.y):
		var start := -1
		for x in range(low.x,high.x+1):
			var shut := x<high.x and not (cells[y*size.x+x]==FLOOR or cells[y*size.x+x]==WATER)
			if shut and start<0:
				start = x
			elif not shut and start>=0:
				grid.fill_solid_region(Rect2i(start,y,x-start,1))
				start = -1
	for spot: Vector2i in scenes:
		if grid.is_in_boundsv(spot):
			grid.set_point_solid(spot)
	_grids[key] = grid
	_order.append(key)
	if _order.size()>5:
		_grids.erase(_order.pop_front())
	return grid


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := cell_of(from)
	var b := cell_of(to)
	var result := PackedVector3Array()
	var grid := _grid((a+b)/2)
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return result
	if grid.is_point_solid(a):
		a = _near_floor(a)
	if grid.is_point_solid(b):
		b = _near_floor(b)
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return result
	for cell in grid.get_id_path(a,b).slice(1):
		result.append(place(cell))
	return result


## Offenes Feld in dieser Wegentfernung (Felder) von cell, zufällig; Vector2i(-1,-1) ohne
func somewhere(cell: Vector2i, near: int, far: int) -> Vector2i:
	var steps := {cell:0}
	var edge := [cell]
	var found: Array[Vector2i] = []
	for step in far:
		var next := []
		for here: Vector2i in edge:
			for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				var there := here+way
				if roomy(there) and not steps.has(there):
					steps[there] = step+1
					next.append(there)
					if step+1>=near and at(there)==FLOOR:
						found.append(there)
		edge = next
		if steps.size()>1500:
			break
	return found.pick_random() if not found.is_empty() else Vector2i(-1,-1)
