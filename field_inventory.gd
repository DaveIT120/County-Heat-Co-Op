extends RefCounted

const CAPACITY := 6
const ITEMS := {
	&"pistol": {"name": "County Pistol", "stack": 1},
	&"rounds": {"name": "Pistol ammunition", "stack": 24},
	&"dot": {"name": "Reflex sight", "stack": 1},
	&"extended": {"name": "Extended magazine", "stack": 1},
	&"brake": {"name": "Compensator", "stack": 1},
	&"grenade": {"name": "Grenade", "stack": 3},
}

# Each occupied row consumes one space, including an equipped firearm.
var slots: Array[Dictionary] = []


func count(item: StringName) -> int:
	var quantity := 0
	for slot in slots:
		if slot.item == item:
			quantity += slot.quantity
	return quantity


func capacity_for(item: StringName) -> int:
	if not ITEMS.has(item):
		return 0
	var stack: int = ITEMS[item].stack
	var space := (CAPACITY - slots.size()) * stack
	for slot in slots:
		if slot.item == item:
			space += stack - slot.quantity
	return space


func add(item: StringName, quantity: int) -> int:
	var accepted := clampi(quantity, 0, capacity_for(item))
	if accepted == 0:
		return 0
	var stack: int = ITEMS[item].stack
	var remains := accepted
	for slot in slots:
		if slot.item == item:
			var placed := mini(remains, stack - int(slot.quantity))
			slot.quantity += placed
			remains -= placed
	while remains > 0:
		var placed := mini(stack, remains)
		slots.append({"item": item, "quantity": placed})
		remains -= placed
	return accepted


func remove(item: StringName, quantity: int) -> int:
	var remains := maxi(quantity, 0)
	for index in range(slots.size() - 1, -1, -1):
		if remains == 0:
			break
		var slot := slots[index]
		if slot.item == item:
			var taken := mini(remains, int(slot.quantity))
			slot.quantity -= taken
			remains -= taken
			if slot.quantity == 0:
				slots.remove_at(index)
	return maxi(quantity, 0) - remains
