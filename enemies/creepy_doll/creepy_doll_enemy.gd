class_name CreepyDollEnemy
extends Enemy


var has_split := false

@onready var root: Node3D = $Body/root


func _on_dead(from_hit_box: HitBox) -> void:
	if has_split:
		super._on_dead(from_hit_box)
	else:
		_do_split()


func _do_split() -> void:
	Log.debug(self, name, "splitting in half")
	hurt_box.disable()
	hit_box.disable()
	life.reset()
	
	var torso := body._find_body_part(BodyPart.Slot.torso)
	if torso:
		var torso_bp := body.explode_part(torso)
		torso_bp.timeout.connect(_restore_torso.bind(torso, torso_bp))
	else:
		Log.warn(self, name, "no torso found")

	var legs := body._find_body_part(BodyPart.Slot.legs)
	if legs:
		var clone = duplicate(DUPLICATE_USE_INSTANTIATION)
		var legs_bp := body.explode_part(legs)
		legs_bp.timeout.connect(_restore_legs.bind(clone, legs_bp))
	else:
		Log.warn(self, name, "no legs found")

	has_split = true


func _restore_torso(torso: BodyPart, torso_bp: BouncingPart) -> void:
	Log.debug(self, name, "torso is regenerating")
	hurt_box.enable()
	hit_box.enable()
	global_position = torso_bp.global_position
	torso.reparent(root)
	torso.position = Vector3.UP
	torso.rotation = Vector3.ZERO
	torso_bp.queue_free()
	body.parts_changed.emit(torso, torso)


func _restore_legs(clone: CreepyDollEnemy, legs_bp: BouncingPart) -> void:
	Log.debug(self, name, "legs regenerating")
	clone.has_split = true
	Level.add_to_scene(clone, legs_bp.global_position)
	legs_bp.queue_free()
	await get_tree().physics_frame
	Log.debug(self, name, "legs are ready", clone)
	var clone_head = clone.body._find_body_part(BodyPart.Slot.head)
	clone_head.reparent(clone.root)
	clone_head.position = Vector3.UP * 1.5
	for p in clone.root.get_children():
		if p.name != "legs" and p.name != "head":
			clone.root.remove_child(p)
	clone.body.parts_changed.emit(null, clone_head)
	Log.debug(self, name, "legs are done")
