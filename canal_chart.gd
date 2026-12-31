extends RefCounted
## Karte der Kanäle (county_map.gd, Ansicht „Kanäle“): Gezeichnet wird nur, wo man selbst war: Räume auf einmal,
## sobald man sie betritt, Gänge Stück für Stück. Alles andere fehlt ganz, ein Gang bricht dort einfach ab.
## Jeder Spieler hat seine eigene Karte. Sie steht im Spielstand bei seiner Figur (county_checkpoint.gd character).
## Gezeichnet wird in Kacheln, damit beim Entdecken nie das ganze Bild neu hochgeladen werden muss.

const Plan := preload("res://canal_plan.gd")
const TILE := 96
const SHADE := {Plan.FLOOR:Color("#7d7d82"),Plan.WATER:Color("#5d717c"),Plan.PILLAR:Color("#47474b"),Plan.VOID:Color("#0f1518")}
## So viele Felder Gang sieht man voraus.
const AHEAD := 3
const BACK := Color("#0a0b0c")
const YELLOW := Color("#e9d873")
const RED := Color("#ff3b30")

var canals: Node3D
## Anlage: Gegner und Totenkopf nicht verraten
var quiet := false
## Ebene -> ein Byte je Feld, 1 = entdeckt
var known := {}
var _tiles := {}
var _dirty := {}
var _seen := Vector3i.ZERO


func reset() -> void:
	known.clear()
	_tiles.clear()
	_dirty.clear()
	_seen = Vector3i.ZERO


func book(level: int) -> PackedByteArray:
	if not known.has(level):
		var there: Plan = canals.plan(level)
		var fresh := PackedByteArray()
		fresh.resize(there.size.x*there.size.y)
		known[level] = fresh
	return known[level]


## Entdecktes Feld, das am mittigsten liegt, dorthin springt die Ansicht beim Wechseln der Ebene.
func centre(level: int) -> Vector2:
	var there: Plan = canals.plan(level)
	var page: PackedByteArray = known.get(level,PackedByteArray())
	var first := page.find(1)
	if first<0:
		return Vector2(there.size)*0.5
	var area := Rect2(Vector2(first%there.size.x,first/there.size.x),Vector2.ONE)
	var all := PackedVector2Array()
	while first>=0:
		all.append(Vector2(first%there.size.x,first/there.size.x)+Vector2.ONE*0.5)
		area = area.expand(all[-1])
		first = page.find(1,first+1)
	var best := all[0]
	for spot in all:
		if spot.distance_squared_to(area.get_center())<best.distance_squared_to(area.get_center()):
			best = spot
	return best


func visited(level: int) -> bool:
	return known.has(level)


func is_known(level: int, cell: Vector2i) -> bool:
	var there: Plan = canals.plan(level)
	return known.has(level) and there.at(cell)!=Plan.ROCK and known[level][cell.y*there.size.x+cell.x]==1


## Anteil der entdeckten Räume, für die Anzeige.
func share(level: int) -> Vector2i:
	var there: Plan = canals.plan(level)
	return Vector2i(there.rooms.filter(func(room: Rect2i): return is_known(level,there._near_floor(room.get_center()))).size(),there.rooms.size())


## Nur für die eigene Figur. Gibt zurück, ob gerade ein neuer Raum dazukam.
func explore(level: int, at: Vector3) -> bool:
	var there: Plan = canals.plan(level)
	var middle := there.cell_of(at)
	var stamp := Vector3i(middle.x,middle.y,level)
	if _seen==stamp:
		return false
	_seen = stamp
	var page := book(level)
	var fresh := false
	var cells: Array = []
	for room in there.rooms:
		if room.has_point(middle):
			fresh = not is_known(level,there._near_floor(room.get_center()))
			var area := room.grow(1)
			for y in range(area.position.y,area.end.y):
				for x in range(area.position.x,area.end.x):
					cells.append(Vector2i(x,y))
			break
	if cells.is_empty():
		cells = _passage(there,middle)
	var changed := false
	for cell: Vector2i in cells:
		var index := cell.y*there.size.x+cell.x
		if there.at(cell)!=Plan.ROCK and page[index]==0:
			page[index] = 1
			changed = true
			_dirty[Vector3i(level,cell.x/TILE,cell.y/TILE)] = true
	if changed:
		known[level] = page
	return fresh


## Der Gang um einen herum, nur so weit er zusammenhängt. Räume bleiben weg, bis man wirklich drinsteht.
func _passage(there: Plan, middle: Vector2i) -> Array:
	var near: Array = there.rooms.filter(func(room: Rect2i): return room.grow(AHEAD+1).has_point(middle))
	var found := {middle:true}
	var edge: Array = [middle]
	while not edge.is_empty():
		var cell: Vector2i = edge.pop_back()
		for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			var next := cell+way
			var far := (next-middle).abs()
			if maxi(far.x,far.y)<=AHEAD and not found.has(next) and there.open(next) and not near.any(func(room: Rect2i): return room.has_point(next)):
				found[next] = true
				edge.append(next)
	return found.keys()


func export_state() -> Dictionary:
	var pack := {}
	for level: int in known:
		pack[level] = known[level].compress(FileAccess.COMPRESSION_ZSTD)
	return pack


func import_state(pack: Variant) -> void:
	reset()
	if not pack is Dictionary:
		return
	for level in pack:
		if level is int and level>=1 and level<=Plan.DEPTHS and pack[level] is PackedByteArray:
			var there: Plan = canals.plan(level)
			var whole := there.size.x*there.size.y
			var page: PackedByteArray = pack[level].decompress(whole,FileAccess.COMPRESSION_ZSTD)
			if page.size()==whole:
				known[level] = page


# ---------------------------------------------------------------- Bild

func _tile(level: int, spot: Vector2i, may_build: bool) -> ImageTexture:
	var key := Vector3i(level,spot.x,spot.y)
	var ready: bool = _tiles.has(key)
	if ready and not _dirty.has(key) or not may_build:
		return _tiles.get(key)
	_dirty.erase(key)
	var there: Plan = canals.plan(level)
	var image := Image.create(TILE,TILE,false,Image.FORMAT_RGBA8)
	var page: PackedByteArray = known.get(level,PackedByteArray())
	for y in mini(TILE,there.size.y-spot.y*TILE):
		var row := (spot.y*TILE+y)*there.size.x+spot.x*TILE
		for x in mini(TILE,there.size.x-spot.x*TILE):
			var kind: int = there.cells[row+x]
			if kind!=Plan.ROCK and not page.is_empty() and page[row+x]==1:
				image.set_pixel(x,y,SHADE[kind])
	if ready:
		_tiles[key].update(image)
	else:
		_tiles[key] = ImageTexture.create_from_image(image)
	return _tiles[key]


## view: {level, middle (Felder), span (Felder quer), big}
func draw(canvas: CanvasItem, chart: Rect2, view: Dictionary, me: Node3D) -> void:
	var level: int = view.level
	var big: bool = view.big
	var there: Plan = canals.plan(level)
	var world: Node3D = canals.world
	var ratio: float = chart.size.x/float(view.span)
	var corner: Vector2 = Vector2(view.middle)-chart.size*0.5/ratio
	canvas.draw_rect(chart,BACK)
	# Feines Raster wie auf einem alten Bildschirm
	var step := ratio*(1.0 if ratio>9.0 else 4.0 if ratio>2.6 else 16.0)
	var line := Color(1,1,1,0.035)
	var start := Vector2(-fposmod(corner.x*ratio,step),-fposmod(corner.y*ratio,step))
	var x := start.x
	while x<chart.size.x:
		if x>0.0:
			canvas.draw_line(chart.position+Vector2(x,0),chart.position+Vector2(x,chart.size.y),line,1.0)
		x += step
	var y := start.y
	while y<chart.size.y:
		if y>0.0:
			canvas.draw_line(chart.position+Vector2(0,y),chart.position+Vector2(chart.size.x,y),line,1.0)
		y += step
	var region := Rect2(corner,chart.size/ratio)
	var low := Vector2i((region.position/TILE).floor()).clamp(Vector2i.ZERO,(there.size-Vector2i.ONE)/TILE)
	var high := Vector2i((region.end/TILE).floor()).clamp(Vector2i.ZERO,(there.size-Vector2i.ONE)/TILE)
	var builds := 5
	for tx in range(low.x,high.x+1):
		for ty in range(low.y,high.y+1):
			var key := Vector3i(level,tx,ty)
			var needs := not _tiles.has(key) or _dirty.has(key)
			var tile := _tile(level,Vector2i(tx,ty),needs and builds>0)
			if needs:
				builds -= 1
			if not tile:
				continue
			var cells := Rect2(Vector2(tx,ty)*TILE,Vector2.ONE*TILE)
			var shown := cells.intersection(region)
			if shown.has_area():
				canvas.draw_texture_rect_region(tile,Rect2(chart.position+(shown.position-corner)*ratio,shown.size*ratio),Rect2(shown.position-cells.position,shown.size))
	var spot := func(at: Vector2) -> Vector2: return chart.position+(at-corner)*ratio
	var place := func(at: Vector3) -> Vector2: return spot.call(Vector2(at.x-there.base.x,at.z-there.base.z)/there.cell)
	var inner := chart.grow(-4.0)
	var font := ThemeDB.fallback_font
	var write := func(at: Vector2, text: String, tint: Color, size := 11) -> void:
		canvas.draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,BACK)
		canvas.draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)
	# Treppen und Leitern, sobald man dort war
	var sign_of := func(entry: Array, tint: Color, text: String, up: bool) -> void:
		if entry.is_empty() or not is_known(level,entry[0]):
			return
		var at: Vector2 = spot.call(Vector2(entry[0])+Vector2.ONE*0.5)
		if not inner.has_point(at):
			return
		var size := clampf(ratio*0.45,3.0,8.0)
		for i in 3:
			var tall := size*(0.5+0.35*(i if up else 2-i))
			canvas.draw_rect(Rect2(at+Vector2((i-1.5)*size*0.62,size*0.7-tall),Vector2(size*0.46,tall)),tint)
		if big and ratio>3.0:
			write.call(at+Vector2(size+3.0,4),text,tint)
	if level==1:
		if ratio>1.8:
			for entry in there.shafts:
				sign_of.call(entry,Color("#8ee0ad"),"",true)
	else:
		sign_of.call(there.up,Color("#cfe6ff"),"Ebene %d" % (level-1),true)
		sign_of.call(there.ladder,Color("#8ee0ad"),"Leiter",true)
	for entry in there.downs:
		sign_of.call(entry,Color("#ffb07a"),"Ebene %d" % (level+1),false)
	# Weg zum Ziel, eigene Sachen
	var trail := PackedVector2Array()
	if me and canals.level_at(me.global_position)==level:
		for point: Vector3 in world.under_guide.trail:
			var at: Vector2 = place.call(point)
			if chart.has_point(at):
				trail.append(at)
	if trail.size()>1:
		canvas.draw_polyline(trail,world.under_guide._paint.albedo_color,2.0)
	var remains: Node3D = world.remains
	if remains and remains.state!=0 and canals.level_at(remains.at)==level:
		preload("res://county_remains.gd").draw_skull(canvas,(place.call(remains.at) as Vector2).clamp(chart.position+Vector2.ONE*8,chart.end-Vector2.ONE*8),remains.tint(),1.0)
	# Ereignisse
	for mark: Dictionary in canals.happenings.marks(level):
		var at: Vector2 = place.call(mark.at)
		if inner.has_point(at) and is_known(level,there.cell_of(mark.at)):
			var pulse := 0.65+0.35*sin(Time.get_ticks_msec()*0.006)
			var tip := 6.0
			canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-tip),at+Vector2(tip,0),at+Vector2(0,tip),at+Vector2(-tip,0)]),Color(mark.tint,pulse))
			if big:
				write.call(at+Vector2(10,4),mark.text,mark.tint)
	# Gegner in der Nähe: rot, mit Blickkegel
	var spots := []
	for player: CharacterBody3D in world.players.get_children():
		if canals.level_at(player.global_position)==level:
			spots.append(player)
	for record in ([] if quiet else canals.people.locals()):
		var actor: Node3D = record.actor
		if actor.health<=0 or not spots.any(func(player): return player.global_position.distance_squared_to(actor.global_position)<24.0*24.0) or not is_known(level,there.cell_of(actor.global_position)):
			continue
		var at: Vector2 = place.call(actor.global_position)
		if not inner.has_point(at):
			continue
		var way := Vector2(-sin(actor.rotation.y),-cos(actor.rotation.y))
		var far := clampf(ratio*3.2,12.0,34.0)
		canvas.draw_colored_polygon(PackedVector2Array([at,at+way.rotated(-0.55)*far,at+way*far*1.12,at+way.rotated(0.55)*far]),Color(0.92,0.92,0.92,0.28))
		canvas.draw_circle(at,3.4 if big else 2.6,Color("#8fb8ff") if record.kind==canals.people.COP else Color("#ffd9a0") if record.data.get("calm",false) else RED)
	# Fadenkreuz in der Mitte
	if big:
		var middle := chart.get_center()
		var gold := Color(YELLOW,0.55)
		for way: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			canvas.draw_line(middle+way*13.0,middle+way*70.0,Color(gold,0.35),1.0)
			var side := way.orthogonal()
			canvas.draw_line(middle+way*11.0+side*4.0,middle+way*7.0,gold,1.4)
			canvas.draw_line(middle+way*11.0-side*4.0,middle+way*7.0,gold,1.4)
	for player in spots:
		var at: Vector2 = place.call(player.global_position)
		if not inner.has_point(at):
			continue
		var ahead := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
		var way := Vector2(ahead.x,ahead.z)
		var side := way.orthogonal()
		var tint := YELLOW if player==me else Color("#85cfec")
		canvas.draw_colored_polygon(PackedVector2Array([at+way*8.0,at+side*5.5-way*5.0,at-way*2.0,at-side*5.5-way*5.0]),tint)
	# Rand: dunkler Schein nach innen
	for i in 5:
		canvas.draw_rect(chart.grow(-float(i)*3.0-1.5),Color(0,0,0,0.34-0.06*i),false,3.0)
	canvas.draw_rect(chart,Color("#3a3c3e"),false,1.0)
	if big:
		var count := share(level)
		write.call(chart.position+Vector2(12,22),("" if quiet else "EBENE %d · " % level)+there.title(),YELLOW,15)
		if count.y>0:
			write.call(chart.position+Vector2(12,40),"%d von %d Räumen entdeckt" % [count.x,count.y],Color("#b9bab4"),12)
	else:
		write.call(chart.position+Vector2(7,15),"Ebene %d" % level,YELLOW,12)


## Knopf je Ebene am rechten Rand der großen Karte.
static func level_button(chart: Rect2, level: int) -> Rect2:
	return Rect2(chart.end.x-42.0,chart.position.y+12.0+(level-1)*32.0,30.0,26.0)


func draw_buttons(canvas: CanvasItem, chart: Rect2, chosen: int, mine: int) -> void:
	var font := ThemeDB.fallback_font
	for level in range(1,(3 if quiet else Plan.DEPTHS)+1):
		var box := level_button(chart,level)
		var open := visited(level)
		canvas.draw_rect(box,Color("#e9d873") if level==chosen else Color("#26282a") if open else Color("#131415"))
		canvas.draw_rect(box,YELLOW if level==mine else Color("#4a4c4e"),false,1.0)
		canvas.draw_string(font,box.position+Vector2(0,18),str(level) if open else "?",HORIZONTAL_ALIGNMENT_CENTER,box.size.x,13,BACK if level==chosen else Color("#d9dad4") if open else Color("#55585a"))
	canvas.draw_string(font,Vector2(chart.position.x+12,chart.end.y-12),"Mausrad: Zoom   ·   Ziehen: verschieben   ·   Rechts: Ebene wählen",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#8f918c"))
