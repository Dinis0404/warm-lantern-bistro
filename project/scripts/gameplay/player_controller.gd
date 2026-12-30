class_name PlayerController
extends CharacterBody3D
## 暖燈雙人小館角色控制器（可愛圓潤店主 + 散步與比心表情）

@export var player_index: int = 1 # 1 = WASD, 2 = 方向鍵
@export var display_name: String = "店長"
@export var outfit_color: Color = Color("#f28482")
@export var base_speed: float = 4.8

var _visual: Node3D
var _emote_label: Label3D
var _emote_timer: float = 0.0
var _walk_bob: float = 0.0


func _ready() -> void:
	_build_collision()
	_build_cute_chef_visual()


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

	# 眼睛
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("#3a2e25")
	for ex in [-0.11, 0.11]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.05
		eye.mesh = es
		eye.position = Vector3(ex, 0.78, 0.31)
		eye.material_override = eye_mat
		_visual.add_child(eye)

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
		var target_yaw := atan2(dir.x, dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 10.0 * delta)
		_walk_bob += delta * 11.0
		_visual.position.y = absf(sin(_walk_bob)) * 0.08
	else:
		_visual.position.y = lerpf(_visual.position.y, 0.0, 10.0 * delta)

	if player_index == 1 and Input.is_action_just_pressed("emote"):
		trigger_emote("heart")

	if _emote_timer > 0.0:
		_emote_timer -= delta
		_emote_label.position.y = 1.85 + (1.2 - _emote_timer) * 0.25
		if _emote_timer <= 0.0:
			_emote_label.visible = false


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
