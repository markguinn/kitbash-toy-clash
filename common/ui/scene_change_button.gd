class_name SceneChangeButton
extends Button

########################################################
## A button that switches the current scene when pressed.
## This can go to a stage or a UI scene.
########################################################


## The scene that loads when the button is clicked
@export_file("*.tscn") var target_scene: String

## Should the button grab focus?
@export var is_primary: bool = false

## Passed to the init_with_state method. Scene specific. For stages, this can optionally have a target_portal key which controls where the player starts.
@export var params: Dictionary


func _ready() -> void:
	pressed.connect(_on_pressed)
	if is_primary:
		grab_focus()

func start_transition_animation() -> void:
	print("starting scene change transition anim...")
	if not %titlescreenCamera: print("ERROR: missing %titlescreenCamera")
	if not %titlescreenCameraFinalPosition: print("ERROR: missing %titlescreenCameraFinalPosition")
	if not %startGameSound: print("ERROR: missing %startGameSound")
	if not %aQuarter: print("ERROR: missing %aQuarter")
	%startGameSound.play()
	# tween the camera towards the arcade machine
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(%titlescreenCamera, "global_position", %titlescreenCameraFinalPosition.global_position, 2.0)
	# tween as if we're INSERTING COIN
	var tween2 := create_tween()
	tween2.set_trans(Tween.TRANS_SINE)
	tween2.set_ease(Tween.EASE_IN_OUT)
	tween2.tween_property(%aQuarter, "transform", %aQuarterFinalPosition.transform, 2.0)

func _on_pressed() -> void:
	if target_scene:
		# walk toward the arcade console and instert a coin
		start_transition_animation()
		# wait for two seconds, then switch levels
		await get_tree().create_timer(2.0).timeout
		Game.change_scene(target_scene, params)
	pass
