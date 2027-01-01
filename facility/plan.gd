extends "res://canal_plan.gd"
## Grundriss der Anlage, bei jedem Durchgang neu ausgewürfelt (seed), für alle Spieler gleich. Ebene 1: links die leichte
## Zone, in der Mitte die Checkpoints, rechts die schwere Zone. Ebene 2 ist das Silo, Ebene 3 der Hof über Gate A.
## Nichts ist garantiert: CHANCE sagt, wie oft ein Raum überhaupt vorkommt. Nur der Zellentrakt, der Aufzug zum Silo und
## irgendein Ausgang sind immer da. Zellen für Kreaturen, Rechnerkern und Treppe richten sich nach den vier, die es gibt. Räume haben eine Art (kinds), Türen stehen auf dem ersten Gangfeld vor dem Raum. Gebaut wird in build.gd.

enum Zone { LIGHT, CHECK, HEAVY, SILO, YARD, HOLE }
const Teams := preload("res://facility/teams.gd")
const WIDE := 3.2
const FAR := 20000.0
const NAMES := ["","Leichte und schwere Zone","Raketensilo","Hof über Gate A","Treppenhaus"]
## Art: [Name, Breite, Tiefe, Höhe]
const LIGHT := {"zellen":["D-Klasse-Trakt",11,7,3.6],"zellen_b":["D-Klasse-Trakt",11,7,3.6],"zellen_c":["D-Klasse-Trakt",11,7,3.6],"zellen_d":["D-Klasse-Trakt",11,7,3.6],"buero":["Büros",9,7,5.6],"garten":["Gewächshaus",9,6,5.0],"kantine":["Kantine",8,6,3.8],"server":["Serverraum",6,6,3.6],
	"halt_a":["Eindämmung",8,6,4.4],"halt_b":["Eindämmung",8,6,4.4],"halt_c":["Eindämmung",8,6,4.4],"lager":["Lager",6,5,3.8],"labor":["Labor",7,6,3.8],"pumpe":["Pumpenraum",5,5,3.6],
	"schlaf":["Schlafsaal",8,5,3.6],"dusche":["Duschen",6,5,3.4],"blut":["Gemeinschaftsraum",7,6,3.8],"leer_a":["Lagerhalle",7,5,4.0],"kern":["Rechnerkern",6,6,3.8],"uhrwerk":["Uhrwerk",8,6,4.8]}
const HEAVY := {"halt_x":["Schwere Eindämmung",9,7,5.6],"halt_y":["Schwere Eindämmung",9,7,5.6],"abgrund":["Stege über dem Abgrund",11,9,8.0],"waffen":["Waffenlager",6,5,3.6],
	"klinik":["Krankenstation",8,6,4.2],"bahn":["Versorgungsbahn",10,6,5.0],"gate":["Aufzug zu Gate A",6,5,4.4],"schacht":["Aufzug zum Silo",5,5,4.0],"strom":["Generatorraum",6,6,4.2],"archiv":["Archiv",7,5,3.6],"ofen":["Verbrennungsofen",7,6,4.6],"op":["Operationssaal",6,6,3.8],"leer_b":["Leerer Trakt",7,6,4.4],"blut_b":["Quarantäne",7,6,4.0],"treppe":["Abstellkammer",5,5,3.4]}
const COUNCIL := ["Ratsbunker",7,6,4.0]
## Wahrscheinlichkeit je Raum und Durchgang
const CHANCE := {"zellen_d":0.5,"buero":0.8,"garten":0.35,"kantine":0.6,"server":0.45,"lager":0.7,"labor":0.5,"pumpe":0.65,"schlaf":0.45,"dusche":0.35,"blut":0.4,"leer_a":0.5,
	"abgrund":0.3,"waffen":0.35,"klinik":0.45,"bahn":0.4,"gate":0.7,"strom":0.5,"archiv":0.4,"ofen":0.3,"op":0.35,"leer_b":0.5,"blut_b":0.3,"uhrwerk":0.35}
const HALTS := ["halt_a","halt_b","halt_c","halt_x","halt_y"]
const EXITS := ["pumpe","bahn","gate"]
## So viele Räume und Gangstücke liegen mindestens zwischen der eigenen Zelle und dem nächsten Ausgang.
const FAR_OFF := 15
## Jeder Häftling hat eine eigene Zelle mit Bett, dazu kommen die der Spieler.
const MOST_PRISONERS := 20

var seed_value := 0
var zones := PackedByteArray()
## je Raum: {kind, name, zone, high}
var kinds: Array[Dictionary] = []
## Tür: {cell, way, card, room, kind: knopf/karte/halt/zelle, id}. Knopftüren macht man selbst auf und wieder zu.
var doors: Array[Dictionary] = []
var door_at := {}
## [Feld, Laufrichtung]
var teslas: Array = []
## Insassen: {room, cell, door, heavy}
var chambers: Array[Dictionary] = []
## Beute: [Feld, Klasse 0-3]
var drops: Array = []
## Ausweise: [Feld, Stufe]
var cards: Array = []
## Benannte Orte: blocks (Zellentrakte, der des Spielers zuerst), spawn (alle Zellen, gleiche Reihenfolge), gate, silo, manhole, train, power (Liste), warhead, storm (Blitzwerfer), lift, exit, guards (Liste), council
var spots := {}
## Felder mit Durchbruch
var holes := {}


func title() -> String:
	return NAMES[depth]


func zone_at(spot: Vector2i) -> int:
	return zones[spot.y*size.x+spot.x] if spot.x>=0 and spot.y>=0 and spot.x<size.x and spot.y<size.y else 0


func room_at(spot: Vector2i) -> int:
	for i in rooms.size():
		if rooms[i].has_point(spot):
			return i
	return -1


func high(spot: Vector2i) -> float:
	if depth==3:
		return 0.0
	var room := room_at(spot)
	if room>=0:
		return kinds[room].high
	var zone := zone_at(spot)
	return 2.4 if zone==Zone.HOLE else 4.0 if zone==Zone.CHECK else 3.5


func _start(level: int, extent: Vector2i) -> void:
	depth = level
	cell = WIDE
	size = extent
	cells.resize(size.x*size.y)
	zones.resize(size.x*size.y)
	base = Vector3(FAR,-90,-600+level*600)


func _dig(spot: Vector2i, kind: int, zone: int) -> void:
	_put(spot,kind)
	if spot.x>0 and spot.y>0 and spot.x<size.x-1 and spot.y<size.y-1:
		zones[spot.y*size.x+spot.x] = zone


func _door(spot: Vector2i, way: Vector2i, kind: String, card := 0, room := -1) -> int:
	if door_at.has(spot):
		return door_at[spot]
	var id := doors.size()
	doors.append({"cell":spot,"way":way,"card":card,"room":room,"kind":kind,"id":id})
	door_at[spot] = id
	return id


# ---------------------------------------------------------------- Ebene 1

func roll(value: int) -> void:
	seed_value = value
	for attempt in 240:
		_clean()
		if _roll_site(value+attempt*7919):
			return
	push_error("Anlage: kein Grundriss für %d" % value)


func _clean() -> void:
	cells.clear()
	zones.clear()
	rooms.clear()
	kinds.clear()
	doors.clear()
	door_at.clear()
	teslas.clear()
	chambers.clear()
	drops.clear()
	cards.clear()
	spots.clear()
	holes.clear()
	scenes.clear()
	_grids.clear()
	_order.clear()


func _roll_site(value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	_start(1,Vector2i(96,48))
	var light := LIGHT.duplicate()
	var heavy := HEAVY.duplicate()
	var four := Teams.four(seed_value)
	var halts := HALTS.duplicate()
	while halts.size()>four.filter(func(id): return id not in Teams.PLACED).size():
		var gone: String = halts.pop_at(rng.randi_range(0,halts.size()-1))
		light.erase(gone)
		heavy.erase(gone)
	if "079" not in four:
		light.erase("kern")
	if "087" not in four:
		heavy.erase("treppe")
	if Teams.rat(seed_value):
		heavy.rat = COUNCIL
	for list: Dictionary in [light,heavy]:
		for kind: String in list.keys():
			if rng.randf()>float(CHANCE.get(kind,1.0)):
				list.erase(kind)
	if not EXITS.any(func(kind): return light.has(kind) or heavy.has(kind)):
		var kind: String = EXITS[rng.randi_range(0,2)]
		if LIGHT.has(kind):
			light[kind] = LIGHT[kind]
		else:
			heavy[kind] = HEAVY[kind]
	if light.size()<5 or heavy.size()<4:
		return false
	if not _scatter(rng,light,Rect2i(2,2,42,44),Zone.LIGHT):
		return false
	if not _scatter(rng,heavy,Rect2i(54,2,40,44),Zone.HEAVY):
		return false
	# Zwei Schleusen im Streifen dazwischen, irgendwo oben und irgendwo unten
	var gates := []
	for i in 2:
		var room := Rect2i(46,rng.randi_range(4,16)+i*22,5,5)
		rooms.append(room)
		kinds.append({"kind":"schleuse","name":"Checkpoint %s" % ["A","B"][i],"zone":Zone.CHECK,"high":4.4})
		gates.append(rooms.size()-1)
	for i in rooms.size():
		for y in range(rooms[i].position.y,rooms[i].end.y):
			for x in range(rooms[i].position.x,rooms[i].end.x):
				_dig(Vector2i(x,y),FLOOR,kinds[i].zone)
	if not _connect(rng,gates):
		return false
	for i in gates:
		var room := rooms[i]
		var middle := room.get_center()
		for y in range(room.position.y,room.end.y):
			if y!=middle.y:
				_put(Vector2i(middle.x,y),ROCK)
		_door(middle,Vector2i.RIGHT,"karte",2,i)
	_furnish(rng)
	_break_walls(rng)
	_place_teslas(rng)
	_hall_doors(rng)
	return _check()


func _scatter(rng: RandomNumberGenerator, list: Dictionary, area: Rect2i, zone: int) -> bool:
	var names := list.keys()
	# Große zuerst, sonst passt am Ende nichts mehr. Wo etwas landet, ist reiner Zufall.
	names.sort_custom(func(a,b): return list[a][1]*list[a][2]>list[b][1]*list[b][2])
	for kind: String in names:
		var row: Array = list[kind]
		var found := false
		for attempt in 260:
			var span := Vector2i(row[1],row[2])
			if rng.randf()<0.5:
				span = Vector2i(span.y,span.x)
			var room := Rect2i(Vector2i(rng.randi_range(area.position.x,area.end.x-span.x),rng.randi_range(area.position.y,area.end.y-span.y)),span)
			if rooms.any(func(other: Rect2i): return other.grow(3).intersects(room)):
				continue
			rooms.append(room)
			kinds.append({"kind":"zellen" if kind.begins_with("zellen") else kind,"name":row[0],"zone":zone,"high":row[3]})
			found = true
			break
		if not found:
			return false
	return true


## Gänge suchen sich ihren Weg um die Räume herum. Vorhandene Gänge sind billiger, so entstehen Kreuzungen statt Parallelgänge.
func _connect(rng: RandomNumberGenerator, gates: Array) -> bool:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO,size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for x in size.x:
		for y in size.y:
			grid.set_point_weight_scale(Vector2i(x,y),2.0+rng.randf()*1.6)
	for x in size.x:
		grid.set_point_solid(Vector2i(x,0))
		grid.set_point_solid(Vector2i(x,size.y-1))
	for y in size.y:
		grid.set_point_solid(Vector2i(0,y))
		grid.set_point_solid(Vector2i(size.x-1,y))
		# Zwischen den Zonen geht es nur durch die Schleusen.
		grid.set_point_solid(Vector2i(48,y))
	for room in rooms:
		grid.fill_solid_region(room.grow(1))
	var pairs := []
	for zone in [Zone.LIGHT,Zone.HEAVY]:
		var mine := range(rooms.size()).filter(func(i): return kinds[i].zone==zone)
		var joined := [mine[0]]
		while joined.size()<mine.size():
			var best := []
			var gap := INF
			for i in mine:
				if i in joined:
					continue
				for k in joined:
					var there: float = rooms[i].get_center().distance_squared_to(rooms[k].get_center())
					if there<gap:
						gap = there
						best = [k,i]
			pairs.append(best)
			joined.append(best[1])
		for i in rng.randi_range(1,4):
			var a: int = mine[rng.randi_range(0,mine.size()-1)]
			var b: int = mine[rng.randi_range(0,mine.size()-1)]
			if a!=b:
				pairs.append([a,b])
		for gate: int in gates:
			var near: int = mine[0]
			for i in mine:
				if rooms[i].get_center().distance_squared_to(rooms[gate].get_center())<rooms[near].get_center().distance_squared_to(rooms[gate].get_center()):
					near = i
			pairs.append([near,gate])
	for pair in pairs:
		var from := _mouth(rng,pair[0],rooms[pair[1]].get_center(),grid)
		var to := _mouth(rng,pair[1],rooms[pair[0]].get_center(),grid)
		if from.x<0 or to.x<0:
			return false
		var way := grid.get_id_path(from,to)
		if way.is_empty():
			return false
		var zone: int = Zone.HEAVY if from.x>48 else Zone.LIGHT
		for spot: Vector2i in way:
			if at(spot)==ROCK:
				_dig(spot,FLOOR,zone)
			grid.set_point_weight_scale(spot,1.0)
	return true


## Türfeld vor einem Raum, auf der Seite zum Ziel. Gibt es dort schon eine Tür, wird sie oft mitbenutzt.
func _mouth(rng: RandomNumberGenerator, index: int, goal: Vector2i, grid: AStarGrid2D) -> Vector2i:
	var room := rooms[index]
	var old := doors.filter(func(door): return door.room==index)
	if not old.is_empty() and (old.size()>=3 or rng.randf()<0.45) and kinds[index].kind!="schleuse":
		return old[rng.randi_range(0,old.size()-1)].cell
	var best := Vector2i(-1,-1)
	var side := Vector2i.ZERO
	var rating := INF
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		# Zellentrakte betritt man nur an den Stirnseiten, mitten in den Gang.
		if kinds[index].kind=="zellen" and (way.x==0)==(room.size.x>room.size.y):
			continue
		if kinds[index].kind=="schleuse" and way!=(Vector2i.LEFT if goal.x<room.position.x else Vector2i.RIGHT):
			continue
		var length := room.size.x if way.x==0 else room.size.y
		for step in range(1,length-1):
			var spot := Vector2i(room.position.x+step,room.position.y-1 if way.y<0 else room.end.y) if way.x==0 else Vector2i(room.position.x-1 if way.x<0 else room.end.x,room.position.y+step)
			if kinds[index].kind in ["schleuse","zellen"] and step!=length/2:
				continue
			if spot.x<2 or spot.y<2 or spot.x>size.x-3 or spot.y>size.y-3 or grid.is_point_solid(spot+way):
				continue
			if doors.any(func(door): return door.cell!=spot and absi(door.cell.x-spot.x)+absi(door.cell.y-spot.y)<3):
				continue
			var value := spot.distance_to(goal)+rng.randf()*5.0
			if value<rating:
				rating = value
				best = spot
				side = way
	if best.x<0:
		return old[0].cell if not old.is_empty() else best
	grid.set_point_solid(best,false)
	_door(best,side,"knopf",0,index)
	return best


# ---------------------------------------------------------------- Einrichtung und besondere Orte

func _find(kind: String) -> int:
	for i in kinds.size():
		if kinds[i].kind==kind:
			return i
	return -1


## Felder an der Wand, nicht vor Türen, zufällig gemischt.
func _wall_cells(rng: RandomNumberGenerator, room: Rect2i) -> Array:
	var list := []
	for y in range(room.position.y,room.end.y):
		for x in range(room.position.x,room.end.x):
			var spot := Vector2i(x,y)
			if (x==room.position.x or y==room.position.y or x==room.end.x-1 or y==room.end.y-1) and _free(spot):
				list.append(spot)
	for i in range(list.size()-1,0,-1):
		var k := rng.randi_range(0,i)
		var swap = list[i]
		list[i] = list[k]
		list[k] = swap
	return list


func _free(spot: Vector2i) -> bool:
	if at(spot)!=FLOOR or scenes.has(spot):
		return false
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if door_at.has(spot+way):
			return false
	return true


func _put_scene(spot: Vector2i, what: String) -> bool:
	if not _free(spot):
		return false
	scenes[spot] = what
	return true


func _furnish(rng: RandomNumberGenerator) -> void:
	spots = {"spawn":[],"blocks":[],"power":[],"guards":[],"gore":[]}
	for i in rooms.size():
		var room := rooms[i]
		var kind: String = kinds[i].kind
		var middle := room.get_center()
		match kind:
			"zellen":
				_cells(room,i)
			"buero":
				for y in range(room.position.y+1,room.end.y-1,2):
					for x in range(room.position.x+1,room.end.x-1,2):
						_put_scene(Vector2i(x,y),"schreibtisch")
			"garten":
				for y in range(room.position.y+1,room.end.y-1):
					for x in range(room.position.x+1,room.end.x-1):
						if (x-room.position.x)%3!=0 and (y-room.position.y)%3!=0:
							_put_scene(Vector2i(x,y),"beet")
			"kantine":
				for y in range(room.position.y+1,room.end.y-1,2):
					for x in range(room.position.x+1,room.end.x-1,2):
						_put_scene(Vector2i(x,y),"tisch")
			"server":
				for y in range(room.position.y+1,room.end.y-1,2):
					for x in range(room.position.x+1,room.end.x-1):
						_put_scene(Vector2i(x,y),"server")
			"halt_a","halt_b","halt_c","halt_x","halt_y":
				_chamber(rng,room,i,kind in ["halt_x","halt_y"])
			"abgrund":
				_abyss(rng,room)
			"waffen","rat","archiv":
				for door in doors:
					if door.room==i:
						door.kind = "karte"
						door.card = {"waffen":3,"rat":5,"archiv":2}[kind]
				if kind=="rat":
					spots.council = middle
					_put_scene(middle+Vector2i(0,-1),"thron")
			"klinik","labor","op":
				for x in range(room.position.x+2,room.end.x-2):
					_put_scene(Vector2i(x,middle.y),"labortisch")
			"bahn":
				spots.train = middle
				var long := room.size.x>=room.size.y
				for step in (room.size.x if long else room.size.y):
					var spot := Vector2i(room.position.x+step,room.position.y) if long else Vector2i(room.position.x,room.position.y+step)
					if not Rect2i(spot-Vector2i.ONE,Vector2i.ONE*3).intersects(Rect2i(-9,-9,1,1)) and _free(spot):
						scenes[spot] = "gleis_x" if long else "gleis_z"
			"gate":
				spots.gate = middle
				scenes[middle] = "aufzug"
			"schacht":
				spots.silo = middle
				scenes[middle] = "aufzug"
			"pumpe":
				spots.manhole = middle
				scenes[middle] = "gully"
			"kern":
				spots.ai = middle
				scenes[middle] = "rechner"
			"uhrwerk":
				spots.clock = middle
				scenes[middle] = "uhrwerk"
			"treppe":
				spots.stairs = middle
				scenes[middle] = "luke"
			"strom":
				scenes[middle] = "generator"
			"ofen":
				scenes[middle] = "ofen"
			"blut","blut_b":
				spots.gore.append(middle)
		if _find("bahn")>=0 and spots.power.size()<3 and kinds[i].zone!=Zone.CHECK and kind not in ["bahn","rat","waffen","archiv"] and not chambers.any(func(chamber): return chamber.room==i) and (rng.randf()<0.45 or i>rooms.size()-8 and spots.power.is_empty()):
			var wall := _wall_cells(rng,room)
			if not wall.is_empty():
				scenes[wall[0]] = "hebel"
				spots.power.append(wall[0])
		# Wände füllen und Beute verteilen
		var deco: Array = {"lager":["kisten","kisten","regal"],"waffen":["waffenschrank","kisten"],"archiv":["regal"],"klinik":["bett","schrank"],"labor":["schrank","bett"],"kantine":["automat","kisten"],
			"buero":["regal","automat"],"server":["server"],"kern":["server"],"treppe":["regal","kisten"],"strom":["rohr","kisten"],"pumpe":["rohr"],"bahn":["kisten"],"gate":["kisten"],"schacht":["rohr"],"rat":["regal"],"garten":["beet"],"schlaf":["bett","bett","schrank"],"dusche":["rohr"],"ofen":["kisten","rohr"],"op":["schrank"],"leer_a":["kisten"],"blut_b":["bett"]}.get(kind,[])
		if not deco.is_empty():
			var wall := _wall_cells(rng,room)
			for n in mini(wall.size(),(room.size.x+room.size.y)/2):
				_put_scene(wall[n],deco[n%deco.size()])
		var tier: int = {"waffen":3,"rat":3,"archiv":2,"klinik":2,"labor":1,"server":2,"lager":1,"buero":1}.get(kind,1 if kinds[i].zone==Zone.HEAVY else 0)
		for n in rng.randi_range(0,2)+{"waffen":6,"rat":5,"lager":4,"buero":4,"archiv":4,"klinik":4,"labor":3,"schleuse":-3,"gate":-1,"schacht":-1}.get(kind,2):
			var spot := _inside(rng,room)
			if spot.x>=0:
				drops.append([spot,tier])
		if kind in ["schleuse","waffen","buero","strom","gate","klinik"]:
			var post := _inside(rng,room)
			if post.x>=0:
				spots.guards.append(post)


func _inside(rng: RandomNumberGenerator, room: Rect2i) -> Vector2i:
	for attempt in 24:
		var spot := room.position+Vector2i(rng.randi_range(0,room.size.x-1),rng.randi_range(0,room.size.y-1))
		if at(spot)==FLOOR and not scenes.has(spot) and not door_at.has(spot) and not chambers.any(func(chamber): return chamber.area.has_point(spot)):
			return spot
	return Vector2i(-1,-1)


## Zellen an beiden Längsseiten, jede ein Feld breit mit Gittertür und Bett, dazwischen der Gang.
func _cells(room: Rect2i, _index: int) -> void:
	var long := room.size.x>=room.size.y
	var block := []
	for side: int in [-1,1]:
		var inward := Vector2i(0,-side) if long else Vector2i(-side,0)
		for step in (room.size.x if long else room.size.y):
			var back := Vector2i(room.position.x+step,room.end.y-1 if side>0 else room.position.y) if long else Vector2i(room.end.x-1 if side>0 else room.position.x,room.position.y+step)
			if step%2==0:
				scenes[back] = "wand"
				scenes[back+inward] = "wand"
			else:
				spots.spawn.append(back)
				block.append(back)
				_door(back+inward,-inward,"zelle",0,-1)
	spots.blocks.append(block)


## Hinteres Drittel als Zelle hinter Panzerglas; die Tür darin geht mit Karte auf oder wenn der Insasse ausbricht.
func _chamber(rng: RandomNumberGenerator, room: Rect2i, index: int, heavy: bool) -> void:
	var best := Vector2i.RIGHT
	var fewest := 99
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if (room.size.x if way.x!=0 else room.size.y)<(7 if room.size.x!=room.size.y else 6):
			continue
		var bad := 0
		for door in doors:
			if door.room!=index:
				continue
			var inner: Vector2i = door.cell-door.way
			var deep: int = (room.end.x-1-inner.x if way.x>0 else inner.x-room.position.x) if way.x!=0 else (room.end.y-1-inner.y if way.y>0 else inner.y-room.position.y)
			if deep<=3:
				bad += 1
		if bad<fewest:
			fewest = bad
			best = way
	var area := Rect2i(room.position,room.size)
	if best.x>0: area.position.x = room.end.x-3
	if best.y>0: area.position.y = room.end.y-3
	if best.x!=0: area.size.x = 3
	else: area.size.y = 3
	var line := []
	if best.x!=0:
		var x := area.position.x-1 if best.x>0 else area.end.x
		for y in range(room.position.y,room.end.y): line.append(Vector2i(x,y))
	else:
		var y := area.position.y-1 if best.y>0 else area.end.y
		for x in range(room.position.x,room.end.x): line.append(Vector2i(x,y))
	# Türen, die in die Zelle führen würden, verschließt der Insassenschutz.
	for door in doors:
		if door.room==index and (area.has_point(door.cell-door.way) or (door.cell-door.way) in line):
			door.kind = "karte"
			door.card = 4 if heavy else 3
	var gap := rng.randi_range(1,line.size()-2)
	for i in line.size():
		if i!=gap:
			scenes[line[i]] = "tor_x" if heavy else ("fenster" if i>0 and i<line.size()-1 else "wand")
	var id := _door(line[gap],best,"halt",4 if heavy else 2,-1)
	chambers.append({"room":index,"cell":area.get_center(),"area":area,"door":id,"heavy":heavy,"number":rng.randi_range(1100,9899)})
	drops.append([area.get_center()+(Vector2i(0,1) if best.x!=0 else Vector2i(1,0)),3])


func _abyss(rng: RandomNumberGenerator, room: Rect2i) -> void:
	var keep := {}
	var middle := room.get_center()
	for x in range(-1,2):
		for y in range(-1,2):
			keep[middle+Vector2i(x,y)] = true
	for door in doors:
		if not room.has_point(door.cell-door.way):
			continue
		var spot: Vector2i = door.cell-door.way
		var first := rng.randf()<0.5
		while spot!=middle:
			keep[spot] = true
			var gap := middle-spot
			if gap.x!=0 and (first or gap.y==0):
				spot.x += signi(gap.x)
			else:
				spot.y += signi(gap.y)
	for y in range(room.position.y,room.end.y):
		for x in range(room.position.x,room.end.x):
			if not keep.has(Vector2i(x,y)):
				_put(Vector2i(x,y),VOID)


## Löcher in den Wänden: Abkürzungen zwischen Räumen, die sonst nicht nebeneinander aufgehen. Ganz selten von leicht nach schwer.
func _break_walls(rng: RandomNumberGenerator) -> void:
	var made := 0
	var goal := rng.randi_range(0,4)
	for attempt in 300:
		if made>=goal:
			break
		var from := rooms[rng.randi_range(0,rooms.size()-3)]
		var way: Vector2i = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][rng.randi_range(0,3)]
		var spot := Vector2i(rng.randi_range(from.position.x+1,from.end.x-2),rng.randi_range(from.position.y+1,from.end.y-2))
		while from.has_point(spot+way):
			spot += way
		if not _free(spot) or chambers.any(func(chamber): return chamber.area.has_point(spot)):
			continue
		var tunnel := []
		var here := spot+way
		while tunnel.size()<9 and at(here)==ROCK and here.x>1 and here.y>1 and here.x<size.x-2 and here.y<size.y-2:
			tunnel.append(here)
			here += way
		if tunnel.is_empty() or tunnel.size()>8 or not _free(here) or chambers.any(func(chamber): return chamber.area.has_point(here)) or room_at(here)<0 or kinds[room_at(here)].kind in ["waffen","rat","archiv","schleuse"] or kinds[room_at(spot)].kind in ["waffen","rat","archiv","schleuse"]:
			continue
		if (spot.x<48)!=(here.x<48) and rng.randf()>0.15:
			continue
		for cell_there: Vector2i in tunnel:
			_dig(cell_there,FLOOR,Zone.HOLE)
			holes[cell_there] = way
		made += 1


func _place_teslas(rng: RandomNumberGenerator) -> void:
	var most := rng.randi_range(0,4)
	for attempt in 500:
		if teslas.size()>=most:
			return
		var spot := Vector2i(rng.randi_range(52,size.x-3),rng.randi_range(2,size.y-3))
		if at(spot)!=FLOOR or room_at(spot)>=0 or door_at.has(spot) or zone_at(spot)!=Zone.HEAVY or teslas.any(func(gate): return gate[0].distance_to(spot)<9.0):
			continue
		for way: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
			var side := Vector2i(way.y,way.x)
			if at(spot+way)==FLOOR and at(spot-way)==FLOOR and at(spot+side)==ROCK and at(spot-side)==ROCK and not door_at.has(spot+way) and not door_at.has(spot-way):
				teslas.append([spot,way])
				break


## Türen quer im Gang, damit man Verfolger aussperren kann und nie weiß, was dahinter steht.
func _hall_doors(rng: RandomNumberGenerator) -> void:
	var goal := rng.randi_range(6,16)
	var made := 0
	for attempt in 900:
		if made>=goal:
			return
		var spot := Vector2i(rng.randi_range(2,size.x-3),rng.randi_range(2,size.y-3))
		if at(spot)!=FLOOR or room_at(spot)>=0 or zone_at(spot)==Zone.HOLE or door_at.has(spot) or teslas.any(func(gate): return gate[0].distance_to(spot)<2.5) or doors.any(func(door): return door.cell.distance_to(spot)<4.5):
			continue
		for way: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
			var side := Vector2i(way.y,way.x)
			if at(spot+way)==FLOOR and at(spot-way)==FLOOR and at(spot+side)==ROCK and at(spot-side)==ROCK:
				_door(spot,way,"knopf",0,-1)
				made += 1
				break


## Jeder wichtige Ort muss vom Zellentrakt aus erreichbar sein. Möbel, die im Weg stehen, fliegen raus.
func _check() -> bool:
	if spots.spawn.is_empty() or spots.has("train") and spots.power.is_empty():
		return false
	var goals: Array = spots.power+spots.spawn
	for key in ["manhole","gate","silo","train","ai","clock","stairs"]:
		if spots.has(key):
			goals.append(spots[key])
	for door in doors:
		goals.append(door.cell)
	for round in 3:
		var steps := walk_from(spots.spawn[0])
		var missing := goals.filter(func(goal): return not steps.has(goal) and not [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT].any(func(way): return steps.has(goal+way)))
		if missing.is_empty():
			drops = drops.filter(func(drop): return steps.has(drop[0]))
			spots.guards = spots.guards.filter(func(post): return steps.has(post))
			return drops.size()>14 and _far_start() and _deal_cards()
		for goal: Vector2i in missing:
			for x in range(-2,3):
				for y in range(-2,3):
					var spot := goal+Vector2i(x,y)
					if scenes.get(spot,"") in ["schreibtisch","beet","tisch","server","kisten","regal","waffenschrank","bett","schrank","ofen","labortisch","automat","rohr","wand"]:
						scenes.erase(spot)
	return false


## Der Spieler wacht im Trakt auf, der am weitesten von allen Ausgängen weg liegt. Reicht das nicht, wird neu gewürfelt.
func _far_start() -> bool:
	var best := []
	var record := -1
	for block: Array in spots.blocks:
		var steps := walk_from(block[0])
		var nearest := 999
		for key in ["manhole","train","gate"]:
			if spots.has(key):
				nearest = mini(nearest,places(steps,spots[key]))
		if nearest>record:
			record = nearest
			best = block
	if record<FAR_OFF or spots.blocks.size()<3 or spots.spawn.size()<MOST_PRISONERS+4:
		return false
	spots.blocks.erase(best)
	spots.blocks.push_front(best)
	spots.spawn = spots.blocks.reduce(func(all,block): return all+block,[])
	return true


## Räume und gerade Gangstücke auf dem kürzesten Weg von dort, wo steps (walk_from) anfängt, bis to.
func places(steps: Dictionary, to: Vector2i) -> int:
	var spot := to
	for way: Vector2i in [Vector2i.ZERO,Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if steps.has(to+way):
			spot = to+way
			break
	if not steps.has(spot):
		return 999
	var count := 0
	var room := -5
	var last := Vector2i.ZERO
	while int(steps[spot])>0:
		var way := last
		if way==Vector2i.ZERO or int(steps.get(spot+way,99999))!=int(steps[spot])-1:
			for test: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				if int(steps.get(spot+test,99999))==int(steps[spot])-1:
					way = test
					break
		spot += way
		var here := room_at(spot)
		if here!=room or here<0 and way!=last:
			count += 1
		room = here
		last = way
	return count


## Ausweise so verteilen, dass man jede Stufe erreicht, bevor man sie braucht: 2 in der leichten Zone, 3 hinter 2, 4 hinter 3.
func _deal_cards() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value+5
	for level in [2,3,4]:
		var free := reach(level-1)
		var list := drops.filter(func(drop): return free.has(drop[0]) and (level<3 or drop[0].x>48))
		if list.size()<3:
			return false
		for i in ([2,2,1][level-2] if level<4 or rng.randf()<0.5 else 0):
			cards.append([list[rng.randi_range(0,list.size()-1)][0],level])
	return not spots.has("manhole") or near(reach(1),spots.manhole)


## Alles, was man mit einem Ausweis dieser Stufe zu Fuß erreicht.
func reach(card: int) -> Dictionary:
	var shut := {}
	for door in doors:
		if int(door.card)>card and not scenes.has(door.cell):
			shut[door.cell] = "zu"
	scenes.merge(shut)
	var free := walk_from(spots.spawn[0])
	for spot in shut:
		scenes.erase(spot)
	return free


static func near(steps: Dictionary, spot: Vector2i) -> bool:
	return [Vector2i.ZERO,Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT].any(func(way): return steps.has(spot+way))


func walk_from(from: Vector2i) -> Dictionary:
	var steps := {from:0}
	var edge := [from]
	while not edge.is_empty():
		var next := []
		for here: Vector2i in edge:
			for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				if roomy(here+way) and not steps.has(here+way):
					steps[here+way] = int(steps[here])+1
					next.append(here+way)
		edge = next
	return steps


# ---------------------------------------------------------------- Ebene 2 und 3

func roll_silo(value: int) -> void:
	seed_value = value
	_clean()
	var rng := RandomNumberGenerator.new()
	rng.seed = value+31
	_start(2,Vector2i(34,24))
	var hall := Rect2i(rng.randi_range(12,17),4,13,13)
	var lift := Rect2i(3,rng.randi_range(4,14),5,5)
	for entry in [[lift,"schacht","Aufzug",4.0],[hall,"silo","Raketensilo",12.0]]:
		rooms.append(entry[0])
		kinds.append({"kind":entry[1],"name":entry[2],"zone":Zone.SILO,"high":entry[3]})
		for y in range(entry[0].position.y,entry[0].end.y):
			for x in range(entry[0].position.x,entry[0].end.x):
				_dig(Vector2i(x,y),FLOOR,Zone.SILO)
	var row := lift.get_center().y
	for x in range(lift.end.x,hall.position.x):
		_dig(Vector2i(x,row),FLOOR,Zone.SILO)
	_door(Vector2i(lift.end.x,row),Vector2i.RIGHT,"knopf",0,0)
	_door(Vector2i(hall.position.x-1,row),Vector2i.LEFT,"karte",4,1)
	var middle := hall.get_center()
	for y in range(-4,5):
		for x in range(-4,5):
			if Vector2(x,y).length()<4.3 and not (y==0 and x<0 or absi(x)<=1 and absi(y)<=1):
				_put(middle+Vector2i(x,y),VOID)
	scenes[middle] = "rakete"
	scenes[lift.get_center()] = "aufzug"
	spots = {"gore":[],"lift":lift.get_center(),"warhead":middle+Vector2i(-1,0),"guards":[hall.position+Vector2i(1,1),hall.end-Vector2i(2,2)],"spawn":[],"power":[]}
	spots.storm = middle+Vector2i(5,0)
	scenes[spots.storm] = "blitzstand"
	for i in 5:
		var spot := _inside(rng,hall)
		if spot.x>=0:
			drops.append([spot,3])


## Nachts im Freien: Mauern, Türme, Deckung aus Containern. Auf der anderen Seite steht das Tor offen.
func roll_yard(value: int) -> void:
	seed_value = value
	_clean()
	var rng := RandomNumberGenerator.new()
	rng.seed = value+77
	_start(3,Vector2i(38,30))
	for y in range(2,28):
		for x in range(2,36):
			_dig(Vector2i(x,y),FLOOR,Zone.YARD)
	var from := Vector2i(4,rng.randi_range(6,23))
	var to := Vector2i(33,rng.randi_range(6,23))
	for i in 46:
		var spot := Vector2i(rng.randi_range(8,31),rng.randi_range(3,26))
		if maxi(absi(spot.x-from.x),absi(spot.y-from.y))>2 and maxi(absi(spot.x-to.x),absi(spot.y-to.y))>2 and _free(spot):
			scenes[spot] = ["container","container","mauer","lkw","kisten"][rng.randi_range(0,4)]
	scenes[from] = "aufzug"
	scenes[to] = "ausgang"
	for corner: Vector2i in [Vector2i(3,3),Vector2i(34,3),Vector2i(3,26),Vector2i(34,26)]:
		scenes[corner] = "turm"
	spots = {"gore":[],"lift":from,"exit":to,"spawn":[],"power":[],"guards":[Vector2i(18,5),Vector2i(20,24),Vector2i(28,14)]}
	var steps := walk_from(from+Vector2i.RIGHT)
	if not steps.has(to+Vector2i.LEFT):
		for x in range(from.x+1,to.x+1):
			for y in range(mini(from.y,to.y),maxi(from.y,to.y)+1):
				if (y==from.y or x==to.x-1) and scenes.get(Vector2i(x,y),"") in ["container","mauer","lkw","kisten"]:
					scenes.erase(Vector2i(x,y))


## Das Treppenhaus selbst baut wonders.gd; hier steht nur, wo es liegt.
func roll_stairs(value: int) -> void:
	seed_value = value
	_clean()
	_start(4,Vector2i(6,6))
	spots = {"gore":[],"lift":Vector2i(2,2),"spawn":[],"power":[],"guards":[]}
