extends RefCounted
## Ausführungen des Hubschraubers (field_helicopter.gd): Farbe, Anbauten, Preis, nötige Stufe und was der Linksklick macht.
## Das Grundmodell kommt aus field_helicopter.build_shell und ist bei allen gleich.

const Props := preload("res://prop_mesh.gd")
## Kennung für den Fuhrpark (county_garage_fleet.gd)
const SEEDS := {-21:"civil",-22:"military",-23:"medical",-24:"news",-25:"fire"}
const KINDS := {
	"civil":{"name":"Hubschrauber","paint":"#d8813d","price":18000,"level":6,"text":"Der schlichte Zweisitzer. Fliegt überallhin."},
	"news":{"name":"Nachrichtenhubschrauber","paint":"#26408f","price":24000,"level":8,"text":"Kamera unterm Bug. Über Bränden und Verfolgungsjagden gibt es Geld für die Bilder."},
	"medical":{"name":"Rettungshubschrauber","paint":"#f1f3ee","price":29000,"level":9,"text":"Gelandet versorgt er alle Spieler ringsum, auch gebrochene Beine."},
	"fire":{"name":"Löschhubschrauber","paint":"#b3201a","price":32000,"level":10,"text":"Wassertank unterm Bauch. Löscht Brände aus der Luft."},
	"military":{"name":"Kampfhubschrauber","paint":"#4b5640","price":75000,"level":14,"text":"Zwei Raketenbehälter. Zwei Stück stehen auch auf der Luftwaffenbasis."},
}


static func seed_of(role: String) -> int:
	return int(SEEDS.find_key(role))


static func build(root: Node3D, role: String) -> void:
	var dark := Props.material("#20262a",0.3,0.45)
	var steel := Props.material("#9aa3a7",0.6,0.3)
	var white := Props.material("#f4f2ea",0.0,0.45)
	for side: float in [-1.0,1.0]:
		match role:
			"civil":
				Props.box(root,Vector3(0.02,0.10,3.2),Vector3(side*1.118,0.60,-0.20),white)
				_text(root,"COUNTY AIR",Vector3(side*0.262,1.56,2.45),side,0.0030,Color("#fdf6e6"))
			"military":
				# Stummelflügel mit Raketenbehälter
				Props.box(root,Vector3(0.95,0.09,0.62),Vector3(side*1.50,1.02,0.62),dark)
				var pod := Props.cylinder(root,0.21,1.35,Vector3(side*1.78,0.76,0.42),Props.material("#39422f",0.2,0.6))
				pod.rotation.x = PI*0.5
				for i in 7:
					var out := Vector2.ZERO if i==0 else Vector2.from_angle(i*TAU/6.0)*0.125
					var tube := Props.cylinder(root,0.044,0.05,Vector3(side*1.78+out.x,0.76+out.y,-0.27),dark)
					tube.rotation.x = PI*0.5
				for spot: Array in [[-0.9,0.62,0.9],[0.55,0.86,0.7],[1.0,0.58,0.6]]:
					Props.box(root,Vector3(0.02,0.24,spot[2]),Vector3(side*1.12,spot[1],spot[0]),Props.material("#333b2b"))
				_text(root,"ARMY",Vector3(side*0.262,1.56,2.45),side,0.0036,Color("#c9cfb4"))
			"medical":
				Props.box(root,Vector3(0.02,0.20,3.4),Vector3(side*1.118,0.66,-0.20),Props.material("#d23b32"))
				Props.box(root,Vector3(0.02,0.34,0.10),Vector3(side*1.126,1.00,0.80),Props.material("#d23b32"))
				Props.box(root,Vector3(0.02,0.10,0.34),Vector3(side*1.126,1.00,0.80),Props.material("#d23b32"))
				_text(root,"RETTUNG",Vector3(side*0.262,1.56,2.45),side,0.0034,Color("#c4302a"))
			"news":
				Props.box(root,Vector3(0.02,0.16,3.4),Vector3(side*1.118,0.62,-0.20),Props.material("#f0b429"))
				_text(root,"COUNTY NEWS 9",Vector3(side*0.262,1.56,2.45),side,0.0027,Color("#ffffff"))
			"fire":
				Props.box(root,Vector3(0.02,0.14,3.4),Vector3(side*1.118,0.64,-0.20),white)
				Props.box(root,Vector3(0.02,0.05,3.4),Vector3(side*1.119,0.53,-0.20),Props.material("#dcef3e"))
				_text(root,"FEUERWEHR",Vector3(side*0.262,1.56,2.45),side,0.0030,Color("#fdfbf2"))
	match role:
		"military":
			# Kanzelturm unter dem Bug
			Props.box(root,Vector3(0.34,0.20,0.36),Vector3(0,0.46,-1.85),dark)
			var barrel := Props.cylinder(root,0.045,0.62,Vector3(0,0.42,-2.28),steel)
			barrel.rotation.x = PI*0.5
		"medical":
			Props.box(root,Vector3(1.0,0.03,0.30),Vector3(0,2.325,0.95),Props.material("#d23b32"))
			Props.box(root,Vector3(0.30,0.034,1.0),Vector3(0,2.325,0.95),Props.material("#d23b32"))
		"news":
			Props.box(root,Vector3(0.12,0.16,0.12),Vector3(0.45,0.50,-1.75),dark)
			Props.box(root,Vector3(0.34,0.28,0.36),Vector3(0.45,0.32,-1.78),steel)
			var lens := Props.cylinder(root,0.095,0.12,Vector3(0.45,0.32,-2.00),Props.material("#0d1418",0.8,0.08))
			lens.rotation.x = PI*0.5
			Props.cylinder(root,0.025,0.9,Vector3(-0.55,2.72,1.2),steel)
		"fire":
			# Wassertank mit Klappe und Ansaugrohr
			Props.box(root,Vector3(1.30,0.34,2.10),Vector3(0,0.30,0.15),Props.material("#e4e2d8",0.1,0.5))
			Props.box(root,Vector3(0.70,0.05,1.20),Vector3(0,0.12,0.15),dark)
			var hose := Props.cylinder(root,0.055,1.5,Vector3(0.80,0.36,0.65),dark)
			hose.rotation.x = PI*0.5


static func _text(root: Node3D, text: String, at: Vector3, side: float, size: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = size
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	label.rotation.y = side*PI/2
	label.double_sided = false
	label.visibility_range_end = 90.0
	root.add_child(label)


## Fertiges Schaumodell (Handy, Dachlandeplatz), ohne Kollision und Bedienung.
static func show_model(root: Node3D, role: String) -> void:
	var shell := preload("res://field_helicopter.gd").build_shell(root,Props.material(KINDS[role].paint,0.36,0.44))
	build(root,role)
	preload("res://static_merge.gd").merge(root,[shell.rotor,shell.tail])
	preload("res://static_merge.gd").merge(shell.rotor)
	preload("res://static_merge.gd").merge(shell.tail)
