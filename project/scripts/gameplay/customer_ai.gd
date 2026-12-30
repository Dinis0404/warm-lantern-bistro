class_name CustomerAI
extends Node3D
## 零壓力溫馨客人管理器（無倒數、不氣走、達成喜好加贈愛心與小費）

@export var world_path: NodePath

var _world: BistroWorld
var _customers: Array[Dictionary] = []
var _spawn_timer: float = 1.5
var _uid_counter: int = 1


func _ready() -> void:
	if not world_path.is_empty():
		_world = get_node_or_null(world_path)


func get_active_customer_count() -> int:
	return _customers.size()


func _process(delta: float) -> void:
	if _world == null:
		return

	# 只有在 OPEN 營業階段才會迎接新客人（PREP 與 CLOSING 不進新客）
	if GameState.day_phase == "OPEN":
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_try_welcome_guest()
			_spawn_timer = 6.0

	# 處理正在開心用餐的客人
	for i in range(_customers.size() - 1, -1, -1):
		var c: Dictionary = _customers[i]
		if c["state"] == "eating":
			c["timer"] -= delta
			if c["timer"] <= 0.0:
				var tbl: StationNode = c["table"]
				if tbl != null:
					tbl.seated_customer = null
					tbl.set_table_item(CookingSystem.make_item("dirty_bowl"))
				var node: Node3D = c["node"]
				if is_instance_valid(node):
					node.queue_free()
				_customers.remove_at(i)


func _try_welcome_guest() -> void:
	var free_tables: Array[StationNode] = []
	for st in _world.station_nodes.values():
		if st is StationNode and st.station_type == "table_duo" and st.seated_customer == null and st.item.is_empty():
			free_tables.append(st)
	if free_tables.is_empty():
		return

	var table: StationNode = free_tables[randi() % free_tables.size()]
	var regulars: Array = DataRegistry.customers.get("regulars", [])
	var guest_id := "guest_%d" % _uid_counter
	var guest_name := "暖心食客"
	var guest_color := Color("#a8dadc")
	var recipe_id := _pick_unlocked_recipe()
	var pref_tag := ""

	if not regulars.is_empty() and randf() < 0.7:
		var reg: Dictionary = regulars[randi() % regulars.size()]
		guest_id = str(reg.get("id", guest_id))
		guest_name = str(reg.get("name", guest_name))
		guest_color = Color(str(reg.get("color", "#a8dadc")))
		var fav := str(reg.get("favorite_recipe", ""))
		if GameState.unlocked_recipes.has(fav):
			recipe_id = fav
			pref_tag = str(reg.get("favorite_tag", ""))

	var cust_node := _build_guest_visual(guest_id, guest_name, guest_color, recipe_id, pref_tag)
	cust_node.position = table.position + Vector3(0.0, 0.0, 0.85)
	cust_node.rotation.y = PI
	add_child(cust_node)

	table.seated_customer = cust_node
	_uid_counter += 1
	_customers.append({
		"uid": "c_%d" % _uid_counter,
		"guest_id": guest_id,
		"guest_name": guest_name,
		"recipe_id": recipe_id,
		"pref_tag": pref_tag,
		"table": table,
		"node": cust_node,
		"state": "waiting",
		"timer": 0.0,
	})


func try_serve_table(table: StationNode, player: PlayerController) -> String:
	var target_idx := -1
	for i in range(_customers.size()):
		if _customers[i]["table"] == table and _customers[i]["state"] == "waiting":
			target_idx = i
			break
	if target_idx == -1:
		return ""

	var c: Dictionary = _customers[target_idx]
	var eval := CookingSystem.evaluate_order(c["recipe_id"], c["pref_tag"], player.held_item)
	if not eval.get("matched", false):
		var rec := DataRegistry.get_recipe(c["recipe_id"])
		return "%s 點的是「%s」喔～慢慢來沒關係！" % [c["guest_name"], str(rec.get("name", c["recipe_id"]))]

	var rec_def := DataRegistry.get_recipe(c["recipe_id"])
	var base_price := int(rec_def.get("price", 80))
	var base_hearts := int(rec_def.get("hearts", 2))
	var total_tips := GameState.get_cozy_tip_bonus() + int(eval.get("bonus_coins", 0))
	var earned_coins := base_price + total_tips
	var earned_hearts := base_hearts + int(eval.get("bonus_hearts", 0))

	# 擺上餐點給客人享用
	table.set_table_item(player.held_item)
	player.set_held_item({})

	c["state"] = "eating"
	c["timer"] = 4.2
	var lbl := (c["node"] as Node3D).get_node_or_null("OrderLabel") as Label3D
	if lbl != null:
		lbl.text = "♥ 好好吃！+%d 金幣" % earned_coins
		lbl.modulate = Color("#e76f51")

	GameState.record_served_order(c["guest_id"], c["recipe_id"], earned_coins, earned_hearts)
	EventBus.order_served.emit(c["guest_id"], c["recipe_id"], eval.get("matched_prefs", []), total_tips)
	SaveManager.save_slot()

	var pref_note := "（達成喜好加分！）" if not (eval.get("matched_prefs", []) as Array).is_empty() else ""
	return "送餐成功！+%d 金幣・+%d 愛心 %s" % [earned_coins, earned_hearts, pref_note]


func _pick_unlocked_recipe() -> String:
	if GameState.unlocked_recipes.is_empty():
		return "ramen_shoyu"
	return GameState.unlocked_recipes[randi() % GameState.unlocked_recipes.size()]


func _build_guest_visual(guest_id: String, guest_name: String, color: Color, recipe_id: String, pref_tag: String) -> Node3D:
	var root := Node3D.new()

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 0.84
	body.mesh = cap
	body.position.y = 0.46
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = color
	bmat.roughness = 0.6
	body.material_override = bmat
	root.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.26
	head.mesh = sph
	head.position.y = 1.02
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#fff3e6") if guest_id == "guest_usagi" else Color("#fde4cf")
	hmat.roughness = 0.65
	head.material_override = hmat
	root.add_child(head)

	# 可愛動物耳朵（讓阿狸／小橘貓／白兔小姐一眼就認得出來！）
	for ex in [-0.15, 0.15]:
		var ear := MeshInstance3D.new()
		if guest_id == "guest_usagi":
			var ec := CapsuleMesh.new()
			ec.radius = 0.055
			ec.height = 0.28
			ear.mesh = ec
			ear.position = Vector3(ex * 0.8, 1.34, 0.0)
			ear.material_override = hmat
		elif guest_id == "guest_neko":
			var ep := PrismMesh.new()
			ep.size = Vector3(0.14, 0.16, 0.08)
			ear.mesh = ep
			ear.position = Vector3(ex, 1.24, 0.0)
			ear.material_override = bmat
		else:
			var es := SphereMesh.new()
			es.radius = 0.08
			ear.mesh = es
			ear.position = Vector3(ex * 1.1, 1.22, 0.0)
			ear.material_override = bmat
		root.add_child(ear)

	# 眼睛與腮紅
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("#3a2e25")
	for ex in [-0.09, 0.09]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.036
		eye.mesh = es
		eye.position = Vector3(ex, 1.05, 0.24)
		eye.material_override = eye_mat
		root.add_child(eye)

	var rec := DataRegistry.get_recipe(recipe_id)
	var pref_txt := CookingSystem.get_pref_label(pref_tag)
	var order_text := "%s\n點餐：%s" % [guest_name, str(rec.get("name", recipe_id))]
	if not pref_txt.is_empty():
		order_text += "\n(%s)" % pref_txt

	var lbl := Label3D.new()
	lbl.name = "OrderLabel"
	lbl.text = order_text
	lbl.pixel_size = 0.0055
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.78, 0.0)
	lbl.modulate = Color("#4a3f35")
	lbl.outline_modulate = Color("#fffdf7")
	lbl.outline_size = 8
	root.add_child(lbl)

	return root
