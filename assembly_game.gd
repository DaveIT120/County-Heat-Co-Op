extends "res://car_games/car_game.gd"
## Möbel aufbauen: das echte Modell in Einzelteilen. Teil an seinen blauen Umriss ziehen, es rastet ein.
## Einfache Möbel werden nur gesteckt, ohne Schrauben. Technik kommt verdreht aus dem Karton und hat Arbeitsschritte, die
## zum Gerät passen (WORK): Wandhalter schrauben, Transportsicherung lösen, mit der Wasserwaage ausrichten, Fugen mit
## Silikon ziehen, Steckteile einrasten, Kabel verlegen, Folie abziehen. Danach Wasser und/oder Strom.

const Props := preload("res://prop_mesh.gd")
const Pictures := preload("res://item_pictures.gd")
## Kein Aufbau nötig.
const READY_MADE := ["rug","planter","ottoman","light_switch"]
const WATER := ["shower","bath","basin","toilet","kitchen_sink","washing_machine","dishwasher"]
const POWER := ["fridge","oven","dryer","washing_machine","dishwasher","tv","computer","ceiling_lamp"]
const SIZE := Vector2(720,380)
## Gerät: [Schritt nach der Hälfte der Teile, Schritte am Ende]. Geschraubt wird nur, was wirklich an Wand, Decke oder
## Boden hängt.
const WORK := {
	"shower":["bolt",["silicone"]],"bath":["",["level","silicone"]],"basin":["bolt",["silicone"]],"toilet":["",["bolt","silicone"]],
	"kitchen_sink":["clips",["silicone"]],"washing_machine":["unbolt",["level"]],"dishwasher":["clips",["level"]],
	"fridge":["clips",["level","foil"]],"oven":["clips",["foil"]],"dryer":["",["level"]],"tv":["bolt",["cable","foil"]],
	"computer":["clips",["cable"]],"ceiling_lamp":["bolt",[]]}
const NAMES := {"bolt":"Befestigen","unbolt":"Sicherung lösen","level":"Ausrichten","silicone":"Abdichten","clips":"Einrasten","cable":"Kabel","foil":"Folie"}
const WIRES := [["L  Phase",Color("#8a5230")],["N  Neutral",Color("#2f6fd6")],["PE  Erde",Color("#7fc23a")]]
const HOSES := [["KALT",Color("#3f8ff0")],["WARM",Color("#e2492f")]]

var furniture: Node3D
var kind := ""
var _view: SubViewport
var _camera: Camera3D
var _stage3d: Node3D
var _pieces: Array = []
var _at := 0
var _phase := "place"
var _hold := false
var _grab := Vector2.ZERO
var _bolts: Array = []
var _bolt := -1
var _turn := 0.0
var _links: Array = []
var _link := -1
var _leaks: Array = []
var _fixed := 0
var _calm := 0.0
var _plan: Array = []
## Arbeitsschritt, der gerade läuft, und was danach noch kommt.
var _queue: Array = []
var _half_done := false
var _tilt := 0.0
var _screw := 0.0
var _still := 0.0
var _path := PackedVector2Array()
var _along := 0.0
var _clips: Array = []
var _next_clip := 0
var _peel := {}
var _blue: StandardMaterial3D
var _bright: StandardMaterial3D


static func needs(item: String) -> bool:
	return item not in READY_MADE and not item.begins_with("sec_")


static func technical(item: String) -> bool:
	return item in WATER or item in POWER


func _init() -> void:
	super()
	custom_minimum_size = Vector2(760,560)
	canvas.custom_minimum_size = SIZE


func setup(host: Node3D, item_of: String) -> void:
	furniture = host
	kind = item_of
	title = "%s aufbauen" % host.STOCK[item_of][0]


func _begin() -> void:
	_plan = ["Teile"]
	var work: Array = WORK.get(kind,["",[]])
	for step: String in [work[0]]+work[1]:
		if step!="":
			_plan.append(NAMES[step])
	if kind in WATER:
		_plan.append("Wasser")
	if kind in POWER:
		_plan.append("Strom")
	_view = SubViewport.new()
	_view.size = Vector2i(SIZE)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	Pictures.light(_view)
	_stage3d = Node3D.new()
	_view.add_child(_stage3d)
	furniture._build(_stage3d,kind,Props.material("#81604b"),Props.material("#726271"))
	var dims: Vector3 = furniture.STOCK[kind][2]
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_view.add_child(_camera)
	var look := Basis.from_euler(Vector3(-0.32,PI+0.62,0))
	var center := Vector3(0,dims.y*0.5,0)
	var far := maxf(dims.length()*0.5/sin(deg_to_rad(15.0)),0.5)*1.25
	_camera.transform = Transform3D(look,center+look.z*far+look.x*dims.length()*0.24)
	_blue = StandardMaterial3D.new()
	_blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blue.albedo_color = Color(0.35,0.65,1.0,0.30)
	_bright = _blue.duplicate()
	_bright.albedo_color = Color(0.40,0.80,1.0,0.65)
	_split()
	_next_piece()


## Aus den Einzelmeshes des Modells handliche Teile machen, von unten nach oben.
func _split() -> void:
	var meshes: Array = []
	for mesh in _stage3d.find_children("*","MeshInstance3D",true,false):
		if mesh.is_visible_in_tree():
			meshes.append(mesh)
	meshes.sort_custom(func(a,b): return a.position.y*10.0+a.position.x<b.position.y*10.0+b.position.x)
	var limit := 7 if technical(kind) else 5
	var groups: Array = meshes.map(func(mesh): return [mesh])
	while groups.size()>limit:
		# Die zwei Nachbarn mit den wenigsten Meshes zusammenlegen.
		var best := 0
		for i in groups.size()-1:
			if groups[i].size()+groups[i+1].size()<groups[best].size()+groups[best+1].size():
				best = i
		groups[best].append_array(groups[best+1])
		groups.remove_at(best+1)
	var spare := technical(kind)
	for group: Array in groups:
		var middle := Vector3.ZERO
		for mesh in group:
			middle += mesh.global_position/group.size()
		var piece := Node3D.new()
		_stage3d.add_child(piece)
		piece.global_position = middle
		var ghost := Node3D.new()
		_stage3d.add_child(ghost)
		ghost.global_position = middle
		for mesh: MeshInstance3D in group:
			var outline := MeshInstance3D.new()
			outline.mesh = mesh.mesh
			outline.material_override = _blue
			ghost.add_child(outline)
			outline.global_transform = mesh.global_transform
			mesh.reparent(piece,true)
		piece.hide()
		_pieces.append({"node":piece,"ghost":ghost,"home":middle,"turn":randi_range(1,3) if spare else 0,"spin":0.0})


func _next_piece() -> void:
	_phase = "place"
	_hold = false
	_bolts.clear()
	var work: Array = WORK.get(kind,["",[]])
	if not _half_done and _at>=ceili(_pieces.size()*0.5):
		_half_done = true
		if work[0]!="":
			_queue = [work[0]]
			_next_work()
			return
	if _at>=_pieces.size():
		_queue = work[1].duplicate()
		_next_work()
		return
	var piece: Dictionary = _pieces[_at]
	piece.node.show()
	piece.spin = piece.turn*PI*0.5
	for outline: MeshInstance3D in piece.ghost.get_children():
		outline.material_override = _bright
	_grab = Vector2(SIZE.x-120,SIZE.y*0.58)
	say("Teil %d von %d: auf den hellen Umriss ziehen." % [_at+1,_pieces.size()])
	hint.text = "[Maus] Teil ziehen"+("   ·   [Mausrad / R] Teil drehen, bis es passt" if technical(kind) else "")


func _spot(at: Vector3) -> Vector2:
	return _camera.unproject_position(at)


func _carry() -> void:
	var piece: Dictionary = _pieces[_at]
	var depth: float = (_camera.global_position-piece.home).dot(_camera.global_basis.z)
	piece.node.global_position = _camera.project_position(_grab,depth)
	piece.node.rotation.y = lerp_angle(piece.node.rotation.y,piece.turn*PI*0.5,0.35)


func _seat() -> void:
	var piece: Dictionary = _pieces[_at]
	piece.node.global_position = piece.home
	piece.node.rotation = Vector3.ZERO
	piece.ghost.hide()
	good(_spot(piece.home))
	sound(&"heist_plug",-8.0)
	_at += 1
	_next_piece()


# --- Arbeitsschritte ---

func _next_work() -> void:
	if _queue.is_empty():
		if _at>=_pieces.size():
			_connect_up()
		else:
			_next_piece()
		return
	_phase = _queue.pop_front()
	_hold = false
	_still = 0.0
	var middle := Vector2(SIZE.x*0.40,SIZE.y*0.52)
	match _phase:
		"bolt","unbolt":
			_bolts.clear()
			for i in 4 if _phase=="unbolt" else 2:
				var at := middle+(Vector2(-95 if i%2==0 else 95,-62 if i<2 else 62) if _phase=="unbolt" else Vector2(-90 if i==0 else 90,-30))
				_bolts.append({"at":at,"done":false,"angle":0.0})
			_bolt = -1
			_turn = 0.0
			if _phase=="bolt":
				say({"ceiling_lamp":"Deckenhalter festschrauben","toilet":"Am Boden festschrauben"}.get(kind,"Wandhalter festschrauben")+": halten und im grünen Bereich loslassen.")
				hint.text = "[Maus halten] oder [Leertaste halten] Schraube drehen"
			else:
				say("Transportsicherung raus! Sonst wandert die Maschine beim Schleudern durchs Haus.")
				hint.text = "[Maus halten] oder [Leertaste halten] Schraube ganz herausdrehen"
		"level":
			_tilt = [-1.0,1.0].pick_random()*randf_range(0.55,0.9)
			_screw = 0.0
			say("Mit der Wasserwaage ausrichten: Blase in der Mitte halten.")
			hint.text = "[Mausrad] oder [A / D] Füße verstellen"
		"silicone":
			_path = PackedVector2Array()
			for i in 41:
				var t := i/40.0
				_path.append(Vector2(110+t*430,SIZE.y*0.52+sin(t*PI*2.0)*(34.0+20.0*float(kind=="bath"))))
			_along = 0.0
			say("Fuge abdichten: gleichmäßig der Linie nach ziehen, nicht zu schnell.")
			hint.text = "[Maus halten] am orangen Punkt und die Fuge entlangfahren"
		"cable":
			_path = PackedVector2Array([Vector2(90,90),Vector2(230,90),Vector2(230,250),Vector2(380,250),Vector2(380,130),Vector2(520,130),Vector2(520,300),Vector2(600,300)])
			_along = 0.0
			say("Kabel durch den Kanal ziehen, ohne es einzuklemmen.")
			hint.text = "[Maus halten] am Stecker und durch den Kanal führen"
		"clips":
			_clips.clear()
			_next_clip = 0
			var names: Array = {"computer":["Speicher","Grafikkarte","Lüfter","Festplatte"],"fridge":["Fach oben","Fach Mitte","Gemüsefach","Türfach"],"oven":["Blech","Rost","Schiene L","Schiene R"],
				"dishwasher":["Korb oben","Korb unten","Besteck","Sieb"]}.get(kind,["Clip 1","Clip 2","Clip 3","Clip 4"])
			var order := range(4)
			order.shuffle()
			for i in 4:
				_clips.append({"at":Vector2(130+order[i]*130,SIZE.y*0.40+(44.0 if order[i]%2==0 else -26.0)),"name":names[i],"in":0.0,"done":false})
			say("Der Reihe nach einrasten: halten, bis es klickt.")
			hint.text = "[Maus halten] auf dem leuchtenden Teil"
		"foil":
			_peel.clear()
			say("Und jetzt das Schönste: Schutzfolie abziehen.")
			hint.text = "[Maus halten] und über die ganze Fläche ziehen"


func _work_done(at: Vector2) -> void:
	good(at)
	sound(&"heist_plug",-7.0)
	_next_work()


func _path_length() -> float:
	var total := 0.0
	for i in _path.size()-1:
		total += _path[i].distance_to(_path[i+1])
	return total


func _path_at(along: float) -> Vector2:
	for i in _path.size()-1:
		var part := _path[i].distance_to(_path[i+1])
		if along<=part:
			return _path[i].lerp(_path[i+1],along/maxf(part,0.01))
		along -= part
	return _path[-1]


func _work_tick(delta: float) -> void:
	match _phase:
		"unbolt":
			if _bolt>=0:
				_turn += delta*0.85
				_bolts[_bolt].angle -= delta*11.0
				if _quiet<=0.0:
					_quiet = 0.12
					sound(&"heist_ratchet",-14.0,1.5-_turn*0.4)
				if _turn>=1.0:
					_bolts[_bolt].done = true
					good(_bolts[_bolt].at)
					_bolt = -1
					_turn = 0.0
					if _bolts.all(func(bolt): return bolt.done):
						_work_done(SIZE*0.5)
		"level":
			_screw += Input.get_axis("move_left","move_right")*delta*0.55
			var off := _tilt+_screw
			_still = _still+delta if absf(off)<0.10 else 0.0
			if _still>1.1:
				_work_done(Vector2(SIZE.x*0.4,SIZE.y*0.5))
		"silicone","cable":
			if not _hold:
				return
			var goal := _path_at(_along)
			var gap := _grab.distance_to(goal)
			var ahead := _path_at(minf(_along+6.0,_path_length()))
			var pull := (_grab-goal).dot(goal.direction_to(ahead))
			var limit := 150.0 if _phase=="silicone" else 260.0
			if pull>0.0:
				_along = minf(_along+minf(pull,limit*delta),_path_length())
				if _quiet<=0.0:
					_quiet = 0.22
					sound(&"cloth",-20.0,1.4)
			if gap>(74.0 if _phase=="silicone" else 46.0):
				bad("Die Raupe ist abgerissen. Von hier weiter, langsamer." if _phase=="silicone" else "Hängen geblieben. Stecker noch mal greifen.")
				_hold = false
			if _along>=_path_length()-1.0:
				_work_done(_path[-1])
		"clips":
			if _hold and _next_clip<_clips.size():
				var clip: Dictionary = _clips[_next_clip]
				if clip.at.distance_to(_grab)<46.0:
					clip.in += delta*1.7
					if clip.in>=1.0:
						clip.done = true
						good(clip.at)
						sound(&"heist_plug",-9.0,1.2)
						_hold = false
						_next_clip += 1
						if _next_clip>=_clips.size():
							_work_done(clip.at)


const FOIL := Rect2(120,90,380,220)
const FOIL_GRID := Vector2i(10,6)


func _work_input(event: InputEvent, mouse: Vector2) -> void:
	match _phase:
		"level":
			if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				_screw += 0.055 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -0.055
				sound(&"heist_ratchet",-16.0,1.4)
		"unbolt":
			if pressed(event):
				for i in _bolts.size():
					if not _bolts[i].done and (event is InputEventKey or _bolts[i].at.distance_to(mouse)<34.0):
						_bolt = i
						_turn = 0.0
						break
			elif released(event):
				_bolt = -1
		"silicone","cable","clips","foil":
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
				_grab = mouse
				_hold = event.pressed and (_phase in ["clips","foil"] or mouse.distance_to(_path_at(_along))<40.0)
				if _hold and _phase=="clips" and _next_clip<_clips.size() and _clips[_next_clip].at.distance_to(mouse)>=46.0:
					_hold = false
					if _clips.any(func(clip): return clip.at.distance_to(mouse)<46.0):
						bad("Das geht erst später rein.")
			elif event is InputEventMouseMotion:
				_grab = mouse
				if _phase=="foil" and _hold:
					var cell := Vector2i(((mouse-FOIL.position)/FOIL.size*Vector2(FOIL_GRID)).floor())
					for step: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
						var at := cell+step
						if at.x>=0 and at.y>=0 and at.x<FOIL_GRID.x and at.y<FOIL_GRID.y and not _peel.has(at):
							_peel[at] = true
							if _quiet<=0.0:
								_quiet = 0.10
								sound(&"cloth",-12.0,1.7)
					if _peel.size()>=FOIL_GRID.x*FOIL_GRID.y-3:
						_work_done(FOIL.get_center())


func _paint_work(c: Control) -> void:
	match _phase:
		"unbolt":
			for bolt: Dictionary in _bolts:
				if bolt.done:
					c.draw_circle(bolt.at,9,Color("#05080a"))
					continue
				var out: float = _turn*14.0 if _bolts.find(bolt)==_bolt else 0.0
				c.draw_circle(bolt.at,15,Color(0.05,0.07,0.08,0.85))
				draw_bolt(c,bolt.at-Vector2(0,out),10+out*0.2,bolt.angle,DANGER)
		"level":
			var middle := Vector2(SIZE.x*0.40,SIZE.y*0.52)
			var off := clampf(_tilt+_screw,-1.2,1.2)
			c.draw_set_transform(middle,off*0.12)
			c.draw_rect(Rect2(-230,-34,460,68),Color("#d9a92e"))
			c.draw_rect(Rect2(-230,-34,460,68),Color("#5a4310"),false,3.0)
			c.draw_rect(Rect2(-110,-19,220,38),Color("#b9e08a"))
			c.draw_rect(Rect2(-110,-19,220,38),DARK,false,2.0)
			for x in [-24,24]:
				c.draw_line(Vector2(x,-19),Vector2(x,19),DARK,2.0)
			var bubble := clampf(-off*105.0,-92.0,92.0)
			c.draw_rect(Rect2(bubble-17,-12,34,24),Color("#f3ffe0"))
			c.draw_rect(Rect2(bubble-17,-12,34,24),GOOD if absf(off)<0.10 else DARK,false,3.0)
			c.draw_set_transform(Vector2.ZERO)
			label(c,middle+Vector2(0,88),"Gerade! Halten …" if absf(off)<0.10 else "Schief",GOOD if absf(off)<0.10 else ORANGE,17)
		"silicone","cable":
			var wide := 8.0 if _phase=="silicone" else 40.0
			c.draw_polyline(_path,Color("#2a3a44"),wide+6.0,true)
			c.draw_polyline(_path,Color("#0c1418") if _phase=="cable" else Color("#6a7a84"),wide,true)
			var laid := PackedVector2Array()
			var steps_of := maxi(2,ceili(_along/8.0))
			for i in steps_of+1:
				laid.append(_path_at(_along*i/steps_of))
			c.draw_polyline(laid,Color("#f2f4f2") if _phase=="silicone" else Color("#e08a3a"),9.0,true)
			var tip := _path_at(_along)
			c.draw_circle(tip,13,ORANGE)
			c.draw_arc(tip,20.0+sin(time*6.0)*2.0,0,TAU,24,ORANGE,2.0,true)
			if _phase=="silicone":
				c.draw_line(tip,tip+Vector2(46,-64),Color("#d8dde0"),15.0,true)
				c.draw_line(tip,tip+Vector2(14,-20),Color("#e2492f"),7.0,true)
		"clips":
			for i in _clips.size():
				var clip: Dictionary = _clips[i]
				var tint: Color = GOOD if clip.done else ORANGE if i==_next_clip else METAL
				var push := (1.0-clampf(clip.in,0.0,1.0))*16.0
				c.draw_rect(Rect2(clip.at-Vector2(50,30),Vector2(100,60)),Color("#0d1418e0"))
				c.draw_rect(Rect2(clip.at-Vector2(38,18+push),Vector2(76,36)),tint.darkened(0.25))
				c.draw_rect(Rect2(clip.at-Vector2(50,30),Vector2(100,60)),tint,false,3.0)
				label(c,clip.at+Vector2(0,50),clip.name,Color("#e8eef0"),14)
				label(c,clip.at+Vector2(0,6-push),str(i+1),Color.WHITE,17)
		"foil":
			c.draw_rect(FOIL,Color("#1b2126"))
			c.draw_line(FOIL.position+Vector2(30,FOIL.size.y-20),FOIL.position+Vector2(170,20),Color(1,1,1,0.10),26.0,true)
			var cell := FOIL.size/Vector2(FOIL_GRID)
			for x in FOIL_GRID.x:
				for y in FOIL_GRID.y:
					if not _peel.has(Vector2i(x,y)):
						c.draw_rect(Rect2(FOIL.position+Vector2(x,y)*cell,cell),Color(0.55,0.75,0.95,0.62+0.10*float((x+y)%2)))
			c.draw_rect(FOIL,METAL,false,3.0)
			label(c,FOIL.get_center()+Vector2(0,FOIL.size.y*0.5+28),"%d %%" % roundi(_peel.size()*100.0/(FOIL_GRID.x*FOIL_GRID.y)),GOOD,17)


func _connect_up() -> void:
	if kind in WATER and not _links_done("Wasser"):
		_phase = "Wasser"
		_make_links(HOSES)
		say("Schläuche anschließen: jede Farbe an ihren Hahn.")
	elif kind in POWER and not _links_done("Strom"):
		_phase = "Strom"
		_make_links(WIRES)
		say("Sicherung ist raus, hoffentlich. Jede Ader an ihre Klemme.")
	else:
		_phase = "end"
		win("Steht, läuft, ist dicht." if technical(kind) else "Steht. Ganz ohne Schrauben.")
		return
	hint.text = "[Maus] Ende ziehen und auf den passenden Anschluss legen"


var _linked := {}


func _links_done(name_of: String) -> bool:
	return _linked.has(name_of)


func _make_links(rows: Array) -> void:
	_links.clear()
	_link = -1
	var order := range(rows.size())
	order.shuffle()
	for i in rows.size():
		_links.append({"name":rows[i][0],"tint":rows[i][1],"from":Vector2(150,140+i*76),"to":Vector2(520,140+order[i]*76),"done":false})


func _start_leaks() -> void:
	_phase = "leak"
	_fixed = 0
	_leaks.clear()
	_calm = 0.8
	say("Hahn auf! Wo es spritzt, sofort zudrehen.")
	hint.text = "[Klick] auf die undichte Stelle, bevor sie platzt"


func _tick(delta: float) -> void:
	_quiet -= delta
	var steps_all := float(_pieces.size()+_plan.size()*2-2)
	meter.value = clampf((_at+maxi(0,_stage())*2)/maxf(1.0,steps_all),0.0,0.97)
	_work_tick(delta)
	match _phase:
		"place":
			if not _hold:
				_grab = _grab.lerp(Vector2(SIZE.x-120,SIZE.y*0.58),1.0-exp(-6.0*delta))
			_carry()
		"bolt":
			if _bolt>=0:
				_turn += delta*(0.62 if technical(kind) else 0.52)
				_bolts[_bolt].angle += delta*9.0
				if _quiet<=0.0:
					_quiet = 0.13
					sound(&"heist_ratchet",-14.0,1.0+_turn*0.5)
				if _turn>=1.0:
					bad("Überdreht! Gewinde aufgemacht, noch mal.")
					_turn = 0.0
					_bolt = -1
		"leak":
			_calm -= delta
			if _calm<=0.0 and _leaks.size()+_fixed<4:
				_calm = randf_range(0.7,1.3)
				_leaks.append({"at":Vector2(randf_range(190,480),randf_range(110,290)),"age":0.0})
			for leak: Dictionary in _leaks:
				leak.age += delta
				if fposmod(leak.age,0.08)<delta:
					burst(leak.at,Color("#7fc4ff"),3,90.0+leak.age*50.0,420.0,0.5)
				if leak.age>3.4:
					bad("Rohrbruch! Alles nass. Hahn zu und noch mal von vorn.")
					_start_leaks()
					break
			if _fixed>=4:
				_linked["Wasser"] = true
				good(SIZE*0.5)
				_connect_up()


func _input_game(event: InputEvent) -> void:
	var mouse := local_mouse(event)
	if _phase in ["unbolt","level","silicone","cable","clips","foil"]:
		_work_input(event,mouse)
		return
	match _phase:
		"place":
			var piece: Dictionary = _pieces[_at]
			if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] or event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_R:
				if technical(kind):
					piece.turn = posmod(piece.turn+1,4)
					sound(&"cloth",-14.0)
			elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					_hold = true
					_grab = mouse
				elif _hold:
					_hold = false
					_try_seat()
			elif event is InputEventMouseMotion and _hold:
				_grab = mouse
				if piece.turn==0 and _grab.distance_to(_spot(piece.home))<14.0:
					_hold = false
					_seat()
		"bolt":
			if pressed(event):
				var wanted := -1
				for i in _bolts.size():
					if not _bolts[i].done and (event is InputEventKey or _bolts[i].at.distance_to(mouse)<34.0):
						wanted = i
						break
				if wanted>=0:
					_bolt = wanted
					_turn = 0.0
			elif released(event) and _bolt>=0:
				if _turn>0.60 and _turn<0.86:
					_bolts[_bolt].done = true
					good(_bolts[_bolt].at)
				elif _turn>=0.86:
					bad("Zu fest. Noch mal lösen und neu ansetzen.")
				else:
					say("Noch locker. Länger drehen.")
				_bolt = -1
				_turn = 0.0
				if _bolts.all(func(bolt): return bolt.done):
					_next_work()
		"Wasser","Strom":
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					for i in _links.size():
						if not _links[i].done and _links[i].from.distance_to(mouse)<34.0:
							_link = i
				elif _link>=0:
					_plug(mouse)
					_link = -1
			_grab = mouse
		"leak":
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				for leak: Dictionary in _leaks:
					if leak.at.distance_to(mouse)<36.0:
						_leaks.erase(leak)
						_fixed += 1
						good(leak.at)
						sound(&"heist_ratchet",-8.0,1.3)
						break


func _try_seat() -> void:
	var piece: Dictionary = _pieces[_at]
	if _grab.distance_to(_spot(piece.home))>46.0:
		return
	if piece.turn!=0:
		bad("So herum passt es nicht. Mit dem Mausrad drehen.")
		return
	_seat()


func _plug(mouse: Vector2) -> void:
	for i in _links.size():
		if _links[i].to.distance_to(mouse)>36.0:
			continue
		if i!=_link:
			bad("Zack! Falsche Klemme." if _phase=="Strom" else "Warm auf Kalt? Lieber nicht.")
			burst(mouse,Color("#ffe27a") if _phase=="Strom" else Color("#7fc4ff"),26,260.0)
			if _phase=="Strom":
				sound(&"heist_breaker",-6.0)
			return
		_links[i].done = true
		good(mouse)
		sound(&"heist_plug",-7.0)
	if _links.all(func(link): return link.done):
		if _phase=="Wasser":
			_start_leaks()
		else:
			_linked["Strom"] = true
			_connect_up()


func _stage() -> int:
	if _phase=="place":
		return 0
	if NAMES.has(_phase):
		return _plan.find(NAMES[_phase])
	return _plan.find("Wasser") if _phase in ["Wasser","leak"] else _plan.find("Strom") if _phase=="Strom" else _plan.size()


func _paint(c: Control, size: Vector2) -> void:
	# Blaupause im Hintergrund.
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#12263a"))
	for x in range(0,int(size.x),24):
		c.draw_line(Vector2(x,0),Vector2(x,size.y),Color(0.55,0.78,1.0,0.10 if x%96 else 0.20),1.0)
	for y in range(0,int(size.y),24):
		c.draw_line(Vector2(0,y),Vector2(size.x,y),Color(0.55,0.78,1.0,0.10 if y%96 else 0.20),1.0)
	if is_instance_valid(_view):
		c.draw_texture_rect(_view.get_texture(),Rect2(Vector2.ZERO,SIZE),false,Color.WHITE if _phase in ["place","bolt","unbolt","end"] else Color(1,1,1,0.28))
	steps(c,size,_plan,_stage())
	_paint_work(c)
	match _phase:
		"place":
			var goal := _spot(_pieces[_at].home)
			c.draw_arc(goal,20.0+sin(time*5.0)*3.0,0,TAU,28,Color("#8fd4ff"),2.0,true)
			if not _hold:
				label(c,Vector2(SIZE.x-120,SIZE.y-26),"Teil %d" % (_at+1),ORANGE,15)
			if _pieces[_at].turn!=0:
				label(c,_grab+Vector2(0,-52),"verdreht",DANGER,14)
		"bolt":
			for i in _bolts.size():
				var bolt: Dictionary = _bolts[i]
				var tint: Color = GOOD if bolt.done else ORANGE
				c.draw_circle(bolt.at,15,Color(0.05,0.07,0.08,0.85))
				draw_bolt(c,bolt.at,10,bolt.angle,tint)
				if not bolt.done:
					c.draw_arc(bolt.at,21.0+sin(time*6.0)*2.0,0,TAU,24,ORANGE,2.0,true)
			dial(c,Vector2(SIZE.x-90,SIZE.y-84),52,_turn,0.60,0.86)
		"Wasser","Strom":
			c.draw_rect(Rect2(480,96,190,250),Color("#0d1418e0"))
			c.draw_rect(Rect2(480,96,190,250),METAL,false,2.0)
			for i in _links.size():
				var link: Dictionary = _links[i]
				var thick := 13.0 if _phase=="Wasser" else 6.0
				var end: Vector2 = link.to if link.done else _grab if i==_link else link.from
				var start := Vector2(-10,link.from.y)
				var points := PackedVector2Array()
				for k in 21:
					var t := k/20.0
					points.append(start.bezier_interpolate(start+Vector2(120,0),end-Vector2(120,-40*float(not link.done)),end,t))
				c.draw_polyline(points,link.tint.darkened(0.35),thick+3.0,true)
				c.draw_polyline(points,link.tint,thick,true)
				c.draw_circle(end,thick*0.8,METAL)
				c.draw_circle(link.to,17,DARK)
				c.draw_arc(link.to,17,0,TAU,24,METAL,3.0,true)
				if _phase=="Wasser":
					c.draw_circle(link.to,8,link.tint)
				label(c,link.to+Vector2(78,6),link.name,Color("#e8eef0"),14)
		"leak":
			for y in [130,200,270]:
				c.draw_line(Vector2(90,y),Vector2(600,y),Color("#53636b"),18.0,true)
				c.draw_line(Vector2(90,y-4),Vector2(600,y-4),Color("#93a1a8"),3.0,true)
			for leak: Dictionary in _leaks:
				c.draw_circle(leak.at,8.0+leak.age*5.0,Color(0.5,0.77,1.0,0.35))
				c.draw_arc(leak.at,30,-PI*0.5,-PI*0.5+TAU*(1.0-leak.age/3.4),28,DANGER,4.0,true)
			label(c,Vector2(SIZE.x*0.5,SIZE.y-18),"%d von 4 dicht" % _fixed,GOOD,17)


## Für Tests: ein Teil sofort fertig.
func skip_step() -> void:
	match _phase:
		"place":
			_pieces[_at].turn = 0
			_seat()
		"bolt","unbolt","level","silicone","cable","clips","foil":
			_next_work()
		"Wasser":
			_linked["Wasser"] = true
			_connect_up()
		"Strom":
			_linked["Strom"] = true
			_connect_up()
