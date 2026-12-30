extends Node3D
## Grundstücke zum Kaufen und Bebauen: wo sie liegen, wem sie gehören, was darauf steht (Spielstand, Netz, Geld) und wer
## Türen, Tore und Aufzüge bewegt. Der Host entscheidet, alle anderen bekommen nur die Änderungen.

const Site := preload("res://plot_site.gd")
const Parts := preload("res://plot_parts.gd")
const Editor := preload("res://plot_editor.gd")
const Kits := preload("res://plot_kits.gd")
const Sounds := preload("res://field_audio.gd")
const APRON := Site.APRON
## Mitte x/z, Höhe, Drehung (Vorderseite zeigt zur Straße), Kantenlänge, Preis.
const PLOTS := [
	{"key":"plot_01","title":"Kleines Eck an der Weststraße","x":-960.2,"z":-157.5,"y":0.02,"yaw":-2.426,"size":44,"price":240000},
	{"key":"plot_02","title":"Sonnenhang","x":1296.2,"z":-788.0,"y":56.17,"yaw":-0.7375,"size":30,"price":120000},
	{"key":"plot_03","title":"Terrasse im Nordosten","x":931.6,"z":-1012.9,"y":51.78,"yaw":0.7664,"size":64,"price":390000},
	{"key":"plot_04","title":"Feld zwischen den Städten","x":-624.1,"z":585.6,"y":0.02,"yaw":2.9835,"size":90,"price":850000},
	{"key":"plot_05","title":"Großes Land im Westen","x":-1793.7,"z":-125.2,"y":76.41,"yaw":-1.8768,"size":120,"price":1300000},
	{"key":"plot_06","title":"Westfeld am Stadtrand","x":-776.3,"z":-434.6,"y":0.42,"yaw":0.9929,"size":90,"price":920000},
	{"key":"plot_07","title":"Bauplatz an der Südstraße","x":-287.6,"z":576.0,"y":0.02,"yaw":-2.0682,"size":44,"price":260000},
	{"key":"plot_08","title":"Hochebene","x":-1507.1,"z":266.5,"y":51.12,"yaw":-2.1252,"size":90,"price":780000},
	{"key":"plot_09","title":"Osthang","x":1141.4,"z":298.3,"y":0.2,"yaw":-0.7882,"size":64,"price":430000},
	{"key":"plot_10","title":"Berglichtung","x":-1242.7,"z":-1256.6,"y":72.4,"yaw":-2.6763,"size":44,"price":190000},
	{"key":"plot_11","title":"Nordmarkt-Bauplatz","x":640.6,"z":-690.1,"y":0.55,"yaw":-2.3501,"size":44,"price":250000},
	{"key":"plot_12","title":"Aussicht im Nordwesten","x":-1629.0,"z":-828.7,"y":39.48,"yaw":-1.8333,"size":90,"price":740000},
]
const LAMPS := 10

var world: Node3D
var sites := {}
## Schlüssel -> {"parts","pit","lawn","crew"}
var data := {}
var editor: Editor
var _tick := 0.0
var _lights: Array[OmniLight3D] = []
var _closing := {}
var _picking := {}


## Lage eines Grundstücks. Die Vorderseite (+z) zeigt zur Straße.
static func pose_of(row: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,row.yaw),Vector3(row.x,row.y,row.z))


## Fürs Gelände: Hier wächst kein Baum.
static func reserved(at: Vector2) -> bool:
	for row: Dictionary in PLOTS:
		var off := (at-Vector2(row.x,row.z)).rotated(float(row.yaw)).abs()
		if maxf(off.x,off.y)<float(row.size)*0.5+7.0:
			return true
	return false


static func cut_terrain(land: Node3D) -> void:
	for row: Dictionary in PLOTS:
		var half := float(row.size)*0.5
		land.register_parking_cut(pose_of(row),Rect2(-half,-half,half*2.0,half*2.0+APRON))


func setup(host: Node3D) -> void:
	world = host
	name = "Plots"
	for row: Dictionary in PLOTS:
		var site := Site.new()
		site.prepare(world,row)
		world.city.add_child(site)
		site.global_transform = pose_of(row)
		sites[row.key] = site
		world.city.estate_listings[row.key] = site
		data[row.key] = _blank(row)
	editor = Editor.new()
	add_child(editor)
	editor.setup(self)
	for i in LAMPS:
		var light := OmniLight3D.new()
		light.shadow_enabled = false
		light.light_energy = 0.0
		light.omni_attenuation = 0.9
		light.hide()
		add_child(light)
		_lights.append(light)


static func _blank(row: Dictionary) -> Dictionary:
	var pit := PackedByteArray()
	var cells := int(float(row.size)/Site.CELL)
	pit.resize(cells*cells)
	return {"parts":{},"pit":pit,"lawn":[10,Color("#6f8c4d"),0,Color.WHITE,1.0],"crew":true}


func reset_session() -> void:
	editor.leave()
	for row: Dictionary in PLOTS:
		data[row.key] = _blank(row)
		_load(row.key)
	_closing.clear()


func owned(key: String) -> bool:
	return world.property_owners.has(key)


## Darf dieser Spieler hier bauen? Der Besitzer immer, Freunde, solange er es erlaubt.
func may_build(peer: int, key: String) -> bool:
	return owned(key) and (world.furniture.can_order(peer,key) or bool(data[key].crew))


func site_at(at: Vector3, margin := 0.0) -> Node3D:
	for key in sites:
		var site: Site = sites[key]
		if absf(at.x-site.global_position.x)<100.0 and absf(at.z-site.global_position.z)<100.0 and site.holds(at,margin):
			return site
	return null


func holds(at: Vector3) -> bool:
	return site_at(at,1.0)!=null


# ---------------------------------------------------------------- Spielstand und Netz

func export_state() -> Dictionary:
	var saved := {}
	for key in data:
		if owned(key):
			saved[key] = data[key].duplicate(true)
	return saved


func import_state(saved: Variant) -> void:
	for row: Dictionary in PLOTS:
		var fresh := _blank(row)
		var old: Variant = saved.get(row.key) if saved is Dictionary else null
		if old is Dictionary:
			var half := float(row.size)*0.5
			for id: Variant in old.get("parts",{}):
				var part := Parts.clean(old.parts[id],half)
				if id is int and not part.is_empty():
					fresh.parts[id] = part
			if old.get("pit") is PackedByteArray and old.pit.size()==fresh.pit.size():
				fresh.pit = old.pit
			fresh.lawn = Parts._clean_look(old.get("lawn"),fresh.lawn)
			fresh.crew = bool(old.get("crew",true))
		data[row.key] = fresh
		_load(row.key)


func _load(key: String) -> void:
	var site: Site = sites[key]
	site.states.clear()
	site.set_parts(data[key].parts)
	site.pit = data[key].pit
	site.lawn = data[key].lawn
	site.refresh_ground()
	site.stale_paths()


func sync_peer(peer: int) -> void:
	for key in data:
		if not owned(key) and data[key].parts.is_empty():
			continue
		_begin.rpc_id(peer,key,data[key].pit,data[key].lawn,data[key].crew,sites[key].states)
		var ids: Array = data[key].parts.keys()
		for i in range(0,ids.size(),150):
			var bundle := {}
			for id in ids.slice(i,i+150):
				bundle[id] = data[key].parts[id]
			_change.rpc_id(peer,key,"put",[bundle])


@rpc("authority","call_remote","reliable")
func _begin(key: String, pit: PackedByteArray, lawn: Array, crew: bool, states: Dictionary) -> void:
	data[key] = {"parts":{},"pit":pit,"lawn":lawn,"crew":crew}
	_load(key)
	sites[key].states = states


## Änderung von diesem Spieler: put {Nummer: Teil}, cut [Nummern], dig [Rechteck, Tiefe], lawn [Oberfläche], crew [an].
func change(key: String, what: String, args: Array) -> void:
	if multiplayer.is_server():
		_judge(multiplayer.get_unique_id(),key,what,args)
	elif what=="put" and (args[0] as Dictionary).size()>150:
		var ids: Array = args[0].keys()
		for i in range(0,ids.size(),150):
			var bundle := {}
			for id in ids.slice(i,i+150):
				bundle[id] = args[0][id]
			_ask.rpc_id(1,key,what,[bundle])
	else:
		_ask.rpc_id(1,key,what,args)


@rpc("any_peer","call_remote","reliable")
func _ask(key: String, what: String, args: Array) -> void:
	if multiplayer.is_server():
		_judge(multiplayer.get_remote_sender_id(),key,what,args)


## Zuschütten bringt das Geld fürs Graben zurück.
static func dig_price(site: Node3D, area: Rect2i, depth: int) -> int:
	var total := 0
	for z in range(maxi(0,area.position.y),mini(site.cells,area.end.y)):
		for x in range(maxi(0,area.position.x),mini(site.cells,area.end.x)):
			total += (depth-int(site.pit[z*site.cells+x]))*30
	return total


## Was eine Änderung kostet (negativ: Geld zurück).
func cost(key: String, what: String, args: Array) -> int:
	var total := 0
	match what:
		"put":
			for id in args[0]:
				total += Parts.price(args[0][id])
				if data[key].parts.has(id):
					total -= Parts.price(data[key].parts[id])
		"cut":
			for id in args[0]:
				if data[key].parts.has(id):
					total -= Parts.price(data[key].parts[id])
		"dig":
			total = dig_price(sites[key],args[0],int(args[1]))
	return total


func _judge(peer: int, key: String, what: String, args: Array) -> void:
	if not world.in_game or not data.has(key) or not may_build(peer,key):
		return
	var half: float = sites[key].half
	var good := []
	match what:
		"put":
			if args.size()!=1 or not args[0] is Dictionary:
				return
			var bundle := {}
			for id: Variant in args[0]:
				var part := Parts.clean(args[0][id],half)
				if id is int and id>0 and not part.is_empty():
					bundle[id] = part
			if bundle.is_empty():
				return
			if data[key].parts.size()+bundle.size()>Parts.MOST:
				_note(peer,"Mehr als %d Teile passen nicht auf ein Grundstück." % Parts.MOST)
				return
			good = [bundle]
		"cut":
			if args.size()!=1 or not args[0] is Array:
				return
			good = [args[0].filter(func(id): return id is int and data[key].parts.has(id))]
		"dig":
			if args.size()!=2 or not args[0] is Rect2i or not args[1] is int:
				return
			good = [args[0],clampi(args[1],0,int(Site.DEEP*2.0))]
		"lawn":
			if args.size()!=1:
				return
			good = [Parts._clean_look(args[0],data[key].lawn)]
		"crew":
			if not world.furniture.can_order(peer,key) or args.size()!=1:
				return
			good = [bool(args[0])]
		_:
			return
	var due := cost(key,what,good)
	if due>0 and not world.market.pay(peer,due):
		_note(peer,"Dafür fehlt dir Geld: $%d." % due)
		return
	if due<0:
		world.market.refund(peer,-due)
	_change(key,what,good)
	if not multiplayer.get_peers().is_empty():
		_change.rpc(key,what,good)


func _note(peer: int, text: String) -> void:
	if peer==multiplayer.get_unique_id():
		editor.note(text)
	else:
		_hear.rpc_id(peer,text)


@rpc("authority","call_remote","reliable")
func _hear(text: String) -> void:
	editor.note(text)


@rpc("authority","call_remote","reliable")
func _change(key: String, what: String, args: Array) -> void:
	var site: Site = sites[key]
	match what:
		"put":
			for id: int in args[0]:
				data[key].parts[id] = args[0][id]
				site.put(id,args[0][id])
		"cut":
			for id: int in args[0]:
				data[key].parts.erase(id)
				site.take(id)
		"dig":
			site.dig(args[0],args[1])
			data[key].pit = site.pit
		"lawn":
			data[key].lawn = args[0]
			site.lawn = args[0]
			site.refresh_ground()
		"crew":
			data[key].crew = args[0]
	site.stale_paths()
	editor.changed(key)


# ---------------------------------------------------------------- Türen, Tore, Aufzüge

func offers(player: CharacterBody3D) -> Array:
	var site := site_at(player.global_position,8.0) as Site
	if not site or editor.active():
		return []
	var list := []
	var local := site.to_local(player.global_position)
	var ahead: Vector3 = site.global_basis.inverse()*(player.gaze())
	var best := {}
	for id: int in site._movers:
		if not site.parts.has(id):
			continue
		var part: Dictionary = site.parts[id]
		var pose := Parts.pose(part)
		if part.k=="elevator":
			list.append_array(_lift_offers(site,id,part,local))
			continue
		if part.k in ["gate","rollup","barrier"]:
			var off: Vector3 = pose.affine_inverse()*local
			if absf(off.x)<part.size.x*0.5+1.0 and absf(off.z)<3.0 and off.y>-0.6 and off.y<3.0:
				_nearer(best,absf(off.z)+1.0,"door/%d/0" % id,("Schließen" if site.states.get("%d:0" % id,false) else "Öffnen")+" (%s)" % Parts.KINDS[part.k].name)
			continue
		var holes: Array = part.get("holes",[])
		for n in holes.size():
			if not Parts.OPENINGS[holes[n][0]].has("leaf"):
				continue
			var middle: Vector3 = pose*Vector3(holes[n][1],holes[n][2]+1.0,0)
			var gap := middle.distance_to(local)
			if gap<2.1 and (middle-local).normalized().dot(ahead)>0.2:
				_nearer(best,gap,"door/%d/%d" % [id,n],"Tür schließen" if site.states.get("%d:%d" % [id,n],false) else "Tür öffnen")
	if not best.is_empty():
		list.push_front({"id":best.id,"text":best.text,"sign":"door"})
	if site.holds(player.global_position) and may_build(player.get_multiplayer_authority(),site.name) and player.car_pose<0.03:
		if list.is_empty() and local.z>site.half-5.0:
			list.append({"id":"build","text":"Bauen auf %s" % world.property_owners[String(site.name)].get("title",site.profile.title),"sign":"box"})
	elif not owned(String(site.name)) and local.z>site.half-6.0:
		list.append({"id":"info","text":"%s ansehen · $%d" % [site.profile.title,site.plot.price],"sign":"note"})
	return list


static func _nearer(best: Dictionary, gap: float, id: String, text: String) -> void:
	if gap<float(best.get("gap",99.0)):
		best.gap = gap
		best.id = id
		best.text = text


func _lift_offers(site: Site, id: int, part: Dictionary, local: Vector3) -> Array:
	var off: Vector3 = Parts.pose(part).affine_inverse()*local
	var list := []
	var stops := Parts.lift_stops(part.size.y)
	var goal := int(site.lift_state(id)[0])
	if absf(off.x)<part.size.x*0.5 and absf(off.z)<part.size.z*0.5 and off.y>-0.5 and off.y<part.size.y+1.0:
		if site.lift_still(id):
			if goal<stops-1:
				list.append({"id":"lift/%d/%d" % [id,goal+1],"text":"Aufzug: eine Etage hoch (%d)" % (goal+1),"sign":"up"})
			if goal>0:
				list.append({"id":"lift/%d/%d" % [id,goal-1],"text":"Aufzug: eine Etage runter (%d)" % (goal-1),"sign":"down"})
			if stops>2 and goal<stops-2:
				list.append({"id":"lift/%d/%d" % [id,stops-1],"text":"Aufzug: ganz nach oben","sign":"up"})
			if stops>2 and goal>1:
				list.append({"id":"lift/%d/0" % id,"text":"Aufzug: ganz nach unten","sign":"down"})
	elif absf(off.x)<1.6 and off.z>part.size.z*0.5-0.1 and off.z<part.size.z*0.5+2.0:
		var floor := clampi(roundi((off.y-0.9)/Parts.LEVEL),0,stops-1)
		if floor!=goal and off.y>-0.5 and off.y<part.size.y+0.5:
			list.append({"id":"lift/%d/%d" % [id,floor],"text":"Aufzug rufen","sign":"up"})
	return list


func act(player: CharacterBody3D, id: String) -> void:
	var site := site_at(player.global_position,8.0) as Site
	if not site:
		return
	if id=="build":
		editor.enter(site.name)
		return
	if id=="info":
		world._open_property(site,false)
		return
	var words := id.split("/")
	if multiplayer.is_server():
		_use(multiplayer.get_unique_id(),site.name,words)
	else:
		_ask_use.rpc_id(1,String(site.name),words)


@rpc("any_peer","call_remote","reliable")
func _ask_use(key: String, words: PackedStringArray) -> void:
	if multiplayer.is_server() and sites.has(key):
		_use(multiplayer.get_remote_sender_id(),key,words)


func _use(peer: int, key: String, words: PackedStringArray) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var site: Site = sites[key]
	if words.size()!=3 or not player or player.health<=0 or not site.holds(player.global_position,9.0) or not site.parts.has(words[1].to_int()):
		return
	var id := words[1].to_int()
	if words[0]=="door":
		var state := "%s:%s" % [words[1],words[2]]
		_closing.erase(key+"|"+state)
		_set_state(key,state,not site.states.get(state,false))
	elif words[0]=="lift" and site.parts[id].k=="elevator":
		var stop := clampi(words[2].to_int(),0,Parts.lift_stops(site.parts[id].size.y)-1)
		if site.lift_still(id):
			_set_state(key,"%d:lift" % id,[stop,site.lift_height(id),world.clock.seconds()])


func _set_state(key: String, state: String, value: Variant) -> void:
	_state(key,state,value)
	if not multiplayer.get_peers().is_empty():
		_state.rpc(key,state,value)


@rpc("authority","call_remote","reliable")
func _state(key: String, state: String, value: Variant) -> void:
	if sites.has(key):
		sites[key].states[state] = value


## Host: Tore gehen vor Autos der Crew auf, Türen vor eigenen Leuten; beide nach ein paar Sekunden wieder zu.
func _run_doors() -> void:
	var now: float = world.clock.seconds()
	for key in sites:
		var site: Site = sites[key]
		if not site._built or site._movers.is_empty():
			continue
		var cars := []
		for player in world.players.get_children():
			if player.car_pose>0.5 and site.holds(player.global_position,16.0):
				cars.append(site.to_local(player.global_position))
		var walkers := []
		for record in world.extras.live():
			if record.data is Dictionary and record.data.get("doors","")==key and record.actor.health>0:
				walkers.append(site.to_local(record.actor.global_position))
		for id: int in site._movers:
			var part: Dictionary = site.parts.get(id,{})
			if part.is_empty():
				continue
			var pose := Parts.pose(part)
			if part.k in ["gate","rollup","barrier"]:
				var near := func(at: Vector3) -> bool:
					var off: Vector3 = pose.affine_inverse()*at
					return absf(off.x)<part.size.x*0.5+2.0 and absf(off.z)<9.0 and absf(off.y)<4.0
				var steps := func(at: Vector3) -> bool:
					var off: Vector3 = pose.affine_inverse()*at
					return absf(off.x)<part.size.x*0.5+1.0 and absf(off.z)<2.2 and absf(off.y)<3.0
				_pass(key,"%d:0" % id,cars.any(near) or walkers.any(steps),now,5.0)
			var holes: Array = part.get("holes",[])
			for n in holes.size():
				if Parts.OPENINGS[holes[n][0]].has("leaf"):
					var middle: Vector3 = pose*Vector3(holes[n][1],holes[n][2]+0.9,0)
					_pass(key,"%d:%d" % [id,n],walkers.any(func(at): return at.distance_to(middle)<1.7),now,2.5)


func _pass(key: String, state: String, wanted: bool, now: float, hold: float) -> void:
	var label := key+"|"+state
	if wanted:
		if not sites[key].states.get(state,false):
			_set_state(key,state,true)
			_closing[label] = now+hold
		elif _closing.has(label):
			_closing[label] = now+hold
	elif _closing.has(label) and now>float(_closing[label]):
		_closing.erase(label)
		_set_state(key,state,false)


## Leitern und senkrechte Schächte in der Nähe, für climbing.gd.
func climbs(at: Vector3) -> Array:
	var site := site_at(at,2.0) as Site
	var list := []
	if not site:
		return list
	var local := site.to_local(at)
	for id: int in site.parts:
		var part: Dictionary = site.parts[id]
		if part.k=="ladder" and Vector2(part.at.x-local.x,part.at.z-local.z).length()<2.0:
			list.append({"title":"Leiter","base":site.to_global(part.at),"high":part.size.y,"out":site.global_basis*(Basis(Vector3.UP,part.yaw)*Vector3.BACK),"gap":0.42,"kind":"ladder"})
	var cell := Parts.duct_cell(local-Vector3.UP*0.6)
	for probe: Vector3i in [cell,cell+Vector3i(0,1,0)]:
		if not site._ducts.has(probe):
			continue
		var low := probe
		var top := probe
		while site._ducts.has(low+Vector3i(0,-1,0)):
			low.y -= 1
		while site._ducts.has(top+Vector3i(0,1,0)):
			top.y += 1
		if top.y>low.y:
			var foot := Vector3(low)*Parts.DUCT
			list.append({"title":"Schacht","base":site.to_global(foot),"high":(top.y-low.y+1)*Parts.DUCT-0.6,"out":site.global_basis*Vector3.BACK,"gap":0.0,"kind":"duct","cells":true,"reach":0.8})
		break
	return list


## Aus dem senkrechten Schacht in den Nachbargang (oder durch eine offene Seite hinaus). null, wenn da nichts ist.
func duct_exit(at: Vector3, look: Vector3) -> Variant:
	var site := site_at(at,2.0) as Site
	if not site:
		return null
	var local := site.to_local(at)
	var way := site.global_basis.inverse()*look
	var base := Parts.duct_cell(local-Vector3.UP*0.5)
	var best: Variant = null
	var value := -9.0
	for up in [0,1,-1]:
		var cell := base+Vector3i(0,up,0)
		if not site._ducts.has(cell):
			continue
		for side in [0,1,4,5]:
			var step: Vector3i = Parts.DUCT_WAYS[side]
			var free: bool = site._ducts.has(cell+step) or int(site.parts[site._ducts[cell]].get("open",0))&(1<<side)
			var rating := way.dot(Vector3(step))-absf(up)*0.4
			if free and rating>value:
				value = rating
				best = site.to_global(Vector3(cell+step)*Parts.DUCT+Vector3.UP*0.45)
	return best


# ---------------------------------------------------------------- Ablauf

func _process(delta: float) -> void:
	if not world or not world.in_game:
		return
	var view := get_viewport().get_camera_3d()
	if not view:
		return
	var here := view.global_position
	for key in sites:
		var site: Site = sites[key]
		var viewer := here
		if multiplayer.is_server():
			# Der Host braucht Wände auch dort, wo nur ein Mitspieler steht.
			for player in world.players.get_children():
				if player.global_position.distance_squared_to(site.global_position)<viewer.distance_squared_to(site.global_position):
					viewer = player.global_position
		site.update(viewer,delta)
		if multiplayer.is_server() and site._built:
			site.keep_paths(delta)
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.2
	for key in sites:
		sites[key].show_sale(not owned(key) and sites[key]._built,int(sites[key].plot.price))
	if multiplayer.is_server():
		_run_doors()
	_light_up(here)


## Nur die nächsten Lampen leuchten wirklich, der Rest glimmt nur.
func _light_up(here: Vector3) -> void:
	var list := []
	for key in sites:
		var site: Site = sites[key]
		if site._built and site.holds(here,60.0):
			for lamp in site.lamps():
				list.append([lamp[0].distance_squared_to(here),lamp])
	list.sort_custom(func(a,b): return a[0]<b[0])
	for i in LAMPS:
		var light := _lights[i]
		light.visible = i<list.size()
		if light.visible:
			var lamp: Array = list[i][1]
			light.global_position = lamp[0]
			light.light_color = lamp[1]
			light.omni_range = lamp[2]
			light.light_energy = 1.5 if lamp[3]!="neon" else 1.0


# ---------------------------------------------------------------- Wege

## Schritte für population._follow_building_route, wenn Start oder Ziel auf einem Grundstück liegt. [] = nicht zuständig.
func route(from: Vector3, to: Vector3) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var site := site_at(to,2.0) as Site
	if not site:
		site = site_at(from,2.0) as Site
	if not site or not site.has_paths():
		return steps
	var points := site.path(from,to)
	for i in range(1,points.size()):
		steps.append({"p":points[i],"door":null,"outdoor":false,"plot":true})
	if not steps.is_empty() and not site.holds(to,6.0):
		steps.append({"p":to,"door":null,"outdoor":true})
	return steps
