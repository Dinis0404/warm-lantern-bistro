class_name TutorialSystem
extends Node
## 零壓力互動式新手教學（可隨時跳過或重看，進度自動存於 GameState.extensions）

signal step_changed(visible: bool, title: String, desc: String, step_index: int, total_steps: int)

const STEPS: Array[Dictionary] = [
	{
		"id": "move",
		"title": "第 1 步：在小館裡散步",
		"desc": "使用 W / A / S / D 移動店長，走到任何設備旁會亮起金色光圈！",
	},
	{
		"id": "camera",
		"title": "第 2 步：體驗雙視角切換",
		"desc": "按一下 V 鍵切換「俯視縮放 3D」或「第三人稱跟隨」！（右鍵旋轉・滾輪縮放）",
	},
	{
		"id": "layout",
		"title": "第 3 步：自由裝修動線",
		"desc": "按 B 鍵（或點右上 🛠️ 裝修）試著調整家具位置，再按一次完成！",
	},
	{
		"id": "open",
		"title": "第 4 步：掛出暖簾・開店",
		"desc": "準備好後點右上「🏮 開店」，客人就會慢慢走進小館（零倒數、不生氣）！",
	},
	{
		"id": "serve",
		"title": "第 5 步：完成第一道暖心料理",
		"desc": "按 E 拿碗 → 裝熟麵、醬油高湯、叉燒（或直接用茶台沖熱抹茶）端給客人！",
	},
]

var active: bool = false
var current_index: int = 0
var _moved_distance: float = 0.0
var _last_p1_pos: Vector3 = Vector3.ZERO
var _p1: PlayerController
var _layout_ctrl: GridLayoutController
var _saw_layout_open: bool = false

@export var player1_path: NodePath
@export var layout_controller_path: NodePath


func _ready() -> void:
	if not player1_path.is_empty():
		_p1 = get_node_or_null(player1_path)
		if _p1 != null:
			_last_p1_pos = _p1.global_position
	if not layout_controller_path.is_empty():
		_layout_ctrl = get_node_or_null(layout_controller_path)
		if _layout_ctrl != null:
			_layout_ctrl.layout_mode_changed.connect(_on_layout_mode_changed)

	EventBus.camera_mode_changed.connect(_on_camera_mode_changed)
	EventBus.day_phase_changed.connect(_on_day_phase_changed)
	EventBus.order_served.connect(_on_order_served)

	# 首次遊玩自動啟動柔和教學（存檔已標記完成則不打擾）
	var already_done := bool(GameState.extensions.get("tutorial_done", false))
	if not already_done and GameState.total_served == 0:
		call_deferred("start_tutorial")


func start_tutorial() -> void:
	active = true
	current_index = 0
	_moved_distance = 0.0
	_saw_layout_open = false
	if _p1 != null:
		_last_p1_pos = _p1.global_position
	_emit_current()


func next_step() -> void:
	if not active:
		return
	current_index += 1
	if current_index >= STEPS.size():
		complete_tutorial()
	else:
		_emit_current()


func skip_tutorial() -> void:
	complete_tutorial()


func complete_tutorial() -> void:
	active = false
	GameState.extensions["tutorial_done"] = true
	SaveManager.save_slot()
	step_changed.emit(false, "", "", STEPS.size(), STEPS.size())


func _process(_delta: float) -> void:
	if not active:
		return
	if current_index == 0 and _p1 != null:
		_moved_distance += _p1.global_position.distance_to(_last_p1_pos)
		_last_p1_pos = _p1.global_position
		if _moved_distance >= 2.2:
			next_step()


func _on_camera_mode_changed(_mode_name: String) -> void:
	if active and current_index == 1:
		next_step()


func _on_layout_mode_changed(is_open: bool) -> void:
	if not active or current_index != 2:
		return
	if is_open:
		_saw_layout_open = true
	elif _saw_layout_open:
		next_step()


func _on_day_phase_changed(new_phase: String, _day_num: int) -> void:
	if active and current_index == 3 and new_phase == "OPEN":
		next_step()


func _on_order_served(_cust_id: String, _recipe_id: String, _prefs: Array, _tips: int) -> void:
	if active and current_index == 4:
		complete_tutorial()


func _emit_current() -> void:
	var s: Dictionary = STEPS[current_index]
	step_changed.emit(true, str(s["title"]), str(s["desc"]), current_index + 1, STEPS.size())
