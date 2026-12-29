extends Node3D
## Schmerz- und Todeslaute der Leute (Aufnahmen: tools/voices/make_cries.py). Der Host meldet, wer gerade was abbekommt,
## jeder Rechner spielt es am Ort ab. Arten: schlag, treffer, tod, feuer.

const Voices := preload("res://voice_bank.gd")
const FILE := "res://assets/voice/schreie"
const VOICES := 10
const REACH := {"schlag":18.0,"treffer":45.0,"tod":45.0,"feuer":60.0}
const LOUD := {"schlag":-3.0,"treffer":2.0,"tod":1.0,"feuer":3.0}
## So lange muss jemand mindestens still sein, bevor er wieder etwas von sich gibt (Sekunden).
const PAUSE := 0.40

static var stage: Node3D
var _plan := {}
var _sources: Array[AudioStreamPlayer3D] = []
## Figur (Instanz) -> [bis wann still (ms), letzte Variante]
var _busy := {}


func setup(_world: Node3D) -> void:
	stage = self
	var file := FileAccess.open(FILE+".json",FileAccess.READ)
	if file:
		_plan = JSON.parse_string(file.get_as_text())


func reset_session() -> void:
	_busy.clear()


## Aufruf von überall, wirkt nur beim Host.
static func give(actor: Node3D, kind: String) -> void:
	if is_instance_valid(stage) and stage.is_inside_tree() and is_instance_valid(actor):
		stage.cry(actor,kind)


static func voice_of(actor: Node3D) -> String:
	var number := absi(hash(str(actor.name)+str(actor.profile.get("seed",0))))
	var lady: bool = str(actor.profile.get("voice","")) in ["frau_1","frau_2","granny"] or actor.has_method("appearance_choices") and actor.appearance_choices().has("women_style")
	return ["frau_1","frau_2"][number%2] if lady else ["mann_1","mann_2","mann_3"][number%3]


func cry(actor: Node3D, kind: String) -> void:
	if not multiplayer.is_server():
		return
	var id := actor.get_instance_id()
	var now := Time.get_ticks_msec()
	var before: Array = _busy.get(id,[0,-1])
	if kind!="tod" and now<int(before[0]):
		return
	var voice := voice_of(actor)
	var takes: Array = _plan.get(voice,{}).get(kind,[])
	if takes.is_empty():
		return
	var pick := randi()%takes.size()
	if pick==int(before[1]):
		pick = (pick+1)%takes.size()
	if _busy.size()>200:
		_busy.clear()
	_busy[id] = [now+roundi((PAUSE+float(takes[pick][1])*(0.6 if kind!="feuer" else 1.0))*1000.0),pick]
	var pitch := 0.93+float(absi(hash(str(actor.name)+"/tief"))%100)*0.0016+randf_range(-0.02,0.02)
	var at: Vector3 = actor.global_position+Vector3.UP*(0.5 if actor.get("ko") or actor.get("low")!=null and actor.low>0.5 else 1.5)
	_play(id,voice,kind,pick,pitch,at)
	if not multiplayer.get_peers().is_empty():
		_play.rpc(id,voice,kind,pick,pitch,at)


@rpc("authority","call_remote","unreliable")
func _play(id: int, voice: String, kind: String, pick: int, pitch: float, at: Vector3) -> void:
	var takes: Array = _plan.get(voice,{}).get(kind,[])
	var camera := get_viewport().get_camera_3d()
	if pick<0 or pick>=takes.size() or not at.is_finite() or not is_finite(pitch) or camera and camera.global_position.distance_to(at)>float(REACH[kind]):
		return
	var source: AudioStreamPlayer3D = null
	for other in _sources:
		# Derselbe Mensch unterbricht sich selbst.
		if other.playing and int(other.get_meta("id",0))==id:
			source = other
			break
		if not other.playing and source==null:
			source = other
	if source==null:
		if _sources.size()>=VOICES:
			if kind!="tod":
				return
			source = _sources[0]
			_sources.push_back(_sources.pop_front())
		else:
			source = AudioStreamPlayer3D.new()
			source.bus = Voices.BUS if AudioServer.get_bus_index(Voices.BUS)>=0 else &"Master"
			source.stream = load(FILE+".ogg")
			source.unit_size = 6.0
			add_child(source)
			_sources.append(source)
	var take: Array = takes[pick]
	source.set_meta("id",id)
	source.set_meta("kind",kind)
	source.global_position = at
	source.max_distance = float(REACH[kind])
	source.volume_db = float(LOUD[kind])
	source.pitch_scale = clampf(pitch,0.7,1.4)
	source.play(float(take[0]))
	var token := randi()
	source.set_meta("token",token)
	get_tree().create_timer(float(take[1])/source.pitch_scale+0.02).timeout.connect(func():
		if is_instance_valid(source) and source.get_meta("token")==token:
			source.stop())
