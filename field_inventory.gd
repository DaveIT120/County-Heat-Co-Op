extends RefCounted

const WIDTH := 6
const HEIGHT := 4
const CAPACITY := WIDTH * HEIGHT
const Catalog := preload("res://weapon_catalog.gd")

var slots: Array[Dictionary] = []
var width := WIDTH
var height := HEIGHT
var allow_bulky := false
## Waffen in den Plätzen 1 bis 4 haben "belt" im Eintrag: Sie zählen mit, liegen aber nicht im Raster.
## belt_free(item) sagt, ob ein neues Stück gleich dorthin kann (player_gear.gd).
var belt_free: Callable


static func belted(slot: Dictionary) -> bool:
	return slot.get("belt",-1)>=0


## Vom Gürtel zurück ins Raster. false: kein Platz.
func unbelt(slot: Dictionary) -> bool:
	if not belted(slot):
		return true
	var occupied := _occupied()
	var place := Rect2i(slot.cell,slot.size)
	if not _fits(occupied,place):
		place = _find_place(occupied,Catalog.item(slot.item).get("size",Vector2i.ONE))
	if place.size==Vector2i.ZERO:
		return false
	slot.cell = place.position
	slot.size = place.size
	slot.erase("belt")
	return true


func count(item: StringName) -> int:
	var quantity := 0
	for slot in slots:
		if slot.item == item:
			quantity += slot.quantity
	return quantity


## Verbände, Erste Hilfe und Stims liegen gestapelt, egal woher sie stammen.
static func medicine(item: StringName) -> bool:
	return item in [&"bandage",&"first_aid"] or str(item).begins_with("stim_")


## Einzelne Stücke aus älteren Spielständen zusammenlegen.
func stack_medicine() -> void:
	for index in range(slots.size()-1,0,-1):
		var slot := slots[index]
		if not medicine(slot.item) or belted(slot):
			continue
		var most: int = Catalog.item(slot.item).stack
		for earlier in index:
			var other := slots[earlier]
			if other.item==slot.item and not belted(other) and other.get("seller",0)==slot.get("seller",0):
				var moved := mini(int(slot.quantity),maxi(0,most-int(other.quantity)))
				other.quantity += moved
				slot.quantity -= moved
		if slot.quantity<=0:
			slots.remove_at(index)


func used_cells() -> int:
	var used := 0
	for slot in slots:
		if not belted(slot):
			used += slot.size.x * slot.size.y
	return used


func capacity_for(item: StringName, provenance: Variant = null, seller := 0) -> int:
	var spec := Catalog.item(item)
	if spec.is_empty() or (not allow_bulky and Catalog.Valuables.bulky(item)):
		return 0
	var stack: int = spec.stack if Catalog.AMMO.has(item) or item == &"lockpick" or medicine(item) else 1
	if medicine(item):
		provenance = {}
	var space := 0
	for slot in slots:
		if slot.item == item and (provenance==null or (slot.get("provenance",{})==provenance or medicine(item))) and slot.get("seller",0)==seller:
			space += maxi(0, stack - int(slot.quantity))
	if belt_free.is_valid() and belt_free.call(item):
		space += 1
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
	var stack: int = spec.stack if Catalog.AMMO.has(item) or item == &"lockpick" or medicine(item) else 1
	if medicine(item):
		provenance = {}
	var remains := quantity
	for slot in slots:
		if slot.item == item and (slot.get("provenance",{}) == provenance or medicine(item)) and slot.get("seller",0)==seller:
			var placed := mini(remains, maxi(0, stack - int(slot.quantity)))
			slot.quantity += placed
			remains -= placed
	var size: Vector2i = spec.get("size", Vector2i.ONE)
	if remains>0 and belt_free.is_valid() and belt_free.call(item):
		slots.append({"item":item,"quantity":1,"cell":Vector2i(-9,-9),"size":size,"belt":0})
		if not provenance.is_empty():
			slots.back()["provenance"] = provenance.duplicate()
		remains -= 1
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
		if not belted(slot) and Rect2i(slot.cell, slot.size).has_point(cell):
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


## Liegt bei cell ein Stapel derselben Sorte mit Platz?
func merges(index: int, cell: Vector2i) -> bool:
	var other := index_at(cell)
	if index<0 or index>=slots.size() or other<0 or other==index:
		return false
	var item: StringName = slots[index].item
	return slots[other].item==item and (Catalog.AMMO.has(item) or item==&"lockpick" or medicine(item)) and int(slots[other].quantity)<int(Catalog.item(item).stack) \
		and slots[other].get("seller",0)==slots[index].get("seller",0) and (medicine(item) or slots[other].get("provenance",{})==slots[index].get("provenance",{}))


func merge_slot(index: int, cell: Vector2i) -> bool:
	if not merges(index,cell):
		return false
	var onto := slots[index_at(cell)]
	var moved := mini(int(slots[index].quantity),int(Catalog.item(onto.item).stack)-int(onto.quantity))
	onto.quantity += moved
	slots[index].quantity -= moved
	if slots[index].quantity<=0:
		slots.remove_at(index)
	return true


func _occupied(skip := -1) -> Dictionary:
	var occupied := {}
	for index in slots.size():
		if index != skip and not belted(slots[index]):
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
