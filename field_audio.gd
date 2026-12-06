extends RefCounted

const RATE := 22050
static var _cache: Dictionary = {}


static func track(id: StringName) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var tones: Array[float] = [130.81, 164.81, 196.0, 220.0, 196.0, 164.81, 146.83, 196.0]
	if id == &"radio_b":
		tones = [98.0, 146.83, 130.81, 155.56, 116.54, 174.61, 155.56, 130.81]
	var loop := id in [&"engine", &"radio_a", &"radio_b"]
	var duration := 4.0 if loop and id != &"engine" else 1.0 if loop else 0.22
	if id == &"car_blast":
		duration = 0.80
	var frames := roundi(RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1982
	for index in range(frames):
		var t := float(index) / RATE
		var sample := 0.0
		match id:
			&"engine":
				sample = 0.34 * sin(TAU * 42.0 * t) + 0.20 * sin(TAU * 84.0 * t) + 0.08 * sin(TAU * 126.0 * t)
				sample *= 0.78 + 0.22 * sin(TAU * 7.0 * t)
			&"radio_a", &"radio_b":
				var beat := fmod(t, 0.5)
				var tone := tones[floori(t * 2.0) % tones.size()]
				var envelope := minf(beat * 80.0, 1.0) * exp(-beat * 6.0)
				sample = (0.32 * sin(TAU * tone * beat) + 0.15 * sin(TAU * tone * 2.0 * beat)) * envelope
				sample += 0.19 * sin(TAU * 59.0 * beat) * exp(-beat * 16.0) * minf(beat * 100.0, 1.0)
			&"shot":
				sample = (0.73 * rng.randf_range(-1, 1) + 0.23 * sin(TAU * 95.0 * t)) * exp(-t * 27.0)
			&"suppressed_shot":
				sample = (0.29 * rng.randf_range(-1, 1) + 0.43 * sin(TAU * 127.0 * t)) * exp(-t * 36.0)
			&"car_blast":
				sample = rng.randf_range(-0.74, 0.74) * exp(-t * 11.0) + 0.54 * sin(TAU * (54.0 - 20.0 * t) * t) * exp(-t * 5.2)
			&"latch":
				sample = rng.randf_range(-0.45, 0.45) * exp(-t * 46.0) + 0.23 * sin(TAU * 112.0 * t) * exp(-t * 38.0)
			&"glass":
				sample = (0.32*rng.randf_range(-1,1) + 0.12*sin(TAU*2733.0*t)*(1.0+sin(TAU*23.0*t))) * exp(-t*18.0)
			_:
				sample = 0.42 * sin(TAU * 930.0 * t) * exp(-t * 32.0)
		data.encode_s16(index * 2, roundi(clampf(sample, -1.0, 1.0) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = frames
	_cache[id] = stream
	return stream
