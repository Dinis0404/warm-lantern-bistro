class_name PlayerController
extends CharacterBody3D
## 暖燈雙人小館角色控制器（可愛圓潤店主 + 散步與比心表情）

@export var player_index: int = 1 # 1 = WASD, 2 = 方向鍵
@export var display_name: String = "店長"
@export var outfit_color: Color = Color("#f28482")
@export var base_speed: float = 4.8
@export var world_path: NodePath
@export var customer_ai_path: NodePath
@export var layout_controller_path: NodePath
@export var net_adapter_path: NodePath

signal feedback_message(msg: String)
signal held_item_changed(player_index: int, item: Dictionary)

var held_item: Dictionary = {}
var remote_controlled: bool = false
var _remote_target_pos: Vector3 = Vector3.ZERO
var _remote_target_yaw: float = 0.0

var _visual: Node3D
var _hold_slot: Node3D
var _held_visual: Node3D
var _emote_label: Label3D
var _emote_timer: float = 0.0
var _walk_bob: float = 0.0
var _facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var _world: BistroWorld
var _customer_ai: CustomerAI
var _layout_ctrl: GridLayoutController
var _net: ENetAdapter
var _highlighted_station: StationNode = null


func _ready() -> void:
	_build_collision()
	_build_cute_chef_visual()
	if not world_path.is_empty():
		_world = get_node_or_null(world_path)
	if not customer_ai_path.is_empty():
		_customer_ai = get_node_or_null(customer_ai_path)
	if not layout_controller_path.is_empty():
		_layout_ctrl = get_node_or_null(layout_controller_path)
	if not net_adapter_path.is_empty():
		_net = get_node_or_null(net_adapter_path)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.1
	col.shape = cap
	col.position.y = 0.55
	add_child(col)


func _build_cute_chef_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	# 身體（圓潤膠囊）
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.34
	cap.height = 0.92
	body.mesh = cap
	body.position.y = 0.52
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = outfit_color
	body_mat.roughness = 0.55
	body.material_override = body_mat
	_visual.add_child(body)

	# 奶油白圍裙
	var apron := MeshInstance3D.new()
	var abox := BoxMesh.new()
	abox.size = Vector3(0.42, 0.42, 0.14)
	apron.mesh = abox
	apron.position = Vector3(0.0, 0.42, 0.28)
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color("#fffaf2")
	white_mat.roughness = 0.8
	apron.material_override = white_mat
	_visual.add_child(apron)

	# 日式頭巾（鉢巻）
	var band := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.34
	band.mesh = torus
	band.position.y = 0.92
	band.material_override = white_mat
	_visual.add_child(band)

	# 眼睛與可愛腮紅
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("#3a2e25")
	var cheek_mat := StandardMaterial3D.new()
	cheek_mat.albedo_color = Color("#ffb4a2")
	for ex in [-0.11, 0.11]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.048
		eye.mesh = es
		eye.position = Vector3(ex, 0.79, 0.31)
		eye.material_override = eye_mat
		_visual.add_child(eye)

		var cheek := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 0.042
		cheek.mesh = cs
		cheek.position = Vector3(ex * 1.65, 0.72, 0.29)
		cheek.material_override = cheek_mat
		_visual.add_child(cheek)

	# 可愛圓短手與小木屐鞋
	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color("#6f452d")
	for sx in [-0.38, 0.38]:
		var arm := MeshInstance3D.new()
		var ac := CapsuleMesh.new()
		ac.radius = 0.08
		ac.height = 0.28
		arm.mesh = ac
		arm.position = Vector3(sx, 0.52, 0.08)
		arm.rotation.z = 0.32 if sx < 0 else -0.32
		arm.material_override = body_mat
		_visual.add_child(arm)

	for fx in [-0.14, 0.14]:
		var foot := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.14, 0.1, 0.22)
		foot.mesh = fb
		foot.position = Vector3(fx, 0.05, 0.06)
		foot.material_override = shoe_mat
		_visual.add_child(foot)

	# 手持物品掛載點
	_hold_slot = Node3D.new()
	_hold_slot.position = Vector3(0.0, 0.62, 0.56)
	_visual.add_child(_hold_slot)

	# 頭頂名字牌
	var name_lbl := Label3D.new()
	name_lbl.text = display_name
	name_lbl.pixel_size = 0.006
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.position = Vector3(0.0, 1.45, 0.0)
	name_lbl.modulate = Color("#4a3f35")
	name_lbl.outline_modulate = Color("#fff8f0")
	name_lbl.outline_size = 8
	add_child(name_lbl)

	# 比心表情氣泡
	_emote_label = Label3D.new()
	_emote_label.text = "♥"
	_emote_label.pixel_size = 0.012
	_emote_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emote_label.position = Vector3(0.0, 1.85, 0.0)
	_emote_label.modulate = Color("#f28482")
	_emote_label.visible = false
	add_child(_emote_label)


func _physics_process(delta: float) -> void:
	if remote_controlled:
		global_position = global_position.lerp(_remote_target_pos, 14.0 * delta)
		if _visual != null:
			_visual.rotation.y = lerp_angle(_visual.rotation.y, _remote_target_yaw, 14.0 * delta)
		return

	if _layout_ctrl != null and _layout_ctrl.is_active:
		velocity = Vector3.ZERO
		if _highlighted_station != null:
			_highlighted_station.set_highlighted(false)
			_highlighted_station = null
		return

	var dir := _read_move_input()
	var move_mult := float(GameState.buffs.get("move_speed", 1.0))
	var target_vel := dir * base_speed * move_mult

	velocity.x = lerpf(velocity.x, target_vel.x, 12.0 * delta)
	velocity.z = lerpf(velocity.z, target_vel.z, 12.0 * delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	if dir.length_squared() > 0.01:
		_facing = dir.normalized()
		var target_yaw := atan2(dir.x, dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 10.0 * delta)
		_walk_bob += delta * 11.0
		_visual.position.y = absf(sin(_walk_bob)) * 0.08
	else:
		_visual.position.y = lerpf(_visual.position.y, 0.0, 10.0 * delta)

	_update_station_highlight()

	var interact_action := "interact" if player_index == 1 else "p2_interact"
	if Input.is_action_just_pressed(interact_action):
		_try_interact()

	if player_index == 1 and Input.is_action_just_pressed("emote"):
		trigger_emote("heart")
	elif player_index == 2 and Input.is_key_pressed(KEY_SLASH):
		if _emote_timer <= 0.0:
			trigger_emote("heart")

	if _emote_timer > 0.0:
		_emote_timer -= delta
		_emote_label.position.y = 1.85 + (1.2 - _emote_timer) * 0.25
		if _emote_timer <= 0.0:
			_emote_label.visible = false


func get_visual_yaw() -> float:
	return _visual.rotation.y if _visual != null else 0.0


func get_facing_dir() -> Vector3:
	return _facing


func apply_remote_state(pos: Vector3, yaw: float, item: Dictionary) -> void:
	_remote_target_pos = pos
	_remote_target_yaw = yaw
	if JSON.stringify(held_item) != JSON.stringify(item):
		set_held_item(item)


func set_held_item(new_item: Dictionary) -> void:
	var was_empty := held_item.is_empty()
	held_item = new_item.duplicate(true)
	if _held_visual != null:
		_held_visual.queue_free()
		_held_visual = null
	if not held_item.is_empty():
		_held_visual = ItemVisuals.build_item_mesh(held_item)
		_hold_slot.add_child(_held_visual)
		if was_empty:
			CozyAudio.play_pickup()
	elif not was_empty:
		CozyAudio.play_place()
	held_item_changed.emit(player_index, held_item)


func _update_station_highlight() -> void:
	if _world == null or player_index != 1:
		return
	var near := _world.find_nearest_station(global_position, _facing)
	if near != _highlighted_station:
		if _highlighted_station != null:
			_highlighted_station.set_highlighted(false)
		_highlighted_station = near
		if _highlighted_station != null:
			_highlighted_station.set_highlighted(true)


func _try_interact() -> void:
	if _net != null and _net.is_online and not _net.is_host:
		_net.send_remote_interact(player_index)
		return
	if _world == null:
		return
	var near := _world.find_nearest_station(global_position, _facing)
	if near == null:
		return
	var msg := near.interact(self, _customer_ai)
	if not msg.is_empty():
		feedback_message.emit(msg)


func trigger_emote(emote_id: String = "heart") -> void:
	_emote_timer = 1.2
	_emote_label.visible = true
	EventBus.player_emoted.emit("p%d" % player_index, emote_id)


func _read_move_input() -> Vector3:
	var x := 0.0
	var z := 0.0
	if player_index == 1:
		x = Input.get_axis("move_left", "move_right")
		z = Input.get_axis("move_up", "move_down")
	else:
		x = Input.get_axis("p2_left", "p2_right")
		z = Input.get_axis("p2_up", "p2_down")
	var v := Vector3(x, 0.0, z)
	return v.normalized() if v.length() > 1.0 else v
