class_name BistroWorld
extends Node3D
## 暖燈雙人小館 3D 場景建構器（M4 視覺升級：格柵障子窗、木樑、暖色串燈、細節地板與動態日夜光影）

const TILE_SIZE: float = 1.6

@export var cols: int = 8
@export var rows: int = 6

var station_nodes: Dictionary = {} # uid -> StationNode
var _stations_root: Node3D
var _floor_root: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _lantern_lights: Array[OmniLight3D] = []
var _window_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	_floor_root = Node3D.new()
	_floor_root.name = "FloorAndWalls"
	add_child(_floor_root)

	_stations_root = Node3D.new()
	_stations_root.name = "StationsRoot"
	add_child(_stations_root)

	_build_environment()
	_build_floor_and_walls()
	rebuild_stations_from_state()


func grid_to_world(gx: int, gz: int) -> Vector3:
	var wx := (float(gx) - float(cols - 1) * 0.5) * TILE_SIZE
	var wz := (float(gz) - float(rows - 1) * 0.5) * TILE_SIZE
	return Vector3(wx, 0.0, wz)


func world_to_grid(world_pos: Vector3) -> Vector2i:
	var gx := int(round(world_pos.x / TILE_SIZE + float(cols - 1) * 0.5))
	var gz := int(round(world_pos.z / TILE_SIZE + float(rows - 1) * 0.5))
	return Vector2i(gx, gz)


func set_time_of_day_mood(t: float) -> void:
	var k := clampf(t, 0.0, 1.0)
	if _env != null:
		var day_bg := Color("#f5e3d3")
		var dusk_bg := Color("#e4b08a")
		var night_bg := Color("#232b42")
		_env.background_color = day_bg.lerp(dusk_bg, k * 2.0) if k < 0.5 else dusk_bg.lerp(night_bg, (k - 0.5) * 2.0)
		_env.ambient_light_color = Color("#fff5e6").lerp(Color("#6978a8"), k * 0.72)
		_env.ambient_light_energy = lerpf(0.72, 0.34, k)

	if _sun != null:
		_sun.light_color = Color("#fff2d6").lerp(Color("#ff9955"), minf(1.0, k * 1.4))
		_sun.light_energy = lerpf(1.22, 0.25, k)

	if _fill_light != null:
		_fill_light.light_energy = lerpf(0.32, 0.14, k)

	for wm in _window_mats:
		wm.albedo_color = Color("#d8eef8").lerp(Color("#3a4d7a"), k)
		wm.emission = Color("#cbe8f6").lerp(Color("#475c8c"), k)

	for l in _lantern_lights:
		if is_instance_valid(l):
			l.light_energy = lerpf(0.95, 2.55, k)


func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("#f5e3d3")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#fff5e6")
	_env.ambient_light_energy = 0.72
	_env.glow_enabled = true
	_env.glow_intensity = 0.42
	_env.glow_bloom = 0.18
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("#fff2d6")
	_sun.light_energy = 1.22
	_sun.shadow_enabled = true
	_sun.rotation_degrees = Vector3(-46.0, 34.0, 0.0)
	add_child(_sun)

	# 柔和暖色補光（減少死黑陰影，更有動森／吉卜力柔和質感）
	_fill_light = DirectionalLight3D.new()
	_fill_light.light_color = Color("#ffe5cc")
	_fill_light.light_energy = 0.32
	_fill_light.rotation_degrees = Vector3(-30.0, -145.0, 0.0)
	add_child(_fill_light)


func _build_floor_and_walls() -> void:
	var total_w := cols * TILE_SIZE
	var total_d := rows * TILE_SIZE

	# 外圍底座木邊框（像精緻的微縮模型底座）
	var plinth := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(total_w + 1.1, 0.36, total_d + 1.1)
	plinth.mesh = pm
	plinth.position = Vector3(0.0, -0.26, 0.0)
	plinth.material_override = _make_mat(Color("#7f5539"), 0.85)
	_floor_root.add_child(plinth)

	# 網格地板：左側奶油磁磚廚房、右側暖色檜木用餐區
	for gx in range(cols):
		for gz in range(rows):
			var is_kitchen := gx < 4
			var checker := (gx + gz) % 2 == 0
			var col := Color("#fff9f0") if (is_kitchen and checker) else \
				Color("#efe3d3") if is_kitchen else \
				Color("#d9ae7e") if checker else Color("#cf9f6d")

			var tile := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(TILE_SIZE - 0.04, 0.18, TILE_SIZE - 0.04)
			tile.mesh = box
			tile.material_override = _make_mat(col, 0.58 if is_kitchen else 0.76)
			var pos := grid_to_world(gx, gz)
			tile.position = Vector3(pos.x, -0.09, pos.z)
			_floor_root.add_child(tile)

	# 門口榻榻米迎賓踏墊（右側入口格）
	var ent_pos := grid_to_world(cols - 1, rows - 2)
	var mat_mesh := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(1.15, 0.04, 1.25)
	mat_mesh.mesh = mm
	mat_mesh.position = Vector3(ent_pos.x + 0.1, 0.02, ent_pos.z)
	mat_mesh.material_override = _make_mat(Color("#457b9d"), 0.9)
	_floor_root.add_child(mat_mesh)

	# 地板碰撞體
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(total_w + 1.0, 0.4, total_d + 1.0)
	floor_shape.shape = fbox
	floor_shape.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_shape)
	_floor_root.add_child(floor_body)

	# 後牆 + 下半段原木護牆板（腰板）
	var back_z := -total_d * 0.5 - 0.18
	_add_wall(Vector3(0.0, 1.65, back_z), Vector3(total_w + 0.6, 3.3, 0.32), Color("#faf0e2"))
	_add_deco_box(Vector3(0.0, 0.55, back_z + 0.18), Vector3(total_w + 0.3, 1.1, 0.08), Color("#b07d52"), 0.8)
	_add_deco_box(Vector3(0.0, 1.12, back_z + 0.2), Vector3(total_w + 0.4, 0.08, 0.12), Color("#7f5539"), 0.75)

	# 左右低矮溫馨圍牆
	_add_wall(Vector3(-total_w * 0.5 - 0.18, 0.95, 0.0), Vector3(0.32, 1.9, total_d + 0.4), Color("#eed8c0"))
	_add_wall(Vector3(total_w * 0.5 + 0.18, 0.95, -total_d * 0.22), Vector3(0.32, 1.9, total_d * 0.52), Color("#eed8c0"))

	# 木質支柱與橫樑
	for px in [-total_w * 0.5, -total_w * 0.12, total_w * 0.12, total_w * 0.5]:
		_add_deco_box(Vector3(px, 1.65, back_z + 0.14), Vector3(0.22, 3.3, 0.24), Color("#7f5539"), 0.8)
	_add_deco_box(Vector3(0.0, 3.2, back_z + 0.18), Vector3(total_w + 0.7, 0.24, 0.36), Color("#6f452d"), 0.8)

	# 兩扇帶木格柵的日式障子窗
	for wx in [-total_w * 0.31, total_w * 0.31]:
		_add_shoji_window(Vector3(wx, 1.95, back_z + 0.18))

	# 中央店招與靛藍日式暖簾（掛於後牆中央）
	var sign_lbl := Label3D.new()
	sign_lbl.text = "暖 燈 小 館"
	sign_lbl.pixel_size = 0.009
	sign_lbl.position = Vector3(0.0, 2.88, back_z + 0.36)
	sign_lbl.modulate = Color("#fff8e7")
	sign_lbl.outline_modulate = Color("#5c3a21")
	sign_lbl.outline_size = 10
	_floor_root.add_child(sign_lbl)

	for i in range(4):
		var cloth := _add_deco_box(
			Vector3(-1.05 + i * 0.7, 2.18, back_z + 0.24),
			Vector3(0.62, 0.78, 0.05),
			Color("#355070"),
			0.9
		)
		# 暖簾白色底紋飾條
		_add_deco_box(Vector3(cloth.position.x, 1.88, back_z + 0.27), Vector3(0.46, 0.06, 0.03), Color("#f8f1e5"), 0.9)

	# 三盞暖黃和紙燈籠 + 屋頂溫暖小串燈
	for lx in [-3.8, 0.0, 3.8]:
		_add_lantern(Vector3(lx, 2.65, back_z + 0.65))

	for i in range(-5, 6):
		var x := float(i) * 1.15
		var sag := cos(float(i) * 0.32) * 0.18
		var bulb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.08
		bulb.mesh = sp
		bulb.position = Vector3(x, 2.95 - sag, back_z + 0.42)
		var bmat := _make_mat(Color("#fff0b3"), 0.2)
		bmat.emission_enabled = true
		bmat.emission = Color("#ffd166")
		bmat.emission_energy_multiplier = 1.6
		bulb.material_override = bmat
		_floor_root.add_child(bulb)


func _add_shoji_window(pos: Vector3) -> void:
	# 外框
	_add_deco_box(pos, Vector3(2.8, 1.4, 0.1), Color("#7f5539"), 0.78)
	# 玻璃/和紙面
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(2.56, 1.18, 0.06)
	glass.mesh = gm
	var wmat := _make_mat(Color("#d8eef8"), 0.25)
	wmat.emission_enabled = true
	wmat.emission = Color("#cbe8f6")
	wmat.emission_energy_multiplier = 0.28
	glass.material_override = wmat
	glass.position = pos + Vector3(0.0, 0.0, 0.04)
	_floor_root.add_child(glass)
	_window_mats.append(wmat)

	# 細緻木格柵（橫條 + 豎條）
	_add_deco_box(pos + Vector3(0.0, 0.0, 0.08), Vector3(2.6, 0.06, 0.04), Color("#8d5b3c"), 0.8)
	for gx in [-0.65, 0.0, 0.65]:
		_add_deco_box(pos + Vector3(gx, 0.0, 0.08), Vector3(0.06, 1.22, 0.04), Color("#8d5b3c"), 0.8)


func _add_deco_box(pos: Vector3, sz: Vector3, color: Color, roughness: float = 0.75) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.position = pos
	m.material_override = _make_mat(color, roughness)
	_floor_root.add_child(m)
	return m


func _add_wall(pos: Vector3, sz: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mesh_inst.mesh = box
	mesh_inst.material_override = _make_mat(color, 0.85)
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = sz
	col.shape = cbox
	body.add_child(col)
	_floor_root.add_child(body)


func _add_lantern(pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos

	var cap_mat := _make_mat(Color("#5c3a21"), 0.8)
	for cy in [-0.26, 0.26]:
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.14
		cc.bottom_radius = 0.14
		cc.height = 0.06
		cap.mesh = cc
		cap.position.y = cy
		cap.material_override = cap_mat
		holder.add_child(cap)

	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.5
	bulb.mesh = sph
	var mat := _make_mat(Color("#ffe29a"), 0.35)
	mat.emission_enabled = true
	mat.emission = Color("#ffae33")
	mat.emission_energy_multiplier = 1.45
	bulb.material_override = mat
	holder.add_child(bulb)

	var light := OmniLight3D.new()
	light.light_color = Color("#ffcf77")
	light.light_energy = 1.2
	light.omni_range = 7.5
	holder.add_child(light)
	_lantern_lights.append(light)

	_floor_root.add_child(holder)


func rebuild_stations_from_state() -> void:
	for child in _stations_root.get_children():
		child.queue_free()
	station_nodes.clear()

	for entry in GameState.layout.get("placed", []):
		_spawn_station_node(entry)


func _spawn_station_node(entry: Dictionary) -> void:
	var uid := str(entry.get("uid", ""))
	var gx := int(entry.get("gx", 0))
	var gz := int(entry.get("gz", 0))
	var st := StationNode.new()
	st.setup(entry, grid_to_world(gx, gz))
	_stations_root.add_child(st)
	station_nodes[uid] = st


func find_nearest_station(world_pos: Vector3, facing_dir: Vector3, max_dist: float = 1.95) -> StationNode:
	var probe := world_pos + facing_dir * 0.55
	var best: StationNode = null
	var best_d := max_dist
	for st in station_nodes.values():
		if st is StationNode:
			var d := Vector2(st.global_position.x - probe.x, st.global_position.z - probe.z).length()
			if d < best_d:
				best_d = d
				best = st
	return best


func _make_mat(color: Color, roughness: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m
