extends Node
## Stims: Spritzen mit kurzer Wirkung. Kaufen im Krankenhaus (hospital_panel.gd), finden in Häusern und bei
## Spezialgegnern. Benutzt werden sie wie Verbände über den Medizin-Slot (player_gear.gd use_medicine).
## Jeder Rechner führt die Wirkung am eigenen Spieler; was der Host oder Mitspieler wissen müssen, steht in shared.

const Sounds := preload("res://field_audio.gd")
const Valuables := preload("res://city_valuables.gd")
## Wirkdauer in Sekunden (0 = sofort), Preis, Farbe, Kurzname für die Anzeige
const STIMS := {
	&"stim_speed":[25.0,140,"#ffd23e","Tempo"],
	&"stim_health":[0.0,180,"#ff5a5a","Leben"],
	&"stim_regen":[24.0,160,"#7be37b","Heilung"],
	&"stim_revive":[0.0,420,"#fff3c8","Weckruf"],
	&"stim_second":[90.0,520,"#c07bff","Zweite Luft"],
	&"stim_tough":[22.0,220,"#8c9bab","Dickhaut"],
	&"stim_power":[35.0,170,"#ff7a2e","Faustkeil"],
	&"stim_aim":[35.0,190,"#5ac8ff","Ruhige Hand"],
	&"stim_reload":[40.0,150,"#ffb347","Flinke Finger"],
	&"stim_quiet":[45.0,210,"#6c7bd9","Samtpfote"],
	&"stim_sense":[25.0,240,"#4ff0d0","Spürnase"],
	&"stim_jump":[30.0,130,"#c8ff5a","Sprungfeder"],
	&"stim_pain":[60.0,120,"#f0a0c0","Schmerzfrei"],
	&"stim_team":[0.0,300,"#ff9ad5","Runde Kraft"],
	&"stim_sober":[0.0,60,"#a8e0ff","Katerkiller"],
	&"stim_full":[15.0,900,"#ffffff","Volle Ladung"],
}
const MEDICINE := [&"first_aid",&"bandage",&"stim_health",&"stim_regen",&"stim_speed",&"stim_tough",&"stim_second",&"stim_power",&"stim_aim",&"stim_reload",&"stim_quiet",&"stim_sense",&"stim_jump",&"stim_pain",&"stim_team",&"stim_revive",&"stim_sober",&"stim_full"]
const INJECT := 0.9
const REVIVE_REACH := 2.6
## So lange bleibt ein Toter liegen, wenn ein Mitspieler mit Weckruf in der Nähe ist.
const WAIT := 16.0
const WAIT_REACH := 60.0

var world: Node3D
## Wirkung am eigenen Spieler: {Stim: Ende}
var active := {}
## Von allen Spielern: {peer: {"power":Ende, "wake":hat einen Weckruf dabei}}
var shared := {}
var _tick := 0.0
var _heal := 0.0
var _sent := ""


func setup(owner: Node3D) -> void:
	world = owner
	name = "Stims"


func reset_session() -> void:
	active.clear()
	shared.clear()
	_sent = ""


static func seconds_for(item: StringName) -> float:
	return 2.4 if item==&"bandage" else 4.2 if item==&"first_aid" else INJECT


func on(kind: StringName) -> bool:
	var now: float = world.clock.seconds()
	return now<float(active.get(kind,-1.0)) or kind in [&"stim_speed",&"stim_tough",&"stim_regen",&"stim_power"] and now<float(active.get(&"stim_full",-1.0))


func pace() -> float: return 1.38 if on(&"stim_speed") else 1.0
func leap() -> float: return 1.45 if on(&"stim_jump") else 1.0
func hurt() -> float: return 0.6 if on(&"stim_tough") else 1.0
func spread() -> float: return 0.35 if on(&"stim_aim") else 1.0
func hands() -> float: return 1.7 if on(&"stim_reload") else 1.0


## Schlagkraft eines beliebigen Spielers (fragt der Host).
func fists(peer: int) -> float:
	return 1.8 if world.clock.seconds()<float(shared.get(peer,{}).get("power",-1.0)) else 1.0


func can_wake(peer: int) -> bool:
	return bool(shared.get(peer,{}).get("wake",false))


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


## Warum es gerade nichts bringt, "" = los.
func refuse(item: StringName, player: CharacterBody3D) -> String:
	match item:
		&"stim_health":
			return "Mehr Leben geht gerade nicht." if player.health>=150 else ""
		&"stim_sober":
			return "Du bist nüchtern." if not world.bar.cast or _drinks()==null or _drinks().level<0.05 else ""
		&"stim_revive":
			return "" if fallen_near(player)!=0 else "Der Weckruf ist für Mitspieler, die am Boden liegen."
	return ""


func _drinks() -> Node:
	return world.bar.cast.get("drinks") if is_instance_valid(world.bar.cast) else null


## Die Spritze sitzt.
func inject(item: StringName, player: CharacterBody3D) -> void:
	var spec: Array = STIMS[item]
	Sounds.play_effect(player,&"heist_skill_done",-15.0,1.35)
	if float(spec[0])>0.0:
		active[item] = world.clock.seconds()+float(spec[0])
		_share()
	match item:
		&"stim_health": player.gain_overhealth(60,150)
		&"stim_full": player.gain_overhealth(40,150)
		&"stim_sober": _drinks().level = 0.0
		&"stim_team":
			_round(player.global_position,60)
			if not multiplayer.get_peers().is_empty():
				_round.rpc(player.global_position,60)
		&"stim_revive":
			var peer := fallen_near(player)
			if peer==0:
				player.gear.inventory.add(item,1)
				return
			if peer==multiplayer.get_unique_id():
				return
			_wake.rpc_id(peer)
	player.gear.notice(str(Valuables.ITEMS[item][0])+(" · %d s" % int(spec[0]) if float(spec[0])>0.0 else ""))


## Runde Kraft: alle in zehn Metern.
@rpc("any_peer","call_remote","reliable")
func _round(at: Vector3, amount: int) -> void:
	var me := _me()
	if me and me.health>0 and me.global_position.distance_to(at)<10.0:
		me.gain_overhealth(clampi(amount,0,60),130)


## Ist dieser Mitspieler tot? Das Leben der anderen kennt sonst nur ihr eigener Rechner.
func down(peer: int) -> bool:
	return bool(shared.get(peer,{}).get("down",false))


## Toter Mitspieler in Reichweite, 0 = keiner. Am Boden Liegende im Uhrwerk-Auftrag hebt heist_central.gd auf.
func fallen_near(player: Node3D) -> int:
	for other: Node3D in world.players.get_children():
		if other!=player and down(other.get_multiplayer_authority()) and other.global_position.distance_to(player.global_position)<REVIVE_REACH:
			return other.get_multiplayer_authority()
	return 0


@rpc("any_peer","call_remote","reliable")
func _wake() -> void:
	var me := _me()
	var helper := world.players.get_node_or_null(str(multiplayer.get_remote_sender_id())) as Node3D
	if me and me.health<=0 and helper and helper.global_position.distance_to(me.global_position)<REVIVE_REACH+1.5:
		me.wake_here(70)
		_stand_up(multiplayer.get_unique_id())
		_risen.rpc(multiplayer.get_unique_id())
		_share()
		me.gear.notice("Aufgeweckt. Weiter geht's!")


## Die Leiche verschwindet, er selbst steht wieder da.
@rpc("any_peer","call_remote","reliable")
func _risen(peer: int) -> void:
	if multiplayer.get_remote_sender_id()==peer:
		_stand_up(peer)


func _stand_up(peer: int) -> void:
	var body := world.players.get_node_or_null(str(peer)) as Node3D
	if not body:
		return
	body.set_meta("woken",true)
	for corpse in get_tree().get_nodes_in_group("county_corpses"):
		if int(corpse.get_meta("fallen_player",0))==peer:
			corpse.queue_free()


## Liegt ein Mitspieler mit Weckruf in der Nähe des eigenen Toten?
func help_near(me: Node3D) -> bool:
	for other: Node3D in world.players.get_children():
		if other!=me and not down(other.get_multiplayer_authority()) and can_wake(other.get_multiplayer_authority()) and other.global_position.distance_to(me.global_position)<WAIT_REACH:
			return true
	return false


## Zweite Luft: fängt genau einen tödlichen Treffer ab.
func save_from_death(player: CharacterBody3D) -> bool:
	if not on(&"stim_second"):
		return false
	active.erase(&"stim_second")
	player.health = 45
	player.hud.health = 45
	player.hud.queue_redraw()
	player.gear.notice("Zweite Luft! Das war knapp.")
	Sounds.play_effect(player,&"heist_skill_done",-6.0,0.8)
	_share()
	return true


func _share() -> void:
	var me := _me()
	if not me or not me.gear:
		return
	var ends := maxf(float(active.get(&"stim_power",-1.0)),float(active.get(&"stim_full",-1.0)))
	var state := {"power":ends,"wake":me.health>0 and me.gear.inventory.count(&"stim_revive")>0,"down":me.health<=0}
	var text := str(state)
	shared[multiplayer.get_unique_id()] = state
	if text!=_sent:
		_sent = text
		if not multiplayer.get_peers().is_empty():
			_receive.rpc(state)


@rpc("any_peer","call_remote","reliable")
func _receive(state: Dictionary) -> void:
	var now: float = world.clock.seconds()
	shared[multiplayer.get_remote_sender_id()] = {"power":clampf(float(state.get("power",-1.0)),-1.0,now+float(STIMS[&"stim_power"][0])),"wake":bool(state.get("wake",false)),"down":bool(state.get("down",false))}


func sync_peer(_peer: int) -> void:
	_sent = ""


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	var me := _me()
	if not me or not me.gear:
		return
	if me.health<=0 and not active.is_empty():
		active.clear()
	if on(&"stim_regen") and me.health<100 and me.health>0 and not me.is_downed():
		_heal += delta*4.0
		if _heal>=1.0:
			_heal -= 1.0
			me.health += 1
			me.hud.health = me.health
			me.hud.queue_redraw()
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.2
	_share()
	var now: float = world.clock.seconds()
	var rows := []
	for item: StringName in active.keys():
		var left := float(active[item])-now
		if left<=0.0:
			active.erase(item)
			continue
		rows.append([STIMS[item][3],left/float(STIMS[item][0]),STIMS[item][2]])
	me.hud.set_stims(rows)
	var scent: Array[Node3D] = []
	if on(&"stim_sense"):
		for actor: Node3D in get_tree().get_nodes_in_group("county_actor"):
			if actor.get("health")!=null and actor.health>0 and actor.has_method("investigation_marker") and actor.global_position.distance_squared_to(me.global_position)<34.0*34.0:
				scent.append(actor)
	if scent!=me.hud.scent:
		me.hud.scent = scent
		me.hud.queue_redraw()
	elif not scent.is_empty():
		me.hud.queue_redraw()
