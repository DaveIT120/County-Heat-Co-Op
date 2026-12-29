extends "res://field_car.gd"

const PAINT := ["#58747c", "#875956", "#a4a59b", "#58654a", "#514f64", "#997953"]
const DETAIL_DISTANCE := 39.0
const ARMY_JEEP_SEED := -3
const ARMY_TRUCK_SEED := -4
const TAXI_SEED := -5
const AMBULANCE_SEED := -6
const FIRE_SEED := -7
var lamps: Array[MeshInstance3D] = []
var roof_lights: Array[Node3D] = []
var siren: AudioStreamPlayer3D
var siren_on := false
var emergency := ""
var response_model := ""
var _distance_mesh: MeshInstance3D
var sale_control: Area3D
var _sale_label: Label3D
const MODEL_NAMES := {"sport":"Sportwagen", "offroad":"Geländewagen", "van":"Transporter", "pickup":"Pickup", "supercar":"Rambo", "bigvan":"Großraumtransporter","muscle":"Muscle-Car","wagon":"Kombi","hatchback":"Kleinwagen"}
var sale_price := 0


static func civilian_variant(serial: int) -> String:
	if serial==TAXI_SEED:
		return ""
	if serial==ARMY_JEEP_SEED:
		return "offroad"
	if serial in [ARMY_TRUCK_SEED,AMBULANCE_SEED,FIRE_SEED]:
		return "bigvan"
	match posmod(serial,24):
		6: return "hatchback"
		7: return "wagon"
		8: return "muscle"
	if posmod(serial,12)==9:
		return "bigvan"
	return ["","sport","offroad","van","pickup","supercar"][posmod(serial,6)]


func _ready() -> void:
	traffic_mode = true
	super._ready()
	var amber := Props.material("#ff9a32")
	amber.emission_enabled = true
	amber.emission = Color("#ff9a32")
	for side in [-1,1]:
		for end in [-1,1]:
			var lamp := Props.box(self,Vector3(0.14,0.13,0.05),Vector3(side*0.79,0.66,end*2.00),amber)
			lamp.hide()
			lamps.append(lamp)


static func response_limit(role: String) -> float:
	match role:
		"swat","fbi": return 80.0/3.6
		"military": return 96.0/3.6
	return 66.0/3.6


func top_speed() -> float:
	return response_limit(response_model) if emergency=="police" else super.top_speed()


func take_driver_seat(peer: int) -> void:
	var theft := (emergency!="" or sale_price>0) and not player_owned
	if theft:
		player_owned = true
	super.take_driver_seat(peer)
	if theft:
		var world := world_site().get_parent()
		if sale_price>0:
			world.security.trigger_car_alarm(peer,global_position)
		else:
			world.crime.vehicle_alarm(peer,global_position)


const PRICES := {"sport":2400,"offroad":1650,"van":1450,"pickup":1300,"supercar":3500,"bigvan":2100,"muscle":1900,"wagon":1050,"hatchback":850}


static func price_of(style: String) -> int:
	return PRICES.get(style,950)


## Eine Bauart zu diesem Modell, für gekaufte Wagen.
static func seed_of(style: String) -> int:
	for serial in 24:
		if civilian_variant(serial)==style:
			return serial
	return 0


func setup_sale() -> void:
	sale_price = price_of(civilian_style)
	var sale_at := Vector3(1.19 if civilian_style=="bigvan" else 0.97,1.07,-0.92)
	sale_control = Props.area(self,Vector3(0.42,0.48,0.48),sale_at,&"buy_dealer_car")
	_sale_label = Label3D.new()
	_sale_label.text = sale_caption()
	_sale_label.font_size = 28
	_sale_label.pixel_size = 0.004
	_sale_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sale_label.visibility_range_end = 12.0
	add_child(_sale_label)
	_sale_label.position = sale_at+Vector3.UP*0.24
	_refresh_sale_control()


func sale_caption() -> String:
	return "%s · $%d" % [MODEL_NAMES.get(civilian_style,"Limousine"),sale_price]


func is_for_sale() -> bool:
	return sale_price>0 and not player_owned and not wrecked and not despawned and driver_id==0 and absf(speed)<0.6


func complete_sale() -> void:
	player_owned = true
	traffic_mode = false
	_traffic_end()
	_publish_state()


func _refresh_sale_control() -> void:
	if is_instance_valid(sale_control):
		var available := is_for_sale()
		sale_control.set_deferred("collision_layer",2 if available else 0)
		_sale_label.visible = available


func _use_control(peer: int, action: StringName, pick := false) -> void:
	if action==&"buy_dealer_car":
		world_site().get_parent().market.purchase_display_car(peer,self)
		return
	super._use_control(peer,action,pick)


func _publish_condition() -> void:
	super._publish_condition()
	_refresh_sale_control()


func _publish_state() -> void:
	super._publish_state()
	_refresh_sale_control()


@rpc("authority", "call_remote", "reliable")
func _receive_state(peer: int, running: bool, lamps: bool, radio_station: int, door_timer: float, hotwire := false, owned := false, passenger := 0, passenger_timer := 0.0, rear := 0) -> void:
	super._receive_state(peer,running,lamps,radio_station,door_timer,hotwire,owned,passenger,passenger_timer,rear)
	_refresh_sale_control()


func needs_pick() -> bool:
	return emergency=="" and traffic_mode and not player_owned and driver_id==0 and not has_meta("dead_driver") and not has_meta("abandoned") and not is_instance_valid(traffic_driver) and absf(speed)<=0.8


func build(serial: int, police := false, medical := false, variant := "") -> void:
	var color: String = "#"+Kit.street_base(serial).to_html(false) if civilian_style!="supercar" else ["#e8a51c","#d02027","#2563d9","#8ce04a","#f4f4f0"][posmod(serial/6,5)]
	var army := serial in [ARMY_JEEP_SEED,ARMY_TRUCK_SEED]
	if serial==AMBULANCE_SEED:
		medical = true
		variant = "medical"
	var fire := serial==FIRE_SEED or variant=="fire"
	if fire:
		medical = true
		variant = "fire"
	if variant=="undercover":
		color = "#"+Kit.street_base(int(get_meta("plain_seed",serial))).to_html(false)
	set_body_paint(Color("#505840" if army else "#151618" if variant in ["mafia","fbi"] else "#b3201a" if fire else "#f3f4ef" if medical else "#d9dedb" if police and variant!="undercover" else color))
	if serial==TAXI_SEED:
		set_body_paint(Color("#e5b842"))
		_build_taxi_trim()
	elif not army and not police and not medical and variant.is_empty():
		# Autos auf der Straße sind nach demselben Prinzip lackiert wie in der Werkstatt.
		set_paint_job(Kit.street(serial,body_color))
		set_mods(Mods.street(serial))
	if army:
		add_to_group("army_vehicle")
		var metal := Props.material("#33392e",0.45)
		var marking := Props.material("#c9c8a9")
		var large := serial==ARMY_TRUCK_SEED
		Props.box(self,Vector3(2.07 if large else 1.80,0.14,0.18),Vector3(0,0.60,-2.16 if large else -2.02),metal)
		for side in [-1,1]:
			var x: float = side*(1.105 if large else 0.98)
			Props.box(self,Vector3(0.025,0.17,0.38),Vector3(x,0.93,0.21),marking)
			Props.box(self,Vector3(0.027,0.31,0.11),Vector3(x,0.93,0.21),marking)
	response_model = variant
	if has_mafia_rails():
		_build_mafia_rails()
	if variant in ["swat","military"]:
		body_color = Color("#293039" if variant=="swat" else "#586646")
		_build_response_body(variant=="swat")
	_refresh_damage_effect()
	if not police and not medical:
		_build_distance_model(serial)
		return
	emergency = "fire" if fire else "medical" if medical else "police"
	if variant=="fbi":
		for side in [-1,1]:
			var plate := Label3D.new()
			plate.text = "FBI"
			plate.font_size = 64
			plate.pixel_size = 0.0042
			plate.modulate = Color("#f2c21c")
			plate.position = Vector3(side*0.925,0.90,0.45)
			plate.rotation.y = side*PI*0.5
			add_child(plate)
	add_to_group("county_emergency_car")
	if variant=="undercover":
		_build_undercover()
		_build_distance_model(serial)
		return
	if medical and civilian_style=="bigvan":
		if fire:
			_build_fire_engine()
		else:
			_build_ambulance()
		_add_siren()
		_build_distance_model(serial)
		return
	var badge := Props.material("#b53e39" if medical else "#1d2024" if variant=="fbi" else "#334a7b")
	for side in [-1,1]:
		Props.box(self,Vector3(0.024,0.17,2.25),Vector3(side*0.908,0.65,0),badge)
		var beacon := Props.material("#dc423a" if side < 0 and not medical else "#4276ef")
		beacon.emission_enabled = true
		beacon.emission = beacon.albedo_color
		var beacon_height := 2.26 if variant=="swat" else 1.80 if variant=="military" else 1.58
		roof_lights.append(Props.box(self,Vector3(0.35,0.15,0.30),Vector3(side*0.20,beacon_height,0.24),beacon))
	siren = AudioStreamPlayer3D.new()
	siren.stream = Sounds.track(&"siren")
	siren.max_distance = 215
	siren.unit_size = 24
	siren.volume_db = -12
	siren.bus = &"Sirens"
	add_child(siren)
	_build_distance_model(serial)


func _add_siren() -> void:
	siren = AudioStreamPlayer3D.new()
	siren.stream = Sounds.track(&"siren")
	siren.max_distance = 215
	siren.unit_size = 24
	siren.volume_db = -12
	siren.bus = &"Sirens"
	add_child(siren)


## Rettungswagen: weißer Kastenwagen mit Leuchtstreifen und Schachbrettband, Kreuz und Schrift, Lichtbalken vorn und
## hinten, Heckfenster, Trittstufe und Dachlüfter.
func _build_ambulance() -> void:
	var red := Props.material("#e0402f",0.0,0.45)
	var lime := Props.material("#d8ee3a",0.0,0.5)
	var blue := Props.material("#1f6fa8",0.0,0.45)
	var white := Props.material("#f7f8f5",0.0,0.5)
	var dark := Props.material("#20272b",0.3,0.4)
	var steel := Props.material("#9aa4a8",0.6,0.35)
	var glass := Props.material("#27414d",0.3,0.12)
	var look := Node3D.new()
	add_child(look)
	for side: float in [-1.0,1.0]:
		# Schachbrett an der Seite des Kastens, darunter ein durchgehender roter Streifen
		for i in 8:
			for row in 2:
				Props.box(look,Vector3(0.014,0.20,0.302),Vector3(side*1.128,1.30+row*0.20,0.62+i*0.302),lime if (i+row)%2==0 else red)
		Props.box(look,Vector3(0.016,0.11,4.10),Vector3(side*1.128,0.90,0.62),red)
		Props.box(look,Vector3(0.018,0.035,4.10),Vector3(side*1.128,0.81,0.62),lime)
		# Kreuz und Schrift
		Props.box(look,Vector3(0.016,0.52,0.52),Vector3(side*1.127,1.98,0.92),blue)
		Props.box(look,Vector3(0.020,0.12,0.38),Vector3(side*1.129,1.98,0.92),white)
		Props.box(look,Vector3(0.020,0.38,0.12),Vector3(side*1.129,1.98,0.92),white)
		_livery("RETTUNGSDIENST",Vector3(side*1.140,2.08,2.02),side*PI*0.5,0.0032,Color("#c42d22"))
		_livery("County Hospital · 112",Vector3(side*1.140,1.84,2.02),side*PI*0.5,0.0019,Color("#1f4f78"))
		# Seitenfenster mit Milchglas, Heckfenster, Griffe
		Props.box(look,Vector3(0.012,0.20,0.62),Vector3(side*1.127,2.21,2.62),glass)
		Props.box(look,Vector3(0.44,0.46,0.02),Vector3(side*0.47,2.02,3.015),glass)
		Props.box(look,Vector3(0.86,0.12,0.018),Vector3(side*0.48,1.52,3.012),red)
		for i in 4:
			Props.box(look,Vector3(0.215,0.11,0.018),Vector3(side*(0.16+i*0.215),1.30,3.012),lime if i%2==0 else red)
		Props.box(look,Vector3(0.05,0.62,0.05),Vector3(side*1.03,1.62,3.05),steel)
		# Umrandungsleuchten am Kasten
		Props.box(look,Vector3(0.10,0.05,0.04),Vector3(side*0.98,2.44,2.96),red)
	_livery("AMBULANZ",Vector3(0,2.40,3.03),0.0,0.0028,Color("#c42d22"))
	# Vorn in Spiegelschrift, damit man es im Rückspiegel lesen kann
	var mirror := _livery("AMBULANZ",Vector3(0,1.02,-2.02),PI,0.0026,Color("#c42d22"))
	mirror.scale.x = -1.0
	mirror.rotation.x = -0.9
	Props.box(look,Vector3(1.9,0.05,0.30),Vector3(0,0.40,3.16),steel)
	Props.box(look,Vector3(0.62,0.12,0.62),Vector3(0,2.60,2.05),white)
	Props.box(look,Vector3(0.50,0.03,0.50),Vector3(0,2.67,2.05),dark)
	# Lichtbalken: vorn über der Kabine, hinten an den Dachkanten
	Props.box(look,Vector3(1.72,0.07,0.34),Vector3(0,2.18,-0.62),dark)
	Props.box(look,Vector3(0.52,0.13,0.28),Vector3(0,2.26,-0.62),white)
	for index in 2:
		var side := -1.0 if index==0 else 1.0
		var beacon := Props.material("#2f7dff")
		beacon.emission_enabled = true
		beacon.emission = Color("#2f7dff")
		beacon.emission_energy_multiplier = 2.2
		# Dunkle Glashaube, darin leuchtet das Blaulicht nur mit Sirene.
		for at: Vector3 in [Vector3(side*0.56,2.27,-0.62),Vector3(side*0.92,2.60,2.86)]:
			Props.box(look,Vector3(0.50,0.13,0.28) if at.z<0.0 else Vector3(0.26,0.12,0.20),at,Props.material("#1d4d86",0.2,0.2))
		var lamp := Props.pivot(self,Vector3.ZERO)
		Props.box(lamp,Vector3(0.52,0.15,0.30),Vector3(side*0.56,2.27,-0.62),beacon)
		Props.box(lamp,Vector3(0.28,0.14,0.22),Vector3(side*0.92,2.60,2.86),beacon)
		Props.box(lamp,Vector3(0.16,0.07,0.03),Vector3(side*0.34,0.80,-2.30),beacon)
		lamp.hide()
		roof_lights.append(lamp)
	preload("res://static_merge.gd").merge(look)


## Löschfahrzeug: roter Kastenwagen mit weißem Band, Rolltoren für das Gerät, Schlauchtrommel, Leiter auf dem Dach,
## Stoßstange mit Winde und Lichtbalken.
func _build_fire_engine() -> void:
	var white := Props.material("#f4f2ea",0.0,0.45)
	var lime := Props.material("#dcef3e",0.0,0.5)
	var steel := Props.material("#a3adb1",0.65,0.3)
	var dark := Props.material("#1f2528",0.3,0.45)
	var red := Props.material("#b3201a",0.1,0.4)
	var hose := Props.material("#e0d9c2",0.0,0.9)
	var look := Node3D.new()
	add_child(look)
	for side: float in [-1.0,1.0]:
		Props.box(look,Vector3(0.016,0.16,4.15),Vector3(side*1.128,0.96,0.62),white)
		Props.box(look,Vector3(0.018,0.05,4.15),Vector3(side*1.129,0.84,0.62),lime)
		# Drei Rolltore je Seite
		for i in 3:
			var z: float = 0.86+i*0.78
			Props.box(look,Vector3(0.020,0.98,0.70),Vector3(side*1.130,1.66,z),steel)
			for row in 7:
				Props.box(look,Vector3(0.026,0.012,0.70),Vector3(side*1.131,1.24+row*0.14,z),dark)
			Props.box(look,Vector3(0.032,0.05,0.22),Vector3(side*1.134,1.22,z),dark)
		_livery("FEUERWEHR",Vector3(side*1.140,2.30,1.66),side*PI*0.5,0.0038,Color("#fdfbf2"))
		_livery("112",Vector3(side*1.12,0.98,-0.98),side*PI*0.5,0.0030,Color("#b3201a"))
		# Leiter auf dem Dach: Holme, dazwischen Sprossen
		Props.box(look,Vector3(0.07,0.10,3.9),Vector3(side*0.30-0.42,2.74,1.05),steel)
		Props.box(look,Vector3(0.08,0.30,0.08),Vector3(side*0.30-0.42,2.62,2.65),dark)
		Props.box(look,Vector3(0.08,0.30,0.08),Vector3(side*0.30-0.42,2.62,0.75),dark)
	for i in 12:
		Props.box(look,Vector3(0.62,0.045,0.045),Vector3(-0.42,2.74,-0.75+i*0.33),steel)
	# Dachmonitor und Schlauchkasten
	Props.cylinder(look,0.10,0.24,Vector3(0.62,2.66,1.9),dark)
	var gun := Props.cylinder(look,0.055,0.72,Vector3(0.62,2.84,1.62),steel)
	gun.rotation.x = PI*0.5-0.25
	Props.box(look,Vector3(0.62,0.16,1.2),Vector3(0.62,2.60,0.72),red)
	# Heck: Pumpe mit Anzeigen, Schlauchtrommel, Trittbrett
	Props.box(look,Vector3(1.86,0.92,0.03),Vector3(0,1.62,3.02),steel)
	var drum := Props.cylinder(look,0.36,0.52,Vector3(0,1.66,3.14),hose)
	drum.rotation.z = PI*0.5
	for side: float in [-1.0,1.0]:
		var plate := Props.cylinder(look,0.42,0.03,Vector3(side*0.28,1.66,3.14),red)
		plate.rotation.z = PI*0.5
		for i in 2:
			var dial := Props.cylinder(look,0.075,0.03,Vector3(side*(0.58+i*0.20),1.90,3.04),white)
			dial.rotation.x = PI*0.5
			var port := Props.cylinder(look,0.065,0.10,Vector3(side*(0.58+i*0.20),1.42,3.07),dark)
			port.rotation.x = PI*0.5
		Props.box(look,Vector3(0.26,0.13,0.05),Vector3(side*0.92,1.22,3.02),lime)
	Props.box(look,Vector3(2.0,0.06,0.42),Vector3(0,0.42,3.20),steel)
	# Front: Stoßstange mit Winde, weißes Dach über der Kabine
	Props.box(look,Vector3(2.02,0.26,0.24),Vector3(0,0.52,-2.36),white)
	var winch := Props.cylinder(look,0.08,0.44,Vector3(0,0.56,-2.50),dark)
	winch.rotation.z = PI*0.5
	_livery("FEUERWEHR",Vector3(0,1.02,-2.02),PI,0.0024,Color("#fdfbf2")).rotation.x = -0.9
	Props.box(look,Vector3(1.80,0.05,1.34),Vector3(0,2.165,-0.24),white)
	Props.box(look,Vector3(1.72,0.07,0.34),Vector3(0,2.21,-0.62),dark)
	for index in 2:
		var side := -1.0 if index==0 else 1.0
		var beacon := Props.material("#2f7dff")
		beacon.emission_enabled = true
		beacon.emission = Color("#2f7dff")
		beacon.emission_energy_multiplier = 2.2
		for at: Vector3 in [Vector3(side*0.56,2.30,-0.62),Vector3(side*0.94,2.60,2.86)]:
			Props.box(look,Vector3(0.50,0.13,0.28) if at.z<0.0 else Vector3(0.24,0.12,0.20),at,Props.material("#1d4d86",0.2,0.2))
		var lamp := Props.pivot(self,Vector3.ZERO)
		Props.box(lamp,Vector3(0.52,0.15,0.30),Vector3(side*0.56,2.30,-0.62),beacon)
		Props.box(lamp,Vector3(0.26,0.14,0.22),Vector3(side*0.94,2.60,2.86),beacon)
		Props.box(lamp,Vector3(0.16,0.07,0.03),Vector3(side*0.34,0.80,-2.30),beacon)
		lamp.hide()
		roof_lights.append(lamp)
	preload("res://static_merge.gd").merge(look)


func _livery(text: String, at: Vector3, yaw: float, size: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = size
	label.modulate = tint
	label.outline_size = 0
	label.position = at
	label.rotation.y = yaw
	add_child(label)
	return label


## Welche Silhouette von weitem: Der Rettungswagen ist ein Kastenwagen.
func _far_style() -> String:
	return civilian_style if emergency in ["","medical","fire"] else response_model


## Zivilstreife: sieht aus wie jeder andere Wagen. Das Blaulicht sitzt hinter Scheibe und Kühlergrill und ist erst
## zu sehen, wenn die Sirene läuft.
func _build_undercover() -> void:
	for side in [-1,1]:
		var beacon := Props.material("#ff3a30" if side<0 else "#3a7bff")
		beacon.emission_enabled = true
		beacon.emission = beacon.albedo_color
		beacon.emission_energy_multiplier = 2.4
		var lamp := Props.pivot(self,Vector3.ZERO)
		Props.box(lamp,Vector3(0.24,0.06,0.06),Vector3(side*0.26,1.00,-0.62),beacon)
		Props.box(lamp,Vector3(0.15,0.06,0.03),Vector3(side*0.30,0.62,-2.06),beacon)
		Props.box(lamp,Vector3(0.20,0.05,0.05),Vector3(side*0.28,1.06,1.10),beacon)
		lamp.hide()
		roof_lights.append(lamp)
	siren = AudioStreamPlayer3D.new()
	siren.stream = Sounds.track(&"siren")
	siren.max_distance = 215
	siren.unit_size = 24
	siren.volume_db = -12
	siren.bus = &"Sirens"
	add_child(siren)


func has_mafia_rails() -> bool:
	return response_model=="mafia" and civilian_style=="bigvan"


func mafia_rail_side(seat: int) -> float:
	return -1.0 if seat==1 else 1.0


func mafia_rail_stance(seat: int) -> Vector3:
	return to_global(Vector3(mafia_rail_side(seat)*1.47,0.56,2.13))


func mafia_rail_shot_origin(seat: int) -> Vector3:
	return to_global(Vector3(mafia_rail_side(seat)*1.62,1.77,1.83))


func _build_mafia_rails() -> void:
	var steel := Props.material("#61696b",0.73,0.36)
	var steps := Props.material("#323739",0.35)
	for side in [-1,1]:
		var rail := Props.pivot(self,Vector3(side*1.27,0.0,2.13))
		rail.name = "RearGrabBarLeft" if side<0 else "RearGrabBarRight"
		Props.cylinder(rail,0.037,0.94,Vector3(0,1.38,0),steel)
		for y in [0.94,1.82]:
			Props.box(rail,Vector3(0.23,0.066,0.066),Vector3(-side*0.095,y,0),steel)
		Props.box(rail,Vector3(0.40,0.085,0.55),Vector3(side*0.08,0.49,0),steps)
		for z in [-0.16,0,0.16]:
			Props.box(rail,Vector3(0.30,0.017,0.038),Vector3(side*0.11,0.539,z),steel)


func _retire_wreck(serial: int) -> void:
	if response_model!="mafia":
		super._retire_wreck(serial)


func _build_response_body(van: bool) -> void:
	var paint := Props.material(body_color.to_html())
	var dark := Props.material("#282d2a")
	var roof := 2.13 if van else 1.65
	var sides := 1.05 if van else 0.97
	var rear := 2.12 if van else 1.93
	Props.solid_box(self,Vector3(2.0,0.58,4.0),Vector3(0,0.82,0.04))
	Props.box(self,Vector3(sides*2,0.16,3.04),Vector3(0,roof,0.47),paint)
	for side in [-1,1]:
		Props.box(self,Vector3(0.13,0.58,3.08),Vector3(side*sides,0.91,0.48),paint)
		for at in [-0.98,0.53,1.98]:
			Props.box(self,Vector3(0.14,roof-1.11,0.12),Vector3(side*sides,(roof+1.11)*0.5,at),paint)
		Props.box(self,Vector3(0.05,0.11,1.0),Vector3(side*(sides+0.07),0.66,-0.05),dark)
	Props.box(self,Vector3(sides*2,0.50,0.12),Vector3(0,0.88,rear),paint)
	Props.box(self,Vector3(sides*2+0.12,0.22,0.19),Vector3(0,0.43,rear+0.08),dark)
	if van:
		for side in [-1,1]:
			Props.box(self,Vector3(0.74,0.61,0.13),Vector3(side*0.49,1.79,rear),paint)
		var sign := Label3D.new()
		sign.text = "SWAT"
		sign.pixel_size = 0.0038
		sign.position = Vector3(0,1.78,rear+0.09)
		add_child(sign)
	else:
		Props.box(self,Vector3(1.86,0.29,1.10),Vector3(0,0.86,-1.34),paint)
		Props.box(self,Vector3(1.74,0.35,0.16),Vector3(0,0.65,-2.05),dark)
		var spare := Props.cylinder(self,0.31,0.22,Vector3(0,1.05,rear+0.14),dark)
		spare.rotation.x = PI/2


func _build_distance_model(serial: int) -> void:
	_limit_detail(self)
	var proxy := preload("res://sedan_proxy.gd").new()
	proxy.build(serial,_far_style(),body_color,paint_job)
	proxy.visibility_range_begin = DETAIL_DISTANCE
	proxy.visibility_range_end = 220.0
	proxy.set_meta("vehicle_distance_model",true)
	add_child(proxy)
	_distance_mesh = proxy
	var frame_clock := get_tree().get_first_node_in_group("county_clock")
	if frame_clock and frame_clock.crowded_combat:
		combat_detail(true)


func set_body_paint(color: Color) -> void:
	super.set_body_paint(color)
	if is_instance_valid(_distance_mesh):
		_distance_mesh.build(0,_far_style(),color)


func set_paint_job(job: Dictionary) -> void:
	super.set_paint_job(job)
	if is_instance_valid(_distance_mesh):
		_distance_mesh.build(0,_far_style(),body_color,paint_job)


func combat_detail(crowded: bool) -> void:
	if not is_instance_valid(_distance_mesh):
		return
	var distance := 26.0 if crowded else DETAIL_DISTANCE
	_limit_detail(self,distance)
	_distance_mesh.visibility_range_begin = distance


func _limit_detail(node: Node, distance := DETAIL_DISTANCE) -> void:
	if node is GeometryInstance3D and node!=_distance_mesh:
		node.visibility_range_end = distance
	for child in node.get_children():
		_limit_detail(child,distance)


func blink(turn: int, seconds: float) -> void:
	var lit := fposmod(seconds,0.66) < 0.33
	for index in lamps.size():
		lamps[index].visible = lit and turn == (-1 if index < 2 else 1)
	for index in roof_lights.size():
		roof_lights[index].visible = siren_on and lit == (index == 0)


func _build_taxi_trim() -> void:
	var trim := Props.material("#29262b")
	var yellow := Props.material("#ffe68d").duplicate() as StandardMaterial3D
	yellow.emission_enabled = true
	yellow.emission = Color("#ffc854")
	yellow.emission_energy_multiplier = 0.8
	for side in [-1,1]:
		for square in 9:
			for row in 2:
				if (square + row) % 2 == 0:
					Props.box(self,Vector3(0.028,0.077,0.17),Vector3(side*0.909,0.82+row*0.078,-0.75+square*0.17),trim)
	Props.box(self,Vector3(0.80,0.115,0.30),Vector3(0,1.63,0.06),trim)
	Props.box(self,Vector3(0.68,0.18,0.23),Vector3(0,1.76,0.06),yellow)
	for side in [-1,1]:
		var sign := Label3D.new()
		sign.text = "TAXI"
		sign.font_size = 30
		sign.pixel_size = 0.0040
		sign.modulate = Color("#271d19")
		sign.outline_size = 0
		sign.position = Vector3(0,1.76,0.06+side*0.12)
		sign.rotation.y = PI if side < 0 else 0.0
		add_child(sign)
