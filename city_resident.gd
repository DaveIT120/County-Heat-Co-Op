extends CharacterBody3D

const Crew := preload("res://crew_model.gd")
const ACTOR_LAYER := 16
const PALETTE := ["#667a71","#9b5b51","#637d99","#a4895e","#545968","#986f93"]
var body: Node3D
var nameplate: Label3D
var profile: Dictionary
var health := 100
var uniform := false
var armed := false
var idle_time := 0.0
var reaction := 0.0
var knock := Vector3.ZERO
var last_attacker := 0
var strike := 0.0


func build(identity: Dictionary, police := false) -> void:
	profile = identity
	uniform = police
	collision_layer = ACTOR_LAYER
	collision_mask = 1 | ACTOR_LAYER
	add_to_group("county_actor")
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.68
	capsule.radius = 0.28
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.84
	add_child(collider)
	body = Crew.new()
	body.position.y = 0.84
	add_child(body)
	body.build(Color("#354e75" if police else PALETTE[int(identity.seed)%PALETTE.size()]),police)
	nameplate = Label3D.new()
	nameplate.position.y = 1.99
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.font_size = 27
	nameplate.pixel_size = 0.004
	nameplate.visibility_range_end = 9.0
	nameplate.outline_size = 5
	add_child(nameplate)


func occupy_vehicle(inside: bool) -> void:
	visible = not inside
	collision_layer = 0 if inside or health == 0 else ACTOR_LAYER


func suffer(amount: int, from: Vector3, attacker := 0, shove := 1.0) -> bool:
	if health <= 0 or not visible:
		return false
	health = maxi(0,health-amount)
	last_attacker = attacker
	reaction = 0.63
	var direction := global_position - from
	direction.y = 0.0
	knock = direction.normalized() * shove
	if health == 0:
		collision_layer = 0
		nameplate.hide()
	var population := get_parent()
	if population.has_method("publish_actor"):
		population.publish_actor(self)
	return true


func walk_to(destination: Vector3, speed: float, delta: float) -> Vector3:
	var before := global_position
	if health > 0 and visible:
		if reaction > 0.34:
			return Vector3.ZERO
		var target := before.move_toward(destination, speed*delta)
		var motion := target-before
		var hit := move_and_collide(motion)
		if hit and absf(hit.get_normal().y) < 0.7:
			var slide := hit.get_remainder().slide(hit.get_normal())
			var lift := Vector3.UP*0.27
			var space := Transform3D(global_basis,global_position+lift)
			if destination.y >= before.y-0.18 and not test_move(global_transform,lift) and not test_move(space,hit.get_remainder()):
				move_and_collide(lift)
				move_and_collide(hit.get_remainder())
			else:
				move_and_collide(slide)
	return global_position-before


func pose(delta: float, movement: Vector3, activity: String, resting: bool) -> void:
	idle_time += delta
	reaction = maxf(0.0,reaction-delta)
	strike = maxf(0.0,strike-delta)
	if knock.length_squared() > 0.01 and visible:
		move_and_collide(knock*delta)
		knock = knock.move_toward(Vector3.ZERO,delta*8.0)
	if movement.length_squared() > 0.00005:
		var heading := atan2(-movement.x,-movement.z)
		rotation.y = lerp_angle(rotation.y,heading,1.0-exp(-10.0*delta))
	var look := sin(idle_time*0.63)*0.46 if movement.length_squared() < 0.00005 and not armed else 0.0
	look += reaction*0.38
	var local_motion := global_basis.inverse() * movement / maxf(delta,0.001)
	var kit := (1 | preload("res://weapon_catalog.gd").AIM_KIT) if armed and health > 0 else 0
	body.animate(delta,Vector2(local_motion.x,local_motion.z),true,look*0.22,look,0.0,kit,0.0,&"pistol",0.0,-1.0,Vector3(1.0,strike*2.7,0.0))
	var laying := resting or health == 0
	body.rotation.x = lerpf(body.rotation.x,-PI/2.0 if laying else 0.0,1.0-exp(-7.0*delta))
	body.position.y = 0.19 if laying else 0.84
	var caption := "%s\n%s · %s" % [profile.owner,profile.description,activity]
	if nameplate.text != caption:
		nameplate.text = caption
