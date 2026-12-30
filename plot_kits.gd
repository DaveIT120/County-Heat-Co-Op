extends RefCounted
## Fertige Baupläne fürs Grundstück und eigene gespeicherte. Ein Plan: {"parts": [Teil…], "digs": [[Rect2 in Metern, Tiefe in m]]},
## alles relativ zur Mitte. Eigene Pläne liegen in user://bauplaene.

const Parts := preload("res://plot_parts.gd")
const FOLDER := "user://bauplaene"
const FLOOR := 0.05
const LEVEL := Parts.LEVEL
const KITS := {
	"villa":["Villa mit Tiefgarage","20 Stellplätze unten, zwei Etagen, Aufzug, Pool, Zaun und Schiebetor",44],
	"tower":["Hochhaus","16 Etagen mit Aufzug, Treppe und Hubschrauberplatz",30],
	"bungalow":["Bungalow","Fünf Zimmer auf einer Ebene, Terrasse und Hecke",30],
	"hall":["Säulenhalle","Dach nur auf Säulen, ganz ohne Wände",30],
	"bunker":["Unterirdischer Bunker","Drei Räume unter der Erde mit Lüftungsschacht und Aufzug",30],
}
const PLASTER := [1,Color("#efe9dc"),0,Color.WHITE,1.0]
const DARK := [2,Color("#4a5055"),0,Color.WHITE,1.0]
const CONCRETE := [2,Color("#a9a9a4"),0,Color.WHITE,1.0]
const OAK := [5,Color("#a5784f"),0,Color.WHITE,1.0]
const TILE := [6,Color("#e6e3da"),0,Color.WHITE,1.0]
const MARBLE := [7,Color("#ece8de"),0,Color.WHITE,1.0]


static func level_y(level: int) -> float:
	return level*LEVEL+FLOOR


static func wall(a: Vector2, b: Vector2, y: float, look: Array, holes := [], high := 3.0, thick := 0.2, kind := "wall") -> Dictionary:
	var middle := (a+b)*0.5
	var part := Parts.fresh(kind,Vector3(middle.x,y,middle.y),atan2(-(b.y-a.y),b.x-a.x),Vector3(a.distance_to(b),high,thick),look)
	if not holes.is_empty():
		part.holes = holes
	return part


static func hole(kind: String, x: float, wide := 0.0, high := 0.0, sill := -1.0) -> Array:
	var row: Dictionary = Parts.OPENINGS[kind]
	return [kind,x,row.sill if sill<0.0 else sill,wide if wide>0.0 else row.size.x,high if high>0.0 else row.size.y,false]


## Boden, dessen Oberseite auf y liegt.
static func slab(area: Rect2, top: float, look: Array, thick := 0.2, kind := "slab") -> Dictionary:
	var middle := area.get_center()
	var part := Parts.fresh(kind,Vector3(middle.x,top-thick,middle.y),0.0,Vector3(area.size.x,thick,area.size.y),look)
	if kind=="slab":
		part.looks = {3:PLASTER if top>0.5 or top<-1.0 else CONCRETE}
	return part


static func ring(area: Rect2, y: float, look: Array, gaps := {}, high := 3.0, kind := "wall", thick := 0.2) -> Array:
	var p := area.position
	var e := area.end
	var list := []
	# Seiten: 0 vorn (+z), 1 hinten, 2 rechts, 3 links. Ecken schließen bündig.
	var t := thick*0.5
	for side in [[Vector2(p.x,e.y-t),Vector2(e.x,e.y-t)],[Vector2(e.x,p.y+t),Vector2(p.x,p.y+t)],[Vector2(e.x-t,e.y-thick),Vector2(e.x-t,p.y+thick)],[Vector2(p.x+t,p.y+thick),Vector2(p.x+t,e.y-thick)]]:
		list.append(wall(side[0],side[1],y,look,gaps.get(list.size(),[]),high,thick,kind))
	return list


static func make(id: String, size: int) -> Dictionary:
	var half := size*0.5
	match id:
		"villa": return _villa(half)
		"tower": return _tower(half)
		"bungalow": return _bungalow(half)
		"hall": return _hall(half)
		"bunker": return _bunker(half)
	return {"parts":[],"digs":[]}


static func _yard(half: float, list: Array, kind := "fence", gate := 6.0) -> void:
	var u := half-0.4
	var g := gate*0.5
	list.append(wall(Vector2(-u,u),Vector2(-g,u),0.0,Parts.look_of(kind),[],Parts.KINDS[kind].size.y,Parts.KINDS[kind].size.z,kind))
	list.append(wall(Vector2(g,u),Vector2(u,u),0.0,Parts.look_of(kind),[],Parts.KINDS[kind].size.y,Parts.KINDS[kind].size.z,kind))
	for side in [[Vector2(u,u),Vector2(u,-u)],[Vector2(u,-u),Vector2(-u,-u)],[Vector2(-u,-u),Vector2(-u,u)]]:
		list.append(wall(side[0],side[1],0.0,Parts.look_of(kind),[],Parts.KINDS[kind].size.y,Parts.KINDS[kind].size.z,kind))
	list.append(Parts.fresh("gate",Vector3(0,0.0,u),0.0,Vector3(gate,2.2,0.12)))


static func _lamps(list: Array, area: Rect2, y: float, across: int, deep: int) -> void:
	for i in across:
		for j in deep:
			var at := area.position+area.size*Vector2((i+0.5)/across,(j+0.5)/deep)
			list.append(Parts.fresh("lamp",Vector3(at.x,y-0.09,at.y)))


static func _villa(half: float) -> Dictionary:
	var list := []
	# Auf Grundstücken mit ungerader halber Kante liegen die Bodenzellen um einen Meter versetzt.
	var o := 1.0 if int(half)%2==1 else 0.0
	var house := Rect2(-16+o,-20+o,32,18)
	var below := level_y(-1)
	var digs := [[house,3.5],[Rect2(8+o,-2+o,8,16),3.5]]
	# Tiefgarage
	list.append(slab(Rect2(house.position,house.size),below,CONCRETE))
	list.append(slab(Rect2(8+o,-2+o,8,16),below,CONCRETE))
	list.append_array(ring(house,below,CONCRETE,{0:[["arch",12.0,0.0,7.2,3.0,false]]}))
	for side in [8.1,15.9]:
		list.append(wall(Vector2(side+o,-2+o),Vector2(side+o,14+o),below,CONCRETE,[],3.15))
	list.append(Parts.fresh("ramp",Vector3(12+o,below,6+o),0.0,Vector3(7.4,3.2,16.0),DARK))
	list[-1].yaw = PI
	# Zwölf Plätze hinten, acht vorn neben der Rampe.
	for i in 20:
		var back := i<12
		list.append(Parts.fresh("slot",Vector3(-14.3+o+(i if back else i-12)*2.6,below,(-17.0 if back else -4.9)+o),0.0 if back else PI,Vector3(2.6,0.03,5.4)))
	for x in [-8.0,0.0,8.0]:
		for z in [-14.0,-7.9]:
			list.append(Parts.fresh("post",Vector3(x+o,below,z+o),0.0,Vector3(0.4,3.0,0.4),CONCRETE))
	_lamps(list,house,below+3.0,4,2)
	# Erdgeschoss
	list.append(slab(house,FLOOR,MARBLE))
	list.append(Parts.fresh("elevator",Vector3(-14.5+o,below,-9.4+o),PI*0.5,Vector3(2.4,9.6,2.4),PLASTER))
	var wide := [hole("pane",-10.0,4.0),hole("pane",-4.5,4.0),hole("door_double",0.0),hole("pane",4.5,4.0),hole("pane",10.0,4.0)]
	var sides := [hole("window",-5.0,2.0,1.6),hole("window",0.0,2.0,1.6),hole("window",5.0,2.0,1.6)]
	var rear := [hole("pane",-10.0,5.0),hole("door_glass",-2.0),hole("window",3.0,2.0,1.6),hole("window",9.0,2.0,1.6)]
	list.append_array(ring(house,FLOOR,PLASTER,{0:wide,1:rear,2:sides,3:[hole("window",6.5,1.4,1.4)]}))
	list.append(wall(Vector2(-4+o,-19.8+o),Vector2(-4+o,-2.2+o),FLOOR,PLASTER,[hole("arch",0.0,3.0),hole("door",6.0)]))
	list.append(wall(Vector2(4+o,-19.8+o),Vector2(4+o,-2.2+o),FLOOR,PLASTER,[hole("arch",-5.5,2.4),hole("door",5.0)]))
	list.append(wall(Vector2(4.1+o,-11+o),Vector2(15.8+o,-11+o),FLOOR,PLASTER,[hole("door",-3.0)]))
	list.append(Parts.fresh("stairs",Vector3(0.8+o,FLOOR,-14.0+o),0.0,Vector3(2.0,3.2,5.4),OAK))
	_lamps(list,house,level_y(1)-0.2,4,2)
	# Obergeschoss
	var up := level_y(1)
	list.append(slab(house,up,OAK))
	list.append_array(ring(house,up,PLASTER,{0:[hole("window",-11.0,2.0,1.6),hole("window",-6.0,2.0,1.6),hole("door_glass",0.0),hole("window",6.0,2.0,1.6),hole("window",11.0,2.0,1.6)],1:sides,2:sides,3:[hole("window",6.5,1.4,1.4)]}))
	list.append(slab(Rect2(-4+o,-2+o,8,3),up,TILE))
	for piece in [[Vector2(-4+o,1+o),Vector2(4+o,1+o)],[Vector2(-4+o,-2+o),Vector2(-4+o,1+o)],[Vector2(4+o,1+o),Vector2(4+o,-2+o)]]:
		list.append(wall(piece[0],piece[1],up,Parts.look_of("railing"),[],1.05,0.06,"railing"))
	for x in [-3.7,3.7]:
		list.append(Parts.fresh("pillar",Vector3(x+o,0.0,0.7+o),0.0,Vector3(0.4,3.05,0.4),MARBLE))
	for x in [-5.0,5.0]:
		list.append(wall(Vector2(x+o,-19.8+o),Vector2(x+o,-2.2+o),up,PLASTER,[hole("door",5.0)]))
	list.append(wall(Vector2(5.1+o,-11+o),Vector2(15.8+o,-11+o),up,PLASTER,[hole("door",-4.0)]))
	_lamps(list,house,up+3.0,4,2)
	list.append(slab(Rect2(house.position,house.size).grow(0.4),up+3.2,PLASTER))
	list.append(Parts.fresh("roof_hip",Vector3(house.get_center().x,up+3.2,house.get_center().y),0.0,Vector3(33.0,3.4,19.0),[9,Color("#4a5560"),0,Color.WHITE,1.0]))
	# Garten
	list.append(slab(Rect2(-2+o,-2+o,4,half+1.6-o),0.05,[15,Color("#a19c90"),0,Color.WHITE,1.0],0.05,"path"))
	list.append(slab(Rect2(8+o,14+o,8,half-14.4-o),0.05,[15,Color("#7d7a74"),0,Color.WHITE,1.0],0.05,"path"))
	list.append(slab(Rect2(2+o,half-7.0,6.2,4),0.05,[15,Color("#7d7a74"),0,Color.WHITE,1.0],0.05,"path"))
	digs.append([Rect2(-16+o,4+o,10,6),2.0])
	list.append(Parts.fresh("pool",Vector3(-11+o,-1.97,7+o),0.0,Vector3(10,2.0,6)))
	for spot in [Vector2(-18,14),Vector2(18.5,4),Vector2(-19,-6),Vector2(5,8)]:
		list.append(Parts.fresh("palm" if spot.x<0 else "tree",Vector3(spot.x+o,0,spot.y+o)))
	for z in [2.0,8.0,14.0]:
		for x in [-2.8,2.8]:
			list.append(Parts.fresh("lantern",Vector3(x+o,0,z+o)))
	_yard(half,list)
	return {"parts":list,"digs":digs}


static func _tower(half: float) -> Dictionary:
	var list := []
	var area := Rect2(-9,-10,18,18)
	var levels := 16
	for n in levels:
		var y := level_y(n)
		list.append(slab(area,y,MARBLE if n==0 else [13,Color("#59636b"),0,Color.WHITE,1.0]))
		var gaps := {0:[hole("door_double",0.0)]} if n==0 else {}
		list.append_array(ring(area,y,[8,Color("#30383d"),0,Color.WHITE,1.0],gaps,3.0,"glasswall",0.14))
		for x in [-5.0,5.0]:
			for z in [-6.0,4.0]:
				list.append(Parts.fresh("post",Vector3(x,y,z),0.0,Vector3(0.5,3.0,0.5),CONCRETE))
		list.append(Parts.fresh("stairs",Vector3(3.0,y,-6.0),0.0,Vector3(1.6,3.2,4.8),CONCRETE))
		list.append(Parts.fresh("lamp",Vector3(-4.0,y+2.91,3.0),0.0,Vector3(1.8,0.08,0.4)))
		list.append(Parts.fresh("lamp",Vector3(4.0,y+2.91,3.0),0.0,Vector3(1.8,0.08,0.4)))
	var top := level_y(levels)
	list.append(slab(area.grow(0.3),top,CONCRETE))
	list.append(Parts.fresh("elevator",Vector3(-3.0,FLOOR,-7.6),0.0,Vector3(2.6,LEVEL*(levels+1),2.6),DARK))
	list.append(Parts.fresh("helipad",Vector3(2.5,top,1.5),0.0,Vector3(12,0.12,12)))
	list.append_array(ring(area,top,[8,Color("#c6cbce"),0,Color.WHITE,1.0],{},1.05,"railing",0.06))
	list.append(slab(Rect2(-3,8,6,half-8.4),0.05,[15,Color("#a19c90"),0,Color.WHITE,1.0],0.05,"path"))
	_yard(half,list,"planks",5.0)
	return {"parts":list,"digs":[]}


static func _bungalow(half: float) -> Dictionary:
	var list := []
	var area := Rect2(-9,-12,18,14)
	var brick := [3,Color("#9a4f3a"),0,Color.WHITE,1.0]
	list.append(slab(area,FLOOR,OAK))
	list.append(slab(Rect2(-9,2,18,4),FLOOR,[4,Color("#9a7550"),0,Color.WHITE,1.0]))
	list.append_array(ring(area,FLOOR,brick,{0:[hole("pane",-5.5,3.6),hole("door",0.0),hole("pane",5.5,3.6)],1:[hole("window",-5.0),hole("window",0.0),hole("window",5.0)],2:[hole("window",-3.0),hole("window",3.0)],3:[hole("window",-3.0),hole("window",3.0)]}))
	list.append(wall(Vector2(-8.8,-5.5),Vector2(8.8,-5.5),FLOOR,PLASTER,[hole("door",-6.0),hole("door",0.0),hole("door",6.0)]))
	for x in [-3.0,3.0]:
		list.append(wall(Vector2(x,-11.8),Vector2(x,-5.6),FLOOR,PLASTER))
	list.append(wall(Vector2(2.6,-5.4),Vector2(2.6,1.8),FLOOR,PLASTER,[hole("arch",1.5,2.2)]))
	for x in [-8.7,-3.0,3.0,8.7]:
		list.append(Parts.fresh("post",Vector3(x,FLOOR,5.7),0.0,Vector3(0.2,3.0,0.2),[4,Color("#6f4a30"),0,Color.WHITE,1.0]))
	_lamps(list,area,level_y(1)-0.2,3,2)
	list.append(slab(Rect2(-9.5,-12.5,19,19),level_y(1),PLASTER))
	list.append(Parts.fresh("roof_gable",Vector3(0,level_y(1),-3),0.0,Vector3(19,3.0,19)))
	list.append(slab(Rect2(-1,6,2,half-6.4),0.05,[15,Color("#a19c90"),0,Color.WHITE,1.0],0.05,"path"))
	for x in [-6.0,6.0]:
		list.append(Parts.fresh("bed",Vector3(x,0,8.5),0.0,Vector3(4,0.35,1.5)))
	_yard(half,list,"hedge",5.0)
	return {"parts":list,"digs":[]}


static func _hall(half: float) -> Dictionary:
	var list := []
	var area := Rect2(-10,-10,20,16)
	list.append(slab(area,0.35,MARBLE,0.35))
	for i in 6:
		for z in [-9.2,5.2]:
			list.append(Parts.fresh("pillar",Vector3(-9.2+i*3.68,0.35,z),0.0,Vector3(0.8,5.0,0.8),MARBLE))
	for z in [-5.6,-2.0,1.6]:
		for x in [-9.2,9.2]:
			list.append(Parts.fresh("pillar",Vector3(x,0.35,z),0.0,Vector3(0.8,5.0,0.8),MARBLE))
	list.append(slab(area,5.75,MARBLE,0.4))
	list.append(Parts.fresh("roof_gable",Vector3(0,5.75,-2),0.0,Vector3(20.4,3.0,17),MARBLE))
	list.append(Parts.fresh("stairs",Vector3(0,0,6.6),0.0,Vector3(8,0.4,1.2),MARBLE))
	list[-1].size.y = 0.4
	list.append(Parts.fresh("fountain",Vector3(0,0.35,-2)))
	list.append(slab(Rect2(-2,7.2,4,half-7.6),0.05,[15,Color("#a19c90"),0,Color.WHITE,1.0],0.05,"path"))
	return {"parts":list,"digs":[]}


static func _bunker(half: float) -> Dictionary:
	var list := []
	var o := 1.0 if int(half)%2==1 else 0.0
	var area := Rect2(-10+o,-10+o,20,16)
	var y := level_y(-1)
	list.append(slab(area,y,CONCRETE))
	list.append_array(ring(area,y,DARK))
	list.append(wall(Vector2(-3+o,-9.8+o),Vector2(-3+o,5.8+o),y,DARK,[hole("door_steel",4.0)]))
	list.append(wall(Vector2(-2.9+o,-2+o),Vector2(9.8+o,-2+o),y,DARK,[hole("door_steel",0.0)]))
	list.append(slab(area.grow(-0.02),0.03,[10,Color("#6f8c4d"),0,Color.WHITE,1.0]))
	list.append(Parts.fresh("elevator",Vector3(-7.0+o,y,-7.0+o),0.0,Vector3(2.4,6.4,2.4),DARK))
	_lamps(list,area,y+3.0-0.02,3,2)
	# Schacht von der Wiese durch die Decke in den hinteren Raum.
	var spot := (Vector3(6+o,0,-6+o)/Parts.DUCT).round()
	for n in range(-1,1):
		var part := Parts.fresh("duct",Vector3(spot.x,n,spot.z)*Parts.DUCT)
		part.open = 1 if n==0 else 8
		list.append(part)
	return {"parts":list,"digs":[[area,3.5]]}


# ---------------------------------------------------------------- Eigene Pläne

static func saved() -> PackedStringArray:
	var names := PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			if file.ends_with(".plan"):
				names.append(file.trim_suffix(".plan"))
	return names


static func store(title: String, plan: Dictionary) -> String:
	var name_of := title.strip_edges().validate_filename().left(40)
	if name_of.is_empty() or plan.parts.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(FOLDER.path_join(name_of+".plan"),FileAccess.WRITE)
	if not file:
		return ""
	file.store_var(plan)
	return name_of


static func fetch(title: String, half: float) -> Dictionary:
	var result := {"parts":[],"digs":[]}
	var file := FileAccess.open(FOLDER.path_join(title+".plan"),FileAccess.READ)
	if not file:
		return result
	var raw: Variant = file.get_var()
	if raw is Dictionary and raw.get("parts") is Array:
		for part in raw.parts:
			var good := Parts.clean(part,maxf(half,500.0))
			if not good.is_empty():
				result.parts.append(good)
	return result
