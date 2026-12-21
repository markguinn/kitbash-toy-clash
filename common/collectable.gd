class_name Collectable
extends Area3D

signal collected(player: Player)

const FLASH_TIME = 0.3

## Does it disappear after being collected?
@export var one_shot := true

## This is a common enough case we can just build it into the main script
@export var add_health := 0.0

## If specified, this will go in the player's inventory
@export var inventory_type: Inventory.Type

@onready var sfx_collect: AudioStreamPlayer3D = $"CollectedSound"

@onready var collected_flash: MeshInstance3D = $CollectedFlash

# which players have already collected this item?
var collected_by: Array[String] = []


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	collected_flash.scale = Vector3.ONE * 0.1


func _on_body_entered(body: Node3D) -> void:
	if body is Player and collected_by.find(body.name) < 0:
		collected_by.append(body.name)
		_on_collected(body)
		collected.emit(body)
		_do_effects_and_free.call_deferred()

func _do_effects_and_free() -> void:
	sfx_collect.play()
	
	collected_flash.show()
	collected_flash.mesh.material.albedo_color = Color(collected_flash.mesh.material.albedo_color, 0.5)
	var target_color = Color(collected_flash.mesh.material.albedo_color, 0.0)
	var flash_tween := create_tween()
	flash_tween.set_ease(Tween.EASE_IN)
	flash_tween.set_trans(Tween.TRANS_CUBIC)
	flash_tween.tween_property(collected_flash, "scale", Vector3.ONE * 10.0, FLASH_TIME)
	flash_tween.parallel().tween_property(collected_flash.mesh.material, "albedo_color", target_color, FLASH_TIME)

	await flash_tween.finished
	#await sfx_collect.finished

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
