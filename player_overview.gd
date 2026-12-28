extends Control

const Crew := preload("res://crew_model.gd")
const ANCHORS := {
	&"head":Vector2(0.50,0.27), &"torso":Vector2(0.50,0.44),
	&"left_arm":Vector2(0.57,0.50), &"right_arm":Vector2(0.43,0.50),
	&"left_leg":Vector2(0.53,0.69), &"right_leg":Vector2(0.47,0.69),
}
var gear: Node


func _ready() -> void:
	custom_minimum_size = Vector2(307, 315)
	size_flags_horizontal = SIZE_EXPAND_FILL
	var frame := SubViewportContainer.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.stretch = true
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	frame.add_child(view)
	var crew := Crew.new()
	view.add_child(crew)
	crew.build(gear.player.jacket_color,false,"",gear.player.appearance)
	crew.set_outfit(gear.outfit)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35,155,0)
	view.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(15,-153,0)
	fill.light_energy = 0.62
	view.add_child(fill)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.45
	view.add_child(camera)
	camera.position = Vector3(0,0.06,-3.6)
	camera.look_at(Vector3(0,0.06,0))
	camera.make_current()
	var overlay := Control.new()
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.draw.connect(_health_diagram.bind(overlay))


func _process(_delta: float) -> void:
	if get_child_count() == 2:
		get_child(1).queue_redraw()


func _health_diagram(overlay: Control) -> void:
	for index in gear.player.BODY_REGIONS.size():
		var region: StringName = gear.player.BODY_REGIONS.keys()[index]
		var health: int = gear.player.body_health[region]
		var right := region in [&"head",&"left_arm",&"left_leg"]
		var x := size.x-96.0 if right else 5.0
		var y: float = 32.0 if region == &"head" else 68.0+index*36.0
		var anchor: Vector2 = ANCHORS[region]*size
		var start := Vector2(x if right else x+91.0,y+6.0)
		var arrow := start.direction_to(anchor)
		var tint := Color("#6fe09e") if health > 30 else Color("#ff6658")
		overlay.draw_line(start,anchor,Color("#a4b9b7"),1.0,true)
		overlay.draw_colored_polygon(PackedVector2Array([anchor,anchor-arrow*7+arrow.orthogonal()*3,anchor-arrow*7-arrow.orthogonal()*3]),Color("#bec9bf"))
		overlay.draw_rect(Rect2(x,y,91,9),Color("#354645"))
		overlay.draw_rect(Rect2(x,y,91.0*health/100.0,9),tint)
		overlay.draw_string(ThemeDB.fallback_font,Vector2(x,y-4),"%s %s" % [gear.player.BODY_REGIONS[region],"ab" if region==&"left_arm" and gear.player.lost_arm else "gebr." if gear.player.broken.has(region) else str(health)],HORIZONTAL_ALIGNMENT_LEFT,96,11,Color.WHITE)
