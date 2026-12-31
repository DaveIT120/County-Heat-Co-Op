extends Node3D
## YouTube auf dem Fernseher zu Hause, für alle im Raum gleich. Der Host führt je Fernseher, was läuft (Möbel-Eintrag "tube").
## Einer der Zuschauer gibt den Takt an (er allein folgt der Playlist), die anderen ziehen nach: gleiches Video, gleiche Stelle.
## Ohne Zusatz (web_addon.gd) öffnet sich das Video bei allen im Raum im selben Moment im eigenen Browser, auf dem
## Fernseher steht das Vorschaubild. Mit Zusatz läuft es direkt auf dem Fernseher:
## Gezeigt wird immer der offizielle eingebettete Player, sichtbar und mit seiner Werbung. Wer weggeht, bei dem hält er an.
##
## Die Seite mit dem Player kommt von einem winzigen Server im Spiel, der nur auf diesem Rechner erreichbar ist (127.0.0.1).
## Befehle gehen als JavaScript hinein, der Stand kommt als POST zurück.

const Addon := preload("res://web_addon.gd")
const SIZE := Vector2i(640,360)
const NEAR := 10.5
const LEAVE := 13.0
const DRIFT := 2.5
const BEAT := 1.0
const WORDS := {2:"Mit der Adresse stimmt etwas nicht.",5:"Dieses Video läuft in diesem Player nicht.",100:"Das Video gibt es nicht mehr oder es ist privat.",
	101:"Der Besitzer erlaubt dieses Video nur auf YouTube selbst.",150:"Der Besitzer erlaubt dieses Video nur auf YouTube selbst.",153:"YouTube erkennt den Player nicht."}

var world: Node3D
## Bild des Browsers, gehört dem Fenster (tv_panel.gd)
var face := TextureRect.new()
var view: Node
## Was auf diesem Rechner gerade läuft: {key, id, prop}
var here := {}
## Letzte Meldung der eigenen Seite: {ready, video, index, pos, state, title, length, error}
var page := {}
var trouble := ""
var api := "https://www.youtube.com/iframe_api"
## Nur für Tests: Pfad -> [Art, Bytes]
var extra := {}
## Nur Host: "Haus/Nummer" -> {peer, seen}
var _leaders := {}
var _server := TCPServer.new()
var _links := []
var _speaker: AudioStreamPlayer3D
var _screen: StandardMaterial3D
var _tick := 0.0
var _beat := 0.0
var _seek_at := -100.0
var _sent := ""
var _gone := 0.0
var _skip := 0.0
## Ohne Zusatz: diese Runde ist hier schon offen ("Haus/Nummer/Runde"). opener kann ein Test ersetzen.
var _opened := {}
var opener := func(url: String) -> void: OS.shell_open(url)
var _picture: HTTPRequest
const LEAD := 3.0


func setup(host: Node3D) -> void:
	world = host
	name = "WebTv"
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.custom_minimum_size = Vector2(SIZE)
	face.size = Vector2(SIZE)


func addon() -> Node:
	return Addon.get_one(get_tree())


func reset_session() -> void:
	_stop()
	_leaders.clear()
	_opened.clear()


func _exit_tree() -> void:
	_stop()


# ---------------------------------------------------------------- Adresse

## Aus einer kopierten YouTube-Adresse wird {list, video}; {} wenn es keine ist.
static func parse(text: String) -> Dictionary:
	var clean := text.strip_edges()
	var found := {"list":"","video":""}
	if RegEx.create_from_string("^[A-Za-z0-9_-]{11}$").search(clean):
		found.video = clean
		return found
	if not RegEx.create_from_string("^(https?://)?((www|m|music)\\.)?(youtube\\.com|youtube-nocookie\\.com|youtu\\.be)/").search(clean):
		return {}
	var list := RegEx.create_from_string("[?&]list=([A-Za-z0-9_-]{2,64})(&|#|$)").search(clean)
	var video := RegEx.create_from_string("(?:[?&]v=|youtu\\.be/|/shorts/|/live/|/embed/)([A-Za-z0-9_-]{11})(?:[?&/#]|$)").search(clean)
	if list:
		found.list = list.get_string(1)
	if video:
		found.video = video.get_string(1)
	return found if found.list!="" or found.video!="" else {}


static func _proper(value: Variant, least: int, most: int) -> String:
	var text := str(value) if value is String or value is StringName else ""
	return text if text.length()>=least and text.length()<=most and RegEx.create_from_string("^[A-Za-z0-9_-]+$").search(text) else ""


# ---------------------------------------------------------------- Host: was läuft

## what: "set" {list, video} · "play" · "pause" · "next" · "prev" · "normal" · "off"
func order(key: String, id: int, what: String, data := {}) -> void:
	if multiplayer.is_server():
		_order(multiplayer.get_unique_id(),key,id,what,data)
	else:
		_ask_order.rpc_id(1,key,id,what,data)


@rpc("any_peer","call_remote","reliable")
func _ask_order(key: String, id: int, what: String, data: Dictionary) -> void:
	if multiplayer.is_server():
		_order(multiplayer.get_remote_sender_id(),key,id,what,data)


func _allowed(peer: int, entry: Dictionary, reach: float) -> bool:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	return player!=null and not entry.is_empty() and entry.item=="tv" and not entry.get("raw",false) and player.global_position.distance_to(entry.at)<reach


func _order(peer: int, key: String, id: int, what: String, data: Dictionary) -> void:
	var entry: Dictionary = world.home_use.find_entry(key,id)
	if not _allowed(peer,entry,LEAVE):
		return
	var tube: Dictionary = entry.get("tube",{})
	var slot := "%s/%d" % [key,id]
	match what:
		"set":
			var list := _proper(data.get("list",""),2,64)
			var video := _proper(data.get("video",""),11,11)
			if list=="" and video=="":
				return
			entry.on = true
			entry.tube = {"list":list,"video":video,"index":-1 if video!="" else 0,"pos":0.0,"stamp":world.clock.seconds(),"begin":world.clock.seconds(),"play":true,"title":"","round":int(tube.get("round",0))+1}
			_leaders[slot] = {"peer":peer,"seen":world.clock.seconds()}
		"normal":
			entry.on = true
			entry.erase("tube")
		"off":
			entry.on = false
		"play","pause":
			if tube.is_empty():
				return
			tube.pos = place(tube)
			tube.stamp = world.clock.seconds()
			tube.play = what=="play"
		"next","prev":
			if tube.is_empty():
				return
			var leader: int = int(_leaders.get(slot,{}).get("peer",peer))
			if leader==multiplayer.get_unique_id():
				_jump(key,id,what)
			elif leader in multiplayer.get_peers():
				_jump.rpc_id(leader,key,id,what)
			return
		_:
			return
	_tell_all(key,id,entry)


func _tell_all(key: String, id: int, entry: Dictionary) -> void:
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(key,id,bool(entry.get("on",false)),entry.get("tube",{}))


@rpc("authority","call_remote","reliable")
func _receive(key: String, id: int, on: bool, tube: Dictionary) -> void:
	var entry: Dictionary = world.home_use.find_entry(key,id)
	if entry.is_empty():
		return
	entry.on = on
	if tube.is_empty():
		entry.erase("tube")
	else:
		entry.tube = tube


@rpc("authority","call_remote","reliable")
func _jump(key: String, id: int, what: String) -> void:
	if here.get("key","")==key and int(here.get("id",0))==id:
		_do("skip(%d)" % (1 if what=="next" else -1))


## Wo das Video jetzt stehen sollte.
func place(tube: Dictionary) -> float:
	# Schaut niemand zu, bleibt es stehen: mehr als ein paar Sekunden wird nicht vorgerechnet.
	return maxf(0.0,float(tube.get("pos",0.0))+(clampf(world.clock.seconds()-float(tube.get("stamp",0.0)),0.0,6.0) if tube.get("play",false) else 0.0))


## Jeder Zuschauer meldet sich jede Sekunde. Nur die Meldung des Taktgebers zählt; fällt er aus, übernimmt der Nächste.
@rpc("any_peer","call_remote","unreliable_ordered")
func _report(key: String, id: int, turn: int, now: Dictionary) -> void:
	if multiplayer.is_server():
		_heard(multiplayer.get_remote_sender_id(),key,id,turn,now)


func _heard(peer: int, key: String, id: int, turn: int, now: Dictionary) -> void:
	var entry: Dictionary = world.home_use.find_entry(key,id)
	var tube: Dictionary = entry.get("tube",{})
	if tube.is_empty() or turn!=int(tube.get("round",0)) or not _allowed(peer,entry,LEAVE+2.0):
		return
	var slot := "%s/%d" % [key,id]
	var clock: float = world.clock.seconds()
	var leader: Dictionary = _leaders.get(slot,{})
	if leader.is_empty() or int(leader.peer)!=peer and clock-float(leader.seen)>3.5:
		leader = {"peer":peer,"seen":clock}
		_leaders[slot] = leader
	if int(leader.peer)!=peer:
		return
	leader.seen = clock
	var video := _proper(now.get("video",""),11,11)
	var state := int(now.get("state",-1)) if now.get("state") is int else -1
	if video=="" or state not in [1,2]:
		return
	var spot: Variant = now.get("pos")
	tube.video = video
	tube.index = clampi(int(now.get("index",0)),0,5000) if now.get("index") is int else 0
	tube.title = str(now.get("title","")).left(90)
	if tube.play and state==1 and spot is float and is_finite(spot):
		tube.pos = maxf(0.0,spot)
		tube.stamp = clock
	if not multiplayer.get_peers().is_empty():
		_follow.rpc(key,id,int(tube.round),tube.video,tube.index,tube.pos,bool(tube.play),tube.title,peer)
	_know(key,id,peer)


@rpc("authority","call_remote","unreliable_ordered")
func _follow(key: String, id: int, turn: int, video: String, index: int, pos: float, play: bool, title: String, leader: int) -> void:
	var tube: Dictionary = world.home_use.find_entry(key,id).get("tube",{})
	if int(tube.get("round",-1))!=turn:
		return
	tube.video = video
	tube.index = index
	tube.pos = pos
	tube.stamp = world.clock.seconds()
	tube.play = play
	tube.title = title
	_know(key,id,leader)


## Wer am Fernseher vor mir den Takt angibt.
var _lead := 0


func _know(key: String, id: int, leader: int) -> void:
	if here.get("key","")==key and int(here.get("id",0))==id:
		_lead = leader


func leading() -> bool:
	return _lead==multiplayer.get_unique_id()


# ---------------------------------------------------------------- Auf diesem Rechner

func _process(delta: float) -> void:
	if not world or not world.in_game:
		if view:
			_stop()
		return
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.25
		_choose()
	if not is_instance_valid(view):
		return
	_serve()
	_beat -= delta
	if _beat<=0.0 and page.get("ready",false):
		_beat = BEAT
		_keep_up()


## Der nächste eingeschaltete Fernseher mit YouTube, vor dem man steht.
func _choose() -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	var best := {}
	var gap := NEAR
	if player and player.health>0 and not get_tree().paused and (DisplayServer.get_name()=="headless" or DisplayServer.window_get_mode()!=DisplayServer.WINDOW_MODE_MINIMIZED):
		for prop: Node3D in get_tree().get_nodes_in_group("home_furniture"):
			if str(prop.get_meta("furniture_item",""))!="tv":
				continue
			var way := prop.global_position-player.global_position
			var same: bool = is_instance_valid(here.get("prop")) and here.prop==prop
			var far := way.length()-(LEAVE-NEAR if same else 0.0)
			if absf(way.y)>2.4 or far>=gap:
				continue
			var key := str(prop.get_meta("furniture_key",""))
			var id := int(prop.get_meta("furniture_id",0))
			var entry: Dictionary = world.home_use.find_entry(key,id)
			if entry.get("on",false) and not entry.get("tube",{}).is_empty():
				gap = far
				best = {"key":key,"id":id,"prop":prop}
	if not best.is_empty() and addon().state!=Addon.READY:
		_open_outside(best)
		return
	if best.is_empty():
		if not here.is_empty():
			# Kurz draußen: nur anhalten. Wer länger wegbleibt, für den wird der Browser geschlossen.
			if _gone==0.0:
				_do("hold()")
				if is_instance_valid(_speaker):
					_speaker.stream_paused = true
			_gone += 0.25
			if _gone>15.0 or world.home_use.find_entry(here.key,here.id).get("tube",{}).is_empty() or not world.home_use.find_entry(here.key,here.id).get("on",false):
				_stop()
		return
	if _gone>0.0:
		_gone = 0.0
		_seek_at = -100.0
		if is_instance_valid(_speaker):
			_speaker.stream_paused = false
	if here.get("prop")!=best.prop:
		_stop()
		_start(best)
	_hear()


## Adresse aus geprüften Kennungen, nie aus dem, was ein Mitspieler geschickt hat.
static func address(tube: Dictionary, at: float) -> String:
	var video := _proper(tube.get("video",""),11,11)
	var list := _proper(tube.get("list",""),2,64)
	var url := "https://www.youtube.com/watch?v=%s" % video if video!="" else "https://www.youtube.com/playlist?list=%s" % list
	if video!="" and list!="":
		url += "&list=%s" % list
	return url+("&t=%ds" % floori(at) if video!="" and at>=5.0 else "")


## Alle im Raum öffnen dasselbe zum selben Zeitpunkt der gemeinsamen Uhr.
func _open_outside(best: Dictionary) -> void:
	var tube: Dictionary = world.home_use.find_entry(best.key,best.id).tube
	var mark := "%s/%d/%d" % [best.key,best.id,int(tube.round)]
	var since: float = world.clock.seconds()-float(tube.get("begin",tube.stamp))
	if _opened.has(mark) or since<LEAD:
		return
	_opened[mark] = true
	_cover(best.prop,tube)
	# Wer erst Stunden später hereinkommt, bekommt nicht ungefragt ein Fenster.
	if since>1800.0:
		return
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.gear.notice("YouTube öffnet sich in deinem Browser.")
	opener.call(address(tube,since-LEAD))


## Vorschaubild auf den Fernseher.
func _cover(prop: Node3D, tube: Dictionary) -> void:
	var video := _proper(tube.get("video",""),11,11)
	if video=="" or DisplayServer.get_name()=="headless":
		return
	if is_instance_valid(_picture):
		_picture.queue_free()
	_picture = HTTPRequest.new()
	_picture.body_size_limit = 1<<20
	add_child(_picture)
	_picture.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		var image := Image.new()
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200 or image.load_jpg_from_buffer(body)!=OK or not is_instance_valid(prop):
			return
		var plane := prop.get_node_or_null("Screen") as MeshInstance3D
		if plane:
			var paint := StandardMaterial3D.new()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.albedo_texture = ImageTexture.create_from_image(image)
			plane.material_override = paint)
	_picture.request("https://i.ytimg.com/vi/%s/hqdefault.jpg" % video)


func _start(best: Dictionary) -> void:
	var core := addon()
	if core.state!=Addon.READY or core.distrusted():
		return
	if not _server.is_listening() and _server.listen(0,"127.0.0.1")!=OK:
		trouble = "Der kleine Server im Spiel startet nicht."
		return
	page = {}
	trouble = ""
	_sent = ""
	view = core.browser("http://127.0.0.1:%d/" % _server.get_local_port(),face)
	if not view:
		trouble = core.note
		return
	here = best
	view.on_page_loaded.connect(_loaded)
	_speaker = AudioStreamPlayer3D.new()
	_speaker.name = "Fernsehton"
	var sound := AudioStreamGenerator.new()
	sound.mix_rate = 48000
	sound.buffer_length = 0.25
	_speaker.stream = sound
	_speaker.bus = &"Musik" if AudioServer.get_bus_index(&"Musik")>=0 else &"Master"
	_speaker.unit_size = 3.4
	_speaker.max_distance = 17.0
	_speaker.max_db = 0.0
	_speaker.position.y = 0.35
	(best.prop as Node3D).add_child(_speaker)
	_speaker.play()
	view.set_audio_stream(_speaker.get_stream_playback())
	loudness(float(Addon.setting("laut",0.7)))
	_show()


func _show() -> void:
	var prop: Node3D = here.prop
	var plane := prop.get_node_or_null("Screen") as MeshInstance3D
	if not plane:
		return
	_screen = StandardMaterial3D.new()
	_screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen.albedo_texture = view.get_texture()
	plane.material_override = _screen


## Wer im Player auf einen Link klickt, landet auf einer anderen Seite: zurück zum Player.
func _loaded(_code: Variant = null, _view: Variant = null) -> void:
	if is_instance_valid(view) and not str(view.get_url()).begins_with("http://127.0.0.1:%d/" % _server.get_local_port()):
		page = {}
		_sent = ""
		view.load_url("http://127.0.0.1:%d/" % _server.get_local_port())


func _stop() -> void:
	if is_instance_valid(view):
		view.close()
		if view.get_parent():
			view.get_parent().remove_child(view)
		view.queue_free()
		addon().rest()
	view = null
	if is_instance_valid(_speaker):
		_speaker.queue_free()
	if is_instance_valid(here.get("prop")):
		var plane: Node = here.prop.get_node_or_null("Screen")
		if plane and plane.material_override==_screen:
			plane.material_override = world.home_use._screen
	for link in _links:
		link.peer.disconnect_from_host()
	_links.clear()
	_server.stop()
	face.texture = null
	here = {}
	page = {}
	_gone = 0.0


## Leiser und dumpfer, wenn eine Wand dazwischen ist.
func _hear() -> void:
	if not is_instance_valid(_speaker) or not get_viewport().get_camera_3d():
		return
	var ear := get_viewport().get_camera_3d().global_position
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_speaker.global_position-here.prop.global_basis.z*0.35,ear,1,[here.prop.get_rid()] if here.prop is CollisionObject3D else []))
	var free: bool = hit.is_empty() or hit.position.distance_to(ear)<0.9
	_speaker.attenuation_filter_cutoff_hz = 9000.0 if free else 900.0
	_speaker.volume_db = linear_to_db(maxf(0.001,_loud))+(0.0 if free else -7.0)


var _loud := 0.7


func loudness(value: float) -> void:
	_loud = clampf(value,0.0,1.0)
	if is_instance_valid(_speaker):
		_speaker.volume_db = linear_to_db(maxf(0.001,_loud))


## Eigener Player gegen das, was der Host sagt.
func _keep_up() -> void:
	if here.is_empty() or _gone>0.0:
		return
	var tube: Dictionary = world.home_use.find_entry(here.key,here.id).get("tube",{})
	if tube.is_empty():
		return
	var mark := str(tube.round)
	var now := Time.get_ticks_msec()*0.001
	if _sent!=mark:
		_sent = mark
		_seek_at = now
		_lead = 0
		trouble = ""
		_do("open(%s)" % JSON.stringify({"list":tube.list,"video":tube.video,"index":tube.index,"pos":place(tube),"play":tube.play}))
		return
	var state := int(page.get("state",-1))
	if int(page.get("error",0))!=0:
		trouble = WORDS.get(int(page.error),"YouTube meldet Fehler %d." % int(page.error))
		if leading() and tube.list!="" and now>_skip:
			_skip = now+6.0
			_do("skip(1)")
	else:
		trouble = ""
		var other: bool = page.get("video","")!="" and page.video!=tube.video
		if tube.play!=(state!=2) and state in [1,2]:
			_do("play()" if tube.play else "hold()")
		elif not leading() and tube.video!="" and _lead!=0 and now-_seek_at>5.0:
			if other:
				_seek_at = now
				_do("go(%s,%d,%f)" % [JSON.stringify(tube.video),int(tube.index),place(tube)])
			elif state==1 and absf(float(page.get("pos",0.0))+(now-float(page.get("at",now)))-place(tube))>DRIFT:
				_seek_at = now
				_do("seek(%f)" % place(tube))
	var report := {"video":page.get("video",""),"index":int(page.get("index",0)),"pos":float(page.get("pos",0.0))+(now-float(page.get("at",now)) if state==1 else 0.0),"state":state,"title":page.get("title","")}
	if multiplayer.is_server():
		_heard(multiplayer.get_unique_id(),here.key,here.id,int(tube.round),report)
	else:
		_report.rpc_id(1,here.key,here.id,int(tube.round),report)


func _do(code: String) -> void:
	if is_instance_valid(view) and page.get("ready",false):
		view.execute_javascript("window.tv&&tv.%s" % code)


# ---------------------------------------------------------------- Maus auf dem großen Bild (tv_panel.gd)

func mouse(event: InputEvent, scale_by: Vector2) -> void:
	if not is_instance_valid(view):
		return
	if event is InputEventMouse:
		view.set_mouse_moved(int(event.position.x*scale_by.x),int(event.position.y*scale_by.y))
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			view.set_mouse_left_down()
		else:
			view.set_mouse_left_up()


# ---------------------------------------------------------------- Server im Spiel

func _serve() -> void:
	while _server.is_connection_available():
		_links.append({"peer":_server.take_connection(),"data":PackedByteArray(),"since":Time.get_ticks_msec()})
	for i in range(_links.size()-1,-1,-1):
		var link: Dictionary = _links[i]
		var peer: StreamPeerTCP = link.peer
		peer.poll()
		if peer.get_status()!=StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec()-int(link.since)>8000:
			_links.remove_at(i)
			continue
		var count := peer.get_available_bytes()
		if count>0:
			link.data.append_array(peer.get_data(count)[1])
		if link.data.size()>65536 or _answer(peer,link.data):
			peer.disconnect_from_host()
			_links.remove_at(i)


func _answer(peer: StreamPeerTCP, data: PackedByteArray) -> bool:
	var text := data.get_string_from_utf8()
	var end := text.find("\r\n\r\n")
	if end<0:
		return false
	var head := text.left(end)
	var length := 0
	for row in head.split("\r\n"):
		if row.to_lower().begins_with("content-length:"):
			length = int(row.get_slice(":",1))
	var body_at := head.to_utf8_buffer().size()+4
	if data.size()<body_at+length:
		return false
	var path := head.get_slice(" ",1).get_slice("?",0)
	var kind := "text/html; charset=utf-8"
	var out := PackedByteArray()
	var code := "200 OK"
	if head.begins_with("POST /stand"):
		var news: Variant = JSON.parse_string(data.slice(body_at,body_at+length).get_string_from_utf8())
		if news is Dictionary:
			_news(news)
	elif path=="/":
		out = PAGE.replace("%API%",api).to_utf8_buffer()
	elif extra.has(path):
		kind = extra[path][0]
		out = extra[path][1]
	else:
		code = "404 Not Found"
	peer.put_data(("HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nReferrer-Policy: strict-origin-when-cross-origin\r\nConnection: close\r\n\r\n" % [code,kind,out.size()]).to_utf8_buffer())
	if not out.is_empty():
		peer.put_data(out)
	return true


func _news(news: Dictionary) -> void:
	page = {"ready":bool(news.get("ready",false)),"video":_proper(news.get("video",""),11,11),"index":int(news.get("index",0)),"pos":float(news.get("pos",0.0)),
		"state":int(news.get("state",-1)),"title":str(news.get("title","")).left(90),"length":float(news.get("length",0.0)),"error":int(news.get("error",0)),"at":Time.get_ticks_msec()*0.001}


const PAGE := """<!DOCTYPE html><html lang="de"><meta charset="utf-8"><title>Fernseher</title>
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{width:100vw;height:100vh;border:0}</style><div id="p"></div><script>
let y=null,ok=false,err=0,late=null;
const say=()=>{let s={ready:ok,error:err};if(ok){let d=(y.getVideoData&&y.getVideoData())||{};
 s.video=d.video_id||'';s.title=d.title||'';s.state=y.getPlayerState();s.pos=y.getCurrentTime()||0;s.length=y.getDuration()||0;s.index=Math.max(0,y.getPlaylistIndex()||0)}
 fetch('/stand',{method:'POST',body:JSON.stringify(s)}).catch(()=>{})};
const after=(t,play)=>{late={t:t,play:play}};
window.tv={
 open(o){err=0;after(o.pos,o.play);if(o.list)y.loadPlaylist({listType:'playlist',list:o.list,index:Math.max(0,o.index),startSeconds:o.pos});else y.loadVideoById(o.video,o.pos);
  tv.want=o.list&&o.video?{v:o.video,t:o.pos}:null},
 go(v,i,t){err=0;let l=y.getPlaylist()||[];let k=l[i]===v?i:l.indexOf(v);if(k>=0){y.playVideoAt(k);after(t,true)}else y.loadVideoById(v,t)},
 seek(t){y.seekTo(t,true)},play(){y.playVideo()},hold(){y.pauseVideo()},
 skip(d){err=0;d>0?y.nextVideo():y.previousVideo()}};
function onYouTubeIframeAPIReady(){y=new YT.Player('p',{width:'100%',height:'100%',playerVars:{autoplay:1,playsinline:1,rel:0,hl:'de',origin:location.origin},events:{
 onReady(){ok=true;say()},
 onStateChange(e){if(e.data===1){err=0;
   if(tv.want){let l=y.getPlaylist()||[],k=l.indexOf(tv.want.v),w=tv.want;tv.want=null;if(k>=0&&k!==y.getPlaylistIndex()){after(w.t,true);y.playVideoAt(k);return}
     if(k<0&&(y.getVideoData()||{}).video_id!==w.v){y.loadVideoById(w.v,w.t);return}}
   if(late){let l=late;late=null;if(l.t>2&&Math.abs(y.getCurrentTime()-l.t)>2)y.seekTo(l.t,true);if(!l.play)y.pauseVideo()}}
  say()},
 onError(e){err=e.data;say()}}})}
let s=document.createElement('script');s.src='%API%';s.onerror=()=>{err=-1;say()};document.head.append(s);setInterval(say,700);
</script></html>"""
