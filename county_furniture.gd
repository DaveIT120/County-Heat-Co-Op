extends Node3D

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const STOCK := {
	"chair":["Stuhl",45,Vector3(0.55,0.94,0.55),"Sitzmöbel"],
	"table":["Esstisch",75,Vector3(1.38,0.78,0.81),"Tische"],
	"sofa":["Sofa",160,Vector3(1.80,0.86,0.83),"Sitzmöbel"],
	"shelf":["Bücherregal",110,Vector3(0.92,1.67,0.40),"Aufbewahrung"],
	"armchair":["Sessel",85,Vector3(0.880,0.920,0.840),"Sitzmöbel"],
	"bench":["Sitzbank",62,Vector3(1.420,0.510,0.500),"Sitzmöbel"],
	"office_chair":["Bürostuhl",95,Vector3(0.660,1.070,0.650),"Sitzmöbel"],
	"stool":["Barhocker",36,Vector3(0.420,0.760,0.420),"Sitzmöbel"],
	"corner_sofa":["Ecksofa",290,Vector3(2.380,0.950,1.630),"Sitzmöbel"],
	"ottoman":["Pouf",47,Vector3(0.620,0.440,0.600),"Sitzmöbel"],
	"coffee_table":["Couchtisch",60,Vector3(1.000,0.450,0.600),"Tische"],
	"side_table":["Beistelltisch",43,Vector3(0.480,0.560,0.480),"Tische"],
	"desk":["Schreibtisch",115,Vector3(1.450,0.780,0.700),"Tische"],
	"counter":["Kücheninsel",220,Vector3(1.900,0.940,0.870),"Küche"],
	"workbench":["Werkbank",155,Vector3(1.620,0.940,0.670),"Büro & Werkstatt"],
	"single_bed":["Einzelbett",150,Vector3(1.020,0.910,2.120),"Schlafzimmer"],
	"double_bed":["Doppelbett",250,Vector3(1.690,1.000,2.180),"Schlafzimmer"],
	"bunk_bed":["Etagenbett",245,Vector3(1.040,1.860,2.100),"Schlafzimmer"],
	"nightstand":["Nachttisch",57,Vector3(0.510,0.600,0.440),"Schlafzimmer"],
	"wardrobe":["Kleiderschrank",180,Vector3(1.520,2.050,0.600),"Aufbewahrung"],
	"dresser":["Kommode",119,Vector3(1.060,1.050,0.470),"Aufbewahrung"],
	"cupboard":["Vorratsschrank",135,Vector3(0.920,1.850,0.560),"Aufbewahrung"],
	"display":["Vitrine",165,Vector3(0.910,1.770,0.440),"Aufbewahrung"],
	"tv_stand":["TV-Bank",90,Vector3(1.420,0.540,0.480),"Aufbewahrung"],
	"filing":["Aktenschrank",112,Vector3(0.620,1.400,0.560),"Büro & Werkstatt"],
	"weapon_rack":["Waffenständer",320,Vector3(1.380,1.950,0.340),"Aufbewahrung"],
	"weapon_wall":["Waffenwand",240,Vector3(1.380,1.300,0.120),"Aufbewahrung"],
	"shoe_rack":["Schuhregal",50,Vector3(0.830,0.720,0.360),"Aufbewahrung"],
	"lockers":["Spind",135,Vector3(0.940,1.820,0.470),"Büro & Werkstatt"],
	"safe":["Tresor",260,Vector3(0.620,0.700,0.560),"Aufbewahrung"],
	"fridge":["Kühlschrank",215,Vector3(0.720,1.810,0.700),"Küche"],
	"oven":["Herd",175,Vector3(0.620,0.890,0.650),"Küche"],
	"dishwasher":["Geschirrspüler",165,Vector3(0.640,0.850,0.660),"Küche"],
	"kitchen_sink":["Küchenspüle",145,Vector3(1.100,0.900,0.640),"Küche"],
	"washing_machine":["Waschmaschine",185,Vector3(0.650,0.900,0.630),"Bad"],
	"dryer":["Trockner",185,Vector3(0.650,0.900,0.630),"Bad"],
	"basin":["Waschbecken",95,Vector3(0.670,0.910,0.500),"Bad"],
	"toilet":["Toilette",104,Vector3(0.490,0.790,0.690),"Bad"],
	"bath":["Badewanne",205,Vector3(0.780,0.570,1.720),"Bad"],
	"shower":["Dusche",227,Vector3(0.920,2.030,0.920),"Bad"],
	"floor_lamp":["Stehlampe",58,Vector3(0.410,1.590,0.410),"Licht & Deko"],
	"ceiling_lamp":["Deckenlampe",64,Vector3(0.420,0.460,0.420),"Licht & Deko"],
	"light_switch":["Lichtschalter",12,Vector3(0.100,0.140,0.030),"Licht & Deko"],
	"rug":["Teppich",52,Vector3(1.750,0.035,1.280),"Licht & Deko"],
	"planter":["Zimmerpflanze",49,Vector3(0.430,1.050,0.430),"Licht & Deko"],
	"tv":["Fernseher",145,Vector3(1.030,0.650,0.280),"Elektronik"],
	"radio":["Radio",48,Vector3(0.420,0.260,0.170),"Elektronik"],
	"computer":["PC mit Bildschirm",180,Vector3(0.750,0.490,0.400),"Elektronik"],
	"sec_camera":["Überwachungskamera",350,Vector3(0.20,0.24,0.36),"Sicherheit"],
	"sec_dome":["Rundumkamera",800,Vector3(0.30,0.26,0.30),"Sicherheit"],
	"sec_microphone":["Geräuschmelder",250,Vector3(0.24,0.24,0.12),"Sicherheit"],
	"sec_motion":["Bewegungsmelder",300,Vector3(0.14,0.22,0.12),"Sicherheit"],
	"sec_siren":["Alarmsirene",280,Vector3(0.30,0.34,0.14),"Sicherheit"],
	"sec_bolt":["Panzerriegel",450,Vector3(0.34,0.16,0.08),"Sicherheit"],
	"sec_tripwire":["Stolperdraht",60,Vector3(1.20,0.03,0.30),"Sicherheit"],
	"sec_plate":["Druckplatte",300,Vector3(1.10,0.03,0.84),"Sicherheit"],
	"sec_blinker":["Laserschranke",900,Vector3(1.20,0.03,0.20),"Sicherheit"],
	"sec_shock":["Stromgitter",1400,Vector3(1.10,0.03,0.90),"Sicherheit"],
	"sec_shutter":["Rollgitter",1800,Vector3(1.30,0.03,0.26),"Sicherheit"],
	"sec_fogger":["Nebelkanone",1200,Vector3(0.42,0.24,0.28),"Sicherheit"],
	"sec_gas":["Gasdüse",1600,Vector3(0.20,0.16,0.20),"Sicherheit"],
	"sec_drone":["Wachdrohne",4500,Vector3(0.44,0.40,0.44),"Sicherheit"],
	"sec_turret":["Selbstschussanlage",5500,Vector3(0.34,0.36,0.40),"Sicherheit"],
}
## Bestellungen, die gleichzeitig unterwegs sein dürfen, und wie viel in ein Haus passt.
const MAX_ORDERS := 6
## Hängt an der Wand oder unter der Decke statt zu stehen.
const MOUNT := {"light_switch":"wall","weapon_wall":"wall","ceiling_lamp":"ceiling","sec_camera":"wall","sec_microphone":"wall","sec_motion":"wall","sec_siren":"wall","sec_bolt":"wall",
	"sec_dome":"ceiling","sec_fogger":"ceiling","sec_gas":"ceiling","sec_turret":"ceiling","sec_drone":"ceiling"}
## Gehört in einen Türrahmen (home_tech.gd).
const DOORWAY := ["sec_tripwire","sec_plate","sec_blinker","sec_shock","sec_shutter"]
const MAX_PLACED := 160
const GRID := 0.25
const TURN := PI/12.0
const REACH := 6.5
const PARCEL := Vector3(0.50,0.34,0.42)

const Courier := preload("res://delivery_run.gd")
const Assembly := preload("res://assembly_game.gd")

var world: Node3D
var _objects := {}
var _tick := 0.0
## Baumodus: {key, item, yaw, snap, at, ok}
var _build_mode := {}
var _ghost: Node3D
var _ghost_skin: StandardMaterial3D
var _grid: MeshInstance3D
var _bar: Label
var _bar_layer: CanvasLayer


func can_order(peer: int,key: String) -> bool:
	var owner: Dictionary = world.property_owners.get(key,{})
	var actor: Node3D = world.players.get_node_or_null(str(peer))
	return actor!=null and not owner.is_empty() and not actor.appearance.is_empty() and owner.id==actor.appearance.id


func home_for(peer: int) -> String:
	var actor: Node3D = world.players.get_node_or_null(str(peer))
	if not actor:
		return ""
	for key in world.property_owners:
		if not can_order(peer,key):
			continue
		var site := world.city.get_node_or_null(NodePath(key)) as Node3D
		if site and site.has_method("holds"):
			if site.holds(actor.global_position):
				return key
			continue
		if site and site.inside_footprint(actor.global_position,0.0):
			var height := site.to_local(actor.global_position).y
			if height>0.15 and height<site.floor_height(int(site.storeys))+2.7:
				return key
	return ""


# ---------------------------------------------------------------- Bestellen

func orders_of(key: String) -> Array:
	return world.property_owners.get(key,{}).get("orders",[])


func parcels_of(key: String) -> Array:
	return world.property_owners.get(key,{}).get("parcels",[])


## Nur eigene Adresse mit laufender Lieferung oder wartenden Paketen.
func tracking(peer: int) -> String:
	for key in world.property_owners:
		if can_order(peer,key) and (not orders_of(key).is_empty() or not parcels_of(key).is_empty()):
			return key
	return ""


const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
## Ware aus den Läden steht im Einkaufswagen als „ware:“ und der Gegenstand; sie kommt beim Aufheben ins Inventar.
const WARE := "ware:"
var _wares := {}


static func ware_id(item: String) -> StringName:
	return StringName(item.trim_prefix(WARE)) if item.begins_with(WARE) else &""


## Alles, was man bestellen kann: {Abteilung: {Stück: [Name, Preis, Maße, Regal]}}
func catalog() -> Dictionary:
	if _wares.is_empty():
		var guns := {}
		var arms := Catalog.WEAPONS.keys().filter(func(id): return id not in Catalog.UNSOLD)
		arms.sort_custom(func(a,b): return world.market.price(a)<world.market.price(b))
		for id in arms+Catalog.THROWN.keys().filter(func(id): return id not in Catalog.ANOMAL):
			var style: StringName = Catalog.weapon(id).style if Catalog.WEAPONS.has(id) else &""
			guns[WARE+str(id)] = [Catalog.item(id).name,world.market.price(id),PARCEL,"Sammlerstücke" if Catalog.COLLECTORS.has(id) else "Pistolen" if style in [&"pistol",&"revolver"] else "Wurfwaffen" if style==&"" else "Große Waffen"]
		for id in Catalog.AMMO.keys().filter(func(id): return id not in Catalog.UNSOLD):
			guns[WARE+str(id)] = ["%s ×%d" % [Catalog.item(id).name,world.market.stock_quantity(id)],world.market.price(id),PARCEL,"Munition"]
		for id in Catalog.PARTS:
			guns[WARE+str(id)] = [Catalog.item(id).name,world.market.price(id),PARCEL,"Aufsätze"]
		for id in world.market.MEDICINE:
			guns[WARE+str(id)] = [Catalog.item(id).name,world.market.price(id),PARCEL,"Erste Hilfe"]
		var clothes := {}
		var racks := Outfits.STORE.keys()
		racks.sort_custom(func(a,b): return Outfits.STORE[a]<Outfits.STORE[b])
		for id in racks:
			clothes[WARE+str(id)] = [Outfits.item(id).name,Outfits.STORE[id],PARCEL,{&"shirt":"Oberteile",&"pants":"Hosen",&"shoes":"Schuhe",&"headwear":"Kopf",&"eyewear":"Brillen",&"mask":"Masken",&"gloves":"Handschuhe",&"watch":"Uhren",&"vest":"Westen"}[Outfits.item(id).slot]]
		_wares = {"Möbel":STOCK,"Waffen":guns,"Kleidung":clothes}
	return _wares


## [Name, Preis, Maße, Regal]; leer = gibt es nicht.
func offer(item: String) -> Array:
	for part in catalog().values():
		if part.has(item):
			return part[item]
	return []


## Warum man es (noch) nicht bekommt, sonst leer. Gleiche Regeln wie im Laden.
func blocked(peer: int, item: String) -> String:
	var id := ware_id(item)
	if id==&"":
		return ""
	if Outfits.STORE.has(id):
		return "" if world.market.clothing_unlocked(world.market.account(peer),id) else "erst verdienen"
	if Catalog.COLLECTORS.has(id) and peer==multiplayer.get_unique_id() and not preload("res://encyclopedia.gd").found(id):
		return "erst finden"
	var required: int = world.market.weapon_level(id)
	return "ab Level %d" % required if world.market.level(peer)<required else ""


func cart_price(cart: Dictionary) -> int:
	var sum := 0
	for item: Variant in cart:
		var row := offer(str(item))
		if not row.is_empty():
			sum += int(row[1])*clampi(int(cart[item]),0,99)
	return sum


func clean_cart(cart: Variant, peer: int) -> Dictionary:
	var result := {}
	var total := 0
	if cart is Dictionary:
		for item: Variant in cart:
			if item is String and not offer(item).is_empty() and blocked(peer,item).is_empty() and cart[item] is int and cart[item]>0 and total<40:
				result[item] = mini(cart[item],40-total)
				total += result[item]
	return result


func _delivery_route(site: Node3D) -> PackedVector2Array:
	var origin: Vector3 = world.market.clothing_shop.global_position
	var curb: Vector3 = site.front_door.to_global(Vector3(0,0,9.0))
	var start := Vector2(origin.x,origin.z)
	var finish := Vector2(curb.x,curb.z)
	var route: Array = world.population.roads.travel.route(start,finish)
	var points := PackedVector2Array([start])
	for hop in route:
		points.append(hop.at)
	points.append(finish)
	return points


## Wie der Lieferwagen wieder wegfährt: geradeaus auf der Straße weiter, an Kreuzungen möglichst ohne zu wenden.
func _way_off(route: PackedVector2Array) -> PackedVector2Array:
	var travel = world.population.roads.travel
	var graph: AStar2D = travel.graph
	var points := PackedVector2Array()
	if route.size()<3:
		return points
	var here: Vector2 = route[-2]
	var way := route[-3].direction_to(here)
	var edge: Dictionary = travel.start_edge(here)
	if edge.is_empty():
		return points
	var next: int = edge.segment.b if edge.direction.dot(way)>=0.0 else edge.segment.a
	var last: int = edge.segment.a if next==edge.segment.b else edge.segment.b
	var gone := 0.0
	var seen := [last]
	while gone<230.0 and next>=0:
		var lane: PackedVector2Array = travel.lanes.get(Vector2i(last,next),PackedVector2Array())
		var from := here
		for spot in lane:
			if points.is_empty() and (spot-here).dot(way)<3.0:
				continue
			points.append(spot)
			gone += from.distance_to(spot)
			from = spot
		if lane.is_empty():
			points.append(graph.get_point_position(next))
			gone += from.distance_to(points[-1])
		here = graph.get_point_position(next)
		seen.append(next)
		var heading := graph.get_point_position(last).direction_to(here)
		var best := -1
		var score := -0.6
		for option in graph.get_point_connections(next):
			var ahead := heading.dot(here.direction_to(graph.get_point_position(option)))
			if option not in seen and ahead>score:
				score = ahead
				best = option
		last = next
		next = best
	return points


## Nächste Lieferung zu dieser Adresse, für Handy und Karte.
func delivery_status(key: String) -> Dictionary:
	var now: float = world.clock.seconds()
	var waiting := parcels_of(key).filter(func(parcel): return parcel.at<=now).size()
	var best := {}
	for order: Dictionary in orders_of(key):
		if best.is_empty() or order.at<best.at:
			best = order
	if best.is_empty():
		return {} if waiting==0 else {"seconds":0,"parcels":waiting,"count":0,"orders":0,"path":PackedVector2Array(),"at":Vector2.INF}
	var count := 0
	for item in best.items:
		count += int(best.items[item])
	return {"seconds":maxi(0,ceili(best.at-now)),"parcels":waiting,"count":count,"orders":orders_of(key).size(),"path":best.path,"at":Courier.along(best.path,best.meters,(now-best.start)/maxf(best.at-best.start,0.01))}


func order(key: String, cart: Dictionary) -> void:
	if multiplayer.is_server():
		_order(multiplayer.get_unique_id(),key,cart)
	else:
		_order_request.rpc_id(1,key,cart)


@rpc("any_peer","call_remote","reliable")
func _order_request(key: String, cart: Dictionary) -> void:
	_order(multiplayer.get_remote_sender_id(),key,cart)


func _order(peer: int, key: String, wanted: Dictionary) -> void:
	var cart := clean_cart(wanted,peer)
	ship(peer,key,cart,cart_price(cart))


## Bezahlen und losschicken. kit: ein ganzes Loadout in einem Paket (loadouts.gd).
func ship(peer: int, key: String, cart: Dictionary, price: int, kit := {}) -> void:
	if not multiplayer.is_server() or not can_order(peer,key) or cart.is_empty():
		return
	var owner: Dictionary = world.property_owners[key]
	var open: Array = owner.get("orders",[])
	if open.size()>=MAX_ORDERS:
		world.market._workshop_feedback(peer,"Es sind schon %d Lieferungen unterwegs." % MAX_ORDERS)
		return
	if not world.market.pay(peer,price):
		world.market._workshop_feedback(peer,"Nicht genug Geld. Der Einkauf kostet $%d." % price)
		return
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	var route := _delivery_route(site)
	var meters := 0.0
	for index in range(1,route.size()):
		meters += route[index-1].distance_to(route[index])
	var now: float = world.clock.seconds()
	var due := now+clampf(meters/14.0,14.0,155.0)
	# Zwei Lieferungen kommen nicht gleichzeitig an, der nächste Wagen wartet, bis der erste weg ist.
	for other: Dictionary in open:
		due = maxf(due,float(other.done)+6.0)
	var count := 0
	for item in cart:
		count += int(cart[item])
	var entry := {"id":randi(),"items":cart,"path":route,"away":_way_off(route),"meters":meters,"start":due-clampf(meters/14.0,14.0,155.0),"at":due,"trips":Courier.trips(count),"done":due+Courier.trips(count)*Courier.TRIP+3.0}
	open.append(entry)
	owner.orders = open
	# Welches Paket wann vor der Tür liegt, steht schon fest: So sehen alle dasselbe.
	var parcels: Array = owner.get("parcels",[])
	var number := 0
	for item in cart:
		for i in int(cart[item]):
			parcels.append({"item":item,"at":due+Courier.drop_time(number,count),"id":randi()})
			if not kit.is_empty():
				parcels[-1].kit = kit
			number += 1
	owner.parcels = parcels
	world.market._workshop_feedback(peer,("Loadout „%s“ bestellt. Ankunft in etwa %d s." % [kit.name,ceili(due-now)]) if not kit.is_empty() else "%d Pakete bestellt. Ankunft in etwa %d s." % [count,ceili(due-now)])
	_sync()


# ---------------------------------------------------------------- Pakete und Baulager

## Reihenfolge vor der Tür: drei übereinander, dann daneben, nach vier Stapeln eine neue Reihe.
static func parcel_place(index: int) -> Vector3:
	var stack := index/3
	return Vector3(1.38+(stack%4)*0.62,0.17+(index%3)*PARCEL.y,1.30+(stack/4)*0.56)


## Oberstes Paket aufnehmen. Der Name bleibt aus der Zeit, als das Paket direkt aufgebaut wurde.
func begin(key: String) -> void:
	if multiplayer.is_server():
		_pick(multiplayer.get_unique_id(),key)
	else:
		_pick_request.rpc_id(1,key)


@rpc("any_peer","call_remote","reliable")
func _pick_request(key: String) -> void:
	_pick(multiplayer.get_remote_sender_id(),key)


func _pick(peer: int, key: String) -> void:
	if not can_order(peer,key):
		world.market._workshop_feedback(peer,"Das Paket ist nicht für dich.")
		return
	var owner: Dictionary = world.property_owners[key]
	var parcels: Array = owner.get("parcels",[])
	var now: float = world.clock.seconds()
	var ready := parcels.filter(func(parcel): return parcel.at<=now)
	var actor := world.players.get_node_or_null(str(peer)) as Node3D
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	if ready.is_empty() or not actor or not site or actor.global_position.distance_to(site.front_door.to_global(parcel_place(0)))>7.0:
		return
	var parcel: Dictionary = ready[-1]
	parcels.erase(parcel)
	owner.parcels = parcels
	if parcel.has("pack"):
		world.facility.hand_back(peer,parcel.pack)
		_sync()
		return
	if parcel.has("kit"):
		world.loadouts.hand_over(peer,parcel.kit)
		_sync()
		return
	var ware := ware_id(str(parcel.item))
	if ware!=&"":
		world.market._hand_over(peer,ware,world.market.stock_quantity(ware))
		_sync()
		return
	var stock: Dictionary = owner.get("stock",{})
	stock[parcel.item] = int(stock.get(parcel.item,0))+1
	owner.stock = stock
	world.market._workshop_feedback(peer,"%s · im Baulager (%d Stück)" % [STOCK[parcel.item][0],stock[parcel.item]])
	_sync()


const REMODEL := 250
const HousePlan := preload("res://house_plan.gd")


## Neuer Grundriss {side, floors}. Möbel bleiben stehen.
func remodel(key: String, plan: Dictionary) -> void:
	if multiplayer.is_server():
		_remodel(multiplayer.get_unique_id(),key,plan)
	else:
		_remodel_request.rpc_id(1,key,plan)


@rpc("any_peer","call_remote","reliable")
func _remodel_request(key: String, plan: Dictionary) -> void:
	if multiplayer.is_server():
		_remodel(multiplayer.get_remote_sender_id(),key,plan)


func _remodel(peer: int, key: String, plan: Dictionary) -> void:
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	if not can_order(peer,key) or not site or not site.can_remodel() or not plan.get("floors") is Dictionary:
		return
	for index in site.storeys+1:
		if not HousePlan.valid(plan.floors.get(index),site.footprint):
			world.market._workshop_feedback(peer,"So lässt sich das nicht bauen.")
			return
	if not world.market.pay(peer,REMODEL):
		world.market._workshop_feedback(peer,"Nicht genug Geld. Der Umbau kostet $%d." % REMODEL)
		return
	var owner: Dictionary = world.property_owners[key]
	owner.plan = {"side":-1 if int(plan.get("side",1))<0 else 1,"floors":plan.floors,"revision":int(owner.get("plan",{}).get("revision",0))+1}
	_sync()
	_free_the_stuck(site)
	world.market._workshop_feedback(peer,"Umgebaut. Riecht noch nach Farbe.")


## Wer nach dem Umbau in einer Wand oder über dem Treppenloch steht, landet vor der Haustür.
func _free_the_stuck(site: Node3D) -> void:
	for player: CharacterBody3D in world.players.get_children():
		if site.inside_footprint(player.global_position,0.3) and site.to_local(player.global_position).y>-1.0:
			_step_out.rpc_id(player.get_multiplayer_authority(),site.front_door.to_global(Vector3(0,1.0,1.6))) if player.get_multiplayer_authority()!=multiplayer.get_unique_id() else _step_out(site.front_door.to_global(Vector3(0,1.0,1.6)))


@rpc("authority","call_remote","reliable")
func _step_out(at: Vector3) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		player.teleport_on_foot(at)


func stock_of(key: String) -> Dictionary:
	return world.property_owners.get(key,{}).get("stock",{})


# ---------------------------------------------------------------- Baumodus

func placing() -> bool:
	return not _build_mode.is_empty()


## Baumodus beginnen, mit einem Möbel aus dem Lager oder mit leeren Händen (""), um Stehendes anzufassen.
## Der eigene Spieler steht im eigenen Haus. Nur hier lassen sich Möbel versetzen und einlagern.
func start_building(item: String) -> bool:
	var key := home_for(multiplayer.get_unique_id())
	if key.is_empty() or item!="" and int(stock_of(key).get(item,0))<=0:
		return false
	cancel()
	_build_mode = {"key":key,"item":item,"yaw":0.0,"snap":true,"at":Vector3.INF,"ok":false,"target":-1}
	_make_ghost()
	_show_bar()
	return true


## Stehendes Möbel anfassen: drehen, woanders hinstellen oder einlagern. Es bleibt bis dahin stehen, nur unsichtbar.
func start_moving(key: String, id: int) -> bool:
	if key!=home_for(multiplayer.get_unique_id()):
		return false
	for entry: Dictionary in world.property_owners[key].get("furniture",[]):
		if int(entry.id)==id:
			var snap: bool = _build_mode.get("snap",true)
			var hand: String = _build_mode.get("item","")
			cancel()
			var yaw := float(entry.get("yaw",0.0))
			_build_mode = {"key":key,"item":str(entry.item),"yaw":yaw if is_finite(yaw) else 0.0,"snap":snap,"at":Vector3.INF,"ok":false,"target":-1,"move":id,"hand":hand}
			_lift(id,true)
			_make_ghost()
			_show_bar()
			return true
	return false


func _prop(id: int) -> Node3D:
	for prop: Node3D in get_tree().get_nodes_in_group("home_furniture"):
		if int(prop.get_meta("furniture_id",-1))==id:
			return prop
	return null


func _lift(id: int, up: bool) -> void:
	var prop := _prop(id)
	if prop:
		prop.visible = not up
		(prop as StaticBody3D).collision_layer = 0 if up else 1


func _make_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_mark(-1)
	if _build_mode.item=="":
		if is_instance_valid(_grid):
			_grid.hide()
		return
	_ghost = Node3D.new()
	add_child(_ghost)
	_build(_ghost,_build_mode.item,Props.material("#5aba97"),Props.material("#549d87"))
	_ghost_skin = StandardMaterial3D.new()
	_ghost_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh: MeshInstance3D in _ghost.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = _ghost_skin
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pfeil nach vorne, damit man die Drehung sieht.
	var arrow := Props.box(_ghost,Vector3(0.05,0.012,0.30),Vector3(0,0.02,-STOCK[_build_mode.item][2].z*0.5-0.20),_ghost_skin)
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not is_instance_valid(_grid):
		_grid = MeshInstance3D.new()
		var lines := ImmediateMesh.new()
		lines.surface_begin(Mesh.PRIMITIVE_LINES)
		var half := 14
		for i in range(-half,half+1):
			for turned in [false,true]:
				for end in [-1,1]:
					for part in 2:
						# Zur Mitte hin deutlich, außen verschwindet das Raster.
						var far := part==1
						var at := Vector2(i*GRID,end*half*GRID if far else 0.0)
						lines.surface_set_color(Color(0.55,1.0,0.80,0.0 if far else (0.95 if i%4==0 else 0.45)*(1.0-absf(i)/half)))
						lines.surface_add_vertex(Vector3(at.y,0,at.x) if turned else Vector3(at.x,0,at.y))
		lines.surface_end()
		_grid.mesh = lines
		var skin := StandardMaterial3D.new()
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.vertex_color_use_as_albedo = true
		_grid.material_override = skin
		_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_grid)


func _show_bar() -> void:
	if not is_instance_valid(_bar_layer):
		_bar_layer = CanvasLayer.new()
		_bar_layer.layer = 8
		add_child(_bar_layer)
		_bar = Label.new()
		_bar_layer.add_child(_bar)
		_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_bar.offset_bottom = -26
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(0.03,0.07,0.06,0.82)
		plate.border_color = Color("#6fe09e")
		plate.border_width_left = 3
		plate.set_corner_radius_all(5)
		plate.set_content_margin_all(9)
		_bar.add_theme_stylebox_override("normal",plate)
		_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bar.add_theme_font_size_override("font_size",15)
		_bar.add_theme_constant_override("outline_size",6)
		_bar.add_theme_color_override("font_outline_color",Color.BLACK)
	_bar_layer.show()
	_quiet_screen()
	_write_bar()


## Beim Bauen bleibt nur das Bauen auf dem Bild (hud.gd blendet den Rest aus).
func _quiet_screen() -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.hud:
		player.hud.queue_redraw()
	if world._active_panel==null:
		world.minimap.visible = not placing() and not world._local_in_bar()
		world.hint.visible = not placing()


func _write_bar() -> void:
	if _build_mode.has("move"):
		_bar.text = "VERSETZEN · %s\n[Klick / F] Hier hinstellen   [Mausrad / R] Drehen   [G] Raster %s\n[X] Ins Lager zurück   [Rechtsklick / Esc] Stehen lassen" % [STOCK[_build_mode.item][0],"an" if _build_mode.snap else "aus"]
		return
	if _build_mode.item=="":
		var aimed := _placed_item(_build_mode.target)
		_bar.text = "BAUMODUS · %s\n[Klick / F] %s   [X] Einlagern%s   [Rechtsklick / Esc] Fertig" % ["Möbel anschauen" if aimed=="" else STOCK[aimed][0],"Anfassen und versetzen","   [Tab] Neues aufstellen" if not stock_of(_build_mode.key).is_empty() else ""]
		return
	var left := int(stock_of(_build_mode.key).get(_build_mode.item,0))
	_bar.text = "BAUMODUS · %s · noch %d\n[Klick / F] Aufstellen   [Mausrad / R] Drehen   [G] Raster %s\n[V] Stehendes versetzen   [X] Einpacken   [Tab] Nächstes   [Rechtsklick / Esc] Fertig" % [STOCK[_build_mode.item][0],left,"an" if _build_mode.snap else "aus"]


func cancel() -> void:
	if _build_mode.has("move"):
		_lift(int(_build_mode.move),false)
	_mark(-1)
	_build_mode = {}
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	if is_instance_valid(_grid):
		_grid.hide()
	if is_instance_valid(_bar_layer) and _bar_layer.visible:
		_bar_layer.hide()
		_quiet_screen()


## Eingaben im Baumodus. true = verbraucht.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		return false
	if event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_LEFT: place()
				MOUSE_BUTTON_RIGHT: _step_back()
				MOUSE_BUTTON_WHEEL_UP: rotate_ghost(1)
				MOUSE_BUTTON_WHEEL_DOWN: rotate_ghost(-1)
		return true
	if event.is_action_pressed("pause_menu"):
		_step_back()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F: place()
			KEY_R: rotate_ghost(-1 if event.shift_pressed else 1)
			KEY_G:
				_build_mode.snap = not _build_mode.snap
				_write_bar()
			KEY_X: pack()
			KEY_V:
				if _build_mode.target>=0:
					start_moving(_build_mode.key,_build_mode.target)
			KEY_TAB: _next_item()
			_: return false
		return true
	return false


## Beim Versetzen zurück in den Baumodus, sonst ist er zu Ende.
func _step_back() -> void:
	if _build_mode.has("move"):
		_resume(_build_mode.key,_build_mode.hand,_build_mode.snap)
	else:
		cancel()


func _resume(key: String, hand: String, snap: bool) -> void:
	cancel()
	if key==home_for(multiplayer.get_unique_id()) and start_building(hand if int(stock_of(key).get(hand,0))>0 else ""):
		_build_mode.snap = snap


## Name des stehenden Möbels mit dieser Nummer.
func _placed_item(id: int) -> String:
	if id>=0:
		for entry: Dictionary in world.property_owners.get(_build_mode.get("key",""),{}).get("furniture",[]):
			if int(entry.id)==id:
				return str(entry.item)
	return ""


var _marked := -1
var _mark_skin: StandardMaterial3D

## Angeschautes Möbel grün hervorheben.
func _mark(id: int) -> void:
	if id==_marked:
		return
	for pass_id in [_marked,id]:
		var prop := _prop(pass_id) if pass_id>=0 else null
		if prop:
			if not _mark_skin:
				_mark_skin = StandardMaterial3D.new()
				_mark_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_mark_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_mark_skin.albedo_color = Color(0.35,1.0,0.62,0.28)
			for mesh: GeometryInstance3D in prop.find_children("*","GeometryInstance3D",true,false):
				mesh.material_overlay = _mark_skin if pass_id==id else null
	_marked = id


func rotate_ghost(way: int) -> void:
	if _build_mode.item=="":
		return
	_build_mode.yaw = wrapf(snappedf(_build_mode.yaw,TURN)+way*(TURN*(3 if _build_mode.snap else 1)),-PI,PI)
	Sounds.play_effect(self,&"heist_ratchet",-20.0,1.4)


func _next_item() -> void:
	if _build_mode.has("move"):
		return
	# Leere Hand gehört mit in die Reihe.
	var list := [""]+stock_of(_build_mode.key).keys()
	if list.size()<2:
		return
	_build_mode.item = list[(list.find(_build_mode.item)+1)%list.size()]
	_make_ghost()
	_write_bar()


func place() -> void:
	if not placing():
		return
	if _build_mode.item=="":
		if _build_mode.target>=0:
			start_moving(_build_mode.key,_build_mode.target)
		return
	if not _build_mode.ok:
		return
	var key: String = _build_mode.key
	if _build_mode.has("move"):
		var move := [key,int(_build_mode.move),_build_mode.at,float(_build_mode.yaw)]
		_resume(key,_build_mode.hand,_build_mode.snap)
		if multiplayer.is_server():
			_move(multiplayer.get_unique_id(),move[0],move[1],move[2],move[3])
		else:
			_move_request.rpc_id(1,move[0],move[1],move[2],move[3])
		return
	if multiplayer.is_server():
		_install(multiplayer.get_unique_id(),key,_build_mode.item,_build_mode.at,_build_mode.yaw)
	else:
		_install_request.rpc_id(1,key,_build_mode.item,_build_mode.at,_build_mode.yaw)


@rpc("any_peer","call_remote","reliable")
func _move_request(key: String, id: int, at: Vector3, yaw: float) -> void:
	_move(multiplayer.get_remote_sender_id(),key,id,at,yaw)


## Umstellen; was darauf steht, wandert mit.
func _move(peer: int, key: String, id: int, at: Vector3, yaw: float) -> void:
	if not multiplayer.is_server() or not can_order(peer,key) or not at.is_finite() or not is_finite(yaw):
		return
	var actor := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var placed: Array = world.property_owners[key].get("furniture",[])
	var found := placed.filter(func(entry): return int(entry.id)==id)
	if found.is_empty() or not actor or actor.global_position.distance_to(at)>REACH+1.5:
		return
	var main: Dictionary = found[0]
	var riders := _riders(placed,main)
	var skip: Array[RID] = []
	for entry: Dictionary in riders+[main]:
		var prop := _prop(int(entry.id))
		if prop:
			skip.append((prop as StaticBody3D).get_rid())
	if not _clear(actor,key,main.item,at,yaw,skip):
		world.traffic_stops._tell(peer,"Da passt es nicht hin.")
		return
	var before := float(main.get("yaw",0.0))
	var turn := Basis(Vector3.UP,yaw-(before if is_finite(before) else 0.0))
	for entry: Dictionary in riders:
		entry.at = at+turn*(entry.at-main.at)
		entry.yaw = wrapf(float(entry.get("yaw",0.0))+yaw-before,-PI,PI)
	main.at = at
	main.yaw = yaw
	_settle(riders+[main])
	if not multiplayer.get_peers().is_empty():
		_settle.rpc(riders+[main])
	_sync()


func _riders(placed: Array, base: Dictionary) -> Array:
	var result := []
	var open := [base]
	while not open.is_empty():
		var under: Dictionary = open.pop_back()
		var top: float = under.at.y+STOCK[under.item][2].y
		var reach: float = Vector2(STOCK[under.item][2].x,STOCK[under.item][2].z).length()*0.5
		for other: Dictionary in placed:
			if other!=base and other not in result and absf(other.at.y-top)<0.06 and Vector2(other.at.x-under.at.x,other.at.z-under.at.z).length()<reach:
				result.append(other)
				open.append(other)
	return result


## Schon gebaute Modelle nur verschieben, nicht neu bauen.
@rpc("authority","call_remote","reliable")
func _settle(entries: Array) -> void:
	for entry: Dictionary in entries:
		var prop := _prop(int(entry.id))
		var site := world.city.get_node_or_null(NodePath(str(prop.get_meta("furniture_key","")))) as Node3D if prop else null
		if site:
			prop.global_transform = Transform3D(Basis(Vector3.UP,site.global_rotation.y+float(entry.yaw)),entry.at)
			prop.show()
			(prop as StaticBody3D).collision_layer = 1
			Sounds.play_at(self,&"repair",entry.at,13.0,-13.0,1.2)


@rpc("any_peer","call_remote","reliable")
func _install_request(key: String, item: String, at: Vector3, yaw: float) -> void:
	_install(multiplayer.get_remote_sender_id(),key,item,at,yaw)


func _install(peer: int, key: String, item: String, at: Vector3, yaw: float) -> void:
	if not multiplayer.is_server() or not can_order(peer,key) or not STOCK.has(item) or not at.is_finite() or not is_finite(yaw):
		return
	var owner: Dictionary = world.property_owners[key]
	var stock: Dictionary = owner.get("stock",{})
	var actor := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var placed: Array = owner.get("furniture",[])
	if int(stock.get(item,0))<=0 or placed.size()>=(MAX_PLACED if not world.plots.sites.has(key) else 500) or actor.global_position.distance_to(at)>REACH+1.5 or not _clear(actor,key,item,at,yaw):
		return
	stock[item] = int(stock[item])-1
	if stock[item]<=0:
		stock.erase(item)
	owner.stock = stock
	var entry := {"item":item,"at":at,"yaw":yaw,"built":world.clock.seconds(),"id":randi()}
	# Schon einmal aufgebaute Stücke und alles, was man oft genug gebaut hat, stehen sofort.
	var ready_made: Dictionary = owner.get("ready",{})
	if int(ready_made.get(item,0))>0:
		ready_made[item] = int(ready_made[item])-1
	elif Assembly.needs(item) and int(owner.get("skill",{}).get(item,0))<2:
		entry.raw = true
	if item in DOORWAY:
		entry.wide = world.home_tech.door_width(at,world.city.get_node(NodePath(key)).global_rotation.y+yaw)
	placed.append(entry)
	owner.furniture = placed
	_sync()
	if not entry.has("raw") and item in ["floor_lamp","ceiling_lamp"] and world.power.missing_switch(world.city.get_node(NodePath(key)),at):
		world.traffic_stops._tell(peer,"Die Lampe braucht noch einen Lichtschalter in diesem Zimmer.")


## Angeschautes Möbel wieder einpacken; was darauf steht, kommt mit.
func pack() -> void:
	if _build_mode.has("move"):
		_build_mode.target = int(_build_mode.move)
	if _build_mode.target<0:
		return
	if multiplayer.is_server():
		_pack(multiplayer.get_unique_id(),_build_mode.key,_build_mode.target)
	else:
		_pack_request.rpc_id(1,_build_mode.key,_build_mode.target)
	if _build_mode.has("move"):
		_resume(_build_mode.key,_build_mode.hand,_build_mode.snap)


@rpc("any_peer","call_remote","reliable")
func _pack_request(key: String, id: int) -> void:
	_pack(multiplayer.get_remote_sender_id(),key,id)


func _pack(peer: int, key: String, id: int) -> void:
	if not multiplayer.is_server() or not can_order(peer,key):
		return
	var owner: Dictionary = world.property_owners[key]
	var placed: Array = owner.get("furniture",[])
	var stock: Dictionary = owner.get("stock",{})
	var open := placed.filter(func(entry): return entry.id==id)
	if not open.is_empty() and (not open[0].get("slots",[]).is_empty() or not open[0].get("goods",[]).is_empty()):
		world.market._workshop_feedback(peer,"Erst ausräumen, dann einpacken.")
		return
	var ready_made: Dictionary = owner.get("ready",{})
	while not open.is_empty():
		var entry: Dictionary = open.pop_back()
		if entry not in placed:
			continue
		if not entry.get("slots",[]).is_empty() or not entry.get("goods",[]).is_empty():
			continue
		placed.erase(entry)
		stock[entry.item] = int(stock.get(entry.item,0))+1
		if not entry.get("raw",false):
			ready_made[entry.item] = int(ready_made.get(entry.item,0))+1
		var top: float = entry.at.y+STOCK[entry.item][2].y
		var reach: float = Vector2(STOCK[entry.item][2].x,STOCK[entry.item][2].z).length()*0.5
		for other: Dictionary in placed:
			if absf(other.at.y-top)<0.06 and Vector2(other.at.x-entry.at.x,other.at.z-entry.at.z).length()<reach:
				open.append(other)
	owner.furniture = placed
	owner.stock = stock
	owner.ready = ready_made
	_sync()


func _sync() -> void:
	world._receive_property_owners(world.property_owners)
	if not multiplayer.get_peers().is_empty():
		world._receive_property_owners.rpc(world.property_owners)


## Passt es dort hin? Steht auf Boden oder Möbel, ragt in keine Wand und bleibt im Haus.
func _clear(actor: CharacterBody3D, key: String, item: String, at: Vector3, yaw: float, skip: Array[RID] = []) -> bool:
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	if not site:
		return false
	var dims: Vector3 = STOCK[item][2]
	var facing := Basis(Vector3.UP,site.global_rotation.y+yaw)
	for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var local := site.to_local(at+facing*Vector3(corner.x*dims.x*0.5,0,corner.y*dims.z*0.5))
		if absf(local.x)>site.footprint.x*0.5-0.14 or absf(local.z)>site.footprint.y*0.5-0.14:
			return false
		if site.has_method("holds"):
			continue
		if local.y<0.0 or local.y>site.floor_height(int(site.storeys))+2.6:
			return false
	if MOUNT.has(item):
		return true
	var space := get_world_3d().direct_space_state
	var below := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.13,at-Vector3.UP*0.16,1,skip+[actor.get_rid()])
	var floor := space.intersect_ray(below)
	if floor.is_empty() or floor.normal.y<0.9:
		return false
	if item in DOORWAY:
		return true
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(0.05,dims.x-0.03),maxf(0.02,dims.y-0.05),maxf(0.05,dims.z-0.03))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(facing,at+Vector3.UP*(dims.y*0.5+0.025))
	query.collision_mask = 3
	query.exclude = skip
	return space.intersect_shape(query,1).is_empty()


func _aim_mount(actor: CharacterBody3D, site: Node3D, eye: Vector3, ahead: Vector3, hit: Dictionary) -> void:
	var dims: Vector3 = STOCK[_build_mode.item][2]
	var space := get_world_3d().direct_space_state
	_build_mode.target = int(hit.collider.get_meta("furniture_id",-1)) if not hit.is_empty() else -1
	_build_mode.ok = false
	_grid.hide()
	_ghost.hide()
	var at := Vector3.INF
	if MOUNT[_build_mode.item]=="wall":
		if hit.is_empty() or absf(hit.normal.y)>0.3:
			return
		var normal: Vector3 = hit.normal
		_build_mode.yaw = wrapf(atan2(-normal.x,-normal.z)-site.global_rotation.y,-PI,PI)
		at = hit.position+normal*(dims.z*0.5+0.002)-Vector3.UP*dims.y*0.5
	else:
		var under: Vector3 = hit.position+hit.normal*0.05 if not hit.is_empty() and hit.normal.y> -0.5 else eye+ahead*2.0
		var top := hit if not hit.is_empty() and hit.normal.y< -0.5 else space.intersect_ray(PhysicsRayQueryParameters3D.create(under+Vector3.UP*0.1,under+Vector3.UP*4.5,1,[actor.get_rid()]))
		if top.is_empty() or top.normal.y> -0.5:
			return
		at = top.position-Vector3.UP*(dims.y+0.002)
	_build_mode.at = at
	_build_mode.ok = _clear(actor,_build_mode.key,_build_mode.item,at,_build_mode.yaw)
	_ghost.show()
	_ghost.global_transform = Transform3D(Basis(Vector3.UP,site.global_rotation.y+float(_build_mode.yaw)),at)
	_ghost_skin.albedo_color = Color(0.28,1.0,0.60,0.42) if _build_mode.ok else Color(1.0,0.30,0.25,0.42)


func _aim_ghost(actor: CharacterBody3D) -> void:
	var view := get_viewport().get_camera_3d()
	var site := world.city.get_node_or_null(NodePath(_build_mode.key)) as Node3D
	if not view or not site:
		return
	var eye := view.global_position
	var ahead := -view.global_basis.z
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+ahead*REACH,1,[actor.get_rid()]))
	if _build_mode.item=="":
		_build_mode.target = int(hit.collider.get_meta("furniture_id",-1)) if not hit.is_empty() else -1
		if _build_mode.target!=_marked:
			_mark(_build_mode.target)
			_write_bar()
		return
	if MOUNT.has(_build_mode.item):
		_aim_mount(actor,site,eye,ahead,hit)
		return
	_build_mode.target = -1
	var at := eye+ahead*3.2
	if not hit.is_empty():
		at = hit.position
		_build_mode.target = int(hit.collider.get_meta("furniture_id",-1))
	var dims: Vector3 = STOCK[_build_mode.item][2]
	if not hit.is_empty() and hit.normal.y<0.5:
		# An der Wand: so weit abrücken, dass die Rückseite anliegt.
		var normal: Vector3 = hit.normal
		var facing := Basis(Vector3.UP,site.global_rotation.y+float(_build_mode.yaw))
		at += normal*(absf(normal.dot(facing.x))*dims.x*0.5+absf(normal.dot(facing.z))*dims.z*0.5+0.02)
	if _build_mode.snap:
		var local := site.to_local(at)
		local.x = snappedf(local.x,GRID*0.5)
		local.z = snappedf(local.z,GRID*0.5)
		at = site.to_global(local)
	# Auf den Boden oder das Möbel darunter fallen lassen.
	var from := Vector3(at.x,(hit.position.y if not hit.is_empty() and hit.normal.y>0.5 else at.y)+0.06,at.z)
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*4.0,1,[actor.get_rid()]))
	_build_mode.ok = false
	_ghost.visible = not ground.is_empty()
	_grid.visible = _ghost.visible
	if ground.is_empty():
		return
	var stretch := 1.0
	if _build_mode.item in DOORWAY:
		var fitted: Array = world.home_tech.fit_door(ground.position,site.global_rotation.y,actor.global_position)
		ground.position = fitted[0]
		_build_mode.yaw = wrapf(fitted[1]-site.global_rotation.y,-PI,PI)
		stretch = fitted[2]/1.2
	_build_mode.at = ground.position
	_build_mode.ok = _clear(actor,_build_mode.key,_build_mode.item,ground.position,_build_mode.yaw)
	_ghost.global_transform = Transform3D(Basis(Vector3.UP,site.global_rotation.y+float(_build_mode.yaw)).scaled_local(Vector3(stretch,1,1)),ground.position+Vector3.UP*0.005)
	_ghost_skin.albedo_color = Color(0.28,1.0,0.60,0.42) if _build_mode.ok else Color(1.0,0.30,0.25,0.42)
	var cell := site.to_local(ground.position)
	cell.x = snappedf(cell.x,GRID)
	cell.z = snappedf(cell.z,GRID)
	_grid.global_transform = Transform3D(Basis(Vector3.UP,site.global_rotation.y),site.to_global(cell)+Vector3.UP*0.012)


# ---------------------------------------------------------------- Darstellung

func _process(delta: float) -> void:
	if not world:
		return
	var actor := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if placing():
		if not actor or actor.health<=0 or not world.in_game or home_for(multiplayer.get_unique_id())!=_build_mode.key:
			cancel()
		elif not _build_mode.has("move") and _build_mode.item!="" and int(stock_of(_build_mode.key).get(_build_mode.item,0))<=0:
			# Alles davon steht: gleich mit dem nächsten Möbel weiter, sonst mit leeren Händen.
			var rest := stock_of(_build_mode.key)
			_build_mode.item = "" if rest.is_empty() else rest.keys()[0]
			_make_ghost()
			_write_bar()
		else:
			_aim_ghost(actor)
			if Engine.get_process_frames()%15==0:
				_write_bar()
	_tick -= delta
	if _tick>0:
		return
	_tick = 0.25
	_stream_objects()


## Ältere Spielstände: eine Bestellung pro Haus und Möbel ohne Drehung und Nummer.
func _migrate(owner: Dictionary) -> void:
	if owner.has("delivery"):
		if STOCK.has(str(owner.delivery)):
			var parcels: Array = owner.get("parcels",[])
			parcels.append({"item":str(owner.delivery),"at":owner.get("delivery_at",0.0),"id":randi()})
			owner.parcels = parcels
		for field in ["delivery","delivery_path","delivery_meters","delivery_start","delivery_at"]:
			owner.erase(field)
	for entry: Dictionary in owner.get("furniture",[]):
		if not entry.has("id"):
			entry.id = hash([entry.item,entry.at])
			# Früher stand alles nach Weltachsen ausgerichtet.
			entry.yaw = entry.get("yaw",INF)


func _stream_objects() -> void:
	var wanted := {}
	var now: float = world.clock.seconds()
	for key in world.property_owners:
		var owner: Dictionary = world.property_owners[key]
		_migrate(owner)
		if multiplayer.is_server():
			var open: Array = owner.get("orders",[])
			if open.any(func(entry): return now>float(entry.done)+30.0):
				owner.orders = open.filter(func(entry): return now<=float(entry.done)+30.0)
				_sync()
		var site := world.city.get_node_or_null(NodePath(key)) as Node3D
		if not site:
			continue
		var nearest := INF
		for player in world.players.get_children():
			nearest = minf(nearest,player.global_position.distance_squared_to(site.global_position))
		if nearest>170.0*170.0:
			continue
		for order: Dictionary in owner.get("orders",[]):
			var name_of := "%s/order%d" % [key,order.id]
			if now>=order.at-12.0 and now<=order.done+12.0:
				wanted[name_of] = true
				if not _objects.has(name_of):
					var run := Courier.new()
					add_child(run)
					run.setup(world,site,order)
					_objects[name_of] = run
		if nearest>72.0*72.0:
			continue
		var shown := 0
		for parcel: Dictionary in owner.get("parcels",[]):
			if parcel.at>now:
				continue
			var name_of := "%s/parcel%d" % [key,parcel.id]
			wanted[name_of] = true
			var place: Vector3 = site.front_door.to_global(parcel_place(shown))
			shown += 1
			if not _objects.has(name_of):
				_objects[name_of] = _parcel(key,str(parcel.item))
			_objects[name_of].global_transform = Transform3D(site.front_door.global_basis.orthonormalized(),place)
		for entry: Dictionary in owner.get("furniture",[]):
			var name_of := "%s/item%d%s" % [key,entry.id,"raw" if entry.get("raw",false) else ""]
			wanted[name_of] = true
			if not _objects.has(name_of):
				_objects[name_of] = _furnish(site,entry)
				_objects[name_of].set_meta("furniture_key",key)
	for id in _objects.keys():
		if not wanted.has(id):
			if is_instance_valid(_objects[id]):
				_objects[id].queue_free()
			_objects.erase(id)


func _parcel(key: String, item: String) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	# Die eigenen Sachen aus der Anlage kommen im gelben Paket mit rotem Band.
	var post := item=="Deine Sachen"
	Props.box(holder,PARCEL-Vector3.ONE*0.004,Vector3.ZERO,Props.material("#e8b810" if post else "#af8158"))
	Props.box(holder,Vector3(0.075,0.008,PARCEL.z+0.004),Vector3.UP*(PARCEL.y*0.5),Props.material("#b81a1a" if post else "#e6bc85"))
	Props.box(holder,Vector3(0.16,0.10,0.004),Vector3(0.12,0.04,PARCEL.z*0.5),Props.material("#f2efe6"))
	var label := Label3D.new()
	var row := offer(item)
	label.text = str(row[0]) if not row.is_empty() else item.replace("loadout:","LOADOUT\n") if item.begins_with("loadout:") else item if post else "Paket"
	label.font_size = 20
	label.pixel_size = 0.0012
	label.modulate = Color("#2b2622")
	label.outline_size = 0
	label.width = 110.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector3(0.12,0.04,PARCEL.z*0.5+0.004)
	label.visibility_range_end = 8.0
	holder.add_child(label)
	Props.area(holder,PARCEL+Vector3(0.05,0.0,0.06),Vector3.ZERO,StringName("furniture_"+key))
	return holder


func _furnish(site: Node3D, entry: Dictionary) -> Node3D:
	var prop := StaticBody3D.new()
	prop.set_meta("furniture_id",int(entry.id))
	prop.set_meta("furniture_item",str(entry.item))
	prop.add_to_group("home_furniture")
	add_child(prop)
	var yaw: float = entry.get("yaw",INF)
	prop.global_transform = Transform3D(Basis(Vector3.UP,site.global_rotation.y+yaw) if is_finite(yaw) else Basis.IDENTITY,entry.at)
	var model := Node3D.new()
	prop.add_child(model)
	var dims: Vector3 = STOCK[entry.item][2]
	if entry.get("raw",false):
		_kit(model,entry.item)
		Props.solid_box(prop,Vector3(maxf(dims.x,0.4),minf(dims.y,0.55),maxf(dims.z,0.3)),Vector3.UP*minf(dims.y,0.55)*0.5)
	else:
		world.home_tech.measure(model,prop,entry)
		_build(model,entry.item,Props.material("#81604b"),Props.material("#726271"))
		world.home_tech.placed(prop,String(site.name),entry)
		Props.solid_box(prop,dims,Vector3.UP*dims.y*0.5)
	if absf(world.clock.seconds()-float(entry.built))<1.6:
		model.scale = Vector3(1,0.08,1)
		create_tween().tween_property(model,"scale",Vector3.ONE,0.75).set_trans(Tween.TRANS_CUBIC)
		Sounds.play_at(self,&"repair",entry.at,13.0,-11.0)
	return prop


## Noch nicht aufgebaut: offener Karton mit Brettern und Schraubentütchen, darüber der blaue Umriss.
func _kit(parent: Node3D, item: String) -> void:
	var dims: Vector3 = STOCK[item][2]
	var card := Props.material("#af8158")
	var wood := Props.material("#81604b")
	var wide := Vector3(clampf(dims.x*0.8,0.34,1.3),0.20,clampf(dims.z*0.7,0.26,0.8))
	Props.box(parent,wide,Vector3.UP*0.10,card)
	for side in [-1,1]:
		Props.box(parent,Vector3(0.02,0.16,wide.z),Vector3(side*(wide.x*0.5+0.05),0.25,0),card).rotation.z = -side*0.7
	for i in 4:
		Props.box(parent,Vector3(wide.x*0.86,0.03,0.09),Vector3(0.02*i,0.22+i*0.032,-wide.z*0.30+i*wide.z*0.18),wood).rotation.y = -0.12+i*0.08
	Props.box(parent,Vector3(0.09,0.02,0.07),Vector3(wide.x*0.28,0.36,0.03),Props.material("#cfe3ea"))
	var outline := Node3D.new()
	parent.add_child(outline)
	_build(outline,item,wood,wood)
	var blue := StandardMaterial3D.new()
	blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blue.albedo_color = Color(0.35,0.65,1.0,0.13)
	for mesh: MeshInstance3D in outline.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = blue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.remove_from_group("own_lamp")


## Leuchtfläche einer Lampe; county_power.gd schaltet sie.
func _bulb(parent: Node3D, radius: float, at: Vector3) -> void:
	var glow := Props.material("#ffeec0")
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.emission_enabled = true
	glow.emission = Color("#ffeec0")
	var disc := Props.cylinder(parent,radius,0.012,at,glow)
	disc.add_to_group("own_lamp")
	disc.hide()


func _build(parent: Node3D,item: String,wood: Material,fabric: Material) -> void:
	var dims: Vector3 = STOCK[item][2]
	if item.begins_with("sec_"):
		world.home_tech.build(parent,item)
		return
	match item:
		"chair","table","coffee_table","side_table","desk","workbench","bench","office_chair","stool":
			var height := 0.46 if item in ["chair","office_chair"] else dims.y
			Props.box(parent,Vector3(dims.x,0.08,dims.z),Vector3.UP*(height-0.04),wood)
			for x in [-1,1]:
				for z in [-1,1]:
					Props.box(parent,Vector3(0.065,height-0.08,0.065),Vector3(x*(dims.x*0.5-0.052),(height-0.08)*0.5,z*(dims.z*0.5-0.052)),wood)
			if item in ["chair","office_chair"]:
				Props.box(parent,Vector3(dims.x,dims.y-height,0.07),Vector3(0,(dims.y+height)*0.5,dims.z*0.5-0.04),fabric)
		"sofa","armchair","corner_sofa","ottoman":
			Props.box(parent,Vector3(dims.x,0.43,dims.z),Vector3.UP*0.23,fabric)
			if item!="ottoman":
				Props.box(parent,Vector3(dims.x,dims.y-0.43,0.18),Vector3(0,(dims.y+0.43)*0.5,dims.z*0.5-0.09),fabric)
				for side in [-1,1]:
					Props.box(parent,Vector3(0.15,0.26,dims.z),Vector3(side*(dims.x*0.5-0.075),0.52,0),fabric)
		"shelf","shoe_rack","display":
			for side in [-1,1]:
				Props.box(parent,Vector3(0.075,dims.y,dims.z),Vector3(side*(dims.x*0.5-0.04),dims.y*0.5,0),wood)
			for level in 4:
				Props.box(parent,Vector3(dims.x,0.06,dims.z),Vector3.UP*lerpf(0.11,dims.y-0.05,float(level)/3),wood)
		"single_bed","double_bed","bunk_bed":
			var levels := 2 if item=="bunk_bed" else 1
			for i in levels:
				var y := 0.32+i*0.97
				Props.box(parent,Vector3(dims.x,0.20,dims.z),Vector3.UP*y,wood)
				Props.box(parent,Vector3(dims.x-0.08,0.17,dims.z-0.11),Vector3.UP*(y+0.17),fabric)
				Props.box(parent,Vector3(dims.x*0.70,0.07,0.34),Vector3(0,y+0.28,-dims.z*0.32),Props.material("#dcd8c8"))
			Props.box(parent,Vector3(dims.x,dims.y,0.08),Vector3(0,dims.y*0.5,-dims.z*0.5+0.04),wood)
		"oven","fridge","dishwasher","washing_machine","dryer","safe","filing","lockers":
			Props.box(parent,dims,Vector3.UP*dims.y*0.5,Props.material("#9da7a9"))
			var inset := Props.material("#363b43")
			if item in ["washing_machine","dryer"]:
				var window := Props.cylinder(parent,dims.x*0.30,0.025,Vector3(0,dims.y*0.53,-dims.z*0.5),inset)
				window.rotation.x = PI/2.0
			else:
				Props.box(parent,Vector3(dims.x*0.76,dims.y*0.49,0.018),Vector3(0,dims.y*0.43,-dims.z*0.5),inset)
			Props.box(parent,Vector3(dims.x*0.49,0.035,0.04),Vector3(0,dims.y*0.86,-dims.z*0.5),wood)
		"bath","shower","basin","toilet","kitchen_sink":
			var porcelain := Props.material("#dddfe0")
			var rim := 0.08
			Props.box(parent,Vector3(dims.x,0.12,dims.z),Vector3.UP*0.06,porcelain)
			for side in [-1,1]:
				Props.box(parent,Vector3(rim,dims.y,dims.z),Vector3(side*(dims.x-rim)*0.5,dims.y*0.5,0),porcelain)
			Props.box(parent,Vector3(dims.x,dims.y,0.09),Vector3(0,dims.y*0.5,dims.z*0.5-0.045),porcelain)
		"weapon_rack":
			Props.box(parent,Vector3(dims.x,0.08,dims.z),Vector3.UP*0.04,wood)
			Props.box(parent,Vector3(dims.x,dims.y-0.10,0.05),Vector3(0,dims.y*0.5,dims.z*0.5-0.03),wood)
			for side in [-1,1]:
				Props.box(parent,Vector3(0.06,dims.y,0.10),Vector3(side*(dims.x*0.5-0.03),dims.y*0.5,dims.z*0.5-0.08),fabric)
				for y in [0.40,0.78,1.16,1.54]:
					Props.box(parent,Vector3(0.05,0.025,0.22),Vector3(side*0.24,y,0.02),Props.material("#b7a08a"))
		"weapon_wall":
			Props.box(parent,Vector3(dims.x,dims.y,0.04),Vector3(0,dims.y*0.5,dims.z*0.5-0.02),wood)
			for side in [-1,1]:
				for y in [0.18,0.56,0.94]:
					Props.box(parent,Vector3(0.05,0.025,0.10),Vector3(side*0.24,y,-0.01),Props.material("#b7a08a"))
		"rug":
			Props.box(parent,dims,Vector3.UP*dims.y*0.5,fabric)
		"ceiling_lamp":
			var brass := Props.material("#8a6c3a",0.6,0.4)
			Props.cylinder(parent,0.07,0.03,Vector3.UP*0.445,brass)
			Props.cylinder(parent,0.010,0.24,Vector3.UP*0.32,Props.material("#1d1d1f"))
			Props.taper(parent,0.205,0.075,0.18,1.0,Vector3.UP*0.11,fabric)
			_bulb(parent,0.165,Vector3.UP*0.012)
		"light_switch":
			Props.box(parent,Vector3(0.10,0.14,0.018),Vector3(0,0.07,0.004),Props.material("#f1ede2"))
			Props.box(parent,Vector3(0.05,0.075,0.016),Vector3(0,0.07,-0.010),Props.material("#d6d1c4"))
		"floor_lamp":
			Props.cylinder(parent,0.19,0.06,Vector3.UP*0.03,wood)
			Props.cylinder(parent,0.027,1.31,Vector3.UP*0.69,wood)
			Props.cylinder(parent,0.20,0.30,Vector3.UP*1.43,Props.material("#e6cca2"))
			_bulb(parent,0.18,Vector3.UP*1.277)
		"planter":
			Props.cylinder(parent,0.19,0.30,Vector3.UP*0.15,wood)
			Props.ellipsoid(parent,Vector3(0.42,0.70,0.40),Vector3.UP*0.66,Props.material("#537b4c"))
		"radio":
			var case := Props.material("#8a4a36")
			var grille := Props.material("#e4d6b4")
			var brass := Props.material("#c8a85c",0.6,0.35)
			Props.box(parent,Vector3(dims.x,0.215,dims.z),Vector3.UP*0.118,case)
			Props.box(parent,Vector3(0.20,0.165,0.012),Vector3(0.095,0.118,-dims.z*0.5-0.002),grille)
			for i in 6:
				Props.box(parent,Vector3(0.19,0.006,0.016),Vector3(0.095,0.052+i*0.026,-dims.z*0.5-0.003),case)
			Props.box(parent,Vector3(0.150,0.050,0.012),Vector3(-0.115,0.168,-dims.z*0.5-0.002),Props.material("#f2e3b0"))
			Props.box(parent,Vector3(0.006,0.044,0.016),Vector3(-0.100,0.168,-dims.z*0.5-0.004),Props.material("#c23b2e"))
			for x in [-0.160,-0.070]:
				Props.box(parent,Vector3(0.044,0.044,0.030),Vector3(x,0.082,-dims.z*0.5-0.010),brass)
			Props.box(parent,Vector3(0.20,0.014,0.030),Vector3(0,0.250,0),brass)
			for side in [-1,1]:
				Props.box(parent,Vector3(0.014,0.030,0.030),Vector3(side*0.10,0.236,0),brass)
				Props.box(parent,Vector3(0.030,0.014,0.12),Vector3(side*0.16,0.006,0),Props.material("#1d1a18"))
			var mast := Props.box(parent,Vector3(0.007,0.34,0.007),Vector3(0.23,0.36,0.05),brass)
			mast.rotation.z = -0.35
		"tv","computer":
			Props.box(parent,Vector3(dims.x*0.58,0.07,dims.z),Vector3.UP*0.04,wood)
			Props.box(parent,Vector3(0.07,dims.y*0.32,0.07),Vector3.UP*dims.y*0.16,wood)
			Props.box(parent,Vector3(dims.x,dims.y*0.77,0.085),Vector3.UP*dims.y*0.60,Props.material("#242932"))
		_:
			Props.box(parent,dims,Vector3.UP*dims.y*0.5,wood)
			for i in 2:
				var z := -dims.z*0.5
				Props.box(parent,Vector3(dims.x*0.82,0.025,0.024),Vector3(0,dims.y*(i+1)/3.0,z),fabric)
				Props.box(parent,Vector3(dims.x*0.34,0.040,0.04),Vector3(0,dims.y*(i+1)/3.0+0.07,z),Props.material("#b7a08a"))
