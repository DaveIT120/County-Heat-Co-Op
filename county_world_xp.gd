extends Node
## Weltfortschritt: Alle Spieler füllen gemeinsam eine Leiste (Ereignisse in der offenen Welt, Aufträge, kleine Gesten). Jede
## Stufe öffnet etwas Neues in der Welt. Stand liegt beim Host und im Spielstand.

signal changed
const Sounds := preload("res://field_audio.gd")
## Benötigte Punkte je Stufe und was sie öffnet
const STEPS := [
	[120,"Unterstadt","Der Nachtmarkt unter der Altstadt öffnet. Eingang: Kellertreppe mit der gelben Laterne."],
	[320,"Schmugglerkai","Am Kanal unter der Unterstadt legt der Schmuggler an: seltene Ware und eigene Ereignisse."],
	[650,"Dachgarten-Club","Der Lastenaufzug aufs Dach der Altstadt fährt wieder."],
]

var world: Node3D
var points := 0


func setup(owner: Node3D) -> void:
	world = owner
	name = "WorldXP"


func reset_session() -> void:
	points = 0
	changed.emit()


func level() -> int:
	var at := 0
	for step in STEPS:
		if points<int(step[0]):
			break
		at += 1
	return at


func unlocked(what: String) -> bool:
	for i in level():
		if STEPS[i][1]==what:
			return true
	return false


## Anteil der laufenden Stufe, Rest bis zur nächsten und ihr Name
func bar() -> Dictionary:
	var now := level()
	if now>=STEPS.size():
		return {"level":now,"share":1.0,"left":0,"next":"Alles offen"}
	var from := int(STEPS[now-1][0]) if now>0 else 0
	var to := int(STEPS[now][0])
	return {"level":now,"share":float(points-from)/float(to-from),"left":to-points,"next":STEPS[now][1]}


func gain(amount: int, reason: String) -> void:
	if not multiplayer.is_server() or amount<=0:
		return
	_receive(points+amount,amount,reason)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(points,amount,reason)


@rpc("authority","call_remote","reliable")
func _receive(total: int, amount: int, reason: String) -> void:
	var before := level()
	points = total
	changed.emit()
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or amount<=0:
		return
	player.gear.notice("+%d Welt-XP · %s" % [amount,reason])
	if level()>before:
		var step: Array = STEPS[level()-1]
		Sounds.play_effect(player,&"heist_payout",-4.0)
		world.quests._heard("Weltstufe %d: %s offen! %s" % [level(),step[1],step[2]],"")


func sync_peer(peer: int) -> void:
	_receive.rpc_id(peer,points,0,"")


func restore(saved: int) -> void:
	points = maxi(0,saved)
	changed.emit()
