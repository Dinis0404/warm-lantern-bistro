class_name BistroWorld
extends Node3D
## 暖燈雙人小館 3D 場景建構器（M1：資料驅動網格木屋與初始家具）

const TILE_SIZE: float = 1.6

@export var cols: int = 8
@export var rows: int = 6

var station_nodes: Dictionary = {} # uid -> Node3D
var _stations_root: Node3D
var _floor_root: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _lantern_lights: Array[OmniLight3D] = []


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
	# t: 0.0 = 溫暖晨光白天, 0.5 = 黃昏夕陽, 1.0 = 靛藍暖燈夜晚
	var k := clampf(t, 0.0, 1.0)
	if _env != null:
		var day_bg := Color("#f3dfd0")
		var dusk_bg := Color("#e8b896")
		var night_bg := Color("#2c3550")
		_env.background_color = day_bg.lerp(dusk_bg, k * 2.0) if k < 0.5 else dusk_bg.lerp(night_bg, (k - 0.5) * 2.0)
		_env.ambient_light_color = Color("#fff3e2").lerp(Color("#6d7ba8"), k * 0.7)
		_env.ambient_light_energy = lerpf(0.68, 0.32, k)

	if _sun != null:
		_sun.light_color = Color("#fff0d4").lerp(Color("#ff9b54"), minf(1.0, k * 1.4))
		_sun.light_energy = lerpf(1.18, 0.28, k)

	for l in _lantern_lights:
		if is_instance_valid(l):
			l.light_energy = lerpf(0.85, 2.35, k)


func _build_environment() -> void:
	# 柔和暖色吉卜力風格天空與泛光環境
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("#f3dfd0")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#fff3e2")
	_env.ambient_light_energy = 0.65
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.glow_bloom = 0.15

	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("#fff0d4")
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	_sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	add_child(_sun)


func _build_floor_and_walls() -> void:
	var total_w := cols * TILE_SIZE
	var total_d := rows * TILE_SIZE

	# 網格地板：左側奶油磁磚廚房、右側暖色檜木用餐區
	for gx in range(cols):
		for gz in range(rows):
			var is_kitchen := gx < 4
			var checker := (gx + gz) % 2 == 0
			var col := Color("#fff8ef") if (is_kitchen and checker) else \
				Color("#f2e6d8") if is_kitchen else \
				Color("#d9ae7e") if checker else Color("#cfa06e")

			var tile := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(TILE_SIZE - 0.03, 0.18, TILE_SIZE - 0.03)
			tile.mesh = box
			tile.material_override = _make_mat(col, 0.72)
			var pos := grid_to_world(gx, gz)
			tile.position = Vector3(pos.x, -0.09, pos.z)
			_floor_root.add_child(tile)

	# 靜態地板碰撞體（讓角色穩穩站著）
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(total_w + 1.0, 0.4, total_d + 1.0)
	floor_shape.shape = fbox
	floor_shape.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_shape)
	_floor_root.add_child(floor_body)

	# 溫暖米色泥牆（後牆）+ 木柱 + 格子窗 + 和紙燈籠
	var back_z := -total_d * 0.5 - 0.18
	_add_wall(Vector3(0.0, 1.5, back_z), Vector3(total_w + 0.5, 3.0, 0.32), Color("#f8e9d6"))
	_add_wall(Vector3(-total_w * 0.5 - 0.18, 0.9, 0.0), Vector3(0.32, 1.8, total_d + 0.4), Color("#ecd5bc"))
	_add_wall(Vector3(total_w * 0.5 + 0.18, 0.9, 0.0), Vector3(0.32, 1.8, total_d + 0.4), Color("#ecd5bc"))

	# 木質支柱
	for px in [-total_w * 0.5, 0.0, total_w * 0.5]:
		var pillar := MeshInstance3D.new()
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(0.24, 3.1, 0.28)
		pillar.mesh = pmesh
		pillar.material_override = _make_mat(Color("#7f5539"), 0.8)
		pillar.position = Vector3(px, 1.55, back_z + 0.08)
		_floor_root.add_child(pillar)

	# 兩扇暖光障子格子窗
	for wx in [-total_w * 0.25, total_w * 0.25]:
		var window_glass := MeshInstance3D.new()
		var wmesh := BoxMesh.new()
		wmesh.size = Vector3(2.6, 1.3, 0.08)
		window_glass.mesh = wmesh
		var wmat := _make_mat(Color("#d8eef8"), 0.3)
		wmat.emission_enabled = true
		wmat.emission = Color("#cbe8f6")
		wmat.emission_energy_multiplier = 0.25
		window_glass.material_override = wmat
		window_glass.position = Vector3(wx, 1.75, back_z + 0.16)
		_floor_root.add_child(window_glass)

	# 靛藍色日式暖簾（掛於吧台上方）
	for i in range(4):
		var cloth := MeshInstance3D.new()
		var cmesh := BoxMesh.new()
		cmesh.size = Vector3(0.7, 0.72, 0.05)
		cloth.mesh = cmesh
		cloth.material_override = _make_mat(Color("#3d5a80"), 0.85)
		cloth.position = Vector3(-1.2 + i * 0.8, 2.5, back_z + 0.25)
		_floor_root.add_child(cloth)

	# 三盞暖黃和紙燈籠（營造暖燈小館氛圍）
	for lx in [-3.4, 0.0, 3.4]:
		_add_lantern(Vector3(lx, 2.55, back_z + 0.55))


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

	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.52
	bulb.mesh = sph
	var mat := _make_mat(Color("#ffe29a"), 0.4)
	mat.emission_enabled = true
	mat.emission = Color("#ffb703")
	mat.emission_energy_multiplier = 1.3
	bulb.material_override = mat
	holder.add_child(bulb)

	var light := OmniLight3D.new()
	light.light_color = Color("#ffcf77")
	light.light_energy = 1.15
	light.omni_range = 7.2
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
