extends Node3D
## Das Leben in Kurogane: Imbisse, Karaoke, Spielhallen, Schlagkäfig, Würfelstube, Schließfächer mit versteckten
## Schlüsseln, Omikuji am Schrein, zwei Dojos mit eigenem Kampfstil, Nebengeschichten, Schläger in den Straßen, der
## Sparkassen-Bär und das Turnier im Drachenkäfig. Listen und Texte: kuro_data.gd, assets/kuro_stories.json.
##
## Der Fortschritt (state) gehört der ganzen Crew und steckt im Spielstand. Der Host prüft Geld und Belohnung.
## Buden stehen fest an Hauswänden; Wirte und Zuschauer gibt es nur, wenn die Kamera nah ist.

const Data := preload("res://kuro_data.gd")
const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const Citizen := preload("res://city_resident.gd")
const Sounds := preload("res://field_audio.gd")
const Kurogane := preload("res://kurogane.gd")
const Names := preload("res://property_profile.gd")
const FONT := "res://assets/kurogane_font.otf"
const NEAR := 42.0
const GOLD := Color("#ffd23e")
const EMPTY := {"food":[],"keys":[],"taken":[],"lockers":[],"stories":{},"plush":[],"songs":{},"batting":0,"punch":0,"cage":0,"styles":["raufer"],"thugs":0,"giant":0,"pot":600,"bear_day":-9,"fortune_day":-9,"fortunes":0,"paid":[]}
const SOUPS := {"ramen":"#c8894a","curry":"#a5642a","okono":"#b07038","tako":"#c98a4a","yaki":"#a8622e","sushi":"#f2ece0","bento":"#d9c08a","cafe":"#5a3622"}

var world: Node3D
var state: Dictionary = EMPTY.duplicate(true)
## {row, at, out, kind, name, tint, node, cook}
var venues: Array[Dictionary] = []
var key_spots: Array[Vector3] = []
var stories: Array = []
var songs: Array = []
var cage := {}
var cage_at := Vector3.ZERO
var pack := {}
var _keys := {}
var _shrine := Vector3.ZERO
var _font: Font
var _tick := 0.0
var _time := 0.0
var _raid := 75.0
var _layer := CanvasLayer.new()
var _game: Control
var _talk: PanelContainer
var _choices: Array[Callable] = []
var _banner := Control.new()
var _banner_time := 9.0
var _banner_word := ["","",Color.WHITE]
var _crowd: Array[Node3D] = []
var _crowd_root: Node3D


func setup(owner: Node3D) -> void:
	world = owner
	name = "KuroLife"
	_font = load(FONT)
	_layer.layer = 9
	add_child(_layer)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.draw.connect(_paint_banner)
	_banner.hide()
	_layer.add_child(_banner)
	stories = JSON.parse_string(FileAccess.get_file_as_string("res://assets/kuro_stories.json"))
	songs = JSON.parse_string(FileAccess.get_file_as_string("res://assets/kuro_songs.json"))
	var shrine: Vector2 = Kurogane.PLACES[0].get_center()
	_shrine = Vector3(shrine.x,0.9,shrine.y-Kurogane.PLACES[0].size.y*0.5+19.6)
	var ring: Vector2 = Kurogane.PLACES[2].get_center()
	cage_at = Vector3(ring.x,0,ring.y)
	_place_venues()
	_place_keys()
	_build_cage()
	for kind in [&"kuro_story",&"kuro_thug",&"kuro_bear",&"kuro_cage"]:
		world.extras.brains[kind] = {&"kuro_story":_think_story,&"kuro_thug":_think_thug,&"kuro_bear":_think_bear,&"kuro_cage":_think_cage}[kind]
	world.extras.deaths[&"kuro_bear"] = _bear_dead
	world.brawl.won.connect(_fight_won)
	world.brawl.lost.connect(_fight_lost)


func reset_session() -> void:
	state = EMPTY.duplicate(true)
	_bets.clear()
	pack = {}
	cage = {}
	_raid = 75.0
	close()
	_banner.hide()
	_show_keys()


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func _day() -> int:
	return int(world.clock.minutes/1440.0)


# ---------------------------------------------------------------- Spielstand und Abgleich

func export_state() -> Dictionary:
	return state.duplicate(true)


func import_state(saved: Variant) -> void:
	state = EMPTY.duplicate(true)
	if saved is Dictionary:
		for key in EMPTY:
			if saved.has(key) and (typeof(saved[key])==typeof(EMPTY[key]) or saved[key] is float and EMPTY[key] is int):
				state[key] = int(saved[key]) if EMPTY[key] is int else saved[key].duplicate(true) if saved[key] is Array or saved[key] is Dictionary else saved[key]
	state.lockers = state.lockers.map(func(v): return int(v))
	state.taken = state.taken.map(func(v): return int(v))
	state.keys = state.keys.map(func(v): return int(v))
	state.plush = state.plush.map(func(v): return int(v))
	if "raufer" not in state.styles:
		state.styles.append("raufer")
	_show_keys()


func sync_peer(peer: int) -> void:
	_receive.rpc_id(peer,state)
	_cage_shared.rpc_id(peer,cage)


@rpc("authority","call_remote","reliable")
func _receive(next: Dictionary) -> void:
	state = next
	_show_keys()


## Host: Fortschritt an alle, dazu fällige Belohnungen aus dem Kurogane-Pass.
func _share(peer := 0) -> void:
	for row in Data.PASS:
		if row[0] not in state.paid and progress(row[0])>=int(row[2]):
			state.paid.append(row[0])
			world.market.reward(peer,int(row[3]),int(row[4])/2,"Kurogane-Pass: %s" % str(row[1]).get_slice(":",0))
			world.world_xp.gain(int(row[4]),"Kurogane-Pass")
			_shout(["完了",str(row[1]).get_slice(":",0),GOLD],Vector3.INF)
	_show_keys()
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(state)


func progress(key: String) -> int:
	match key:
		"stories": return state.stories.values().filter(func(v): return str(v)=="done").size()
		"songs": return state.songs.values().filter(func(v): return int(v)>=85).size()
		"batting": return int(int(state.batting)>=8)
		"punch": return int(int(state.punch)>=900)
		"cage": return int(int(state.cage)>=Data.CAGE.size())
		"styles": return state.styles.size()-1
		"thugs","giant": return int(state[key])
	return state[key].size()


func _tell(peer: int, text: String) -> void:
	world.quests._tell(peer,text)


# ---------------------------------------------------------------- Buden an den Hauswänden

func _place_venues() -> void:
	var infill: Node3D = world.city.infill
	var cluttered := {}
	for thing in infill._decor:
		if float(thing[2])>640.0:
			var cell := Vector2i(floori(float(thing[1])/2.0),floori(float(thing[2])/2.0))
			cluttered[cell] = true
	for row in Data.VENUES:
		var best := []
		var rating := INF
		var station: bool = row[0] in ["lockers","bento"]
		for spot in infill.spots.slice(infill.county_spots):
			if float(spot[1])<640.0 or float(spot[3])<3.6:
				continue
			var at := Vector2(float(spot[0]),float(spot[1]))
			var gap := at.distance_to(row[3])
			if gap>rating or venues.any(func(other): return Vector2(other.at.x,other.at.z).distance_to(at)<11.0):
				continue
			var out := Vector2(sin(float(spot[2])),cos(float(spot[2])))
			var along := out.orthogonal()
			var clutter := 0
			for i in [-1.4,0.0,1.4]:
				for k in [0.6,1.6]:
					var here: Vector2 = at+along*i+out*k
					clutter += int(cluttered.has(Vector2i(floori(here.x/2.0),floori(here.y/2.0))))
			# Ragt ein Nachbarhaus herein, passt keine Bude hin.
			for i in [-1.7,1.7]:
				for k in [0.7,1.7]:
					var pixel: Vector2i = Vector2i((at+along*i+out*k).floor())-infill.ORIGIN
					if infill._solid[pixel.y*infill.SIZE.x+pixel.x]>0:
						clutter += 6
			var value := gap+clutter*(14.0 if station else 30.0)
			if value<rating:
				rating = value
				best = spot
		if best.is_empty():
			continue
		best[3] = 0.4
		var yaw := float(best[2])
		var out := Vector3(sin(yaw),0,cos(yaw))
		var venue := {"kind":row[0],"name":row[1],"kanji":row[2],"tint":Color(row[4]),"at":Vector3(float(best[0]),0,float(best[1])),"out":out}
		venue.front = venue.at+out*2.35
		venues.append(venue)
		_build_booth(venue,yaw)


func _build_booth(venue: Dictionary, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Bude_%s" % venue.kind
	body.collision_mask = 0
	add_child(body)
	body.global_position = venue.at+venue.out*0.05
	body.rotation.y = yaw
	venue.node = body
	var tint := "#"+(venue.tint as Color).to_html(false)
	var part := func(size: Vector3, at: Vector3, color: String, solid := false) -> void:
		Props.box(body,size,at,Props.material(color,0.0,0.9))
		if solid:
			Props.solid_box(body,size,at)
	var wide := 2.9
	match venue.kind:
		"lockers":
			for row in 4:
				for column in 7:
					part.call(Vector3(0.37,0.46,0.42),Vector3(-1.2+column*0.4,0.36+row*0.50,0.24),["#d9dde0","#cfe0ea"][(row+column)%2])
					part.call(Vector3(0.06,0.10,0.03),Vector3(-1.08+column*0.4,0.36+row*0.50,0.46),"#e0533a")
			Props.solid_box(body,Vector3(2.9,2.2,0.46),Vector3(0,1.1,0.24))
			part.call(Vector3(3.0,0.10,0.6),Vector3(0,2.26,0.3),"#2f3a42")
		"master_wind","master_bull":
			for side in [-1,1]:
				part.call(Vector3(0.22,2.7,0.22),Vector3(side*1.4,1.35,1.0),"#7a2f24",true)
			part.call(Vector3(3.3,0.24,0.4),Vector3(0,2.75,1.0),"#7a2f24")
			part.call(Vector3(2.6,1.9,0.06),Vector3(0,1.1,0.03),"#efe6d2")
			for i in 4:
				part.call(Vector3(0.05,1.9,0.08),Vector3(-0.98+i*0.65,1.1,0.05),"#4a3226")
			part.call(Vector3(3.0,0.10,1.9),Vector3(0,0.05,0.95),"#b9a56a")
		"arcade":
			for i in 3:
				var x: float = -0.98+i*0.98
				part.call(Vector3(0.78,1.75,0.68),Vector3(x,0.88,0.36),["#2b3f8a","#8a2b4a","#2b7a5a"][i],true)
				Props.box(body,Vector3(0.60,0.46,0.05),Vector3(x,1.32,0.71),_lit(["#7fd4ff","#ff9ad8","#9affc4"][i],1.5))
				part.call(Vector3(0.72,0.07,0.28),Vector3(x,0.98,0.80),"#1a1c22")
				Props.ellipsoid(body,Vector3.ONE*0.035,Vector3(x-0.16,1.06,0.84),Props.material("#ff3a2e"))
		_:
			part.call(Vector3(wide,0.98,0.52),Vector3(0,0.49,1.42),"#5a3a28",true)
			part.call(Vector3(wide+0.16,0.07,0.68),Vector3(0,1.01,1.42),"#c79a62")
			part.call(Vector3(wide,0.50,0.03),Vector3(0,0.55,1.69),tint)
			for side in [-1,1]:
				part.call(Vector3(0.10,2.5,0.10),Vector3(side*wide*0.5,1.25,1.66),"#3d281c",true)
			if venue.kind in SOUPS:
				for i in 3:
					Props.cylinder(body,0.13,0.09,Vector3(-0.8+i*0.8,1.09,1.42),Props.material("#23303c"))
					Props.cylinder(body,0.115,0.015,Vector3(-0.8+i*0.8,1.135,1.42),Props.material(SOUPS[venue.kind]))
				for i in 3:
					part.call(Vector3(0.36,0.05,0.36),Vector3(-0.8+i*0.8,0.55,2.12),"#b5402f")
					part.call(Vector3(0.07,0.52,0.07),Vector3(-0.8+i*0.8,0.27,2.12),"#3a3f44")
			elif venue.kind=="dice":
				Props.cylinder(body,0.11,0.16,Vector3(0,1.12,1.42),Props.material("#7a5230"))
				for i in 2:
					part.call(Vector3.ONE*0.05,Vector3(0.3+i*0.11,1.07,1.46),"#f4efe2")
			elif venue.kind=="batting":
				for i in 4:
					Props.cylinder(body,0.028,0.85,Vector3(-0.9+i*0.14,1.46,1.42),Props.material("#c98a4a"))
			else:
				Props.box(body,Vector3(0.66,0.42,0.05),Vector3(-0.75,1.28,1.42),_lit(tint,1.6))
				Props.cylinder(body,0.03,0.24,Vector3(0.7,1.16,1.42),Props.material("#c9ced2",0.8,0.3))
	if venue.kind not in ["lockers","master_wind","master_bull"]:
		var awning := Props.box(body,Vector3(wide+0.3,0.07,1.95),Vector3(0,2.52,1.02),Props.material(tint,0.0,0.9))
		awning.rotation.x = 0.12
		for i in 5:
			part.call(Vector3(0.52,0.34,0.03),Vector3(-1.2+i*0.6,2.20,1.98),["#f1e6d0",tint][i%2])
		for side in [-1,1]:
			Props.ellipsoid(body,Vector3(0.17,0.21,0.17),Vector3(side*(wide*0.5+0.05),2.08,1.86),_lit("#ff6a3a",1.3))
	preload("res://static_merge.gd").plain(body)
	Props.box(body,Vector3(2.9,0.62,0.10),Vector3(0,3.02,0.62),Props.material("#120d16"))
	var sign := _label(body,venue.kanji,Vector3(0,3.10,0.69),0.0031,96,venue.tint)
	sign.width = 0
	sign.pixel_size = minf(0.0034,2.6/maxf(1.0,_font.get_string_size(venue.kanji,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x))
	_label(body,venue.name,Vector3(0,2.82,0.69),0.0030,40,Color("#fff1d6"))
	for mesh in body.find_children("*","GeometryInstance3D",true,false):
		mesh.visibility_range_end = 170.0


func _lit(color: String, strength: float) -> StandardMaterial3D:
	var paint := Props.material(color).duplicate() as StandardMaterial3D
	paint.emission_enabled = true
	paint.emission = Color(color)
	paint.emission_energy_multiplier = strength
	return paint


func _label(parent: Node3D, text: String, at: Vector3, pixel: float, size: int, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = _font
	label.font_size = size
	label.pixel_size = pixel
	label.modulate = tint
	label.outline_size = 8
	label.outline_modulate = tint.darkened(0.8)
	label.position = at
	label.visibility_range_end = 120.0
	parent.add_child(label)
	return label


## Wirt oder Meister hinter der Theke, nur solange jemand nah genug ist.
func _staff(venue: Dictionary, close: bool, delta: float) -> void:
	if venue.kind in ["lockers"]:
		return
	var cook: Variant = venue.get("cook")
	if not close:
		if is_instance_valid(cook):
			cook.queue_free()
			venue.erase("cook")
		return
	if not is_instance_valid(cook):
		var number: int = venues.find(venue)
		cook = Crew.new()
		cook.npc_render = true
		(venue.node as Node3D).add_child(cook)
		cook.position = Vector3(0.0,0.84,0.72 if venue.kind not in ["arcade","master_wind","master_bull"] else 1.35)
		if venue.kind=="arcade":
			cook.position.x = 1.75
		cook.rotation.y = PI
		var woman: bool = venue.kind in ["sushi","yaki","okono","cafe","karaoke","master_wind"]
		var look := {"skin":number%2,"hair":4 if venue.kind in ["yaki","ramen"] else 0,"style":number%3,"build":2 if venue.kind in ["okono","master_bull"] else 1}
		if woman:
			look.women_style = 1 if venue.kind in ["yaki","okono"] else number%3
		if venue.kind=="dice":
			look = preload("res://kuro_games/dice.gd").LOOK
		cook.build(Color("#7a1f26") if venue.kind=="dice" else venue.tint.darkened(0.25),false,"",look)
		venue.cook = cook
		var plate := _label(cook,Data.COOKS[venue.kind],Vector3(0,1.12,0),0.0032,34,Color("#fff1d6"))
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plate.visibility_range_end = 9.0
	cook.animate(delta,Vector2.ZERO,true,sin(_time*0.41+float(venues.find(venue)))*0.05,sin(_time*0.27)*0.3,0.0)


# ---------------------------------------------------------------- Versteckte Schlüssel

func _place_keys() -> void:
	var spots: Array = world.city.infill.spots.slice(world.city.infill.county_spots).filter(func(spot): return float(spot[1])>640.0 and float(spot[3])>=2.4)
	if spots.is_empty():
		return
	var step := spots.size()/float(Data.LOCKERS.size())
	for i in Data.LOCKERS.size():
		var spot: Array = spots[int((i+0.5)*step)]
		var out := Vector3(sin(float(spot[2])),0,cos(float(spot[2])))
		key_spots.append(Vector3(float(spot[0]),0.16,float(spot[1]))+out*(0.35 if i%2==0 else 0.8)+out.cross(Vector3.UP)*0.5)


static func locker_name(index: int) -> String:
	return "%s%d" % ["ABCD"[index/7],index%7+1]


func _show_keys() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for i in key_spots.size():
		var wanted: bool = camera!=null and world.in_game and i not in state.taken and camera.global_position.distance_squared_to(key_spots[i])<45.0*45.0
		if wanted and not _keys.has(i):
			var root := Node3D.new()
			add_child(root)
			root.global_position = key_spots[i]
			var brass := _lit("#ffcf4a",0.7)
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.035
			torus.outer_radius = 0.058
			torus.rings = 12
			torus.ring_segments = 6
			ring.mesh = torus
			ring.material_override = brass
			root.add_child(ring)
			Props.box(root,Vector3(0.022,0.014,0.17),Vector3(0,0,0.13),brass)
			Props.box(root,Vector3(0.05,0.014,0.022),Vector3(0.03,0,0.20),brass)
			Props.box(root,Vector3(0.07,0.012,0.09),Vector3(0,0,-0.09),Props.material("#d8483c"))
			_keys[i] = root
		elif not wanted and _keys.has(i):
			_keys[i].queue_free()
			_keys.erase(i)


# ---------------------------------------------------------------- Angebote (F)

func offers(player: CharacterBody3D) -> Array:
	var here := player.global_position
	if here.y>6.0 or here.y<-3.0 or here.z<640.0 or absf(here.x)>2000.0 or not cage.is_empty() and int(cage.get("peer",0))==player.get_multiplayer_authority():
		return []
	for i in _keys:
		if here.distance_to(key_spots[i])<1.9:
			return [{"id":"key/%d" % i,"text":"Schlüssel für Fach %s aufheben" % locker_name(i),"sign":"hand"}]
	for venue in venues:
		if Vector2(here.x-venue.front.x,here.z-venue.front.z).length()<2.1:
			return [{"id":"venue/%d" % venues.find(venue),"text":_verb(venue),"sign":"note"}]
	if here.distance_to(_shrine)<3.2:
		return [{"id":"shrine","text":"Omikuji ziehen" if int(state.fortune_day)!=_day() else "Morgen gibt es ein neues Omikuji","sign":"note"}]
	if Vector2(here.x-cage_at.x,here.z-cage_at.z-8.4).length()<2.6:
		return [{"id":"cage","text":"Drachenkäfig: Turnier · $%d" % Data.CAGE_FEE if cage.is_empty() else "Im Käfig kämpft gerade jemand","sign":"alert"}]
	var talker := _story_near(here)
	if not talker.is_empty():
		return [{"id":"story/"+str(talker.id),"text":"Mit %s reden" % talker.name,"sign":"note"}]
	return []


func _verb(venue: Dictionary) -> String:
	match venue.kind:
		"karaoke": return "Karaoke singen"
		"arcade": return "Spielautomaten"
		"batting": return "Zehn Bälle schlagen · $15"
		"dice": return "Gerade oder ungerade?"
		"lockers": return "Schließfach öffnen (%d Schlüssel)" % state.keys.size() if not state.keys.is_empty() else "Schließfächer"
		"master_wind","master_bull": return "Mit %s reden" % Data.COOKS[venue.kind]
	return "Essen bei %s" % venue.name


func act(player: CharacterBody3D, id: String) -> void:
	if not offers(player).any(func(row): return row.id==id):
		return
	if id.begins_with("key/"):
		ask("key",[int(id.trim_prefix("key/"))])
	elif id=="shrine":
		ask("fortune",[])
	elif id=="cage":
		if cage.is_empty():
			var rows := []
			for i in Data.CAGE.size():
				rows.append("%d. %s   $%d" % [i+1,Data.CAGE[i][0],Data.CAGE[i][4]])
			talk("Drachenkäfig","龍の檻","Fünf Gegner, einer nach dem anderen. Nur Fäuste. Sterben kann hier niemand, blamieren schon.\n\n"+"\n".join(rows),[["Antreten · $%d" % Data.CAGE_FEE,func(): ask("cage",[])]])
	elif id.begins_with("story/"):
		_open_story(id.trim_prefix("story/"))
	else:
		_open_venue(venues[int(id.trim_prefix("venue/"))])


func _open_venue(venue: Dictionary) -> void:
	var number := venues.find(venue)
	match venue.kind:
		"karaoke":
			talk(venue.name,venue.kanji,"Momo: ‚Mikrofon ist frisch geputzt. Was darf es sein?‘",songs.map(func(song): return ["%s (%s) · $20%s" % [song.title,song.level,"   Bestwert %d" % int(state.songs[song.file]) if state.songs.has(song.file) else ""],func(): ask("play",[number,"song/"+song.file])]))
		"arcade":
			talk(venue.name,venue.kanji,"Bitto: ‚Kleingeld? Hab ich. Mitleid? Nein.‘",[["Greifautomat · $10   (%d von %d Preisen)" % [state.plush.size(),Data.PLUSH.size()],func(): ask("play",[number,"claw"])],["Boxautomat · $10   Bestwert %d" % int(state.punch),func(): ask("play",[number,"punch"])]])
		"batting":
			ask("play",[number,"batting"])
		"dice":
			_offer_dice()
		"lockers":
			if state.keys.is_empty():
				show_pass("In Kurogane sind %d Schlüssel versteckt. %d Fächer sind offen." % [Data.LOCKERS.size(),state.lockers.size()])
			else:
				ask("locker",[])
		"master_wind","master_bull":
			var lesson: Array = Data.LESSONS[venue.kind]
			var style: Dictionary = Data.STYLES[lesson[0]]
			if lesson[0] in state.styles:
				talk(Data.COOKS[venue.kind],style.kanji,"‚Du kennst meinen Stil schon. Drück im Kampf [1], [2] oder [3], um zu wechseln. Und iss mehr Gemüse.‘",[])
			else:
				talk(Data.COOKS[venue.kind],style.kanji,"‚Ich lehre den Stil %s. %s Im Kampf wechselst du mit [1], [2] und [3].‘" % [style.name,style.text],[["Unterricht nehmen · $%d" % int(lesson[1]),func(): ask("lesson",[venue.kind])]])
		_:
			var options := []
			var menu: Array = Data.MENU[venue.kind]
			for i in menu.size():
				var dish: Array = menu[i]
				options.append(["%s · $%d%s" % [dish[0],dish[1],"  ✓" if dish[0] in state.food else ""],func(): ask("eat",[venue.kind,i])])
			options.append(["Kurogane-Pass ansehen",func(): show_pass("")])
			talk(venue.name,venue.kanji,"%s: ‚Setz dich. Was darf es sein?‘" % Data.COOKS[venue.kind],options)


func show_pass(line: String) -> void:
	var rows := []
	for row in Data.PASS:
		rows.append("%s  %s   %d / %d" % ["✓" if row[0] in state.paid else "·",row[1],mini(progress(row[0]),int(row[2])),int(row[2])])
	talk("Kurogane-Pass","黒金",(line+"\n\n" if line!="" else "")+"\n".join(rows),[])


# ---------------------------------------------------------------- Anfragen an den Host

func ask(what: String, args: Array) -> void:
	if multiplayer.is_server():
		_do(multiplayer.get_unique_id(),what,args)
	else:
		_ask.rpc_id(1,what,args)


@rpc("any_peer","call_remote","reliable")
func _ask(what: String, args: Array) -> void:
	if multiplayer.is_server():
		_do(multiplayer.get_remote_sender_id(),what,args)


func _pay(peer: int, amount: int) -> bool:
	if amount<=0 or world.market.pay(peer,amount):
		return true
	_tell(peer,"Dafür fehlt dir das Geld.")
	return false


func _by(player: Node3D, kinds: Array) -> bool:
	return venues.any(func(venue): return venue.kind in kinds and player.global_position.distance_to(venue.front)<5.0)


func _do(peer: int, what: String, args: Array) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0:
		return
	match what:
		"key":
			var i := int(args[0])
			if i>=0 and i<key_spots.size() and i not in state.taken and player.global_position.distance_to(key_spots[i])<3.5:
				state.taken.append(i)
				state.keys.append(i)
				_tell(peer,"Schlüssel %s gefunden. Die Schließfächer stehen am Bahnhof." % locker_name(i))
				_share(peer)
		"locker":
			if state.keys.is_empty() or not _by(player,["lockers"]):
				return
			var i: int = state.keys.pop_back()
			state.lockers.append(i)
			var loot: Variant = Data.LOCKERS[i]
			if loot is int:
				world.market.reward(peer,loot,4,"Schließfach %s" % locker_name(i))
			else:
				world.field_site.spawn_collectible(loot,1,{},player.global_position-player.global_basis.z*0.7)
				_tell(peer,"Fach %s: %s!" % [locker_name(i),world.events._name_of(loot)])
			_share(peer)
		"eat":
			if not Data.MENU.has(args[0]) or not _by(player,[args[0]]):
				return
			var dish: Array = Data.MENU[args[0]][clampi(int(args[1]),0,2)]
			if not _pay(peer,int(dish[1])):
				return
			if dish[0] not in state.food:
				state.food.append(dish[0])
			_send(peer,&"_eaten",[dish])
			_share(peer)
		"play":
			var venue: Dictionary = venues[clampi(int(args[0]),0,venues.size()-1)]
			if player.global_position.distance_to(venue.front)<5.0 and _pay(peer,{"karaoke":20,"arcade":10,"batting":15}.get(venue.kind,0)):
				_send(peer,&"_start_game",[str(args[1])])
		"score": _score(peer,str(args[0]),int(args[1]))
		"dice":
			var stake := int(args[1])
			if stake not in [50,250,1000] or not _by(player,["dice"]) or not _pay(peer,stake):
				return
			var dice := [randi_range(1,6),randi_range(1,6)]
			var even: bool = (dice[0]+dice[1])%2==0
			# Ausgezahlt wird erst, wenn die Szene durch ist, sonst verrät das Konto das Ergebnis.
			_settle_bet(peer)
			_bets[peer] = {"dice":dice,"stake":stake,"won":even==bool(args[0]),"even":even}
			_send(peer,&"_roll",[dice,stake,bool(args[0])])
			get_tree().create_timer(16.0).timeout.connect(_settle_bet.bind(peer,_bets[peer]))
		"dice_seen":
			_settle_bet(peer)
		"fortune":
			if int(state.fortune_day)==_day() or player.global_position.distance_to(_shrine)>6.0:
				return
			state.fortune_day = _day()
			state.fortunes = int(state.fortunes)+1
			var fortune: Array = Data.FORTUNES[[0,1,1,2,2,2,3,3,3,4,4,5,5,6].pick_random()]
			if int(fortune[3])>0:
				world.market.reward(peer,int(fortune[3]),3,"Omikuji: %s" % fortune[0])
			_send(peer,&"_fortune",[fortune])
			_share(peer)
		"lesson":
			var lesson: Array = Data.LESSONS.get(args[0],[])
			if lesson.is_empty() or lesson[0] in state.styles or not _by(player,[args[0]]) or not _pay(peer,int(lesson[1])):
				return
			state.styles.append(lesson[0])
			var style: Dictionary = Data.STYLES[lesson[0]]
			_shout([style.kanji,"Neuer Stil: %s" % style.name,Color(style.tint)],player.global_position)
			_share(peer)
		"cage": _enter(peer,player)
		"story": _answer(peer,player,str(args[0]),int(args[1]))


## Nur Host: offene Wetten der Würfelstube.
var _bets := {}


func _settle_bet(peer: int, only := {}) -> void:
	var bet: Dictionary = _bets.get(peer,{})
	if bet.is_empty() or not only.is_empty() and not is_same(only,bet):
		return
	_bets.erase(peer)
	var word: String = "gerade" if bet.even else "ungerade"
	if bet.won:
		world.market.reward(peer,int(bet.stake)*2,2,"%d und %d: %s" % [bet.dice[0],bet.dice[1],word])
	elif world.players.has_node(str(peer)):
		_tell(peer,"%d und %d: %s. $%d weg." % [bet.dice[0],bet.dice[1],word,bet.stake])


@rpc("authority","call_remote","reliable")
func _roll(dice: Array, stake: int, guess: bool) -> void:
	close()
	_game = preload("res://kuro_games/dice.gd").new()
	_game.dice = dice
	_game.stake = stake
	_game.guess = guess
	_layer.add_child(_game)
	_game.finished.connect(func(good: bool):
		close()
		_offer_dice("%d und %d, %s. %s\n\n" % [dice[0],dice[1],"gerade" if (dice[0]+dice[1])%2==0 else "ungerade","Du gewinnst $%d." % stake if good else "$%d gehören dem Haus." % stake]))
	_game.tree_exiting.connect(func(): ask("dice_seen",[]))
	_game.open(self)
	_hold(true)


func _offer_dice(before := "") -> void:
	var spot: Array = venues.filter(func(venue): return venue.kind=="dice")
	if spot.is_empty():
		return
	var options := []
	for stake in [50,250,1000]:
		options.append(["Gerade · $%d" % stake,func(): ask("dice",[true,stake])])
		options.append(["Ungerade · $%d" % stake,func(): ask("dice",[false,stake])])
	talk(spot[0].name,spot[0].kanji,before+("Glatzkopf-Gen: ‚Noch eine Runde?‘" if before!="" else "Glatzkopf-Gen: ‚Zwei Würfel, ein Becher. Gerade oder ungerade, mein Freund?‘"),options)


func _send(peer: int, method: StringName, args: Array) -> void:
	if peer==multiplayer.get_unique_id():
		callv(method,args)
	else:
		callv("rpc_id",[peer,method]+args)


@rpc("authority","call_remote","reliable")
func _eaten(dish: Array) -> void:
	var player := _me()
	if not player:
		return
	player.health = mini(maxi(player.health,100),player.health+int(dish[2]))
	player.hud.health = player.health
	player.hud.queue_redraw()
	world.brawl.stoke(float(dish[3]))
	Sounds.play_effect(world,&"slosh",-8.0,1.2)
	player.gear.notice("%s. %s" % [dish[0],"Dein Mund brennt!" if float(dish[3])>=0.6 else "Das tat gut."])


@rpc("authority","call_remote","reliable")
func _fortune(row: Array) -> void:
	world.brawl.stoke(float(row[4]))
	Sounds.play_effect(world,&"pan_gong",-14.0,0.6)
	talk("Omikuji: %s" % row[0],row[1],"‚%s‘" % row[2],[])


# ---------------------------------------------------------------- Minispiele

@rpc("authority","call_remote","reliable")
func _start_game(which: String) -> void:
	close()
	var script: String = "karaoke" if which.begins_with("song/") else which
	if script not in ["karaoke","claw","punch","batting"]:
		return
	_game = load("res://kuro_games/%s.gd" % script).new()
	if script=="karaoke":
		for song in songs:
			if song.file==which.trim_prefix("song/"):
				_game.song = song
	_layer.add_child(_game)
	_game.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	_game.position = (get_viewport().get_visible_rect().size-_game.custom_minimum_size)*0.5
	_game.scored.connect(func(points: int): ask("score",[which,points]))
	_game.finished.connect(func(_good: bool): close())
	_game.open(self)
	_hold(true)


func _score(peer: int, which: String, points: int) -> void:
	points = clampi(points,-1,999)
	if which.begins_with("song/"):
		var file := which.trim_prefix("song/")
		if not songs.any(func(song): return song.file==file):
			return
		points = mini(points,100)
		var fresh: bool = points>int(state.songs.get(file,0))
		if fresh:
			state.songs[file] = points
		world.market.reward(peer,points*(2 if points>=85 else 1)/2,points/12,"Karaoke: %d Punkte%s" % [points,", neuer Bestwert" if fresh else ""])
	elif which=="claw":
		if points<0 or points>=Data.PLUSH.size():
			_tell(peer,"Die Kralle war stärker.")
			return
		if points in state.plush:
			world.market.reward(peer,25,2,"%s doppelt, Bitto kauft es zurück" % Data.PLUSH[points])
		else:
			state.plush.append(points)
			world.market.reward(peer,0,6,"Gewonnen: %s" % Data.PLUSH[points])
	elif which=="punch":
		state.punch = maxi(int(state.punch),points)
		world.market.reward(peer,40 if points>=900 else 15 if points>=600 else 0,3,"Boxautomat: %d" % points)
	elif which=="batting":
		points = mini(points,10)
		state.batting = maxi(int(state.batting),points)
		world.market.reward(peer,points*6,points,"Schlagkäfig: %d von 10" % points)
	_share(peer)


# ---------------------------------------------------------------- Gesprächsfenster

func talk(title: String, kanji: String, text: String, options: Array) -> void:
	close()
	_talk = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#120d16f2")
	style.border_color = Color("#d8483c")
	style.border_width_left = 8
	style.set_corner_radius_all(4)
	style.set_content_margin_all(18)
	style.content_margin_left = 26
	_talk.add_theme_stylebox_override("panel",style)
	_talk.custom_minimum_size = Vector2(660,0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	_talk.add_child(column)
	var heading := Label.new()
	heading.text = "%s   %s" % [kanji,title]
	heading.add_theme_font_override("font",_font)
	heading.add_theme_font_size_override("font_size",25)
	heading.add_theme_color_override("font_color",Color("#ffb3a0"))
	column.add_child(heading)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(610,0)
	body.add_theme_font_size_override("font_size",17)
	column.add_child(body)
	_choices.clear()
	for option in options+[["Gehen",close]]:
		var button := Button.new()
		_choices.append(option[1])
		button.text = "[%d]  %s" % [_choices.size(),option[0]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size",17)
		var number := _choices.size()-1
		button.pressed.connect(func(): _choose(number))
		column.add_child(button)
	_layer.add_child(_talk)
	_talk.reset_size()
	var area := get_viewport().get_visible_rect().size
	_talk.position = Vector2((area.x-_talk.size.x)*0.5,maxf(12.0,area.y-_talk.get_combined_minimum_size().y-70.0))
	_hold(true)


func _choose(number: int) -> void:
	if number<0 or number>=_choices.size():
		return
	var pick := _choices[number]
	close()
	pick.call()


func open() -> bool:
	return is_instance_valid(_talk) or is_instance_valid(_game)


func close() -> void:
	var was := open()
	if is_instance_valid(_talk):
		_talk.queue_free()
	if is_instance_valid(_game):
		_game.queue_free()
	_talk = null
	_game = null
	if was:
		_hold(false)


func _hold(on: bool) -> void:
	var player := _me()
	if player:
		player.input_enabled = not on and world._active_panel==null
		if on:
			player.velocity = Vector3.ZERO
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif world._active_panel==null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func handle(event: InputEvent) -> bool:
	if not open():
		return false
	if event.is_action_pressed("pause_menu"):
		close()
		return true
	if is_instance_valid(_game):
		_game.handle(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		var number: int = event.physical_keycode-KEY_1 if event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_9 else -1
		_choose(number)
	return not event is InputEventMouse


# ---------------------------------------------------------------- Einblendung: Schriftzug, Name, schwarze Balken

## Host: an alle in der Nähe (oder alle, wenn at unendlich ist).
func _shout(word: Array, at: Vector3) -> void:
	for player: Node3D in world.players.get_children():
		if not at.is_finite() or player.global_position.distance_to(at)<34.0:
			_send(player.get_multiplayer_authority(),&"_flash_word",[word])


@rpc("authority","call_remote","reliable")
func _flash_word(word: Array) -> void:
	_banner_word = word
	_banner_time = 0.0
	_banner.show()
	Sounds.play_effect(world,&"pan_gong",-13.0,0.55)


func _paint_banner() -> void:
	var area := _banner.size
	var t := _banner_time
	var open_by := smoothstep(0.0,0.16,t)*(1.0-smoothstep(1.75,2.1,t))
	var bar := area.y*0.11*open_by
	_banner.draw_rect(Rect2(0,0,area.x,bar),Color.BLACK)
	_banner.draw_rect(Rect2(0,area.y-bar,area.x,bar),Color.BLACK)
	var tint: Color = _banner_word[2]
	var size := roundi(area.y*0.17)
	var slam := 1.0+0.9*(1.0-smoothstep(0.0,0.14,t))
	var middle := Vector2(area.x*0.5+(t-1.0)*area.x*0.02,area.y*0.40)
	_banner.draw_set_transform(middle,-0.05,Vector2.ONE*slam)
	var wide := _font.get_string_size(_banner_word[0],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	if wide>area.x*0.86:
		size = int(size*area.x*0.86/wide)
		wide = _font.get_string_size(_banner_word[0],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	_banner.draw_colored_polygon(PackedVector2Array([Vector2(-wide*0.6,-size*0.92),Vector2(wide*0.66,-size*0.98),Vector2(wide*0.6,size*0.30),Vector2(-wide*0.66,size*0.36)]),Color(0.03,0.01,0.03,0.78*open_by))
	_banner.draw_string_outline(_font,Vector2(-wide*0.5,0),_banner_word[0],HORIZONTAL_ALIGNMENT_LEFT,-1,size,14,Color(tint.darkened(0.75),open_by))
	_banner.draw_string(_font,Vector2(-wide*0.5,0),_banner_word[0],HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(tint,open_by))
	var font := ThemeDB.fallback_font
	var small := maxi(18,size/4)
	var under := font.get_string_size(_banner_word[1],HORIZONTAL_ALIGNMENT_LEFT,-1,small).x
	_banner.draw_string_outline(font,Vector2(-under*0.5,size*0.24),_banner_word[1],HORIZONTAL_ALIGNMENT_LEFT,-1,small,8,Color(0,0,0,open_by))
	_banner.draw_string(font,Vector2(-under*0.5,size*0.24),_banner_word[1],HORIZONTAL_ALIGNMENT_LEFT,-1,small,Color(1,0.96,0.88,open_by))
	_banner.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- Takt

func _process(delta: float) -> void:
	_time += delta
	if _banner.visible:
		_banner_time += delta
		_banner.queue_redraw()
		if _banner_time>2.15:
			_banner.hide()
	if not world.in_game:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.global_position.z<560.0 or camera.global_position.x>3000.0:
		return
	var here := camera.global_position
	for venue in venues:
		if is_instance_valid(venue.get("cook")) or _tick<=0.05:
			_staff(venue,here.distance_squared_to(venue.at)<NEAR*NEAR,delta)
	for fan in _crowd:
		if is_instance_valid(fan):
			fan.animate(delta,Vector2.ZERO,true,sin(_time*1.3+fan.position.x)*0.06,sin(_time*0.6+fan.position.z)*0.4,0.0)


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.4
	if not world.in_game:
		return
	_show_keys()
	_show_crowd()
	for record in world.extras.of(&"kuro_bear"):
		if is_instance_valid(record.actor.body):
			record.actor.body.scale = Vector3.ONE*1.26
	var me := _me()
	if open() and me and (me.health<=0 or world.brawl.locked(multiplayer.get_unique_id())):
		close()
	if multiplayer.is_server():
		_cast_stories()
		_run_pack()
		_run_cage()
		_run_bear()


## Befehl /kurogane (Host)
func cheat(what: String, player: CharacterBody3D) -> String:
	match what:
		"hin":
			player.teleport_on_foot(venues[0].front+Vector3.UP*1.0)
			return "Willkommen in Kurogane."
		"schläger":
			if not pack.is_empty():
				_scatter(0.0)
			_gather(player,randi_range(0,Data.THUGS.size()-1))
			return "Da kommt Ärger." if not pack.is_empty() else "Hier ist keine Gasse in der Nähe."
		"bär":
			state.bear_day = -9
			return "Der Sparkassen-Bär ist wieder unterwegs (ab 10 Uhr)."
		"käfig":
			player.teleport_on_foot(cage_at+Vector3(0,1.02,10.0))
			return "Der Drachenkäfig."
		"pass":
			show_pass.call_deferred("")
			return "Kurogane-Pass"
		"glut":
			world.brawl.stoke(1.0)
			return "Glut voll."
		"stile":
			state.styles = Data.STYLES.keys()
			_share(player.get_multiplayer_authority())
			return "Alle Kampfstile gelernt."
	return "/kurogane hin · schläger · bär · käfig · pass · glut · stile"


func _visitors() -> Array:
	return world.players.get_children().filter(func(player): return player.health>0 and world.city.get_parent().roads.town_at(Vector2(player.global_position.x,player.global_position.z))==1 and absf(player.global_position.y)<7.0)


# ---------------------------------------------------------------- Nebengeschichten

func _story(id: String) -> Dictionary:
	for story in stories:
		if story.id==id:
			return story
	return {}


func _story_open(id: String) -> bool:
	var mark: Variant = state.stories.get(id)
	return mark==null or str(mark)!="done" and int(mark)<_day()


func _cast_stories() -> void:
	var crowd := _visitors()
	var cast := {}
	for record in world.extras.of(&"kuro_story"):
		cast[record.data.story] = record
	for story in stories:
		var at: Vector3 = _story_place(story)
		var close: bool = crowd.any(func(player): return player.global_position.distance_squared_to(at)<75.0*75.0)
		if not close or not _story_open(story.id) and not (cast.has(story.id) and crowd.any(func(player): return player.global_position.distance_squared_to(at)<25.0*25.0)):
			if cast.has(story.id):
				world.extras.remove(cast[story.id].id)
		elif not cast.has(story.id):
			var number := int(story.look)
			var woman: bool = story.id in ["geist","chor","vater"]
			var look := {"skin":number%2,"hair":4 if story.id in ["meister","abschied","zeit"] else number%3,"style":number%3,"build":number%3}
			if woman:
				look.women_style = number%3
			world.extras.spawn(&"kuro_story",world.extras.fit(at),randf()*TAU,{"title":story.name,"name":story.name,"seed":700+number*37,"health":100,"meta":{"stash_guard":true,"kuro_story":true},
				"appearance":look},{"story":story.id})


func _story_place(story: Dictionary) -> Vector3:
	if story.has("spot"):
		return story.spot
	var best := Vector3(float(story.at[0]),0,float(story.at[1]))
	var gap := INF
	for spot in world.city.infill.spots.slice(world.city.infill.county_spots):
		var there := Vector2(float(spot[0])-float(story.at[0]),float(spot[1])-float(story.at[1])).length()
		if float(spot[3])>=3.0 and float(spot[1])>640.0 and there<gap:
			gap = there
			best = Vector3(float(spot[0])+sin(float(spot[2]))*1.3,0,float(spot[1])+cos(float(spot[2]))*1.3)
	story.spot = best
	return best


func _think_story(record: Dictionary, delta: float) -> void:
	var close: CharacterBody3D = world.extras.nearest_player(record.actor.global_position,7.0)
	record.actor.response_look = close.global_position if close else Vector3.INF
	if close and _story_open(record.data.story):
		world.extras.say(record,"Hey, hast du kurz Zeit?",3.0)
	world.extras.stand(record,delta,record.look.title)


func _story_near(here: Vector3) -> Dictionary:
	for record in world.extras.of(&"kuro_story"):
		if record.actor.health>0 and record.actor.ko==0 and record.actor.global_position.distance_to(here)<2.9:
			for story in stories:
				if story.name==str(record.look.name) and _story_open(story.id):
					return story
	return {}


func _meets(need: Dictionary) -> bool:
	return (not need.has("food") or need.food in state.food) and (not need.has("song") or state.songs.values().any(func(v): return int(v)>=int(need.song))) and (not need.has("fortune") or int(state.fortunes)>=int(need.fortune))


static func _need_text(need: Dictionary) -> String:
	return "erst %s essen" % need.food if need.has("food") else "erst %d Punkte beim Karaoke" % int(need.song) if need.has("song") else "erst ein Omikuji ziehen"


func _open_story(id: String) -> void:
	var story := _story(id)
	var options := []
	for i in story.choices.size():
		var choice: Dictionary = story.choices[i]
		var blocked: bool = choice.has("need") and not _meets(choice.need)
		options.append([choice.text+("   (%s)" % _need_text(choice.need) if blocked else ""),func(): 
			if blocked:
				_me().gear.notice("Dafür fehlt noch etwas: %s." % _need_text(choice.need))
			else:
				ask("story",[id,i])])
	talk("%s: %s" % [story.name,story.title],story.kanji,"‚%s‘" % story.intro,options)


func _answer(peer: int, player: Node3D, id: String, number: int) -> void:
	var story := _story(id)
	if story.is_empty() or not _story_open(id) or number<0 or number>=story.choices.size() or player.global_position.distance_to(_story_place(story))>9.0:
		return
	var choice: Dictionary = story.choices[number]
	if choice.has("need") and not _meets(choice.need) or not _pay(peer,int(choice.get("cost",0))):
		return
	state.stories[id] = "done" if choice.good else str(_day())
	_send(peer,&"_reply",[story.name,story.kanji,choice.reply,choice.good])
	if choice.good:
		world.market.reward(peer,int(choice.get("money",0)),int(choice.get("xp",10)),"Nebengeschichte: %s" % story.title)
		world.world_xp.gain(12,"Nebengeschichte")
		if choice.has("item"):
			world.field_site.spawn_collectible(StringName(choice.item),1,{},player.global_position-player.global_basis.z*0.7)
		if choice.has("fight") and pack.is_empty():
			_gather(player,int(choice.fight))
	_share(peer)


@rpc("authority","call_remote","reliable")
func _reply(who: String, kanji: String, text: String, good: bool) -> void:
	talk(who,"完" if good else kanji,"‚%s‘%s" % [text,"" if good else "\n\nMorgen kannst du es noch einmal versuchen."],[])


# ---------------------------------------------------------------- Schläger in den Straßen (Host)

func _run_pack() -> void:
	if pack.is_empty():
		_raid -= 0.4
		if _raid>0.0:
			return
		_raid = 8.0
		var prey := _visitors().filter(func(player): return player.car_pose<0.03 and world.crime.wanted(player.get_multiplayer_authority())==0 and not world.brawl.locked(player.get_multiplayer_authority()) and int(cage.get("peer",0))!=player.get_multiplayer_authority() \
			and not venues.any(func(venue): return venue.front.distance_squared_to(player.global_position)<49.0))
		if not prey.is_empty():
			_gather(prey.pick_random(),randi_range(0,Data.THUGS.size()-1))
		return
	var now: float = world.clock.seconds()
	var player := world.players.get_node_or_null(str(pack.peer)) as CharacterBody3D
	var alive := []
	for id in pack.ids:
		var record: Dictionary = world.extras.all.get(id,{})
		if not record.is_empty() and is_instance_valid(record.actor) and record.actor.health>0 and record.actor.ko==0:
			alive.append(record)
	if alive.is_empty():
		var kind: Array = Data.THUGS[pack.kind]
		if player and player.health>0:
			state.thugs = int(state.thugs)+1
			world.market.reward(int(pack.peer),int(kind[4])*pack.ids.size(),6*pack.ids.size(),"%s besiegt" % kind[0])
			_shout(["勝利","Sieg",GOLD],player.global_position)
			_share(int(pack.peer))
		_scatter(26.0)
		return
	if not player or player.health<=0:
		_scatter(0.0)
		return
	var gap: float = alive.map(func(record): return record.actor.global_position.distance_to(player.global_position)).min()
	if gap>55.0 or now-float(pack.born)>150.0 or not player in _visitors():
		_scatter(0.0)
		return
	match pack.phase:
		"come":
			if gap<5.5:
				pack.phase = "intro"
				pack.since = now
				var kind: Array = Data.THUGS[pack.kind]
				_shout([kind[1],kind[0],Color("#ff5a4a")],player.global_position)
				world.extras.say(alive[0],kind[6].pick_random(),3.0)
		"intro":
			if now-float(pack.since)>2.0:
				pack.phase = "fight"
				# Die ganze Truppe hat es so gewollt: keine Sterne, egal womit man sich wehrt.
				for record in alive:
					world.crime.struck_first(int(pack.peer),record.actor)
		"fight":
			# Einer kämpft, die anderen lauern im Kreis und rücken nach.
			var front: Dictionary = {}
			for record in alive:
				if world.brawl.engaged(record.actor):
					front = record
			if front.is_empty() and now>float(pack.get("wait",0.0)):
				alive.sort_custom(func(a,b): return a.actor.global_position.distance_squared_to(player.global_position)<b.actor.global_position.distance_squared_to(player.global_position))
				front = alive[0]
				if front.actor.global_position.distance_to(player.global_position)<2.6 and player.car_pose<0.03 and not world.brawl.fights.has(int(pack.peer)):
					world.brawl._begin(int(pack.peer),world.get_path_to(front.actor),0.0,-1.0,false,true)
					pack.wait = now+1.2
			pack.front = front.id if not front.is_empty() else 0


func _gather(player: Node3D, kind: int) -> void:
	if world.alleys._grid.is_empty():
		world.alleys._index()
	var spot: Array = world.events._place(player.global_position,17.0,40.0,2.0)
	if spot.is_empty():
		return
	var row: Array = Data.THUGS[kind]
	pack = {"kind":kind,"peer":player.get_multiplayer_authority(),"ids":[],"phase":"come","born":world.clock.seconds(),"since":0.0,"front":0}
	for i in randi_range(row[2][0],row[2][1]):
		var at: Vector3 = world.extras.fit(Vector3(float(spot[0])+sin(float(spot[2]))*1.4+randf_range(-1.6,1.6),0,float(spot[1])+cos(float(spot[2]))*1.4+randf_range(-1.6,1.6)))
		var number := randi()
		var record: Dictionary = world.extras.spawn(&"kuro_thug",at,randf()*TAU,{"title":row[0],"name":"%s %s" % [Names.KURO_FIRST[number%Names.KURO_FIRST.size()],Names.KURO_FAMILY[(number/17)%Names.KURO_FAMILY.size()]],"seed":number%90000,"health":100,"voice":"rau","meta":{"stash_guard":true,"villain":true,"brawn":float(row[3]),"skill":0.34+0.05*(kind%4)},
			"appearance":{"skin":number%2,"hair":(number/3)%5,"style":(number/7)%3,"build":2 if kind==6 else (number/11)%3},"outfit":{&"shirt":row[5][number%row[5].size()]}},{"next":0.0,"turn":i*1.7})
		pack.ids.append(record.id)


func _scatter(after: float) -> void:
	var ids: Array = pack.ids
	pack = {}
	_raid = randf_range(100.0,190.0)
	if after<=0.0:
		for id in ids:
			world.extras.remove(id)
	else:
		get_tree().create_timer(after).timeout.connect(func():
			for id in ids:
				world.extras.remove(id))


func _think_thug(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var player := world.players.get_node_or_null(str(pack.get("peer",0))) as CharacterBody3D
	if pack.is_empty() or record.id not in pack.ids or not player:
		world.extras.stand(record,delta,record.look.title)
		return
	var foot: Vector3 = player.global_position-Vector3.UP*0.85
	actor.response_look = foot+Vector3.UP*1.2
	var gap := actor.global_position.distance_to(foot)
	if pack.phase=="intro":
		world.extras.stand(record,delta,"Fordert dich heraus")
		return
	if pack.phase=="fight" and int(pack.front)!=record.id:
		# Im Abstand umkreisen.
		var turn: float = record.data.turn+world.clock.seconds()*0.22
		var goal := foot+Vector3(cos(turn),0,sin(turn))*3.6
		world.extras.go(record,delta,goal,2.4 if gap<8.0 else 4.6,"Lauert")
		return
	if gap>1.7:
		world.extras.go(record,delta,foot,4.4 if pack.phase=="fight" or gap>14.0 else 3.0,"Kommt näher")
	else:
		world.extras.stand(record,delta,"Greift an")


# ---------------------------------------------------------------- Der Sparkassen-Bär (Host)

func _run_bear() -> void:
	var bears: Array = world.extras.of(&"kuro_bear")
	var crowd := _visitors()
	if bears.is_empty():
		if crowd.is_empty() or int(state.bear_day)==_day() or world.clock.minutes/60.0-floorf(world.clock.minutes/1440.0)*24.0<10.0:
			return
		var spot: Array = world.events._place(crowd[0].global_position,60.0,110.0,2.0) if not world.alleys._grid.is_empty() else []
		if world.alleys._grid.is_empty():
			world.alleys._index()
		if spot.is_empty():
			return
		var row: Array = Data.GIANT
		world.extras.spawn(&"kuro_bear",world.extras.fit(Vector3(float(spot[0])+sin(float(spot[2]))*1.4,0,float(spot[1])+cos(float(spot[2]))*1.4)),0.0,{"title":row[0],"name":row[0],"seed":4242,"health":600,"voice":"rau",
			"meta":{"stash_guard":true,"villain":true,"brawn":float(row[2]),"skill":0.74,"boss":true,"huge":1.26},"appearance":{"skin":0,"hair":0,"style":0,"build":2},"outfit":{&"shirt":&"gold_suit"}},{"next":0.0,"phase":"walk","since":0.0,"foe":0})
		return
	var record: Dictionary = bears[0]
	if record.actor.ko!=0:
		if record.data.phase!="out":
			record.data.phase = "out"
			_bear_dead(record,int(record.data.foe) if int(record.data.foe)>0 else record.actor.last_attacker)
			get_tree().create_timer(24.0).timeout.connect(func(): world.extras.remove(record.id))
	elif not crowd.any(func(player): return player.global_position.distance_squared_to(record.actor.global_position)<200.0*200.0):
		world.extras.remove(record.id)


func _think_bear(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	match data.phase:
		"walk":
			var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,7.0)
			var hurt: bool = actor.health<int(record.look.health) and actor.last_attacker>0
			if hurt or close and now>float(data.get("calm",0.0)) and close.car_pose<0.03 and not world.brawl.fights.has(close.get_multiplayer_authority()) and world.extras.sees(actor,close,7.0,true):
				data.foe = actor.last_attacker if hurt else close.get_multiplayer_authority()
				data.phase = "intro"
				data.since = now
				_shout([Data.GIANT[1],"%s · trägt $%d bei sich" % [Data.GIANT[0],int(state.pot)],GOLD],actor.global_position)
				world.extras.say(record,Data.GIANT[3].pick_random(),3.0)
				return
			world.characters._wander(record,delta,1.15,Data.GIANT[0])
		"intro":
			world.extras.stand(record,delta,"Knackt mit den Fingern")
			if now-float(data.since)>2.1:
				data.phase = "hunt"
		"hunt":
			var foe := world.players.get_node_or_null(str(data.foe)) as CharacterBody3D
			if not foe or foe.health<=0 or actor.global_position.distance_to(foe.global_position)>34.0 or now-float(data.since)>120.0:
				data.phase = "walk"
				data.calm = now+45.0
				actor.response_look = Vector3.INF
				return
			var foot: Vector3 = foe.global_position-Vector3.UP*0.85
			actor.response_look = foot+Vector3.UP*1.2
			if actor.global_position.distance_to(foot)<2.2:
				if not world.brawl.fights.has(int(data.foe)) and foe.car_pose<0.03:
					world.brawl._begin(int(data.foe),world.get_path_to(actor),0.0,-1.0,false,true)
				world.extras.stand(record,delta,"Greift an")
			else:
				world.extras.go(record,delta,foot,4.2,"Walzt heran")


func _bear_dead(record: Dictionary, killer: int) -> void:
	if int(state.bear_day)==_day():
		return
	state.bear_day = _day()
	if killer>0:
		state.giant = int(state.giant)+1
		world.market.reward(killer,int(state.pot),40,"%s umgehauen" % Data.GIANT[0])
		world.world_xp.gain(25,Data.GIANT[0])
		_shout(["勝利","Bärentöter",GOLD],record.actor.global_position)
	state.pot = 600
	_share(killer)


## Er nimmt mit, was der Verlierer in der Tasche hat.
func _bear_robs(peer: int) -> void:
	var take := clampi(int(world.market.account(peer).money)/8,0,1500)
	if take>0 and world.market.pay(peer,take):
		state.pot = int(state.pot)+take
		_tell(peer,"%s hat dir $%d abgenommen. Er trägt jetzt $%d bei sich." % [Data.GIANT[0],take,int(state.pot)])
		_share(peer)


# ---------------------------------------------------------------- Drachenkäfig

func _build_cage() -> void:
	var body := StaticBody3D.new()
	body.name = "Drachenkaefig"
	body.collision_mask = 0
	add_child(body)
	body.global_position = cage_at
	Props.box(body,Vector3(28,0.08,28),Vector3(0,0.05,0),Props.material("#6b6459"))
	Props.cylinder(body,6.4,0.06,Vector3(0,0.11,0),Props.material("#8f2f26"))
	Props.cylinder(body,5.9,0.07,Vector3(0,0.12,0),Props.material("#cdbd98"))
	var iron := Props.material("#2c3238",0.7,0.4)
	for i in 8:
		var turn := TAU*(i+0.5)/8.0
		var post := Vector3(cos(turn),0,sin(turn))*6.6
		Props.cylinder(body,0.10,3.4,post+Vector3.UP*1.7,Props.material("#8f2f26"))
		Props.ellipsoid(body,Vector3.ONE*0.17,post+Vector3.UP*3.5,_lit("#ff8a3a",1.4))
		var side := TAU*i/8.0
		var middle := Vector3(cos(side),0,sin(side))*6.6*cos(PI/8.0)
		var wide := 2.0*6.6*sin(PI/8.0)
		for bar in 3:
			var rail := Props.box(body,Vector3(0.07,0.07,wide),middle+Vector3.UP*(0.5+bar*1.2),iron)
			rail.rotation.y = -side
		for bar in 9:
			Props.box(body,Vector3(0.035,2.9,0.035),middle+Vector3(-sin(side),0,cos(side))*(bar-4)*wide/9.0+Vector3.UP*1.55,iron)
		var wall := Props.solid_box(body,Vector3(0.14,4.0,wide),middle+Vector3.UP*2.0)
		wall.rotation.y = -side
	for side in [-1,1]:
		Props.box(body,Vector3(0.4,4.4,0.4),Vector3(side*2.4,2.2,8.0),Props.material("#b63222"))
		Props.solid_box(body,Vector3(0.4,4.4,0.4),Vector3(side*2.4,2.2,8.0))
		for row in 3:
			var bench := Vector3(side*(9.0+row*1.4),0.25+row*0.35,-1.0)
			Props.box(body,Vector3(1.3,0.5+row*0.7,11.0),bench,Props.material("#5a4636"))
			Props.solid_box(body,Vector3(1.3,0.5+row*0.7,11.0),bench)
	Props.box(body,Vector3(6.4,0.9,0.3),Vector3(0,4.3,8.0),Props.material("#17131a"))
	preload("res://static_merge.gd").plain(body)
	for turn in [0.0,PI]:
		var label := _label(body,"龍の檻  DRACHENKÄFIG",Vector3(0,4.3,8.0)+Basis(Vector3.UP,turn)*Vector3(0,0,0.18),0.0056,96,Color("#ff5a3a"))
		label.rotation.y = turn
	for mesh in body.find_children("*","GeometryInstance3D",true,false):
		mesh.visibility_range_end = 230.0
	_crowd_root = body


## Zuschauer auf den Bänken: nur solange jemand hinsieht.
func _show_crowd() -> void:
	var camera := get_viewport().get_camera_3d()
	var close: bool = camera!=null and camera.global_position.distance_squared_to(cage_at)<40.0*40.0
	if close and _crowd.is_empty():
		for i in 8:
			var side := -1 if i%2==0 else 1
			var row := (i/2)%2
			var fan := Crew.new()
			fan.npc_render = true
			_crowd_root.add_child(fan)
			fan.position = Vector3(side*(9.0+row*1.4),0.84+0.5+row*0.70,-4.6+(i/2)*2.5)
			fan.rotation.y = PI*0.5*side
			fan.build(Color.from_hsv(i*0.13,0.45,0.55),false,"",{"skin":i%2,"hair":i%4,"style":[1,3,2,0][i%4],"build":i%3})
			_crowd.append(fan)
	elif not close and not _crowd.is_empty():
		for fan in _crowd:
			fan.queue_free()
		_crowd.clear()


func _enter(peer: int, player: CharacterBody3D) -> void:
	if not cage.is_empty() or player.car_pose>0.03 or player.global_position.distance_to(cage_at)>14.0 or not _pay(peer,Data.CAGE_FEE):
		return
	cage = {"peer":peer,"round":0,"phase":"walk","since":world.clock.seconds(),"id":0}
	_send(peer,&"_stand_in_cage",[cage_at+Vector3(0,1.02,3.0),0.0])
	if not multiplayer.get_peers().is_empty():
		_cage_shared.rpc(cage)


@rpc("authority","call_remote","reliable")
func _cage_shared(now: Dictionary) -> void:
	cage = now


@rpc("authority","call_remote","reliable")
func _stand_in_cage(at: Vector3, yaw: float) -> void:
	var player := _me()
	if player:
		player.teleport_on_foot(at)
		player._view_yaw = yaw
		player.rotation.y = yaw


func _run_cage() -> void:
	if cage.is_empty():
		return
	var peer: int = cage.peer
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var now: float = world.clock.seconds()
	if not player or player.health<=0 or player.global_position.distance_to(cage_at)>16.0:
		_leave_cage(false)
		return
	var row: Array = Data.CAGE[mini(int(cage.round),Data.CAGE.size()-1)]
	match cage.phase:
		"walk":
			if now-float(cage.since)<1.0:
				return
			var number: int = cage.round
			var record: Dictionary = world.extras.spawn(&"kuro_cage",cage_at+Vector3(0,0.17,-2.6),PI,{"title":row[0],"name":row[0],"seed":8800+number,"health":100,"voice":"rau",
				"meta":{"stash_guard":true,"villain":true,"boxer":true,"brawn":float(row[2]),"skill":float(row[3])},"appearance":{"skin":number%2,"hair":[1,4,2,0,0][number],"style":3 if number==2 else number%3,"build":[0,1,1,2,2][number]},
				"outfit":{&"shirt":[&"white_tee",&"county_blazer",&"red_track_jacket",&"flannel_shirt",&"black_tee"][number]}},{})
			cage.id = record.id
			cage.phase = "intro"
			cage.since = now
			_shout([row[1],"Runde %d: %s" % [number+1,row[0]],Color("#ff5a4a")],cage_at)
		"intro":
			if now-float(cage.since)>2.1 and world.extras.all.has(cage.id):
				cage.phase = "fight"
				world.brawl._begin(peer,world.get_path_to(world.extras.all[cage.id].actor),float(row[2]),float(row[3]),true)
				if not world.brawl.fights.has(peer):
					cage.phase = "intro"
		"next":
			if now-float(cage.since)>3.6:
				world.extras.remove(int(cage.id))
				if int(cage.round)>=Data.CAGE.size():
					_shout(["王者","Champion im Drachenkäfig",GOLD],cage_at)
					_leave_cage(true)
				else:
					cage.phase = "walk"
					cage.since = now


func _think_cage(record: Dictionary, delta: float) -> void:
	var player := world.players.get_node_or_null(str(cage.get("peer",0))) as Node3D
	record.actor.response_look = player.global_position if player else Vector3.INF
	world.extras.stand(record,delta,record.look.title)


func _fight_won(peer: int) -> void:
	if not multiplayer.is_server() or int(cage.get("peer",0))!=peer or cage.get("phase","")!="fight":
		return
	var row: Array = Data.CAGE[int(cage.round)]
	cage.round = int(cage.round)+1
	cage.phase = "next"
	cage.since = world.clock.seconds()
	state.cage = maxi(int(state.cage),int(cage.round))
	world.market.reward(peer,int(row[4]),10+int(cage.round)*5,"%s besiegt" % row[0])
	_share(peer)


func _fight_lost(peer: int) -> void:
	if not multiplayer.is_server():
		return
	for record in world.extras.of(&"kuro_bear"):
		if int(record.data.foe)==peer and record.data.phase=="hunt":
			_bear_robs(peer)
	if int(cage.get("peer",0))==peer and cage.get("phase","")=="fight":
		_tell(peer,"K. o.! Der Käfig hat gewonnen.")
		_leave_cage(false)


func _leave_cage(_champion: bool) -> void:
	var peer: int = cage.peer
	world.extras.remove(int(cage.id))
	cage = {}
	if not multiplayer.get_peers().is_empty():
		_cage_shared.rpc(cage)
	if world.players.has_node(str(peer)):
		_send(peer,&"_stand_in_cage",[cage_at+Vector3(0,1.02,10.5),PI])
