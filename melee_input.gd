extends RefCounted

const HEAVY_TIME := 0.43
## Haltung der rechten Hand mit Nahkampfwaffe: Ruhe, ausholen, treffen, Deckung. Je Ort und Richtung, in die
## die Waffe zeigt. Erst Ich-Ansicht (Kameraraum), dann Figur (Rumpfraum). Messer: Klinge unten aus der
## Faust, Stich von oben. Taschenlampe: wie ein Knüppel.
const GRIPS := {
	&"knife":[
		[[Vector3(0.25,0.005,-0.55),Vector3(-0.30,-0.85,-0.42)],[Vector3(0.20,0.10,-0.48),Vector3(-0.15,-0.42,-0.90)],
			[Vector3(0.07,-0.13,-0.78),Vector3(-0.42,-0.62,-0.66)],[Vector3(0.11,-0.05,-0.46),Vector3(-1.0,-0.12,-0.20)]],
		[[Vector3(0.31,0.55,-0.22),Vector3(-0.15,-0.80,-0.58)],[Vector3(0.29,0.80,-0.06),Vector3(-0.05,-0.45,-0.89)],
			[Vector3(0.03,0.20,-0.46),Vector3(-0.10,-0.80,-0.60)],[Vector3(0.05,0.50,-0.31),Vector3(-1.0,0.0,-0.20)]]],
	&"flashlight":[
		[[Vector3(0.25,-0.06,-0.54),Vector3(-0.08,0.02,-1.0)],[Vector3(0.21,0.08,-0.46),Vector3(0.0,0.75,-0.66)],
			[Vector3(0.03,-0.14,-0.78),Vector3(-0.22,-0.35,-0.90)],[Vector3(0.11,-0.04,-0.46),Vector3(-0.95,0.25,-0.20)]],
		[[Vector3(0.31,0.46,-0.24),Vector3(0.0,0.0,-1.0)],[Vector3(0.29,0.78,-0.05),Vector3(0.0,0.75,-0.66)],
			[Vector3(0.04,0.24,-0.46),Vector3(-0.20,-0.35,-0.90)],[Vector3(0.05,0.50,-0.31),Vector3(-0.95,0.25,-0.20)]]],
	# Hammer, Beil, Schlagstock, Brechstange, Machete: aufrecht in der Faust, Kopf oben, Schlag nach vorn unten.
	&"club":[
		[[Vector3(0.235,-0.185,-0.52),Vector3(-0.16,0.90,-0.40)],[Vector3(0.29,0.00,-0.44),Vector3(0.12,0.86,0.50)],
			[Vector3(0.05,-0.13,-0.70),Vector3(-0.30,0.46,-0.84)],[Vector3(0.17,-0.13,-0.47),Vector3(-0.72,0.66,-0.22)]],
		[[Vector3(0.25,0.24,-0.31),Vector3(-0.08,0.90,-0.42)],[Vector3(0.31,0.62,-0.10),Vector3(0.10,0.80,0.58)],
			[Vector3(0.06,0.30,-0.47),Vector3(-0.22,0.36,-0.91)],[Vector3(0.14,0.40,-0.33),Vector3(-0.75,0.62,-0.20)]]],
	# Mistgabel und Viehtreiber: waagerecht nach vorn, gestoßen statt geschwungen.
	&"pitchfork":[
		[[Vector3(0.20,-0.200,-0.36),Vector3(-0.18,0.16,-0.97)],[Vector3(0.24,-0.150,-0.24),Vector3(-0.10,0.10,-0.99)],
			[Vector3(0.10,-0.140,-0.66),Vector3(-0.10,0.06,-0.99)],[Vector3(0.20,-0.12,-0.42),Vector3(-0.80,0.56,-0.20)]],
		[[Vector3(0.20,0.10,-0.16),Vector3(-0.14,0.14,-0.98)],[Vector3(0.26,0.14,0.02),Vector3(-0.08,0.10,-0.99)],
			[Vector3(0.10,0.22,-0.40),Vector3(-0.06,0.06,-1.0)],[Vector3(0.14,0.30,-0.32),Vector3(-0.80,0.56,-0.20)]]],
	&"prod":[
		[[Vector3(0.24,-0.170,-0.48),Vector3(-0.16,0.30,-0.94)],[Vector3(0.27,-0.100,-0.36),Vector3(-0.06,0.24,-0.97)],
			[Vector3(0.09,-0.130,-0.72),Vector3(-0.12,0.10,-0.98)],[Vector3(0.17,-0.13,-0.47),Vector3(-0.72,0.66,-0.22)]],
		[[Vector3(0.27,0.18,-0.28),Vector3(-0.08,0.26,-0.96)],[Vector3(0.31,0.26,-0.08),Vector3(-0.04,0.20,-0.98)],
			[Vector3(0.08,0.26,-0.47),Vector3(-0.08,0.06,-1.0)],[Vector3(0.14,0.40,-0.33),Vector3(-0.75,0.62,-0.20)]]],
	# Baseballschläger und Katana: beide Hände am Griff.
	&"two":[
		[[Vector3(0.155,-0.200,-0.50),Vector3(0.10,0.88,-0.46)],[Vector3(0.255,-0.05,-0.43),Vector3(0.42,0.74,0.52)],
			[Vector3(0.04,-0.15,-0.62),Vector3(-0.60,0.28,-0.75)],[Vector3(0.12,-0.17,-0.46),Vector3(-0.80,0.56,-0.20)]],
		[[Vector3(0.13,0.24,-0.33),Vector3(0.16,0.90,-0.40)],[Vector3(0.24,0.44,-0.18),Vector3(0.40,0.74,0.54)],
			[Vector3(0.02,0.28,-0.42),Vector3(-0.62,0.20,-0.76)],[Vector3(0.10,0.34,-0.32),Vector3(-0.80,0.56,-0.20)]]],
}
## Abstand der linken Hand von der rechten am Griff
const SPACING := 0.098


static func two_handed(item: StringName) -> bool:
	return item in [&"bat",&"katana",&"katanas",&"sledge",&"pitchfork"]


static func _family(item: StringName) -> StringName:
	return item if GRIPS.has(item) else &"two" if two_handed(item) else &"club"


## Wie die Waffe um ihre Achse gedreht ist: Hammerkopf und Schneide zeigen immer in Schlagrichtung.
static func hold(item: StringName, toward: Vector3) -> Basis:
	if GRIPS.has(item):
		return Basis.looking_at(toward,Vector3.BACK if absf(toward.z)<0.93 else Vector3.UP)
	return Basis.looking_at(toward,Vector3(0.0,-toward.z,toward.y))

const Motion := preload("res://fight_motion.gd")
const Sounds := preload("res://field_audio.gd")
var pose := Vector3.ZERO
var _from := 0.0
var _charge := -1.0
var _released := false
var _guard := false
var _swing := 0.0
var _duration := 0.36
var _strike_sent := false
var _heavy := false
var _hand := -1.0
var _stun := 0.0
## Laseruhr: rechte Taste zielt und zoomt, linke brennt (laser_beam.gd).
var laser_aim := false
var _laser_weight := 0.0


## Ort und Richtung für die aktuelle Bewegung (pose: Hand, Reichweite, Deckung).
static func grip(item: StringName, fists: Vector3, third: bool) -> Array:
	var keys: Array = GRIPS[_family(item)][int(third)]
	var at: Vector3 = keys[0][0]
	var toward: Vector3 = keys[0][1]
	var stage: Array = keys[1] if fists.y<0.0 else keys[2]
	var share := smoothstep(0.0,0.62,-fists.y) if fists.y<0.0 else minf(1.0,fists.y)
	at = at.lerp(stage[0],share)+Vector3.UP*(0.07*sin(PI*share) if fists.y>0.0 else 0.0)
	toward = toward.lerp(stage[1],share).lerp(keys[3][1],fists.z).normalized()
	var kind := absf(fists.x)
	if fists.y>0.0 and kind>0.3 and kind<0.95:
		# Faustkampf (county_brawl.gd CODE): Haken von außen, von unten hoch, von oben mit weitem Bogen.
		var arc := sin(PI*minf(1.0,fists.y))
		at += Vector3(0.24*arc,0.02,0.0) if kind>0.7 else Vector3(0.02,-0.26*arc+0.12*share,-0.02*share) if kind>0.5 else Vector3(0,0.24*arc,0.04*arc)
	return [at.lerp(keys[3][0],fists.z)+Vector3(0,-0.05,-0.05)*maxf(0.0,fists.y-1.0),toward]


## Faust mit Schlagring: Boxhaltung, beide Hände oben. side -1 links, 1 rechts.
static func boxing(side: float, fists: Vector3, third: bool) -> Vector3:
	var reach := fists.y if side==signf(fists.x) else 0.0
	var push := maxf(0.0,reach)
	var pull := maxf(0.0,-reach)
	var lead := 0.05 if side<0.0 else 0.0
	if third:
		return Vector3(side*(0.15-push*0.11+pull*0.06),0.45+pull*0.03-push*0.02,-0.27-lead-push*0.24+pull*0.15).lerp(Vector3(side*0.12,0.60,-0.21),fists.z)
	return Vector3(side*(0.165-push*0.12+pull*0.06),-0.115+push*0.06+pull*0.02,-0.50-lead-push*0.40+pull*0.14).lerp(Vector3(side*0.11,-0.01,-0.41),fists.z)


func input(event: InputEvent, gear: Node) -> bool:
	if gear.held_item==&"spy_watch" and (event.is_action(&"aim_weapon") or laser_aim and event.is_action(&"fire")):
		if event.is_action(&"aim_weapon"):
			laser_aim = event.is_action_pressed(&"aim_weapon") and _swing<=0.0 and _charge<0.0
		return true
	if event.is_action(&"fire"):
		if event.is_action_pressed(&"fire") and not _guard and _swing <= 0.0 and _stun <= 0.0:
			_charge = 0.0
			_released = false
		elif event.is_action_released(&"fire") and _charge >= 0.0:
			_released = true
		return true
	if event.is_action(&"aim_weapon"):
		if event.is_action_pressed(&"aim_weapon") and _charge < 0.0 and _swing <= 0.0 and _stun <= 0.0:
			_set_guard(gear, true)
		elif event.is_action_released(&"aim_weapon"):
			_set_guard(gear, false)
		return true
	return false


func update(delta: float, gear: Node, active: bool) -> void:
	_stun = maxf(0.0, _stun - delta)
	laser_aim = laser_aim and active and gear.held_item==&"spy_watch" and Input.is_action_pressed(&"aim_weapon")
	_laser_weight = move_toward(_laser_weight,float(laser_aim),delta*6.5) if active else 0.0
	if _laser_weight>0.0:
		pose = Vector3(0.0,smoothstep(0.0,1.0,_laser_weight),0.0)
		if laser_aim and _laser_weight>0.8 and Input.is_action_pressed(&"fire"):
			gear.site.get_parent().laser.fire(gear.player,delta)
		return
	if not active:
		_charge = -1.0
		_released = false
		_swing = 0.0
		_set_guard(gear, false)
		pose = Vector3.ZERO
		return
	if _guard and not Input.is_action_pressed(&"aim_weapon"):
		_set_guard(gear, false)
	if _charge >= 0.0:
		if _released:
			_heavy = _charge >= HEAVY_TIME
			_duration = 0.61 if _heavy else 0.36
			_swing = _duration
			# Eine Waffe liegt immer rechts, nur Fäuste und Schlagring wechseln sich ab.
			_hand = -_hand if gear.held_item in [&"",&"brass_knuckles",&"spy_watch",&"katanas"] or two_handed(gear.held_item) else 1.0
			_from = Motion.WIND*clampf(_charge/HEAVY_TIME,0.0,1.0)
			_strike_sent = false
			_charge = -1.0
			_released = false
		elif Input.is_action_pressed(&"fire"):
			_charge = minf(HEAVY_TIME, _charge + delta)
			_released = _charge >= HEAVY_TIME
		else:
			_charge = -1.0
	var next := Vector3(0.0,0.0,3.0) if _guard else Vector3.ZERO
	# Leichter Schlag: Fäuste gerade, Waffen als Hieb. Schwer: von oben (fight_motion.gd).
	var light := Motion.STRAIGHT if Motion.family(gear.held_item)==&"fists" else Motion.HOOK
	if _swing > 0.0:
		_swing = maxf(0.0, _swing - delta)
		var phase := 1.0 - _swing / _duration
		if phase >= 0.24 and not _strike_sent:
			_strike_sent = true
			Sounds.play_effect(gear,Motion.Arms.swing_sound(gear.held_item,0 if _hand<0.0 else 1),-7.0,randf_range(0.92,1.08))
			var view: Camera3D = gear.player.get_viewport().get_camera_3d()
			if view != null:
				gear.site.melee.strike(-view.global_basis.z, _heavy)
		var p := lerpf(_from,Motion.HIT,pow(phase/0.24,1.2)) if phase<0.24 else lerpf(Motion.HIT,1.0,(phase-0.24)/0.76)
		next = Vector3(_hand*(Motion.OVER if _heavy else light),2.0+p,0.0)
	elif _charge >= 0.0:
		var coming := -_hand if gear.held_item in [&"",&"brass_knuckles",&"spy_watch",&"katanas"] or two_handed(gear.held_item) else 1.0
		next = Vector3(coming*(Motion.OVER if _charge>HEAVY_TIME*0.45 else light),2.0+Motion.WIND*_charge/HEAVY_TIME,0.0)
	pose = next


func stagger() -> void:
	_stun = 0.54
	_charge = -1.0
	_swing = 0.0


func _set_guard(gear: Node, active: bool) -> void:
	if active != _guard:
		_guard = active
		if gear.site != null:
			gear.site.melee.guard(active)
