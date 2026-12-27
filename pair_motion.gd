extends RefCounted
## Bewegungen für Waffenpaare (weapon_catalog.gd, PAIRS): Nachladen und Ansehen mit einer Waffe in jeder Hand.
## Alles gilt für die rechte Hand, die linke macht es gespiegelt. Ich-Ansicht: first_person_rig.gd, außen: crew_model.gd.

const RELOAD_TIME := 2.30
const INSPECT_TIME := 3.40
## Um diesen Punkt am Abzug wirbelt die Waffe.
const TRIGGER := Vector3(0,-0.014,-0.024)
## Ab hier fallen die leeren Hülsen heraus, ab hier rasten die Trommeln ein (Anteil der Bewegung).
const DUMP := 0.21
const SHUT := 0.68


static func _during(p: float, from: float, full: float, leave: float, gone: float) -> float:
	return smoothstep(from,full,p)*(1.0-smoothstep(leave,gone,p))


## at = Verschiebung aus der Haltung, turn = Drehung, weight = Anteil gegenüber der normalen Neigung,
## spin = Wirbel um den Abzug, open = Trommel ausgeschwenkt, roll = Drehung der Trommel.
static func pose(action: StringName, p: float) -> Dictionary:
	if action==&"reload":
		# Mündungen hoch, Hülsen fallen raus; Mündungen runter, zwei Schnelllader fallen in die Trommeln; zu, wirbeln.
		var up := _during(p,0.0,0.15,0.29,0.38)
		var dip := _during(p,0.30,0.41,0.63,0.72)
		var flick := _during(p,SHUT-0.04,SHUT,SHUT+0.01,SHUT+0.07)
		var whirl := _during(p,0.70,0.76,0.90,1.0)
		return {
			"at":Vector3(-0.020,0.060,-0.045)*up+Vector3(-0.030,0.035,-0.050)*dip+Vector3(-0.010,0.050,-0.040)*whirl+Vector3(0,0.025*flick,0),
			"turn":Vector3(1.05,0.10,-0.12)*up+Vector3(-0.62,0.16,-0.10)*dip+Vector3(0.10,0,0.55)*flick+Vector3(0.12,0.10,0)*whirl,
			"weight":maxf(maxf(up,dip),whirl),
			"spin":smoothstep(0.73,0.93,p)*TAU,
			"open":smoothstep(0.08,0.15,p)*(1.0-smoothstep(SHUT-0.03,SHUT,p)),
			"roll":smoothstep(0.08,0.20,p)*PI*0.5+smoothstep(SHUT-0.02,0.85,p)*PI*1.5,
		}
	# Ansehen: Läufe gekreuzt, dann nach außen gedreht mit surrender Trommel, zum Schluss zwei Wirbel.
	var cross := _during(p,0.0,0.12,0.30,0.38)
	var show := _during(p,0.31,0.41,0.57,0.65)
	var whirl := _during(p,0.60,0.67,0.90,1.0)
	return {
		"at":Vector3(-0.035,0.050,-0.060)*cross+Vector3(-0.015,0.085,-0.035)*show+Vector3(0.0,0.060,-0.050)*whirl,
		"turn":Vector3(0.52+sin(p*22.0)*0.03,0.80,-0.10)*cross+Vector3(0.55,-0.75,0.22)*show+Vector3(0.10,0.08,0)*whirl,
		"weight":maxf(maxf(cross,show),whirl),
		"spin":smoothstep(0.66,0.92,p)*TAU*2.0,
		"open":smoothstep(0.38,0.43,p)*(1.0-smoothstep(0.57,0.61,p)),
		"roll":(1.0-pow(1.0-clampf((p-0.40)/0.24,0.0,1.0),2.0))*TAU*3.0,
	}


static func spun(gun: Transform3D, angle: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT,angle)
	return gun*Transform3D(turn,TRIGGER-turn*TRIGGER)


## Schnelllader: kommt von unten hochgeflogen und fällt von hinten in die Trommel. rest = Ziel im Raum der Hände.
## Leeres Ergebnis = nicht zu sehen.
static func loader(p: float, target: Transform3D, side: float) -> Variant:
	if p<0.31 or p>0.76:
		return null
	if p<0.58:
		var q := (p-0.31)/0.27
		var start := Vector3(side*0.10,-0.62,target.origin.z+0.10)
		var peak := target.origin+Vector3(0,0.13,0.07)
		var at := start.lerp(peak,sin(clampf(q/0.62,0.0,1.0)*PI*0.5)) if q<0.62 else peak.lerp(target.origin,pow((q-0.62)/0.38,2.0))
		var tumble := Basis(Vector3.RIGHT,(1.0-smoothstep(0.0,0.70,q))*-TAU)
		return Transform3D(target.basis.orthonormalized()*tumble,at)
	if p<0.63:
		return target
	# Leer: fällt weg, bevor die Trommel zuschlägt.
	var t := (p-0.63)*RELOAD_TIME
	return Transform3D(target.basis.orthonormalized()*Basis(Vector3.RIGHT,t*9.0),target.origin+Vector3(-side*0.10*t,0.25*t-4.2*t*t,0.22*t))
