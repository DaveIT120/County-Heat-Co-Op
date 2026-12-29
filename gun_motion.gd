extends RefCounted
## Nachladen und Ansehen, je Bauart eine eigene Bewegung. Eine Bewegung ist eine Tafel aus Stützpunkten [Anteil, Wert];
## first_person_rig.gd und crew_model.gd spielen dieselbe Tafel ab, damit außen und innen das Gleiche zu sehen ist.
##   at, turn     Verschiebung und Drehung der Waffe gegenüber der normalen Haltung
##   hand         Weg der linken Hand: [Anteil, Ort, Abstand]. Orte: rest, mag, bolt, front, lever, round, cover, pocket, away
##   feed, feed_turn, slide, slide_roll, front_turn, front_slide, lever, cover, drum, drum_roll   bewegliche Teile
##   held         [von,bis]-Spannen, in denen das Magazin (bzw. die Patrone, "take":"round") an der Hand hängt
##   gone         [von,bis]-Spannen, in denen es nicht zu sehen ist; am Anfang der Spanne fällt es zu Boden (drop)
##   cues         [Anteil, Geräusch]

const FEED := &"feed"
const ROUND := &"round"
const O := Vector3.ZERO


## Welche Bewegung passt zu Waffe und Magazin.
static func kind(id: StringName, style: StringName, magazine: StringName, boxed: bool) -> StringName:
	if style in [&"launcher",&"flamethrower"]:
		return style
	if magazine!=&"" and not boxed:
		return &"swap"
	if magazine!=&"" and id==&"bullpup_smg":
		return &"bullpup"
	match id:
		&"full_rifle": return &"rock"
		&"bullpup_smg": return &"top"
		&"machine_pistol": return &"stick"
		&"glock_auto": return &"flick"
		&"deagle": return &"cannon"
		&"pdw",&"drum_shotgun",&"silent_rifle",&"burst_carbine": return &"rifle"
		&"minigun": return &"belt"
	match style:
		&"rifle",&"carbine": return &"rifle"
		&"mounted": return &"belt"
	return style


static func seconds(what: StringName, action: StringName, reload: float) -> float:
	if action==&"reload":
		return reload
	if action==&"reload_shell":
		return 0.46
	return {&"revolver":2.9,&"lever":2.7,&"belt":3.1,&"launcher":3.0}.get(what,2.7)


static func sample(track: Array, p: float) -> Variant:
	if p<=track[0][0]:
		return track[0][1]
	for i in range(1,track.size()):
		if p<track[i][0]:
			return lerp(track[i-1][1],track[i][1],smoothstep(0.0,1.0,(p-track[i-1][0])/(track[i][0]-track[i-1][0])))
	return track[-1][1]


static func inside(spans: Array, p: float) -> bool:
	for span: Array in spans:
		if p>=span[0] and p<span[1]:
			return true
	return false


## Stellt die beweglichen Teile und liefert den Ort der linken Hand im Raum der Waffe.
## places: Orte außerhalb der Waffe (rest, pocket, away), schon in den Raum der Waffe umgerechnet.
static func drive(model: Dictionary, geometry: Node3D, plan: Dictionary, p: float, places: Dictionary, count := 2) -> Vector3:
	var rests: Dictionary = model.rests
	_joint(model,"slide",Vector3(0,0,_value(plan,"slide",p)),Vector3(0,0,_value(plan,"slide_roll",p)))
	_joint(model,"front",Vector3(0,0,_value(plan,"front_slide",p)),Vector3(_value(plan,"front_turn",p),0,0))
	_joint(model,"lever",O,Vector3(_value(plan,"lever",p),0,0))
	# Sitzt ein Visier auf dem Deckel, geht er nur einen Spalt auf.
	_joint(model,"cover",O,Vector3(_value(plan,"cover",p)*(0.25 if model.get("scoped",false) else 1.0),0,0))
	if plan.has("drum"):
		_joint(model,"magazine",Vector3(_value(plan,"drum",p),0,0),Vector3(0,0,_value(plan,"drum_roll",p)))
	var feed: Node3D = model.feed_mount
	var rounds: Array = model.get("rounds",[]).slice(-count)
	var shift: Vector3 = sample(plan.feed,p) if plan.has("feed") else O
	var turned: Vector3 = sample(plan.feed_turn,p) if plan.has("feed_turn") else O
	if not plan.has("drum"):
		feed.transform = rests.feed_mount*Transform3D(Basis.from_euler(turned),shift)
	var grab: Vector3 = model.get("grab",Vector3(-0.034,-0.046,0.012))
	var hand := _along(model,geometry,plan.hand,p,places,rounds,grab)
	var take: StringName = plan.get("take",FEED)
	var held := inside(plan.get("held",[]),p)
	var gone := inside(plan.get("gone",[]),p)
	if take==FEED:
		feed.visible = not gone
		if held:
			feed.position = hand-grab-(plan.get("grip",O) as Vector3)
	elif not rounds.is_empty():
		for i in rounds.size():
			var piece: Node3D = rounds[i]
			var seat: Transform3D = model.round_rests[model.rounds.find(piece)]
			piece.transform = seat
			piece.visible = not gone
			if held:
				var frame := place_of(piece.get_parent(),geometry)
				var lead: Vector3 = frame*(model.round_rests[model.rounds.find(rounds[0])] as Transform3D).origin
				piece.position = frame.affine_inverse()*(hand-ROUND_GRIP+(frame*seat.origin-lead))
	return hand


## So greift die Hand Patronen, Schnelllader und Ladestreifen.
const ROUND_GRIP := Vector3(-0.064,-0.016,0.034)


static func _value(plan: Dictionary, key: String, p: float) -> float:
	return sample(plan[key],p) if plan.has(key) else 0.0


static func _joint(model: Dictionary, name: String, shift: Vector3, turn: Vector3) -> void:
	if model.has(name) and model.rests.has(name):
		model[name].transform = model.rests[name]*Transform3D(Basis.from_euler(turn),shift)


static func place_of(node: Node, top: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	while node and node!=top:
		result = (node as Node3D).transform*result
		node = node.get_parent()
	return result


static func _along(model: Dictionary, geometry: Node3D, path: Array, p: float, places: Dictionary, rounds: Array, grab: Vector3) -> Vector3:
	for i in range(1,path.size()):
		if p<path[i][0]:
			var from := _spot(model,geometry,path[i-1],places,rounds,grab)
			var to := _spot(model,geometry,path[i],places,rounds,grab)
			return from.lerp(to,smoothstep(0.0,1.0,clampf((p-path[i-1][0])/(path[i][0]-path[i-1][0]),0.0,1.0)))
	return _spot(model,geometry,path[-1],places,rounds,grab)


static func _spot(model: Dictionary, geometry: Node3D, key: Array, places: Dictionary, rounds: Array, grab: Vector3) -> Vector3:
	var extra: Vector3 = key[2] if key.size()>2 else O
	match key[1]:
		&"mag": return (model.rests.feed_mount as Transform3D).origin+grab+extra
		&"bolt": return place_of(model.slide,geometry).origin+Vector3(0.0,0.012,0.012)+extra
		&"front": return place_of(model.front,geometry)*Vector3(-0.010,-0.010,-0.10)+extra if model.has("front") else places.rest+extra
		&"lever": return place_of(model.lever,geometry)*Vector3(0,-0.045,0.06)+extra
		&"cover": return place_of(model.cover,geometry)*Vector3(0,0.02,0.17)+extra
		&"round":
			if rounds.is_empty():
				return places.rest
			var node: Node3D = rounds[0]
			# Der Abstand gilt in Richtung der Kammer: Bei der Kippflinte schaut sie nach oben.
			var frame := place_of(node.get_parent(),geometry)
			return frame*((model.round_rests[model.rounds.find(node)] as Transform3D).origin+extra)+ROUND_GRIP
	return places[key[1]]+extra


# ---------------------------------------------------------------- Nachladen

static func plan(what: StringName, action: StringName) -> Dictionary:
	if action==&"reload_shell":
		return SHELL
	var book: Dictionary = RELOAD if action==&"reload" else LOOK
	return book.get(what,book[&"rifle"])


## Eine Patrone von unten in das Röhrenmagazin.
const SHELL := {
	"hand":[[0.0,&"pocket"],[0.14,&"pocket"],[0.52,&"round",Vector3(0,-0.055,0.030)],[0.74,&"round"],[0.80,&"round"],[1.0,&"pocket"]],
	"take":ROUND,"held":[[0.0,0.76]],"gone":[[0.76,2.0]],"cues":[[0.62,&"shell_in"]],
}
## Haltung dazu: Waffe auf die Seite gelegt, Ladeöffnung zur Hand.
const SHELL_AT := Vector3(-0.035,0.060,0.010)
const SHELL_TURN := Vector3(0.24,-0.16,-0.62)

const RELOAD := {
	&"rifle":{
		"at":[[0.0,O],[0.12,Vector3(-0.05,0.050,0.0)],[0.70,Vector3(-0.05,0.055,0.0)],[0.80,Vector3(-0.055,0.040,0.02)],[0.90,Vector3(-0.05,0.035,0.02)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.20,-0.18,-0.40)],[0.28,Vector3(0.26,-0.22,-0.50)],[0.46,Vector3(0.20,-0.18,-0.40)],[0.62,Vector3(0.22,-0.20,-0.46)],[0.66,Vector3(0.34,-0.18,-0.40)],[0.76,Vector3(0.12,0.10,0.30)],[0.86,Vector3(0.10,0.12,0.36)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.11,&"mag"],[0.16,&"mag"],[0.28,&"mag",Vector3(-0.03,-0.16,0.03)],[0.37,&"pocket"],[0.44,&"pocket"],[0.57,&"mag",Vector3(-0.01,-0.11,0.03)],[0.64,&"mag"],[0.68,&"mag"],[0.77,&"bolt"],[0.86,&"bolt"],[0.90,&"bolt",Vector3(-0.02,0.03,0.03)],[1.0,&"rest"]],
		"held":[[0.16,0.31],[0.44,0.64]],"gone":[[0.31,0.44]],"drop":0.31,
		"slide":[[0.78,0.0],[0.84,0.070],[0.88,0.0]],
		"cues":[[0.15,&"mag_out"],[0.63,&"mag_in"],[0.80,&"bolt"]],
	},
	# Sturmgewehr mit Bananenmagazin: nach vorn heraushebeln, neues vorn einhaken und hochschwenken.
	&"rock":{
		"at":[[0.0,O],[0.12,Vector3(-0.055,0.060,0.02)],[0.72,Vector3(-0.055,0.055,0.02)],[0.84,Vector3(-0.045,0.050,0.03)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.28,-0.10,-0.55)],[0.26,Vector3(0.34,-0.16,-0.66)],[0.50,Vector3(0.24,-0.10,-0.52)],[0.66,Vector3(0.36,-0.08,-0.60)],[0.78,Vector3(0.30,0.06,-0.75)],[0.88,Vector3(0.26,0.06,-0.70)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.11,&"mag"],[0.15,&"mag"],[0.24,&"mag",Vector3(-0.01,-0.05,-0.07)],[0.30,&"mag",Vector3(-0.05,-0.17,-0.08)],[0.38,&"pocket"],[0.44,&"pocket"],[0.56,&"mag",Vector3(0.0,-0.04,-0.07)],[0.65,&"mag"],[0.69,&"mag"],[0.78,&"bolt",Vector3(0.0,-0.03,0.0)],[0.87,&"bolt",Vector3(0.0,-0.03,0.0)],[1.0,&"rest"]],
		"feed_turn":[[0.15,O],[0.24,Vector3(-0.55,0,0)],[0.31,Vector3(-0.8,0,0.2)],[0.44,Vector3(-0.8,0,0)],[0.56,Vector3(-0.55,0,0)],[0.65,O]],
		"held":[[0.15,0.31],[0.44,0.65]],"gone":[[0.31,0.44]],"drop":0.31,
		"slide":[[0.79,0.0],[0.85,0.080],[0.89,0.0]],
		"cues":[[0.17,&"mag_out"],[0.63,&"mag_in"],[0.81,&"bolt"]],
	},
	# MP: Verschluss hinten einhängen, Magazin wechseln, Verschluss mit der flachen Hand herunterschlagen.
	&"smg":{
		"at":[[0.0,O],[0.10,Vector3(-0.05,0.040,0.0)],[0.80,Vector3(-0.055,0.055,0.0)],[0.86,Vector3(-0.055,0.030,0.0)],[1.0,O]],
		"turn":[[0.0,O],[0.10,Vector3(0.12,0.06,0.28)],[0.22,Vector3(0.14,0.04,0.20)],[0.32,Vector3(0.24,-0.20,-0.44)],[0.64,Vector3(0.22,-0.18,-0.40)],[0.68,Vector3(0.32,-0.16,-0.36)],[0.79,Vector3(0.10,0.04,0.16)],[0.84,Vector3(-0.02,0.04,0.12)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.09,&"bolt"],[0.17,&"bolt"],[0.26,&"mag"],[0.29,&"mag"],[0.38,&"mag",Vector3(-0.04,-0.15,0.02)],[0.45,&"pocket"],[0.50,&"pocket"],[0.61,&"mag",Vector3(-0.01,-0.10,0.02)],[0.67,&"mag"],[0.70,&"mag"],[0.79,&"bolt",Vector3(-0.02,0.09,-0.02)],[0.83,&"bolt",Vector3(0.0,0.0,0.0)],[0.88,&"bolt",Vector3(-0.03,-0.05,0.0)],[1.0,&"rest"]],
		"held":[[0.29,0.41],[0.50,0.67]],"gone":[[0.41,0.50]],"drop":0.41,
		"slide":[[0.10,0.0],[0.17,0.070],[0.82,0.070],[0.84,0.0]],
		"cues":[[0.12,&"bolt"],[0.29,&"mag_out"],[0.66,&"mag_in"],[0.82,&"slap"]],
	},
	&"bullpup":{
		"at":[[0.0,O],[0.13,Vector3(-0.075,0.075,-0.13)],[0.70,Vector3(-0.075,0.075,-0.13)],[0.82,Vector3(-0.060,0.050,-0.02)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.42,-0.30,-0.42)],[0.30,Vector3(0.46,-0.34,-0.50)],[0.62,Vector3(0.42,-0.30,-0.44)],[0.67,Vector3(0.54,-0.26,-0.40)],[0.80,Vector3(0.12,0.06,0.18)],[0.90,Vector3(0.10,0.08,0.22)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.13,&"mag"],[0.17,&"mag"],[0.28,&"mag",Vector3(-0.05,-0.15,0.05)],[0.37,&"pocket"],[0.44,&"pocket"],[0.58,&"mag",Vector3(-0.02,-0.11,0.03)],[0.65,&"mag"],[0.69,&"mag"],[0.80,&"bolt"],[0.89,&"bolt"],[1.0,&"rest"]],
		"held":[[0.17,0.31],[0.44,0.65]],"gone":[[0.31,0.44]],"drop":0.31,
		"slide":[[0.81,0.0],[0.87,0.060],[0.90,0.0]],
		"cues":[[0.16,&"mag_out"],[0.64,&"mag_in"],[0.82,&"bolt"]],
	},
	# Magazin oben auf dem Gehäuse: hinten anheben, nach hinten abziehen, neues auflegen und andrücken.
	&"top":{
		"at":[[0.0,O],[0.13,Vector3(-0.06,-0.010,-0.06)],[0.78,Vector3(-0.06,-0.005,-0.06)],[0.90,Vector3(-0.04,0.03,-0.01)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(-0.10,0.22,0.34)],[0.30,Vector3(-0.06,0.26,0.42)],[0.60,Vector3(-0.10,0.20,0.32)],[0.70,Vector3(-0.17,0.18,0.28)],[0.80,Vector3(0.02,0.10,0.10)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.12,&"mag"],[0.16,&"mag"],[0.23,&"mag",Vector3(-0.01,0.05,0.03)],[0.31,&"mag",Vector3(-0.12,0.06,0.10)],[0.38,&"pocket"],[0.44,&"pocket"],[0.58,&"mag",Vector3(-0.02,0.07,0.04)],[0.67,&"mag"],[0.72,&"mag"],[0.82,&"bolt",Vector3(-0.03,0.0,0.0)],[0.91,&"bolt",Vector3(-0.03,0.0,0.0)],[1.0,&"rest"]],
		"feed_turn":[[0.16,O],[0.23,Vector3(-0.16,0,0)],[0.31,Vector3(-0.2,0.3,0.4)],[0.44,Vector3(-0.2,0.2,0.2)],[0.58,Vector3(-0.16,0,0)],[0.67,O]],
		"held":[[0.16,0.33],[0.44,0.67]],"gone":[[0.33,0.44]],"drop":0.33,
		"slide":[[0.83,0.0],[0.88,0.055],[0.92,0.0]],
		"cues":[[0.17,&"mag_out"],[0.66,&"mag_in"],[0.84,&"bolt"]],
	},
	# Pistole: Magazin fällt von selbst, der Schlitten steht offen und schnappt am Ende vor.
	&"pistol":{
		"at":[[0.0,O],[0.14,Vector3(-0.075,0.120,-0.005)],[0.62,Vector3(-0.075,0.115,-0.005)],[0.70,Vector3(-0.075,0.140,-0.005)],[0.84,Vector3(-0.060,0.100,-0.030)],[1.0,O]],
		"turn":[[0.0,O],[0.14,Vector3(0.42,0.26,-0.32)],[0.24,Vector3(0.48,0.28,-0.38)],[0.60,Vector3(0.42,0.26,-0.32)],[0.68,Vector3(0.52,0.24,-0.26)],[0.80,Vector3(0.10,0.06,-0.06)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.16,&"pocket"],[0.34,&"pocket"],[0.54,&"mag",Vector3(-0.005,-0.13,0.035)],[0.65,&"mag"],[0.71,&"mag"],[0.84,&"rest"],[1.0,&"rest"]],
		"feed":[[0.08,O],[0.22,Vector3(0,-0.19,0.055)],[0.23,O]],
		"held":[[0.34,0.65]],"gone":[[0.22,0.34]],"drop":0.22,
		"slide":[[0.0,0.0],[0.04,0.040],[0.77,0.040],[0.79,0.0]],
		"cues":[[0.08,&"mag_out"],[0.64,&"mag_in"],[0.77,&"slide"]],
	},
	# Glock 18: leeres Magazin mit einem Schlenker zur Seite hinausgeworfen.
	&"flick":{
		"at":[[0.0,O],[0.10,Vector3(-0.050,0.115,-0.030)],[0.18,Vector3(-0.095,0.130,-0.030)],[0.60,Vector3(-0.070,0.125,-0.005)],[0.80,Vector3(-0.065,0.105,-0.020)],[1.0,O]],
		"turn":[[0.0,O],[0.09,Vector3(0.20,-0.10,0.45)],[0.18,Vector3(0.30,0.34,-1.05)],[0.30,Vector3(0.44,0.26,-0.44)],[0.60,Vector3(0.42,0.24,-0.34)],[0.67,Vector3(0.54,0.20,-0.28)],[0.80,Vector3(0.06,0.0,0.10)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.14,&"pocket"],[0.34,&"pocket"],[0.54,&"mag",Vector3(-0.005,-0.16,0.035)],[0.64,&"mag"],[0.69,&"mag"],[0.79,&"bolt",Vector3(0,0.06,0.02)],[0.86,&"bolt",Vector3(0,0.06,0.05)],[1.0,&"rest"]],
		"feed":[[0.09,O],[0.20,Vector3(-0.03,-0.24,0.04)],[0.21,O]],
		"held":[[0.34,0.64]],"gone":[[0.20,0.34]],"drop":0.20,
		"slide":[[0.0,0.0],[0.04,0.040],[0.80,0.040],[0.84,0.046],[0.86,0.0]],
		"cues":[[0.10,&"mag_out"],[0.63,&"mag_in"],[0.85,&"slide"]],
	},
	# Deagle: schwer und langsam, der Schlitten wird mit der ganzen Hand durchgezogen.
	&"cannon":{
		"at":[[0.0,O],[0.14,Vector3(-0.080,0.110,-0.010)],[0.62,Vector3(-0.080,0.105,-0.010)],[0.67,Vector3(-0.080,0.140,-0.010)],[0.78,Vector3(-0.090,0.100,0.000)],[0.88,Vector3(-0.085,0.105,0.020)],[1.0,O]],
		"turn":[[0.0,O],[0.14,Vector3(0.36,0.30,-0.46)],[0.30,Vector3(0.44,0.32,-0.54)],[0.60,Vector3(0.38,0.28,-0.44)],[0.66,Vector3(0.56,0.26,-0.36)],[0.77,Vector3(0.12,0.34,0.36)],[0.86,Vector3(0.16,0.36,0.42)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.10,&"mag"],[0.13,&"mag"],[0.24,&"mag",Vector3(-0.03,-0.17,0.05)],[0.33,&"pocket"],[0.40,&"pocket"],[0.55,&"mag",Vector3(-0.005,-0.13,0.035)],[0.64,&"mag"],[0.68,&"mag"],[0.77,&"bolt",Vector3(-0.01,0.080,0.030)],[0.86,&"bolt",Vector3(-0.01,0.080,0.030)],[1.0,&"rest"]],
		"held":[[0.13,0.27],[0.40,0.64]],"gone":[[0.27,0.40]],"drop":0.27,
		"slide":[[0.78,0.0],[0.85,0.048],[0.88,0.0]],
		"cues":[[0.12,&"mag_out"],[0.63,&"mag_in"],[0.79,&"bolt"],[0.87,&"slide"]],
	},
	&"stick":{
		"at":[[0.0,O],[0.13,Vector3(-0.080,0.125,-0.030)],[0.66,Vector3(-0.080,0.130,-0.030)],[0.80,Vector3(-0.075,0.085,-0.020)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.38,0.20,-0.40)],[0.26,Vector3(0.44,0.22,-0.48)],[0.60,Vector3(0.38,0.20,-0.38)],[0.66,Vector3(0.50,0.18,-0.32)],[0.78,Vector3(0.02,0.14,0.08)],[0.88,Vector3(0.05,0.14,0.08)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.10,&"mag",Vector3(0,-0.07,0)],[0.14,&"mag",Vector3(0,-0.07,0)],[0.26,&"mag",Vector3(-0.03,-0.27,0.03)],[0.34,&"pocket"],[0.40,&"pocket"],[0.54,&"mag",Vector3(0,-0.22,0.02)],[0.63,&"mag",Vector3(0,-0.07,0)],[0.67,&"mag",Vector3(0,-0.07,0)],[0.78,&"bolt",Vector3(-0.01,0.025,0)],[0.87,&"bolt",Vector3(-0.01,0.025,0)],[1.0,&"rest"]],
		"held":[[0.14,0.29],[0.40,0.63]],"grip":Vector3(0,-0.07,0),"gone":[[0.29,0.40]],"drop":0.29,
		"slide":[[0.79,0.0],[0.85,0.075],[0.88,0.0]],
		"cues":[[0.13,&"mag_out"],[0.62,&"mag_in"],[0.81,&"bolt"]],
	},
	# Trommel heraus, Mündung hoch: Hülsen fallen; Mündung runter: Schnelllader hinein; mit einem Ruck zu.
	&"revolver":{
		"at":[[0.0,O],[0.13,Vector3(-0.050,0.070,0.0)],[0.24,Vector3(-0.045,0.100,-0.02)],[0.42,Vector3(-0.065,0.055,-0.01)],[0.70,Vector3(-0.065,0.050,-0.01)],[0.79,Vector3(-0.030,0.080,0.0)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.24,-0.10,-0.30)],[0.24,Vector3(1.05,-0.05,-0.20)],[0.31,Vector3(1.10,-0.05,-0.20)],[0.42,Vector3(-0.40,0.22,-0.12)],[0.70,Vector3(-0.36,0.22,-0.12)],[0.77,Vector3(0.10,0.05,0.65)],[0.82,Vector3(0.14,0.0,-0.18)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.13,&"round",Vector3(-0.03,-0.03,-0.04)],[0.24,&"round",Vector3(-0.03,-0.02,-0.05)],[0.35,&"pocket"],[0.40,&"pocket"],[0.55,&"round",Vector3(0,0.02,0.10)],[0.63,&"round"],[0.67,&"round",Vector3(0,0,0.015)],[0.75,&"away"],[0.84,&"away"],[1.0,&"rest"]],
		"take":ROUND,"held":[[0.40,0.67]],"gone":[[-1.0,0.40],[0.67,2.0]],"drop":0.67,"spill":0.27,
		"drum":[[0.07,0.0],[0.14,-0.062],[0.75,-0.062],[0.78,0.0]],"drum_roll":[[0.10,0.0],[0.30,1.2],[0.70,1.2],[0.95,TAU]],
		"cues":[[0.09,&"cylinder"],[0.27,&"brass"],[0.61,&"shell_in"],[0.77,&"latch_shut"]],
	},
	# Kippflinte: Läufe klappen auf, die leeren Hülsen springen heraus, zwei neue Patronen von oben hinein, zuschlagen.
	&"break":{
		"at":[[0.0,O],[0.12,Vector3(-0.085,0.050,-0.04)],[0.24,Vector3(-0.115,0.070,-0.05)],[0.74,Vector3(-0.115,0.070,-0.05)],[0.82,Vector3(-0.080,0.070,-0.02)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.02,0.16,0.10)],[0.24,Vector3(-0.10,0.30,0.14)],[0.30,Vector3(-0.16,0.30,0.14)],[0.60,Vector3(-0.14,0.30,0.14)],[0.67,Vector3(-0.20,0.30,0.14)],[0.74,Vector3(-0.12,0.26,0.12)],[0.81,Vector3(-0.22,0.08,0.04)],[0.87,Vector3(0.04,0.02,0.0)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.18,&"rest"],[0.33,&"pocket"],[0.40,&"pocket"],[0.54,&"round",Vector3(0,0.045,0.150)],[0.60,&"round",Vector3(0,0.0,0.075)],[0.67,&"round"],[0.71,&"round",Vector3(0,0.02,0.06)],[0.79,&"front",Vector3(-0.02,-0.03,-0.04)],[0.85,&"front"],[1.0,&"rest"]],
		"take":ROUND,"held":[[0.40,0.67]],"gone":[[0.23,0.40]],"drop":0.23,
		"slide_roll":[[0.05,0.0],[0.10,-0.5],[0.28,-0.5],[0.34,0.0]],
		"front_turn":[[0.10,0.0],[0.23,-0.86],[0.26,-0.80],[0.74,-0.80],[0.82,0.0]],
		"cues":[[0.10,&"hinge"],[0.23,&"brass"],[0.65,&"shell_in"],[0.68,&"shell_in"],[0.81,&"latch_shut"]],
	},
	# Repetierbüchse: Kammer auf, Ladestreifen von oben hineindrücken, Kammer zu.
	&"bolt":{
		"at":[[0.0,O],[0.14,Vector3(-0.070,-0.020,-0.01)],[0.72,Vector3(-0.070,-0.020,-0.01)],[0.88,Vector3(-0.04,0.01,0.0)],[1.0,O]],
		"turn":[[0.0,O],[0.14,Vector3(0.12,0.16,0.30)],[0.55,Vector3(0.10,0.16,0.28)],[0.63,Vector3(0.02,0.16,0.26)],[0.80,Vector3(0.12,0.10,0.22)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.10,&"rest"],[0.24,&"pocket"],[0.32,&"pocket"],[0.47,&"round",Vector3(-0.01,0.12,0.02)],[0.54,&"round",Vector3(0,0.040,0)],[0.65,&"round"],[0.72,&"round",Vector3(-0.12,0.06,0.05)],[0.86,&"rest"],[1.0,&"rest"]],
		"take":ROUND,"held":[[0.32,0.68]],"gone":[[-1.0,0.32],[0.68,2.0]],
		"slide_roll":[[0.06,0.0],[0.12,1.15],[0.84,1.15],[0.90,0.0]],"slide":[[0.12,0.0],[0.20,0.085],[0.74,0.085],[0.83,0.0]],
		"cues":[[0.10,&"bolt"],[0.60,&"shell_in"],[0.78,&"bolt"]],
	},
	# Unterhebler: drei Patronen durch die Ladeklappe, dann einmal durchladen.
	&"lever":{
		"at":[[0.0,O],[0.12,Vector3(-0.050,0.055,0.02)],[0.72,Vector3(-0.050,0.055,0.02)],[0.84,Vector3(-0.030,0.075,0.02)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.20,-0.26,-0.30)],[0.27,Vector3(0.24,-0.30,-0.34)],[0.38,Vector3(0.20,-0.26,-0.30)],[0.47,Vector3(0.24,-0.30,-0.34)],[0.58,Vector3(0.20,-0.26,-0.30)],[0.67,Vector3(0.24,-0.30,-0.34)],[0.80,Vector3(0.42,0.04,0.05)],[0.90,Vector3(0.05,0.0,0.0)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.08,&"pocket"],[0.22,&"round",Vector3(-0.04,-0.02,0.05)],[0.28,&"round"],[0.36,&"round",Vector3(-0.06,-0.12,0.05)],[0.43,&"round",Vector3(-0.04,-0.02,0.05)],[0.48,&"round"],[0.56,&"round",Vector3(-0.06,-0.12,0.05)],[0.63,&"round",Vector3(-0.04,-0.02,0.05)],[0.68,&"round"],[0.80,&"rest"],[1.0,&"rest"]],
		"take":ROUND,"held":[[0.08,0.29],[0.36,0.49],[0.56,0.69]],"gone":[[-1.0,0.08],[0.29,0.36],[0.49,0.56],[0.69,2.0]],
		"lever":[[0.76,0.0],[0.83,-0.95],[0.90,0.0]],
		"cues":[[0.27,&"shell_in"],[0.47,&"shell_in"],[0.67,&"shell_in"],[0.79,&"bolt"]],
	},
	# MG: Deckel auf, Kasten ab, neuer Kasten dran, Gurt einlegen, Deckel zuschlagen, durchladen.
	&"belt":{
		"at":[[0.0,O],[0.08,Vector3(-0.055,-0.030,0.0)],[0.78,Vector3(-0.055,-0.025,0.0)],[0.90,Vector3(-0.045,0.0,0.0)],[1.0,O]],
		"turn":[[0.0,O],[0.08,Vector3(0.10,0.10,0.12)],[0.24,Vector3(0.16,-0.06,-0.20)],[0.52,Vector3(0.14,-0.06,-0.18)],[0.56,Vector3(0.20,-0.04,-0.14)],[0.66,Vector3(0.06,0.10,0.10)],[0.77,Vector3(-0.02,0.08,0.08)],[0.86,Vector3(0.08,0.12,0.22)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.07,&"cover"],[0.14,&"cover"],[0.21,&"mag",Vector3(-0.03,0,0)],[0.24,&"mag",Vector3(-0.03,0,0)],[0.31,&"mag",Vector3(-0.12,-0.12,0.04)],[0.37,&"pocket"],[0.42,&"pocket"],[0.51,&"mag",Vector3(-0.09,-0.08,0.03)],[0.56,&"mag",Vector3(-0.03,0,0)],[0.59,&"mag",Vector3(-0.03,0,0)],[0.64,&"mag",Vector3(-0.02,0.17,0)],[0.69,&"mag",Vector3(0.02,0.18,0)],[0.73,&"cover",Vector3(0,0.02,0)],[0.78,&"cover"],[0.85,&"bolt"],[0.93,&"bolt"],[1.0,&"rest"]],
		"held":[[0.24,0.33],[0.42,0.56]],"grip":Vector3(-0.03,0,0),"gone":[[0.33,0.42]],"drop":0.33,
		"cover":[[0.07,0.0],[0.14,1.05],[0.72,1.05],[0.77,0.0]],"slide":[[0.86,0.0],[0.90,0.075],[0.93,0.0]],
		"cues":[[0.09,&"hinge"],[0.23,&"mag_out"],[0.55,&"mag_in"],[0.67,&"brass"],[0.76,&"latch_shut"],[0.87,&"bolt"]],
	},
	# Raketenwerfer: Rohr schräg vor den Körper, Rakete von vorn hineinschieben, Klaps drauf.
	&"launcher":{
		"at":[[0.0,O],[0.16,Vector3(-0.02,-0.050,0.16)],[0.74,Vector3(-0.02,-0.050,0.16)],[1.0,O]],
		"turn":[[0.0,O],[0.16,Vector3(0.30,0.62,0.10)],[0.44,Vector3(0.26,0.66,0.12)],[0.58,Vector3(0.30,0.60,0.10)],[0.64,Vector3(0.24,0.62,0.10)],[0.70,Vector3(0.32,0.60,0.10)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.14,&"pocket"],[0.24,&"pocket"],[0.44,&"mag",Vector3(-0.03,0.0,-0.24)],[0.58,&"mag"],[0.62,&"mag",Vector3(0,0.02,-0.12)],[0.66,&"mag",Vector3(0,0.02,-0.06)],[0.72,&"mag",Vector3(0,0.02,-0.10)],[0.88,&"rest"],[1.0,&"rest"]],
		"held":[[0.24,0.58]],"gone":[[-1.0,0.24]],
		"cues":[[0.48,&"rocket_in"],[0.65,&"slap"]],
	},
	# Flammenwerfer: Kartusche abschrauben, neue aufschrauben, Zündflamme antippen.
	&"flamethrower":{
		"at":[[0.0,O],[0.12,Vector3(-0.055,0.075,0.0)],[0.80,Vector3(-0.055,0.075,0.0)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.26,-0.16,-0.26)],[0.30,Vector3(0.32,-0.20,-0.34)],[0.56,Vector3(0.26,-0.16,-0.26)],[0.80,Vector3(0.28,-0.14,-0.22)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.11,&"mag"],[0.28,&"mag"],[0.35,&"mag",Vector3(-0.03,-0.16,0.03)],[0.42,&"pocket"],[0.47,&"pocket"],[0.58,&"mag",Vector3(0,-0.12,0.02)],[0.64,&"mag"],[0.82,&"mag"],[1.0,&"rest"]],
		"feed_turn":[[0.12,O],[0.28,Vector3(0,4.4,0)],[0.47,O],[0.64,O],[0.81,Vector3(0,-6.283,0)]],
		"held":[[0.28,0.37],[0.47,0.64]],"gone":[[0.37,0.47]],"drop":0.37,
		"cues":[[0.13,&"screw"],[0.28,&"mag_out"],[0.65,&"screw"],[0.84,&"gas"]],
	},
	&"swap":{
		"at":[[0.0,O],[0.13,Vector3(-0.05,0.080,0.0)],[0.78,Vector3(-0.05,0.080,0.0)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.26,-0.20,-0.46)],[0.30,Vector3(0.30,-0.24,-0.54)],[0.66,Vector3(0.26,-0.20,-0.46)],[0.72,Vector3(0.40,-0.16,-0.40)],[0.84,Vector3(0.10,-0.04,-0.08)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.12,&"mag"],[0.18,&"mag"],[0.31,&"mag",Vector3(-0.03,-0.16,0.03)],[0.40,&"pocket"],[0.47,&"pocket"],[0.62,&"mag",Vector3(-0.01,-0.11,0.03)],[0.71,&"mag"],[0.77,&"mag"],[0.92,&"rest"],[1.0,&"rest"]],
		"held":[[0.18,0.34],[0.47,0.71]],"gone":[[0.34,0.47]],"drop":0.34,
		"cues":[[0.17,&"mag_out"],[0.70,&"mag_in"]],
	},
}

# ---------------------------------------------------------------- Ansehen

const LOOK := {
	# Linke Seite zeigen, Magazin ziehen und hineinschauen, rechte Seite zeigen und den Verschluss antippen.
	&"rifle":{
		"at":[[0.0,O],[0.12,Vector3(-0.115,0.065,-0.08)],[0.50,Vector3(-0.115,0.070,-0.07)],[0.64,Vector3(-0.090,0.050,-0.06)],[0.86,Vector3(-0.090,0.055,-0.06)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.10,-1.08,-0.18)],[0.22,Vector3(0.14,-0.98,-0.34)],[0.40,Vector3(0.18,-0.88,-0.42)],[0.52,Vector3(0.12,-1.01,-0.24)],[0.65,Vector3(0.16,0.62,0.30)],[0.86,Vector3(0.10,0.70,0.42)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.10,&"away"],[0.16,&"away"],[0.23,&"mag"],[0.26,&"mag"],[0.34,&"mag",Vector3(0.02,-0.15,0.05)],[0.42,&"mag",Vector3(0.03,-0.14,0.06)],[0.49,&"mag"],[0.53,&"mag"],[0.62,&"rest"],[0.68,&"bolt",Vector3(-0.02,0.03,0)],[0.80,&"bolt",Vector3(-0.02,0.03,0)],[0.90,&"rest"],[1.0,&"rest"]],
		"feed_turn":[[0.26,O],[0.34,Vector3(0.35,0.5,-0.5)],[0.42,Vector3(0.55,0.7,-0.5)],[0.49,O]],
		"held":[[0.26,0.49]],
		"slide":[[0.70,0.0],[0.74,0.045],[0.78,0.045],[0.81,0.0]],
		"cues":[[0.02,&"cloth"],[0.25,&"mag_out"],[0.48,&"mag_in"],[0.71,&"bolt"]],
	},
	&"rock":{
		"at":[[0.0,O],[0.13,Vector3(-0.095,0.055,-0.07)],[0.46,Vector3(-0.095,0.060,-0.06)],[0.60,Vector3(-0.110,0.075,-0.07)],[0.88,Vector3(-0.110,0.070,-0.07)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.20,0.62,0.55)],[0.26,Vector3(0.18,0.68,0.62)],[0.44,Vector3(0.20,0.60,0.50)],[0.60,Vector3(0.16,-0.96,-0.45)],[0.74,Vector3(0.24,-1.05,-0.60)],[0.88,Vector3(0.12,-0.88,-0.30)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.16,&"bolt",Vector3(-0.02,0.04,0)],[0.22,&"bolt",Vector3(-0.01,0.02,0)],[0.38,&"bolt",Vector3(-0.01,0.02,0)],[0.50,&"away"],[0.60,&"away"],[0.66,&"mag",Vector3(-0.04,-0.05,0)],[0.69,&"mag"],[0.72,&"mag",Vector3(-0.04,-0.05,0)],[0.76,&"mag"],[0.86,&"away"],[1.0,&"rest"]],
		"slide":[[0.23,0.0],[0.29,0.075],[0.34,0.075],[0.38,0.0]],
		"cues":[[0.02,&"cloth"],[0.24,&"bolt"],[0.69,&"slap"],[0.76,&"slap"]],
	},
	# MP: quer vors Gesicht, einmal in der Hand umkippen, Magazin nachschlagen.
	&"smg":{
		"at":[[0.0,O],[0.13,Vector3(-0.110,0.085,-0.04)],[0.44,Vector3(-0.110,0.085,-0.04)],[0.58,Vector3(-0.090,0.060,-0.05)],[0.86,Vector3(-0.090,0.060,-0.05)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.55,-0.79,-0.20)],[0.28,Vector3(0.62,-1.05,0.10)],[0.44,Vector3(0.45,-0.96,-0.35)],[0.58,Vector3(0.10,0.60,0.35)],[0.72,Vector3(0.05,0.72,0.55)],[0.86,Vector3(0.12,0.45,0.15)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.12,&"away"],[0.32,&"away"],[0.38,&"mag",Vector3(-0.02,-0.09,0)],[0.41,&"mag",Vector3(0,-0.04,0)],[0.44,&"mag",Vector3(-0.02,-0.09,0)],[0.56,&"rest"],[0.62,&"bolt"],[0.76,&"bolt"],[0.88,&"rest"],[1.0,&"rest"]],
		"slide":[[0.64,0.0],[0.69,0.050],[0.73,0.050],[0.76,0.0]],
		"cues":[[0.02,&"cloth"],[0.41,&"slap"],[0.65,&"bolt"]],
	},
	&"top":{
		"at":[[0.0,O],[0.14,Vector3(-0.100,0.010,-0.10)],[0.55,Vector3(-0.100,0.010,-0.10)],[0.72,Vector3(-0.100,0.070,-0.08)],[0.88,Vector3(-0.100,0.070,-0.08)],[1.0,O]],
		"turn":[[0.0,O],[0.14,Vector3(-0.22,0.45,0.45)],[0.30,Vector3(-0.18,0.55,0.60)],[0.52,Vector3(-0.22,0.45,0.45)],[0.70,Vector3(0.20,-0.96,-0.25)],[0.88,Vector3(0.16,-1.08,-0.35)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.18,&"mag"],[0.22,&"mag"],[0.29,&"mag",Vector3(-0.02,0.07,0.04)],[0.40,&"mag",Vector3(-0.02,0.07,0.04)],[0.48,&"mag"],[0.53,&"mag"],[0.66,&"away"],[0.86,&"away"],[1.0,&"rest"]],
		"feed_turn":[[0.22,O],[0.29,Vector3(-0.2,0.15,0.3)],[0.40,Vector3(-0.2,-0.1,0.5)],[0.48,O]],
		"held":[[0.22,0.48]],
		"cues":[[0.02,&"cloth"],[0.22,&"mag_out"],[0.47,&"mag_in"]],
	},
	# Pistole: Schlitten einen Spalt auf, dann Magazin raus, anschauen, wieder rein.
	&"pistol":{
		"at":[[0.0,O],[0.13,Vector3(-0.100,0.075,0.02)],[0.42,Vector3(-0.100,0.075,0.03)],[0.56,Vector3(-0.095,0.085,0.03)],[0.84,Vector3(-0.095,0.085,0.02)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.16,0.72,0.36)],[0.28,Vector3(0.12,0.80,0.48)],[0.40,Vector3(0.16,0.70,0.34)],[0.54,Vector3(0.40,-0.88,-0.30)],[0.78,Vector3(0.46,-0.73,-0.42)],[0.86,Vector3(0.30,-0.53,-0.15)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.15,&"bolt",Vector3(0,0.055,0.0)],[0.36,&"bolt",Vector3(0,0.055,0.0)],[0.46,&"away"],[0.54,&"mag"],[0.57,&"mag"],[0.65,&"mag",Vector3(-0.07,-0.06,0.05)],[0.74,&"mag",Vector3(-0.07,-0.05,0.05)],[0.81,&"mag"],[0.84,&"mag"],[1.0,&"rest"]],
		"feed_turn":[[0.57,O],[0.65,Vector3(0.3,0.7,-0.6)],[0.74,Vector3(0.4,1.1,-0.6)],[0.81,O]],
		"held":[[0.57,0.81]],
		"slide":[[0.18,0.0],[0.22,0.026],[0.31,0.026],[0.35,0.0]],
		"cues":[[0.02,&"cloth"],[0.19,&"bolt"],[0.34,&"slide"],[0.57,&"mag_out"],[0.80,&"mag_in"]],
	},
	# Glock 18: um den Abzugsfinger gewirbelt, dann am Umschalter geschnippt.
	&"flick":{
		"at":[[0.0,O],[0.12,Vector3(-0.055,0.090,-0.02)],[0.46,Vector3(-0.055,0.090,-0.02)],[0.60,Vector3(-0.095,0.080,0.02)],[0.86,Vector3(-0.095,0.080,0.02)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.10,0.20,0.0)],[0.46,Vector3(0.10,0.20,0.0)],[0.60,Vector3(0.14,-1.20,-0.25)],[0.74,Vector3(0.20,-1.20,-0.40)],[0.86,Vector3(0.10,-0.88,-0.10)],[1.0,O]],
		"spin":[[0.13,0.0],[0.45,TAU*2.0]],
		"hand":[[0.0,&"rest"],[0.10,&"away"],[0.62,&"away"],[0.68,&"bolt",Vector3(-0.05,0.06,0.02)],[0.72,&"bolt",Vector3(-0.04,0.045,0.01)],[0.82,&"away"],[1.0,&"rest"]],
		"cues":[[0.02,&"cloth"],[0.14,&"whirl"],[0.71,&"slide"]],
	},
	# Deagle: schwer in der Hand gewogen, langsam von beiden Seiten, Schlitten halb durchgezogen.
	&"cannon":{
		"at":[[0.0,O],[0.13,Vector3(-0.100,0.060,0.0)],[0.24,Vector3(-0.100,0.085,0.0)],[0.32,Vector3(-0.100,0.055,0.0)],[0.40,Vector3(-0.100,0.080,0.0)],[0.60,Vector3(-0.100,0.080,0.03)],[0.88,Vector3(-0.100,0.075,0.03)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.10,-1.20,-0.12)],[0.40,Vector3(0.14,-1.20,-0.24)],[0.58,Vector3(0.14,0.78,0.36)],[0.80,Vector3(0.10,0.86,0.50)],[0.90,Vector3(0.10,0.40,0.10)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.10,&"away"],[0.46,&"away"],[0.60,&"bolt",Vector3(-0.01,0.080,0.030)],[0.80,&"bolt",Vector3(-0.01,0.080,0.030)],[0.92,&"rest"],[1.0,&"rest"]],
		"slide":[[0.63,0.0],[0.70,0.040],[0.75,0.040],[0.78,0.0]],
		"cues":[[0.02,&"cloth"],[0.65,&"bolt"],[0.77,&"slide"]],
	},
	# Revolver: Trommel auf, mit dem Daumen drehen, zuschnippen, einmal um den Finger wirbeln.
	&"revolver":{
		"at":[[0.0,O],[0.12,Vector3(-0.085,0.085,0.0)],[0.50,Vector3(-0.085,0.085,0.0)],[0.62,Vector3(-0.045,0.095,-0.02)],[0.88,Vector3(-0.045,0.090,-0.02)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.50,-0.28,-0.20)],[0.40,Vector3(0.56,-0.22,-0.28)],[0.50,Vector3(0.30,-0.10,0.55)],[0.56,Vector3(0.20,0.0,-0.10)],[0.64,Vector3(0.12,0.12,0.0)],[0.88,Vector3(0.12,0.10,0.0)],[1.0,O]],
		"spin":[[0.60,0.0],[0.88,TAU*2.0]],
		"hand":[[0.0,&"rest"],[0.14,&"round",Vector3(-0.03,-0.02,-0.02)],[0.20,&"round",Vector3(-0.03,0.03,-0.04)],[0.24,&"round",Vector3(-0.04,-0.05,-0.04)],[0.34,&"away"],[0.90,&"away"],[1.0,&"rest"]],
		"take":ROUND,"gone":[[-1.0,2.0]],
		"drum":[[0.10,0.0],[0.16,-0.062],[0.48,-0.062],[0.51,0.0]],"drum_roll":[[0.20,0.0],[0.44,TAU*2.5],[0.58,TAU*3.0]],
		"cues":[[0.11,&"cylinder"],[0.22,&"ratchet"],[0.50,&"latch_shut"],[0.62,&"whirl"]],
	},
	&"pump":{
		"at":[[0.0,O],[0.13,Vector3(-0.100,0.055,-0.06)],[0.48,Vector3(-0.100,0.055,-0.06)],[0.62,Vector3(-0.105,0.080,-0.05)],[0.86,Vector3(-0.105,0.080,-0.05)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.14,0.58,0.40)],[0.30,Vector3(0.10,0.64,0.52)],[0.46,Vector3(0.14,0.55,0.38)],[0.62,Vector3(0.20,-0.88,-0.70)],[0.78,Vector3(0.24,-0.98,-0.85)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.10,&"front"],[0.52,&"front"],[0.62,&"away"],[0.84,&"away"],[1.0,&"rest"]],
		"take":ROUND,"gone":[[-1.0,2.0]],
		"front_slide":[[0.16,0.0],[0.22,0.055],[0.34,0.055],[0.40,0.0]],
		"cues":[[0.02,&"cloth"],[0.17,&"pump_rack"]],
	},
	&"tube":{
		"at":[[0.0,O],[0.13,Vector3(-0.105,0.075,-0.05)],[0.42,Vector3(-0.105,0.075,-0.05)],[0.58,Vector3(-0.095,0.055,-0.06)],[0.86,Vector3(-0.095,0.055,-0.06)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.18,-0.96,-0.40)],[0.40,Vector3(0.24,-1.05,-0.70)],[0.58,Vector3(0.12,0.60,0.36)],[0.84,Vector3(0.08,0.68,0.46)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.12,&"away"],[0.46,&"away"],[0.62,&"bolt"],[0.80,&"bolt"],[0.90,&"rest"],[1.0,&"rest"]],
		"take":ROUND,"gone":[[-1.0,2.0]],
		"slide":[[0.64,0.0],[0.69,0.070],[0.76,0.070],[0.79,0.0]],
		"cues":[[0.02,&"cloth"],[0.65,&"bolt"],[0.78,&"slide"]],
	},
	# Kippflinte: aufgeklappt, die beiden Patronen angeschaut, mit Schwung aus dem Handgelenk zugeschlagen.
	&"break":{
		"at":[[0.0,O],[0.14,Vector3(-0.115,0.070,-0.05)],[0.56,Vector3(-0.115,0.070,-0.05)],[0.66,Vector3(-0.070,0.060,0.0)],[0.74,Vector3(-0.10,0.070,-0.05)],[0.90,Vector3(-0.10,0.070,-0.05)],[1.0,O]],
		"turn":[[0.0,O],[0.14,Vector3(-0.08,0.28,0.12)],[0.30,Vector3(-0.16,0.20,0.20)],[0.48,Vector3(-0.14,0.38,0.08)],[0.56,Vector3(0.02,0.26,0.10)],[0.63,Vector3(-0.22,0.10,0.05)],[0.74,Vector3(0.10,-0.91,-0.22)],[0.90,Vector3(0.12,-1.01,-0.30)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.14,&"rest"],[0.24,&"away"],[0.90,&"away"],[1.0,&"rest"]],
		"take":ROUND,
		"slide_roll":[[0.08,0.0],[0.13,-0.5],[0.24,0.0]],
		"front_turn":[[0.13,0.0],[0.24,-0.84],[0.28,-0.78],[0.55,-0.78],[0.62,0.0]],
		"cues":[[0.13,&"hinge"],[0.61,&"latch_shut"]],
	},
	&"bolt":{
		"at":[[0.0,O],[0.14,Vector3(-0.095,0.010,-0.05)],[0.52,Vector3(-0.095,0.010,-0.05)],[0.68,Vector3(-0.115,0.055,-0.08)],[0.88,Vector3(-0.115,0.055,-0.08)],[1.0,O]],
		"turn":[[0.0,O],[0.14,Vector3(0.10,0.50,0.40)],[0.34,Vector3(0.06,0.56,0.55)],[0.52,Vector3(0.10,0.48,0.38)],[0.68,Vector3(0.10,-0.96,-0.20)],[0.88,Vector3(0.14,-1.08,-0.32)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.56,&"rest"],[0.66,&"away"],[0.88,&"away"],[1.0,&"rest"]],
		"take":ROUND,"gone":[[-1.0,2.0]],
		"slide_roll":[[0.16,0.0],[0.21,1.15],[0.45,1.15],[0.50,0.0]],"slide":[[0.21,0.0],[0.28,0.080],[0.38,0.080],[0.45,0.0]],
		"cues":[[0.02,&"cloth"],[0.18,&"bolt"],[0.42,&"bolt"]],
	},
	# Unterhebler: einmal um den Hebel gewirbelt und dabei durchgeladen.
	&"lever":{
		"at":[[0.0,O],[0.14,Vector3(-0.100,0.055,-0.07)],[0.40,Vector3(-0.100,0.055,-0.07)],[0.52,Vector3(-0.030,0.060,-0.16)],[0.80,Vector3(-0.030,0.060,-0.16)],[1.0,O]],
		"turn":[[0.0,O],[0.14,Vector3(0.14,0.60,0.34)],[0.38,Vector3(0.10,0.68,0.46)],[0.52,Vector3(0.10,0.06,0.0)],[0.80,Vector3(0.10,0.04,0.0)],[1.0,O]],
		"spin":[[0.52,0.0],[0.78,TAU]],
		"hand":[[0.0,&"rest"],[0.38,&"rest"],[0.48,&"away"],[0.82,&"away"],[1.0,&"rest"]],
		"take":ROUND,"gone":[[-1.0,2.0]],
		"lever":[[0.50,0.0],[0.58,-0.95],[0.72,-0.95],[0.80,0.0]],
		"cues":[[0.02,&"cloth"],[0.53,&"bolt"],[0.56,&"whirl"],[0.78,&"latch_shut"]],
	},
	&"belt":{
		"at":[[0.0,O],[0.12,Vector3(-0.070,-0.030,-0.02)],[0.52,Vector3(-0.070,-0.030,-0.02)],[0.68,Vector3(-0.085,0.030,-0.04)],[0.88,Vector3(-0.085,0.030,-0.04)],[1.0,O]],
		"turn":[[0.0,O],[0.12,Vector3(0.10,0.22,0.20)],[0.44,Vector3(0.06,0.26,0.26)],[0.52,Vector3(-0.04,0.20,0.16)],[0.68,Vector3(0.12,-0.70,-0.20)],[0.88,Vector3(0.14,-0.81,-0.30)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.12,&"cover"],[0.20,&"cover"],[0.27,&"mag",Vector3(-0.01,0.18,0.02)],[0.38,&"mag",Vector3(0.03,0.18,0)],[0.45,&"cover",Vector3(0,0.03,0)],[0.53,&"cover"],[0.64,&"mag",Vector3(-0.05,0,0)],[0.70,&"mag",Vector3(-0.02,0,0)],[0.74,&"mag",Vector3(-0.05,0,0)],[0.78,&"mag",Vector3(-0.02,0,0)],[0.88,&"away"],[1.0,&"rest"]],
		"cover":[[0.12,0.0],[0.20,1.05],[0.45,1.05],[0.52,0.0]],
		"cues":[[0.13,&"hinge"],[0.33,&"brass"],[0.51,&"latch_shut"],[0.70,&"slap"],[0.78,&"slap"]],
	},
	&"launcher":{
		"at":[[0.0,O],[0.16,Vector3(-0.03,-0.060,0.10)],[0.52,Vector3(-0.03,-0.060,0.10)],[0.70,Vector3(-0.12,-0.010,-0.10)],[0.88,Vector3(-0.12,-0.010,-0.10)],[1.0,O]],
		"turn":[[0.0,O],[0.16,Vector3(0.24,0.58,0.06)],[0.36,Vector3(0.20,0.64,0.20)],[0.52,Vector3(0.24,0.58,0.06)],[0.70,Vector3(0.12,-0.73,-0.12)],[0.88,Vector3(0.16,-0.84,-0.30)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.20,&"mag",Vector3(-0.02,0.03,-0.02)],[0.26,&"mag"],[0.32,&"mag",Vector3(-0.02,0.04,-0.02)],[0.38,&"mag"],[0.44,&"mag",Vector3(-0.02,0.04,-0.02)],[0.58,&"away"],[0.88,&"away"],[1.0,&"rest"]],
		"feed_turn":[[0.24,O],[0.30,Vector3(0,0,0)],[0.44,O]],
		"cues":[[0.02,&"cloth"],[0.26,&"slap"],[0.38,&"slap"]],
	},
	&"flamethrower":{
		"at":[[0.0,O],[0.13,Vector3(-0.090,0.075,-0.03)],[0.48,Vector3(-0.090,0.075,-0.03)],[0.64,Vector3(-0.080,0.050,0.0)],[0.88,Vector3(-0.080,0.050,0.0)],[1.0,O]],
		"turn":[[0.0,O],[0.13,Vector3(0.24,-0.79,-0.25)],[0.22,Vector3(0.36,-0.73,-0.15)],[0.29,Vector3(0.18,-0.79,-0.30)],[0.36,Vector3(0.36,-0.73,-0.15)],[0.44,Vector3(0.20,-0.79,-0.28)],[0.62,Vector3(0.46,0.42,0.20)],[0.86,Vector3(0.42,0.50,0.30)],[1.0,O]],
		"hand":[[0.0,&"rest"],[0.12,&"mag"],[0.46,&"mag"],[0.60,&"rest"],[1.0,&"rest"]],
		"cues":[[0.02,&"cloth"],[0.22,&"slosh"],[0.36,&"slosh"],[0.70,&"gas"]],
	},
}
