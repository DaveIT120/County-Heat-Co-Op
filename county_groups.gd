extends PanelContainer

# Session-only social groups. Mission participation always includes the full session.
var world: Node
var leaders := {}
var invitations := {}
var last_inviter := 0
var rows := VBoxContainer.new()
var open_button := Button.new()


func setup(host: Node) -> void:
	world = host
	name = "Groups"
	host.get_node("Interface").add_child(self)
	hide()
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var margin := MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,20)
	add_child(margin)
	margin.add_child(rows)
	rows.custom_minimum_size.x = 390
	rows.add_theme_constant_override("separation",10)
	host.menu.get_node("Fields").add_child(open_button)
	open_button.text = "Gruppen"
	open_button.pressed.connect(func():
		refresh()
		world._show_panel(self))


func reset() -> void:
	last_inviter = 0
	leaders.clear()
	invitations.clear()
	open_button.text = "Gruppen"


func _name_for(peer: int) -> String:
	var player := world.players.get_node_or_null(str(peer)) as Node
	return str(player.appearance.get("name","Spieler")) if player else "Spieler"


func _button(parent: Control, title: String, action: String, peer := 0) -> void:
	var button := Button.new()
	button.text = title
	parent.add_child(button)
	button.pressed.connect(request.bind(action,peer))


func refresh() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var me := multiplayer.get_unique_id()
	var leader := int(leaders.get(me,0))
	var title := Label.new()
	title.text = "Meine Gruppe" if leader else "Gruppen · Koop"
	title.add_theme_font_size_override("font_size",24)
	rows.add_child(title)
	if invitations.has(me):
		var invite := Label.new()
		invite.text = _name_for(invitations[me])+" lädt dich ein."
		rows.add_child(invite)
		var choices := HBoxContainer.new()
		rows.add_child(choices)
		_button(choices,"Annehmen","accept")
		_button(choices,"Ablehnen","decline")
	for member in world.players.get_children():
		var peer: int = member.get_multiplayer_authority()
		var row := HBoxContainer.new()
		rows.add_child(row)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = _name_for(peer)+(" (du)" if peer==me else "")
		row.add_child(label)
		if peer==leader:
			label.text += "  ·  Leitung"
		elif leaders.has(peer):
			label.text += "  ·  Mitglied" if leaders[peer]==leader else "  ·  Andere Gruppe"
			if leader==me and leaders[peer]==me:
				_button(row,"Entfernen","remove",peer)
		elif invitations.get(peer)==me:
			_button(row,"Zurückziehen","cancel",peer)
		elif peer!=me and leader==me and not invitations.has(peer):
			_button(row,"Einladen","invite",peer)
	if leader:
		_button(rows,"Gruppe verlassen","leave")
	elif not invitations.has(me):
		_button(rows,"Gruppe erstellen","create")
	_button(rows,"Zurück","back")
	reset_size()


func request(action: String, target := 0) -> void:
	if action=="back":
		world.open_lobby()
	elif multiplayer.is_server():
		_apply(1,action,target)
	else:
		_request.rpc_id(1,action,target)


@rpc("any_peer","call_remote","reliable")
func _request(action: String,target: int) -> void:
	if multiplayer.is_server():
		_apply(multiplayer.get_remote_sender_id(),action,target)


func _apply(peer: int,action: String,target: int) -> void:
	if not world.in_game or not world.players.has_node(str(peer)):
		return
	match action:
		"create":
			if not leaders.has(peer) and not invitations.has(peer):
				leaders[peer] = peer
		"invite":
			if leaders.get(peer)==peer and world.players.has_node(str(target)) and not leaders.has(target) and not invitations.has(target):
				invitations[target] = peer
		"accept":
			var leader := int(invitations.get(peer,0))
			if leaders.get(leader)==leader and not leaders.has(peer):
				leaders[peer] = leader
			invitations.erase(peer)
		"decline":
			invitations.erase(peer)
		"cancel":
			if invitations.get(target)==peer:
				invitations.erase(target)
		"remove":
			if leaders.get(peer)==peer and leaders.get(target)==peer and peer!=target:
				leaders.erase(target)
		"leave":
			depart(peer)
			return
		_: return
	sync()


func depart(peer: int) -> void:
	leaders.erase(peer)
	invitations.erase(peer)
	for id in invitations.keys():
		if invitations[id]==peer:
			invitations.erase(id)
	var successor := 0
	for id in leaders.keys():
		if leaders[id]==peer:
			if successor==0:
				successor = id
			leaders[id] = successor
	sync()


func sync() -> void:
	_receive(leaders.duplicate(),invitations.duplicate())
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(leaders,invitations)


@rpc("authority","call_remote","reliable")
func _receive(members: Dictionary,pending: Dictionary) -> void:
	var me := multiplayer.get_unique_id()
	var invited := pending.has(me) and last_inviter!=int(pending[me])
	last_inviter = int(pending.get(me,0))
	leaders = members
	invitations = pending
	open_button.text = "Gruppen · Einladung" if pending.has(me) else "Gruppen"
	if invited:
		var player := world.players.get_node_or_null(str(me)) as Node
		if player:
			player.gear.notice(_name_for(pending[me])+" lädt dich ein · Koop → Gruppen")
	if visible:
		refresh()
