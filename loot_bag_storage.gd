extends "res://car_trunk.gd"

func accessible(player: Node3D) -> bool:
	var bag = get_parent()
	return bag.holder==0 and bag.vehicle_path.is_empty() and bag.nearby(player)
