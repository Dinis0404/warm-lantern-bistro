extends CanvasLayer
## 暖燈雙人小館 HUD（M5：暖色日式主題美化、日夜、裝修、商店、圖鑑、靈感卡、ENet 雙人聯機、音效開關）

@export var player1_path: NodePath
@export var day_cycle_path: NodePath
@export var layout_controller_path: NodePath
@export var perk_system_path: NodePath
@export var net_adapter_path: NodePath
@export var tutorial_system_path: NodePath

var _day_cycle: DayCycle
var _layout_ctrl: GridLayoutController
var _perk_sys: PerkSystem
var _net: ENetAdapter
var _tutorial: TutorialSystem

var _status_label: Label
var _camera_label: Label
var _held_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

var _btn_day_action: Button
var _btn_layout: Button
var _btn_mute: Button
var _layout_bar: HBoxContainer

var _shop_panel: PanelContainer
var _shop_list: VBoxContainer
var _warehouse_list: VBoxContainer

var _codex_panel: PanelContainer
var _codex_recipes_list: VBoxContainer
var _codex_guests_list: VBoxContainer

var _coop_panel: PanelContainer
var _coop_status_lbl: Label
var _ip_input: LineEdit
var _lan_ip_lbl: Label

var _tutorial_panel: PanelContainer
var _tut_title_lbl: Label
var _tut_desc_lbl: Label
var _tut_step_lbl: Label

var _perk_panel: PanelContainer
var _perk_cards_box: HBoxContainer

var _summary_panel: PanelContainer
var _summary_text: Label


func _ready() -> void:
	if not day_cycle_path.is_empty():
		_day_cycle = get_node_or_null(day_cycle_path)
	if not layout_controller_path.is_empty():
		_layout_ctrl = get_node_or_null(layout_controller_path)
	if not perk_system_path.is_empty():
		_perk_sys = get_node_or_null(perk_system_path)
	if not net_adapter_path.is_empty():
		_net = get_node_or_null(net_adapter_path)
	if not tutorial_system_path.is_empty():
		_tutorial = get_node_or_null(tutorial_system_path)

	_build_ui()

	EventBus.camera_mode_changed.connect(_on_camera_mode_changed)
	EventBus.order_served.connect(_on_order_served)
	EventBus.day_phase_changed.connect(_on_day_phase_changed)
	EventBus.furniture_changed.connect(_on_furniture_changed)
	EventBus.save_completed.connect(_on_save_completed)

	if not player1_path.is_empty():
		var p1 := get_node_or_null(player1_path) as PlayerController
		if p1 != null:
			p1.feedback_message.connect(show_toast)
			p1.held_item_changed.connect(_on_held_item_changed)

	if _day_cycle != null:
		_day_cycle.summary_ready.connect(_on_summary_ready)
	if _layout_ctrl != null:
		_layout_ctrl.layout_mode_changed.connect(_on_layout_mode_changed)
		_layout_ctrl.layout_message.connect(show_toast)
	if _perk_sys != null:
		_perk_sys.perk_choices_ready.connect(_on_perk_choices_ready)
	if _net != null:
		_net.status_message.connect(_on_net_status)
	if _tutorial != null:
		_tutorial.step_changed.connect(_on_tutorial_step_changed)

	_refresh_status()
	_refresh_day_button()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_label:
			_toast_label.visible = false


func _build_cozy_theme() -> Theme:
	var th := Theme.new()

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(1.0, 0.98, 0.94, 0.96)
	panel_sb.border_color = Color("#c99663")
	panel_sb.set_border_width_all(3)
	panel_sb.set_corner_radius_all(18)
	th.set_stylebox("panel", "PanelContainer", panel_sb)

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color("#fff6e8")
	btn_norm.border_color = Color("#d4a373")
	btn_norm.set_border_width_all(2)
	btn_norm.set_corner_radius_all(14)
	btn_norm.content_margin_left = 12
	btn_norm.content_margin_right = 12
	btn_norm.content_margin_top = 6
	btn_norm.content_margin_bottom = 6

	var btn_hover := btn_norm.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color("#ffebd1")
	btn_hover.border_color = Color("#e09f3e")

	var btn_pressed := btn_norm.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color("#f6bd60")

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_pressed)
	th.set_color("font_color", "Button", Color("#4a3f35"))
	th.set_color("font_hover_color", "Button", Color("#3a2e25"))
	th.set_color("font_pressed_color", "Button", Color("#3a2e25"))
	th.set_color("font_color", "Label", Color("#4a3f35"))

	var edit_sb := StyleBoxFlat.new()
	edit_sb.bg_color = Color("#ffffff")
	edit_sb.border_color = Color("#d4a373")
	edit_sb.set_border_width_all(2)
	edit_sb.set_corner_radius_all(10)
	edit_sb.content_margin_left = 10
	edit_sb.content_margin_right = 10
	th.set_stylebox("normal", "LineEdit", edit_sb)
	th.set_color("font_color", "LineEdit", Color("#4a3f35"))

	return th


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.theme = _build_cozy_theme()
	add_child(root_ctrl)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	root_ctrl.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	# 頂部狀態與功能列
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	vbox.add_child(top_bar)

	_status_label = _make_pill("")
	top_bar.add_child(_status_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_spacer)

	_btn_day_action = _make_button("🏮 開店")
	_btn_day_action.pressed.connect(_on_day_action_pressed)
	top_bar.add_child(_btn_day_action)

	_btn_layout = _make_button("🛠️ 裝修 (B)")
	_btn_layout.pressed.connect(func(): if _layout_ctrl: _layout_ctrl.toggle_layout_mode())
	top_bar.add_child(_btn_layout)

	var btn_shop := _make_button("🛒 商店")
	btn_shop.pressed.connect(_toggle_shop_panel)
	top_bar.add_child(btn_shop)

	var btn_codex := _make_button("📖 圖鑑")
	btn_codex.pressed.connect(_toggle_codex_panel)
	top_bar.add_child(btn_codex)

	var btn_coop := _make_button("🤝 雙人聯機")
	btn_coop.pressed.connect(_toggle_coop_panel)
	top_bar.add_child(btn_coop)

	var btn_tut := _make_button("❓ 教學")
	btn_tut.tooltip_text = "重看新手教學"
	btn_tut.pressed.connect(func():
		if _tutorial:
			_tutorial.start_tutorial())
	top_bar.add_child(btn_tut)

	var btn_save := _make_button("💾")
	btn_save.tooltip_text = "立即手動存檔"
	btn_save.pressed.connect(func():
		if SaveManager.save_slot():
			show_toast("已手動備份進度囉！"))
	top_bar.add_child(btn_save)

	_btn_mute = _make_button("🔊")
	_btn_mute.tooltip_text = "切換音效"
	_btn_mute.pressed.connect(func():
		var m := CozyAudio.toggle_mute()
		_btn_mute.text = "🔇" if m else "🔊")
	top_bar.add_child(_btn_mute)

	# 次列：視角 + 手持 + 料理小抄
	var sub_bar := HBoxContainer.new()
	sub_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_bar.add_theme_constant_override("separation", 16)
	vbox.add_child(sub_bar)

	_camera_label = _make_pill("視角：俯視縮放 3D（V 切換）", 13)
	sub_bar.add_child(_camera_label)

	_held_label = _make_pill("P1 手持：空手", 13)
	sub_bar.add_child(_held_label)

	var recipe_hint := _make_pill("📖 拉麵=碗+熟麵+高湯+叉燒(+蛋加分) | 飯糰=碗+白飯+切鮭魚+海苔 | 抹茶=茶台直沖", 12)
	vbox.add_child(recipe_hint)

	# 溫馨提示 Toast
	_toast_label = _make_pill("", 16)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", Color("#c8553d"))
	_toast_label.visible = false
	vbox.add_child(_toast_label)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(mid_spacer)

	# 裝修模式工具列
	_layout_bar = HBoxContainer.new()
	_layout_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_layout_bar.add_theme_constant_override("separation", 10)
	_layout_bar.visible = false
	vbox.add_child(_layout_bar)

	var btn_rot := _make_button("🔄 旋轉 (R)")
	btn_rot.pressed.connect(func(): if _layout_ctrl: _layout_ctrl.rotate_picked())
	_layout_bar.add_child(btn_rot)

	var btn_store := _make_button("📦 收進倉庫 (X)")
	btn_store.pressed.connect(func(): if _layout_ctrl: _layout_ctrl.store_picked_to_warehouse())
	_layout_bar.add_child(btn_store)

	var btn_done := _make_button("✅ 完成裝修")
	btn_done.pressed.connect(func(): if _layout_ctrl: _layout_ctrl.set_layout_mode(false))
	_layout_bar.add_child(btn_done)

	# 底部溫馨操作提示
	var hint := _make_pill("P1: WASD / E互動 / Q比心  |  P2: 方向鍵 / Enter互動 / '/'比心（雙人同時比心觸發合奏加分！） |  V 雙視角  |  B 裝修", 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)

	_build_shop_panel(root_ctrl)
	_build_codex_panel(root_ctrl)
	_build_coop_panel(root_ctrl)
	_build_perk_panel(root_ctrl)
	_build_summary_panel(root_ctrl)
	_build_tutorial_card(root_ctrl)


func _build_shop_panel(parent: Control) -> void:
	_shop_panel = PanelContainer.new()
	_shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	_shop_panel.custom_minimum_size = Vector2(560, 420)
	_shop_panel.visible = false
	parent.add_child(_shop_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 18)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_right", 18)
	m.add_theme_constant_override("margin_bottom", 16)
	_shop_panel.add_child(m)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	m.add_child(root_v)

	var head := HBoxContainer.new()
	root_v.add_child(head)
	var title := Label.new()
	title.text = "🛒 小館商店 & 倉庫"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := _make_button("✕ 關閉")
	close_btn.pressed.connect(func(): _shop_panel.visible = false)
	head.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)

	var wh_hdr := Label.new()
	wh_hdr.text = "📦 倉庫收納（點一下可擺回店裡）"
	content.add_child(wh_hdr)
	_warehouse_list = VBoxContainer.new()
	content.add_child(_warehouse_list)

	var shop_hdr := Label.new()
	shop_hdr.text = "✨ 添購設備與溫馨裝飾"
	content.add_child(shop_hdr)
	_shop_list = VBoxContainer.new()
	content.add_child(_shop_list)


func _build_codex_panel(parent: Control) -> void:
	_codex_panel = PanelContainer.new()
	_codex_panel.set_anchors_preset(Control.PRESET_CENTER)
	_codex_panel.custom_minimum_size = Vector2(580, 420)
	_codex_panel.visible = false
	parent.add_child(_codex_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 18)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_right", 18)
	m.add_theme_constant_override("margin_bottom", 16)
	_codex_panel.add_child(m)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	m.add_child(root_v)

	var head := HBoxContainer.new()
	root_v.add_child(head)
	var title := Label.new()
	title.text = "📖 小館圖鑑（食譜熟練度 & 熟客檔案）"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := _make_button("✕ 關閉")
	close_btn.pressed.connect(func(): _codex_panel.visible = false)
	head.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	var r_hdr := Label.new()
	r_hdr.text = "🍜 食譜熟練度"
	content.add_child(r_hdr)
	_codex_recipes_list = VBoxContainer.new()
	content.add_child(_codex_recipes_list)

	var g_hdr := Label.new()
	g_hdr.text = "🐾 熟客圖鑑"
	content.add_child(g_hdr)
	_codex_guests_list = VBoxContainer.new()
	content.add_child(_codex_guests_list)


func _build_coop_panel(parent: Control) -> void:
	_coop_panel = PanelContainer.new()
	_coop_panel.set_anchors_preset(Control.PRESET_CENTER)
	_coop_panel.custom_minimum_size = Vector2(460, 270)
	_coop_panel.visible = false
	parent.add_child(_coop_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_top", 18)
	m.add_theme_constant_override("margin_right", 22)
	m.add_theme_constant_override("margin_bottom", 18)
	_coop_panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "🤝 雙人聯機小館（ENet 直連）"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := _make_button("✕")
	close_btn.pressed.connect(func(): _coop_panel.visible = false)
	head.add_child(close_btn)

	_coop_status_lbl = Label.new()
	_coop_status_lbl.text = "目前狀態：本機單人／同機雙人模式"
	_coop_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_coop_status_lbl)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 8)
	v.add_child(ip_row)
	_lan_ip_lbl = Label.new()
	_lan_ip_lbl.text = "你的區域網 IP：%s（Port 7777）" % ENetAdapter.get_local_lan_ip()
	_lan_ip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(_lan_ip_lbl)
	var btn_copy := _make_button("複製 IP")
	btn_copy.pressed.connect(func():
		DisplayServer.clipboard_set(ENetAdapter.get_local_lan_ip())
		show_toast("已複製 IP：%s" % ENetAdapter.get_local_lan_ip()))
	ip_row.add_child(btn_copy)

	var tip_lbl := Label.new()
	tip_lbl.text = "提示：同 Wi-Fi 輸入上方 IP 即可直連；遠端好友可搭配 Tailscale / Radmin VPN，完全免架伺服器！"
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.add_theme_font_size_override("font_size", 12)
	v.add_child(tip_lbl)

	var btn_host := _make_button("🏡 建立小館房間（房主・Port 7777）")
	btn_host.pressed.connect(func():
		if _net:
			_net.host_room(7777, 2))
	v.add_child(btn_host)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	v.add_child(join_row)
	_ip_input = LineEdit.new()
	_ip_input.text = "127.0.0.1"
	_ip_input.placeholder_text = "輸入房主 IP（本機雙開用 127.0.0.1）"
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_ip_input)
	var btn_join := _make_button("加入小館")
	btn_join.pressed.connect(func():
		if _net:
			_net.join_room(_ip_input.text.strip_edges(), 7777))
	join_row.add_child(btn_join)

	var btn_leave := _make_button("🚪 離開房間（切回本機）")
	btn_leave.pressed.connect(func():
		if _net:
			_net.leave_room())
	v.add_child(btn_leave)


func _build_perk_panel(parent: Control) -> void:
	_perk_panel = PanelContainer.new()
	_perk_panel.set_anchors_preset(Control.PRESET_CENTER)
	_perk_panel.custom_minimum_size = Vector2(540, 250)
	_perk_panel.visible = false
	parent.add_child(_perk_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_top", 18)
	m.add_theme_constant_override("margin_right", 22)
	m.add_theme_constant_override("margin_bottom", 18)
	_perk_panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)

	var title := Label.new()
	title.text = "✨ 小館靈感時刻！挑一張喜歡的暖心獎勵卡"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	v.add_child(title)

	_perk_cards_box = HBoxContainer.new()
	_perk_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_perk_cards_box.add_theme_constant_override("separation", 14)
	v.add_child(_perk_cards_box)


func _build_summary_panel(parent: Control) -> void:
	_summary_panel = PanelContainer.new()
	_summary_panel.set_anchors_preset(Control.PRESET_CENTER)
	_summary_panel.custom_minimum_size = Vector2(420, 260)
	_summary_panel.visible = false
	parent.add_child(_summary_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_bottom", 20)
	_summary_panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)

	var title := Label.new()
	title.text = "🌙 辛苦了！今日暖心小結算"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	v.add_child(title)

	_summary_text = Label.new()
	_summary_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_summary_text)

	var btn_next := _make_button("☀️ 迎接明天（已自動存檔）")
	btn_next.pressed.connect(_on_next_day_pressed)
	v.add_child(btn_next)


func _build_tutorial_card(parent: Control) -> void:
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tutorial_panel.offset_left = -360
	_tutorial_panel.offset_right = -18
	_tutorial_panel.offset_top = 112
	_tutorial_panel.offset_bottom = 278
	_tutorial_panel.visible = false
	parent.add_child(_tutorial_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_bottom", 12)
	_tutorial_panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	_tut_title_lbl = Label.new()
	_tut_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tut_title_lbl.add_theme_font_size_override("font_size", 15)
	head.add_child(_tut_title_lbl)
	_tut_step_lbl = Label.new()
	_tut_step_lbl.add_theme_font_size_override("font_size", 13)
	head.add_child(_tut_step_lbl)

	_tut_desc_lbl = Label.new()
	_tut_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_desc_lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(_tut_desc_lbl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 8)
	v.add_child(btns)
	var btn_skip := _make_button("略過教學")
	btn_skip.pressed.connect(func():
		if _tutorial:
			_tutorial.skip_tutorial())
	btns.add_child(btn_skip)
	var btn_next := _make_button("下一步 ▶")
	btn_next.pressed.connect(func():
		if _tutorial:
			_tutorial.next_step())
	btns.add_child(btn_next)


func _on_tutorial_step_changed(vis: bool, title: String, desc: String, step_idx: int, total: int) -> void:
	if _tutorial_panel == null:
		return
	_tutorial_panel.visible = vis
	if vis:
		_tut_title_lbl.text = title
		_tut_desc_lbl.text = desc
		_tut_step_lbl.text = "(%d/%d)" % [step_idx, total]


func _close_all_modals() -> void:
	_shop_panel.visible = false
	_codex_panel.visible = false
	_coop_panel.visible = false


func _toggle_shop_panel() -> void:
	var will_open := not _shop_panel.visible
	_close_all_modals()
	_shop_panel.visible = will_open
	if will_open:
		_refresh_shop_panel()


func _toggle_codex_panel() -> void:
	var will_open := not _codex_panel.visible
	_close_all_modals()
	_codex_panel.visible = will_open
	if will_open:
		_refresh_codex_panel()


func _toggle_coop_panel() -> void:
	var will_open := not _coop_panel.visible
	_close_all_modals()
	_coop_panel.visible = will_open


func _refresh_codex_panel() -> void:
	for c in _codex_recipes_list.get_children():
		c.queue_free()
	for c in _codex_guests_list.get_children():
		c.queue_free()

	for rid in DataRegistry.recipes.keys():
		var rec: Dictionary = DataRegistry.recipes[rid]
		var unlocked := GameState.unlocked_recipes.has(str(rid))
		var cnt := int(GameState.recipe_mastery.get(str(rid), 0))
		var stars := "★★★" if cnt >= 10 else ("★★☆" if cnt >= 5 else ("★☆☆" if cnt >= 1 else "☆☆☆"))
		var lbl := Label.new()
		lbl.text = "%s  |  %s  |  已製作 %d 次  (%s)" % [
			str(rec.get("name", rid)),
			"已解鎖" if unlocked else "🔒 透過靈感卡解鎖",
			cnt,
			stars,
		]
		_codex_recipes_list.add_child(lbl)

	for reg in DataRegistry.customers.get("regulars", []):
		var gid := str(reg.get("id", ""))
		var visits := int(GameState.guests_met.get(gid, 0))
		var fav_rec := DataRegistry.get_recipe(str(reg.get("favorite_recipe", "")))
		var lbl := Label.new()
		lbl.text = "%s（來訪 %d 次）— 最愛：%s｜%s" % [
			str(reg.get("name", gid)),
			visits,
			str(fav_rec.get("name", "")),
			str(reg.get("bio", "")),
		]
		_codex_guests_list.add_child(lbl)


func _refresh_shop_panel() -> void:
	for c in _warehouse_list.get_children():
		c.queue_free()
	for c in _shop_list.get_children():
		c.queue_free()

	var wh: Array = GameState.layout.get("warehouse", [])
	if wh.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "（倉庫目前是空的，裝修模式下按 X 可收納家具）"
		_warehouse_list.add_child(empty_lbl)
	else:
		for st_type in wh:
			var def := DataRegistry.get_station(str(st_type))
			var row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.text = str(def.get("name", st_type))
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var btn := _make_button("擺放到店裡")
			btn.pressed.connect(func():
				_shop_panel.visible = false
				if _layout_ctrl:
					_layout_ctrl.start_place_from_warehouse(str(st_type))
			)
			row.add_child(lbl)
			row.add_child(btn)
			_warehouse_list.add_child(row)

	for st_id in DataRegistry.stations.keys():
		var def: Dictionary = DataRegistry.stations[st_id]
		var price := int(def.get("price", 80))
		var cozy := int(def.get("cozy_bonus", 0))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s  （溫馨小費 +%d）" % [str(def.get("name", st_id)), cozy * 5]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn := _make_button("🪙 %d 購買" % price)
		btn.disabled = GameState.coins < price
		btn.pressed.connect(func():
			if _layout_ctrl and _layout_ctrl.buy_station(str(st_id)):
				_refresh_status()
				_refresh_shop_panel()
		)
		row.add_child(lbl)
		row.add_child(btn)
		_shop_list.add_child(row)


func _on_perk_choices_ready(choices: Array) -> void:
	for c in _perk_cards_box.get_children():
		c.queue_free()
	for perk in choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(230, 140)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = "%s\n\n%s" % [str(perk.get("title", "")), str(perk.get("desc", ""))]
		btn.pressed.connect(func():
			_perk_panel.visible = false
			if _perk_sys != null:
				show_toast(_perk_sys.apply_perk(perk))
				_refresh_status()
		)
		_perk_cards_box.add_child(btn)
	_perk_panel.visible = true


func _on_net_status(msg: String) -> void:
	if _coop_status_lbl:
		_coop_status_lbl.text = msg
	show_toast(msg)
	_refresh_status()


func _on_day_action_pressed() -> void:
	if _day_cycle == null:
		return
	if GameState.day_phase == "PREP":
		if _layout_ctrl and _layout_ctrl.is_active:
			_layout_ctrl.set_layout_mode(false)
		_day_cycle.start_business()
		show_toast("暖簾掛出囉！開始悠閒營業～")
	elif GameState.day_phase == "OPEN":
		_day_cycle.request_close_business()
		show_toast("準備打烊～等場上客人開心吃完就結算囉！")


func _on_next_day_pressed() -> void:
	_summary_panel.visible = false
	if _day_cycle != null:
		_day_cycle.start_next_day()
		show_toast("早安！Day %d 開始，可以先整理動線再開店喔～" % GameState.day)


func _on_summary_ready(report: Dictionary) -> void:
	_summary_text.text = "Day %d 圓滿結束！\n\n今日招待：%d 位客人\n今日收入：🪙 %d\n今日愛心：💖 %d\n\n累計金幣：🪙 %d  |  累計愛心：💖 %d" % [
		report.get("day", 1),
		report.get("today_served", 0),
		report.get("today_coins", 0),
		report.get("today_hearts", 0),
		report.get("total_coins", 0),
		report.get("total_hearts", 0),
	]
	_summary_panel.visible = true


func _refresh_day_button() -> void:
	if _btn_day_action == null:
		return
	match GameState.day_phase:
		"PREP":
			_btn_day_action.text = "🏮 開店"
			_btn_day_action.disabled = false
		"OPEN":
			_btn_day_action.text = "🌙 打烊"
			_btn_day_action.disabled = false
		"CLOSING":
			_btn_day_action.text = "☕ 收尾中..."
			_btn_day_action.disabled = true
		_:
			_btn_day_action.text = "✨ 結算"
			_btn_day_action.disabled = true


func _make_pill(text: String, font_size: int = 15) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", Color("#4a3f35"))
	lbl.add_theme_color_override("font_outline_color", Color("#fff8f0"))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_font_size_override("font_size", font_size)
	return lbl


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	return b


func show_toast(msg: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 2.8


func _refresh_status() -> void:
	if _status_label:
		var phase_txt := "☀️ 備貨" if GameState.day_phase == "PREP" else \
			"🏮 營業" if GameState.day_phase == "OPEN" else \
			"🌙 收尾" if GameState.day_phase == "CLOSING" else "✨ 結算"
		_status_label.text = "Day %d [%s] | 🪙 %d | 💖 %d | 小費 +%d" % [
			GameState.day, phase_txt, GameState.coins, GameState.hearts, GameState.get_cozy_tip_bonus()
		]


func _on_layout_mode_changed(active: bool) -> void:
	if _layout_bar:
		_layout_bar.visible = active
	if _btn_layout:
		_btn_layout.text = "✅ 完成 (B)" if active else "🛠️ 裝修 (B)"


func _on_held_item_changed(p_idx: int, item: Dictionary) -> void:
	if p_idx == 1 and _held_label:
		_held_label.text = "P1 手持：%s" % CookingSystem.get_item_display_name(item)


func _on_camera_mode_changed(mode_name: String) -> void:
	if _camera_label:
		_camera_label.text = "視角：%s（V 切換）" % mode_name


func _on_day_phase_changed(_new_phase: String, _day_num: int) -> void:
	_refresh_status()
	_refresh_day_button()


func _on_order_served(_cust_id: String, _recipe_id: String, _prefs: Array, _tips: int) -> void:
	_refresh_status()


func _on_furniture_changed(_action: String, _station_data: Dictionary) -> void:
	_refresh_status()


func _on_save_completed(_slot_id: String) -> void:
	_refresh_status()
