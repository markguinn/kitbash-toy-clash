class_name Collectable
extends Area3D

signal collected(player: Player)


## Does it disappear after being collected?
@export var one_shot := true

## This is a common enough case we can just build it into the main script
@export var add_health := 0.0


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
	Log.info(self, name, "collected by", player.name)
	if add_health > 0.0:
		player.life.add_health(add_health)
