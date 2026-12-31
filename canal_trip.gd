extends CanvasLayer
## Warum es unten Ratten- und Pilzmenschen gibt: Man ist auf Pilz-Paules Pillen. Beim Hinuntersteigen schluckt man eine,
## solange man unten ist, wabern Bild und Farben ein wenig, in Wellen stärker, und oben lässt es nach.
## Ab und zu blitzt für einen Augenblick auf, was da wirklich steht: ein ganz normaler Mensch.

const Play := preload("res://county_play_settings.gd")
const Sounds := preload("res://field_audio.gd")
const TELL := ["Du wirfst Pilz-Paules Pille ein.","Sie schmeckt nach Keller.","Die Wände atmen. Alles normal."]

var world: Node3D
var canals: Node3D
var amount := 0.0
var _wave_until := 0.0
var _wave_power := 0.0
var _veil := ColorRect.new()
var _paint := ShaderMaterial.new()
var _card := Label.new()
var _time := 0.0
var _swallowed := false
var _slip := 5.0
var _bare: Array = []


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	canals = home
	name = "Rausch"
	layer = 0
	_paint.shader = preload("res://canal_trip.gdshader")
	_veil.material = _paint
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.hide()
	add_child(_veil)


func reset_session() -> void:
	amount = 0.0
	_wave_until = 0.0
	_swallowed = false
	_veil.hide()


## Karte im schwarzen Bild beim Hinuntersteigen; beim ersten Mal mit Zeit zum Lesen. Gibt die Dauer zurück.
func swallow(fade: ColorRect) -> float:
	if _swallowed:
		return 0.25
	_swallowed = true
	if not _card.is_inside_tree():
		_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_card.add_theme_font_size_override("font_size",24)
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade.add_child(_card)
	_card.text = TELL[0]
	_card.modulate = Color(0.86,0.70,1.0,0.0)
	Sounds.play_effect(world,&"slosh",-6.0,0.8)
	var show := _card.create_tween()
	show.tween_property(_card,"modulate:a",1.0,0.35)
	for i in [1,2]:
		show.tween_interval(1.15)
		show.tween_callback(func(): _card.text = TELL[i])
	show.tween_interval(1.0)
	show.tween_property(_card,"modulate:a",0.0,0.3)
	return 4.0


## Rauschwelle: so lange (Sekunden) so stark (0 bis 1).
func surge(seconds: float, power: float) -> void:
	_wave_until = maxf(_wave_until,_time+seconds)
	_wave_power = maxf(_wave_power,power)


func _process(delta: float) -> void:
	if not world or not world.in_game:
		return
	_time += delta
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	var level: int = canals._inside if me else 0
	var goal := 0.0
	if level>0:
		goal = 0.26+0.025*level+0.07*sin(_time*0.31)+0.05*sin(_time*0.83)
		if _time<_wave_until:
			goal = maxf(goal,_wave_power)
		else:
			_wave_power = 0.0
	elif amount>0.0:
		_wave_until = 0.0
	amount = move_toward(amount,goal,delta*(0.9 if goal>amount else 0.45 if level>0 else 0.06))
	var seen: float = amount*Play.trip
	_veil.visible = seen>0.01 and not get_viewport().disable_3d
	if _veil.visible:
		_paint.set_shader_parameter("amount",seen)
		_paint.set_shader_parameter("time",_time)
	if level>0:
		_flicker(delta,me)


## Für ein paar Bilder ohne Tierkopf.
func _flicker(delta: float, me: CharacterBody3D) -> void:
	_slip -= delta
	if not _bare.is_empty() and _slip<0.0:
		for head in _bare:
			if is_instance_valid(head):
				head.show()
		_bare = []
		_slip = randf_range(4.0,10.0)*(0.4 if _time<_wave_until else 1.0)
	elif _bare.is_empty() and _slip<0.0:
		_slip = 0.13
		for record in canals.people.locals():
			var body: Node3D = record.actor.body
			if is_instance_valid(body) and body.visible and record.actor.global_position.distance_to(me.global_position)<16.0 and randf()<0.5:
				var head: Node = body._head.get_node_or_null("Tierkopf")
				if head:
					head.hide()
					_bare.append(head)
