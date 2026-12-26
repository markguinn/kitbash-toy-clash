class_name BodyPartContainer
extends Node3D

const bouncing_part_scene = preload("res://common/body_parts/bouncing_part.tscn")

const EXPLODING_PART_SPEED = 10.0
const EXPLODING_PART_HEIGHT = 2.0

signal parts_changed(old_part: BodyPart, new_part: BodyPart)

@warning_ignore("unused_signal")
signal attack_start(dir: Vector3)
@warning_ignore("unused_signal")
signal attack_end(dir: Vector3)
@warning_ignore("unused_signal")
signal special_start(dir: Vector3)
@warning_ignore("unused_signal")
signal special_end(dir: Vector3)
@warning_ignore("unused_signal")
signal dash_start(dir: Vector3)
@warning_ignore("unused_signal")
signal dash_end(dir: Vector3)
@warning_ignore("unused_signal")
signal walk_start(dir: Vector3)
@warning_ignore("unused_signal")
signal walk_end(dir: Vector3)
@warning_ignore("unused_signal")
signal change_direction(dir: Vector3)

@export var host: Node3D
@export var primary_collider: CollisionShape3D
@export var animation_player: AnimationPlayer
@export var base_stats: StatBlock

@export var slots: Array[BodyPart.Slot] = [
	BodyPart.Slot.torso,
	BodyPart.Slot.legs,
]

var stats: StatBlock
var parts: Array[BodyPart] = []
var leading_part: BodyPart
var can_move := true
var last_attack_at: int
var last_special_at: int
var last_dash_at: int

var can_attack: bool:
	get():
		return (
			stats.attack_cooldown > 0
			and last_attack_at + stats.attack_cooldown < Now.msec
		)
	set(v):
		last_attack_at = 0 if v else Now.msec + 1000


var can_special: bool:
	get():
		return (
			stats.special_cooldown > 0
			and last_special_at + stats.special_cooldown < Now.msec
		)
	set(v):
		last_special_at = 0 if v else Now.msec + 1000


var can_dash: bool:
	get():
		return (
			stats.dash_cooldown > 0
			and last_dash_at + stats.dash_cooldown < Now.msec
		)
	set(v):
		last_dash_at = 0 if v else Now.msec + 1000


func _ready() -> void:
	if not host:
		host = get_parent()
	if not primary_collider:
		var n = host
		while n and not primary_collider: 
			primary_collider = n.get_node_or_null("CollisionShape3D")
			n = n.get_parent()
	if not animation_player:
		animation_player = host.get_node_or_null("AnimationPlayer")
	if not animation_player:
		animation_player = get_node_or_null("AnimationPlayer")
	if not base_stats:
		base_stats = StatBlock.new()
	parts = []
	_find_body_parts(self)
	_update_leading_part()
	_calc_stats()
	parts_changed.connect(_on_parts_changed)
	attack_start.connect(_on_attack_start)
	special_start.connect(_on_special_start)
	dash_start.connect(_on_dash_start)
	Log.debug(self, host.name, "Body parts", parts.map(func(n): return n.name))


## Returns the primary direction the body is facing
## Naively we just look at the torso for now. This way
## it responds to animations like spinning.
func get_facing_dir() -> Vector3:
	if leading_part:
		return Coords.angle_to_vec3(leading_part.global_rotation.y)
	Log.warn(self, "get_facing_dir: no leading part found")
	return Vector3.ZERO


func get_available_slots() -> Array[BodyPart.Slot]:
	var out: Array[BodyPart.Slot] = slots.duplicate()
	for p in parts:
		out.append_array(p.has_slots)
	return out


func explode() -> void:
	for part in parts:
		explode_part(part)
	# TODO: is there a safer, more reliable way?
	await get_tree().create_timer(1.0).timeout


func explode_part(part: BodyPart) -> BouncingPart:
	var bouncing_part: BouncingPart = bouncing_part_scene.instantiate()
	var dir := Coords.angle_to_vec3(randf() * PI * 2.0, EXPLODING_PART_HEIGHT)
	bouncing_part.tree_entered.connect(
		bouncing_part.apply_impulse.bind(dir * EXPLODING_PART_SPEED),
		CONNECT_ONE_SHOT
	)
	var cur_gpos := part.global_position
	var cur_grot := part.global_rotation
	part.reparent(bouncing_part, false)
	part.position = Vector3.ZERO
	part.rotation = Vector3.ZERO
	Level.add_to_scene(bouncing_part, cur_gpos)
	bouncing_part.global_rotation = cur_grot
	bouncing_part.start_particles()
	return bouncing_part


func _find_body_parts(node: Node) -> void:
	for n in node.get_children():
		if n is BodyPart:
			parts.append(n)
		_find_body_parts(n)


func _update_leading_part() -> void:
	leading_part = _find_body_part(BodyPart.Slot.torso)
	if not leading_part:
		leading_part = _find_body_part(BodyPart.Slot.legs)
	if not leading_part:
		leading_part = _find_body_part(BodyPart.Slot.head)
	Log.debug(self, host.name, "torso part", leading_part)


func _find_body_part(slot: BodyPart.Slot) -> BodyPart:
	var idx := parts.find_custom(func (p: BodyPart): return p.can_occupy_slots.find(slot) >= 0)
	if idx >= 0:
		return parts[idx]
	return null


func _on_attack_start(_dir: Vector3) -> void:
	last_attack_at = Now.msec


func _on_special_start(_dir: Vector3) -> void:
	last_special_at = Now.msec


func _on_dash_start(_dir: Vector3) -> void:
	last_dash_at = Now.msec


func _calc_stats() -> void:
	stats = base_stats.duplicate(true)
	stats.merge(parts)


func _calc_height() -> float:
	# TODO
	return 5.0

func _on_parts_changed(old_part: BodyPart, new_part: BodyPart) -> void:
	var op_name: StringName = old_part.name if old_part else &"none"
	var np_name: StringName = new_part.name if new_part else &"unknown"
	Log.debug(self, host.name, "Parts changed. old", op_name, "new", np_name)
	parts = []
	_find_body_parts(self)
	_update_leading_part()
	_calc_stats()
	Log.debug(self, host.name, "Body parts", parts.map(func(n): return n.name))

	# resize the collision shape if needed
	# TODO: fix this... but maybe we don't actually need to?
	#if primary_collider and primary_collider.shape and primary_collider.shape is CapsuleShape3D:
		#var shape: CapsuleShape3D = primary_collider.shape
		#var new_height: float = _calc_height()
		#if not is_equal_approx(shape.height, new_height):
			#shape.height = stats.min_collider_height
			#Log.debug(self, host.name, "updating collider height", shape.height)
	
