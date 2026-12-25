class_name Player extends CharacterBody3D

@export var inventory: Inventory = Inventory.new()
@export var weight_factor := 10.0

var cur_dir := Vector3(0.0, 0.0, 1.0)
var cur_cam := 0
var target_rot: float

var is_attacking := false
var is_special_attacking := false
var is_dashing := false
var is_walking := false
var walk_blend_tween: Tween
var override_blend_tween: Tween

@onready var input_source: InputSource = $PlayerInputSource
@onready var hurt_box: HurtBox = $HurtBox
@onready var life: Life = $Life

## this was an experiment. we'll probably rip it out before release
## if this is set to something besides zero the player's animations
## will lock to that FPS (e.g. 6 or 12 would look like an old pixel art
## game)
@export var fps := 0.0
var advance_delta := 0.0
@export var quantize_pos := false

@onready var body_mesh: Node3D = $Body
@onready var body_root: BodyPartContainer = $Body
@onready var animation_player: AnimationPlayer = $Body/AnimationPlayer
@onready var animation_tree: AnimationTree = $AnimationTree
@onready var visibility_notifier: VisibleOnScreenNotifier3D = $VisibleOnScreenNotifier3D
@onready var collision_shape_3d: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	Log.info(self, "Initializing Player")
	animation_tree.active = true
	animation_tree["parameters/moving/blend_amount"] = 0.0
	animation_tree["parameters/overrides/blend_amount"] = 0.0
	if fps > 0.0:
		animation_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	input_source.attack.connect(_attack)
	input_source.special_attack.connect(_special_attack)
	input_source.dash.connect(_dash)
	Game.enemy_died.connect(_on_enemy_died)


func _tween_walk_blend(val: float) -> void:
	if walk_blend_tween and walk_blend_tween.is_running():
		walk_blend_tween.stop()
	walk_blend_tween = create_tween()
	walk_blend_tween.tween_property(animation_tree, "parameters/moving/blend_amount", val, 0.2)


func _tween_overrides_blend(val: float) -> void:
	if override_blend_tween and override_blend_tween.is_running():
		override_blend_tween.stop()
	override_blend_tween = create_tween()
	override_blend_tween.tween_property(animation_tree, "parameters/overrides/blend_amount", val, 0.1)


func _process(delta: float) -> void:
	if fps > 0.0:
		advance_delta += delta
		if advance_delta >= 1.0 / fps:
			animation_tree.advance(advance_delta)
			advance_delta = 0.0
	if quantize_pos and CameraManager.singleton:
		body_mesh.position = Vector3.ZERO
		body_mesh.global_position = CameraManager.singleton.quantize_position(body_mesh.global_position)


func _physics_process(delta: float) -> void:
	var dir:= input_source.get_move_dir() if not is_dashing else Coords.vec3_to_vec2(cur_dir)
	var prev_y_vel := velocity.y

	if visibility_notifier:
		visibility_notifier.position = Coords.vec2_to_vec3(dir * 5.0, 2.0)
		if !visibility_notifier.is_on_screen():
			dir = Vector2.ZERO

	if dir.length() > 0.0 and body_root.can_move:
		var walk_dir := Coords.vec2_to_vec3(dir)
		var next_rot := Coords.fix_angle(dir.angle())
		if is_dashing:
			velocity = walk_dir * body_root.stats.dash_speed
		else:
			velocity = walk_dir * body_root.stats.move_speed
		if not is_equal_approx(target_rot, next_rot):
			body_root.change_direction.emit(walk_dir)
		target_rot = next_rot
		if not is_walking:
			_tween_walk_blend(1.0)
			body_root.walk_start.emit(walk_dir)
			is_walking = true
	else:
		velocity = Vector3.ZERO
		target_rot = body_mesh.rotation.y
		if is_walking:
			_tween_walk_blend(0.0)
			body_root.walk_end.emit(cur_dir)
			is_walking = false

	if !is_equal_approx(body_mesh.rotation.y, target_rot):
		if body_root.stats.turn_speed > 0.0:
			body_mesh.rotation.y = rotate_toward(body_mesh.rotation.y, target_rot, delta * PI * 2.0 / body_root.stats.turn_speed)
		else:
			body_mesh.rotation.y = target_rot
		cur_dir = Coords.angle_to_vec3(body_mesh.rotation.y)

	velocity.y = prev_y_vel
	if not is_on_floor():
		velocity += get_gravity() * weight_factor * delta

	move_and_slide()


func _attack() -> void:
	if not body_root.can_attack:
		return
	is_attacking = true
	animation_tree.set("parameters/attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	body_root.attack_start.emit(cur_dir)
	await animation_tree.animation_started
	await animation_tree.animation_finished
	body_root.attack_end.emit(cur_dir)
	is_attacking = false


func _special_attack() -> void:
	if not body_root.can_special:
		return
	is_attacking = true
	body_root.special_start.emit(cur_dir)
	animation_tree.set("parameters/special/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	await animation_tree.animation_started
	await animation_tree.animation_finished
	body_root.special_end.emit(cur_dir)
	is_attacking = false


func _dash() -> void:
	if not body_root.can_dash:
		return
	is_dashing = true
	animation_tree.set("parameters/dash/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	body_root.dash_start.emit(cur_dir)
	await animation_tree.animation_started
	await animation_tree.animation_finished
	body_root.dash_end.emit(cur_dir)
	is_dashing = false


func _on_health_drip() -> void:
	life.add_damage(1.0)


func _on_dead(from_hit_box: HitBox) -> void:
	# TODO: remember last hit in case the timer finishes you off?
	if from_hit_box:
		Game.player_died.emit(from_hit_box.host, from_hit_box)
	else:
		Game.player_died.emit(null, null)


func _on_enemy_died(enemy: Enemy, from_hit_box: HitBox) -> void:
	# TODO: check that i killed it
	# TODO: extract this and clean it up
	var roll := randf()
	Log.info(self, "enemy died", enemy, from_hit_box, roll, enemy.loot_dc)
	#if roll > enemy.loot_dc:
		#init_swap(enemy.body)
		#enemy.remove_child(enemy.body)


func init_swap(enemy_body: BodyPartContainer):
	var dlg: SwapPartsDialog = $SwapPartsDialog
	# NOTE: this will reload the mesh from disk
	var src_body: BodyPartContainer = enemy_body.duplicate() as BodyPartContainer
	src_body._find_body_parts(src_body)
	dlg.src_body = src_body
	dlg.dest_parts = body_root.parts
	dlg.src_parts = src_body.parts
	src_body.process_mode = Node.PROCESS_MODE_DISABLED
	dlg.show()
	get_tree().paused = true
