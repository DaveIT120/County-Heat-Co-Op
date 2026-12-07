extends RefCounted

const HEAVY_TIME := 0.43

var pose := Vector3.ZERO
var _charge := -1.0
var _released := false
var _guard := false
var _swing := 0.0
var _duration := 0.36
var _strike_sent := false
var _heavy := false
var _hand := -1.0
var _stun := 0.0


func input(event: InputEvent, gear: Node) -> bool:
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
			_hand = -_hand
			_strike_sent = false
			_charge = -1.0
			_released = false
		elif Input.is_action_pressed(&"fire"):
			_charge = minf(HEAVY_TIME, _charge + delta)
			_released = _charge >= HEAVY_TIME
		else:
			_charge = -1.0
	var reach := 0.0
	var hand := _hand
	if _swing > 0.0:
		_swing = maxf(0.0, _swing - delta)
		var phase := 1.0 - _swing / _duration
		if phase >= 0.24 and not _strike_sent:
			_strike_sent = true
			gear._play_sound(&"swish")
			var view: Camera3D = gear.player.get_viewport().get_camera_3d()
			if view != null:
				gear.site.melee.strike(-view.global_basis.z, _heavy)
		reach = smoothstep(0.0, 0.27, phase) * (1.0 - smoothstep(0.32, 0.95, phase)) * (1.38 if _heavy else 1.0)
	elif _charge >= 0.0:
		hand = -_hand
		reach = -lerpf(0.12, 0.66, _charge / HEAVY_TIME)
	pose = Vector3(hand, reach, move_toward(pose.z, float(_guard), delta * 11.0))


func stagger() -> void:
	_stun = 0.54
	_charge = -1.0
	_swing = 0.0


func _set_guard(gear: Node, active: bool) -> void:
	if active != _guard:
		_guard = active
		if gear.site != null:
			gear.site.melee.guard(active)
