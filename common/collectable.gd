class_name Collectable
extends Area3D

signal collected(player: Player)


## Does it disappear after being collected?
@export var one_shot := true

## This is a common enough case we can just build it into the main script
@export var add_health := 0.0

## If specified, this will go in the player's inventory
@export var inventory_type: Inventory.Type


# which players have already collected this item?
var collected_by: Array[String] = []


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Player and collected_by.find(body.name) < 0:
		collected_by.append(body.name)
		_on_collected(body)
		collected.emit(body)
		# TODO: VFX
		# TODO: SFX
		if one_shot:
			queue_free()


# override this to define behavior if that's helpful
func _on_collected(player: Player) -> void:
	Log.debug(self, name, "collected by", player.name)
	if add_health > 0.0:
		Log.debug(self, "adding heath", add_health)
		player.life.add_health(add_health)
	if inventory_type and inventory_type != Inventory.Type.none:
		Log.debug(self, "adding inventory", inventory_type)
		player.inventory.add(inventory_type)
