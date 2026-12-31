extends RefCounted
## Farben für einzelne Teile von Autos und Waffen. Autos: {Bereich: Farbe} mit den Bereichen aus ZONES.
## Waffen: {laufende Nummer des Modellteils: Farbe}, die Nummern vergibt weapon_models.gd beim Bauen.

enum Zone { HOOD, FRONT, REAR, ROOF, FRONT_LEFT, FRONT_RIGHT, SIDE_LEFT, SIDE_RIGHT, DOOR_LEFT, DOOR_RIGHT, TRUNK, TRIM, RIMS, TIRES, SEATS, CABIN, GLASS, MODS }
const ZONES := ["Motorhaube","Front","Heck","Dach und Säulen","Kotflügel links","Kotflügel rechts","Seite links","Seite rechts",
	"Fahrertür","Beifahrertür","Heckklappe","Zierteile und Stoßstangen","Felgen","Reifen","Sitze","Innenraum","Scheiben","Anbauteile"]
## Alles, was zur Karosserie gehört, für „ganze Karosserie“.
const BODY := [Zone.HOOD,Zone.FRONT,Zone.REAR,Zone.ROOF,Zone.FRONT_LEFT,Zone.FRONT_RIGHT,Zone.SIDE_LEFT,Zone.SIDE_RIGHT,Zone.DOOR_LEFT,Zone.DOOR_RIGHT,Zone.TRUNK]
const SWATCHES := ["#f4f4f0","#b9bdc1","#6f767c","#30353a","#101214","#5a3a28",
	"#7d1118","#d02027","#f0532d","#f58a1f","#f9c22e","#fff06a",
	"#1f5130","#2f9e44","#8ce04a","#0f6f73","#25c2c7","#9be7f5",
	"#142a63","#2563d9","#6aa6ff","#4a1d7a","#9b4de0","#ff69b4",
	"#dca737","#f7dc8b","#b87333","#7f5af0","#ff2e88","#00f5a0"]
const LIMIT := 160
## In derselben Liste stecken Muster und Aufkleber, so wandern sie von allein durch Spielstand und Netz:
## {PATTERN+Nummer: [Muster, Größe in m, Drehung, Farbe]} und {STICKER+n: [Motiv, Ort, Richtung, Größe, Drehung, Gruppe]}.
## Ort und Richtung gelten im Raum des ganzen Gegenstands.
const PATTERN := 1000
const STICKER := 9000
const MOST := 12
const PATTERNS := ["Ohne","Streifen","Schachbrett","Punkte","Schotten","Tarnung","Tiger","Leopard","Flammen","Sterne","Herzen","Waben","Zickzack","Ziegel","Farbspritzer","Verlauf"]
const STICKERS := ["Stern","Herz","Totenkopf","Flamme","Blitz","Smiley","Krone","Würfel","Dreizehn","Pfote","Bombe","Strahlung",
	"Auge","Lippen","Blume","Geldschein","Mond","Kaktus","Heat","County Crew","Einschuss","Gräte","Geist","Zielflagge"]
const COAT := preload("res://coat.gdshader")
const SHEET := "res://textures/stickers.png"
static var _tinted := {}


## Nur gültige Farben mit gültigen Nummern (kommt auch übers Netz herein).
static func clean(value: Variant, highest: int) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for key: Variant in value:
			if key is int and key>=PATTERN and key<PATTERN+highest:
				var look: Variant = value[key]
				if look is Array and look.size()==4 and look[0] is int and look[0]>0 and look[0]<PATTERNS.size() and _number(look[1]) and _number(look[2]) and look[3] is Color and result.size()<LIMIT*2:
					result[key] = [look[0],clampf(look[1],0.004,6.0),fposmod(look[2],TAU),_shade(look[3])]
			elif key is int and key>=STICKER and key<STICKER+MOST:
				var print: Variant = value[key]
				if print is Array and print.size()==6 and print[0] is int and print[0]>=0 and print[0]<STICKERS.size() and print[1] is Vector3 and print[1].is_finite() and print[2] is Vector3 and print[2].is_finite() and _number(print[3]) and _number(print[4]) and print[5] is int:
					result[key] = [print[0],(print[1] as Vector3).limit_length(6.0),(print[2] as Vector3).normalized() if print[2].length_squared()>0.01 else Vector3.BACK,clampf(print[3],0.008,2.5),fposmod(print[4],TAU),print[5]]
			elif key is int and key>=0 and key<highest and value[key] is Color and result.size()<LIMIT:
				var tint: Color = value[key]
				if is_finite(tint.r) and is_finite(tint.g) and is_finite(tint.b):
					result[key] = Color(clampf(tint.r,0,1),clampf(tint.g,0,1),clampf(tint.b,0,1))
	return result


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


static func _shade(tint: Color) -> Color:
	return Color(clampf(tint.r,0,1),clampf(tint.g,0,1),clampf(tint.b,0,1)) if is_finite(tint.r+tint.g+tint.b) else Color.WHITE


## Nur die Farben, ohne Muster und Aufkleber.
static func plain(job: Dictionary) -> Dictionary:
	if not fancy(job):
		return job
	var result := {}
	for key: int in job:
		if key<PATTERN:
			result[key] = job[key]
	return result


static func fancy(job: Dictionary) -> bool:
	return job.keys().any(func(key): return int(key)>=PATTERN)


static func stickers(job: Dictionary) -> Array:
	var result := []
	for n in MOST:
		if job.has(STICKER+n):
			result.append(STICKER+n)
	return result


## Lage eines Teils im Gegenstand, ohne die Lage der Wurzel selbst.
static func rest_of(part: Node3D, root: Node) -> Transform3D:
	var pose := part.transform
	var node := part.get_parent()
	while node and node!=root:
		if node is Node3D:
			pose = (node as Node3D).transform*pose
		node = node.get_parent()
	return pose


## Vom Gegenstand auf das Bild: x und y von -0,5 bis 0,5, z ist der Abstand zur Fläche.
static func sticker_pose(print: Array) -> Transform3D:
	var out: Vector3 = print[2]
	var up := Vector3.UP if absf(out.y)<0.85 else Vector3.FORWARD
	var side := up.cross(out).normalized()
	up = out.cross(side).normalized().rotated(out,-float(print[4]))
	side = up.cross(out).normalized()
	return Transform3D(Basis(side*float(print[3]),up*float(print[3]),out*float(print[3])),print[1]).affine_inverse()


## Überzug für ein Teil. looks: {Platz im Shader: [Farbe oder null, Muster oder null]}, prints: [[Aufkleber, erlaubte Plätze als Bits]].
## null, wenn es nichts zu zeigen gibt.
static func overlay(looks: Dictionary, prints: Array, rest: Transform3D, bounds: AABB, mode := 0, finish := Vector2(0.7,0.0)) -> ShaderMaterial:
	var coats: Array[Vector4] = []
	var ways: Array[Vector4] = []
	var inks: Array[Vector3] = []
	coats.resize(18)
	ways.resize(18)
	inks.resize(18)
	var any := false
	for place: int in looks:
		var tint: Variant = looks[place][0]
		var look: Variant = looks[place][1]
		if tint is Color:
			var line: Color = tint
			coats[place] = Vector4(line.r,line.g,line.b,1.0)
			any = true
		if look is Array:
			var line: Color = look[3]
			ways[place] = Vector4(look[0],look[1],look[2],1.0)
			inks[place] = Vector3(line.r,line.g,line.b)
			any = true
	var space := (rest*bounds).grow(0.002)
	var poses: Array[Projection] = []
	var tiles := PackedFloat32Array()
	var masks := PackedInt32Array()
	for entry: Array in prints:
		var print: Array = entry[0]
		if space.grow(float(print[3])*0.72).has_point(print[1]) and poses.size()<MOST and int(entry[1])!=0:
			poses.append(Projection(sticker_pose(print)))
			tiles.append(float(print[0]))
			masks.append(int(entry[1]))
	if not any and poses.is_empty():
		return null
	var skin := ShaderMaterial.new()
	skin.shader = COAT
	skin.set_shader_parameter("mode",mode)
	skin.set_shader_parameter("coat",coats)
	skin.set_shader_parameter("look",ways)
	skin.set_shader_parameter("ink",inks)
	skin.set_shader_parameter("rest",Projection(rest))
	skin.set_shader_parameter("gloss",finish.x)
	skin.set_shader_parameter("metal",finish.y)
	if not poses.is_empty():
		var count := poses.size()
		while poses.size()<MOST:
			poses.append(Projection.IDENTITY)
			tiles.append(0.0)
			masks.append(0)
		skin.set_shader_parameter("stickers",count)
		skin.set_shader_parameter("place",poses)
		skin.set_shader_parameter("tile",tiles)
		skin.set_shader_parameter("prints",masks)
		skin.set_shader_parameter("sheet",load(SHEET))
	return skin


## Muster und Aufkleber auf alle Teile eines Gegenstands legen; nummeriert wie pieces(). colors: auch die Grundfarben
## als Überzug (Kleidung, deren Material sich mehrere Teile teilen).
static func dress(root: Node3D, job: Dictionary, colors := false) -> void:
	var parts := pieces(root)
	var prints := stickers(job).map(func(key): return [job[key],1])
	for index in parts.size():
		var part := parts[index]
		if not part.mesh:
			continue
		var base := part.material_override as StandardMaterial3D
		var finish := Vector2(base.roughness,base.metallic) if base else Vector2(0.8,0.0)
		part.material_overlay = overlay({0:[job.get(index) if colors else null,job.get(PATTERN+index)]},prints,rest_of(part,root),part.mesh.get_aabb(),0,finish)


static func same(a: Dictionary, b: Dictionary) -> bool:
	return a==b


## "#a1b2c3", "a1b2c3" oder "abc"; sonst null.
static func hex(text: String) -> Variant:
	var value := text.strip_edges().trim_prefix("#")
	if value.length() not in [3,6] or not value.is_valid_hex_number():
		return null
	return Color(value)


## Das Aufleuchten des gewählten Teils (paint_view.gd) hängt mit am Modell und darf die Nummern nicht verschieben.
static func pieces(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if not part.has_meta("glow") and not part.has_meta("detail"):
			result.append(part)
	return result


## Gleiche Oberfläche, andere Farbe. Gleiche Farben teilen sich ein Material.
static func tint(source: Material, color: Color) -> Material:
	var base := source as StandardMaterial3D
	if not base:
		return source
	var key := "%s/%.2f/%.2f/%s" % [color.to_html(false),base.metallic,base.roughness,base.emission_enabled]
	if not _tinted.has(key):
		var copy := base.duplicate() as StandardMaterial3D
		copy.albedo_color = Color(color,base.albedo_color.a)
		if copy.emission_enabled:
			copy.emission = color
		_tinted[key] = copy
	return _tinted[key]


static func apply(root: Node, paint: Dictionary) -> void:
	if paint.is_empty():
		return
	var parts := pieces(root)
	for index: int in paint:
		if index<parts.size():
			parts[index].material_override = tint(parts[index].material_override,paint[index])
	if fancy(paint):
		dress(root,paint)


## Lackierungen, mit denen Autos im Straßenverkehr herumfahren. Gleiche Nummer, gleiches Auto.
static func street(serial: int, base: Color) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["street_paint",serial])
	var job := {}
	var accent := Color(SWATCHES[rng.randi_range(0,SWATCHES.size()-1)])
	var dark := Color("#17191c")
	match rng.randi_range(0,11):
		0,1:
			job[Zone.ROOF] = dark if base.get_luminance()>0.12 else Color("#e8e6de")
		2:
			for zone in [Zone.HOOD,Zone.ROOF,Zone.TRUNK]:
				job[zone] = dark
		3:
			for zone in [Zone.DOOR_LEFT,Zone.DOOR_RIGHT]:
				job[zone] = accent
		4:
			for zone in [Zone.FRONT_LEFT,Zone.FRONT_RIGHT,Zone.FRONT,Zone.HOOD]:
				job[zone] = accent
		5:
			# Zusammengeflickt: ein Teil vom Schrottplatz.
			job[[Zone.HOOD,Zone.DOOR_LEFT,Zone.FRONT_RIGHT,Zone.TRUNK][rng.randi_range(0,3)]] = Color("#6f6a62")
	if rng.randf()<0.30:
		job[Zone.RIMS] = [dark,Color("#dca737"),Color("#f4f4f0"),accent][rng.randi_range(0,3)]
	if rng.randf()<0.15:
		job[Zone.SEATS] = [Color("#7d1118"),Color("#d9d0bd"),dark][rng.randi_range(0,2)]
	return job


## Grundfarbe eines Autos im Straßenverkehr.
static func street_base(serial: int) -> Color:
	const COLORS := ["#58747c","#875956","#a4a59b","#58654a","#514f64","#997953","#2a2e33","#d8d8d2","#8e1f24","#23467a",
		"#b8bcc0","#c86a26","#2f5d3c","#d9b23c","#3a7f86","#5c2f4f"]
	return Color(COLORS[posmod(hash(["street_base",serial]),COLORS.size())])
