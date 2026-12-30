class_name GridLayoutController
extends Node3D
## 網格動線裝修系統（移動、旋轉 90°、收進倉庫、商店購買與 BFS 防堵路檢查）

@export var world_path: NodePath
@export var camera_rig_path: NodePath

signal layout_mode_changed(active: bool)
signal layout_message(msg: String)

var is_active: bool = false
var picked_uid: String = ""
var picked_from_warehouse_type: String = ""
var pending_rot: int = 0

var _world: BistroWorld
var _camera_rig: CameraRig
var _cursor_mesh: MeshInstance3D
var _hover_gx: int = 0
var _hover_gz: int = 0
var _hover_valid: bool = false
var _uid_counter: int = 100


func _ready() -> void:
	if not world_path.is_empty():
		_world = get_node_or_null(world_path)
	if not camera_rig_path.is_empty():
		_camera_rig = get_node_or_null(camera_rig_path)
	_build_cursor()


func _build_cursor() -> void:
	_cursor_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(BistroWorld.TILE_SIZE * 0.94, BistroWorld.TILE_SIZE * 0.94)
	_cursor_mesh.mesh = plane
	_cursor_mesh.position.y = 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.78, 0.61, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cursor_mesh.material_override = mat
	_cursor_mesh.visible = false
	add_child(_cursor_mesh)


func toggle_layout_mode() -> void:
	set_layout_mode(not is_active)


func set_layout_mode(active: bool) -> void:
	if is_active == active:
		return
	is_active = active
	_cancel_pick()
	_cursor_mesh.visible = is_active
	if is_active and _camera_rig != null:
		_camera_rig.set_mode(CameraRig.Mode.OVERVIEW)
		layout_message.emit("已進入裝修模式：點選家具移動・R 旋轉・X 收進倉庫")
	elif not is_active:
		layout_message.emit("裝修已套用並自動存檔！")
	layout_mode_changed.emit(is_active)


func start_place_from_warehouse(station_type: String) -> void:
	if not is_active:
		set_layout_mode(true)
	_cancel_pick()
	picked_from_warehouse_type = station_type
	pending_rot = 0
	var def := DataRegistry.get_station(station_type)
	layout_message.emit("請點擊空地擺放「%s」（R 旋轉）" % str(def.get("name", station_type)))


func buy_station(station_type: String) -> bool:
	var def := DataRegistry.get_station(station_type)
	if def.is_empty():
		return false
	var price := int(def.get("price", 100))
	if GameState.coins < price:
		layout_message.emit("金幣還差一點點喔～慢慢賺就好！")
		return false

	GameState.coins -= price
	var empty_cell := find_empty_tile()
	if empty_cell.x >= 0:
		_uid_counter += 1
		var entry := {
			"uid": "st_buy_%d" % _uid_counter,
			"type": station_type,
			"gx": empty_cell.x,
			"gz": empty_cell.y,
			"rot": 0,
		}
		GameState.layout["placed"].append(entry)
		if _world != null:
			_world.rebuild_stations_from_state()
		EventBus.furniture_changed.emit("buy", entry)
		layout_message.emit("已購買「%s」並擺放到店裡空位！" % str(def.get("name", station_type)))
	else:
		GameState.layout["warehouse"].append(station_type)
		EventBus.furniture_changed.emit("buy_to_warehouse", {"type": station_type})
		layout_message.emit("店面滿了，已將「%s」先收進倉庫！" % str(def.get("name", station_type)))
	return true


func rotate_picked() -> void:
	if not is_active:
		return
	pending_rot = (pending_rot + 1) % 4
	if not picked_uid.is_empty() and _world != null and _world.station_nodes.has(picked_uid):
		var st: Node3D = _world.station_nodes[picked_uid]
		st.rotation.y = float(pending_rot) * PI * 0.5
	layout_message.emit("已旋轉家具方向（%d°）" % (pending_rot * 90))


func store_picked_to_warehouse() -> void:
	if not is_active or picked_uid.is_empty():
		layout_message.emit("請先點選一個家具再收進倉庫喔")
		return
	var placed: Array = GameState.layout["placed"]
	for i in range(placed.size()):
		if str(placed[i].get("uid", "")) == picked_uid:
			var st_type := str(placed[i].get("type", ""))
			var removed: Dictionary = placed[i]
			placed.remove_at(i)
			GameState.layout["warehouse"].append(st_type)
			picked_uid = ""
			if _world != null:
				_world.rebuild_stations_from_state()
			EventBus.furniture_changed.emit("store", removed)
			var def := DataRegistry.get_station(st_type)
			layout_message.emit("已將「%s」收進倉庫！" % str(def.get("name", st_type)))
			return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_layout"):
		toggle_layout_mode()
		return
	if not is_active:
		return
	if event.is_action_pressed("rotate_furniture"):
		rotate_picked()
		return
	if event.is_action_pressed("store_furniture"):
		store_picked_to_warehouse()
		return

	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_update_hover(mb.position)
			_handle_grid_click()


func _update_hover(screen_pos: Vector2) -> void:
	if _world == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ray_origin := cam.project_ray_origin(screen_pos)
	var ray_dir := cam.project_ray_normal(screen_pos)
	if absf(ray_dir.y) < 0.001:
		return
	var t := -ray_origin.y / ray_dir.y
	if t <= 0.0:
		return
	var hit := ray_origin + ray_dir * t
	var cell := _world.world_to_grid(hit)
	_hover_gx = clampi(cell.x, 0, _world.cols - 1)
	_hover_gz = clampi(cell.y, 0, _world.rows - 1)

	var wp := _world.grid_to_world(_hover_gx, _hover_gz)
	_cursor_mesh.position = Vector3(wp.x, 0.05, wp.z)

	if not picked_uid.is_empty() or not picked_from_warehouse_type.is_empty():
		_hover_valid = _can_place_at(_hover_gx, _hover_gz, picked_uid)
		var mat := _cursor_mesh.material_override as StandardMaterial3D
		mat.albedo_color = Color(0.45, 0.78, 0.61, 0.55) if _hover_valid else Color(0.95, 0.45, 0.45, 0.6)
	else:
		_hover_valid = true
		var mat := _cursor_mesh.material_override as StandardMaterial3D
		mat.albedo_color = Color(0.96, 0.78, 0.38, 0.45)


func _handle_grid_click() -> void:
	var existing := _find_placed_at(_hover_gx, _hover_gz)

	# 1. 正在從倉庫擺出
	if not picked_from_warehouse_type.is_empty():
		if not _can_place_at(_hover_gx, _hover_gz, ""):
			layout_message.emit("這格已被佔用或會擋住客人動線喔！")
			return
		var wh: Array = GameState.layout["warehouse"]
		var idx := wh.find(picked_from_warehouse_type)
		if idx != -1:
			wh.remove_at(idx)
		_uid_counter += 1
		var entry := {
			"uid": "st_wh_%d" % _uid_counter,
			"type": picked_from_warehouse_type,
			"gx": _hover_gx,
			"gz": _hover_gz,
			"rot": pending_rot,
		}
		GameState.layout["placed"].append(entry)
		picked_from_warehouse_type = ""
		_world.rebuild_stations_from_state()
		EventBus.furniture_changed.emit("place_from_warehouse", entry)
		layout_message.emit("擺放完成！")
		return

	# 2. 尚未拿起任何家具 -> 拿起點擊到的家具
	if picked_uid.is_empty():
		if not existing.is_empty():
			picked_uid = str(existing.get("uid", ""))
			pending_rot = int(existing.get("rot", 0))
			if _world.station_nodes.has(picked_uid):
				var node: Node3D = _world.station_nodes[picked_uid]
				node.position.y = 0.45
			var def := DataRegistry.get_station(str(existing.get("type", "")))
			layout_message.emit("已拿起「%s」— 點空地放下・R 旋轉・X 收倉庫" % str(def.get("name", "")))
		return

	# 3. 已拿起家具 -> 放到目標格
	if not _can_place_at(_hover_gx, _hover_gz, picked_uid):
		layout_message.emit("無法擺在這裡（重疊或會堵住通行路線）！")
		return

	for entry in GameState.layout["placed"]:
		if str(entry.get("uid", "")) == picked_uid:
			entry["gx"] = _hover_gx
			entry["gz"] = _hover_gz
			entry["rot"] = pending_rot
			picked_uid = ""
			_world.rebuild_stations_from_state()
			EventBus.furniture_changed.emit("move", entry)
			layout_message.emit("動線已更新！")
			return


func _cancel_pick() -> void:
	if not picked_uid.is_empty() and _world != null and _world.station_nodes.has(picked_uid):
		var node: Node3D = _world.station_nodes[picked_uid]
		node.position.y = 0.0
	picked_uid = ""
	picked_from_warehouse_type = ""


func _find_placed_at(gx: int, gz: int) -> Dictionary:
	for entry in GameState.layout.get("placed", []):
		if int(entry.get("gx", -1)) == gx and int(entry.get("gz", -1)) == gz:
			return entry
	return {}


func find_empty_tile() -> Vector2i:
	if _world == null:
		return Vector2i(-1, -1)
	for gz in range(_world.rows):
		for gx in range(_world.cols):
			if _can_place_at(gx, gz, ""):
				return Vector2i(gx, gz)
	return Vector2i(-1, -1)


func _can_place_at(gx: int, gz: int, ignore_uid: String) -> bool:
	if _world == null:
		return false
	if gx < 0 or gx >= _world.cols or gz < 0 or gz >= _world.rows:
		return false
	# 保留入口格 (cols-1, rows-2) 不被堵死
	var entrance := Vector2i(_world.cols - 1, maxi(0, _world.rows - 2))
	if Vector2i(gx, gz) == entrance:
		return false

	var blocked := {}
	var tables: Array[Vector2i] = []
	for entry in GameState.layout.get("placed", []):
		var uid := str(entry.get("uid", ""))
		if uid == ignore_uid:
			continue
		var cx := int(entry.get("gx", -1))
		var cz := int(entry.get("gz", -1))
		if cx == gx and cz == gz:
			return false
		blocked[Vector2i(cx, cz)] = true
		if str(entry.get("type", "")) == "table_duo":
			tables.append(Vector2i(cx, cz))

	# 模擬放入目標格後做 BFS 連通性檢查
	blocked[Vector2i(gx, gz)] = true
	return _bfs_check_reachable(entrance, blocked, tables)


func _bfs_check_reachable(start: Vector2i, blocked: Dictionary, tables: Array[Vector2i]) -> bool:
	if blocked.has(start):
		return false
	var visited := {start: true}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in dirs:
			var nxt := cur + d
			if nxt.x < 0 or nxt.x >= _world.cols or nxt.y < 0 or nxt.y >= _world.rows:
				continue
			if visited.has(nxt) or blocked.has(nxt):
				continue
			visited[nxt] = true
			queue.append(nxt)

	# 確認每張餐桌至少有一個相鄰格可抵達
	for tbl in tables:
		var reachable := false
		for d in dirs:
			if visited.has(tbl + d):
				reachable = true
				break
		if not reachable:
			return false
	return visited.size() >= 6
