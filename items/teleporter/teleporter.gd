class_name Teleporter
extends Area3D

const BOUNCE_VELOCITY = 50.0

signal teleport_start(body: Player)
signal teleport_complete(body: Player)

@export var target: Node3D
@export var cooldown_sec := 1.0
@export var is_active := true:
	set(v):
		is_active = v
		_update_active_state()


static var last_activated := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Player and Now.sec > last_activated + cooldown_sec:
		last_activated = Now.sec
		if target:
			teleport_start.emit(body)
			_do_teleport.call_deferred(body, target)
		else:
			# this is goofy but could add some fun
			body.velocity.y = BOUNCE_VELOCITY


func _do_teleport(body: Player, dest: Node3D) -> void:
	body.input_source.is_enabled = false
	
	# TODO: fun sfx
	# TODO: some fun vfx or an animation - this timer is just to ensure other logic 
	# can tolerate a small delay here
	await get_tree().create_timer(0.1).timeout
	
	body.global_position = dest.global_position

	# TODO: fun vfx
	await get_tree().create_timer(0.1).timeout
	
	body.input_source.is_enabled = true
	teleport_complete.emit(body)


func _update_active_state() -> void:
	# TODO: make it obvious if it's active
	pass
