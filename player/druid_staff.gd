class_name DruidStaffBodyPart
extends RangedAttackBodyPart

func start_blast() -> void:
	VFX.shake(VFX.MID, VFX.QUAKE)
	VFX.flash(VFX.SHORT, VFX.QUAKE, VFX.Flash.LIGHT)
