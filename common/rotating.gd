class_name RotatingNode3D
extends Node3D

## If set, the item will rotate around the y axis (degrees / second)
@export var rotate_speed := 0.0


func _process(delta: float) -> void:
	if !is_zero_approx(rotate_speed):
		rotation_degrees.y += rotate_speed * delta
