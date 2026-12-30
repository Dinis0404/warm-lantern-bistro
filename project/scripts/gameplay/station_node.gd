class_name StationNode
extends StaticBody3D
## 互動式料理與家具節點（M4 視覺升級：精緻多層次日式模型＋簡潔靠近才顯示的標牌）

enum CookState { EMPTY, PROCESSING, READY_WARM }

var uid: String = ""
var station_type: String = "counter"
var gx: int = 0
var gz: int = 0
var rot_index: int = 0

var item: Dictionary = {}
var cook_state: CookState = CookState.EMPTY
var progress: float = 0.0
var max_progress: float = 0.0
var seated_customer: Node3D = null

var _item_slot: Node3D
var _item_visual: Node3D
var _status_label: Label3D
var _highlight_ring: MeshInstance3D
var _is_highlighted: bool = false


func setup(entry: Dictionary, world_pos: Vector3) -> void:
	uid = str(entry.get("uid", ""))
	station_type = str(entry.get("type", "counter"))
	gx = int(entry.get("gx", 0))
	gz = int(entry.get("gz", 0))
	rot_index = int(entry.get("rot", 0))

	name = uid
	position = world_pos
	rotation.y = float(rot_index) * PI * 0.5
	_build_visual()


func _add_part(mesh: Mesh, pos: Vector3, color: Color, roughness: float = 0.65, emission_col: Color = Color.BLACK, emission_e: float = 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	var mat := _mat(color, roughness)
	if emission_e > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_col
		mat.emission_energy_multiplier = emission_e
	m.material_override = mat
	add_child(m)
	return m


func _add_cabinet(body_col: Color, top_col: Color) -> void:
	var s := BistroWorld.TILE_SIZE * 0.86
	var base := BoxMesh.new()
	base.size = Vector3(s, 0.82, s)
	_add_part(base, Vector3(0.0, 0.41, 0.0), body_col, 0.78)

	var top := BoxMesh.new()
	top.size = Vector3(s + 0.08, 0.12, s + 0.08)
	_add_part(top, Vector3(0.0, 0.88, 0.0), top_col, 0.58)

	# 櫃門木質手把細節
	var handle := BoxMesh.new()
	handle.size = Vector3(0.32, 0.06, 0.06)
	_add_part(handle, Vector3(0.0, 0.55, s * 0.5 + 0.03), Color("#7f5539"), 0.7)


func _build_visual() -> void:
	var def := DataRegistry.get_station(station_type)
	var base_col := Color(str(def.get("color", "#d9ae7e")))
	var s := BistroWorld.TILE_SIZE * 0.86

	if station_type == "table_duo":
		# 圓形檜木餐桌 + 奶油桌巾 + 粉紅小花瓶 + 兩張原木圓凳
		var leg := CylinderMesh.new()
		leg.top_radius = 0.1
		leg.bottom_radius = 0.15
		leg.height = 0.76
		_add_part(leg, Vector3(0.0, 0.38, 0.0), Color("#7f5539"), 0.8)

		var top := CylinderMesh.new()
		top.top_radius = 0.66
		top.bottom_radius = 0.63
		top.height = 0.1
		_add_part(top, Vector3(0.0, 0.79, 0.0), Color("#c99663"), 0.65)

		var cloth := CylinderMesh.new()
		cloth.top_radius = 0.36
		cloth.bottom_radius = 0.38
		cloth.height = 0.02
		_add_part(cloth, Vector3(0.0, 0.85, 0.0), Color("#fffaf0"), 0.9)

		var vase := CylinderMesh.new()
		vase.top_radius = 0.05
		vase.bottom_radius = 0.07
		vase.height = 0.14
		_add_part(vase, Vector3(0.26, 0.92, -0.22), Color("#e9e0d2"), 0.4)
		var fl := SphereMesh.new()
		fl.radius = 0.075
		_add_part(fl, Vector3(0.26, 1.03, -0.22), Color("#f28482"), 0.5)

		for sz in [-0.58, 0.58]:
			var sleg := CylinderMesh.new()
			sleg.top_radius = 0.06
			sleg.bottom_radius = 0.08
			sleg.height = 0.42
			_add_part(sleg, Vector3(0.0, 0.21, sz), Color("#7f5539"), 0.8)
			var seat := CylinderMesh.new()
			seat.top_radius = 0.23
			seat.bottom_radius = 0.22
			seat.height = 0.08
			_add_part(seat, Vector3(0.0, 0.44, sz), Color("#e6b88a"), 0.7)

	elif station_type == "lantern_stand":
		# 日式木框和紙落地燈（自帶柔和暖光源）
		var base := BoxMesh.new()
		base.size = Vector3(0.58, 0.12, 0.58)
		_add_part(base, Vector3(0.0, 0.06, 0.0), Color("#6f452d"), 0.8)
		var paper := CylinderMesh.new()
		paper.top_radius = 0.24
		paper.bottom_radius = 0.24
		paper.height = 1.15
		_add_part(paper, Vector3(0.0, 0.72, 0.0), Color("#fff0c9"), 0.4, Color("#ffbe55"), 1.15)
		var cap := BoxMesh.new()
		cap.size = Vector3(0.6, 0.08, 0.6)
		_add_part(cap, Vector3(0.0, 1.32, 0.0), Color("#6f452d"), 0.8)
		var light := OmniLight3D.new()
		light.light_color = Color("#ffcf77")
		light.light_energy = 1.0
		light.omni_range = 4.2
		light.position = Vector3(0.0, 0.9, 0.0)
		add_child(light)

	elif station_type == "bonsai":
		var pot := CylinderMesh.new()
		pot.top_radius = 0.34
		pot.bottom_radius = 0.24
		pot.height = 0.42
		_add_part(pot, Vector3(0.0, 0.21, 0.0), Color("#d67a5c"), 0.8)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.06
		trunk.bottom_radius = 0.09
		trunk.height = 0.55
		_add_part(trunk, Vector3(0.0, 0.62, 0.0), Color("#6f452d"), 0.85)
		for off in [Vector3(0.0, 0.98, 0.0), Vector3(-0.22, 0.84, 0.14), Vector3(0.22, 0.88, -0.12)]:
			var leaf := SphereMesh.new()
			leaf.radius = 0.28
			leaf.height = 0.38
			_add_part(leaf, off, Color("#588157"), 0.7)

	elif station_type == "noodle_boiler":
		_add_cabinet(Color("#7f8c99"), Color("#4a4e69"))
		var pot := CylinderMesh.new()
		pot.top_radius = 0.38
		pot.bottom_radius = 0.34
		pot.height = 0.24
		_add_part(pot, Vector3(0.0, 1.02, 0.0), Color("#c2cad4"), 0.3)
		var water := CylinderMesh.new()
		water.top_radius = 0.33
		water.bottom_radius = 0.33
		water.height = 0.04
		_add_part(water, Vector3(0.0, 1.12, 0.0), Color("#bde0fe"), 0.2)

	elif station_type == "soup_pot" or station_type == "soup_pot_miso":
		_add_cabinet(Color("#8d6e63"), Color("#5c4033"))
		var pot := CylinderMesh.new()
		pot.top_radius = 0.4
		pot.bottom_radius = 0.36
		pot.height = 0.28
		_add_part(pot, Vector3(0.0, 1.04, 0.0), Color("#3a322d"), 0.45)
		var soup := CylinderMesh.new()
		soup.top_radius = 0.35
		soup.bottom_radius = 0.35
		soup.height = 0.04
		_add_part(soup, Vector3(0.0, 1.16, 0.0), base_col, 0.22)

	elif station_type == "chopping_board":
		_add_cabinet(Color("#f5ebe0"), Color("#d9ae7e"))
		var board := BoxMesh.new()
		board.size = Vector3(0.86, 0.07, 0.64)
		_add_part(board, Vector3(-0.04, 0.97, 0.0), Color("#e6ccb2"), 0.72)
		var blade := BoxMesh.new()
		blade.size = Vector3(0.08, 0.03, 0.42)
		_add_part(blade, Vector3(0.32, 1.02, 0.0), Color("#dce3ea"), 0.25)

	elif station_type == "rice_cooker":
		_add_cabinet(Color("#f5ebe0"), Color("#e6ccb2"))
		var cooker := CylinderMesh.new()
		cooker.top_radius = 0.32
		cooker.bottom_radius = 0.34
		cooker.height = 0.34
		_add_part(cooker, Vector3(0.0, 1.11, 0.0), Color("#fffdf8"), 0.3)
		var led := SphereMesh.new()
		led.radius = 0.04
		_add_part(led, Vector3(0.0, 1.08, 0.34), Color("#74c69d"), 0.2, Color("#74c69d"), 1.2)

	elif station_type == "tea_station":
		_add_cabinet(Color("#588157"), Color("#d9ae7e"))
		var teapot := SphereMesh.new()
		teapot.radius = 0.22
		teapot.height = 0.32
		_add_part(teapot, Vector3(-0.18, 1.08, -0.08), Color("#3a5a40"), 0.45)
		var cup := CylinderMesh.new()
		cup.top_radius = 0.13
		cup.bottom_radius = 0.11
		cup.height = 0.18
		_add_part(cup, Vector3(0.22, 1.03, 0.12), Color("#fff8ee"), 0.35)

	elif station_type == "sink":
		_add_cabinet(Color("#dcecf5"), Color("#eef6fa"))
		var basin := BoxMesh.new()
		basin.size = Vector3(0.84, 0.06, 0.68)
		_add_part(basin, Vector3(0.0, 0.94, 0.0), Color("#90e0ef"), 0.18)
		var faucet := CylinderMesh.new()
		faucet.top_radius = 0.04
		faucet.bottom_radius = 0.04
		faucet.height = 0.36
		_add_part(faucet, Vector3(0.0, 1.12, -0.34), Color("#cbd5e1"), 0.25)

	elif station_type == "trash_bin":
		var bin := CylinderMesh.new()
		bin.top_radius = 0.38
		bin.bottom_radius = 0.3
		bin.height = 0.78
		_add_part(bin, Vector3(0.0, 0.39, 0.0), Color("#84a59d"), 0.6)

	elif station_type.begins_with("crate_") or station_type == "bowl_rack":
		_add_cabinet(Color("#e8d8c8"), Color("#c9a27e"))
		var tray := BoxMesh.new()
		tray.size = Vector3(0.86, 0.16, 0.86)
		_add_part(tray, Vector3(0.0, 1.02, 0.0), Color("#f5ebe0"), 0.8)
		for i in range(3):
			var mound := SphereMesh.new()
			mound.radius = 0.16
			mound.height = 0.18
			_add_part(mound, Vector3((i - 1) * 0.22, 1.12, 0.08 if i % 2 == 0 else -0.08), base_col, 0.55)

	else:
		# counter / serve_bar
		_add_cabinet(Color("#f5ebe0") if station_type == "counter" else Color("#e9edc9"), base_col)
		if station_type == "serve_bar":
			var bell := SphereMesh.new()
			bell.radius = 0.11
			bell.height = 0.14
			_add_part(bell, Vector3(0.38, 0.98, 0.32), Color("#ffd166"), 0.25)

	# 碰撞盒
	var col := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(s, 0.95, s)
	col.shape = cbox
	col.position.y = 0.48
	add_child(col)

	# 放置物品錨點
	_item_slot = Node3D.new()
	_item_slot.position = Vector3(0.0, 0.96 if station_type != "table_duo" else 0.86, 0.0)
	add_child(_item_slot)

	# 簡潔標籤：平常隱藏保持畫面清爽，靠近或烹調中才浮現！
	_status_label = Label3D.new()
	_status_label.text = str(def.get("name", station_type))
	_status_label.pixel_size = 0.0052
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.position = Vector3(0.0, 1.48, 0.0)
	_status_label.modulate = Color("#4a3f35")
	_status_label.outline_modulate = Color("#fff8f0")
	_status_label.outline_size = 8
	_status_label.visible = false
	add_child(_status_label)

	# 柔和金色選取外環
	_highlight_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.68
	ring.outer_radius = 0.78
	_highlight_ring.mesh = ring
	_highlight_ring.position.y = 0.04
	var rmat := _mat(Color("#ffd166"), 0.3)
	rmat.emission_enabled = true
	rmat.emission = Color("#ffd166")
	rmat.emission_energy_multiplier = 0.6
	_highlight_ring.material_override = rmat
	_highlight_ring.visible = false
	add_child(_highlight_ring)


func set_highlighted(active: bool) -> void:
	_is_highlighted = active
	if _highlight_ring:
		_highlight_ring.visible = active
	_update_label_visibility()


func _update_label_visibility() -> void:
	if _status_label == null:
		return
	_status_label.visible = _is_highlighted or cook_state != CookState.EMPTY


func _process(delta: float) -> void:
	if cook_state != CookState.PROCESSING or max_progress <= 0.0:
		return

	progress += delta
	var pct := clampi(int((progress / max_progress) * 100.0), 0, 100)
	_status_label.text = "烹調中... %d%%" % pct
	_update_label_visibility()

	if progress >= max_progress:
		_finish_processing()


func _finish_processing() -> void:
	progress = 0.0
	max_progress = 0.0
	cook_state = CookState.READY_WARM

	if station_type == "tea_station":
		item = CookingSystem.make_item("matcha")
	elif station_type == "sink" and str(item.get("type", "")) == "dirty_bowl":
		item = CookingSystem.make_item("bowl")
	elif not item.is_empty():
		var ing_def := DataRegistry.get_ingredient(str(item.get("type", "")))
		var proc: Dictionary = ing_def.get("process", {})
		if not proc.is_empty():
			item = CookingSystem.make_item(str(proc.get("result", item.get("type", ""))))

	_refresh_item_visual()
	_status_label.text = "✨ 保溫完成"
	_update_label_visibility()
	CozyAudio.play_ding()


func interact(player: PlayerController, customer_ai: Node) -> String:
	var def := DataRegistry.get_station(station_type)
	var mode := str(def.get("interact_mode", "surface"))
	var held := player.held_item

	if mode == "trash":
		if not held.is_empty():
			player.set_held_item({})
			return "已整理回收～"
		return ""

	if mode == "source":
		var src := str(def.get("source_item", ""))
		if held.is_empty():
			player.set_held_item(CookingSystem.make_item(src))
			return "拿取：%s" % CookingSystem.get_item_display_name(player.held_item)
		if CookingSystem.is_container_dish(held) and CookingSystem.add_ingredient_to_dish(held, src):
			player.set_held_item(held)
			return "加入：%s" % CookingSystem.get_item_display_name(CookingSystem.make_item(src))
		if str(held.get("type", "")) == src:
			player.set_held_item({})
			return "放回食材"
		return ""

	if mode == "auto_cook" or mode == "chop":
		if item.is_empty() and not held.is_empty():
			var ing_def := DataRegistry.get_ingredient(str(held.get("type", "")))
			var proc: Dictionary = ing_def.get("process", {})
			if str(proc.get("station", "")) == station_type:
				item = held.duplicate(true)
				player.set_held_item({})
				cook_state = CookState.PROCESSING
				var speed := float(GameState.buffs.get("cook_speed", 1.0))
				max_progress = float(proc.get("duration", 2.0)) / maxf(0.2, speed)
				progress = 0.0
				_refresh_item_visual()
				_update_label_visibility()
				return "開始溫火料理..."
		elif not item.is_empty() and cook_state != CookState.PROCESSING:
			if held.is_empty():
				player.set_held_item(item)
				_clear_item()
				return "取出：%s" % CookingSystem.get_item_display_name(player.held_item)
			elif CookingSystem.is_container_dish(held) and CookingSystem.add_ingredient_to_dish(held, str(item.get("type", ""))):
				_clear_item()
				player.set_held_item(held)
				return "盛入碗中！"
		return ""

	if mode == "auto_brew":
		if item.is_empty() and cook_state == CookState.EMPTY:
			cook_state = CookState.PROCESSING
			var speed := float(GameState.buffs.get("cook_speed", 1.0))
			max_progress = 2.2 / maxf(0.2, speed)
			progress = 0.0
			_update_label_visibility()
			return "開始沖泡暖心熱抹茶..."
		elif not item.is_empty() and cook_state != CookState.PROCESSING and held.is_empty():
			player.set_held_item(item)
			_clear_item()
			return "端起暖心熱抹茶！"
		return ""

	if mode == "wash":
		if item.is_empty() and str(held.get("type", "")) == "dirty_bowl":
			item = held.duplicate(true)
			player.set_held_item({})
			cook_state = CookState.PROCESSING
			max_progress = 1.6
			progress = 0.0
			_refresh_item_visual()
			_update_label_visibility()
			return "清水溫柔洗碗中..."
		elif not item.is_empty() and cook_state != CookState.PROCESSING and held.is_empty():
			player.set_held_item(item)
			_clear_item()
			return "拿起潔淨拉麵碗！"
		return ""

	if mode == "table":
		if seated_customer != null and customer_ai != null and not held.is_empty():
			return customer_ai.try_serve_table(self, player)
		if seated_customer == null and not item.is_empty() and held.is_empty():
			player.set_held_item(item)
			_clear_item()
			return "收起桌上的碗盤"
		return ""

	if mode == "surface":
		if not item.is_empty() and not held.is_empty():
			if CookingSystem.is_container_dish(item) and CookingSystem.add_ingredient_to_dish(item, str(held.get("type", ""))):
				player.set_held_item({})
				_refresh_item_visual()
				return "組裝完成：%s" % CookingSystem.get_item_display_name(item)
			if CookingSystem.is_container_dish(held) and CookingSystem.add_ingredient_to_dish(held, str(item.get("type", ""))):
				_clear_item()
				player.set_held_item(held)
				return "盛裝進碗：%s" % CookingSystem.get_item_display_name(held)
		if item.is_empty() and not held.is_empty():
			item = held.duplicate(true)
			player.set_held_item({})
			_refresh_item_visual()
			return "放上工作台"
		if not item.is_empty() and held.is_empty():
			player.set_held_item(item)
			_clear_item()
			return "拿起：%s" % CookingSystem.get_item_display_name(player.held_item)
	return ""


func set_table_item(new_item: Dictionary) -> void:
	item = new_item.duplicate(true)
	cook_state = CookState.EMPTY
	_refresh_item_visual()


func _clear_item() -> void:
	item = {}
	cook_state = CookState.EMPTY
	progress = 0.0
	max_progress = 0.0
	_refresh_item_visual()
	var def := DataRegistry.get_station(station_type)
	_status_label.text = str(def.get("name", station_type))
	_update_label_visibility()


func _refresh_item_visual() -> void:
	if _item_visual != null:
		_item_visual.queue_free()
		_item_visual = null
	if not item.is_empty():
		_item_visual = ItemVisuals.build_item_mesh(item)
		_item_slot.add_child(_item_visual)


func _mat(color: Color, roughness: float = 0.65) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m
