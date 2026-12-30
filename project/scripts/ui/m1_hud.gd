extends CanvasLayer
## M1 溫馨資訊列（顯示天數、金幣、目前視角、JSON 載入狀態與快捷鍵）

var _status_label: Label
var _camera_label: Label
var _data_label: Label


func _ready() -> void:
	_build_ui()
	EventBus.camera_mode_changed.connect(_on_camera_mode_changed)
	EventBus.save_completed.connect(_on_save_completed)
	_refresh_summary()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var vbox := VBoxContainer.new()
	margin.add_child(vbox)

	# 頂部狀態列
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	vbox.add_child(top_bar)

	_status_label = _make_pill("Day %d  |  %s  |  金幣 %d  |  愛心 %d" % [
		GameState.day, GameState.shop_name, GameState.coins, GameState.hearts
	])
	top_bar.add_child(_status_label)

	_camera_label = _make_pill("視角：俯視縮放 3D（按 V 切換）")
	top_bar.add_child(_camera_label)

	_data_label = _make_pill("JSON 資料載入中...")
	top_bar.add_child(_data_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# 底部操作提示
	var hint := _make_pill("P1: WASD 散步 / Q 比心  |  P2: 方向鍵散步  |  V 切換雙視角  |  右鍵旋轉・滾輪縮放")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)


func _make_pill(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", Color("#4a3f35"))
	lbl.add_theme_color_override("font_outline_color", Color("#fff8f0"))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_font_size_override("font_size", 16)
	return lbl


func _refresh_summary() -> void:
	var s := DataRegistry.get_summary()
	_data_label.text = "JSON 已載入：食譜 %d / 設備 %d / 靈感卡 %d / 熟客 %d" % [
		s.get("recipes", 0), s.get("stations", 0), s.get("perks", 0), s.get("regulars", 0)
	]


func _on_camera_mode_changed(mode_name: String) -> void:
	if _camera_label:
		_camera_label.text = "視角：%s（按 V 切換）" % mode_name


func _on_save_completed(slot_id: String) -> void:
	if _status_label:
		_status_label.text = "Day %d  |  %s  |  金幣 %d  |  已自動存檔 (%s)" % [
			GameState.day, GameState.shop_name, GameState.coins, slot_id
		]
