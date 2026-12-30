class_name StationNode
extends StaticBody3D
## 互動式料理與家具節點（零燒焦保溫狀態機：EMPTY -> PROCESSING -> READY_WARM）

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


func _build_visual() -> void:
	var def := DataRegistry.get_station(station_type)
	var base_col := Color(str(def.get("color", "#d9ae7e")))
	var s := BistroWorld.TILE_SIZE * 0.86

	var mesh_inst := MeshInstance3D.new()
	if station_type == "table_duo":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.62
		cyl.bottom_radius = 0.58
		cyl.height = 0.82
		mesh_inst.mesh = cyl
		mesh_inst.position.y = 0.41
	elif station_type == "lantern_stand":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.28
		cyl.height = 1.45
		mesh_inst.mesh = cyl
		mesh_inst.position.y = 0.72
		var mat := _mat(base_col, 0.4)
		mat.emission_enabled = true
		mat.emission = Color("#ffbe55")
		mat.emission_energy_multiplier = 0.9
		mesh_inst.material_override = mat
	elif station_type == "bonsai":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.3
		cyl.height = 0.9
		mesh_inst.mesh = cyl
		mesh_inst.position.y = 0.45
	else:
		var box := BoxMesh.new()
		box.size = Vector3(s, 0.9, s)
		mesh_inst.mesh = box
		mesh_inst.position.y = 0.45

	if mesh_inst.material_override == null:
		mesh_inst.material_override = _mat(base_col, 0.65)
	add_child(mesh_inst)

	# 碰撞盒
	var col := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(s, 0.95, s)
	col.shape = cbox
	col.position.y = 0.48
	add_child(col)

	# 放置物品錨點
	_item_slot = Node3D.new()
	_item_slot.position = Vector3(0.0, 0.92 if station_type != "table_duo" else 0.84, 0.0)
	add_child(_item_slot)

	# 設備名稱 / 進度浮動標籤
	_status_label = Label3D.new()
	_status_label.text = str(def.get("name", station_type))
	_status_label.pixel_size = 0.0055
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.position = Vector3(0.0, 1.38, 0.0)
	_status_label.modulate = Color("#4a3f35")
	_status_label.outline_modulate = Color("#fff8f0")
	_status_label.outline_size = 8
	add_child(_status_label)

	# 柔和金色選取外環（玩家靠近時亮起）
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
	if _highlight_ring:
		_highlight_ring.visible = active


func _process(delta: float) -> void:
	if cook_state != CookState.PROCESSING or max_progress <= 0.0:
		return

	progress += delta
	var pct := clampi(int((progress / max_progress) * 100.0), 0, 100)
	_status_label.text = "烹調中... %d%%" % pct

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
	_status_label.text = "✨ 保溫完成（絕不燒焦）"


func interact(player: PlayerController, customer_ai: Node) -> String:
	var def := DataRegistry.get_station(station_type)
	var mode := str(def.get("interact_mode", "surface"))
	var held := player.held_item

	# 1. 分類回收桶
	if mode == "trash":
		if not held.is_empty():
			player.set_held_item({})
			return "已整理回收～"
		return ""

	# 2. 無限食材來源（生麵、叉燒、溏心蛋、鮮魚、海苔、高湯、電鍋、碗盤架）
	if mode == "source":
		var src := str(def.get("source_item", ""))
		if held.is_empty():
			player.set_held_item(CookingSystem.make_item(src))
			return "拿取：%s" % CookingSystem.get_item_display_name(player.held_item)
		# 直接拿碗來裝高湯／白飯／叉燒／溏心蛋，超順手！
		if CookingSystem.is_container_dish(held) and CookingSystem.add_ingredient_to_dish(held, src):
			player.set_held_item(held)
			return "加入：%s" % CookingSystem.get_item_display_name(CookingSystem.make_item(src))
		if str(held.get("type", "")) == src:
			player.set_held_item({})
			return "放回食材"
		return ""

	# 3. 溫控煮麵鍋 / 砧板（零燒焦自動處理）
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

	# 4. 日式抹茶茶台（空台互動直接開始溫柔沖泡）
	if mode == "auto_brew":
		if item.is_empty() and cook_state == CookState.EMPTY:
			cook_state = CookState.PROCESSING
			var speed := float(GameState.buffs.get("cook_speed", 1.0))
			max_progress = 2.2 / maxf(0.2, speed)
			progress = 0.0
			return "開始沖泡暖心熱抹茶..."
		elif not item.is_empty() and cook_state != CookState.PROCESSING and held.is_empty():
			player.set_held_item(item)
			_clear_item()
			return "端起暖心熱抹茶！"
		return ""

	# 5. 清水洗碗槽（放髒碗自動洗淨）
	if mode == "wash":
		if item.is_empty() and str(held.get("type", "")) == "dirty_bowl":
			item = held.duplicate(true)
			player.set_held_item({})
			cook_state = CookState.PROCESSING
			max_progress = 1.6
			progress = 0.0
			_refresh_item_visual()
			return "清水溫柔洗碗中..."
		elif not item.is_empty() and cook_state != CookState.PROCESSING and held.is_empty():
			player.set_held_item(item)
			_clear_item()
			return "拿起潔淨拉麵碗！"
		return ""

	# 6. 餐桌（上菜給客人 / 吃完後收髒碗）
	if mode == "table":
		if seated_customer != null and customer_ai != null and not held.is_empty():
			return customer_ai.try_serve_table(self, player)
		if seated_customer == null and not item.is_empty() and held.is_empty():
			player.set_held_item(item)
			_clear_item()
			return "收起桌上的碗盤"
		return ""

	# 7. 工作台 / 傳菜吧台（放置、拿取與智慧組裝料理！）
	if mode == "surface":
		if not item.is_empty() and not held.is_empty():
			if CookingSystem.is_container_dish(item) and CookingSystem.add_ingredient_to_dish(item, str(held.get("type", ""))):
				player.set_held_item({})
				_refresh_item_visual()
				return "組裝完成度提升：%s" % CookingSystem.get_item_display_name(item)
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
