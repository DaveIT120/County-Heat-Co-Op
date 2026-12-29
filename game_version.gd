extends RefCounted
## Versionsnummer des Spiels. Sie steht an einer einzigen Stelle: project.godot → application/config/version (Projekteinstellungen,
## „Anwendung → Konfiguration → Version“), dadurch ist sie auch im exportierten Spiel dabei. Bei jedem Stand, den Mitspieler
## bekommen, hochzählen. Zusammen spielen kann nur, wer dieselbe Version hat.
##
## Aus dem Editor gestartet kommt ein Fingerabdruck der Skripte dazu: Zwei Leute mit derselben Nummer, aber verschiedenem
## Git-Stand, bekämen sonst rätselhafte Fehler statt einer klaren Meldung.

static var _print := ""


static func number() -> String:
	return str(ProjectSettings.get_setting("application/config/version","0"))


## Kurz und ohne Zeilenenden gerechnet, damit Windows und Linux auf denselben Wert kommen. Exportiert: leer.
static func fingerprint() -> String:
	if _print!="" or not OS.has_feature("editor"):
		return _print
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_MD5)
	for folder: String in ["res://","res://heist_central/","res://bar_cast/"]:
		var dir := DirAccess.open(folder)
		if not dir:
			continue
		var files := dir.get_files()
		files.sort()
		for file in files:
			if file.ends_with(".gd"):
				sum.update((file+FileAccess.get_file_as_string(folder+file).replace("\r","")).to_utf8_buffer())
	_print = sum.finish().hex_encode().left(6)
	return _print


static func label() -> String:
	var mark := fingerprint()
	return "Version %s%s" % [number()," · "+mark if mark!="" else ""]


static func card() -> Dictionary:
	return {"version":number(),"print":fingerprint()}


## Leer = passt. Sonst ein Satz, den der andere versteht. Verschiedene Nummern spielen nie zusammen.
static func clash(other: Dictionary) -> String:
	var theirs := str(other.get("version","unbekannt")).left(16)
	if theirs!=number():
		return "Verschiedene Versionen: hier %s, dort %s. Bitte beide auf denselben Stand bringen." % [number(),theirs]
	return ""


## Gleiche Nummer, aber andere Skripte (nur aus dem Editor heraus erkennbar): kein Verbot, aber ein Hinweis.
static func drift(other: Dictionary) -> String:
	var mark := str(other.get("print","")).left(8)
	if mark!="" and fingerprint()!="" and mark!=fingerprint():
		return "Achtung: gleiche Version, aber verschiedene Spieldateien (%s / %s). Am besten beide „git pull“." % [fingerprint(),mark]
	return ""
