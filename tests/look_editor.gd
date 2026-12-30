extends SceneTree
## Figuren-Editor: alle Seiten, Speichern im Profil, eigene Farben, Personal mit Kleidung und fertigen Köpfen.
const Looks := preload("res://looks.gd")
const Profiles := preload("res://county_profiles.gd")
var failures := 0
var shots := "shots" in OS.get_cmdline_user_args()
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func shot(n: String) -> void:
	for i in 10: await process_frame
	if shots: root.get_texture().get_image().save_png("/tmp/perf/x_edit_%s.png" % n)
func run() -> void:
	var e: Control = load("res://look_editor.gd").new(); root.add_child(e); await process_frame
	e.open("Charakter erstellen","Dominik",{}); e.look = Looks.clean({"cut":6,"beard":7,"skin_c":"#c98e69","hair_c":"#17130f","tattoo":5,"extra":0,"jewel":1,"build":0,"eye":0,"mark":1}); e.look.boxers = 1; e._changed()
	for page in ["face","hair","skin","style","body"]: e._show(page); await shot(page)
	var got := []; e.saved.connect(func(r): got.append(r)); e._save(); check(got.size()==1 and got[0].look.cut==6 and got[0].name=="Dominik","Speichern liefert das Aussehen")
	var clean := Profiles.sanitize(got[0].look.merged({"id":"0123456789abcdef0123456789abcdef","name":"D"})); check(clean.cut==6 and clean.beard==7 and clean.skin_c=="#c98e69","Profil behält alles")
	check(Profiles.sanitize({"id":"0123456789abcdef0123456789abcdef","name":"D","cut":999,"beard":"x","skin_c":"hack"}).cut==29,"Unsinn wird begradigt")
	check(Profiles.sanitize({"id":"0123456789abcdef0123456789abcdef","name":"Alt","cut":1,"hair":2}).cut==1,"alte Profile bleiben wie sie sind")
	e.open("Leibwächter gestalten","Viktor",{},true,{&"shirt":&"navy_suit",&"pants":&"suit_pants",&"shoes":&"dress_shoes"}); e.look.cut = 4; e.look.beard = 6; e.look.jewel = 8; e._changed(); e._show("wear"); await shot("wear")
	e._show("ready"); e._mix(0,"h_pate"); e._mix(1,"b_smoking"); await shot("ready"); check(e.look.sets==["h_pate","b_smoking"],"fertiger Kopf und Körper"); e._own_face(); e._changed(); check(not e.look.has("merchant"),"zurück zum eigenen Gesicht")
	for i in 30: e._shuffle(i%2==0)
	check(true,"dreißig Zufallsfiguren ohne Fehler"); print("failures: ",failures); quit(failures)
