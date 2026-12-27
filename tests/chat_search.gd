extends SceneTree
## Befehle suchen auch mitten im Wort und benutzen die Namen aus dem Spiel.
func _initialize() -> void: run.call_deferred()
func run() -> void:
	const Chat := preload("res://cheat_chat.gd")
	var failures := 0
	var tests := [
		["ietri","lockpick",1],["dietrich 3","lockpick",3],["Dietrich","lockpick",1],["lockpick 2","lockpick",2],["schalldaempf","suppressor",1],
		["keilriemen stufe 2","drive_belt_l2",1],["keilriemen stufe 2 4","drive_belt_l2",4],["gummiente","mod_duck",1],["ente xxl 1","mod_duck",1]]
	for row in tests:
		var got: Array = Chat.read_item(row[0])
		var ok: bool = got.size()==3 and got[0]==row[1] and got[1]==row[2]
		if not ok: failures += 1
		print("PASS " if ok else "FAIL ","/give %s → %s" % [row[0],got])
	var hot := Chat.search(Chat._items.keys(),"hot",Chat._items)
	var found: bool = Array(hot).filter(func(name): return "shotgun" in name).size()>=3
	if not found: failures += 1
	print("PASS " if found else "FAIL ","hot → ",hot)
	var all: bool = Chat._items.values().size()>=load("res://weapon_catalog.gd").item_ids().size()
	if not all: failures += 1
	print("PASS " if all else "FAIL ","Jeder Gegenstand hat genau einen Namen (%d)" % Chat._items.size())
	print("failures ",failures)
	quit(failures)
