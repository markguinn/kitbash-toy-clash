class_name Switch
extends Area3D

signal triggered
signal rearmed

## does the switch start out in a triggered state? (no triggered signal is sent in this case)
@export var is_triggered := false
## does the switch toggle back to off when stepped a second time?
@export var toggles := false
## if non-zero, the switch will re-arm this many seconds after the player steps off of it
@export var untrigger_after_seconds := 1.0
## where it moves when stepped on
@export var push_vector: Vector3 = Vector3.DOWN * 0.6
## how quickly it animates down
@export var animation_seconds: float = 0.2

@onready var mesh: MeshInstance3D = $MeshInstance3D

var initial_mesh_position: Vector3
var tween: Tween


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	initial_mesh_position = mesh.position
	mesh.position = _get_target_position()


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		if toggles:
			toggle()
		elif not is_triggered:
			trigger()


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		if is_triggered and untrigger_after_seconds > 0.0:
			Log.debug(self, name, "untriggering switch after", untrigger_after_seconds)
			get_tree().create_timer(untrigger_after_seconds).timeout.connect(rearm, CONNECT_ONE_SHOT)


func _get_target_position() -> Vector3:
	if is_triggered:
		return initial_mesh_position + push_vector
	else:
		return initial_mesh_position


func _tween_to_position() -> Tween:
	if tween and tween.is_running():
		tween.stop()
	tween = create_tween()
	tween.tween_property(mesh, "position", _get_target_position(), animation_seconds)
	return tween


func trigger() -> Tween:
	Log.debug(self, "switch activating", name)
	is_triggered = true
	triggered.emit()
	return _tween_to_position()


func rearm() -> Tween:
	Log.debug(self, "switch rearming", name)
	is_triggered = false
	rearmed.emit()
	return _tween_to_position()


func toggle() -> Tween:
	if is_triggered:
		return rearm()
	else:
		return trigger()
