@tool
class_name PostProcessingMesh
extends MeshInstance3D

@export_enum("off", "unquantized", "rgb", "oklab") var quantization_algorithm: int = 0:
	set(v):
		quantization_algorithm = v % 4
		update_params()

@export var outlines: bool = false:
	set(v):
		outlines = v
		update_params()

@export var active_palette: int = 0:
	set(v):
		if palettes.size() > 0:
			active_palette = v % palettes.size()
			update_params()

@export var palettes: Array[Texture2D] = []:
	set(v):
		palettes = v
		update_params()

@export var pixel_size := Vector2(4.0, 3.0):
	set(v):
		pixel_size = v
		update_params()


func update_params() -> void:
	var sm: ShaderMaterial = mesh.material;
	sm.set_shader_parameter("quantization_algorithm", quantization_algorithm)
	sm.set_shader_parameter("outline", outlines)
	sm.set_shader_parameter("size", pixel_size)
	if active_palette < palettes.size():
		sm.set_shader_parameter("palette_texture", palettes[active_palette])
		sm.set_shader_parameter("palette_size", palettes[active_palette].get_size() / 8.0)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_palette_up"):
		active_palette += 1
	if event.is_action_pressed("switch_palette_down"):
		active_palette -= 1
	if event.is_action_pressed("switch_palette_algo"):
		quantization_algorithm += 1
	if event.is_action_pressed("toggle_outlines"):
		outlines = !outlines


#func _process(_delta: float) -> void:
	#var sm: ShaderMaterial = mesh.material;
	#var cam: CameraManager = get_parent() as CameraManager
	#var unproj := cam.unproject_position(cam.global_position)
	#var proj := cam.project_position(unproj, 0.0)
	#var proj_r := cam.project_position(unproj + Vector2.RIGHT * pixel_size, 0.0)
	#var proj_d := cam.project_position(unproj + Vector2.DOWN * pixel_size, 0.0)
	#var pix_r := proj_r - proj
	#var pix_d := proj_d - proj
	#var snapped_r := (cam.global_position - pix_r / 2.0).snapped(pix_r)
	#var snapped_d := (cam.global_position - pix_d / 2.0).snapped(pix_d)
	#var diff_r := cam.global_position - snapped_r
	#var diff_d := cam.global_position - snapped_d
	#var ratio_r := diff_r.length() / pix_r.length()
	#var ratio_d := diff_d.length() / pix_d.length()
	#var offset := Vector2(ratio_r, ratio_d)
	#if !Engine.is_editor_hint():
		#Log.d_info(self, cam.global_position, snapped_r, pix_r, diff_r, diff_r.length(), pix_r.length(), offset.x)
	#sm.set_shader_parameter("offset", offset)
