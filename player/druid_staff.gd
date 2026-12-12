class_name DruidStaffBodyPart
extends RangedAttackBodyPart

@onready var special_hit_box: HitBox = $"Special HitBox"

func _ready() -> void:
	super._ready()
	special_hit_box.disable()


func start_blast() -> void:
	VFX.shake(VFX.MID, VFX.QUAKE)
	VFX.flash(VFX.SHORT, VFX.FREAK_OUT, VFX.Flash.LIGHT)
	special_hit_box.enable()


func _on_special_start(_dir: Vector3) -> void:
	in_special = true


func _on_special_end(_dir: Vector3) -> void:
	special_hit_box.disable()
	in_special = false
