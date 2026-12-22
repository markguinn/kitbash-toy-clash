class_name CameraManager
extends Node3D

const DISTANCE_FROM_TARGET = 40.0

@export var check_cadence_sec := 0.0
@export var target_refresh_sec := 1.0
@export var y_rotation := 0.0:
	set(v):
		y_rotation = v
		_update_offset_vector()
@export var x_rotation := -50.0:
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

# (0.597014, 0.000492, 0.68803) 
@export var pix2:Vector3 = Vector3.ZERO
@export var rot2:float = 0.0
var ltp := Vector3.ZERO
func _update_pixel_snapping() -> void:
	var unproj := cam.unproject_position(target_position)
	#var proj: Vector3 = target_position
	#while 
	#var depth := Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(x_rotation))
	var proj := cam.project_position(unproj + Vector2.ONE, 0)#depth.z)
	var proj_r := cam.project_position(unproj + Vector2.RIGHT, 0)# depth.z)
	var proj_d := cam.project_position(unproj + Vector2.DOWN, 0)# depth.z)
	var pix := proj - target_position #+ pix2 / 1000
	var pix_r := proj_r - target_position #+ pix2 / 1000
	var pix_d := proj_d - target_position# + pix2 / 1000
	#pix.y = 0
	var p1 = pix
	var p2 = pix + pix2 / 1000.0
	#pix = pix.rotated(Vector3.RIGHT, deg_to_rad(rot2)) # deg_to_rad(-90 - x_rotation))
	pix = Vector3(
		pix.x,
		0.0,
		(absf(pix.z) + sin(deg_to_rad(90 + x_rotation)) * absf(pix.y)) * 1.04
	)
	pix_d = Vector3(
		pix_d.x,
		0.0,
		(absf(pix_d.z) + sin(deg_to_rad(90 + x_rotation)) * absf(pix_d.y)) * 1.04
	)
	#pix_r = pix_r.rotated(Vector3.RIGHT, deg_to_rad(90 + x_rotation))
	#pix_d = pix_d.rotated(Vector3.RIGHT, deg_to_rad(90 + x_rotation))
	#pix.y=0
	#pix_r.y=0
	#pix_d.y=0
	#pix.z = pix.x
	var snapped_pos := (target_position - pix * 0.5).snapped(pix)
	var snapped_pos_r := (target_position - pix_r * 0.5).snapped(pix_r)
	var snapped_pos_d := (target_position - pix_d * 0.5).snapped(pix_d)
	var diff_r := target_position - snapped_pos_r
	var diff_d := target_position - snapped_pos_d
	var ratio_r := diff_r.length() / pix_r.length()
	var ratio_d := diff_d.length() / pix_d.length()
	var offset := Vector2(ratio_r, ratio_d)
	#if ltp != snapped_pos:
		#Log.info(self, 
			##"tp", target_position, 
			##"\tunproj", unproj,
			##"\tsnapped", snapped_pos, 
			#"\tpix", target_position,
			#"\tsnapped_pos_d", snapped_pos_r,
			#"\tdiff_d", diff_r,
			#"\toffset", offset,
			#)
		#ltp = snapped_pos
	pp_shader_mat.set_shader_parameter("offset", offset)
	cam.global_position = snapped_pos
	texture_rect.position.x = lerpf(0.0, -pixel_size.x, ratio_r)
	texture_rect.position.y = lerpf(0.0, -pixel_size.y, ratio_d)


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
