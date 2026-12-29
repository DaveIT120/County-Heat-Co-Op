extends Node3D
## County Hospital auf dem alten Startplatz: Empfang mit Behandlung gegen Geld, Wartebereich, drei Behandlungsplätze
## (die Betten sind echte Betten, resting.gd), Schockraum, oben ein Bettenhaus als Fassade. Davor stehen die Rettungswagen.
## Ursprung wie beim Gebäude: Mitte des Erdgeschosses, +z zeigt zur Straße.

const Props := preload("res://prop_mesh.gd")
const Merge := preload("res://static_merge.gd")
const DESK := Vector3(-5.4,0.08,-1.3)
const KEEPER := Vector3(-5.4,0.10,-2.45)
## Stellplätze der Rettungswagen, vom Gebäude aus.
const BAYS := [Vector3(3.6,0.12,13.1),Vector3(7.7,0.12,13.1)]
const BLUE := "#1f6fa8"

var _body: StaticBody3D


## Kosten der Behandlung: Grundpreis, fehlende Gesundheit, Brüche, abgetrennter Arm.
static func price(health: int, broken: int, lost_arm: bool) -> int:
	if health>=100 and broken==0 and not lost_arm:
		return 0
	return 40+maxi(0,100-health)*2+broken*70+(260 if lost_arm else 0)


## Bettenhaus, Vordach und Schilder als Teil der Gebäudehülle (county_building.gd _box).
static func facade(site: Node3D, w: float, d: float, h: float) -> void:
	var white := "#eef2f1"
	var top := h+0.24
	var tall := 7.0
	site._box(Vector3(0,top+tall*0.5,-0.4),Vector3(w-1.2,tall,d-1.6),white,true)
	site._box(Vector3(0,top+tall+0.14,-0.4),Vector3(w-0.8,0.28,d-1.2),"#8c989c",true)
	for level in 2:
		var y := top+1.75+level*3.3
		for side in [-1,1]:
			site._box(Vector3(0,y,-0.4+side*(d-1.6)*0.5),Vector3(w-2.4,1.45,0.10),"#3f6f86")
			site._box(Vector3(side*(w-1.2)*0.5,y,-0.4),Vector3(0.10,1.45,d-3.4),"#3f6f86")
			for i in 9:
				site._box(Vector3(-w*0.5+1.6+i*(w-3.2)/8.0,y,-0.4+side*(d-1.5)*0.5),Vector3(0.16,1.5,0.12),white)
			for i in 6:
				site._box(Vector3(side*(w-1.1)*0.5,y,-d*0.5+1.9+i*(d-5.4)/5.0),Vector3(0.12,1.5,0.16),white)
		site._box(Vector3(0,y+1.05,-0.4),Vector3(w-1.12,0.14,d-1.52),BLUE)
	# Vordach der Notaufnahme
	site._box(Vector3(0,3.15,d*0.5+1.55),Vector3(7.0,0.26,3.0),BLUE,true)
	site._box(Vector3(0,3.15,d*0.5+3.07),Vector3(7.0,0.44,0.06),"#d23b32")
	for side in [-1,1]:
		site._box(Vector3(side*3.2,1.55,d*0.5+2.8),Vector3(0.24,3.10,0.24),white,true)
	# Weißes Kreuz auf blauem Feld, von beiden Seiten zu sehen
	for side in [-1,1]:
		var z: float = -0.4+side*((d-1.6)*0.5+0.12)
		site._box(Vector3(w*0.33,top+tall*0.5+0.1,z),Vector3(3.0,3.0,0.16),BLUE)
		site._box(Vector3(w*0.33,top+tall*0.5+0.1,z+side*0.05),Vector3(2.1,0.62,0.16),white)
		site._box(Vector3(w*0.33,top+tall*0.5+0.1,z+side*0.05),Vector3(0.62,2.1,0.16),white)


## Bettenhaus hinter dem Altbau, wo früher die Hubschrauber standen. Oben landet der Rettungshubschrauber.
static func wing(site: Node3D) -> void:
	var white := "#eef2f1"
	var glass := "#3f6f86"
	var mid := Vector3(0,0,-14.1)
	var size := Vector3(20.4,16.2,12.9)
	site._box(mid+Vector3.UP*size.y*0.5,size,white,true)
	for level in 5:
		var y := 1.85+level*3.15
		for side in [-1,1]:
			if side<0 or level>=3:
				site._box(mid+Vector3(0,y,side*size.z*0.5),Vector3(size.x-1.8,1.45,0.10),glass)
				for i in 10:
					site._box(mid+Vector3(-size.x*0.5+0.9+i*(size.x-1.8)/9.0,y,side*(size.z+0.06)*0.5),Vector3(0.16,1.5,0.12),white)
			site._box(mid+Vector3(side*size.x*0.5,y,0),Vector3(0.10,1.45,size.z-1.8),glass)
			for i in 7:
				site._box(mid+Vector3(side*(size.x+0.06)*0.5,y,-size.z*0.5+0.9+i*(size.z-1.8)/6.0),Vector3(0.12,1.5,0.16),white)
	site._box(mid+Vector3.UP*(size.y+0.14),Vector3(size.x+0.5,0.28,size.z+0.5),"#8c989c",true)
	# Landeplatz
	var deck := size.y+0.28
	site._box(mid+Vector3.UP*(deck+0.30),Vector3(11.6,0.60,11.6),"#434c50",true)
	for side in [-1,1]:
		site._box(mid+Vector3(side*5.5,deck+0.61,0),Vector3(0.30,0.03,11.2),"#e8bf65")
		site._box(mid+Vector3(0,deck+0.61,side*5.5),Vector3(11.2,0.03,0.30),"#e8bf65")
		site._box(mid+Vector3(side*8.2,deck+1.0,-3.2),Vector3(2.2,2.0,2.6),"#a9b3b6",true)
	var craft := Node3D.new()
	craft.name = "Dachhubschrauber"
	craft.position = mid+Vector3(0,deck+0.62,-0.6)
	site.add_child(craft)
	preload("res://aircraft_kits.gd").show_model(craft,"medical")
	for part: GeometryInstance3D in craft.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 260.0
	var body := StaticBody3D.new()
	craft.add_child(body)
	Props.solid_box(body,Vector3(2.24,2.25,4.35),Vector3(0,1.12,-0.23))


func build(site: Node3D) -> void:
	name = "Einrichtung"
	site.set_meta("cashier_station",KEEPER)
	_body = StaticBody3D.new()
	add_child(_body)
	var look := Node3D.new()
	add_child(look)
	var white := Props.material("#e9eeec",0.0,0.7)
	var blue := Props.material("#2b7fb8",0.0,0.6)
	var pale := Props.material("#bfe0dc",0.0,0.85)
	var steel := Props.material("#9aa5aa",0.6,0.35)
	var dark := Props.material("#20282c",0.2,0.5)
	var linen := Props.material("#f6f8f7",0.0,0.95)
	var screen := Props.material("#0f1c1a")
	var pulse := Props.material("#43f08a")
	pulse.emission_enabled = true
	pulse.emission = Color("#43f08a")
	var floor_y := 0.08
	Props.box(look,Vector3(19.6,0.012,14.6),Vector3(0,floor_y+0.045,0),Props.material("#cfd9d6",0.0,0.45))
	Props.box(look,Vector3(19.6,0.02,14.6),Vector3(0,4.56,0),white)
	Props.box(look,Vector3(0.22,0.004,14.2),Vector3(1.5,floor_y+0.052,0),Props.material("#d23b32"))
	Props.box(look,Vector3(0.22,0.004,14.2),Vector3(-1.5,floor_y+0.052,0),blue)
	for side in [-1,1]:
		Props.box(look,Vector3(0.03,1.05,14.4),Vector3(side*9.84,floor_y+0.53,0),pale)
	# Empfang
	_solid(look,Vector3(5.2,1.02,0.72),DESK+Vector3(0,0.51,0),white)
	Props.box(look,Vector3(5.35,0.06,0.86),DESK+Vector3(0,1.05,0),blue)
	Props.box(look,Vector3(1.1,0.56,0.03),DESK+Vector3(0,0.52,0.375),blue)
	Props.box(look,Vector3(0.36,0.11,0.02),DESK+Vector3(0,0.52,0.395),linen)
	Props.box(look,Vector3(0.11,0.36,0.02),DESK+Vector3(0,0.52,0.395),linen)
	for x: float in [-1.5,1.5]:
		Props.box(look,Vector3(0.52,0.34,0.04),DESK+Vector3(x,1.34,-0.10),dark)
		Props.box(look,Vector3(0.06,0.14,0.06),DESK+Vector3(x,1.14,-0.12),steel)
	Props.box(look,Vector3(0.30,0.03,0.22),DESK+Vector3(0.6,1.095,0.05),linen)
	_label("EMPFANG",64,DESK+Vector3(0,2.45,0.1),Color("#8fd4ff"))
	Props.area(self,Vector3(5.4,1.4,1.2),DESK+Vector3(0,1.05,0.1),&"hospital_desk")
	# Medikamentenschränke hinter dem Empfang
	for i in 4:
		var at := Vector3(-8.7+i*1.75,floor_y,-7.1)
		_solid(look,Vector3(1.6,2.2,0.42),at+Vector3(0,1.10,0),white)
		for row in 4:
			Props.box(look,Vector3(1.46,0.42,0.02),at+Vector3(0,0.36+row*0.50,0.215),Props.material("#8fb6bd",0.1,0.2))
			for k in 6:
				Props.box(look,Vector3(0.14,0.10+0.05*((k+row+i)%4),0.02),at+Vector3(-0.58+k*0.23,0.25+row*0.50,0.232),Props.material(["#d23b32","#2b7fb8","#e8b83a","#f1f1ec","#5da36a"][(k*2+row+i)%5]))
	# Wartebereich links vorn: Stuhlreihen, Tisch, Pflanze, Getränkeautomat
	for row in 2:
		for i in 5:
			var at := Vector3(-8.7+i*1.15,floor_y,3.0+row*2.6)
			_solid(look,Vector3(0.56,0.09,0.54),at+Vector3(0,0.44,0),blue)
			_solid(look,Vector3(0.56,0.52,0.08),at+Vector3(0,0.76,0.27 if row==1 else -0.27),blue)
			for foot in [-1,1]:
				Props.box(look,Vector3(0.04,0.40,0.46),at+Vector3(foot*0.23,0.20,0),steel)
	_solid(look,Vector3(1.5,0.42,0.70),Vector3(-6.4,floor_y+0.21,4.3),white)
	for i in 3:
		Props.box(look,Vector3(0.22,0.012,0.30),Vector3(-6.8+i*0.36,floor_y+0.43,4.28),Props.material(["#c2453b","#d8a53a","#3f6f86"][i]))
	_solid(look,Vector3(0.95,1.95,0.80),Vector3(-9.25,floor_y+0.98,0.9),Props.material("#b32d2a",0.1,0.5))
	Props.box(look,Vector3(0.02,1.2,0.52),Vector3(-8.76,floor_y+1.2,0.9),screen)
	# Behandlungsplätze rechts mit Vorhängen
	for i in 3:
		_bay(look,Vector3(7.9,floor_y,4.6-i*4.4),white,blue,pale,steel,linen,screen,pulse,i)
	_label("NOTAUFNAHME",52,Vector3(4.4,3.35,6.9),Color("#ff9c8f"),PI)
	_label("BEHANDLUNG",52,Vector3(3.9,2.75,0.2),Color("#8fd4ff"),-PI*0.5)
	# Fahrbare Trage im Gang
	var cart := Vector3(3.0,floor_y,-6.0)
	_solid(look,Vector3(0.72,0.10,1.95),cart+Vector3(0,0.86,0),steel)
	Props.box(look,Vector3(0.66,0.12,1.85),cart+Vector3(0,0.95,0),Props.material("#e2852f",0.0,0.8))
	for x in [-1,1]:
		for z in [-1,1]:
			Props.box(look,Vector3(0.05,0.80,0.05),cart+Vector3(x*0.28,0.44,z*0.75),steel)
	# Deckenlicht
	var glow := Props.material("#f2fbff")
	glow.emission_enabled = true
	glow.emission = Color("#eaf7ff")
	glow.emission_energy_multiplier = 1.3
	for x: float in [-6.0,0.0,6.4]:
		for z: float in [-4.6,0.0,4.6]:
			Props.box(look,Vector3(1.9,0.05,0.42),Vector3(x,4.52,z),glow)
	Merge.merge(look)
	for part: GeometryInstance3D in look.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 75.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Außen: Markierung der Rettungswagen und Schild am Vordach
	var line := Props.material("#f4f1e4")
	for bay: Vector3 in BAYS:
		for side in [-1,1]:
			Props.box(self,Vector3(0.12,0.012,5.8),Vector3(bay.x+side*1.95,0.09,bay.z-0.1),line).visibility_range_end = 90.0
	_label("RETTUNGSWAGEN",60,Vector3((BAYS[0].x+BAYS[1].x)*0.5,0.10,9.8),Color("#f4f1e4"),0.0,-PI*0.5)
	_label("NOTAUFNAHME",90,Vector3(0,3.15,10.62),Color.WHITE)


func _bay(look: Node3D, at: Vector3, white: Material, blue: Material, pale: Material, steel: Material, linen: Material, screen: Material, pulse: Material, index: int) -> void:
	# Bett: Kopfende an der Wand (+x)
	_solid(look,Vector3(2.15,0.12,1.0),at+Vector3(0.6,0.46,0),steel)
	Props.box(look,Vector3(2.05,0.16,0.94),at+Vector3(0.6,0.58,0),linen)
	Props.box(look,Vector3(1.25,0.05,0.98),at+Vector3(0.18,0.68,0),blue if index%2==0 else pale)
	Props.box(look,Vector3(0.42,0.12,0.66),at+Vector3(1.32,0.72,0),linen)
	_solid(look,Vector3(0.08,1.05,1.0),at+Vector3(1.70,0.60,0),white)
	for x: float in [-0.35,1.55]:
		for z in [-1,1]:
			Props.box(look,Vector3(0.06,0.42,0.06),at+Vector3(x,0.21,z*0.42),steel)
	var bed := Node3D.new()
	bed.position = at+Vector3(0.6,0,0)
	bed.rotation.y = -PI*0.5
	bed.set_meta("rest_top",0.68)
	bed.add_to_group("house_bed")
	add_child(bed)
	# Monitor, Infusion, Rollwagen
	Props.box(look,Vector3(0.05,1.5,0.05),at+Vector3(1.55,0.75,-0.85),steel)
	Props.box(look,Vector3(0.10,0.36,0.46),at+Vector3(1.50,1.62,-0.85),white)
	Props.box(look,Vector3(0.02,0.29,0.39),at+Vector3(1.44,1.62,-0.85),screen)
	for i in 7:
		Props.box(look,Vector3(0.012,0.012+0.05*float([0,1,3,0,1,0,2][i]),0.030),at+Vector3(1.428,1.64,-0.99+i*0.046),pulse)
	Props.box(look,Vector3(0.03,1.95,0.03),at+Vector3(1.45,0.98,0.80),steel)
	Props.box(look,Vector3(0.05,0.26,0.16),at+Vector3(1.45,1.80,0.80),Props.material("#cfe9f2"))
	_solid(look,Vector3(0.46,0.80,0.50),at+Vector3(-0.95,0.40,-1.25),white)
	for i in 3:
		Props.box(look,Vector3(0.10,0.02,0.24),at+Vector3(-1.08+i*0.13,0.815,-1.25),steel)
	# Vorhang zum nächsten Platz
	Props.box(look,Vector3(3.6,0.04,0.04),at+Vector3(0.05,2.45,2.15),steel)
	for i in 14:
		Props.box(look,Vector3(0.15,1.95,0.05),at+Vector3(-0.15+i*0.145,1.45,2.15+(i%2)*0.05),pale if i%2 else Props.material("#a9d2cd",0.0,0.9))


func _solid(look: Node3D, size: Vector3, at: Vector3, surface: Material) -> void:
	Props.box(look,size,at,surface)
	Props.solid_box(_body,size,at)


func _label(text: String, size: int, at: Vector3, tint: Color, yaw := 0.0, pitch := 0.0) -> void:
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = size
	sign.pixel_size = 0.0065
	sign.outline_size = 10
	sign.modulate = tint
	sign.outline_modulate = Color("#16303f")
	sign.position = at
	sign.rotation = Vector3(pitch,yaw,0)
	sign.visibility_range_end = 60.0
	add_child(sign)
