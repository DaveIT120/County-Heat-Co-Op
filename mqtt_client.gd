extends RefCounted
## Kleinster MQTT-3.1.1-Client (nur QoS 0) für die Raumvermittlung in online_rooms.gd. poll() jedes Bild aufrufen.

signal message(topic: String, payload: PackedByteArray)

enum {WAITING, OPENING, SECURING, GREETING, READY, DEAD}
var state := WAITING
var host := ""
var port := 0
var secure := true
var will_topic := ""
var greeted := false
var _tcp := StreamPeerTCP.new()
var _tls: StreamPeerTLS
var _in := PackedByteArray()
var _since := 0
var _heard := 0
var _pinged := 0
var _packet := 1
var _topics: PackedStringArray = []


func open(server: String, at: int, encrypted: bool) -> void:
	host = server
	port = at
	secure = encrypted
	_since = Time.get_ticks_msec()
	state = OPENING if _tcp.connect_to_host(host,port)==OK else DEAD


func close() -> void:
	if state==READY:
		_send(0xE0,PackedByteArray())
	_tcp.disconnect_from_host()
	state = DEAD


func ready() -> bool:
	return state==READY


func subscribe(topic: String) -> void:
	if topic not in _topics:
		_topics.append(topic)
	if state==READY:
		_packet += 1
		_send(0x82,PackedByteArray([_packet>>8&255,_packet&255])+_text(topic)+PackedByteArray([0]))


func unsubscribe(topic: String) -> void:
	_topics.erase(topic)
	if state==READY:
		_packet += 1
		_send(0xA2,PackedByteArray([_packet>>8&255,_packet&255])+_text(topic))


func publish(topic: String, payload: PackedByteArray, keep := false) -> void:
	if state==READY:
		_send(0x31 if keep else 0x30,_text(topic)+payload)


func poll() -> void:
	var now := Time.get_ticks_msec()
	match state:
		WAITING, DEAD:
			return
		OPENING:
			_tcp.poll()
			if _tcp.get_status()==StreamPeerTCP.STATUS_CONNECTED:
				_tcp.set_no_delay(true)
				if secure:
					_tls = StreamPeerTLS.new()
					state = SECURING if _tls.connect_to_stream(_tcp,host)==OK else DEAD
				else:
					_greet()
			elif _tcp.get_status()!=StreamPeerTCP.STATUS_CONNECTING:
				state = DEAD
		SECURING:
			_tls.poll()
			if _tls.get_status()==StreamPeerTLS.STATUS_CONNECTED:
				_greet()
			elif _tls.get_status()!=StreamPeerTLS.STATUS_HANDSHAKING:
				state = DEAD
		GREETING, READY:
			_read()
			if state==READY and now-_pinged>25000:
				_pinged = now
				_send(0xC0,PackedByteArray())
			if state==READY and now-_heard>70000:
				state = DEAD
	if state in [OPENING,SECURING,GREETING] and now-_since>9000:
		state = DEAD


func _stream() -> StreamPeer:
	return _tls if secure else _tcp


static func _text(value: String) -> PackedByteArray:
	var bytes := value.to_utf8_buffer()
	return PackedByteArray([bytes.size()>>8&255,bytes.size()&255])+bytes


func _greet() -> void:
	state = GREETING
	var flags := 0x02
	var body := PackedByteArray()
	if will_topic!="":
		# Bricht die Verbindung ab, löscht der Vermittler den Eintrag in der Raumliste.
		flags |= 0x04|0x20
		body = _text(will_topic)+PackedByteArray([0,0])
	_send(0x10,_text("MQTT")+PackedByteArray([4,flags,0,45])+_text("cheat"+str(randi())+str(Time.get_ticks_usec()%100000))+body)


func _send(kind: int, body: PackedByteArray) -> void:
	var head := PackedByteArray([kind])
	var left := body.size()
	while true:
		var part := left%128
		left /= 128
		head.append(part|128 if left>0 else part)
		if left==0:
			break
	if _stream().put_data(head+body)!=OK:
		state = DEAD


func _read() -> void:
	var stream := _stream()
	if secure:
		_tls.poll()
		if _tls.get_status()!=StreamPeerTLS.STATUS_CONNECTED:
			state = DEAD
			return
	else:
		_tcp.poll()
		if _tcp.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
			state = DEAD
			return
	var count := stream.get_available_bytes()
	if count>0:
		var got: Array = stream.get_partial_data(count)
		if got[0]!=OK:
			state = DEAD
			return
		_in.append_array(got[1])
	while _in.size()>=2:
		var length := 0
		var shift := 0
		var at := 1
		while true:
			if at>=_in.size():
				return
			length |= (_in[at]&127)<<shift
			shift += 7
			at += 1
			if _in[at-1]&128==0:
				break
			if shift>21:
				state = DEAD
				return
		if length>262144:
			state = DEAD
			return
		if _in.size()<at+length:
			return
		var kind := _in[0]
		var body := _in.slice(at,at+length)
		_in = _in.slice(at+length)
		_heard = Time.get_ticks_msec()
		_take(kind,body)


func _take(kind: int, body: PackedByteArray) -> void:
	match kind>>4:
		2:
			if body.size()<2 or body[1]!=0:
				state = DEAD
				return
			state = READY
			greeted = true
			_pinged = Time.get_ticks_msec()
			for topic in _topics:
				subscribe(topic)
		3:
			if body.size()<2:
				return
			var size := body[0]<<8|body[1]
			var at := 2+size+(2 if (kind&6)!=0 else 0)
			if at<=body.size():
				message.emit(body.slice(2,2+size).get_string_from_utf8(),body.slice(at))
