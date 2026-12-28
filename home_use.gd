extends Node3D
## Was man mit den eigenen Möbeln machen kann: aufbauen (assembly_game.gd), Sachen lagern, auf Tische legen, Waffen
## ausstellen, kochen, waschen, fernsehen. Sitzen, Schlafen, Duschen: resting.gd. Licht: county_power.gd.
## Der Host entscheidet, der Stand hängt am Möbel im Spielstand (property_owners[Haus].furniture[…]).

const Props := preload("res://prop_mesh.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Items := preload("res://item_models.gd")
const Weapons := preload("res://weapon_models.gd")
const Game := preload("res://assembly_game.gd")
const Box := preload("res://home_box.gd")
const Sounds := preload("res://field_audio.gd")
const Traffic := preload("res://county_road_traffic.gd")
const Pictures := preload("res://item_pictures.gd")
const REACH := 2.6
## Breite, Höhe, Überschrift
const STORES := {"wardrobe":[6,4,"Kleiderschrank"],"dresser":[6,2,"Kommode"],"cupboard":[6,4,"Vorratsschrank"],"nightstand":[3,2,"Nachttisch"],
	"tv_stand":[4,2,"TV-Bank"],"filing":[4,3,"Aktenschrank"],"shoe_rack":[4,2,"Schuhregal"],"lockers":[5,4,"Spind"],"safe":[5,4,"Tresor"],
	"fridge":[5,4,"Kühlschrank"],"rug":[3,2,"Versteck unter dem Teppich"],"planter":[2,2,"Versteck im Blumentopf"]}
## Freie Ablage obendrauf
const TOPS := ["table","coffee_table","side_table","desk","counter"]
## Feste Plätze: [Stellen, nur Waffen]
const RACKS := {"weapon_rack":[[Vector3(0,0.42,-0.05),Vector3(0,0.80,-0.05),Vector3(0,1.18,-0.05),Vector3(0,1.56,-0.05)],true],
	"weapon_wall":[[Vector3(0,0.20,-0.07),Vector3(0,0.58,-0.07),Vector3(0,0.96,-0.07)],true],
	"display":[[Vector3(-0.22,0.18,0),Vector3(0.22,0.18,0),Vector3(-0.22,0.70,0),Vector3(0.22,0.70,0),Vector3(-0.22,1.21,0),Vector3(0.22,1.21,0)],false],
	"shelf":[[Vector3(-0.22,0.18,0),Vector3(0.22,0.18,0),Vector3(-0.22,0.67,0),Vector3(0.22,0.67,0),Vector3(-0.22,1.17,0),Vector3(0.22,1.17,0)],false]}
const MOST := 10
## Dauer, Text, Meldung am Ende
const CHORES := {"oven":[7.0,"Kochen","Spiegelei mit Speck. Nur leicht verkohlt."],"dishwasher":[12.0,"Spülmaschine starten","Geschirr sauber. Das Messer auch."],
	"washing_machine":[16.0,"Kleidung waschen","Blut raus, Weichspüler rein."],"dryer":[14.0,"Kleidung trocknen","Kuschelwarm aus dem Trockner."],
	"basin":[2.5,"Hände waschen","Hände sauber."],"kitchen_sink":[2.5,"Hände waschen","Hände sauber."],"toilet":[5.0,"Benutzen","Erleichtert."]}
## Sender im Radio (tools/music/make_radio.py); 0 ist aus.
const STATIONS := [["aus",""],["Regen am Fenster","radio_regenfenster"],["Mitternachtskaffee","radio_mitternachtskaffee"],["Morgensonne","radio_morgensonne"]]
const REST := {"oven":90.0,"toilet":60.0,"dryer":60.0}

var world: Node3D
var _boxes := {}
var _aim := {}
## Möbel im eigenen Haus, auf das man gerade schaut: {key, id, label}. Kann man versetzen.
var movable := {}
var _wait := 0.0
var _tick := 0.0
var _game: Control
var _layer := CanvasLayer.new()
var _busy := {}
var _last := {}
var _time := 0.0
static var _screen: ShaderMaterial


func setup(host: Node3D) -> void:
	world = host
	name = "HomeUse"
	_layer.layer = 9
	add_child(_layer)


func reset_session() -> void:
	close_game()
	for box in _boxes.values():
		box.queue_free()
	_boxes.clear()
	_aim = {}
	_busy = {}
	_last = {}


## Lagerplätze müssen auf allen Rechnern unter demselben Namen da sein, auch wenn das Haus weit weg ist.
func refresh() -> void:
	var wanted := {}
	for key: String in world.property_owners:
		for entry: Dictionary in world.property_owners[key].get("furniture",[]):
			if not STORES.has(entry.item) or not entry.has("id") or entry.get("raw",false):
				continue
			var name_of := "Box_%d" % int(entry.id)
			wanted[name_of] = true
			if not _boxes.has(name_of):
				var box := Box.new()
				box.name = name_of
				add_child(box)
				box.setup(world,key,entry,STORES[entry.item])
				_boxes[name_of] = box
	for name_of in _boxes.keys():
		if not wanted.has(name_of):
			_boxes[name_of].queue_free()
			_boxes.erase(name_of)


func find_entry(key: String, id: int) -> Dictionary:
	for entry: Dictionary in world.property_owners.get(key,{}).get("furniture",[]):
		if int(entry.get("id",0))==id:
			return entry
	return {}


# ---------------------------------------------------------------- Ansehen und Benutzen

func prompt(player: CharacterBody3D) -> String:
	_wait -= get_physics_process_delta_time()
	if _wait<=0.0:
		_wait = 0.12
		movable = {}
		_aim = {} if is_instance_valid(_game) or player.gear.busy() or player.gear._focus!=&"" or world.furniture.placing() or world.resting.busy(multiplayer.get_unique_id()) else _find(player)
	return str(_aim.get("text",""))


func _find(player: CharacterBody3D) -> Dictionary:
	movable = {}
	var eye: Vector3 = player.camera.global_position
	var way: Vector3 = -player.camera.global_basis.z
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+way*REACH,1,[player.get_rid()]))
	if hit.is_empty() or not hit.collider is Node3D or not hit.collider.has_meta("furniture_id"):
		return {}
	var prop: Node3D = hit.collider
	var item := str(prop.get_meta("furniture_item"))
	var key := str(prop.get_meta("furniture_key",""))
	var entry := find_entry(key,int(prop.get_meta("furniture_id")))
	if entry.is_empty():
		return {}
	var aim := {"key":key,"id":int(entry.id),"item":item,"at":prop.to_local(hit.position),"prop":prop}
	var label := str(world.furniture.STOCK[item][0])
	if world.furniture.home_for(multiplayer.get_unique_id())==key:
		movable = {"key":key,"id":int(entry.id),"label":label}
	if entry.get("raw",false):
		aim.act = "build"
		aim.text = "%s aufbauen" % label
	elif STORES.has(item):
		aim.act = "store"
		aim.text = "%s öffnen" % STORES[item][2] if item not in ["rug","planter"] else "%s nachsehen" % ("Unter dem Teppich" if item=="rug" else "Im Blumentopf")
	elif CHORES.has(item):
		if _busy.has(aim.id):
			aim.act = "none"
			aim.text = "%s läuft …" % label
		else:
			aim.act = "chore"
			aim.text = CHORES[item][1]
	elif item=="tv":
		aim.act = "tv"
		aim.text = "Fernseher aus" if entry.get("on",false) else "Fernseher an"
	elif item=="radio":
		aim.act = "radio"
		var next := posmod(int(entry.get("tune",0))+1,STATIONS.size())
		aim.text = "Radio aus" if next==0 else "Radio: %s" % STATIONS[next][0]
	elif item=="computer":
		aim.act = "computer"
		aim.text = "Online einkaufen"
	elif item=="workbench":
		aim.act = "bench"
		aim.text = "Waffe umbauen" if player.gear.equipped else ""
	elif item in TOPS or RACKS.has(item):
		_aim_goods(player,entry,aim)
	return aim if not str(aim.get("text","")).is_empty() else {}


## Tisch oder Ständer: Hat man etwas in der Hand, legt man es ab, sonst nimmt man, worauf man schaut.
func _aim_goods(player: CharacterBody3D, entry: Dictionary, aim: Dictionary) -> void:
	var goods: Array = entry.get("goods",[])
	var eye: Vector3 = player.camera.global_position
	var way: Vector3 = -player.camera.global_basis.z
	var best := -1
	var angle := 0.24
	for i in goods.size():
		var at: Vector3 = (aim.prop as Node3D).to_global(goods[i].at+Vector3.UP*0.08)
		var off: float = way.angle_to(at-eye)
		if off<angle:
			angle = off
			best = i
	var index := _hand(player.gear)
	if index>-2:
		var item: StringName = player.gear.held_item if index==-1 else player.gear.inventory.slots[index].item
		var place := _place(entry,item,aim.at)
		if place.is_finite():
			aim.act = "put"
			aim.index = index
			aim.place = place
			aim.text = "%s %s" % [Catalog.item(item).name,"ausstellen" if RACKS.has(aim.item) else "ablegen"]
			return
	if best>=0:
		aim.act = "take"
		aim.good = best
		aim.text = "%s nehmen" % Catalog.item(goods[best].item).name


## Platz im Inventar, was gerade in der Hand liegt. -1: große Beute auf dem Arm, -2: nichts.
func _hand(gear: Node) -> int:
	if gear.carrying_cargo():
		return -1 if gear.held_item!=&"loot_bag" else -2
	if gear.equipped and gear.weapon_id!=&"":
		for i in gear.inventory.slots.size():
			if gear.inventory.slots[i].item==gear.weapon_id:
				return i
	var held: int = gear.held_slot()
	return held if held>=0 else -2


func _place(entry: Dictionary, item: StringName, near: Vector3) -> Vector3:
	var goods: Array = entry.get("goods",[])
	if RACKS.has(entry.item):
		if RACKS[entry.item][1] and not Catalog.WEAPONS.has(item) and item not in Catalog.Valuables.MELEE or Catalog.Valuables.bulky(item):
			return Vector3.INF
		var best := Vector3.INF
		for spot: Vector3 in RACKS[entry.item][0]:
			if not goods.any(func(good): return good.at.distance_to(spot)<0.05) and (not best.is_finite() or spot.distance_to(near)<best.distance_to(near)):
				best = spot
		return best
	if goods.size()>=MOST:
		return Vector3.INF
	var dims: Vector3 = world.furniture.STOCK[entry.item][2]
	var at := Vector3(clampf(near.x,-dims.x*0.5+0.12,dims.x*0.5-0.12),dims.y,clampf(near.z,-dims.z*0.5+0.12,dims.z*0.5-0.12))
	return at if near.y>dims.y-0.12 and not goods.any(func(good): return good.at.distance_to(at)<0.14) else Vector3.INF


func use(player: CharacterBody3D) -> bool:
	if _aim.is_empty():
		return false
	var aim := _aim
	_aim = {}
	_wait = 0.25
	match str(aim.act):
		"build": _open_game(aim)
		"store":
			var box: Node3D = _boxes.get("Box_%d" % aim.id)
			if box and box.storage.accessible(player):
				world.field_menu.open(player.gear,false,false,box.storage)
				world._show_panel(world.field_menu)
				Sounds.play_effect(self,&"latch",-16.0,1.2)
		"put": _put(player.gear,aim)
		"take": _ask("take",aim.key,aim.id,{"good":aim.good})
		"tv": _ask("tv",aim.key,aim.id,{})
		"radio": _ask("radio",aim.key,aim.id,{})
		"computer":
			world._show_panel(world.phone)
			world.phone._show_store(aim.key)
		"bench":
			if player.gear.open_customization():
				world.field_menu.open(player.gear,true)
				world._show_panel(world.field_menu)
		"chore": _start_chore(player,aim)
	return true


# ---------------------------------------------------------------- Hausarbeit

func _start_chore(player: CharacterBody3D, aim: Dictionary) -> void:
	var item: String = aim.item
	var now := _time
	if now-float(_last.get(item,-999.0))<float(REST.get(item,0.0)):
		player.gear.notice({"oven":"Du bist noch satt.","toilet":"Gerade geht nichts.","dryer":"Alles schon warm."}.get(item,""))
		return
	_last[item] = now
	_busy[aim.id] = {"until":now+float(CHORES[item][0]),"item":item,"prop":aim.prop}
	Sounds.play_effect(self,&"heist_plug" if item in ["oven","dishwasher","washing_machine","dryer"] else &"cloth",-10.0)
	if item in ["basin","kitchen_sink"]:
		_clean_up(player,true)


func _clean_up(player: CharacterBody3D, _hands: bool) -> void:
	world.resting._bleed(player.model,0.0)


func _finish_chore(job: Dictionary) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player or player.health<=0:
		return
	player.gear.notice(CHORES[job.item][2])
	var bonus: int = {"oven":45,"toilet":5,"dryer":10}.get(job.item,0)
	if bonus>0 and player.health<100:
		player.gain_overhealth(bonus,100)
	if job.item=="washing_machine":
		_clean_up(player,false)
	Sounds.play_effect(self,&"heist_keypad_ok" if job.item in ["oven","dishwasher","washing_machine","dryer"] else &"cloth",-10.0)


func _process(delta: float) -> void:
	if not world or not world.in_game:
		return
	_time += delta
	var now := _time
	for id in _busy.keys():
		var job: Dictionary = _busy[id]
		var prop: Variant = job.prop
		if is_instance_valid(prop) and job.item in ["washing_machine","dryer","dishwasher"] and prop.get_child_count()>0:
			prop.get_child(0).position = Vector3(sin(now*61.0),0,cos(now*53.0))*0.004
		if now>=job.until:
			_busy.erase(id)
			if is_instance_valid(prop) and prop.get_child_count()>0:
				prop.get_child(0).position = Vector3.ZERO
			_finish_chore(job)
	if is_instance_valid(_game):
		var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
		if not player or player.health<=0 or player.global_position.distance_to(_game.get_meta("at"))>4.5:
			close_game()
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.3
		refresh()
		for prop: Node3D in get_tree().get_nodes_in_group("home_furniture"):
			_dress(prop)


# ---------------------------------------------------------------- Anfragen an den Host

func _ask(what: String, key: String, id: int, data: Dictionary) -> void:
	if multiplayer.is_server():
		_do(multiplayer.get_unique_id(),what,key,id,data)
	else:
		_request.rpc_id(1,what,key,id,data)


@rpc("any_peer","call_remote","reliable")
func _request(what: String, key: String, id: int, data: Dictionary) -> void:
	if multiplayer.is_server():
		_do(multiplayer.get_remote_sender_id(),what,key,id,data)


func _do(peer: int, what: String, key: String, id: int, data: Dictionary) -> void:
	var entry := find_entry(key,id)
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if entry.is_empty() or not player or player.health<=0 or player.global_position.distance_to(entry.at)>5.0:
		if what=="put" and player and data.get("item") is StringName:
			world.field_site.spawn_collectible(data.item,clampi(int(data.get("quantity",1)),1,512),{},player.global_position)
		return
	match what:
		"built":
			if not entry.get("raw",false):
				return
			entry.erase("raw")
			var owner: Dictionary = world.property_owners[key]
			var skill: Dictionary = owner.get("skill",{})
			skill[entry.item] = int(skill.get(entry.item,0))+1
			owner.skill = skill
			if entry.item in ["floor_lamp","ceiling_lamp"] and world.power.missing_switch(world.city.get_node(NodePath(key)),entry.at):
				world.traffic_stops._tell(peer,"Die Lampe braucht noch einen Lichtschalter in diesem Zimmer.")
		"tv":
			entry.on = not entry.get("on",false)
		"radio":
			entry.tune = posmod(int(entry.get("tune",0))+1,STATIONS.size())
		"put":
			var item: Variant = data.get("item")
			var quantity := clampi(int(data.get("quantity",1)),1,512)
			var state: Dictionary = data.get("state",{}) if data.get("state") is Dictionary else {}
			var at: Variant = data.get("at")
			if not item is StringName or Catalog.item(item).is_empty() or not at is Vector3:
				return
			state = world.field_site._pickup_weapon_state(item,state)
			var place := _place(entry,item,at)
			if not place.is_finite():
				world.field_site.spawn_collectible(item,quantity,state,player.global_position)
				return
			var goods: Array = entry.get("goods",[])
			goods.append({"item":item,"quantity":quantity,"state":state,"at":place,"yaw":clampf(float(data.get("yaw",0.0)),-TAU,TAU)})
			entry.goods = goods
			entry.version = int(entry.get("version",0))+1
		"take":
			var goods: Array = entry.get("goods",[])
			var index := int(data.get("good",-1))
			if index<0 or index>=goods.size():
				return
			var good: Dictionary = goods[index]
			goods.remove_at(index)
			entry.version = int(entry.get("version",0))+1
			if peer==multiplayer.get_unique_id():
				_given(good)
			else:
				_given.rpc_id(peer,good)
	world.furniture._sync()


@rpc("authority","call_remote","reliable")
func _given(good: Dictionary) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player:
		return
	var kept: int = player.gear.receive_stack(good.item,good.quantity,good.state)
	if kept<good.quantity:
		world.field_site.drop_item(player,good.item,good.quantity-kept,good.state)


func _put(gear: Node, aim: Dictionary) -> void:
	var data := {"at":aim.place,"yaw":wrapf(gear.player.rotation.y-(aim.prop as Node3D).global_rotation.y,-PI,PI) if aim.item in TOPS else 0.0}
	if int(aim.index)==-1:
		data.item = gear.held_item
		data.state = gear.carried_state()
		gear._set_carried_item(&"")
		gear._refresh()
	else:
		var index := _hand(gear)
		if index<0:
			return
		var slot: Dictionary = gear.inventory.slots[index]
		data.item = StringName(slot.item)
		data.quantity = slot.quantity
		data.state = gear.transfer_state(slot)
		if gear.held_item==slot.item:
			gear._set_carried_item(&"")
		gear.remove_for_transfer(index)
	Sounds.play_effect(self,&"cloth",-10.0)
	_ask("put",aim.key,aim.id,data)


# ---------------------------------------------------------------- Aussehen

## Ausgestellte Sachen, laufender Fernseher. prop trägt die Möbelnummer.
func _dress(prop: Node3D) -> void:
	var entry := find_entry(str(prop.get_meta("furniture_key","")),int(prop.get_meta("furniture_id",0)))
	if entry.is_empty() or entry.get("raw",false):
		return
	if entry.item=="tv":
		var on: bool = entry.get("on",false)
		if on!=prop.get_meta("on",false):
			prop.set_meta("on",on)
			_switch_tv(prop,on)
	if entry.item=="radio" and int(entry.get("tune",0))!=int(prop.get_meta("tune",0)):
		prop.set_meta("tune",int(entry.get("tune",0)))
		_tune(prop,int(entry.get("tune",0)))
	if int(entry.get("version",0))==int(prop.get_meta("goods_version",0)):
		return
	prop.set_meta("goods_version",int(entry.version))
	var old := prop.get_node_or_null("Goods")
	if old:
		prop.remove_child(old)
		old.queue_free()
	var root := Node3D.new()
	root.name = "Goods"
	prop.add_child(root)
	for good: Dictionary in entry.get("goods",[]):
		_show_good(root,good,RACKS.has(entry.item),entry.item)


func _show_good(root: Node3D, good: Dictionary, shown: bool, on: String) -> void:
	var stand := Node3D.new()
	root.add_child(stand)
	var item: StringName = good.item
	var weapon: bool = Catalog.WEAPONS.has(item)
	if weapon:
		Weapons.build_set(stand,item,good.state.get("paint",{}),good.state.get("parts",{}))
	else:
		Items.build(stand,item)
	var box: AABB = Pictures.measure(stand)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pose := Transform3D.IDENTITY
	var top: float
	if shown and (weapon or item in Catalog.Valuables.MELEE) and on!="display" and on!="shelf":
		# Quer an den Ständer, Lauf nach links.
		pose = Transform3D(Basis(Vector3.UP,PI*0.5),Vector3.ZERO)
		var turned := pose*box
		pose.origin = Vector3(-turned.get_center().x,-turned.position.y,-turned.get_center().z)
		top = turned.size.y
	else:
		if weapon:
			# Auf die Seite legen.
			pose = Transform3D(Basis(Vector3.BACK,PI*0.5),Vector3.ZERO)
		var fit := 1.0
		var flat := pose*box
		if shown:
			pose = Transform3D(Basis(Vector3.UP,PI*0.5) if flat.size.z>0.30 else Basis.IDENTITY,Vector3.ZERO)*(pose if not weapon else Transform3D.IDENTITY)
			flat = pose*box
			fit = minf(1.0,minf(0.42/maxf(flat.size.x,0.01),0.34/maxf(flat.size.y,0.01)))
			pose = Transform3D(Basis.from_scale(Vector3.ONE*fit),Vector3.ZERO)*pose
			flat = pose*box
		pose.origin += Vector3(-flat.get_center().x,-flat.position.y,-flat.get_center().z)
		top = flat.size.y
	for part: MeshInstance3D in stand.find_children("*","MeshInstance3D",true,false):
		if part.is_visible_in_tree() and part.mesh and part.material_override is BaseMaterial3D:
			Traffic._append_colored(tool,part.mesh,0,pose*(stand.global_transform.affine_inverse()*part.global_transform),part.material_override)
	stand.free()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.metallic = 0.2
	skin.roughness = 0.5
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = skin
	mesh.visibility_range_end = 40.0
	root.add_child(mesh)
	mesh.position = good.at
	mesh.rotation.y = float(good.yaw)
	if not shown:
		return
	var rarity := int(Catalog.item(item).get("rarity",1))
	var label := Label3D.new()
	label.text = "%s\n%s" % [Catalog.item(item).name,Catalog.RARITY_NAMES[clampi(rarity-1,0,4)]] if on in ["weapon_rack","weapon_wall"] else str(Catalog.item(item).name)
	label.modulate = Catalog.rarity_color(rarity)
	label.font_size = 30 if on in ["weapon_rack","weapon_wall"] else 22
	label.pixel_size = 0.0014
	label.outline_size = 8
	label.line_spacing = -6.0
	label.width = 900.0
	label.visibility_range_end = 9.0
	label.rotation.y = PI
	label.position = good.at+Vector3(0,top+0.055,-0.06 if on in ["weapon_rack","weapon_wall"] else -0.17)
	root.add_child(label)


## Musik aus dem Radio, leiser mit der Entfernung und durch Wände gedämpft.
func _tune(prop: Node3D, station: int) -> void:
	var speaker := prop.get_node_or_null("Musik") as AudioStreamPlayer3D
	Sounds.play_at(self,&"aim",prop.global_position,8.0,-10.0,1.5)
	if station<=0 or station>=STATIONS.size():
		if speaker:
			speaker.queue_free()
			prop.remove_child(speaker)
		return
	if not speaker:
		speaker = AudioStreamPlayer3D.new()
		speaker.name = "Musik"
		speaker.bus = &"Musik" if AudioServer.get_bus_index(&"Musik")>=0 else &"Master"
		speaker.unit_size = 3.2
		speaker.max_distance = 16.0
		speaker.max_db = 0.0
		speaker.volume_db = -3.0
		speaker.attenuation_filter_cutoff_hz = 4500.0
		speaker.position.y = 0.13
		prop.add_child(speaker)
	var stream := load("res://assets/audio/music/%s.ogg" % STATIONS[station][1]) as AudioStreamOggVorbis
	stream.loop = true
	speaker.stream = stream
	# Alle Rechner hören dieselbe Stelle.
	speaker.play(fposmod(world.clock.seconds(),stream.get_length()))


func _switch_tv(prop: Node3D, on: bool) -> void:
	var old := prop.get_node_or_null("Screen")
	if old:
		old.queue_free()
		prop.remove_child(old)
	if not on:
		return
	if not _screen:
		var code := Shader.new()
		code.code = """shader_type spatial;
render_mode unshaded;
float hash(vec2 p){ return fract(sin(dot(p,vec2(41.3,289.1)))*43758.5); }
void fragment(){
	float scene = floor(TIME*0.35);
	vec3 a = vec3(hash(vec2(scene,1.0)),hash(vec2(scene,2.0)),hash(vec2(scene,3.0)))*0.7+0.15;
	vec3 sky = mix(a,a.bgr,UV.y);
	float hill = 0.55+0.12*sin(UV.x*7.0+scene+TIME*0.6);
	vec3 c = UV.y>hill ? a.gbr*0.45 : sky;
	vec2 man = vec2(fract(TIME*0.12+hash(vec2(scene,7.0))),hill-0.10);
	c = length((UV-man)*vec2(1.7,1.0))<0.075 ? vec3(0.95,0.85,0.7) : c;
	c = abs(UV.x-man.x)<0.035 && UV.y>man.y+0.05 && UV.y<man.y+0.24 ? a.brg : c;
	c *= 0.92+0.08*sin(UV.y*320.0);
	ALBEDO = c*1.15;
}"""
		_screen = ShaderMaterial.new()
		_screen.shader = code
	var dims: Vector3 = world.furniture.STOCK["tv"][2]
	var plane := MeshInstance3D.new()
	plane.name = "Screen"
	plane.mesh = QuadMesh.new()
	plane.mesh.size = Vector2(dims.x*0.94,dims.y*0.70)
	plane.material_override = _screen
	plane.position = Vector3(0,dims.y*0.60,-0.046)
	plane.rotation.y = PI
	prop.add_child(plane)
	Sounds.play_at(self,&"heist_keypad_beep",prop.global_position,8.0,-14.0)


# ---------------------------------------------------------------- Aufbau-Minispiel

func _open_game(aim: Dictionary) -> void:
	close_game()
	_game = Game.new()
	_game.set_meta("at",(aim.prop as Node3D).global_position)
	_layer.add_child(_game)
	_game.setup(world.furniture,aim.item)
	_game.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	_game.position = (get_viewport().get_visible_rect().size-_game.custom_minimum_size)*0.5
	_game.finished.connect(func(success: bool):
		close_game()
		if success:
			_ask("built",aim.key,aim.id,{}))
	_game.open(self)
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_game() -> void:
	if not is_instance_valid(_game):
		return
	_game.queue_free()
	_game = null
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		player.input_enabled = world._active_panel==null
	if world._active_panel==null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func handle(event: InputEvent) -> bool:
	if not is_instance_valid(_game):
		return false
	if event.is_action_pressed("pause_menu"):
		close_game()
		return true
	_game.handle(event)
	return not event is InputEventMouseMotion
