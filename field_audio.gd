extends RefCounted

const ROOT := "res://assets/audio/"
const LOOPS := [&"facility_drone",&"facility_dread",&"facility_choir",&"engine",&"siren",&"tire_squeal",&"radio_a",&"radio_b",&"train_roll",&"bar_gramophone",&"bar_room_tone",
	&"heist_drill",&"heist_alarm",&"heist_clock",&"heist_hall",&"laser_burn",&"under_water"]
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
	&"shotgun":["shotgun_1","shotgun_2","shotgun_3"],
	&"pump_rack":["pump_rack"],
	&"suppressed_shot":["suppressed"],
	&"crossbow":["arms/crossbow"],
	&"pan_gong":["arms/pan_gong"],
	&"blade_swing":["arms/blade_swing_1","arms/blade_swing_2","arms/blade_swing_3"],
	&"heavy_swing":["arms/heavy_swing_1","arms/heavy_swing_2","arms/heavy_swing_3"],
	&"blade_hit":["arms/blade_hit_1","arms/blade_hit_2","arms/blade_hit_3"],
	&"fist_hit":["arms/fist_hit_1","arms/fist_hit_2","arms/fist_hit_3"],
	&"club_hit":["arms/club_hit_1","arms/club_hit_2","arms/club_hit_3"],
	&"clash":["arms/clash_1","arms/clash_2","arms/clash_3"],
	&"dice_shake":["arms/dice_shake"],
	&"dice_slam":["arms/dice_slam"],
	&"dice_lift":["arms/dice_lift"],
	&"saw_idle":["arms/saw_idle"],
	&"saw_cut":["arms/saw_cut"],
	&"prod_zap":["arms/prod_zap"],
	&"minigun_spin":["arms/minigun_spin"],
	&"land":["land"],
	&"reload":["reload"],
	&"repair":["repair"],
	&"mag_out":["gun/mag_out"],
	&"mag_in":["gun/mag_in"],
	&"bolt":["gun/bolt"],
	&"slide":["gun/slide"],
	&"slap":["gun/slap"],
	&"shell_in":["gun/shell_in"],
	&"cylinder":["gun/cylinder"],
	&"ratchet":["gun/ratchet"],
	&"latch_shut":["gun/latch_shut"],
	&"hinge":["gun/hinge"],
	&"brass":["gun/brass"],
	&"screw":["gun/screw"],
	&"gas":["gun/gas"],
	&"slosh":["gun/slosh"],
	&"whirl":["gun/whirl"],
	&"rocket_in":["gun/rocket_in"],
	&"glass":["glass"],
	&"unlock":["unlock"],
	&"unlock_big":["unlock_big"],
	&"engine":["engine"],
	&"siren":["siren"],
	&"tire_squeal":["tire_squeal"],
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
	&"gore_hit":["gore_hit_1","gore_hit_2"],
	&"gore_burst":["gore_burst"],
	&"coin_impact":["lock"],
	# Uhrwerk-Mission (assets/audio/heist, CC0 – siehe SOURCES.md dort)
	&"heist_grate_bolt":["heist/grate_bolt"],
	&"heist_grate_off":["heist/grate_off"],
	&"heist_wire_cut":["heist/wire_cut"],
	&"heist_skill_hit":["heist/skill_hit"],
	&"heist_skill_miss":["heist/skill_miss"],
	&"heist_skill_done":["heist/skill_done"],
	&"heist_keypad_ok":["heist/keypad_ok"],
	&"heist_keypad_error":["heist/keypad_error"],
	&"heist_keypad_beep":["heist/keypad_beep"],
	&"heist_tower_bell":["heist/tower_bell"],
	&"heist_clock":["heist/clock_tick"],
	&"heist_hall":["heist/hall_tone"],
	&"heist_drill":["heist/drill_loop"],
	&"heist_drill_start":["heist/drill_start"],
	&"heist_drill_stop":["heist/drill_stop"],
	&"heist_alarm":["heist/alarm_bell"],
	&"heist_sting_boss":["heist/sting_boss"],
	&"heist_sting_reveal":["heist/sting_reveal"],
	&"heist_vault_door":["heist/vault_door"],
	&"heist_boss_slam":["heist/boss_slam"],
	&"heist_time_stop":["heist/time_stop"],
	&"heist_time_field":["heist/time_field"],
	&"heist_laser_trip":["heist/laser_trip"],
	&"heist_camera_spot":["heist/camera_spot"],
	&"heist_van_slide":["heist/van_slide"],
	&"heist_van_rear":["heist/van_rear"],
	&"heist_zipline":["heist/zipline"],
	&"heist_work":["heist/work_pickup"],
	&"heist_payout":["heist/payout"],
	&"heist_ladder":["heist/ladder_step"],
	&"heist_ratchet":["heist/ratchet"],
	&"heist_barrier":["heist/barrier"],
	&"heist_hatch_open":["heist/hatch_open"],
	&"laser_burn":["gun/laser_burn"],
	&"splash":["water/splash_1","water/splash_2"],
	&"stroke":["water/stroke"],
	&"bubbles":["water/bubbles_1","water/bubbles_2"],
	&"under_water":["water/under"],
	&"laser_on":["gun/laser_on"],
	&"lock_break":["gun/lock_break"],
	&"heist_hatch_slam":["heist/hatch_slam"],
	&"heist_plug":["heist/plug_in"],
	&"heist_breaker":["heist/breaker_clunk"],
	&"heist_debris":["heist/debris"],
	&"heist_crawl":["heist/crawl"],
	&"heist_trolley":["heist/trolley"],
	&"heist_pump":["heist/pump"],
	&"heist_steam":["heist/steam"],
	&"heist_tune":["heist/tune_tick"],
	&"heist_title":["heist/title_sting"],
}
static var _cache := {}
static var _last_variant := {}


## Eine der Aufnahmen einer Waffe, nie zweimal dieselbe hintereinander.
static func _take(id: StringName) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = load(ROOT+"shots/%s.res" % str(id).trim_prefix("shot_"))
	var takes: AudioStreamRandomizer = _cache[id]
	if not takes:
		return null
	var pick := randi_range(0,takes.streams_count-1)
	if pick==int(_last_variant.get(id,-1)):
		pick = (pick+1)%takes.streams_count
	_last_variant[id] = pick
	return takes.get_stream(pick)


static func track(id: StringName) -> AudioStreamWAV:
	var names: Array = CLIPS.get(id,[])
	if names.is_empty() and str(id).begins_with("shot_"):
		return _take(id)
	if names.is_empty() and str(id).begins_with("facility_"):
		# Anlage (assets/audio/facility, tools/sounds/make_facility.py)
		names = ["facility/"+str(id).trim_prefix("facility_")]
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


## Eigene Aufnahmen je Waffe (assets/audio/shots, tools/sounds/make_guns.py). far: von weitem klingt es dumpf und hallt nach.
static func shot(weapon: StringName, quiet: bool, far := false) -> StringName:
	if weapon==&"crossbow":
		return &"crossbow"
	var family := _family(weapon)
	if quiet:
		return StringName("shot_quiet_"+(family if family in ["pistol","shotgun"] else "pistol" if family=="smg" else "rifle"))
	return StringName("shot_far_"+family) if far else StringName("shot_"+str(weapon))


static func _family(weapon: StringName) -> String:
	var style: StringName = preload("res://weapon_catalog.gd").weapon(weapon).style
	if style in [&"pump",&"tube",&"break"] or weapon==&"flare_pistol":
		return "shotgun"
	if style in [&"bolt",&"mounted"] or weapon in [&"deagle",&"marksman_rifle",&"silent_rifle",&"battle_rifle"]:
		return "big"
	if style==&"smg" or weapon in [&"glock_auto",&"bullpup_smg"]:
		return "smg"
	return "pistol" if style in [&"pistol",&"revolver"] else "rifle"


## Ab hier hört man statt des Knalls nur noch den fernen Schuss.
const FAR := 55.0


## Ein Schuss in der Welt: Aufnahme, Lautstärke und Reichweite passen zur Waffe und zur Entfernung.
static func play_shot(parent: Node3D, weapon: StringName, at: Vector3, quiet: bool) -> void:
	var camera := parent.get_viewport().get_camera_3d()
	var far := camera!=null and camera.global_position.distance_squared_to(at)>FAR*FAR
	var family := _family(weapon)
	var loud: float = {"pistol":-2.0,"smg":-3.0,"rifle":-1.0,"big":3.0,"shotgun":2.0}[family]
	var reach: float = {"pistol":120.0,"smg":120.0,"rifle":150.0,"big":200.0,"shotgun":150.0}[family]
	if weapon==&"crossbow":
		play_at(parent,&"crossbow",at,28.0,-13.0,randf_range(0.96,1.04))
	elif quiet:
		play_at(parent,shot(weapon,true),at,28.0,-11.0,randf_range(0.97,1.03))
	else:
		play_at(parent,shot(weapon,false,far),at,reach,loud+(4.0 if far else 0.0),randf_range(0.975,1.025))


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
		if players.size()<28:
			source = AudioStreamPlayer3D.new()
			source.bus = &"Effects"
			parent.add_child(source)
			players.append(source)
			parent.set_meta("world_sound_players",players)
		else:
			# Alle belegt: Den Ausklang nehmen, der am weitesten ist, statt den neuen Knall zu verschlucken.
			var oldest := 0.30
			for voice: AudioStreamPlayer3D in players:
				if voice.get_playback_position()>oldest:
					oldest = voice.get_playback_position()
					source = voice
			if not source:
				return
	source.stream = track(id)
	source.volume_db = volume
	source.pitch_scale = pitch
	source.max_distance = reach
	source.global_position = at
	source.play()
