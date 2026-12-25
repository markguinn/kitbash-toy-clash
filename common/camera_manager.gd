class_name CameraManager
extends Node3D

const DISTANCE_FROM_TARGET = 40.0

@export var check_cadence_sec := 0.0
@export var target_refresh_sec := 1.0
@export var y_rotation := 0.0:
	set(v):
		y_rotation = v
		_update_offset_vector()
@export var x_rotation := -60.0:
	set(v):
		x_rotation = v
		_update_offset_vector()

@export var move_speed := 50.0
@export var zoom_speed := 5.0

@export var min_distance := 40.0
@export var max_distance := 100.0

@export var edge_margin := Vector2(300.0, 150.0)
@export var edge_tolerance := 50.0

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


var pp_shader_mat: ShaderMaterial
var center_point: Vector3
var target_position: Vector3
var target_zoom: float = min_distance
var next_check := 0.0
var next_target_refresh := 0.0
var targets: Array[Node3D]
var offset_vector: Vector3
var cur_zoom_speed := 0.0
var cur_move_speed := 0.0

@onready var texture_rect: TextureRect = $CanvasLayer/TextureRect
@onready var pp_mesh = $SubViewport/Camera3D/PostProcessingMesh
@onready var cam: Camera3D = $SubViewport/Camera3D
@onready var sub_viewport: SubViewport = $SubViewport
#@onready var pp_mesh: PostProcessingMesh = $Camera3D/PostProcessingMesh
#@onready var cam: Camera3D = $Camera3D


static var singleton: CameraManager
static func get_active_camera() -> Camera3D:
	if singleton:
		return singleton.cam
	return null


func _init() -> void:
	singleton = self


func _ready() -> void:
	_update_offset_vector()
	cam.make_current.call_deferred()
	pp_shader_mat = pp_mesh.mesh.material
	update_params()


func _process(delta: float) -> void:
	next_target_refresh -= delta
	if next_target_refresh <= 0.0:
		targets = _find_targets()
		next_target_refresh = target_refresh_sec
		
	next_check -= delta
	if next_check <= 0.0:
		next_check = check_cadence_sec
		center_point = _find_center_point()
		cam.global_position = target_position
		var overrun := _target_overrun()
		if overrun > 1.0:
			target_zoom = min(max_distance, target_zoom + inverse_lerp(0, edge_tolerance, overrun))
		elif overrun < -1.0:
			target_zoom = max(min_distance, target_zoom - inverse_lerp(0, -edge_tolerance, overrun))
		target_position = center_point + offset_vector * DISTANCE_FROM_TARGET
		
	#var pos_diff := global_position.distance_to(target_position)
	#if pos_diff > 0.0:
		#var target_speed = remap(pos_diff, 0.0, 5.0, 0.0, move_speed)
		#cur_move_speed = move_toward(cur_move_speed, target_speed, delta * move_speed * 2.0)
	#else:
		#cur_move_speed = 0.0
	#var zoom_diff := absf(size - target_zoom)
	#if zoom_diff > 0.0:
		#cur_zoom_speed = move_toward(cur_zoom_speed, zoom_speed, delta * zoom_diff * 2.0)
	#else:
		#cur_zoom_speed = 0.0
	#global_position = target_position #global_position.move_toward(target_position, delta * cur_move_speed)

	cam.size = target_zoom # move_toward(size, target_zoom, delta * cur_zoom_speed)
	cam.global_position = target_position
	if !Vector2.ONE.is_equal_approx(_get_active_pixel_size()):
		_update_pixel_snapping()


func update_params() -> void:
	if !pp_shader_mat:
		return
	pp_shader_mat.set_shader_parameter("quantization_algorithm", quantization_algorithm)
	pp_shader_mat.set_shader_parameter("outline", outlines)
	#pp_shader_mat.set_shader_parameter("size", pixel_size)
	pp_shader_mat.set_shader_parameter("size", Vector2.ONE)
	if active_palette < palettes.size():
		pp_shader_mat.set_shader_parameter("palette_texture", palettes[active_palette])
		pp_shader_mat.set_shader_parameter("palette_size", palettes[active_palette].get_size() / 8.0)
	sub_viewport.size = _get_window_size() / _get_active_pixel_size() + Vector2.ONE * 2.0
	texture_rect.offset_left = -pixel_size.x
	texture_rect.offset_right = pixel_size.x
	texture_rect.offset_top = -pixel_size.y
	texture_rect.offset_bottom = pixel_size.y
	Log.info(self, "viewport size", sub_viewport.size, "pix size", _get_active_pixel_size())


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_palette_up"):
		active_palette += 1
	if event.is_action_pressed("switch_palette_down"):
		active_palette -= 1
	if event.is_action_pressed("switch_palette_algo"):
		quantization_algorithm += 1
	if event.is_action_pressed("toggle_outlines"):
		outlines = !outlines
	if event.is_action_pressed("switch_cam"):
		y_rotation = snappedf(wrapf(y_rotation + 15.0, -60.0, 46.0), 15.0)
		Log.info(self, "camera rotation", y_rotation)


func _update_offset_vector() -> void:
	if not cam:
		return
	cam.rotation_degrees = Vector3(x_rotation, y_rotation, 0.0)
	offset_vector = Vector3(0, 0, 1) \
		.rotated(Vector3.RIGHT, deg_to_rad(x_rotation)) \
		.rotated(Vector3.UP, deg_to_rad(y_rotation))

func _get_window_size() -> Vector2:
	# TODO: make this automatic?
	return Vector2(1920, 1080)

func _get_pixelated_size() -> Vector2:
	return sub_viewport.size

func _get_active_pixel_size() -> Vector2:
	return pixel_size if quantization_algorithm > 0 else Vector2.ONE


func quantize_position(p: Vector3) -> Vector3:
	var cam_dist := cam.global_position.distance_to(p)
	# TODO: if this works, we can cache the pixel size
	var screen_space_target := cam.unproject_position(p)
	# then we move one pixel over and down in 2d screen space and reproject back 
	# to 3d world space.
	var reprojected_pixel_offset := cam.project_position(screen_space_target + Vector2.ONE, cam_dist)
	# then we find that same pixel offset as a vector from the origin
	# this gives us a square polygon corresponding to one screen pixel, but
	# still on the same plane as the camera itself
	var reprojected_screen_pixel := reprojected_pixel_offset - p
	# we can then negate the rotation of the camera and we have a clean
	# representation of a screen pixel in x and y of the vector
	var normalized_pixel := reprojected_screen_pixel \
		.rotated(Vector3.UP, -deg_to_rad(y_rotation)) \
		.rotated(Vector3.RIGHT, -deg_to_rad(x_rotation))
	# if we then apply the same negative rotation to the target position
	# of the camera, we get the x/y position of the camera on its own plane
	var normalized_target_pos := p \
		.rotated(Vector3.UP, -deg_to_rad(y_rotation)) \
		.rotated(Vector3.RIGHT, -deg_to_rad(x_rotation))
	# we can then apply snapping within that plane to find the closest
	# render location that's cleanly on a texel boundary
	var normalized_snapped_pos := (normalized_target_pos - normalized_pixel / 2.0).snapped(normalized_pixel)	

	#Log.d_info(self, "qp", p, screen_space_target, cam_dist, reprojected_pixel_offset, reprojected_screen_pixel, normalized_pixel, normalized_target_pos, normalized_snapped_pos)

	# after reapplying the camera's rotation we have the final render location
	return normalized_snapped_pos \
		.rotated(Vector3.RIGHT, deg_to_rad(x_rotation)) \
		.rotated(Vector3.UP, deg_to_rad(y_rotation))


# if we only pixelate, the pixels jump around as the camera moves around
# here, we snap the actual camera position to a point that sits exactly on
# the texel boundary. 
# the camera is rendering to a subviewport, with the the resolution set to 
# match the level of pixelation. this keeps the individual texels stable for
# any rendered point in world space.
# the subviewport is then rendered to a canvaslayer+texturerect, which we then
# move around to get smooth sub-texel scrolling.
func _update_pixel_snapping() -> void:
	# this should always be the exact middle of the subviewport
	var screen_space_target := cam.unproject_position(target_position)
	# then we move one pixel over and down in 2d screen space and reproject back 
	# to 3d world space.
	var reprojected_pixel_offset := cam.project_position(screen_space_target + Vector2.ONE, 0)
	# then we find that same pixel offset as a vector from the origin
	# this gives us a square polygon corresponding to one screen pixel, but
	# still on the same plane as the camera itself
	var reprojected_screen_pixel := reprojected_pixel_offset - target_position
	# we can then negate the rotation of the camera and we have a clean
	# representation of a screen pixel in x and y of the vector
	var normalized_pixel := reprojected_screen_pixel \
		.rotated(Vector3.UP, -deg_to_rad(y_rotation)) \
		.rotated(Vector3.RIGHT, -deg_to_rad(x_rotation))
	# if we then apply the same negative rotation to the target position
	# of the camera, we get the x/y position of the camera on its own plane
	var normalized_target_pos := target_position \
		.rotated(Vector3.UP, -deg_to_rad(y_rotation)) \
		.rotated(Vector3.RIGHT, -deg_to_rad(x_rotation))
	# we can then apply snapping within that plane to find the closest
	# render location that's cleanly on a texel boundary
	var normalized_snapped_pos := (normalized_target_pos - normalized_pixel / 2.0).snapped(normalized_pixel)	

	# after reapplying the camera's rotation we have the final render location
	cam.global_position = normalized_snapped_pos \
		.rotated(Vector3.RIGHT, deg_to_rad(x_rotation)) \
		.rotated(Vector3.UP, deg_to_rad(y_rotation))

	# then we isolate the offset of the ideal target position from the
	# snapped position and apply it to the TextureRect that's scaling and
	# rendering the SubViewport. it has a 1px overflow on all sides so there's
	# no gapping at the edges
	var subtexel_offset := (normalized_target_pos - normalized_snapped_pos) / normalized_pixel
	texture_rect.position.x = lerpf(0.0, -pixel_size.x, subtexel_offset.x)
	texture_rect.position.y = lerpf(0.0, -pixel_size.y, absf(subtexel_offset.y))


func _target_overrun() -> float:
	var center_spos := cam.unproject_position(center_point)
	var min_spos := center_spos
	var max_spos := center_spos
	for t in targets:
		var screen_pos = cam.unproject_position(t.global_position)
		if screen_pos.x < min_spos.x:
			min_spos.x = screen_pos.x
		if screen_pos.x > max_spos.x:
			max_spos.x = screen_pos.x
		if screen_pos.y < min_spos.y:
			min_spos.y = screen_pos.y
		if screen_pos.y > max_spos.y:
			max_spos.y = screen_pos.y
	var vp_size := _get_pixelated_size()
	var edge_margin_px := edge_margin / _get_active_pixel_size()
	var overrun: float = max(
		edge_margin_px.x - min_spos.x,
		edge_margin_px.y - min_spos.y,
		max_spos.x - vp_size.x - edge_margin_px.x,
		max_spos.y - vp_size.y - edge_margin_px.y
	)
	return overrun


func _find_center_point() -> Vector3:
	if targets.is_empty():
		return Vector3.ZERO
	var min_p := targets[0].global_position
	var max_p := targets[0].global_position
	for t in targets:
		var p := t.global_position
		min_p.x = min(min_p.x, p.x)
		min_p.y = min(min_p.y, p.y)
		min_p.z = min(min_p.z, p.z)
		max_p.x = max(max_p.x, p.x)
		max_p.y = max(max_p.y, p.y)
		max_p.z = max(max_p.z, p.z)
	return (min_p + max_p) / 2.0


func _find_targets() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in get_tree().get_nodes_in_group("player"):
		if n is Node3D:
			out.append(n)
	for n in get_tree().get_nodes_in_group("camera_targets"):
		if n is Node3D:
			out.append(n)
	return out
