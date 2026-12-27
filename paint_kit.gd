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
static var _tinted := {}


## Nur gültige Farben mit gültigen Nummern (kommt auch übers Netz herein).
static func clean(value: Variant, highest: int) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for key: Variant in value:
			if key is int and key>=0 and key<highest and value[key] is Color and result.size()<LIMIT:
				var tint: Color = value[key]
				if is_finite(tint.r) and is_finite(tint.g) and is_finite(tint.b):
					result[key] = Color(clampf(tint.r,0,1),clampf(tint.g,0,1),clampf(tint.b,0,1))
	return result


static func same(a: Dictionary, b: Dictionary) -> bool:
	return a==b


## "#a1b2c3", "a1b2c3" oder "abc"; sonst null.
static func hex(text: String) -> Variant:
	var value := text.strip_edges().trim_prefix("#")
	if value.length() not in [3,6] or not value.is_valid_hex_number():
		return null
	return Color(value)


static func pieces(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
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
