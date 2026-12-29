extends Node3D
## Feuerwache: rote Halle mit offenem Tor, Schlauchregale, Spinde mit Einsatzkleidung, Rutschstange, Küchenecke und
## Schlauchturm. Das Löschfahrzeug darin ist ein normaler Wagen (county_garage_fleet.gd).
## Ursprung: Mitte des Erdgeschosses, +z zeigt zur Straße.

const Props := preload("res://prop_mesh.gd")
const Merge := preload("res://static_merge.gd")
## Stellplatz des Löschfahrzeugs in der Halle
const BAY := Vector3(0,0.12,1.2)
const KEEPER := Vector3(-7.4,0.10,-5.6)

var _body: StaticBody3D


static func facade(site: Node3D, w: float, d: float, h: float) -> void:
	var red := "#a8261f"
	var brick := "#8d3b2c"
	var white := "#efe9dc"
	# Schlauchturm
	site._box(Vector3(-w*0.5+2.3,h+3.2,-d*0.5+2.4),Vector3(3.6,6.4,3.6),brick,true)
	site._box(Vector3(-w*0.5+2.3,h+6.55,-d*0.5+2.4),Vector3(4.1,0.35,4.1),white,true)
	for side in [-1,1]:
		site._box(Vector3(-w*0.5+2.3+side*1.83,h+4.6,-d*0.5+2.4),Vector3(0.10,1.7,1.3),"#33454f")
		site._box(Vector3(-w*0.5+2.3,h+4.6,-d*0.5+2.4+side*1.83),Vector3(1.3,1.7,0.10),"#33454f")
	# Torrahmen und aufgerolltes Tor
	for side in [-1,1]:
		site._box(Vector3(side*2.85,1.75,d*0.5+0.12),Vector3(0.45,3.5,0.35),red)
	site._box(Vector3(0,3.62,d*0.5+0.12),Vector3(6.15,0.45,0.35),red)
	site._box(Vector3(0,3.20,d*0.5-0.20),Vector3(5.2,0.42,0.42),"#c9ced0")
	# Gelb-rote Streifen auf der Ausfahrt
	for i in 7:
		site._box(Vector3(-2.4+i*0.8,0.09,d*0.5+0.55),Vector3(0.40,0.012,0.9),"#e0b23a" if i%2==0 else red)


func build(site: Node3D) -> void:
	name = "Einrichtung"
	site.set_meta("cashier_station",KEEPER)
	_body = StaticBody3D.new()
	add_child(_body)
	var look := Node3D.new()
	add_child(look)
	var red := Props.material("#b32a22",0.0,0.6)
	var steel := Props.material("#8d989d",0.6,0.35)
	var wood := Props.material("#7a5a3c",0.0,0.8)
	var dark := Props.material("#23292d",0.2,0.5)
	var hose := Props.material("#d9d2bb",0.0,0.95)
	var coat := Props.material("#b98a35",0.0,0.9)
	var stripe := Props.material("#e6ef6a",0.0,0.5)
	Props.box(look,Vector3(21.5,0.02,16.5),Vector3(0,0.125,0),Props.material("#565b5e",0.0,0.7))
	for side in [-1,1]:
		Props.box(look,Vector3(0.16,0.006,12.0),Vector3(side*1.75,0.138,1.6),stripe)
	Props.box(look,Vector3(21.4,0.02,16.4),Vector3(0,4.655,0),Props.material("#b9b6ad",0.0,0.9))
	# Schlauchregale links an der Wand
	for i in 3:
		var at := Vector3(-10.4,0.12,4.6-i*2.5)
		_solid(look,Vector3(0.55,2.2,2.1),at+Vector3(0,1.1,0),steel)
		for row in 3:
			for k in 3:
				var roll := Props.cylinder(look,0.26,0.13,at+Vector3(0.30,0.45+row*0.66,-0.66+k*0.66),hose)
				roll.rotation.z = PI*0.5
				var hub := Props.cylinder(look,0.07,0.15,at+Vector3(0.31,0.45+row*0.66,-0.66+k*0.66),red)
				hub.rotation.z = PI*0.5
	# Spinde mit Einsatzkleidung rechts
	for i in 7:
		var at := Vector3(10.35,0.12,6.6-i*1.15)
		_solid(look,Vector3(0.60,2.1,0.06),at+Vector3(0,1.05,0.55),red)
		Props.box(look,Vector3(0.05,2.1,1.10),at+Vector3(0.28,1.05,0),red)
		Props.box(look,Vector3(0.60,0.05,1.10),at+Vector3(0,1.78,0),red)
		Props.box(look,Vector3(0.24,0.78,0.52),at+Vector3(0.05,1.18,0),coat)
		for y: float in [0.92,1.22]:
			Props.box(look,Vector3(0.25,0.05,0.53),at+Vector3(0.05,y,0),stripe)
		Props.box(look,Vector3(0.30,0.16,0.34),at+Vector3(0.0,1.90,0),Props.material("#c62f25" if i%3 else "#ece7da",0.1,0.4))
		Props.box(look,Vector3(0.28,0.26,0.36),at+Vector3(0.0,0.13,0),dark)
	# Rutschstange mit Loch in der Decke
	Props.cylinder(look,0.05,4.6,Vector3(7.2,2.4,-5.4),Props.material("#d9b451",0.8,0.2))
	Props.cylinder(look,0.95,0.05,Vector3(7.2,4.62,-5.4),dark)
	Props.cylinder(look,0.85,0.10,Vector3(7.2,0.17,-5.4),Props.material("#2f6f9a",0.0,0.9))
	# Meldetisch und Küchenecke hinten links
	_solid(look,Vector3(2.6,0.95,0.70),Vector3(-7.4,0.60,-4.7),wood)
	Props.box(look,Vector3(0.46,0.32,0.05),Vector3(-7.9,1.27,-4.8),dark)
	Props.box(look,Vector3(0.24,0.16,0.20),Vector3(-6.7,1.15,-4.7),red)
	_solid(look,Vector3(3.0,0.92,0.62),Vector3(-3.6,0.58,-8.05),steel)
	_solid(look,Vector3(1.9,0.74,0.95),Vector3(-3.4,0.49,-5.6),wood)
	for side in [-1,1]:
		_solid(look,Vector3(1.8,0.44,0.34),Vector3(-3.4,0.34,-5.6+side*0.85),wood)
	# Tafel und Alarmglocke
	Props.box(look,Vector3(2.4,1.3,0.05),Vector3(3.4,1.9,-8.30),Props.material("#2c4a3d",0.0,0.9))
	var bell := Props.cylinder(look,0.22,0.10,Vector3(1.6,2.6,-8.25),red)
	bell.rotation.x = PI*0.5
	var glow := Props.material("#fff4dc")
	glow.emission_enabled = true
	glow.emission = Color("#ffeccc")
	glow.emission_energy_multiplier = 1.3
	for x: float in [-6.0,0.0,6.0]:
		for z: float in [-4.5,3.5]:
			Props.box(look,Vector3(2.4,0.05,0.30),Vector3(x,4.62,z),glow)
	Merge.merge(look)
	for part: GeometryInstance3D in look.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 75.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label("FEUERWACHE 1",80,Vector3(0,3.62,8.82),Color("#fff2d8"))
	_label("EINSATZPLAN",30,Vector3(3.4,2.40,-8.26),Color("#e9f4ea"))


func _solid(look: Node3D, size: Vector3, at: Vector3, surface: Material) -> void:
	Props.box(look,size,at,surface)
	Props.solid_box(_body,size,at)


func _label(text: String, size: int, at: Vector3, tint: Color) -> void:
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = size
	sign.pixel_size = 0.0060
	sign.outline_size = 10
	sign.modulate = tint
	sign.outline_modulate = Color("#4a120d")
	sign.position = at
	sign.visibility_range_end = 60.0
	add_child(sign)
