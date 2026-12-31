extends Node3D
## Altstadt: füllt die Häuserblocks zwischen den Straßen mit dicht stehenden Häusern und Gassen. Die Straßen selbst
## bleiben, Parks bleiben grün. Wo welches Haus steht, ist vorab ausgerechnet (tools/city/pack_infill.py →
## assets/city_infill.json und .png), damit beim Laden keine Zeit draufgeht.
##
## Damit das nichts kostet: Ein Haus ist ein Würfel mit gerechneten Fenstern (infill_wall.gdshader) plus Dach, alle
## Häuser einer Kachel sind ein Aufruf. Kleinkram (Türen, Rohre, Leinen) gibt es nur nah. Begehbar sind alle: Steht
## jemand davor, baut stream() das Innere (row_house.gd) samt echter Haustür und räumt es später wieder weg.
## Fußgänger, Polizei und Banden finden mit route() durch die Gassen.

const DATA := "res://assets/city_infill.json"
const GROUND := "res://assets/town_ground.png"
const SOLID := "res://assets/town_solid.png"
const BLOCKS := "res://assets/town_blocks.png"
## Kurogane (kurogane.gd) steckt in denselben Listen, hinten angehängt: Alle alten Nummern bleiben.
const KURO_DATA := "res://assets/kurogane.json"
const KURO_ALLEYS := "res://assets/kurogane_alleys.json"
## Vororte von County Heat, ganz hinten angehängt
const SUBURBS := "res://assets/suburbs.json"
const SUBURB_ALLEYS := "res://assets/suburbs_alleys.json"
const Props := preload("res://prop_mesh.gd")
const Dressing := preload("res://alley_dressing.gd")
const TILE := 64.0
const NEAR := 190.0
const FIELD := 384.0
const CLOSE := 78.0
const STOREY := 3.05
const LAMPS := 3
const NEON := [Color("#ff8a5a"),Color("#ff5a78"),Color("#e07aff"),Color("#6ab8ff"),Color("#ffb060")]
const LAMP_REACH := 34.0
## Lage der Karte (1 Pixel = 1 m)
const ORIGIN := Vector2i(-1290,-730)
const SIZE := Vector2i(2200,2450)
const COUNTY_PART := Rect2i(0,0,2200,1370)
const KURO_PART := Rect2i(0,1370,2200,1080)
const PLASTER := ["#d8c6a4","#c9b79a","#b98a6c","#a9654e","#c7cbb9","#9fb0a8","#d9cfbe","#b7a184","#8d9aa0","#c4a08a","#cdbb83","#a27f69"]
const KURO_PLASTER := ["#e6ddcb","#d9cdb4","#cfc4ae","#8f7a62","#6f5a47","#b9b2a4","#e9e4da","#7d6a58","#a99a86","#5f5146","#c8bfae","#94897a"]
const KURO_TILES := ["#39424b","#2f3840","#46505a","#3d3a38","#33474a","#4a4038"]
const TILES := ["#734a3e","#5f3d35","#47515b","#3f454c","#6a4b38","#586754"]
const DOORS := ["#5b3a28","#2f4a3f","#6b2a24","#2d3b52","#7a5a34","#3a3a3a"]
const Row := preload("res://row_house.gd")
## Ab hier wird ein Haus begehbar gebaut, und erst ab LEAVE wieder abgeräumt.
const ENTER := 15.0
const LEAVE := 46.0
const CELL := 16.0
const CLOTH := ["#c9473b","#3f6f9e","#d9a441","#4e8a5a","#8a5a9a","#d8d2c4"]

## Hier steht jetzt der Vorplatz einer Tankstelle (county_city.gd STATIONS). Die Nummern der anderen bleiben.
const GONE := [5601,5734,6067,6081,6134,6147]
var houses: Array = []
var homes: Array = []
var lamps: Array = []
var _lines: Array = []
## Freie Plätze an den Hauswänden der Gassen: [x, z, Drehung, Breite, Thema] (county_alleys.gd)
var spots: Array = []
## So viele der Plätze liegen in County Heat.
var county_spots := 0
var _decor: Array = []
var _art: Array = []
var _solid := PackedByteArray()
var _rows: Array[PackedInt32Array] = []
var _wall: ShaderMaterial
var _far: ShaderMaterial
var _lamp_paint: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _tick := 0.0
var _routed := -1
var _calls := 0
## Nummer des Hauses -> gebautes Inneres
var rows := {}
var _cells := {}
## Nummer des Hauses -> {body, shape, wall (Platz im Kachel-Aufruf), door (Plätze der gemalten Tür), high}
var _slots: Array = []
var _next_check := 0.0
var _swept := 0


func prepare(roads) -> void:
	name = "Infill"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	houses = data.houses
	homes = data.homes
	lamps = data.lamps
	_lines = data.lines
	var alleys: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Dressing.FILE))
	_decor = alleys.decor
	_art = alleys.art
	spots = alleys.spots
	county_spots = spots.size()
	for town in [[KURO_DATA,KURO_ALLEYS],[SUBURBS,SUBURB_ALLEYS]]:
		if not FileAccess.file_exists(town[0]):
			continue
		data = JSON.parse_string(FileAccess.get_file_as_string(town[0]))
		if town[0]==KURO_DATA:
			for thing in data.houses+data.lamps:
				thing.append(1)
		houses.append_array(data.houses)
		lamps.append_array(data.lamps)
		_lines.append_array(data.lines)
		if not FileAccess.file_exists(town[1]):
			continue
		alleys = JSON.parse_string(FileAccess.get_file_as_string(town[1]))
		_decor.append_array(alleys.decor)
		_art.append_array(alleys.art)
		spots.append_array(alleys.spots)
	for house in houses:
		# Zu klein für eine Treppe: dann auch nur ein Stockwerk hoch.
		if int(house[5])>=2 and not Row.climbable(float(house[2]),float(house[3])):
			house[5] = 1
	_solid = _picture(SOLID,Image.FORMAT_L8).get_data()
	for thing in _decor:
		# Wege führen um sperrige Dinge herum.
		if Dressing.SOLID.has(int(thing[0])):
			var block := Vector2i(floori(float(thing[1])+sin(float(thing[3]))*0.6),floori(float(thing[2])+cos(float(thing[3]))*0.6))-ORIGIN
			_solid[block.y*SIZE.x+block.x] = 255
	_clear_plots()
	_index_rows()
	# Bebaute Flächen: Hier wachsen keine Bäume, und die Karte zeigt Stadt.
	stamp(roads,COUNTY_PART)


## Stand hier (mit Rand) eines der weggefallenen Häuser?
func vacated(at: Vector2, margin: float) -> bool:
	for index: int in GONE:
		if index<houses.size():
			var house: Array = houses[index]
			var local := (at-Vector2(float(house[0]),float(house[1]))).rotated(float(house[4]))
			if absf(local.x)<float(house[2])*0.5+margin and absf(local.y)<float(house[3])*0.5+margin:
				return true
	return false


## Vor einer Tankstelle ist frei, wo auf der Karte noch das alte Wohnhaus steht. Danach stimmen die Wege wieder.
func free_forecourts(stations: Array) -> void:
	for site: Node3D in stations:
		var front: float = site.footprint.y*0.5
		for z in range(1,30):
			for x in range(-23,24):
				var at: Vector3 = site.to_global(Vector3(x*0.5,0,front+z*0.5))
				var pixel := Vector2i(Vector2(at.x,at.z).floor())-ORIGIN
				_solid[pixel.y*SIZE.x+pixel.x] = 0
	_index_rows()


## Kleinkram und Sperren an den weggefallenen Häusern verschwinden mit.
func _clear_plots() -> void:
	var inside := vacated
	lamps = lamps.filter(func(lamp): return not inside.call(Vector2(lamp[0],lamp[1]),1.0))
	_lines = _lines.filter(func(line): return not inside.call(Vector2(line[0],line[1]),1.5) and not inside.call(Vector2(line[2],line[3]),1.5))
	_decor = _decor.filter(func(thing): return not inside.call(Vector2(thing[1],thing[2]),2.0))
	_art = _art.filter(func(sign): return not inside.call(Vector2(sign[1],sign[3]),1.0))
	for index: int in GONE:
		if index>=houses.size():
			continue
		var middle := Vector2i(Vector2(houses[index][0],houses[index][1]).floor())-ORIGIN
		for y in range(-11,12):
			for x in range(-11,12):
				var pixel := middle+Vector2i(x,y)
				if inside.call(Vector2(pixel+ORIGIN)+Vector2(0.5,0.5),1.0):
					_solid[pixel.y*SIZE.x+pixel.x] = 0


static func _picture(path: String, format: Image.Format) -> Image:
	var picture: Image = (load(path) as Texture2D).get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.convert(format)
	return picture


func stamp(roads, part: Rect2i) -> void:
	var blue := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
	blue.fill(Color.BLUE)
	roads.atlas.blit_rect_mask(blue,_picture(BLOCKS,Image.FORMAT_RGBA8),part,ORIGIN+part.position+Vector2i.ONE*int(roads.HALF))


## Pflaster statt Wiese (county_ground.gdshader).
static func pave(ground: ShaderMaterial) -> void:
	ground.set_shader_parameter("city_map",load(GROUND))
	ground.set_shader_parameter("city_rect",Vector4(ORIGIN.x,ORIGIN.y,SIZE.x,SIZE.y))


# ---------------------------------------------------------------- Häuser

func build() -> void:
	_wall = ShaderMaterial.new()
	_wall.shader = preload("res://infill_wall.gdshader")
	_wall.set_shader_parameter("tile",TILE)
	_far = _wall.duplicate()
	_far.set_shader_parameter("beyond",NEAR-6.0)
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.roughness = 0.9
	_lamp_paint = StandardMaterial3D.new()
	_lamp_paint.albedo_color = Color("#e8d6a8")
	_lamp_paint.emission = Color("#ffcf8a")
	var tiles := {}
	for index in houses.size():
		var house: Array = houses[index]
		if index in GONE:
			_slots.append({"tile":Vector2i.ZERO,"high":0.0,"gone":true})
			continue
		var cell := Vector2i(floori(float(house[0])/CELL),floori(float(house[1])/CELL))
		_cells.get_or_add(cell,PackedInt32Array())
		_cells[cell].append(index)
		var key := Vector2i(floori(float(house[0])/TILE),floori(float(house[1])/TILE))
		if not tiles.has(key):
			tiles[key] = {"walls":[],"flat":[],"gable":[],"trim":[],"lamps":[],"art":[],"things":[]}
		_slots.append({"tile":key})
		_house(tiles[key],house,_slots[index])
	for line in _lines:
		var key := Vector2i(floori(float(line[0])/TILE),floori(float(line[1])/TILE))
		if tiles.has(key):
			_laundry(tiles[key].trim,line)
	for lamp in lamps:
		var key := Vector2i(floori(float(lamp[0])/TILE),floori(float(lamp[1])/TILE))
		if tiles.has(key):
			var way := Vector3(sin(float(lamp[2])),0,cos(float(lamp[2])))
			var turn := Basis(Vector3.UP,float(lamp[2]))
			var at := Vector3(float(lamp[0]),2.75,float(lamp[1]))
			tiles[key].trim.append([Transform3D(turn*Basis.from_scale(Vector3(0.05,0.05,0.42)),at+way*0.21+Vector3.UP*0.16),Color("#24282b")])
			tiles[key].trim.append([Transform3D(turn*Basis.from_scale(Vector3(0.24,0.06,0.24)),at+way*0.38+Vector3.UP*0.14),Color("#24282b")])
			tiles[key].lamps.append([Transform3D(turn*Basis.from_scale(Vector3(0.17,0.22,0.17)),at+way*0.38),Color.WHITE])
	for thing in _decor:
		var key := Vector2i(floori(float(thing[1])/TILE),floori(float(thing[2])/TILE))
		if tiles.has(key):
			tiles[key].things.append(thing)
			var turn := Basis(Vector3.UP,float(thing[3]))
			var base := Vector3(float(thing[1]),0,float(thing[2]))
			for part in Dressing.parts(int(thing[0]),int(thing[4])):
				tiles[key].trim.append([Transform3D(turn*Basis.from_euler(part[3])*Basis.from_scale(part[1]),base+turn*part[0]),part[2]])
	for sign in _art:
		var key := Vector2i(floori(float(sign[1])/TILE),floori(float(sign[3])/TILE))
		if tiles.has(key):
			var flat := Basis(Vector3.UP,float(sign[4]))
			if int(sign[6])==1:
				flat = flat*Basis(Vector3.RIGHT,-PI*0.5)
			var size := float(sign[5])
			tiles[key].art.append([Transform3D(flat*Basis.from_scale(Vector3(size,size,1)),Vector3(float(sign[1]),float(sign[2]),float(sign[3]))),Color.WHITE,Color(float(sign[0]),0,0,0)])
	var quad := QuadMesh.new()
	var spray := ShaderMaterial.new()
	spray.shader = preload("res://alley_art.gdshader")
	spray.set_shader_parameter("sheet",load(Dressing.ART))
	var cube := BoxMesh.new()
	var prism := PrismMesh.new()
	var all_walls := []
	var all_flat := []
	var all_gable := []
	for key: Vector2i in tiles:
		var tile: Dictionary = tiles[key]
		var middle := Vector3((key.x+0.5)*TILE,0,(key.y+0.5)*TILE)
		var body := StaticBody3D.new()
		body.name = "Block_%d_%d" % [key.x,key.y]
		body.collision_mask = 0
		add_child(body)
		body.position = middle
		for entry in tile.walls:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = entry[0].basis.get_scale()
			shape.shape = box
			body.add_child(shape)
			shape.position = entry[0].origin-middle
			shape.rotation.y = entry[3]
			tile.get_or_add("shapes",[]).append(shape)
		tile.wall_batch = _batch(body,cube,_wall,tile.walls,middle,NEAR,true)
		_batch(body,cube,plain,tile.flat,middle,NEAR,true)
		_batch(body,prism,plain,tile.gable,middle,NEAR,true)
		tile.trim_batch = _batch(body,cube,plain,tile.trim,middle,CLOSE,false)
		_batch(body,cube,_lamp_paint,tile.lamps,middle,CLOSE+40.0,false)
		_batch(body,quad,spray,tile.art,middle,CLOSE,false)
		for thing in tile.things:
			var block: Array = Dressing.SOLID.get(int(thing[0]),[])
			if block.is_empty():
				continue
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = block[1]
			shape.shape = box
			body.add_child(shape)
			var turn := Basis(Vector3.UP,float(thing[3]))
			shape.transform = Transform3D(turn,Vector3(float(thing[1]),0,float(thing[2]))-middle+turn*block[0])
		all_walls.append_array(tile.walls)
		all_flat.append_array(tile.flat)
		all_gable.append_array(tile.gable)
	for slot in _slots:
		if slot.has("gone"):
			continue
		var tile: Dictionary = tiles[slot.tile]
		slot.shape = tile.shapes[slot.wall]
		slot.wall_batch = tile.wall_batch
		slot.trim_batch = tile.trim_batch
	# Ferne: jedes Feld von FIELD Metern in drei Aufrufen, was hinter der Kamera liegt, fällt weg. Nahe Kacheln blendet der Shader aus.
	var far_roof := ShaderMaterial.new()
	far_roof.shader = preload("res://infill_roof.gdshader")
	far_roof.set_shader_parameter("beyond",NEAR-6.0)
	far_roof.set_shader_parameter("tile",TILE)
	for set_of in [[cube,_far,all_walls],[cube,far_roof,all_flat],[prism,far_roof,all_gable]]:
		var parts := {}
		for entry in set_of[2]:
			parts.get_or_add(Vector2i(floori(entry[0].origin.x/FIELD),floori(entry[0].origin.z/FIELD)),[]).append(entry)
		for part in parts.values():
			_batch(self,set_of[0],set_of[1],part,Vector3.ZERO,0.0,false)
	for i in LAMPS:
		var light := OmniLight3D.new()
		light.light_color = Color("#ffcf94")
		light.omni_range = 9.0
		light.light_energy = 1.5
		light.shadow_enabled = false
		light.hide()
		add_child(light)
		_lights.append(light)


func _batch(parent: Node3D, mesh: Mesh, paint: Material, list: Array, middle: Vector3, reach: float, shadow: bool) -> MultiMesh:
	if list.is_empty():
		return null
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = list[0].size()>2
	batch.mesh = mesh
	batch.instance_count = list.size()
	for i in list.size():
		var pose: Transform3D = list[i][0]
		pose.origin -= middle
		batch.set_instance_transform(i,pose)
		batch.set_instance_color(i,list[i][1])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i,list[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = reach
	if reach>0.0:
		# Entfernung zählt ab der Kachelmitte wie im Shader der Fernansicht, egal wie die Häuser darin verteilt sind.
		node.custom_aabb = AABB(Vector3(-TILE*0.62,0,-TILE*0.62),Vector3(TILE*1.24,24.0,TILE*1.24))
	parent.add_child(node)
	return batch


func _house(tile: Dictionary, house: Array, slot: Dictionary) -> void:
	var w := float(house[2])
	var d := float(house[3])
	var yaw := float(house[4])
	var levels := int(house[5])
	var number := int(house[6])
	var turn := Basis(Vector3.UP,yaw)
	var base := Vector3(float(house[0]),0,float(house[1]))
	var shed := minf(w,d)<3.4 and levels<2
	var high := (2.6 if shed else levels*STOREY+0.35)+float(number%7)*0.09
	slot.high = high
	slot.wall = tile.walls.size()
	var kuro := house.size()>7
	var tint := Color((KURO_PLASTER if kuro else PLASTER)[number%12])
	if (number/13)%4==0:
		tint = tint.darkened(0.12)
	var mark := Color(float(number%997)/997.0,0.0 if shed else levels,0,1.0 if kuro else 0.0)
	tile.walls.append([Transform3D(turn*Basis.from_scale(Vector3(w,high,d)),base+Vector3.UP*high*0.5),tint,mark,yaw])
	var cover := Color((KURO_TILES if kuro else TILES)[(number/7)%6])
	var put := func(list: Array, at: Vector3, size: Vector3, colour: Color) -> void:
		list.append([Transform3D(turn*Basis.from_scale(size),base+turn*at),colour])
	if shed:
		put.call(tile.flat,Vector3(0,high+0.05,0),Vector3(w+0.2,0.1,d+0.2),Color("#5b5f60"))
	elif kuro and levels<4:
		_tiled_roof(tile,put,turn,base,w,d,high,number,cover)
	elif not kuro and (number/3)%5<3:
		# Satteldach, First quer oder längs
		var rise := clampf(minf(w,d)*0.32,1.2,3.0)
		var across := (number/11)%2==0
		var pitch := turn if across else turn*Basis(Vector3.UP,PI*0.5)
		var span := Vector3(w+0.5,rise,d+0.4) if across else Vector3(d+0.5,rise,w+0.4)
		tile.gable.append([Transform3D(pitch*Basis.from_scale(span),base+Vector3.UP*(high+rise*0.5)),cover])
		if number%2==0:
			put.call(tile.flat,Vector3(w*0.24,high+rise*0.72,-d*0.22),Vector3(0.6,rise*0.9+0.5,0.6),Color("#7d5545"))
	else:
		put.call(tile.flat,Vector3(0,high+0.06,0),Vector3(w,0.12,d),Color("#6d6a62"))
		for side in [-1,1]:
			put.call(tile.flat,Vector3(side*(w*0.5-0.02),high+0.32,0),Vector3(0.24,0.64,d+0.24),cover.lightened(0.18))
			put.call(tile.flat,Vector3(0,high+0.32,side*(d*0.5-0.02)),Vector3(w+0.24,0.64,0.24),cover.lightened(0.18))
		if number%3==0:
			put.call(tile.flat,Vector3(-w*0.2,high+0.75,d*0.1),Vector3(1.6,1.3,1.6),Color("#8a867b"))
	var front := d*0.5
	var trim: Array = tile.trim
	var leaf := Color(DOORS[(number/5)%DOORS.size()])
	if shed:
		slot.door = [trim.size()]
		put.call(trim,Vector3(0,1.0,front+0.03),Vector3(1.1,2.0,0.08),leaf)
		return
	# Haustür mit Rahmen, Stufe und Klinke
	slot.door = [trim.size(),trim.size()+1,trim.size()+2]
	put.call(trim,Vector3(0,1.16,front+0.03),Vector3(1.34,2.32,0.10),Color("#d9d2bf"))
	put.call(trim,Vector3(0,1.08,front+0.07),Vector3(1.04,2.10,0.10),leaf)
	put.call(trim,Vector3(0.38,1.05,front+0.14),Vector3(0.06,0.14,0.05),Color("#c9b26a"))
	put.call(trim,Vector3(0,0.07,front+0.26),Vector3(1.5,0.14,0.52),Color("#8b877c"))
	if number%3==0:
		# Vordach oder Markise
		var shade := Color(CLOTH[(number/9)%CLOTH.size()])
		var slope := turn*Basis(Vector3.RIGHT,0.30)
		trim.append([Transform3D(slope*Basis.from_scale(Vector3(minf(w-0.6,2.6),0.06,0.95)),base+turn*Vector3(0,2.62,front+0.44)),shade])
	# Fallrohr, Dachrinne
	put.call(trim,Vector3(w*0.5-0.12,high*0.5,front+0.07),Vector3(0.10,high,0.10),Color("#5c6266"))
	put.call(trim,Vector3(0,high-0.04,front+0.10),Vector3(w,0.12,0.16),Color("#5c6266"))
	if levels>=3 and w>6.0 and number%4!=1:
		# Balkon
		var y := STOREY*float(1+number%(levels-1))+0.1
		var x := (w*0.5-1.6)*(1.0 if number%2==0 else -1.0)
		put.call(trim,Vector3(x,y,front+0.45),Vector3(2.1,0.12,0.9),Color("#9a958a"))
		put.call(trim,Vector3(x,y+0.98,front+0.88),Vector3(2.1,0.06,0.05),Color("#2b3033"))
		for i in 6:
			put.call(trim,Vector3(x-0.98+i*0.392,y+0.52,front+0.88),Vector3(0.04,0.92,0.04),Color("#2b3033"))
	if number%5<2:
		# Klimagerät an der Seite
		put.call(trim,Vector3(-w*0.5-0.18,STOREY*1.35,-d*0.18),Vector3(0.36,0.55,0.8),Color("#c3c6c4"))
	if number%6==0:
		put.call(trim,Vector3(w*0.5+0.06,high*0.45,-d*0.25),Vector3(0.12,high*0.9,0.12),Color("#7a5442"))
	if number%4==0:
		# Blumenkasten
		put.call(trim,Vector3(w*0.28,STOREY+0.72,front+0.13),Vector3(1.0,0.18,0.22),Color("#7a4a36"))
		put.call(trim,Vector3(w*0.28,STOREY+0.90,front+0.13),Vector3(0.92,0.20,0.20),Color("#4d7a44"))


## Ziegeldach mit weitem Überstand, dunklem First und einem kleinen Vordach über dem Eingang.
func _tiled_roof(tile: Dictionary, put: Callable, turn: Basis, base: Vector3, w: float, d: float, high: float, number: int, cover: Color) -> void:
	var rise := clampf(minf(w,d)*0.26,0.9,2.2)
	var across := w>=d
	var pitch := turn if across else turn*Basis(Vector3.UP,PI*0.5)
	var long := (w if across else d)+1.0
	var deep := (d if across else w)+1.1
	tile.gable.append([Transform3D(pitch*Basis(Vector3.UP,PI*0.5)*Basis.from_scale(Vector3(deep,rise,long)),base+Vector3.UP*(high+rise*0.5)),cover])
	put.call(tile.flat,Vector3(0,high+0.02,0),Vector3(w+0.9,0.10,d+0.9),cover.darkened(0.35))
	var ridge := Basis(Vector3.UP,0.0 if across else PI*0.5)
	tile.flat.append([Transform3D(turn*ridge*Basis.from_scale(Vector3(long+0.1,0.22,0.30)),base+Vector3.UP*(high+rise+0.02)),cover.darkened(0.2)])
	for end in [-1,1]:
		tile.trim.append([Transform3D(turn*ridge*Basis.from_scale(Vector3(0.22,0.42,0.36)),base+turn*ridge*Vector3(end*long*0.5,0,0)+Vector3.UP*(high+rise+0.14)),cover.darkened(0.3)])
	if high>4.0:
		var slope := Basis(Vector3.RIGHT,0.38)
		tile.flat.append([Transform3D(turn*slope*Basis.from_scale(Vector3(w+0.3,0.09,1.0)),base+turn*Vector3(0,2.86,d*0.5+0.40)),cover])


func _laundry(trim: Array, line: Array) -> void:
	var a := Vector3(float(line[0]),float(line[4]),float(line[1]))
	var b := Vector3(float(line[2]),float(line[4]),float(line[3]))
	var length := a.distance_to(b)
	if length<0.5:
		return
	var turn := Basis(Vector3.UP,atan2(b.x-a.x,b.z-a.z))
	trim.append([Transform3D(turn*Basis.from_scale(Vector3(0.018,0.018,length)),(a+b)*0.5),Color("#d8d4c8")])
	var pieces := maxi(1,floori(length/0.75))
	for i in pieces:
		var number := int(line[5])+i*7
		if number%4==3:
			continue
		var drop := 0.45+float(number%5)*0.09
		trim.append([Transform3D(turn*Basis.from_scale(Vector3(0.02,drop,0.50)),a.lerp(b,(i+0.5)/pieces)-Vector3.UP*drop*0.5),Color(CLOTH[number%CLOTH.size()]).lerp(Color.WHITE,0.25)])


# ---------------------------------------------------------------- Häuser von innen

## Häuser rund um einen Punkt (Nummern).
func around(at: Vector3, reach: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var here := Vector2(at.x,at.z)
	var low := Vector2i(((here-Vector2.ONE*reach)/CELL).floor())
	var high := Vector2i(((here+Vector2.ONE*reach)/CELL).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			for index in _cells.get(Vector2i(x,z),PackedInt32Array()):
				var house: Array = houses[index]
				if here.distance_to(Vector2(float(house[0]),float(house[1])))<reach+maxf(float(house[2]),float(house[3]))*0.5:
					found.append(index)
	return found


## Von county_city.gd viermal je Sekunde. Baut höchstens ein Haus je Aufruf, das nächste zuerst; true: es fehlen noch welche.
func stream(city: Node3D, visitors: PackedVector3Array, epoch: int) -> bool:
	var best := -1
	var gap := INF
	var missing := 0
	for visitor in visitors:
		if visitor.y>40.0 or visitor.y<-4.0:
			continue
		for index in around(visitor,ENTER):
			if rows.has(index):
				continue
			missing += 1
			var there := Vector2(visitor.x,visitor.z).distance_squared_to(Vector2(float(houses[index][0]),float(houses[index][1])))
			if there<gap:
				gap = there
				best = index
	if best>=0:
		open(city,best,epoch)
		return missing>1
	if not rows.is_empty():
		# Reihum eines prüfen: weit weg und unbenutzt wird abgeräumt.
		_swept = (_swept+1)%rows.size()
		var index: int = rows.keys()[_swept]
		var row: Node3D = rows[index]
		var near := false
		for visitor in visitors:
			near = near or Vector2(visitor.x,visitor.z).distance_squared_to(Vector2(row.global_position.x,row.global_position.z))<LEAVE*LEAVE
		if not near and not city.in_use(row):
			close(city,index)
	return false


func open(city: Node3D, index: int, epoch: int) -> Node3D:
	if rows.has(index):
		return rows[index]
	var house: Array = houses[index]
	var row := Row.new()
	row.name = "row_%04d" % index
	row.position = Vector3(float(house[0]),0,float(house[1]))
	row.rotation.y = float(house[4])
	row.prepare(house,_slots[index].high)
	city.add_child(row)
	row.construct(epoch)
	rows[index] = row
	_swap(index,true)
	city.adopt(row)
	return row


func close(city: Node3D, index: int) -> void:
	var row: Node3D = rows[index]
	rows.erase(index)
	_swap(index,false)
	city.release(row)
	row.queue_free()


## Zwischen gemalter Haustür mit festem Klotz und echter Tür mit Innenraum umschalten.
func _swap(index: int, real: bool) -> void:
	var slot: Dictionary = _slots[index]
	slot.shape.set_deferred("disabled",real)
	var mark: Color = slot.wall_batch.get_instance_custom_data(slot.wall)
	mark.b = float(real)
	slot.wall_batch.set_instance_custom_data(slot.wall,mark)
	if real and not slot.has("doors"):
		slot.doors = slot.door.map(func(i): return slot.trim_batch.get_instance_transform(i))
	for i in slot.door.size():
		slot.trim_batch.set_instance_transform(slot.door[i],Transform3D(Basis.from_scale(Vector3.ONE*0.0001),slot.doors[i].origin) if real else slot.doors[i])


# ---------------------------------------------------------------- Laternen: feste Zahl echter Lichter

func _process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0 or _wall==null:
		return
	_tick = 0.35
	var world := get_tree().current_scene
	var clock: Node = world.get("clock") if world else null
	var dark: float = clock.darkness if is_instance_valid(clock) else 0.0
	_wall.set_shader_parameter("night",dark)
	_far.set_shader_parameter("night",dark)
	_lamp_paint.emission_enabled = dark>0.3
	var camera := get_viewport().get_camera_3d()
	var near := []
	if dark>0.3 and camera:
		var here := Vector2(camera.global_position.x,camera.global_position.z)
		for lamp in lamps:
			var gap := here.distance_squared_to(Vector2(float(lamp[0]),float(lamp[1])))
			if gap<LAMP_REACH*LAMP_REACH:
				near.append([gap,lamp])
		near.sort_custom(func(a,b): return a[0]<b[0])
	for i in LAMPS:
		_lights[i].visible = i<near.size()
		if i<near.size():
			var lamp: Array = near[i][1]
			_lights[i].position = Vector3(float(lamp[0])+sin(float(lamp[2]))*0.7,2.6,float(lamp[1])+cos(float(lamp[2]))*0.7)
			_lights[i].light_color = NEON[(int(lamp[0])&0xff)%NEON.size()] if lamp.size()>3 else Color("#ffcf94")
			_lights[i].light_energy = 1.15*dark*(1.0-smoothstep(LAMP_REACH*0.6,LAMP_REACH,sqrt(float(near[i][0]))))


# ---------------------------------------------------------------- Wege durch die Gassen

func solid(cell: Vector2i) -> bool:
	var at := cell-ORIGIN
	return at.x>=0 and at.y>=0 and at.x<SIZE.x and at.y<SIZE.y and _solid[at.y*SIZE.x+at.x]!=0


## Freie Sicht am Boden, ohne ein Haus dazwischen?
func clear(from: Vector2, to: Vector2) -> bool:
	var length := from.distance_to(to)
	var steps := ceili(length/0.6)
	for i in range(1,steps):
		if solid(Vector2i(from.lerp(to,float(i)/steps).floor())):
			return false
	return true


## Belegte Abschnitte je Zeile der Karte: Anfang, Ende, Anfang, Ende …
func _index_rows() -> void:
	_rows.resize(SIZE.y)
	for y in SIZE.y:
		var list := PackedInt32Array()
		var stop := (y+1)*SIZE.x
		var at := _solid.find(255,y*SIZE.x)
		while at>=0 and at<stop:
			var end := _solid.find(0,at)
			end = stop if end<0 else mini(end,stop)
			list.append(at-y*SIZE.x+ORIGIN.x)
			list.append(end-y*SIZE.x+ORIGIN.x)
			at = _solid.find(255,end) if end<stop else -1
		_rows[y] = list


## Eckpunkte um die Häuser herum bis vor to (ohne to). Leer: frei, zu weit oder kein Weg. Höchstens zwei je Schritt.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var found := PackedVector2Array()
	if from.distance_squared_to(to)>150.0*150.0 or clear(from,to):
		return found
	var frame := Engine.get_physics_frames()
	if frame!=_routed:
		_routed = frame
		_calls = 0
	_calls += 1
	if _calls>2:
		return found
	var first := Vector2i(from.floor())
	var last := Vector2i(to.floor())
	var low := first.min(last)-Vector2i.ONE*30
	var high := first.max(last)+Vector2i.ONE*30
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(low,high-low+Vector2i.ONE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in range(maxi(low.y,ORIGIN.y),mini(high.y+1,ORIGIN.y+SIZE.y)):
		var list: PackedInt32Array = _rows[y-ORIGIN.y]
		for i in range(maxi(0,(list.bsearch(low.x)&~1)-2),list.size(),2):
			if list[i]>high.x:
				break
			var start := maxi(list[i],low.x)
			var end := mini(list[i+1],high.x+1)
			if end>start:
				grid.fill_solid_region(Rect2i(start,y,end-start,1))
	first = _open(grid,first)
	last = _open(grid,last)
	if first==Vector2i.MAX or last==Vector2i.MAX:
		return found
	var cells := grid.get_id_path(first,last)
	var at := 0
	while at<cells.size()-1:
		var next := at+1
		for look in range(mini(cells.size()-1,at+26),at+1,-1):
			if clear(from if at==0 else Vector2(cells[at])+Vector2.ONE*0.5,to if look==cells.size()-1 else Vector2(cells[look])+Vector2.ONE*0.5):
				next = look
				break
		at = next
		if at<cells.size()-1:
			found.append(Vector2(cells[at])+Vector2.ONE*0.5)
	return found


func _open(grid: AStarGrid2D, cell: Vector2i) -> Vector2i:
	for ring in 5:
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				var at := cell+Vector2i(x,y)
				if maxi(absi(x),absi(y))==ring and grid.is_in_boundsv(at) and not grid.is_point_solid(at):
					return at
	return Vector2i.MAX
