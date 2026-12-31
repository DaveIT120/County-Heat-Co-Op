extends Node3D
## Sicherheitstechnik im eigenen Haus und auf dem Grundstück: dieselben Geräte, die sonst fremde Häuser bewachen
## (security_gadgets.gd), als Möbel zum Hinstellen. Sie kennen die eigenen Leute und wirken nur auf Einbrecher
## (home_raids.gd). Der Host entscheidet, das Aussehen rechnet jeder Rechner selbst aus dem Alarm.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const RED := Color("#ff3b3b")
## item -> [Gerät, Platz, Höhe am Gerät (Wand)]
const KINDS := {
	"sec_camera":[&"camera","wall"],"sec_microphone":[&"microphone","wall",2.1],"sec_motion":[&"motion","wall",2.15],"sec_siren":[&"siren","wall",2.2],"sec_bolt":[&"bolt","wall"],
	"sec_tripwire":[&"tripwire","door"],"sec_plate":[&"plate","door"],"sec_blinker":[&"blinker","door"],"sec_shock":[&"shock","door"],"sec_shutter":[&"shutter","door"],
	"sec_dome":[&"dome","ceiling"],"sec_fogger":[&"fogger","ceiling"],"sec_gas":[&"gas","ceiling"],"sec_turret":[&"turret","ceiling"],"sec_drone":[&"drone","ceiling"],
}
const HINTS := {"sec_camera":"Schickt dir ein Bild aufs Handy, sobald jemand einbricht. Dann kannst du die Polizei rufen.","sec_microphone":"Hört das Aufbrechen der Tür. Deine Wachen wissen sofort Bescheid.",
	"sec_motion":"Löst Alarm aus, wenn jemand vorbeiläuft.","sec_siren":"Heult beim Alarm. Diebe laufen eher davon, Nachbarn rufen nach einer Weile die Polizei.","sec_bolt":"Zweites Schloss: Einbrecher brauchen doppelt so lange für die Tür.",
	"sec_tripwire":"In eine Tür stellen. Wer durchläuft, fällt hin.","sec_plate":"In eine Tür legen. Löst Alarm aus.","sec_blinker":"In eine Tür stellen. Laserstrahlen lösen Alarm aus.","sec_shock":"In eine Tür legen. Wer drauftritt, bekommt einen Schlag.",
	"sec_shutter":"Über eine Tür hängen. Schließt beim Alarm für 22 Sekunden, deine Leute lässt es durch.","sec_dome":"Rundumkamera: sieht alles im Zimmer und schickt dir ein Bild.","sec_fogger":"Füllt beim Alarm das Zimmer mit Nebel. Einbrecher sehen nichts.",
	"sec_gas":"Reizgas beim Alarm. Wer drin bleibt, geht zu Boden.","sec_turret":"Schießt beim Alarm auf Einbrecher.","sec_drone":"Fliegt beim Alarm Einbrechern hinterher und schockt sie."}
const SHUT := 22.0
## Eigene Ebene: hält nur Einbrecher auf (Bit 20).
const BAR := 1<<19
const EYES := ["sec_camera","sec_dome"]


## Was security_gadgets.gd sonst vom Haus wissen will.
class Stub extends RefCounted:
	var name := "eigenes"
	var ground_height := 0.0
	var STOREY := 0.0


var world: Node3D
## Möbelnummer -> {key, item, kind, node, data, at, wide, next}
var devices := {}
var _tick := 0.0
var _found := 0.0


func setup(host: Node3D) -> void:
	world = host
	name = "HomeTech"


func reset_session() -> void:
	devices.clear()


## In einer Tür: auf die Mitte rücken, quer in den Rahmen drehen, Vorderseite zu dem, der es hinstellt.
## [Ort, Drehung, Breite]
func fit_door(at: Vector3, base: float, viewer := Vector3.INF) -> Array:
	var best := [at,base,1.2]
	var least := 3.3
	for step in 12:
		var facing := base+PI/12.0*step
		var gaps := _gaps(at,facing)
		var wide: float = gaps[0]+gaps[1]
		if wide<least-0.005 and wide>0.6:
			least = wide
			best = [at+Basis(Vector3.UP,facing).x*(gaps[0]-gaps[1])*0.5,facing,wide]
	if viewer.is_finite() and (-Basis(Vector3.UP,best[1]).z).dot(viewer-at)<0.0:
		best[1] += PI
	return best


func _gaps(at: Vector3, facing: float) -> Array:
	var from := at+Vector3.UP*0.55
	var side := Basis(Vector3.UP,facing).x
	return [side,-side].map(func(way):
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+way*2.2,1))
		return from.distance_to(hit.position) if not hit.is_empty() else 9.0)


func door_width(at: Vector3, facing: float) -> float:
	var gaps := _gaps(at,facing)
	var wide: float = gaps[0]+gaps[1]
	return wide if wide>0.6 and wide<3.3 else 1.2


func build(parent: Node3D, item: String) -> void:
	var row: Array = KINDS[item]
	var dims: Vector3 = world.furniture.STOCK[item][2]
	var kind: StringName = row[0]
	if kind==&"camera":
		var white := Props.material("#dfe4e4")
		Props.box(parent,Vector3(0.09,0.12,0.05),Vector3(0,0.12,0.155),Props.material("#596469"))
		Props.box(parent,Vector3(0.035,0.035,0.12),Vector3(0,0.12,0.08),Props.material("#596469"))
		var head := Props.pivot(parent,Vector3(0,0.12,-0.02))
		head.rotation.x = -0.32
		Props.box(head,Vector3(0.11,0.10,0.22),Vector3(0,0,-0.03),white)
		Props.box(head,Vector3(0.075,0.065,0.012),Vector3(0,0,-0.146),Props.material("#101417"))
		world.security.gadgets._glow(head,Vector3(0.018,0.018,0.012),Vector3(0.036,0.036,-0.15),RED)
		return
	if kind==&"bolt":
		var steel := Props.material("#8d979b")
		Props.box(parent,Vector3(0.34,0.10,0.03),Vector3(0,0.08,0.02),Props.material("#3b4448"))
		Props.box(parent,Vector3(0.30,0.045,0.045),Vector3(-0.02,0.08,-0.012),steel)
		Props.box(parent,Vector3(0.04,0.13,0.05),Vector3(0.08,0.08,-0.012),steel)
		return
	var gadgets: Node3D = world.security.gadgets
	var node := Node3D.new()
	parent.add_child(node)
	var stub := Stub.new()
	var data := {"kind":kind,"node":node,"site":stub,"level":0,"slot":0,"spot":{"at":Vector2.ZERO,"wide":float(parent.get_meta("wide",1.2)),"normal":Vector2(0,1)},"rect":parent.get_meta("room",Rect2(-3,-3,6,6)),"height":float(parent.get_meta("tall",2.6))}
	match str(row[1]):
		"wall": node.position = Vector3(0,dims.y*0.5-float(row[2]),dims.z*0.5)
		"ceiling": node.position = Vector3(0,dims.y-float(data.height),0)
	gadgets.call("_make_%s" % kind,node,data)
	for part in node.find_children("*","Node3D",true,false)+[node]:
		part.remove_meta("action")
	parent.set_meta("device",data)
	# Einzelteile, die das Möbelgerüst nicht zeigen soll.
	if data.has("wall"):
		data.wall.collision_mask = 0


## Von county_furniture.gd, wenn das Möbel wirklich im Haus steht.
func placed(prop: Node3D, key: String, entry: Dictionary) -> void:
	if not KINDS.has(entry.item) or prop.get_child_count()==0:
		return
	devices[int(entry.id)] = {"key":key,"item":entry.item,"kind":KINDS[entry.item][0],"node":prop,"data":prop.get_child(0).get_meta("device",{}),"wide":float(entry.get("wide",1.2)),"next":0.0,"id":int(entry.id)}


## Maße, die der Bau vorher braucht: Breite, Raumhöhe, Zimmer.
func measure(model: Node3D, prop: Node3D, entry: Dictionary) -> void:
	if not KINDS.has(entry.item):
		return
	model.set_meta("wide",float(entry.get("wide",1.2)))
	if KINDS[entry.item][1]!="ceiling":
		return
	var space := get_world_3d().direct_space_state
	var top: float = world.furniture.STOCK[entry.item][2].y
	var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(entry.at+Vector3.DOWN*0.02,entry.at+Vector3.DOWN*14.0,1))
	var tall: float = clampf(entry.at.y+top-under.position.y if not under.is_empty() else 2.6,2.0,14.0)
	model.set_meta("tall",tall)
	var reach := []
	var chest: Vector3 = entry.at+Vector3.DOWN*(tall-1.4)
	for way in [prop.global_basis.x,-prop.global_basis.x,prop.global_basis.z,-prop.global_basis.z]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest,chest+way*9.0,1))
		reach.append(chest.distance_to(hit.position) if not hit.is_empty() else 9.0)
	model.set_meta("room",Rect2(-reach[1],-reach[3],reach[0]+reach[1],reach[2]+reach[3]))


func of(key: String) -> Array:
	return devices.values().filter(func(device): return device.key==key and is_instance_valid(device.node))


## Ganze Geräte eines Hauses laut Spielstand, auch wenn das Haus gerade nicht aufgebaut ist.
func owned(key: String, item := "") -> Array:
	return world.property_owners.get(key,{}).get("furniture",[]).filter(func(entry): return KINDS.has(entry.item) and not entry.get("broken",false) and (item=="" or entry.item==item))


func works(device: Dictionary) -> bool:
	if not is_instance_valid(device.node) or world.home_use.find_entry(device.key,device.id).get("broken",false):
		return false
	return device.kind==&"tripwire" or not world.power.out.has(device.key)


func broken_at(key: String) -> Vector3:
	for entry: Dictionary in world.property_owners.get(key,{}).get("furniture",[]):
		if KINDS.has(entry.item) and entry.get("broken",false):
			var at: Vector3 = entry.at
			if KINDS[entry.item][1]!="door":
				var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.DOWN*0.06,at+Vector3.DOWN*14.0,1))
				if not hit.is_empty():
					at = hit.position
			return at
	return Vector3.INF


func repair(key: String, near: Vector3) -> void:
	for entry: Dictionary in world.property_owners.get(key,{}).get("furniture",[]):
		if KINDS.has(entry.item) and entry.get("broken",false) and Vector2(entry.at.x-near.x,entry.at.z-near.z).length()<0.6:
			entry.erase("broken")
	world.furniture._sync()


func _break(device: Dictionary) -> void:
	var entry: Dictionary = world.home_use.find_entry(device.key,device.id)
	if not entry.is_empty() and not entry.get("broken",false):
		entry.broken = true
		world.furniture._sync()
		_all(&"_sparks",[device.node.global_position])


func _all(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv("rpc",[method]+args)


@rpc("authority","call_remote","reliable")
func _sparks(at: Vector3) -> void:
	Sounds.play_at(self,&"glass",at,14.0,-15.0)
	for i in 5:
		world.ordnance.puff(at,Vector3(randf_range(-1,1),randf_range(0,1),randf_range(-1,1))*2.0,0.4,0.04,0.02,4,1.2)


@rpc("authority","call_remote","reliable")
func _sound(id: StringName, at: Vector3, reach: float, volume: float, pitch: float) -> void:
	Sounds.play_at(self,id,at,reach,volume,pitch)


# ---------------------------------------------------------------- Wirkung auf Einbrecher (Host)

func _physics_process(delta: float) -> void:
	if not world or not world.in_game or devices.is_empty():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.05
	_found -= 0.05
	if _found<=0.0:
		_found = 1.0
		for id in devices.keys():
			if not is_instance_valid(devices[id].node):
				devices.erase(id)
	var now: float = world.clock.seconds()
	for device: Dictionary in devices.values():
		if not is_instance_valid(device.node):
			continue
		var raid: Dictionary = world.raids.active.get(device.key,{})
		_show(device,raid,now)
		if raid.is_empty() or not multiplayer.is_server() or not works(device):
			continue
		for record in world.raids.members(device.key):
			if record.actor.health>0 and record.actor.ko==0:
				_meet(device,record,raid,now)


func _knows(device: Dictionary, record: Dictionary, share: float) -> bool:
	# Wer sich auskennt, umgeht manches Gerät. Einmal gewürfelt, bleibt es dabei.
	if not record.data.has("tricks"):
		record.data.tricks = {}
	if not record.data.tricks.has(device.id):
		record.data.tricks[device.id] = randf()<share*float(record.data.skill)
	return record.data.tricks[device.id]


func _crossing(device: Dictionary, record: Dictionary, deep: float) -> bool:
	var off: Vector3 = device.node.global_transform.affine_inverse()*record.actor.global_position
	return absf(off.x)<device.wide*0.5+0.25 and off.z>-deep and off.z<0.35 and off.y>-0.5 and off.y<1.6


func _sees(device: Dictionary, record: Dictionary, reach: float) -> bool:
	var from: Vector3 = device.node.global_position-device.node.global_basis.z*0.25
	if KINDS[device.item][1]=="ceiling":
		from = device.node.global_position-Vector3.UP*0.15
	var chest: Vector3 = record.actor.global_position+Vector3.UP*1.1
	return from.distance_to(chest)<reach and (KINDS[device.item][1]=="ceiling" or (-device.node.global_basis.z).dot(from.direction_to(chest))>0.25) and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,chest,1)).is_empty()


func _meet(device: Dictionary, record: Dictionary, raid: Dictionary, now: float) -> void:
	var actor: Node3D = record.actor
	var at: Vector3 = device.node.global_position
	match device.kind:
		&"camera",&"dome":
			if now>=float(device.next):
				if _sees(device,record,13.0 if device.kind==&"camera" else 8.0) and not _knows(device,record,0.35):
					world.raids.alarm(device.key,device.item,true)
				device.next = now+0.25
			# Wer eine Kamera sieht und eine Waffe hat, schießt sie manchmal ab.
			if raid.alarm and record.data.gun!=&"" and _knows(device,record,0.5) and actor.global_position.distance_to(at)<6.0:
				_break(device)
		&"motion":
			if not raid.alarm and _sees(device,record,8.0) and not _knows(device,record,0.35):
				world.raids.alarm(device.key,device.item)
		&"microphone":
			if not raid.alarm and actor.global_position.distance_to(at)<11.0 and record.data.stage=="pick":
				world.raids.alarm(device.key,device.item)
		&"plate",&"blinker":
			if not raid.alarm and _crossing(device,record,0.95 if device.kind==&"plate" else 0.4) and not _knows(device,record,0.4):
				world.raids.alarm(device.key,device.item)
		&"tripwire":
			if _crossing(device,record,0.75) and not record.data.get("tripped",{}).has(device.id) and not _knows(device,record,0.3):
				var before: Dictionary = record.data.get("tripped",{})
				before[device.id] = true
				record.data.tripped = before
				record.data.down = now+3.2
				_all(&"_sound",[&"glass",at,14.0,-9.0,0.8])
				world.raids.alarm(device.key,device.item)
		&"shock":
			if _crossing(device,record,1.05) and now>=float(record.data.get("shocked",0.0)) and not _knows(device,record,0.25):
				record.data.shocked = now+4.0
				record.data.down = now+2.4
				actor.suffer(26,at,0,0.4)
				world.extras._zap(at+Vector3.UP*0.1,actor.global_position+Vector3.UP)
				if not multiplayer.get_peers().is_empty():
					world.extras._zap.rpc(at+Vector3.UP*0.1,actor.global_position+Vector3.UP)
				world.raids.alarm(device.key,device.item)
		&"fogger":
			if raid.alarm and _close(device,record,4.2):
				record.data.blind = now+0.6
		&"gas":
			if raid.alarm and _close(device,record,2.9) and now>=float(record.data.get("gassed",0.0)):
				record.data.gassed = now+1.0
				record.data.blind = now+1.4
				actor.suffer(9,actor.global_position+Vector3.UP,0,0.0)
		&"drone":
			if raid.alarm and is_instance_valid(device.data.get("head")) and now>=float(device.next) and device.data.head.global_position.distance_to(actor.global_position+Vector3.UP*1.4)<2.6:
				device.next = now+3.4
				record.data.down = now+1.8
				actor.suffer(16,device.data.head.global_position,0,0.3)
				world.extras._zap(device.data.head.global_position,actor.global_position+Vector3.UP)
				if not multiplayer.get_peers().is_empty():
					world.extras._zap.rpc(device.data.head.global_position,actor.global_position+Vector3.UP)
		&"turret":
			if raid.alarm and now>=float(device.next) and now>float(raid.since_alarm)+1.6 and is_instance_valid(device.data.get("head")) and _sees(device,record,15.0):
				device.next = now+0.28
				_shoot(device,record,now)


func _close(device: Dictionary, record: Dictionary, reach: float) -> bool:
	var off: Vector3 = record.actor.global_position-device.node.global_position
	return Vector2(off.x,off.z).length()<reach and off.y<0.3 and off.y>-6.0


func _shoot(device: Dictionary, record: Dictionary, _now: float) -> void:
	var actor: Node3D = record.actor
	var from: Vector3 = device.data.head.global_position-device.data.head.global_basis.z*0.45
	var strikes := randf()<0.42
	var end: Vector3 = actor.global_position+Vector3.UP*1.1+(Vector3.ZERO if strikes else Vector3(randf_range(-0.8,0.8),randf_range(-0.6,0.5),randf_range(-0.8,0.8)))
	if strikes:
		actor.wound_power = 1
		actor.wound_point = end
	var args := [from,PackedVector3Array([end]),PackedVector3Array([Vector3.ZERO]),PackedInt32Array([world.field_site.FLESH if strikes else -1]),false,true,Vector3.INF,Vector3.FORWARD,0,false,&"police_smg"]
	world.field_site.callv("_shot_effect",args)
	if not multiplayer.get_peers().is_empty():
		world.field_site.callv("rpc",[&"_shot_effect"]+args)
	if strikes:
		actor.receive_shot(randi_range(9,14),from,0,0.5,end)


# ---------------------------------------------------------------- Aussehen (jeder Rechner)

func _show(device: Dictionary, raid: Dictionary, now: float) -> void:
	var data: Dictionary = device.data
	if data.is_empty() or not is_instance_valid(data.get("node")):
		return
	var alarmed: bool = not raid.is_empty() and raid.alarm and works(device)
	match device.kind:
		&"siren":
			data.eye.visible = alarmed and fmod(now,0.5)<0.25
			if alarmed and now>=float(device.get("howl",0.0)):
				device.howl = now+1.5
				Sounds.play_at(self,&"heist_laser_trip",device.node.global_position,70.0,1.0,0.62)
		&"blinker":
			data.beam.visible = works(device)
		&"shock":
			data.beam.visible = works(device) and fmod(now,0.5)<0.42
		&"shutter":
			var shut: bool = alarmed and now-float(raid.since_alarm)<SHUT
			var goal := 1.0 if shut else 0.03
			data.gate.scale.y = move_toward(data.gate.scale.y,goal,0.09)
			data.gate.visible = data.gate.scale.y>0.05
			data.wall.collision_layer = BAR if shut else 0
		&"fogger",&"gas":
			if alarmed and now>=float(device.get("puffed",0.0)):
				var fog: bool = device.kind==&"fogger"
				device.puffed = now+(0.12 if fog else 0.07)
				var turn := randf()*TAU
				var top: Vector3 = device.node.global_position
				if fog:
					world.ordnance.puff(top+Vector3(cos(turn),0,sin(turn))*randf_range(0.2,3.6)+Vector3.DOWN*randf_range(0.5,1.9),Vector3(cos(turn)*0.3,-0.2,sin(turn)*0.3),3.4,0.5,2.0,2,0.6)
				else:
					world.ordnance.puff(top,Vector3(cos(turn)*1.4,-1.6,sin(turn)*1.4),2.2,0.2,1.1,3,1.0)
				if now>=float(device.get("hiss",0.0)):
					device.hiss = now+1.4
					Sounds.play_at(self,&"gas",top,20.0,-7.0,1.1)
		&"turret":
			var target := _nearest(device)
			data.beam.visible = alarmed and target!=null
			if target and alarmed:
				var head: Node3D = data.head
				var way := head.global_position.direction_to(target.global_position+Vector3.UP*1.1)
				if absf(way.y)<0.98:
					head.global_basis = head.global_basis.orthonormalized().slerp(Basis.looking_at(way,Vector3.UP),0.25)
		&"drone":
			var head: Node3D = data.head
			for rotor: Node3D in data.rotors:
				rotor.rotation.y += 0.9 if alarmed else 0.0
			var home: Vector3 = data.node.to_global(Vector3(0,float(data.height)-0.16,0))
			var target := _nearest(device,24.0) if alarmed else null
			var goal := target.global_position+Vector3.UP*2.0 if target else home
			head.global_position = head.global_position.move_toward(goal,0.16)


func _nearest(device: Dictionary, reach := 15.0) -> Node3D:
	var best: Node3D = null
	for record in world.extras.of(&"raider"):
		var gap: float = record.actor.global_position.distance_to(device.node.global_position)
		if record.actor.health>0 and gap<reach and absf(record.actor.global_position.y-device.node.global_position.y)<5.0:
			reach = gap
			best = record.actor
	return best
