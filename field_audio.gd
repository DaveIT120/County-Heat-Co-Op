extends RefCounted

const ROOT := "res://assets/audio/"
const LOOPS := [&"engine",&"siren",&"radio_a",&"radio_b",&"train_roll",&"bar_gramophone",&"bar_room_tone"]
const CLIPS := {
	&"bar_creak":["bar_creak"],
	&"bar_clink":["bar_clink"],
	&"bar_gramophone":["bar_gramophone"],
	&"bar_room_tone":["bar_room_tone"],
	&"train_roll":["train_roll"],
	&"train_announcement":["train_announcement"],
	&"train_arrive":["train_arrive"],
	&"train_depart":["train_depart"],
	&"train_door":["train_door"],
	&"walk":["walk_1","walk_2","walk_3","walk_4"],
	&"run":["run_1","run_2","run_3"],
	&"gravel_walk":["gravel_walk_1","gravel_walk_2"],
	&"gravel_run":["gravel_run_1","gravel_run_2","gravel_run_3"],
	&"pistol":["pistol_1","pistol_2","pistol_3"],
	&"rifle":["rifle_1","rifle_2","rifle_3"],
	&"shotgun":["shotgun"],
	&"suppressed_shot":["suppressed"],
	&"land":["land"],
	&"reload":["reload"],
	&"repair":["repair"],
	&"glass":["glass"],
	&"engine":["engine"],
	&"siren":["siren"],
	&"radio_a":["radio_guitar"],
	&"radio_b":["radio_rock"],
	&"car_blast":["car_blast"],
	&"latch":["car_door"],
	&"lockpick":["lock"],
	&"confirm":["lock"],
	&"aim":["cloth"],
	&"cloth":["cloth"],
	&"equip":["cloth"],
	&"pickup":["cloth"],
	&"swish":["swing"],
	&"throw":["swing"],
	&"object_impact":["land"],
	&"coin_impact":["lock"],
}
static var _cache := {}
static var _last_variant := {}


static func track(id: StringName) -> AudioStreamWAV:
	var names: Array = CLIPS.get(id,[])
	if names.is_empty():
		push_error("Missing sound cue %s" % id)
		return null
	var variant := 0
	if names.size()>1:
		var previous: int = _last_variant.get(id,-1)
		variant = randi_range(0,names.size()-1 if previous<0 else names.size()-2)
		if previous>=0 and variant>=previous:
			variant += 1
		_last_variant[id] = variant
	var file: String = names[variant]
	if not _cache.has(file):
		var stream := load(ROOT+file+".wav") as AudioStreamWAV
		if stream and id in LOOPS:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = stream.data.size()/2
		_cache[file] = stream
	return _cache[file]


static func shot(weapon: StringName, quiet: bool) -> StringName:
	if quiet:
		return &"suppressed_shot"
	var style: StringName = preload("res://weapon_catalog.gd").weapon(weapon).style
	if style in [&"pump",&"tube",&"break"]:
		return &"shotgun"
	return &"pistol" if style in [&"pistol",&"revolver",&"smg"] else &"rifle"


static func play_effect(parent: Node, id: StringName, volume := -6.0, pitch := 1.0) -> void:
	var players: Array = parent.get_meta("local_sound_players",[])
	for source: AudioStreamPlayer in players:
		if not source.playing:
			source.stream = track(id)
			source.volume_db = volume
			source.pitch_scale = pitch
			source.play()
			return
	if players.size()>=4:
		return
	var source := AudioStreamPlayer.new()
	source.bus = &"Effects"
	source.volume_db = volume
	source.pitch_scale = pitch
	source.stream = track(id)
	parent.add_child(source)
	players.append(source)
	parent.set_meta("local_sound_players",players)
	source.play()


static func play_at(parent: Node3D, id: StringName, at: Vector3, reach: float, volume := -12.0, pitch := 1.0) -> void:
	var camera := parent.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(at)>reach*reach:
		return
	var players: Array = parent.get_meta("world_sound_players",[])
	var source: AudioStreamPlayer3D
	for voice: AudioStreamPlayer3D in players:
		if not voice.playing:
			source = voice
			break
	if not source:
		if players.size()>=24:
			return
		source = AudioStreamPlayer3D.new()
		source.bus = &"Effects"
		parent.add_child(source)
		players.append(source)
		parent.set_meta("world_sound_players",players)
	source.stream = track(id)
	source.volume_db = volume
	source.pitch_scale = pitch
	source.max_distance = reach
	source.global_position = at
	source.play()
