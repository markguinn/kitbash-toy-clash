class_name Door
extends Area3D

signal opened
signal closed

## If set, the door only opens with a key and it removes the key from inventory
@export var requires_key := true
## If set, the door only opens when a switch is triggered (can't be used with requires_key)
@export var switch: Switch
## If true, and if a switch is present, the door will close when the switch rearms.
## If false, the door will remain open indefinitely (unless close_after_seconds is set)
@export var close_when_switch_rearms := false
## If true, the door's relationship to keys and switches is inverted
@export var inverted := false
## If non-zero, the door will close again this many seconds after the player moves out of range.
## If zero, the door remains open indefinitely (unless tied to a switch)
@export var close_after_seconds := 0.0
## Does the door start out open?
@export var is_open := false
## How quickly does the door animate open?
@export var animation_seconds := 0.4
## What direction and how far the door opens
@export var open_vector := Vector3.DOWN * 5.0

@onready var locked_label: Label3D = $LockedLabel
@onready var mesh: Node3D = $Mesh
@onready var sfx_open: AudioStreamPlayer3D = $SFX/Open
@onready var sfx_close: AudioStreamPlayer3D = $SFX/Close
@onready var sfx_locked: AudioStreamPlayer3D = $SFX/Locked


var initial_mesh_position: Vector3
var tween: Tween


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	if switch:
		if close_when_switch_rearms:
			if inverted:
				switch.rearmed.connect(open)
				switch.triggered.connect(close)
			else:
				switch.triggered.connect(open)
				switch.rearmed.connect(close)
		else:
			switch.triggered.connect(toggle)
		if requires_key:
			Log.warn(self, get_path().get_concatenated_names(), "has both requires_key and a trigger switch. The former will be ignored.")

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
			sfx_locked.play()


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		if locked_label.visible:
			locked_label.hide()
		if is_open and close_after_seconds > 0.0:
			Log.debug(self, "closing door after", close_after_seconds, name)
			get_tree().create_timer(close_after_seconds).timeout.connect(close, CONNECT_ONE_SHOT)


func _can_open(player: Player) -> bool:
	if switch:
		if inverted:
			return !switch.is_triggered
		else:
			return switch.is_triggered
	if requires_key:
		if inverted:
			return player.inventory.keys == 0 # will we use this? maybe? seems kinda wild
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
	sfx_open.play()
	opened.emit()
	return _tween_to_position()


func close() -> Tween:
	Log.debug(self, "door closing", name)
	is_open = false
	sfx_close.play()
	closed.emit()
	return _tween_to_position()


func toggle() -> Tween:
	if is_open:
		return close()
	else:
		return open()
