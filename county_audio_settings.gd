extends RefCounted

const FILE := "user://county_audio.cfg"
const BUSES := {"Master":"Gesamtlautstärke","Effects":"Spieleffekte","Musik":"Musik","Sirens":"Sirenen","Stimmen":"Stimmen"}


static func setup(fields: VBoxContainer) -> void:
	var saved := ConfigFile.new()
	saved.load(FILE)
	for id in BUSES:
		if AudioServer.get_bus_index(id)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,id)
		var title := Label.new()
		fields.add_child(title)
		fields.move_child(title,fields.get_child_count()-2)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.custom_minimum_size = Vector2(220,18)
		fields.add_child(slider)
		fields.move_child(slider,fields.get_child_count()-2)
		slider.value_changed.connect(func(value): _apply(id,value,title,saved,true))
		slider.set_value_no_signal(clampf(float(saved.get_value("audio",id,100.0)),0,100))
		_apply(id,slider.value,title,saved,false)


static func _apply(id: String, value: float, title: Label, saved: ConfigFile, persist: bool) -> void:
	var index := AudioServer.get_bus_index(id)
	AudioServer.set_bus_mute(index,value<=0.0)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(value/100.0,0.0001)))
	title.text = "%s · %d %%" % [BUSES[id],value]
	if persist:
		saved.set_value("audio",id,value)
		saved.save(FILE)
