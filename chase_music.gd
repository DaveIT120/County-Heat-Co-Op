extends Node
## Verfolgungsmusik: Sobald der eigene Spieler Fahndungssterne hat, läuft ein treibendes
## Verfolgungsthema auf dem Bus "Musik" (Lautstärke im Einstellungsmenü). Fällt die Fahndung weg,
## blendet es aus. In Cinematics, in der Bar und während des Bosskampfs auf dem Turm tritt es
## zurück, damit Szenen- und Boss-Klänge Platz haben.
## Musik: „Chase!“ von Ted Kerr (Wolfgang_), CC0, opengameart.org/node/81088 – siehe assets/audio/SOURCES.md.
## Fehlt die Datei, bleibt es still.

const TRACK := "res://assets/audio/music/chase.ogg"
const LOUD := -9.0
const SILENT := -60.0
const FADE_IN := 18.0
const FADE_OUT := 9.0

var world: Node
var player := AudioStreamPlayer.new()
var _level := SILENT


func setup(game_world: Node) -> void:
	world = game_world
	player.bus = &"Musik"
	player.volume_db = SILENT
	if ResourceLoader.exists(TRACK):
		var stream: AudioStream = load(TRACK)
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		player.stream = stream
	add_child(player)


func wanted() -> bool:
	if not world or not bool(world.get("in_game")) or world.crime==null:
		return false
	var peer := multiplayer.get_unique_id()
	var me: Node = world.players.get_node_or_null(str(peer)) if world.get("players") else null
	if not me or int(me.get("health"))<=0:
		return false
	if world.crime.wanted(peer)<=0:
		return false
	var heist: Node = world.get("heist")
	if heist:
		if not heist.cinema.id.is_empty():
			return false
		# Bosskampf auf dem Turm hat eigenen Klang.
		if heist.quest.boss_awake and not heist.quest.boss_down and heist.quest.roof_reached:
			return false
	var bar: Node = world.get("bar")
	if bar and bar.has_method("contains") and bar.contains(me.global_position):
		return false
	return true


func _process(delta: float) -> void:
	if not player.stream:
		return
	var on := wanted()
	var goal := LOUD if on else SILENT
	_level = move_toward(_level,goal,delta*(FADE_IN if on else FADE_OUT))
	player.volume_db = _level
	if on and not player.playing:
		player.play()
	elif not on and player.playing and _level<=SILENT+0.5:
		player.stop()
