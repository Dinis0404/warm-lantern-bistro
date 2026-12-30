extends CanvasLayer
## 暖燈雙人小館 HUD（M2：金幣、愛心、手持物品、行動提示、日式菜單小抄）

@export var player1_path: NodePath

var _status_label: Label
var _camera_label: Label
var _held_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0


func _ready() -> void:
	_build_ui()
	EventBus.camera_mode_changed.connect(_on_camera_mode_changed)
	EventBus.order_served.connect(_on_order_served)
	EventBus.save_completed.connect(_on_save_completed)

	if not player1_path.is_empty():
		var p1 := get_node_or_null(player1_path) as PlayerController
		if p1 != null:
			p1.feedback_message.connect(show_toast)
			p1.held_item_changed.connect(_on_held_item_changed)

	_refresh_status()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_label:
			_toast_label.visible = false


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	# 頂部狀態列
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 16)
	vbox.add_child(top_bar)

	_status_label = _make_pill("")
	top_bar.add_child(_status_label)

	_camera_label = _make_pill("視角：俯視縮放 3D（按 V 切換）")
	top_bar.add_child(_camera_label)

	_held_label = _make_pill("P1 手持：空手")
	top_bar.add_child(_held_label)

	# 日式料理小抄（固定顯示在左上，零記憶壓力）
	var recipe_hint := _make_pill("📖 招牌拉麵：碗 + 熟麵 + 醬油高湯 + 叉燒（+溏心蛋加分） | 鮭魚飯糰：碗 + 白飯 + 切鮭魚 + 海苔 | 熱抹茶：抹茶茶台直接沖泡", 13)
	vbox.add_child(recipe_hint)

	# 溫馨提示 Toast
	_toast_label = _make_pill("", 17)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", Color("#c8553d"))
	_toast_label.visible = false
	vbox.add_child(_toast_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# 底部操作提示
	var hint := _make_pill("P1: WASD 散步 / E 或空白鍵 互動 / Q 比心  |  P2: 方向鍵 / Enter 互動  |  V 切換雙視角  |  無倒數・絕不燒焦", 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)


func _make_pill(text: String, font_size: int = 15) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", Color("#4a3f35"))
	lbl.add_theme_color_override("font_outline_color", Color("#fff8f0"))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_font_size_override("font_size", font_size)
	return lbl


func show_toast(msg: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 2.4


func _refresh_status() -> void:
	if _status_label:
		_status_label.text = "Day %d  |  %s  |  🪙 %d  |  💖 %d  |  已招待 %d 位" % [
			GameState.day, GameState.shop_name, GameState.coins, GameState.hearts, GameState.total_served
		]


func _on_held_item_changed(p_idx: int, item: Dictionary) -> void:
	if p_idx == 1 and _held_label:
		_held_label.text = "P1 手持：%s" % CookingSystem.get_item_display_name(item)


func _on_camera_mode_changed(mode_name: String) -> void:
	if _camera_label:
		_camera_label.text = "視角：%s（按 V 切換）" % mode_name


func _on_order_served(_cust_id: String, _recipe_id: String, _prefs: Array, _tips: int) -> void:
	_refresh_status()


func _on_save_completed(_slot_id: String) -> void:
	_refresh_status()
