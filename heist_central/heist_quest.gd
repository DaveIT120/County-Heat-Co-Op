extends RefCounted

enum Phase { NONE, OFFERED, BOARDING, DRIVING, INFILTRATION, LOUD, DRILLING, BOSS, VAULT_OPEN, ESCAPE, EXTRACTED, DEBRIEF, COMPLETE, FAILED }
const ROUTES := {
	"a":["Die Lieferung","Ladehof","Gefälschte Lieferpapiere"],
	"b":["Der Kanal","Nordgarten","Hydraulischer Gitterschneider"],
	"c":["Der blinde Fleck","Westgalerie","Gitterschneider und Steckleiter"],
	"d":["Die Seilrutsche","Uhrturm","Enterhakenwerfer"],
	"e":["Laut","Haupttor","Glockenschlag"]
}
var phase := Phase.NONE
var owner := 0
var crew := PackedInt32Array()
var votes := {}
## Abfahrtsbereitschaft am Van: Peer -> true. Start, sobald alle Spieler der Sitzung bereit sind.
var ready := {}
var route := ""
var entry_pending := false
var alarm := 0
var drill_parts := PackedStringArray()
var drill_progress := 0.0
var fault := ""
var shaft_reached := false
var boss_hp := 0
var boss_max := 0
var boss_awake := false
var boss_down := false
var roof_reached := false
var key_peer := 0
var key_inserted := false
## Nach dem Schlüssel: Sturm aufs Gelände (Tore offen, SWAT-Wellen, 4 Sterne, Van am Eingang mit den Bohrerteilen).
var assault := false
var work_peer := 0
var work_dropped := false
var work_at := Vector3.ZERO
var layout_day := -1
var difficulty := 1
var repeat_run := false
var ladder_times := {} # Peer -> climb start, negative once inside
var sequence := 0
var scene := ""
var scene_start := 0.0
var scene_ends := 0.0
var disabled_devices := {}
var opened := PackedStringArray()
## Wo die rote Ausweiskarte heute liegt (Index in HeistCentral.CARD_SPOTS), -1 = noch nicht ausgelost.
var card_spot := -1
## Am Boden liegende Crew: Peer -> Zeitpunkt (Weltsekunden), an dem er verblutet.
var downed := {}
## Laufende Wiederbelebungen: Helfer-Peer -> {"target":Peer, "start":Weltsekunden}.
var revive := {}


func active() -> bool:
	return phase>=Phase.INFILTRATION and phase<=Phase.ESCAPE


func vote_winner() -> String:
	var counts := {}
	for peer in crew:
		if votes.has(peer):
			var choice: String = votes[peer]
			counts[choice] = int(counts.get(choice,0))+1
	var most := 0
	var winner := ""
	for choice in ROUTES:
		var count: int = counts.get(choice,0)
		if count>most or (count==most and count>0 and votes.get(owner)==choice):
			most = count
			winner = choice
	return winner


func vault_ready() -> bool:
	return drill_progress>=100.0 and boss_down and key_inserted


func snapshot() -> Dictionary:
	return {
		"phase":phase,"owner":owner,"crew":crew,"votes":votes,"ready":ready,"route":route,"entry_pending":entry_pending,"alarm":alarm,
		"drill_parts":drill_parts,"drill_progress":drill_progress,"fault":fault,"shaft_reached":shaft_reached,
		"boss_hp":boss_hp,"boss_max":boss_max,"boss_awake":boss_awake,"boss_down":boss_down,"roof_reached":roof_reached,
		"key_peer":key_peer,"key_inserted":key_inserted,"assault":assault,"work_peer":work_peer,"work_dropped":work_dropped,
		"work_at":work_at,"layout_day":layout_day,"difficulty":difficulty,"repeat_run":repeat_run,
		"ladder_times":ladder_times,"sequence":sequence,"scene":scene,"scene_start":scene_start,"scene_ends":scene_ends,
		"disabled_devices":disabled_devices,"opened":opened,"card_spot":card_spot,"downed":downed,"revive":revive
	}


func receive(state: Dictionary) -> void:
	for field in state:
		set(field,state[field])
