extends RefCounted

const WIDTH := 6
const HEIGHT := 4
const CAPACITY := WIDTH * HEIGHT
const Catalog := preload("res://weapon_catalog.gd")

var slots: Array[Dictionary] = []
var width := WIDTH
var height := HEIGHT
var allow_bulky := false


func count(item: StringName) -> int:
	var quantity := 0
	for slot in slots:
		if slot.item == item:
			quantity += slot.quantity
	return quantity


func used_cells() -> int:
	var used := 0
	for slot in slots:
		used += slot.size.x * slot.size.y
	return used


func capacity_for(item: StringName, provenance: Variant = null, seller := 0) -> int:
	var spec := Catalog.item(item)
	if spec.is_empty() or (not allow_bulky and Catalog.Valuables.bulky(item)):
		return 0
	var stack: int = spec.stack if Catalog.AMMO.has(item) or item == &"lockpick" else 1
	var space := 0
	for slot in slots:
		if slot.item == item and (provenance==null or slot.get("provenance",{})==provenance) and slot.get("seller",0)==seller:
			space += maxi(0, stack - int(slot.quantity))
	var occupied := _occupied()
	var size: Vector2i = spec.get("size", Vector2i.ONE)
	while true:
		var placement := _find_place(occupied, size)
		if placement.size == Vector2i.ZERO:
			return space
		_mark(occupied, placement)
		space += stack
	return space


func add(item: StringName, quantity: int, provenance := {}, seller := 0) -> int:
	var spec := Catalog.item(item)
	if spec.is_empty() or quantity <= 0 or (not allow_bulky and Catalog.Valuables.bulky(item)):
		return 0
	var stack: int = spec.stack if Catalog.AMMO.has(item) or item == &"lockpick" else 1
	var remains := quantity
	for slot in slots:
		if slot.item == item and slot.get("provenance",{}) == provenance and slot.get("seller",0)==seller:
			var placed := mini(remains, maxi(0, stack - int(slot.quantity)))
			slot.quantity += placed
			remains -= placed
	var size: Vector2i = spec.get("size", Vector2i.ONE)
	var occupied := _occupied()
	while remains > 0:
		var placement := _find_place(occupied, size)
		if placement.size == Vector2i.ZERO:
			break
		var placed := mini(stack, remains)
		slots.append({"item": item, "quantity": placed, "cell": placement.position, "size": placement.size})
		if not provenance.is_empty():
			slots.back()["provenance"] = provenance.duplicate()
		if seller>0:
			slots.back()["seller"] = seller
		_mark(occupied, placement)
		remains -= placed
	return quantity - remains


func remove(item: StringName, quantity: int) -> int:
	var remains := maxi(quantity, 0)
	for index in range(slots.size() - 1, -1, -1):
		if remains == 0:
			break
		if slots[index].item == item:
			remains -= remove_from_slot(index, remains)
	return maxi(quantity, 0) - remains


func remove_from_slot(index: int, quantity: int) -> int:
	if index < 0 or index >= slots.size():
		return 0
	var slot := slots[index]
	var taken := clampi(quantity, 0, slot.quantity)
	slot.quantity -= taken
	if slot.quantity == 0:
		slots.remove_at(index)
	return taken


func index_at(cell: Vector2i) -> int:
	for index in slots.size():
		var slot := slots[index]
		if Rect2i(slot.cell, slot.size).has_point(cell):
			return index
	return -1


func can_place(index: int, cell: Vector2i, rotate_item: bool) -> bool:
	if index < 0 or index >= slots.size():
		return false
	var size: Vector2i = slots[index].size
	if rotate_item:
		size = Vector2i(size.y, size.x)
	return _fits(_occupied(index), Rect2i(cell, size))


func move_slot(index: int, cell: Vector2i, rotate_item := false) -> bool:
	if not can_place(index, cell, rotate_item):
		return false
	var slot := slots[index]
	slot.cell = cell
	if rotate_item:
		slot.size = Vector2i(slot.size.y, slot.size.x)
	return true


func _occupied(skip := -1) -> Dictionary:
	var occupied := {}
	for index in slots.size():
		if index != skip:
			_mark(occupied, Rect2i(slots[index].cell, slots[index].size))
	return occupied


func _find_place(occupied: Dictionary, size: Vector2i) -> Rect2i:
	var orientations := [size]
	if size.x != size.y:
		orientations.append(Vector2i(size.y, size.x))
	for footprint in orientations:
		for row in height:
			for column in width:
				var placement := Rect2i(Vector2i(column, row), footprint)
				if _fits(occupied, placement):
					return placement
	return Rect2i()


func _fits(occupied: Dictionary, placement: Rect2i) -> bool:
	if not Rect2i(0, 0, width, height).encloses(placement):
		return false
	for row in range(placement.position.y, placement.end.y):
		for column in range(placement.position.x, placement.end.x):
			if occupied.has(Vector2i(column, row)):
				return false
	return true


func _mark(occupied: Dictionary, placement: Rect2i) -> void:
	for row in range(placement.position.y, placement.end.y):
		for column in range(placement.position.x, placement.end.x):
			occupied[Vector2i(column, row)] = true
