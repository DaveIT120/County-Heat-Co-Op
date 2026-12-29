extends Node
## Online-Koop über Räume, ohne Hamachi und ohne eigenen Server. Der Host bekommt einen Raumcode, die anderen geben ihn ein.
##
## 1. Beide fragen einen STUN-Server, unter welcher Adresse ihr Router sie nach außen zeigt.
## 2. Über öffentliche MQTT-Vermittler tauschen sie diese Adressen aus, verschlüsselt mit dem Raumcode (AES + HMAC).
## 3. Beide schicken gleichzeitig Pakete los. Dadurch öffnen beide Router den Weg, und ENet verbindet direkt.
## Zusätzlich bittet der Host seinen Router per UPnP um eine Portfreigabe und bietet seine IPv6-Adresse an.
## Gespielt wird immer direkt zwischen den Rechnern, der Vermittler sieht nur ein paar verschlüsselte Zeilen.
## Lokaler Koop (IP-Adresse, LAN, Hamachi) geht unverändert über coop.gd.

signal changed

const Version := preload("res://game_version.gd")
const Mqtt := preload("res://mqtt_client.gd")
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const STUN := [["stun.l.google.com",19302],["stun.cloudflare.com",3478],["stun1.l.google.com",19302]]
## Mehrere Vermittler gleichzeitig, falls einer ausfällt. Die Inhalte sind schon verschlüsselt, darum darf es zur Not auch ohne TLS gehen.
const BROKERS := [["broker.hivemq.com",8883,1883],["broker.emqx.io",8883,1883],["test.mosquitto.org",8886,1883]]
const ROOT := "countyheatcoop/v1/"
const HOST_PORT := 7000
const TRY_SECONDS := 6.0
const LIST_SECONDS := 100.0

enum {IDLE, HOSTING, ASKING, DIALING, JOINED}
var state := IDLE
var code := ""
var status := ""
## Aus = nur wer den Code bekommt, kann beitreten. An = der Raum samt Code steht öffentlich in der Raumliste.
var listed := false
## Raumliste: Kennung -> {name, players, most, version, code, seen}
var rooms := {}

var world: Node
var _links: Array = []
var _browsing := false
var _key := PackedByteArray()
var _me := ""
var _outside := {}
var _port := 0
var _upnp_thread: Thread
var _upnp_ok := false
var _punch := {}
var _punch_at := 0
var _alive_at := 0
var _announce_at := 0
var _asked_at := 0
var _give_up := 0
var _dial: Array = []
var _dial_until := 0
var _entered := false
var _seen := {}
var _resolved := {}


func setup(owner: Node) -> void:
	world = owner
	name = "OnlineRooms"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_me = "%08x" % randi()


## Tests biegen Vermittler und STUN um: ONLINE_TEST=mqtt_port,stun_port[,adresse]. Ohne Adresse läuft alles auf einem Rechner.
static func _test(part: int) -> String:
	var test := OS.get_environment("ONLINE_TEST")
	return test.get_slice(",",part) if test.get_slice_count(",")>part else ""


func _brokers() -> Array:
	return [[_test(2) if _test(2)!="" else "127.0.0.1",0,int(_test(0))]] if _test(0)!="" else BROKERS


func _stun_servers() -> Array:
	return [[_test(2) if _test(2)!="" else "127.0.0.1",int(_test(1))]] if _test(0)!="" else STUN


func _one_machine() -> bool:
	return _test(0)!="" and _test(2)==""


# ---------------------------------------------------------------- Bedienung

func create() -> void:
	if state!=IDLE:
		return
	_say("Raum wird geöffnet …")
	state = HOSTING
	code = ""
	for i in 8:
		code += LETTERS[randi()%LETTERS.length()]
	_derive()
	_port = _free_port(HOST_PORT)
	_outside = await _ask_stun(_port)
	if state!=HOSTING:
		return
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(_port,world.MAX_PLAYERS-1,2)
	if result!=OK:
		state = IDLE
		_say("UDP-Port %d lässt sich nicht öffnen (%s)." % [_port,error_string(result)])
		return
	_upnp_ok = false
	if _test(0)=="":
		_upnp_thread = Thread.new()
		_upnp_thread.start(_open_router.bind(_port))
	_punch_at = 0
	_alive_at = 0
	_announce_at = 0
	world._host(peer)
	_connect_brokers()
	_subscribe(_topic("host"))
	_say("Raum offen. Code an die Mitspieler schicken: %s" % pretty())


func join(text: String) -> void:
	if state!=IDLE:
		return
	code = clean(text)
	if code.length()!=8:
		_say("Der Raumcode hat acht Zeichen, zum Beispiel K7QM-P2XD.")
		return
	state = ASKING
	_give_up = Time.get_ticks_msec()+30000
	# Erst anklopfen, wenn die eigene Adresse bekannt ist.
	_asked_at = _give_up+60000
	_derive()
	_say("Raum %s wird gesucht …" % pretty())
	_port = _free_port(HOST_PORT+1+randi()%400)
	_outside = await _ask_stun(_port)
	if state!=ASKING:
		return
	_connect_brokers()
	_subscribe(_topic("guest/"+_me))
	_give_up = Time.get_ticks_msec()+20000
	_asked_at = 0


func leave() -> void:
	if state==HOSTING and code!="":
		_publish(_card_topic(),PackedByteArray(),true)
	if state==HOSTING and _upnp_ok:
		var gone := Thread.new()
		gone.start(_close_router.bind(_port))
		_closing.append(gone)
	state = IDLE
	code = ""
	_punch.clear()
	_dial.clear()
	_seen.clear()
	if not _browsing:
		_drop_links()
	else:
		_links = _links.filter(func(link): return link.state!=Mqtt.DEAD)
	changed.emit()


## Raumliste ansehen, solange das Menü offen ist.
func browse(on: bool) -> void:
	if _browsing==on:
		return
	_browsing = on
	if on:
		_connect_brokers()
		_subscribe(ROOT+"rooms/+")
	else:
		rooms.clear()
		for link in _links:
			link.unsubscribe(ROOT+"rooms/+")
		if state in [IDLE,JOINED]:
			_drop_links()


func pretty() -> String:
	return code.left(4)+"-"+code.substr(4)


static func clean(text: String) -> String:
	var out := ""
	for letter in text.to_upper():
		if letter in LETTERS:
			out += letter
	return out


func _say(text: String) -> void:
	status = text
	if world.status:
		world.status.text = text
	changed.emit()


func _free_port(from: int) -> int:
	for port in range(from,from+40):
		var probe := PacketPeerUDP.new()
		if probe.bind(port)==OK:
			probe.close()
			return port
	return from


# ---------------------------------------------------------------- Eigene Adresse

## Fragt mehrere Server vom selben Port aus. {ip, port, strict}: strict = der Router vergibt je Ziel einen anderen Port.
func _ask_stun(port: int) -> Dictionary:
	var socket := PacketPeerUDP.new()
	if socket.bind(port)!=OK:
		return {}
	var answers := []
	var token := Crypto.new().generate_random_bytes(12)
	var servers := []
	for server in _stun_servers():
		var ip := await _resolve(server[0])
		if ip!="":
			servers.append([ip,server[1]])
	var ask := PackedByteArray([0,1,0,0,0x21,0x12,0xA4,0x42])+token
	var until := Time.get_ticks_msec()+2600
	var again := 0
	while Time.get_ticks_msec()<until and answers.size()<mini(2,servers.size()):
		if Time.get_ticks_msec()>=again:
			again = Time.get_ticks_msec()+500
			for server in servers:
				socket.set_dest_address(server[0],server[1])
				socket.put_packet(ask)
		while socket.get_available_packet_count()>0:
			var packet := socket.get_packet()
			var found := read_stun(packet,token)
			if not found.is_empty() and not answers.any(func(old): return old.from==socket.get_packet_ip()):
				found.from = socket.get_packet_ip()
				answers.append(found)
		await get_tree().process_frame
	socket.close()
	if answers.is_empty():
		return {}
	return {"ip":answers[0].ip,"port":answers[0].port,"strict":answers.size()>1 and answers[0].port!=answers[1].port,"stun":servers[0]}


static func read_stun(packet: PackedByteArray, token: PackedByteArray) -> Dictionary:
	if packet.size()<20 or packet[0]!=1 or packet[1]!=1 or packet.slice(8,20)!=token:
		return {}
	var at := 20
	while at+4<=packet.size():
		var kind := packet[at]<<8|packet[at+1]
		var size := packet[at+2]<<8|packet[at+3]
		if kind in [0x0020,0x0001] and size>=8 and at+12<=packet.size() and packet[at+5]==1:
			var mask := PackedByteArray([0x21,0x12,0xA4,0x42] if kind==0x0020 else [0,0,0,0])
			var port: int = (packet[at+6]^mask[0])<<8|(packet[at+7]^mask[1])
			return {"ip":"%d.%d.%d.%d" % [packet[at+8]^mask[0],packet[at+9]^mask[1],packet[at+10]^mask[2],packet[at+11]^mask[3]],"port":port}
		at += 4+size+(4-size%4)%4
	return {}


func _resolve(host_name: String) -> String:
	if host_name.is_valid_ip_address():
		return host_name
	if _resolved.has(host_name):
		return _resolved[host_name]
	var job := IP.resolve_hostname_queue_item(host_name,IP.TYPE_IPV4)
	var until := Time.get_ticks_msec()+4000
	while IP.get_resolve_item_status(job)==IP.RESOLVER_STATUS_WAITING and Time.get_ticks_msec()<until:
		await get_tree().process_frame
	var ip := IP.get_resolve_item_address(job) if IP.get_resolve_item_status(job)==IP.RESOLVER_STATUS_DONE else ""
	IP.erase_resolve_item(job)
	if ip!="":
		_resolved[host_name] = ip
	return ip


## Wege zu diesem Rechner: [ip, port, Art]. Höchstens acht, die von außen zuerst (Rechner mit VPN und Containern haben viele Adressen).
func _ways() -> Array:
	var ways := []
	if not _outside.is_empty():
		ways.append([_outside.ip,_outside.port,"nat"])
		if _upnp_ok and int(_outside.port)!=_port:
			ways.append([_outside.ip,_port,"upnp"])
	if _one_machine():
		ways.append(["127.0.0.1",_port,"lan"])
	var near := []
	var six := []
	for ip in IP.get_local_addresses():
		if "." in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			# Heimnetze zuerst, danach VPN und virtuelle Netze.
			if ip.begins_with("192.168."):
				near.push_front([ip,_port,"lan"])
			else:
				near.append([ip,_port,"lan"])
		elif ":" in ip and (ip.begins_with("2") or ip.begins_with("3")):
			six.append([ip,_port,"v6"])
	return ways+near.slice(0,3)+six.slice(0,2)


# ---------------------------------------------------------------- Portfreigabe im Router (eigener Faden, dauert Sekunden)

var _closing: Array[Thread] = []


func _open_router(port: int) -> bool:
	var router := UPNP.new()
	if router.discover(2500,2,"InternetGatewayDevice")!=UPNP.UPNP_RESULT_SUCCESS or not router.get_gateway() or not router.get_gateway().is_valid_gateway():
		return false
	return router.add_port_mapping(port,port,"County Heat Co-Op","UDP",14400)==UPNP.UPNP_RESULT_SUCCESS


func _close_router(port: int) -> void:
	var router := UPNP.new()
	if router.discover(2000,2,"InternetGatewayDevice")==UPNP.UPNP_RESULT_SUCCESS and router.get_gateway() and router.get_gateway().is_valid_gateway():
		router.delete_port_mapping(port,"UDP")


func _exit_tree() -> void:
	# Die Freigabe im Router läuft von selbst ab; beim Beenden nicht noch Sekunden darauf warten.
	_upnp_ok = false
	leave()
	_drop_links()
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
	for thread in _closing:
		thread.wait_to_finish()


# ---------------------------------------------------------------- Vermittler

func _connect_brokers() -> void:
	if not _links.is_empty():
		return
	for broker in _brokers():
		var link := Mqtt.new()
		link.set_meta("broker",broker)
		if state==HOSTING:
			link.will_topic = _card_topic()
		link.message.connect(_heard)
		if int(broker[1])>0:
			link.open(broker[0],broker[1],true)
		else:
			link.open(broker[0],broker[2],false)
		_links.append(link)


## Verbindung weg: neu wählen, abwechselnd verschlüsselt und über den offenen Port. Die Zeilen selbst sind ohnehin verschlüsselt.
func _reopen(old: RefCounted) -> RefCounted:
	var broker: Array = old.get_meta("broker")
	var link := Mqtt.new()
	link.set_meta("broker",broker)
	link.set_meta("tries",int(old.get_meta("tries",0))+1 if not old.greeted else 1)
	link.will_topic = _card_topic() if state==HOSTING else ""
	link._topics = old._topics
	link.message.connect(_heard)
	var secure: bool = int(broker[1])>0 and not old.secure
	link.open(broker[0],broker[1] if secure else broker[2],secure)
	return link


func _drop_links() -> void:
	for link in _links:
		link.close()
	_links.clear()


func _subscribe(topic: String) -> void:
	for link in _links:
		link.subscribe(topic)


func _publish(topic: String, payload: PackedByteArray, keep := false) -> void:
	for link in _links:
		link.publish(topic,payload,keep)


func _derive() -> void:
	var value := ("countyheat:"+code).to_utf8_buffer()
	for i in 3000:
		var sum := HashingContext.new()
		sum.start(HashingContext.HASH_SHA256)
		sum.update(value)
		value = sum.finish()
	_key = value


func _topic(tail: String) -> String:
	return ROOT+"r/"+(_key.hex_encode()+"topic").sha256_text().left(24)+"/"+tail


func _card_topic() -> String:
	return ROOT+"rooms/"+(_key.hex_encode()+"card").sha256_text().left(16)


func _seal(data: Dictionary) -> PackedByteArray:
	var crypto := Crypto.new()
	var iv := crypto.generate_random_bytes(16)
	var text := JSON.stringify(data).to_utf8_buffer()
	var fill := 16-text.size()%16
	for i in fill:
		text.append(fill)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT,_key,iv)
	var body := iv+aes.update(text)
	aes.finish()
	return crypto.hmac_digest(HashingContext.HASH_SHA256,_key,body)+body


func _unseal(raw: PackedByteArray) -> Dictionary:
	if raw.size()<64 or (raw.size()-48)%16!=0:
		return {}
	var body := raw.slice(32)
	var crypto := Crypto.new()
	if not crypto.constant_time_compare(raw.slice(0,32),crypto.hmac_digest(HashingContext.HASH_SHA256,_key,body)):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT,_key,body.slice(0,16))
	var text := aes.update(body.slice(16))
	aes.finish()
	var fill := text[-1]
	if fill<1 or fill>16:
		return {}
	var data = JSON.parse_string(text.slice(0,text.size()-fill).get_string_from_utf8())
	return data if data is Dictionary else {}


func _heard(topic: String, payload: PackedByteArray) -> void:
	if topic.begins_with(ROOT+"rooms/"):
		var id := topic.get_slice("/",3)
		var card = JSON.parse_string(payload.get_string_from_utf8()) if payload.size()>0 and payload.size()<600 else null
		if card is Dictionary and str(card.get("code","")).length()==8 and Time.get_unix_time_from_system()-float(card.get("at",0))<LIST_SECONDS:
			rooms[id] = {"name":str(card.get("name","Raum")).left(28),"players":int(card.get("players",1)),"most":int(card.get("most",3)),
				"version":str(card.get("version","?")).left(16),"code":clean(str(card.code)),"at":float(card.at)}
		else:
			rooms.erase(id)
		changed.emit()
		return
	var data := _unseal(payload)
	if data.is_empty() or _seen.has(data.get("id","")):
		return
	_seen[data.id] = true
	if state==HOSTING and topic==_topic("host"):
		_answer(data)
	elif state==ASKING and topic==_topic("guest/"+_me):
		_answered(data)


func _letter(data: Dictionary) -> PackedByteArray:
	data.id = "%08x%08x" % [randi(),randi()]
	data.merge(Version.card())
	return _seal(data)


## Host: Jemand kennt den Code. Passt die Version und ist Platz, klopft der Host bei ihm an und schickt seine Adressen.
func _answer(data: Dictionary) -> void:
	var guest := str(data.get("from","")).left(8)
	if not guest.is_valid_hex_number() or not data.get("ways") is Array:
		return
	var refusal := Version.clash(data)
	if refusal=="" and multiplayer.get_peers().size()>=world.MAX_PLAYERS-1:
		refusal = "Der Raum ist voll."
	if refusal=="":
		for way in data.ways.slice(0,8):
			if way is Array and way.size()>=2 and str(way[0]).is_valid_ip_address() and int(way[1])>0 and int(way[1])<65536 and _punch.size()<16:
				_punch["%s|%d" % [way[0],int(way[1])]] = [str(way[0]),int(way[1]),Time.get_ticks_msec()+40000]
		_say("%s klopft an …" % str(data.get("name","Mitspieler")).left(28))
	else:
		_say("%s konnte nicht beitreten: %s" % [str(data.get("name","Mitspieler")).left(28),refusal])
	_publish(_topic("guest/"+guest),_letter({"ways":_ways(),"no":refusal,"outside":_outside.get("ip","")}))


func _answered(data: Dictionary) -> void:
	if str(data.get("no",""))!="":
		var why := str(data.no)
		leave()
		_say("Beitreten nicht möglich: "+why)
		return
	var near: bool = _outside.get("ip","-")==str(data.get("outside","+")) or _one_machine()
	var six := _ways().any(func(way): return way[2]=="v6")
	_dial.clear()
	for kind in ["lan","upnp","nat","v6"]:
		for way in data.get("ways",[]):
			if way is Array and way.size()>=3 and way[2]==kind and str(way[0]).is_valid_ip_address() and (kind!="lan" or near) and (kind!="v6" or six):
				_dial.append([str(way[0]),int(way[1]),kind])
	_dial = _dial.slice(0,8)
	_entered = false
	if _dial.is_empty():
		leave()
		_say("Der Host ist von außen nicht erreichbar. Siehe Hinweise unter „Lokaler Koop“.")
		return
	state = DIALING
	_next_way()


func _next_way() -> void:
	if _dial.is_empty():
		var strict: bool = _outside.get("strict",false)
		world._return_home()
		leave()
		world.open_lobby()
		_say("Keine direkte Verbindung möglich%s. Tipp: Der andere soll den Raum erstellen, oder einer geht kurz über einen Handy-Hotspot bzw. schaltet UPnP im Router ein." % (" (dein Router lässt es nicht zu)" if strict else ""))
		return
	var way: Array = _dial.pop_front()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(way[0],way[1],2,0,0,_port)!=OK:
		_next_way()
		return
	_dial_until = Time.get_ticks_msec()+(2500 if way[2]=="lan" else int(TRY_SECONDS*1000.0))
	if _entered:
		multiplayer.multiplayer_peer = peer
	else:
		_entered = true
		world._join(peer,"Raum %s" % pretty())
	_say("Verbinde mit Raum %s …" % pretty())


## coop.gd fragt: Kümmert sich die Raumsuche noch selbst um eine fehlgeschlagene Verbindung?
func still_trying() -> bool:
	if state!=DIALING:
		return false
	_dial_until = 0
	return true


func connected() -> void:
	if state==DIALING:
		state = JOINED
		_dial.clear()
		if not _browsing:
			_drop_links()


func online() -> bool:
	return state in [HOSTING,JOINED]


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for link in _links:
		link.poll()
		if link.state==Mqtt.DEAD:
			if not link.has_meta("gone"):
				link.set_meta("gone",now)
			elif now-int(link.get_meta("gone"))>(300 if not link.has_meta("tries") else mini(60000,4000*int(link.get_meta("tries")))):
				_links[_links.find(link)] = _reopen(link)
	if _upnp_thread and not _upnp_thread.is_alive():
		_upnp_ok = _upnp_thread.wait_to_finish()
		_upnp_thread = null
	for i in range(_closing.size()-1,-1,-1):
		if not _closing[i].is_alive():
			_closing[i].wait_to_finish()
			_closing.remove_at(i)
	if _browsing and not world.menu.visible:
		browse(false)
	if _browsing:
		for id in rooms.keys():
			if Time.get_unix_time_from_system()-float(rooms[id].at)>LIST_SECONDS:
				rooms.erase(id)
				changed.emit()
	match state:
		HOSTING:
			_tend(now)
		ASKING:
			if now>_give_up:
				var reached := _links.any(func(link): return link.ready())
				leave()
				_say("Kein Raum mit diesem Code gefunden. Ist der Host noch online?" if reached else "Keine Verbindung zur Raumvermittlung. Prüfe deine Internetverbindung.")
			elif now>=_asked_at and _links.any(func(link): return link.ready()):
				_asked_at = now+2500
				_publish(_topic("host"),_letter({"from":_me,"name":str(world.profiles.current().get("name","Mitspieler")),"ways":_ways()}))
		DIALING:
			if now>_dial_until:
				_next_way()


func _tend(now: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not peer or not multiplayer.is_server():
		return
	var socket := peer.host
	if socket==null:
		return
	if now>=_punch_at:
		_punch_at = now+220
		for key in _punch.keys():
			if now>int(_punch[key][2]):
				_punch.erase(key)
			else:
				# Belangloses Paket: Es öffnet nur die Tür im eigenen Router, ENet auf der anderen Seite verwirft es.
				socket.socket_send(_punch[key][0],_punch[key][1],PackedByteArray([0x43,0x48]))
	if now>=_alive_at and _outside.has("stun"):
		# Alle 15 Sekunden ein Lebenszeichen, sonst vergisst der Router den Weg herein.
		_alive_at = now+15000
		socket.socket_send(_outside.stun[0],_outside.stun[1],PackedByteArray([0,1,0,0,0x21,0x12,0xA4,0x42])+Crypto.new().generate_random_bytes(12))
	if now>=_announce_at and _links.any(func(link): return link.ready()):
		_announce_at = now+25000
		if listed:
			_publish(_card_topic(),JSON.stringify({"name":str(world.profiles.current().get("name","Raum")),"players":1+multiplayer.get_peers().size(),"most":world.MAX_PLAYERS,
				"version":Version.number(),"code":code,"at":Time.get_unix_time_from_system()}).to_utf8_buffer(),true)


## Haken „In der Raumliste zeigen“.
func set_listed(on: bool) -> void:
	listed = on
	if state==HOSTING:
		if on:
			_announce_at = 1
		else:
			_publish(_card_topic(),PackedByteArray(),true)
