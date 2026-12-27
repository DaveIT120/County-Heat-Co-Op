extends "res://car_trunk.gd"


func accessible(player: Node3D) -> bool:
	return player!=null and player.health>0 and player.car_pose<0.03 and player.global_position.distance_to(get_parent().global_position+Vector3.UP*0.8)<3.4
