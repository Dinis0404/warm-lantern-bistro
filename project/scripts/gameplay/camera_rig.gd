class_name CameraRig
extends Node3D
## 雙視角切換控制器（M1 核心需求）
## 模式 A（OVERVIEW）：自由右鍵旋轉 + 滾輪縮放 3D 俯視
## 模式 B（FOLLOW）：第三人稱斜後方跟隨本地玩家
## 按 V 鍵隨時平滑切換。

enum Mode { OVERVIEW, FOLLOW }

@export var target_path: NodePath
@export var smooth_speed: float = 7.0

var mode: Mode = Mode.OVERVIEW
var overview_yaw: float = 0.0
var overview_pitch: float = -46.0
var overview_distance: float = 14.5

var follow_yaw: float = 0.0
var follow_pitch: float = -24.0
var follow_distance: float = 5.6

var _dragging: bool = false
var _camera: Camera3D
var _target: Node3D


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.current = true
	add_child(_camera)

	if not target_path.is_empty():
		_target = get_node_or_null(target_path)

	_snap_camera()
	EventBus.camera_mode_changed.emit(get_mode_label())


func get_mode_label() -> String:
	return "俯視縮放 3D" if mode == Mode.OVERVIEW else "第三人稱跟隨"


func toggle_mode() -> void:
	mode = Mode.FOLLOW if mode == Mode.OVERVIEW else Mode.OVERVIEW
	EventBus.camera_mode_changed.emit(get_mode_label())


func set_mode(new_mode: Mode) -> void:
	if mode == new_mode:
		return
	mode = new_mode
	EventBus.camera_mode_changed.emit(get_mode_label())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		toggle_mode()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if mode == Mode.OVERVIEW:
				overview_distance = clampf(overview_distance - 1.1, 7.5, 22.0)
			else:
				follow_distance = clampf(follow_distance - 0.5, 3.2, 8.5)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mode == Mode.OVERVIEW:
				overview_distance = clampf(overview_distance + 1.1, 7.5, 22.0)
			else:
				follow_distance = clampf(follow_distance + 0.5, 3.2, 8.5)

	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if mode == Mode.OVERVIEW:
			overview_yaw -= mm.relative.x * 0.35
			overview_pitch = clampf(overview_pitch - mm.relative.y * 0.25, -72.0, -24.0)
		else:
			follow_yaw -= mm.relative.x * 0.35
			follow_pitch = clampf(follow_pitch - mm.relative.y * 0.2, -45.0, -10.0)


func _process(delta: float) -> void:
	var desired := _compute_desired_transform()
	_camera.global_position = _camera.global_position.lerp(desired.origin, smooth_speed * delta)
	var look_point := _get_focus_point()
	_camera.look_at(look_point, Vector3.UP)


func _snap_camera() -> void:
	var desired := _compute_desired_transform()
	_camera.global_position = desired.origin
	_camera.look_at(_get_focus_point(), Vector3.UP)


func _get_focus_point() -> Vector3:
	if mode == Mode.FOLLOW and _target != null:
		return _target.global_position + Vector3(0.0, 1.0, 0.0)
	return Vector3(0.0, 0.4, 0.0)


func _compute_desired_transform() -> Transform3D:
	var focus := _get_focus_point()
	var yaw_rad := deg_to_rad(overview_yaw if mode == Mode.OVERVIEW else follow_yaw)
	var pitch_rad := deg_to_rad(overview_pitch if mode == Mode.OVERVIEW else follow_pitch)
	var dist := overview_distance if mode == Mode.OVERVIEW else follow_distance

	var offset := Vector3(
		sin(yaw_rad) * cos(pitch_rad) * dist,
		-sin(pitch_rad) * dist,
		cos(yaw_rad) * cos(pitch_rad) * dist
	)
	return Transform3D(Basis.IDENTITY, focus + offset)
