extends Node3D
## Schiebetür der Anlage mit Knopf auf beiden Seiten. Offen oder zu hält der Host fest (facility.gd opened): Spieler drücken,
## Leute öffnen im Vorbeigehen, Kreaturen brechen sie auf. Aufgebrochene bleiben offen.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Plan := preload("res://facility/plan.gd")

var facility: Node3D
var plan: Plan
var row: Dictionary
var amount := 0.0
var _leaves: Array[Node3D] = []
var _body := StaticBody3D.new()
var _shape := CollisionShape3D.new()
var _tick := 0.0
var _knobs: Array[MeshInstance3D] = []
var _wanted := false
var _side := Vector3.RIGHT
var _wide := 1.7


func setup(home: Node3D, source: Plan, door: Dictionary) -> void:
	facility = home
	plan = source
	row = door
	var out := Vector3(absf(door.way.x),0,absf(door.way.y))
	_side = Vector3(out.z,0,out.x)
	var steel := Props.material({"zelle":"#6f7478","halt":"#3a2a26"}.get(door.kind,"#33373b"),0.4,0.5)
	var line := Props.material("#c8a01c" if int(door.card)>0 else "#5b6166",0.2,0.6)
	for s: float in [-1.0,1.0]:
		var leaf := Node3D.new()
		add_child(leaf)
		_leaves.append(leaf)
		if door.kind=="zelle":
			for i in 5:
				Props.box(leaf,Vector3(0.05,2.40,0.05),_side*s*(0.08+i*0.17)+Vector3.UP*1.2,steel)
			Props.box(leaf,_side.abs()*0.85+out*0.06+Vector3.UP*0.08,_side*s*0.425+Vector3.UP*1.15,steel)
		else:
			Props.box(leaf,_side.abs()*0.85+out*0.12+Vector3.UP*2.45,_side*s*0.425+Vector3.UP*1.225,steel)
			for f: float in [-1.0,1.0]:
				Props.box(leaf,_side.abs()*0.80+out*0.02+Vector3.UP*0.06,_side*s*0.425+out*f*0.07+Vector3.UP*1.62,line)
				Props.box(leaf,_side.abs()*0.10+out*0.03+Vector3.UP*0.5,_side*s*0.10+out*f*0.07+Vector3.UP*1.15,line)
				if door.kind=="halt":
					var bar := Props.box(leaf,_side.abs()*0.12+out*0.03+Vector3.UP*2.2,_side*s*0.42+out*f*0.075+Vector3.UP*1.2,line)
					bar.rotation = out*0.32*s
		for mesh in leaf.get_children():
			mesh.visibility_range_end = 42.0
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if door.kind=="knopf":
		for f: float in [-1.0,1.0]:
			Props.box(self,_side.abs()*0.24+out*0.10+Vector3.UP*0.36,_side*1.18+out*f*0.22+Vector3.UP*1.25,Props.material("#16181a",0.3,0.5)).visibility_range_end = 30.0
			var knob := Props.box(self,_side.abs()*0.13+out*0.04+Vector3.UP*0.13,_side*1.18+out*f*0.28+Vector3.UP*1.29,_orange())
			knob.visibility_range_end = 30.0
			_knobs.append(knob)
	var form := BoxShape3D.new()
	form.size = _side.abs()*1.72+out*0.16+Vector3.UP*2.45
	_shape.shape = form
	_shape.position = Vector3.UP*1.225
	_body.collision_mask = 0
	_body.add_child(_shape)
	add_child(_body)
	amount = 1.0 if _open_now() else 0.0
	_place()


func _open_now() -> bool:
	return facility.is_open(plan.depth,row.id)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.12
		var next := _open_now()
		_lamp()
		if next!=_wanted:
			_wanted = next
			Sounds.play_at(facility,&"facility_door",global_position+Vector3.UP,20.0,-8.0,0.7 if row.kind=="halt" else 1.0)
	var goal := 1.0 if _wanted else 0.0
	if is_equal_approx(amount,goal):
		return
	amount = move_toward(amount,goal,delta*(1.1 if row.kind=="halt" else 2.6))
	_place()


## Leuchte am Knopf: grün offen, orange zu
func _lamp() -> void:
	for knob in _knobs:
		knob.material_override = _green() if _wanted else _orange()


static var _paints := []


static func _green() -> Material:
	return _tints()[0]


static func _orange() -> Material:
	return _tints()[1]


static func _tints() -> Array:
	if _paints.is_empty():
		_paints = [preload("res://facility/build.gd").light("#38ff7a",2.0),preload("res://facility/build.gd").light("#ff8a2a",2.0)]
	return _paints


func _place() -> void:
	for i in 2:
		_leaves[i].position = _side*(-1.0 if i==0 else 1.0)*amount*0.80
	_shape.disabled = amount>0.45
	for leaf in _leaves:
		leaf.visible = amount<0.98
