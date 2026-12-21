class_name Teleporter
extends Area3D

const BOUNCE_VELOCITY = 50.0
const EXTRA_FLASH_AMOUNT = 3.0
const BODY_ANIM_TIME = 0.5

signal teleport_start(body: Player)
signal teleport_complete(body: Player)

@export var color: Color = Color("e93f02")
@export var target: Teleporter
@export var cooldown_sec := 1.0
@export var is_active := true

@export var churn_speed := 0.2
@export var pulse_speed := 3.0
@export var pulse_range := 0.2
@export var flash_speed := 2.0
@export var flash_intensity := 0.5
@export_exp_easing() var flash_curve := 8.0

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var particles: CPUParticles3D = $Particles
@onready var sfx_enter: AudioStreamPlayer3D = $SFX/Enter
@onready var sfx_arrive: AudioStreamPlayer3D = $SFX/Arrive

# this lets teleporters that are close not look identical
var randomizer: float = 0.0
var extra_flash: float = 0.0

static var last_activated := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	randomizer = randf_range(-PI, PI)


func _on_body_entered(body: Node3D) -> void:
	if body is Player and is_active and Now.sec > last_activated + cooldown_sec:
		last_activated = Now.sec
		extra_flash = EXTRA_FLASH_AMOUNT
		if target:
			teleport_start.emit(body)
			_do_teleport.call_deferred(body, target)
		else:
			particles.restart()
			sfx_arrive.play()
			VFX.shake(VFX.SHORT, VFX.TREMOR / 2)
			body.velocity.y = BOUNCE_VELOCITY


func _do_teleport(body: Player, dest: Node3D) -> void:
	body.input_source.is_enabled = false
	var start_rot := body.rotation
	var end_rot := start_rot + Vector3(0, PI * 2.0, 0)
	
	sfx_enter.play()
	particles.restart()
	VFX.shake(VFX.SHORT, VFX.TREMOR / 2)
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(body, "scale", Vector3.ONE * 0.1, BODY_ANIM_TIME)
	tween.parallel().tween_property(body, "rotation", end_rot, BODY_ANIM_TIME)
	tween.parallel().tween_property(body, "global_position", global_position, BODY_ANIM_TIME)
	await tween.finished
	
	body.global_position = dest.global_position
	# for some weird reason, it doesn't work to try to animate
	# back from end_rot to start_rot. i suspect it's normalizing
	# the rotation before the animation starts and then the start
	# and end values look the same?
	body.rotation = start_rot
	VFX.flash(VFX.SHORT, VFX.TREMOR, VFX.Flash.LIGHT)
	VFX.shake(VFX.SHORT, VFX.TREMOR / 2)

	target.particles.restart()
	target.extra_flash = EXTRA_FLASH_AMOUNT
	target.sfx_arrive.play()
	tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(body, "scale", Vector3.ONE, BODY_ANIM_TIME)
	tween.parallel().tween_property(body, "rotation", end_rot, BODY_ANIM_TIME)
	await tween.finished
	body.rotation = start_rot
	
	body.input_source.is_enabled = true
	teleport_complete.emit(body)


func _process(delta: float) -> void:
	var material: StandardMaterial3D = mesh_instance.mesh.material
	if is_active:
		var offset := VFX.get_smooth_shake_offset(0.5, churn_speed)
		material.uv1_offset = Vector3(randomizer, -randomizer, 0.0)
		material.uv1_scale.z = 1.0 + randomizer * 0.5
		material.uv1_scale.x = 1.0 + offset.x
		material.uv1_scale.y = 1.0 - offset.y
		var pulse_amount := sin(Now.sec * pulse_speed + randomizer) / 2.0 + 0.5
		var flash_amount := sin(Now.sec * flash_speed + randomizer) / 2.0 + 0.5
		var eased_flash := ease(flash_amount, flash_curve)
		material.emission_energy_multiplier = (eased_flash + extra_flash) * flash_intensity
		material.albedo_color = lerp(color, Color.BLACK, pulse_amount * pulse_range)
		#material.emission_color = Color.BLACK
		#material.emission_energy_multiplier = 0.0
	else:
		material.albedo_color = Color.DIM_GRAY
		material.emission_energy_multiplier = 0.0
	extra_flash = move_toward(extra_flash, 0.0, delta * 3.0)
