extends SceneTree
## Schüsse der beiden Waffen aus der Anlage: vorhandene Aufnahmen, tiefer oder höher abgespielt und mit Nachbeben.
## godot --headless -s res://tools/sounds/make_relic_shots.gd

const FROM := {"last_word":["anti_rifle",0.84,31.0,0.35],"lament":["pdw",1.16,190.0,0.45]}


func _initialize() -> void:
	var rate := int(AudioServer.get_mix_rate())
	for id: String in FROM:
		var row: Array = FROM[id]
		var source: AudioStreamRandomizer = load("res://assets/audio/shots/%s.res" % row[0])
		var bag := AudioStreamRandomizer.new()
		bag.random_pitch = source.random_pitch
		bag.random_volume_offset_db = source.random_volume_offset_db
		for i in source.streams_count:
			var clip: AudioStreamWAV = source.get_stream(i)
			var long := int(clip.get_length()/float(row[1])*rate)
			var play := clip.instantiate_playback()
			play.start()
			var frames := play.mix_audio(float(row[1]),long)
			var data := PackedByteArray()
			data.resize(frames.size()*2)
			for n in frames.size():
				var tone := 1.0-float(row[3])*(0.5+0.5*sin(TAU*float(row[2])*n/rate))
				var fade := clampf((frames.size()-1-n)/900.0,0.0,1.0)
				data.encode_s16(n*2,int(clampf((frames[n].x+frames[n].y)*0.5*tone*fade,-1.0,1.0)*32000.0))
			var made := AudioStreamWAV.new()
			made.format = AudioStreamWAV.FORMAT_16_BITS
			made.mix_rate = rate
			made.data = data
			var path := OS.get_cache_dir().path_join("relic_shot.wav")
			made.save_to_wav(path)
			bag.add_stream(-1,AudioStreamWAV.load_from_file(path,{"compress/mode":2}),source.get_stream_probability_weight(i))
		print(id," ",ResourceSaver.save(bag,"res://assets/audio/shots/%s.res" % id,ResourceSaver.FLAG_COMPRESS)," ",bag.streams_count," ",bag.get_stream(0).get_length())
	quit()
