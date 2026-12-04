class_name Inventory
extends Resource

enum Type {
	none,
	key
}

@export var keys := 0:
	set(v):
		keys = v
		Log.debug(self, "keys=", v)
		changed.emit()


func add(item_type: Type, qty: int = 1) -> int:
	match item_type:
		Type.key:
			keys += qty
			return keys
	return -1 


func remove(item_type: Type, qty: int = 1) -> int:
	match item_type:
		Type.key:
			keys -= qty
			return keys
	return -1 


func get_count(item_type: Type) -> int:
	match item_type:
		Type.key:
			return keys
	return -1
