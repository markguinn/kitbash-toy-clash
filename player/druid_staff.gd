class_name DruidStaffBodyPart
extends RangedAttackBodyPart

@onready var special_hit_box: HitBox = $"Special HitBox"
@onready var special_forecast_particles: CPUParticles3D = $"armature2/Skeleton3D/staff/ProjectileStart/Special ForecastParticles"

func _ready() -> void:
	super._ready()
	special_hit_box.disable()


func start_blast() -> void:
	VFX.shake(VFX.MID, VFX.QUAKE)
	VFX.flash(VFX.SHORT, VFX.FREAK_OUT, VFX.Flash.LIGHT)
	special_hit_box.enable()


func little_tremor(intensity: float = VFX.TREMOR) -> void:
	VFX.shake(VFX.SHORT, intensity * 0.3)
	VFX.flash(VFX.SHORT, intensity, VFX.Flash.BLAND)


func _on_special_start(dir: Vector3) -> void:
	in_special = true
	container.can_move = false
	var cam := CameraManager.get_active_camera()
	var facing_cam := Coords.angle_to_vec3(-Coords.vec3_to_angle(dir) + cam.rotation.y)
	special_forecast_particles.emission_ring_axis = facing_cam


func _on_special_end(_dir: Vector3) -> void:
	special_hit_box.disable()
	in_special = false
	# WARNING: if there are other things that freeze the body in place
	# this may not age well
	container. can_move = true 
