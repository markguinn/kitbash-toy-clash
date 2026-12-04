class_name Door
extends Area3D

signal opened
signal closed

@export var requires_key: bool = true
@export var open_vector: Vector3 = Vector3.DOWN * 5.0
@export var is_open: bool = false
@export var animation_seconds: float = 1.0
@export var close_after_seconds: float = 0.0

# TODO: open with a switch

@onready var locked_label: Label3D = $LockedLabel
@onready var mesh: Node3D = $Mesh

var initial_mesh_position: Vector3
var tween: Tween


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	locked_label.hide()
	initial_mesh_position = mesh.position
	mesh.position = _get_target_position()


func _on_body_entered(body: Node3D) -> void:
	if body is Player and not is_open:
		if _can_open(body):
			open()
			if requires_key:
				body.inventory.remove(Inventory.Type.key)
		else:
			locked_label.show()


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		if locked_label.visible:
			locked_label.hide()
		if is_open and close_after_seconds > 0.0:
			Log.debug(self, "closing door after", close_after_seconds, name)
			get_tree().create_timer(close_after_seconds).timeout.connect(close, CONNECT_ONE_SHOT)


func _can_open(player: Player) -> bool:
	if requires_key:
		return player.inventory.keys > 0
	return true


func _get_target_position() -> Vector3:
	if is_open:
		return initial_mesh_position + open_vector
	else:
		return initial_mesh_position


func _tween_to_position() -> Tween:
	if tween and tween.is_running():
		tween.stop()
	tween = create_tween()
	tween.tween_property(mesh, "position", _get_target_position(), animation_seconds)
	return tween


func open() -> Tween:
	Log.debug(self, "door opening", name)
	is_open = true
	opened.emit()
	return _tween_to_position()


func close() -> Tween:
	Log.debug(self, "door closing", name)
	is_open = false
	closed.emit()
	return _tween_to_position()


func toggle() -> Tween:
	if is_open:
		return close()
	else:
		return open()
