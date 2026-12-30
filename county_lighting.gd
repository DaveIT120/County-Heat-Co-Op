extends Node3D
## Nachtbeleuchtung. Regel Nummer eins: Die Zahl echter Lichter ist fest, egal wie viel los ist.
##
## - Häuser, Scheinwerfer, Taschenlampen und Handylichter rechnet county_light_volumes.gd mit projizierten
##   Quadern aus, ganz ohne echte Lampen. Licht bleibt in seinem Raum und kommt nur durch offene Türen.
## - Schatten wirft nur Sonne bzw. Mond (dasselbe Licht). Lichtkegel enden an der ersten Wand (ein Strahl
##   alle paar Bilder).
## - Eine einzige echte Taschenlampe bleibt: die eigene in Räumen ohne Nachtberechnung (Zentralamt, Bank).
##
## Welche Räume brennen, steht fest (Haus, Etage, Raum, Nacht), also auf allen Rechnern gleich.

const TORCHES := 4
const MAX_BEAMS := 28
const MAX_CARS := 18
const PHONE_USERS := 45
## Handylicht: ein Kreis um die Person, kein Strahl.
const PHONE_REACH := 9.0
const PHONES := 3
const TORCH_REACH := 34.0
## So weit sieht jemand ohne Licht in einen dunklen Raum: nur, wer direkt vor ihm steht.
const DARK_REACH := 2.6
## Ohne Taschenlampe bzw. Scheinwerfer sieht die Polizei auch draußen im Mondlicht schlechter.
const MOONLIT_SHARE := 0.45
const FORGETFUL_OFFICERS := 45
## Fremde Lampen im Freien: je weiter hinten in der Reihe, desto schwächer, sonst addieren sie sich zu Weiß.
const TORCH_POWER := [1.35,0.60,0.32,0.18]
const FORGETFUL_DRIVERS := 9
## Häuser mit eigenen, festen Lampen oder ohne Zimmer.
const ALWAYS_LIT := ["casino","bank","stash","parking","park"]
## In Läden brennt im Erdgeschoss immer Licht. Am Tag kommt es aus shop_lights.gd.
const SHOPS := ["guns","clothing","market","cafe","jeweler","fuel","garage","dealer","hospital","firehouse"]
const LIT_CHANCE := {"reception":85,"showroom":70,"stairs":55,"open_office":45,"lounge":45,"kitchen":40,"cafe_room":40,
	"study":35,"dining":30,"bedroom":25,"guest":30,"stock":20,"archive":15,"server":25,"washroom":30,"shop":55}
const Props := preload("res://prop_mesh.gd")
const Catalog := preload("res://weapon_catalog.gd")
const BankGuard := preload("res://bank_guard.gd")

var world: Node3D
var clock: Node
## 0 = Tag, 1 = volle Nacht.
var night_weight := 0.0
var _hand_room := 1.0
var _roofed := false
var _shelter := 0.0
var _rooms := {}
var _dark := {}
var _tick := 0.0
var _volumes: Node3D
var _shop_lights: Node3D
var _car_reach := {}
var _car_probe := 0
var _torch_reach := PackedFloat32Array()
var _own: SpotLight3D
var _own_lit := false
var _beams: MultiMeshInstance3D
var _lit_cars := []
var _bearers := []
var _phone_users := []
var _probe := 0
var _home: Node3D
var _own_outside := true
var _phones_on := false
var _was_night := false
var _hand_tick := 0.0
var _hand_sunlit := 1.0
var _hand_sun := 1.0
var _hand_lamp := Vector3.ZERO
var _hand_lamp_goal := Vector3.ZERO
var _hand_tint := Color.WHITE
var _hand_tint_goal := Color.WHITE


func setup(host: Node3D) -> void:
	world = host
	clock = host.clock
	_torch_reach.resize(TORCHES)
	_torch_reach.fill(TORCH_REACH)
	_own = _spot(Color("#f3f6ff"),12.0,48.0,25.0)
	# Die eigenen Arme halten die Lampe, sie werfen darin keinen Schatten.
	_own.shadow_caster_mask &= ~(1<<18)
	_volumes = preload("res://county_light_volumes.gd").new()
	add_child(_volumes)
	_shop_lights = preload("res://shop_lights.gd").new()
	add_child(_shop_lights)
	_shop_lights.setup(self)
	_volumes.setup(self)
	_beams = _batch(_beam_mesh(),MAX_BEAMS,Color(0.86,0.93,1.0,0.30))


func _spot(color: Color, energy: float, reach: float, angle: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 0.8
	light.spot_angle_attenuation = 2.2
	light.shadow_enabled = false
	light.hide()
	add_child(light)
	return light


func _batch(mesh: Mesh, limit: int, tint: Color) -> MultiMeshInstance3D:
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.vertex_color_use_as_albedo = true
	skin.disable_fog = true
	skin.albedo_color = tint
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = limit
	batch.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE*-3000.0,Vector3.ONE*6000.0)
	add_child(node)
	return node


## Sichtbarer Strahl einer Taschenlampe.
static func _beam_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 8
	for i in SIDES:
		var a := i*TAU/SIDES
		var b := (i+1)*TAU/SIDES
		var near_a := Vector3(cos(a)*0.03,sin(a)*0.03,0)
		var near_b := Vector3(cos(b)*0.03,sin(b)*0.03,0)
		var far_a := Vector3(cos(a)*1.5,sin(a)*1.5,-7.0)
		var far_b := Vector3(cos(b)*1.5,sin(b)*1.5,-7.0)
		for entry in [[near_a,1.0],[near_b,1.0],[far_a,0.0],[near_b,1.0],[far_b,0.0],[far_a,0.0]]:
			tool.set_color(Color(1,1,1,entry[1]))
			tool.add_vertex(entry[0])
	return tool.commit()


# ---------------------------------------------------------------- Räume

func _night_index() -> int:
	return floori((clock.minutes+720.0)/1440.0)


## Räume einer Etage: Rechteck im Haus, Nutzung und ob nachts Licht brennt.
func _floor_key(site: Node3D, level: int) -> String:
	# Schalter, zerschossene Lampen und Stromausfall ändern den Schlüssel, dann wird neu gerechnet.
	return "%s|%s" % [_plan_key(site,level),world.power.revision(site) if world.power else ""]


func _plan_key(site: Node3D, level: int) -> String:
	return "%s/%d/%d/%d/%d" % [site.name,level,site.room_generation(),_night_index(),site.plan_revision]


func floor_known(site: Node3D, level: int) -> bool:
	return _rooms.has(_floor_key(site,level))


## Häuser mit Zimmern, die nachts dunkel oder erleuchtet sein können.
func has_rooms(site: Node3D) -> bool:
	return site.get("ground_height")!=null and site.ground_height>0.0 and site.get("footprint")!=null \
		and site.get_meta("kind","") not in ALWAYS_LIT and not site.get_meta("underground_bar",false)


func is_shop(site: Node3D) -> bool:
	return has_rooms(site) and site.get_meta("kind","") in SHOPS


## Häuser der Altstadt (row_house.gd): Was kein Zimmer bedeckt, ist der Treppenschacht.
func _open_shafts(rooms: Array, half: Vector2) -> Array:
	var xs := [-half.x,half.x]
	var ys := [-half.y,half.y]
	for room in rooms:
		xs.append_array([room.rect.position.x,room.rect.end.x])
		ys.append_array([room.rect.position.y,room.rect.end.y])
	xs.sort()
	ys.sort()
	var found := []
	for i in xs.size()-1:
		for k in ys.size()-1:
			var cell := Rect2(xs[i],ys[k],xs[i+1]-xs[i],ys[k+1]-ys[k])
			if cell.size.x<0.02 or cell.size.y<0.02 or rooms.any(func(room): return room.rect.has_point(cell.get_center())):
				continue
			if not found.is_empty() and is_equal_approx(found.back().rect.position.x,cell.position.x) and absf(found.back().rect.end.y-cell.position.y)<0.03:
				found.back().rect = found.back().rect.merge(cell)
			else:
				found.append({"rect":cell,"use":"stairs","side":1.0})
	return found


func _floor_rooms(site: Node3D, level: int) -> Array:
	var key := _floor_key(site,level)
	if _rooms.has(key):
		return _rooms[key]
	if _rooms.size()>1600:
		_rooms.clear()
	var result := []
	var half: Vector2 = site.footprint*0.5
	var plan: Dictionary = site.generated_floor(level)
	if not plan.is_empty():
		# Ein Treppenhaus ist ein Raum: Der Grundriss kennt nur die Podeste, Treppe und Platz darunter fehlen.
		var shafts := {}
		for spec in plan.rooms:
			if spec.use!="stairs":
				result.append({"rect":spec.rect,"use":spec.use})
				continue
			var side := "%d" % roundi(spec.rect.position.x*10.0)
			shafts[side] = (shafts[side] as Rect2).merge(spec.rect) if shafts.has(side) else spec.rect
		for side in shafts:
			result.append({"rect":shafts[side],"use":"stairs","side":1.0 if site.has_meta("row") else signf(shafts[side].get_center().x)})
		if site.has_meta("row") and site.open_floor(level):
			result = result.filter(func(room): return room.use!="stairs")
			for room in result:
				room.rect = site.over_stairs(room.rect)
		elif site.has_meta("row"):
			result.append_array(_open_shafts(result,half))
	elif level>0 and not site._plan.is_empty() and level<site._plan.floors.size():
		var wall: float = site._hall_partition()
		for spec in site._plan.floors[level]:
			result.append({"rect":Rect2(-half.x,spec.span.x,wall+half.x,spec.span.y-spec.span.x),"use":spec.use})
		result.append({"rect":Rect2(wall,-half.y,half.x-wall,half.y*2.0),"use":"stairs","side":1.0})
	else:
		result.append({"rect":Rect2(-half,half*2.0),"use":"shop"})
	var owned: bool = site.player_owned_layout or site.get_meta("private_property",false)
	for index in result.size():
		var room: Dictionary = result[index]
		# Treppenhaus: auf allen Etagen gleich hell, sonst gäbe es mitten auf der Treppe eine schwarze Kante.
		room.key = "%s/stairs%d" % [_plan_key(site,0),int(room.side)] if room.has("side") else "%s/%d" % [_plan_key(site,level),index]
		room.stable = "%s/%d/stairs%d" % [site.name,site.room_generation(),int(room.side)] if room.has("side") else "%s/%d/%d/%d" % [site.name,site.room_generation(),level,index]
		room.usual = owned or (level==0 and is_shop(site)) or absi(hash("%s/%d" % [room.key,site.layout_seed()]))%100<int(LIT_CHANCE.get(room.use,30))
		room.lit = world.power.lit(site,level,room,room.usual) if world.power else room.usual
		if level==0 and room.use=="stairs" and not room.lit and site.has_meta("row") and site.storeys>0 and site.open_floor(1):
			# Von oben fällt das Licht bis auf die unterste Stufe.
			room.lit = _floor_rooms(site,1).any(func(above): return above.lit)
	_rooms[key] = result
	return result


## Das Haus mit Zimmern, in dem der Punkt liegt, sonst null. Dächer, Balkone und Tiefgaragen zählen nicht.
func house_at(at: Vector3) -> Node3D:
	var site: Node3D = world.city.nearest_building(at,1.0)
	if not site or site.get("ground_height")==null or site.ground_height<=0.0 or site.get_meta("kind","") in ALWAYS_LIT or site.get_meta("underground_bar",false):
		return null
	var height: float = site.to_local(at).y
	var top: float = site.ground_height if site.storeys<=0 else site.floor_height(site.storeys)+site.STOREY
	return site if height>-0.4 and height<top and site.inside_footprint(at,0.1) else null


func room_at(site: Node3D, at: Vector3) -> Dictionary:
	var local: Vector3 = site.to_local(at)
	var point := Vector2(local.x,local.z)
	var best := {}
	var nearest := INF
	for room: Dictionary in _floor_rooms(site,site.floor_for(at)):
		var rect: Rect2 = room.rect
		var gap := point.distance_squared_to(point.clamp(rect.position,rect.end))
		if gap<nearest:
			nearest = gap
			best = room
	return best


func dark_at(at: Vector3) -> bool:
	if night_weight<0.6:
		return false
	var site := house_at(at)
	return site!=null and not room_at(site,at).get("lit",true)


# ---------------------------------------------------------------- Wer sieht wen

## Steht der Spieler im Dunkeln, ohne selbst zu leuchten?
func hidden(peer: int) -> bool:
	return _dark.get(peer,false)


func officer_forgets(actor: Node3D) -> bool:
	return absi(hash(String(actor.name)+"/lampe"))%100<FORGETFUL_OFFICERS


func driver_forgets(car: Node3D) -> bool:
	return absi(hash(String(car.name)+"/licht"))%100<FORGETFUL_DRIVERS


## Polizei, SWAT, Militär, Mafia und Wachleute tragen nachts eine Lampe; manche vergessen sie.
func torch_on(actor: Node3D) -> bool:
	if night_weight<0.6 or actor.health<=0 or not (actor.uniform or actor is BankGuard):
		return false
	return not officer_forgets(actor)


## Manche Bewohner leuchten sich in dunklen Zimmern mit dem Handy den Weg.
func phone_light(actor: Node3D) -> bool:
	if night_weight<0.6 or actor.health<=0 or actor.uniform or actor.armed or actor.resting or not actor.response_uniform.is_empty():
		return false
	return absi(hash("%s/handy/%d" % [actor.name,_night_index()]))%100<PHONE_USERS and dark_at(actor.global_position+Vector3.UP*0.8)


func has_light(observer: Node3D) -> bool:
	if observer.is_in_group("county_vehicle"):
		return observer.headlights_on
	if observer.get("phone_lamp"):
		return true
	if is_instance_valid(observer.get("seated_car")) and observer.seated_car.is_in_group("county_vehicle"):
		return observer.seated_car.headlights_on
	return torch_on(observer)


## Höchste Entfernung, aus der dieser Beobachter den Spieler erkennen kann.
func sight_limit(observer: Node3D, peer: int) -> float:
	if world.hideout.hides(peer):
		return 0.0
	return DARK_REACH if hidden(peer) and not has_light(observer) else INF


## Länge des gezeichneten Sichtkegels.
func cone_reach(observer: Node3D, reach: float) -> float:
	if night_weight<0.6 or reach<=0.0 or has_light(observer):
		return reach
	if dark_at(observer.global_position+Vector3.UP*0.5):
		return minf(reach,DARK_REACH)
	return reach*MOONLIT_SHARE if observer.is_in_group("county_vehicle") or observer.uniform else reach


# ---------------------------------------------------------------- Bild für Bild

func _process(delta: float) -> void:
	if not world or not world.in_game:
		return
	var view := get_viewport().get_camera_3d()
	if not view:
		return
	night_weight = clock.darkness
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.22
		_survey(view)
	_blend_ambient(view,delta)
	# Leere Listen: einmal ausschalten, danach (den ganzen Tag über) keine Arbeit.
	if not _bearers.is_empty() or _beams.multimesh.visible_instance_count>0:
		_place_torches(view)
	_place_own()
	if _own_lit or not _lit_cars.is_empty() or not _bearers.is_empty() or not _phone_users.is_empty() or _phones_on or _volumes.cone_count()>0:
		_place_cones()
	_volumes.tick(view,night_weight,_home if is_instance_valid(_home) else null,delta)
	_shop_lights.tick(view,night_weight,delta)


func _survey(view: Camera3D) -> void:
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		_dark[peer] = player.health>0 and player.car_pose<0.03 and not player.lamp_lit() and dark_at(player.global_position)
	var local: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local and local.hud:
		local.hud.set_hidden_in_dark(hidden(multiplayer.get_unique_id()))
	if clock.night!=_was_night:
		_was_night = clock.night
		if multiplayer.is_server():
			for car in get_tree().get_nodes_in_group("county_vehicle"):
				if car.driver_id!=0 and car.engine_on and car.headlights_on!=clock.night:
					car.headlights_on = clock.night
					car._refresh_dashboard()
					car._publish_state()
	_roofed = _under_roof(view.global_position)
	_home = house_at(view.global_position)
	_lit_cars.clear()
	_bearers.clear()
	_phone_users.clear()
	if night_weight<0.3:
		return
	var eye := view.global_position
	var cars := []
	for car: Node3D in get_tree().get_nodes_in_group("county_vehicle"):
		if car.traffic_mode and car.driver_id==0 and car.headlights_on!=clock.night and (car.has_meta("county_taxi") or car.get_parent()==world.population.road_traffic):
			car.headlights_on = clock.night
			car._refresh_dashboard()
		if car.headlights_on and not car.wrecked and car.visible:
			var gap := eye.distance_squared_to(car.global_position)
			if gap<170.0*170.0:
				cars.append([-1.0 if local and car==local.vehicle and car.has_occupant(multiplayer.get_unique_id()) else gap,car])
	cars.sort_custom(func(a,b): return a[0]<b[0])
	for entry in cars.slice(0,MAX_CARS):
		_lit_cars.append(entry[1])
	var bearers := []
	for player in world.players.get_children():
		if player.phone_lit():
			_phone_users.append(player)
		elif player!=local and player.lamp_lit():
			bearers.append([eye.distance_squared_to(player.global_position)*0.25,player])
	for actor: Node3D in get_tree().get_nodes_in_group("county_actor"):
		if actor.get_parent()!=world.population:
			continue
		var gap := eye.distance_squared_to(actor.global_position)
		var lit: bool = gap<75.0*75.0 and actor.visible and not is_instance_valid(actor.seated_car) and torch_on(actor)
		actor.torch_lit = lit
		if actor.get("phone_lamp")!=null:
			actor.phone_lamp = not lit and gap<55.0*55.0 and actor.visible and phone_light(actor)
			if actor.phone_lamp:
				_phone_users.append(actor)
		if lit:
			bearers.append([gap,actor])
	bearers.sort_custom(func(a,b): return a[0]<b[0])
	for entry in bearers.slice(0,MAX_BEAMS):
		_bearers.append(entry[1])


## In Stadthäusern immer; sonst (Zentralamt, Brücken) nur, wenn gerade keine Schatten berechnet werden.
func _under_roof(at: Vector3) -> bool:
	if not clock.moonlit:
		return false
	var site: Node3D = world.city.nearest_building(at,1.0)
	if site and site.inside_footprint(at,0.0) and site.get("ground_height")!=null and site.ground_height>0.0:
		var top: float = site.ground_height if site.storeys<=0 else site.floor_height(site.storeys)+site.STOREY
		return site.to_local(at).y<top
	if clock.sunlight.shadow_enabled:
		return false
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3.UP*30.0,1)).is_empty()


func _blend_ambient(view: Camera3D, delta: float) -> void:
	if not is_equal_approx(clock.atmosphere.ambient_light_energy,clock.outdoor_ambient):
		clock.atmosphere.ambient_light_energy = clock.outdoor_ambient
	if clock.moonlit:
		_shelter = move_toward(_shelter,float(_roofed),delta*2.2)
		var share := 1.0-0.998*_shelter
		if share!=clock.sheltered_moon:
			clock.sunlight.light_energy *= share/clock.sheltered_moon
			clock.sheltered_moon = share
			clock.sunlight.shadow_enabled = clock.sunlight.light_energy>0.08 and not clock.crowded_combat
	_light_hands(view,delta)


## Licht für Hände und Waffe: dieselbe Sonne, derselbe Mond und dieselben Lampen wie in der Welt. Ein
## Strahl und eine winzige Abfrage alle 0,12 s; dazwischen wird nur weich übergeblendet.
func _light_hands(view: Camera3D, delta: float) -> void:
	var local: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not local or not local.gear or local.third_person:
		return
	var at := view.global_position
	var sun: DirectionalLight3D = clock.sunlight
	_hand_tick -= delta
	if _hand_tick<=0.0:
		_hand_tick = 0.12
		_hand_sunlit = 0.0
		if sun.light_energy>0.01:
			var ray := PhysicsRayQueryParameters3D.create(at,at+sun.global_basis.z*160.0,1,[local.get_rid()])
			_hand_sunlit = float(get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
		_gather_lamps(at,RenderingServer.instances_cull_aabb(AABB(at-Vector3.ONE*0.05,Vector3.ONE*0.1),get_world_3d().scenario))
	var blend := 1.0-exp(-9.0*delta)
	_hand_sun = lerpf(_hand_sun,_hand_sunlit,blend)
	_hand_lamp = _hand_lamp.lerp(_hand_lamp_goal,blend)
	_hand_tint = _hand_tint.lerp(_hand_tint_goal,blend)
	var air: Environment = view.environment if view.environment else clock.atmosphere
	# Die Bühne ist kleiner und heller als die Welt, darum die Faktoren (helle Haut soll in der Sonne nicht ausbrennen).
	var ambient := air.ambient_light_energy*1.30
	# Im Haus zählt der Raum: Licht an oder fast nichts.
	var room_share := 1.0
	var tint := air.ambient_light_color
	if _home and not view.environment:
		var lit: bool = room_at(_home,at).get("lit",true)
		room_share = lerpf(1.0,1.7 if lit else 0.05,night_weight)
		if lit:
			tint = tint.lerp(Color("#ffe6c4"),0.75*night_weight)
	_hand_room = lerpf(_hand_room,room_share,blend)
	ambient *= _hand_room
	if local.lamp_lit():
		# Was die eigene Lampe anstrahlt, wirft etwas Licht zurück.
		ambient += (0.26 if local.phone_lit() else 0.12)*night_weight
	var into := view.global_basis.orthonormalized().inverse()
	var strength := _hand_lamp.length()
	local.gear.rig.set_light(tint,ambient,into*sun.global_basis.z,sun.light_color,sun.light_energy*0.92*_hand_sun,
		into*(_hand_lamp/strength) if strength>0.001 else Vector3.UP,_hand_tint,minf(strength,1.6)*0.92)


## Alle Lampen, deren Reichweite die Kamera erfasst. Die Engine sucht sie über ihren eigenen Raumindex;
## es muss also keine Liste aller Lampen der Stadt geführt werden.
func _gather_lamps(at: Vector3, nearby: PackedInt64Array) -> void:
	var sum := Vector3.ZERO
	var tint := Vector3.ZERO
	var total := 0.0
	for id in nearby:
		var lamp := instance_from_id(id) as Light3D
		if not lamp or lamp is DirectionalLight3D or lamp==_own or not lamp.is_visible_in_tree() or lamp.light_negative:
			continue
		var toward := lamp.global_position-at
		var gap := maxf(toward.length(),0.35)
		var spot := lamp as SpotLight3D
		var reach: float = spot.spot_range if spot else (lamp as OmniLight3D).omni_range
		var share := pow(maxf(1.0-pow(gap/reach,4.0),0.0),2.0)*pow(gap,-(spot.spot_attenuation if spot else (lamp as OmniLight3D).omni_attenuation))
		if spot:
			var edge := cos(deg_to_rad(spot.spot_angle))
			var facing := maxf((-toward/gap).dot(-spot.global_basis.z.normalized()),edge)
			share *= 1.0-pow(maxf((1.0-facing)/(1.0-edge),0.0001),spot.spot_angle_attenuation)
		if lamp.distance_fade_enabled:
			share *= 1.0-smoothstep(lamp.distance_fade_begin,lamp.distance_fade_begin+maxf(lamp.distance_fade_length,0.01),gap)
		share *= lamp.light_energy
		sum += toward/gap*share
		tint += Vector3(lamp.light_color.r,lamp.light_color.g,lamp.light_color.b)*share
		total += share
	# Lampen von allen Seiten heben sich in der Richtung auf, nicht in der Helligkeit.
	_hand_lamp_goal = (sum.normalized() if sum.length()>0.001 else Vector3.UP)*total
	if total>0.0:
		_hand_tint_goal = Color(tint.x/total,tint.y/total,tint.z/total)


## Alle Lichtkegel im Freien: Autos, Taschenlampen der Polizei und die eigene.
func _place_cones() -> void:
	var poses: Array[Transform3D] = []
	var shapes: Array[Color] = []
	if not _lit_cars.is_empty():
		_car_probe = (_car_probe+1)%_lit_cars.size()
	for i in _lit_cars.size():
		var car: Variant = _lit_cars[i]
		if not _present(car):
			continue
		var pose: Transform3D = (car.global_transform as Transform3D).orthonormalized()*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-3.2)),Vector3(0,0.74,-1.95))
		var id: int = car.get_instance_id()
		if i==_car_probe or not _car_reach.has(id):
			# Kein Schatten, aber an der ersten Wand ist Schluss.
			var ray := PhysicsRayQueryParameters3D.create(pose.origin,pose.origin-car.global_basis.z*35.0,1,[car.get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			_car_reach[id] = 35.0 if hit.is_empty() else maxf(4.0,pose.origin.distance_to(hit.position)+1.2)
			if _car_reach.size()>200:
				_car_reach.clear()
				_car_reach[id] = 35.0
		poses.append(pose)
		shapes.append(Color(_car_reach[id],0.62,cos(deg_to_rad(31.0)),cos(deg_to_rad(7.0))))
	for i in mini(TORCHES,_bearers.size()):
		if _present(_bearers[i]) and not _phone_only(_bearers[i]):
			_add_torch(_bearer_pose(_bearers[i]),_torch_reach[i],21.0,TORCH_POWER[i]*(1.0-0.55*_glare(_bearer_pose(_bearers[i]))),poses,shapes)
	var places: Array[Vector3] = []
	for user in _phone_users:
		if _present(user) and (user.phone_lit() if user.has_method("phone_lit") else user.phone_lamp) and places.size()<PHONES:
			# Spieler haben ihren Ursprung in der Körpermitte, Bewohner an den Füßen.
			places.append(user.global_position+Vector3.UP*(0.25 if user.has_method("phone_lit") else 1.15))
	_phones_on = not places.is_empty()
	var taken: Array[bool] = _volumes.set_phones(places,PHONE_REACH)
	for i in places.size():
		if not taken[i]:
			poses.append(Transform3D(Basis.IDENTITY,places[i]))
			shapes.append(Color(PHONE_REACH if house_at(places[i])==null else 3.5,-0.50,-2.0,0.0))
	if _own_lit and _own_outside:
		_add_torch(_own.global_transform,_own.spot_range,_own.spot_angle,2.3,poses,shapes)
	_volumes.set_cones(poses,shapes,night_weight)


static func _phone_only(bearer: Node3D) -> bool:
	return bearer.has_method("phone_lit") and bearer.phone_lit()


func _add_torch(pose: Transform3D, reach: float, angle: float, power: float, poses: Array[Transform3D], shapes: Array[Color]) -> void:
	var edge := cos(deg_to_rad(angle))
	poses.append(pose.orthonormalized())
	shapes.append(Color(reach,-power,edge,lerpf(edge,1.0,0.7)))


static func _present(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_inside_tree()


func _bearer_pose(bearer: Node3D) -> Transform3D:
	if bearer.has_method("lamp_lit"):
		var look: Vector3 = bearer.view_direction()
		return Transform3D(Basis.looking_at(look if absf(look.y)<0.98 else Vector3.FORWARD),bearer.tracer_eye_origin()-Vector3.UP*0.16+look*0.45)
	return Transform3D(bearer.global_basis.orthonormalized()*Basis(Vector3.RIGHT,-0.20),bearer.global_position+bearer.global_basis*Vector3(0.10,1.26,-0.42))


## 0 = der Strahl geht an der Kamera vorbei, 1 = er zeigt genau hinein.
func _glare(pose: Transform3D) -> float:
	var view := get_viewport().get_camera_3d()
	if not view:
		return 0.0
	return smoothstep(0.55,0.93,(-pose.basis.z).normalized().dot(pose.origin.direction_to(view.global_position)))


func _place_torches(view: Camera3D) -> void:
	var batch := _beams.multimesh
	batch.visible_instance_count = _bearers.size()
	_probe = (_probe+1)%TORCHES
	for i in _bearers.size():
		var bearer: Variant = _bearers[i]
		var pose: Transform3D = _bearer_pose(bearer) if _present(bearer) else Transform3D(Basis.from_scale(Vector3.ONE*0.001),Vector3.DOWN*500.0)
		if i<TORCHES:
			if i==_probe and _present(bearer):
				# Statt eines Schattens: Der Strahl hört an der ersten Wand auf.
				var ahead := pose.origin-pose.basis.z*TORCH_REACH
				var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pose.origin,ahead,1))
				_torch_reach[i] = TORCH_REACH if hit.is_empty() else maxf(1.5,pose.origin.distance_to(hit.position)+0.9)
			# Den sichtbaren Strahl nicht durch die Wand zeichnen.
			pose.basis = pose.basis*Basis.from_scale(Vector3.ONE*clampf((_torch_reach[i]-0.9)/7.0,0.12,1.0))
		batch.set_instance_transform(i,pose)
		# Wer direkt in den Strahl schaut, sieht ihn kaum: Sonst liegt er als weißer Schleier über dem Bild.
		batch.set_instance_color(i,Color(1,1,1,(1.0-0.84*_glare(pose))/(1.0+i*0.35)))


func _place_own() -> void:
	var local: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	_own_lit = local!=null and local.lamp_lit() and not local.phone_lit()
	if not _own_lit:
		_own.hide()
		return
	_own_outside = night_weight>0.3 and (not _roofed or house_at(local.global_position)!=null)
	_own.visible = not _own_outside
	var look: Vector3 = local.view_direction()
	var frame := Basis.looking_at(look if absf(look.y)<0.98 else (look+Vector3.FORWARD*0.05).normalized())
	_own.global_transform = Transform3D(frame,local.tracer_eye_origin()+frame*(Vector3(0.12,-0.10,-0.50) if local.third_person else Vector3(0.12,-0.10,0.0)))
