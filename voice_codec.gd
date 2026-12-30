extends RefCounted
## Sprache klein machen: IMA-ADPCM, 4 Bit je Abtastwert. 16 kHz brauchen so 8 KB in der Sekunde. Jedes Paket trägt
## seinen Anfangszustand, deshalb stört ein verlorenes Paket die nächsten nicht.

const STEPS: Array[int] = [7,8,9,10,11,12,13,14,16,17,19,21,23,25,28,31,34,37,41,45,50,55,60,66,73,80,88,97,107,118,130,143,157,173,190,209,230,253,279,307,337,371,408,449,494,544,598,658,724,796,876,963,1060,1166,1282,1411,1552,1707,1878,2066,2272,2499,2749,3024,3327,3660,4026,4428,4871,5358,5894,6484,7132,7845,8630,9493,10442,11487,12635,13899,15289,16818,18500,20350,22385,24623,27086,29794,32767]
const MOVES: Array[int] = [-1,-1,-1,-1,2,4,6,8]
const RATES: Array[int] = [12000,16000,24000]
## Millisekunden je Paket.
const BLOCK := 0.04
const HEAD := 8

static var _steps := PackedInt32Array(STEPS)
static var _moves := PackedInt32Array(MOVES)


## Stereo in Gerätequalität zu Mono in Sprachqualität.
static func squeeze(frames: PackedVector2Array, count: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(count)
	var step := float(frames.size())/count
	var last := frames.size()-1
	for i in count:
		var at := i*step
		var low := int(at)
		var a := frames[low]
		var b := frames[mini(low+1,last)]
		var share := at-low
		result[i] = ((a.x+a.y)*(1.0-share)+(b.x+b.y)*share)*0.5
	return result


## Lautstärke in dB (0 = Vollausschlag).
static func loudness(samples: PackedFloat32Array) -> float:
	var sum := 0.0
	for value in samples:
		sum += value*value
	return linear_to_db(maxf(sqrt(sum/maxi(samples.size(),1)),0.00001))


## state: {"value","index"}. from/to: Verstärkung am Anfang und Ende, damit nichts knackt.
static func encode(samples: PackedFloat32Array, from: float, to: float, state: Dictionary) -> PackedByteArray:
	var value: int = state.value
	var index: int = state.index
	var steps := _steps
	var moves := _moves
	var count := samples.size()
	var packed := PackedByteArray()
	packed.resize(HEAD+(count>>1))
	packed.encode_s16(4,value)
	packed[6] = index
	var grow := (to-from)/count
	for i in count:
		var gap := clampi(int(samples[i]*(from+grow*i)*32767.0),-32767,32767)-value
		var code := 0
		if gap<0:
			code = 8
			gap = -gap
		var step := steps[index]
		var change := step>>3
		if gap>=step:
			code |= 4
			gap -= step
			change += step
		step >>= 1
		if gap>=step:
			code |= 2
			gap -= step
			change += step
		step >>= 1
		if gap>=step:
			code |= 1
			change += step
		value = clampi(value-change if code&8 else value+change,-32768,32767)
		index = clampi(index+moves[code&7],0,88)
		if i&1:
			packed[HEAD+(i>>1)] |= code<<4
		else:
			packed[HEAD+(i>>1)] = code
	state.value = value
	state.index = index
	return packed


static func decode(packed: PackedByteArray) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := (packed.size()-HEAD)*2
	if count<=0:
		return result
	result.resize(count)
	var value := packed.decode_s16(4)
	var index := clampi(packed[6],0,88)
	var steps := _steps
	var moves := _moves
	for i in count:
		var both := packed[HEAD+(i>>1)]
		var code := both>>4 if i&1 else both&15
		var step := steps[index]
		var change := step>>3
		if code&4:
			change += step
		if code&2:
			change += step>>1
		if code&1:
			change += step>>2
		value = clampi(value-change if code&8 else value+change,-32768,32767)
		index = clampi(index+moves[code&7],0,88)
		var loud := value/32768.0
		result[i] = Vector2(loud,loud)
	return result
