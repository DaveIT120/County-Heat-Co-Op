extends PanelContainer

const ITEMS := ["primary_ammo", "secondary_ammo", "grenade"]
const USAGE := "/give <item> <amount>  ·  /fly <true|false>"
@onready var entry: LineEdit = $Fields/Entry
@onready var hint: Label = $Fields/Hint
@onready var history: Label = $Fields/History
var player
var choices := PackedStringArray()
var selected := 0


func _ready() -> void:
	entry.text_changed.connect(_suggest)
	entry.text_submitted.connect(_submit)


func open_for(local_player) -> void:
	player = local_player
	show()
	entry.grab_focus()
	_fill("/")


func _fill(value: String) -> void:
	entry.text = value
	entry.caret_column = value.length()
	_suggest(value)


func _suggest(value: String) -> void:
	var words := value.to_lower().split(" ", false)
	var prefix := ""
	var candidates := PackedStringArray(["/give", "/fly"])
	if not words.is_empty() and (words.size() > 1 or value.ends_with(" ")):
		prefix = words[0] + " "
		match words[0]:
			"/give": candidates = PackedStringArray(ITEMS)
			"/fly": candidates = PackedStringArray(["true", "false"])
			_: candidates.clear()
	choices.clear()
	for candidate in candidates:
		var completion := prefix + candidate
		if completion.begins_with(value.to_lower()):
			choices.append(completion)
	selected = 0
	_update_hint()


func _update_hint() -> void:
	hint.text = USAGE if choices.is_empty() else "%s    ↑↓ auswählen · Tab ergänzen" % choices[selected]


func handle_key(key: Key) -> bool:
	if choices.is_empty():
		return key == KEY_TAB
	match key:
		KEY_TAB: _fill(choices[selected] + " ")
		KEY_UP, KEY_DOWN:
			selected = posmod(selected + (1 if key == KEY_DOWN else -1), choices.size())
			_update_hint()
		_: return false
	return true


func _submit(value: String) -> void:
	var words := value.strip_edges().to_lower().split(" ", false)
	var result := USAGE
	if words.size() == 2 and words[0] == "/fly" and words[1] in ["true", "false"]:
		player.flying = words[1] == "true"
		player.velocity = Vector3.ZERO
		result = "Flugmodus: " + words[1]
	elif words.size() == 3 and words[0] == "/give":
		if not words[1] in ITEMS:
			result = "Items: " + ", ".join(ITEMS)
		elif not words[2].is_valid_int() or words[2].length() > 7 or words[2].to_int() < 1:
			result = "Menge: positive ganze Zahl (max. 9999999)"
		else:
			var amount := words[2].to_int()
			if words[1] == "grenade":
				player.set_throwables("Granate", mini(2147483647, player.hud.throwables + amount))
			else:
				var slot := 0 if words[1] == "primary_ammo" else 1
				player.set_weapon_slot(slot, player.hud.item_names[slot], player.hud.magazine[slot], mini(2147483647, player.hud.reserve[slot] + amount))
			result = "+%d %s" % [amount, words[1]]
	var lines := history.text.split("\n", false)
	lines.append(value.strip_edges() + "   →   " + result)
	history.text = "\n".join(lines.slice(maxi(0, lines.size() - 3)))
	_fill("/")
