extends RefCounted
## KI-Stimmen, immer Englisch mit deutschem Text (vorab mit Kokoro erzeugt, siehe tools/voices/make_figures_en.py und make_voices_en.py). Jede sprechende Figur
## hat eigene Aufnahmen in res://assets/voice/<figur>/. Zeilen mit Platzhaltern (z. B. Namen der
## heutigen Händlerinnen) werden aus Teilstücken zusammengesetzt. Fehlt eine Aufnahme, bleibt es still.

const ROOT := "res://assets/voice/"
const BUS := &"Stimmen"
const SPEAKERS := {"Vesper":"vesper","Kranich":"kranich","Pförtner":"pfoertner","Valerie":"valerie",
	"Rosalie":"rosalie","Mila":"mila","Ronja":"ronja","Margot":"margot"}
static var _manifest := {}
static var _loaded := false


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var file := FileAccess.open(ROOT+"manifest.json",FileAccess.READ)
	if file:
		var data: Variant = JSON.parse_string(file.get_as_text())
		if data is Dictionary:
			_manifest = data


static func speaker_id(speaker: String) -> String:
	var key := speaker.strip_edges()
	return SPEAKERS.get(key,key.to_lower())


## Dateien für eine Zeile: genau, sonst Vorlage "Anfang %s Ende" mit Namen in der Mitte.
static func clips(speaker: String,text: String) -> PackedStringArray:
	_ensure()
	var lines: Dictionary = _manifest.get(speaker_id(speaker),{})
	var result := PackedStringArray()
	var clean := text.strip_edges()
	if lines.has(clean):
		result.append(lines[clean])
		return result
	var best_head := ""
	for piece: String in lines:
		if piece.length()>best_head.length() and piece.length()>6 and clean.begins_with(piece):
			best_head = piece
	if best_head.is_empty():
		return result
	var rest := clean.substr(best_head.length()).strip_edges()
	var tail := ""
	for piece: String in lines:
		if piece.length()>tail.length() and piece.length()>4 and rest.ends_with(piece) and piece!=best_head:
			tail = piece
	var middle := rest.substr(0,rest.length()-tail.length()).strip_edges()
	result.append(lines[best_head])
	for word in middle.replace(",","").split(" ",false):
		if lines.has(word):
			result.append(lines[word])
	if not tail.is_empty():
		result.append(lines[tail])
	return result


## "Vesper: Text" → Vesper spricht den Text. Ohne bekannten Sprecher passiert nichts.
## Mit wait=true wird eine laufende Zeile zu Ende gesprochen und die neue hinten angestellt.
static func say_line(parent: Node,line: String,wait := false) -> void:
	var split := line.find(": ")
	if split<=0:
		return
	say(parent,line.substr(0,split),line.substr(split+2),wait)


static func say(parent: Node,speaker: String,text: String,wait := false) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var files := clips(speaker,text)
	var player := _player(parent)
	if wait and player.playing:
		var queue: PackedStringArray = player.get_meta("queue",PackedStringArray())
		queue.append_array(files)
		player.set_meta("queue",queue)
		return
	player.stop()
	player.set_meta("queue",files)
	_next(player)


static func stop(parent: Node) -> void:
	if is_instance_valid(parent):
		var player := parent.get_node_or_null("Stimme") as AudioStreamPlayer
		if player:
			player.set_meta("queue",PackedStringArray())
			player.stop()


## Lautstärke der laufenden Aufnahme (0..1) – für Lippenbewegung. Liest die WAV-Daten an der
## aktuellen Abspielstelle (RMS über ~30 ms).
static func level(parent: Node) -> float:
	var player := parent.get_node_or_null("Stimme") as AudioStreamPlayer if is_instance_valid(parent) else null
	if not player or not player.playing:
		return 0.0
	var stream := player.stream as AudioStreamWAV
	if not stream or stream.format!=AudioStreamWAV.FORMAT_16_BITS:
		return 0.6
	var data := stream.data
	var channels := 2 if stream.stereo else 1
	var center := int(player.get_playback_position()*stream.mix_rate)*2*channels
	var window := int(stream.mix_rate*0.03)*2*channels
	var total := 0.0
	var count := 0
	var i := maxi(0,center-window/2)
	while i<mini(data.size()-1,center+window/2):
		var sample := data.decode_s16(i)/32768.0
		total += sample*sample
		count += 1
		i += 2*channels*4
	if count==0:
		return 0.0
	return clampf(sqrt(total/count)*5.0,0.0,1.0)


static func speaking(parent: Node) -> bool:
	var player := parent.get_node_or_null("Stimme") as AudioStreamPlayer if is_instance_valid(parent) else null
	return player!=null and player.playing


static func _player(parent: Node) -> AudioStreamPlayer:
	var player := parent.get_node_or_null("Stimme") as AudioStreamPlayer
	if not player:
		player = AudioStreamPlayer.new()
		player.name = "Stimme"
		player.bus = BUS if AudioServer.get_bus_index(BUS)>=0 else &"Master"
		player.volume_db = -2.0
		parent.add_child(player)
		player.finished.connect(func(): _next(player))
	return player


static func _next(player: AudioStreamPlayer) -> void:
	var queue: PackedStringArray = player.get_meta("queue",PackedStringArray())
	while not queue.is_empty():
		var file := queue[0]
		queue.remove_at(0)
		player.set_meta("queue",queue)
		var stream := load(ROOT+file) as AudioStream
		if stream:
			player.stream = stream
			player.play()
			return


# ---------------------------------------------------------------- Jede Zeile nur einmal

## Wer (Figur) schon was gesagt hat.
static var _said := {}


## Darf diese Figur die Zeile noch sagen? Merkt sie sich gleich.
static func first_time(who: String, text: String) -> bool:
	var lines: Dictionary = _said.get_or_add(who,{})
	if lines.has(text):
		return false
	lines[text] = true
	return true


## Eine noch nicht gesagte Zeile, "" wenn alles gesagt ist.
static func fresh_line(who: String, lines: Array) -> String:
	var said: Dictionary = _said.get(who,{})
	var left := lines.filter(func(text): return not said.has(text))
	return "" if left.is_empty() else str(left.pick_random())


static func forget_lines() -> void:
	_said.clear()


# ---------------------------------------------------------------- Story-Szenen

## Läuft gerade eine Story-Szene? Dann schweigen alle, die nicht mitspielen (voice_chat.gd schaltet um).
static var scene := false
## Wahr, während die Szene selbst jemanden sprechen lässt.
static var staged := false
static var _mouths: Array[AudioStreamPlayer3D] = []


static func set_scene(on: bool) -> void:
	if on==scene:
		return
	scene = on
	if on:
		for player in _mouths:
			if is_instance_valid(player) and player.playing and not player.get_meta("staged",false):
				player.stop()


# ---------------------------------------------------------------- Wer redet, redet allein

## Einstellung „Gerede der Leute" (county_play_settings.gd). Aus: Passanten sagen gar nichts.
static var chatter := true
## Gespräche, die gerade laufen: [Ort, bis wann (ms)]
static var _talks: Array = []
const EARSHOT := 24.0


## Darf hier jemand nebenbei etwas sagen? In Hörweite redet immer nur einer. book: Platz gleich belegen.
static func may_talk(at: Vector3, seconds: float, book := true) -> bool:
	if not chatter or scene and not staged:
		return false
	var now := Time.get_ticks_msec()
	for i in range(_talks.size()-1,-1,-1):
		if now>int(_talks[i][1]):
			_talks.remove_at(i)
		elif at.distance_squared_to(_talks[i][0])<EARSHOT*EARSHOT:
			return false
	if book:
		_talks.append([at,now+roundi(seconds*1000.0)+700])
	return true


## Sofort still, zum Beispiel weil derjenige gerade gestorben ist.
static func hush(actor: Node) -> void:
	if not is_instance_valid(actor):
		return
	for label in ["Stimme3D","Stimme"]:
		for player in actor.find_children(label,"",true,false):
			player.stop()
	for bubble in actor.find_children("Blase","Label3D",true,false):
		bubble.hide()


# ---------------------------------------------------------------- Händler, Bosse, Banden, Passanten

## Eine Datei mit allen Zeilen aller Stimmen, der Plan sagt, wo welche beginnt (tools/voices/make_figures_en.py).
## Gesprochen wird immer Englisch, der angezeigte Text ist Deutsch.
const FIGURES := "res://assets/voice/figuren"
static var _plan := {}
static var _planned := false


## Spricht die Zeile räumlich am Ort der Figur. Ohne Aufnahme bleibt es still.
static func speak(at: Node3D, voice: String, text: String, height := 1.55) -> void:
	_read_plan()
	var clean := text.trim_prefix("„").trim_suffix("“").strip_edges()
	var spot: Array = _plan.get(voice,{}).get(clean,[])
	_speak_at(at,spot,height)


## Dieselben Aufnahmen ohne Ort, für Szenen auf eigener Bühne (kuro_games/dice.gd).
static func speak_flat(player: AudioStreamPlayer, voice: String, text: String) -> void:
	_read_plan()
	var spot: Array = _plan.get(voice,{}).get(text,[])
	player.stop()
	if spot.is_empty() or not player.is_inside_tree():
		return
	player.stream = load(FIGURES+".ogg")
	player.play(float(spot[0]))
	if player.has_meta("until") and is_instance_valid(player.get_meta("until")):
		player.get_meta("until").kill()
	var until := player.create_tween()
	until.tween_interval(float(spot[1])+0.05)
	until.tween_callback(player.stop)
	player.set_meta("until",until)


static func _read_plan() -> void:
	if not _planned:
		_planned = true
		var file := FileAccess.open(FIGURES+".json",FileAccess.READ)
		if file:
			_plan = JSON.parse_string(file.get_as_text())


static func _speak_at(at: Node3D, spot: Array, height: float) -> void:
	if scene and not staged:
		return
	if spot.is_empty() or not is_instance_valid(at) or not at.is_inside_tree() or not ResourceLoader.exists(FIGURES+".ogg"):
		return
	var player := at.get_node_or_null("Stimme3D") as AudioStreamPlayer3D
	if not player:
		player = AudioStreamPlayer3D.new()
		player.name = "Stimme3D"
		player.bus = BUS if AudioServer.get_bus_index(BUS)>=0 else &"Master"
		player.max_distance = 30.0
		player.unit_size = 5.0
		player.volume_db = 2.0
		player.position.y = height
		at.add_child(player)
		_mouths = _mouths.filter(func(old): return is_instance_valid(old))
		_mouths.append(player)
	player.set_meta("staged",staged)
	player.stream = load(FIGURES+".ogg")
	player.play(float(spot[0]))
	var token := randi()
	player.set_meta("token",token)
	at.get_tree().create_timer(float(spot[1])+0.05).timeout.connect(func():
		if is_instance_valid(player) and player.get_meta("token")==token:
			player.stop())
