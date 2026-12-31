extends RefCounted
## Bewegungen im Kampfmodus, für Figur und Ich-Ansicht aus derselben Quelle: Haltung, Ausholen, Schlag, Durchziehen, Zurück.
## Der Schlag kommt nicht auf demselben Weg zurück, auf dem er hingeht; die ganze Figur dreht mit.
##
## Übertragen wird weiter nur ein Vector3 (player.gd, city_resident.gd brawl):
##   x = Hand (Vorzeichen) und Art (Betrag, KIND), y = 2 + Fortschritt 0 bis 1 während eines Schlags, sonst 0,
##   z beim Schlag: über 0.2 schlägt links nicht die freie Hand, sondern die Waffe als Rückhand,
##   z = 0.5 bis 1.5 Kampfhaltung, darüber Deckung mit Höhe (z - 3) und x als Seite, unter 0.5 getaumelt.
## Fortschritt: bis WIND ausgeholt, bei HIT trifft es, danach zieht er durch und kommt zurück.

const Arms := preload("res://melee_arms.gd")
const WIND := 0.35
const HIT := 0.50
const STRAIGHT := 1.0
const HOOK := 0.8
const UPPER := 0.6
const OVER := 0.4
## Abstand der Hände am langen Griff
const SPACING := 0.105

## Rumpfraum: -Z vorn, +X rechts. at/way rechte Hand und Waffe, off/off_way linke Hand, yaw Hüfte, twist Schultern
## (+ nach links), pitch (- nach vorn gebeugt), drop tiefer. Schlüssel: [Zeit, at, way, off, off_way, yaw, twist, pitch, drop]
const X := Vector3.INF
const STANCE := {
	&"fists":[0.0,Vector3(0.155,0.530,-0.235),Vector3(-0.2,0.6,-0.8),Vector3(-0.170,0.545,-0.300),X,-0.24,-0.06,-0.13,0.085],
	&"long":[0.0,Vector3(0.10,0.17,-0.37),Vector3(-0.12,0.46,-0.88),X,X,-0.26,-0.06,-0.05,0.085],
	&"club":[0.0,Vector3(0.20,0.36,-0.20),Vector3(0.16,0.86,0.44),X,X,-0.38,-0.10,-0.06,0.080],
	&"single":[0.0,Vector3(0.20,0.34,-0.32),Vector3(0.02,0.86,-0.42),Vector3(-0.15,0.40,-0.30),X,0.22,0.06,-0.08,0.080],
	&"blade":[0.0,Vector3(0.13,0.30,-0.40),Vector3(-0.20,0.34,-0.92),Vector3(-0.10,0.44,-0.23),X,0.34,0.06,-0.14,0.110],
	&"icepick":[0.0,Vector3(0.15,0.44,-0.36),Vector3(-0.22,-0.86,-0.36),Vector3(-0.12,0.42,-0.26),X,0.30,0.06,-0.12,0.100],
	&"fork":[0.0,Vector3(0.18,0.12,-0.18),Vector3(-0.14,0.16,-0.97),X,X,-0.40,-0.10,-0.08,0.090],
	&"dual":[0.0,Vector3(0.25,0.70,-0.13),Vector3(-0.22,0.16,-0.96),Vector3(-0.13,0.20,-0.41),Vector3(0.16,0.34,-0.93),-0.30,-0.10,-0.06,0.105],
}
const STROKES := {
	&"fists":{
		HOOK:[[0.35,Vector3(0.29,0.40,-0.05),X,Vector3(-0.17,0.53,-0.28),X,-0.60,-0.42,-0.10,0.13],[0.43,Vector3(0.36,0.50,-0.31),X,Vector3(-0.17,0.54,-0.25),X,-0.18,-0.05,-0.10,0.10],
			[0.50,Vector3(0.05,0.56,-0.50),X,Vector3(-0.18,0.53,-0.22),X,0.16,0.42,-0.12,0.08],[0.62,Vector3(-0.17,0.53,-0.34),X,Vector3(-0.11,0.54,-0.19),X,0.26,0.66,-0.13,0.09]],
		UPPER:[[0.35,Vector3(0.22,0.10,-0.08),X,Vector3(-0.17,0.53,-0.28),X,-0.52,-0.38,-0.24,0.23],[0.43,Vector3(0.16,0.16,-0.36),X,Vector3(-0.17,0.53,-0.25),X,-0.20,0.0,-0.16,0.17],
			[0.50,Vector3(0.05,0.55,-0.47),X,Vector3(-0.18,0.52,-0.22),X,0.10,0.36,0.04,0.03],[0.62,Vector3(0.02,0.80,-0.30),X,Vector3(-0.11,0.50,-0.19),X,0.18,0.46,0.14,0.0]],
		OVER:[[0.35,Vector3(0.27,0.70,0.03),X,Vector3(-0.10,0.55,-0.30),X,-0.56,-0.40,0.08,0.05],[0.43,Vector3(0.21,0.84,-0.25),X,Vector3(-0.10,0.55,-0.23),X,-0.15,0.0,-0.02,0.06],
			[0.50,Vector3(0.03,0.52,-0.51),X,Vector3(-0.11,0.53,-0.19),X,0.12,0.38,-0.26,0.12],[0.62,Vector3(-0.05,0.24,-0.41),X,Vector3(-0.12,0.48,-0.20),X,0.20,0.48,-0.38,0.17]],
		STRAIGHT:[[0.35,Vector3(0.20,0.46,-0.06),X,Vector3(-0.09,0.54,-0.29),X,-0.50,-0.34,-0.08,0.10],[0.50,Vector3(0.01,0.55,-0.54),X,Vector3(-0.18,0.53,-0.22),X,0.10,0.46,-0.16,0.09],
			[0.60,Vector3(0.01,0.55,-0.54),X,Vector3(-0.18,0.53,-0.22),X,0.12,0.50,-0.17,0.09]]},
	# Beide Hände am Griff (Katana, Schläger, Vorschlaghammer)
	&"long":{
		HOOK:[[0.35,Vector3(0.27,0.50,-0.03),Vector3(0.50,0.50,0.71),X,X,-0.52,-0.55,0.03,0.10],[0.42,Vector3(0.29,0.40,-0.28),Vector3(0.90,0.18,0.10),X,X,-0.22,-0.20,-0.06,0.12],
			[0.46,Vector3(0.18,0.34,-0.44),Vector3(0.72,0.04,-0.69),X,X,0.0,0.08,-0.10,0.13],[0.50,Vector3(0.02,0.30,-0.51),Vector3(0.0,-0.04,-1.0),X,X,0.14,0.32,-0.14,0.14],
			[0.56,Vector3(-0.17,0.27,-0.41),Vector3(-0.84,-0.10,-0.54),X,X,0.24,0.56,-0.17,0.16],[0.66,Vector3(-0.25,0.25,-0.22),Vector3(-0.84,-0.12,0.52),X,X,0.30,0.72,-0.17,0.17],
			[0.78,Vector3(-0.20,0.24,-0.24),Vector3(-0.80,0.34,-0.10),X,X,0.12,0.40,-0.12,0.13]],
		OVER:[[0.35,Vector3(0.07,0.84,-0.04),Vector3(0.05,0.36,0.93),X,X,-0.30,-0.16,0.20,0.02],[0.42,Vector3(0.06,0.84,-0.28),Vector3(0.03,0.97,-0.10),X,X,-0.12,-0.04,0.06,0.05],
			[0.46,Vector3(0.04,0.66,-0.45),Vector3(0.02,0.66,-0.75),X,X,0.0,0.02,-0.10,0.11],[0.50,Vector3(0.03,0.42,-0.52),Vector3(0.0,0.04,-1.0),X,X,0.06,0.04,-0.26,0.17],
			[0.57,Vector3(0.02,0.10,-0.44),Vector3(-0.04,-0.72,-0.69),X,X,0.10,0.06,-0.44,0.25],[0.70,Vector3(0.02,0.05,-0.38),Vector3(-0.08,-0.80,-0.58),X,X,0.08,0.05,-0.46,0.26],
			[0.84,Vector3(0.07,0.10,-0.40),Vector3(-0.12,-0.10,-0.99),X,X,-0.10,0.0,-0.24,0.16]],
		UPPER:[[0.35,Vector3(0.25,0.05,-0.08),Vector3(0.52,-0.56,0.64),X,X,-0.50,-0.48,-0.20,0.25],[0.42,Vector3(0.27,0.05,-0.30),Vector3(0.72,-0.66,-0.15),X,X,-0.24,-0.16,-0.20,0.22],
			[0.46,Vector3(0.17,0.16,-0.44),Vector3(0.48,-0.38,-0.79),X,X,-0.06,0.08,-0.12,0.16],[0.50,Vector3(0.04,0.36,-0.51),Vector3(0.02,0.12,-0.99),X,X,0.08,0.26,-0.02,0.08],
			[0.57,Vector3(-0.12,0.68,-0.38),Vector3(-0.52,0.76,-0.38),X,X,0.20,0.46,0.12,0.02],[0.68,Vector3(-0.17,0.80,-0.18),Vector3(-0.56,0.70,0.44),X,X,0.24,0.54,0.16,0.02],
			[0.84,Vector3(-0.06,0.46,-0.30),Vector3(-0.34,0.90,-0.10),X,X,0.02,0.22,0.02,0.07]],
		STRAIGHT:[[0.35,Vector3(0.22,0.22,-0.10),Vector3(-0.10,0.10,-0.99),X,X,-0.50,-0.40,-0.04,0.13],[0.50,Vector3(0.02,0.40,-0.54),Vector3(0.0,0.04,-1.0),X,X,0.08,0.24,-0.22,0.17],
			[0.62,Vector3(0.02,0.40,-0.54),Vector3(0.0,0.03,-1.0),X,X,0.10,0.26,-0.24,0.17]]},
	# Kurz gefasst, Klinge nach vorn (Kampfmesser)
	&"blade":{
		HOOK:[[0.35,Vector3(0.33,0.46,-0.12),Vector3(0.66,0.32,-0.68),Vector3(-0.10,0.48,-0.24),X,0.02,-0.45,-0.06,0.12],[0.43,Vector3(0.28,0.46,-0.36),Vector3(0.60,0.14,-0.79),Vector3(-0.11,0.47,-0.21),X,0.12,-0.05,-0.12,0.13],
			[0.50,Vector3(0.02,0.42,-0.51),Vector3(-0.18,0.02,-0.98),Vector3(-0.13,0.44,-0.18),X,0.34,0.32,-0.18,0.14],[0.60,Vector3(-0.22,0.34,-0.32),Vector3(-0.94,-0.08,-0.33),Vector3(-0.17,0.40,-0.10),X,0.44,0.62,-0.18,0.15]],
		UPPER:[[0.35,Vector3(0.24,0.02,-0.06),Vector3(0.05,-0.16,-0.98),Vector3(-0.09,0.48,-0.30),X,0.0,-0.40,-0.24,0.24],[0.43,Vector3(0.17,0.08,-0.34),Vector3(0.0,0.10,-0.99),Vector3(-0.12,0.48,-0.26),X,0.14,-0.05,-0.22,0.20],
			[0.50,Vector3(0.04,0.27,-0.53),Vector3(-0.02,0.46,-0.89),Vector3(-0.15,0.46,-0.20),X,0.32,0.30,-0.10,0.12],[0.62,Vector3(0.02,0.40,-0.50),Vector3(-0.02,0.60,-0.80),Vector3(-0.16,0.44,-0.18),X,0.36,0.36,-0.04,0.09]],
		OVER:[[0.35,Vector3(0.24,0.82,-0.04),Vector3(0.10,0.80,0.59),Vector3(-0.10,0.48,-0.32),X,-0.05,-0.36,0.10,0.04],[0.43,Vector3(0.18,0.80,-0.30),Vector3(0.05,0.72,-0.69),Vector3(-0.12,0.46,-0.27),X,0.10,-0.05,-0.04,0.07],
			[0.50,Vector3(0.03,0.50,-0.52),Vector3(-0.06,-0.24,-0.97),Vector3(-0.15,0.42,-0.20),X,0.30,0.28,-0.28,0.15],[0.62,Vector3(-0.10,0.18,-0.42),Vector3(-0.35,-0.70,-0.62),Vector3(-0.17,0.38,-0.17),X,0.38,0.42,-0.40,0.20]],
		STRAIGHT:[[0.35,Vector3(0.20,0.34,-0.08),Vector3(0.0,0.06,-1.0),Vector3(-0.09,0.48,-0.30),X,0.0,-0.40,-0.08,0.12],[0.50,Vector3(0.01,0.45,-0.55),Vector3(0.0,0.05,-1.0),Vector3(-0.15,0.44,-0.18),X,0.34,0.36,-0.22,0.15],
			[0.60,Vector3(0.01,0.45,-0.55),Vector3(-0.10,0.04,-0.99),Vector3(-0.15,0.44,-0.18),X,0.36,0.38,-0.22,0.15]]},
}
## Deckung: Mitte, rechts, links, oben, unten. Je [at, way] der Waffe.
const GUARD := [[Vector3(0.17,0.40,-0.37),Vector3(-0.82,0.52,-0.24)],[Vector3(0.23,0.25,-0.37),Vector3(0.14,0.98,-0.14)],[Vector3(-0.09,0.26,-0.41),Vector3(-0.16,0.97,-0.16)],
	[Vector3(0.25,0.74,-0.31),Vector3(-0.98,0.10,-0.16)],[Vector3(0.23,0.30,-0.37),Vector3(-0.84,-0.50,-0.20)]]


static func family(item: StringName) -> StringName:
	match item:
		&"",&"brass_knuckles",&"spy_watch": return &"fists"
		&"katana": return &"long"
		&"bat",&"sledge": return &"club"
		&"katanas": return &"dual"
		&"pitchfork": return &"fork"
		&"knife": return &"icepick"
		&"combat_knife": return &"blade"
	return &"single"


static func active(fists: Vector3) -> bool:
	return fists.y>=1.5 or fists.y==0.0 and (fists.z>=0.5 or fists.x==9.0)


static func _flip(v: Vector3) -> Vector3:
	return Vector3(-v.x,v.y,v.z)


static func _mix(a: Array, b: Array, share: float) -> Array:
	var out := [0.0]
	for i in range(1,5):
		var one: Vector3 = a[i]
		var two: Vector3 = b[i]
		if not one.is_finite() or not two.is_finite():
			out.append(two if two.is_finite() else one)
		elif i in [2,4]:
			var way := one.lerp(two,share)
			out.append(way.normalized() if way.length()>0.05 else two)
		else:
			out.append(one.lerp(two,share))
	for i in range(5,9):
		out.append(lerpf(a[i],b[i],share))
	return out


## Schlüssel der Reihe nach, weich hinein und hinaus. Zwischen WIND und HIT beschleunigt der Schlag.
static func _along(keys: Array, rest: Array, p: float) -> Array:
	var before := rest
	var from := 0.0
	for key: Array in keys:
		if p<=key[0]:
			var share := (p-from)/maxf(0.001,key[0]-from)
			if from==0.0:
				share = 1.0-pow(1.0-share,2.4)
			return _mix(before,key,share)
		before = key
		from = key[0]
	return _mix(before,rest,smoothstep(0.0,1.0,(p-from)/maxf(0.001,1.0-from)))


static func _mirror(key: Array, swap: bool) -> Array:
	if swap:
		return [key[0],_flip(key[3]) if key[3].is_finite() else X,_flip(key[4]) if key[4].is_finite() else X,_flip(key[1]),_flip(key[2]) if key[2].is_finite() else X,-key[5],-key[6],key[7],key[8]]
	# Beide Hände am Griff: Rechts bleibt vorn am Griff, nur der Bogen läuft andersherum.
	return [key[0],_flip(key[1])+Vector3(0.03,0,0),_flip(key[2]),X,X,-key[5],-key[6],key[7],key[8]]


## Ganze Haltung: [_, at, way, off, off_way, yaw, twist, pitch, drop]; off = INF heißt: linke Hand am Griff.
static func sample(item: StringName, fists: Vector3, time: float) -> Array:
	var kind := family(item)
	var rest: Array = STANCE[kind].duplicate()
	if fists.y>=1.5:
		var p := clampf(fists.y-2.0,0.0,1.0)
		var blow := absf(fists.x)
		var type: float = STRAIGHT if blow>0.9 else HOOK if blow>0.7 else UPPER if blow>0.5 else OVER
		var left := fists.x<0.0
		match kind:
			&"fists":
				var keys: Array = STROKES.fists[type]
				return _along(keys.map(func(key): return _mirror(key,true)) if left else keys,rest,p)
			&"long",&"club",&"fork":
				var keys: Array = STROKES.long[type if kind!=&"fork" or type in [HOOK,OVER] else STRAIGHT]
				return _along(keys.map(func(key): return _mirror(key,false)) if left else keys,rest,p)
			&"dual":
				return _dual(type,left,rest,p)
			_:
				if left and fists.z>0.2:
					# Rückhand: Die Waffe selbst kommt von links.
					var back := _along(STROKES[&"blade" if kind!=&"single" else &"long"][type].map(func(key): return _mirror(key,false)),rest,p)
					back[3] = Vector3(-0.17,0.42,-0.24)
					return back
				if left:
					# Die leere Linke schlägt, die Waffe bleibt zurückgezogen.
					var blow_left := _along(STROKES.fists[type].map(func(key): return _mirror(key,true)),rest,p)
					blow_left[1] = rest[1]+Vector3(0.05,0,0.12)*sin(PI*p)
					blow_left[2] = rest[2]
					return blow_left
				var short: bool = kind in [&"blade",&"icepick"]
				var out := _along(STROKES[&"blade" if short else &"long"][type],rest,p)
				if kind==&"icepick":
					# Klinge unten aus der Faust: Sie zieht hinterher, von oben sticht sie senkrecht.
					var down := Vector3(-0.30,-0.84,-0.46) if type!=OVER else Vector3(0.0,-0.72,-0.70)
					out[2] = rest[2].lerp(down,smoothstep(0.0,WIND,p)*(1.0-smoothstep(0.8,1.0,p))).normalized()
				if not short:
					out[3] = Vector3(-0.17,0.38,-0.26).lerp(rest[3],smoothstep(0.7,1.0,p))+Vector3(-0.08,0,0.10)*sin(PI*p)
				return out
	if fists.z>1.5:
		return _guard(kind,rest,fists.x,clampf(fists.z-3.0,-1.0,1.0))
	if kind==&"fists" and fists.x!=9.0:
		# Fäuste dicht am Gesicht. Wohin er deckt, zeigen sie nur mit ein paar Zentimetern (x zur Seite, z über/unter 0.8).
		var up := clampf((fists.z-0.8)*4.0,-1.0,1.0)
		for i in [1,3]:
			rest[i] += Vector3(fists.x*0.045,up*0.030 if up>0.0 else up*0.075,0.0)
	# Nie ganz still: Gewicht von einem Bein aufs andere, die Hände atmen mit.
	var bounce := sin(time*5.4)
	rest[1] += Vector3(sin(time*2.7)*0.010,bounce*0.010,cos(time*2.7)*0.012)
	if rest[3].is_finite():
		rest[3] += Vector3(-sin(time*2.7+0.8)*0.012,sin(time*5.4+1.1)*0.011,sin(time*2.7)*0.014)
	rest[6] += sin(time*2.7)*0.05
	rest[8] += bounce*0.012
	if fists.x==9.0 or fists.z<0.5:
		# Getroffen: Die Deckung reißt auf, er fällt nach hinten.
		rest[1] = Vector3(0.31,0.30,-0.20)
		rest[3] = Vector3(-0.31,0.36,-0.16) if rest[3].is_finite() else X
		if rest[2].is_finite():
			rest[2] = (rest[2]+Vector3(0.9,-0.2,0.0)).normalized()
		rest[7] = 0.16
	return rest


## Zwei Klingen: Die eine schneidet, die andere kommt einen Augenblick später hinterher. Von oben fallen beide als Kreuz.
static func _dual(type: float, left: bool, rest: Array, p: float) -> Array:
	var none: Array = STANCE[&"long"]
	var lead := _along(STROKES.long[type],none,p)
	var late := _along(STROKES.long[type],none,clampf(p-0.075,0.0,1.0) if p>0.35 else p)
	var out := lead.duplicate()
	if type==OVER:
		out[1] = lead[1]+Vector3(0.10,0,0)
		out[2] = (lead[2]+Vector3(-0.30,0,0)).normalized()
		out[3] = lead[1]+Vector3(-0.17,-0.02,0.02)
		out[4] = (lead[2]+Vector3(0.30,0,0)).normalized()
	else:
		# Die zweite läuft denselben Bogen, etwas tiefer und enger.
		var second := [late[1]+Vector3(-0.13,-0.10,0.03),late[2]]
		if left:
			out = [0.0,_flip(second[0]),_flip(second[1]),_flip(lead[1]),_flip(lead[2]),-lead[5],-lead[6],lead[7],lead[8]]
		else:
			out[3] = second[0]
			out[4] = second[1]
	var share := smoothstep(0.0,0.16,p)*(1.0-smoothstep(0.80,1.0,p))
	return _mix(rest,out,share)


static func _guard(kind: StringName, rest: Array, x: float, y: float) -> Array:
	var out := rest.duplicate()
	out[5] = rest[5]*0.4
	out[6] = -x*0.16
	out[7] = -0.06-maxf(0.0,y)*0.18+minf(0.0,y)*-0.06
	out[8] = 0.13+maxf(0.0,y)*0.08
	if kind==&"fists":
		# Block: Unterarme senkrecht vor dem Gesicht, Ellbogen zusammen. Die Seite verschiebt ihn nur ein wenig.
		for i in [1,3]:
			var side := 1.0 if i==1 else -1.0
			out[i] = Vector3(side*0.068+x*0.08,0.540+side*0.010-maxf(0.0,y)*0.18-minf(0.0,y)*0.04,-0.225)
		return out
	var shares := [maxf(0.0,1.0-absf(x)-absf(y)),maxf(0.0,x),maxf(0.0,-x),maxf(0.0,-y),maxf(0.0,y)]
	var sum := 0.0
	var at := Vector3.ZERO
	var way := Vector3.ZERO
	for i in 5:
		sum += shares[i]
		at += GUARD[i][0]*shares[i]
		way += GUARD[i][1]*shares[i]
	out[1] = at/sum
	out[2] = (way/sum).normalized()
	if kind==&"dual":
		# Gekreuzte Klingen vor dem Körper.
		var middle := Vector3(x*0.13,0.33-y*0.22,-0.38)
		out[1] = middle+Vector3(0.13,0,0)
		out[3] = middle+Vector3(-0.13,0,0.02)
		out[2] = Vector3(-0.52+x*0.35,0.82,-0.24).normalized()
		out[4] = Vector3(0.52+x*0.35,0.82,-0.24).normalized()
	elif kind in [&"icepick"]:
		out[2] = Vector3(-0.35+x*0.5,-0.88,-0.30).normalized()
	if kind in [&"single",&"blade",&"icepick"]:
		# Die freie Hand stützt, bei Schlagwaffen am anderen Ende.
		out[3] = out[1]+out[2]*0.17+Vector3(-0.02,-0.03,0.05) if kind==&"single" else Vector3(-0.09+x*0.08,0.50-y*0.18,-0.27)
	return out


## Aus dem Rumpfraum in den Kameraraum der Ich-Ansicht: gleiche Bewegung, so geschoben, dass man sie sieht.
static func to_view(at: Vector3, twist: float, bare: bool) -> Vector3:
	var turned := at.rotated(Vector3.UP,twist*0.55)
	if not bare:
		# Hoch über dem Kopf wären nur Ärmel zu sehen: Die Hände bleiben am oberen Bildrand.
		var high := maxf(0.0,turned.y-0.55)
		turned.y -= high*0.62
		turned.z -= high*0.55
	if bare:
		return Vector3(turned.x*1.55,(turned.y-0.42)*0.72-0.235,turned.z*1.05-0.22)
	return Vector3(turned.x*1.02,(turned.y-0.42)*0.80-0.085,turned.z-0.20)


## Funken, wo Metall auf Metall trifft.
static func sparks(world: Node3D, at: Vector3) -> void:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 18
	burst.lifetime = 0.34
	burst.spread = 180.0
	burst.initial_velocity_min = 1.6
	burst.initial_velocity_max = 4.6
	burst.gravity = Vector3(0,-9,0)
	burst.particle_flag_align_y = true
	burst.scale_amount_min = 0.5
	var streak := BoxMesh.new()
	streak.size = Vector3(0.007,0.075,0.007)
	streak.material = _glow(Color("#ffd98a"))
	burst.mesh = streak
	world.add_child(burst)
	burst.global_position = at
	burst.emitting = true
	world.get_tree().create_timer(0.6).timeout.connect(burst.queue_free)


## Heller Strich, wo die Klinge durchgeht: kind = Art des Schlags, side = Richtung.
static func slash(world: Node3D, at: Vector3, type: float, side: float) -> void:
	var view := world.get_viewport().get_camera_3d()
	if not view:
		return
	var line := MeshInstance3D.new()
	var quad := PrismMesh.new()
	quad.size = Vector3(0.050,1.25,0.002)
	quad.material = _glow(Color("#f2fbff"))
	line.mesh = quad
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(line)
	line.global_transform = Transform3D(view.global_basis*Basis(Vector3.BACK,(PI*0.5+0.18*side if type==HOOK else side*-0.75 if type==UPPER else 0.10*side)),at+view.global_basis.z*0.22)
	line.scale = Vector3(1.0,0.35,1.0)
	var move := line.create_tween()
	move.tween_property(line,"scale",Vector3(0.75,1.0,1.0),0.05)
	move.tween_property(line,"scale",Vector3(0.02,1.12,1.0),0.09)
	move.tween_callback(line.queue_free)


static var _glows := {}
static func _glow(tint: Color) -> StandardMaterial3D:
	if not _glows.has(tint):
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = tint
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glows[tint] = paint
	return _glows[tint]


## Lage der Waffe: Spitze nach way, die Schneide (-Y) dahin, wohin die Klinge gerade läuft. edge merkt sich die Schneide.
static func turn(item: StringName, way: Vector3, before: Vector3, edge: Vector3, delta: float) -> Array:
	way = way.normalized()
	var calm := (preload("res://melee_input.gd").hold(item,way)*Vector3.DOWN).slide(way).normalized()
	if not edge.is_finite():
		edge = calm
	var run := (way-before).slide(way)/maxf(delta,0.001) if before.is_finite() else Vector3.ZERO
	var goal := run.normalized() if run.length()>4.0 else calm
	edge = edge.slide(way).lerp(goal,1.0-exp(-delta*(40.0 if run.length()>4.0 else 9.0)))
	edge = edge.normalized() if edge.length()>0.05 else calm
	return [Basis.looking_at(way,-edge),edge]
