class_name ItemVisuals
extends RefCounted
## 可愛低多邊形 3D 日式料理模型產生器（拉麵、飯糰、抹茶、碗盤與食材）


static func build_item_mesh(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	if item.is_empty():
		return root

	var t := str(item.get("type", ""))
	var ings: Array = item.get("ingredients", [])

	if t == "matcha":
		_build_matcha_cup(root)
	elif t == "dirty_bowl":
		_build_ceramic_bowl(root, Color("#b8b2a6"))
	elif t == "bowl" or t.begins_with("ramen_") or t.begins_with("onigiri_") or t.begins_with("sushi_"):
		_build_ceramic_bowl(root, Color("#3a322d") if (t.begins_with("ramen_") or ings.has("noodle_cooked") or ings.has("broth_shoyu")) else Color("#fffaf0"))
		_build_dish_layers(root, t, ings)
	else:
		_build_single_ingredient(root, t)

	return root


static func _build_ceramic_bowl(parent: Node3D, color: Color) -> void:
	var bowl := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.18
	cyl.height = 0.18
	bowl.mesh = cyl
	bowl.position.y = 0.09
	bowl.material_override = _mat(color, 0.35)
	parent.add_child(bowl)


static func _build_dish_layers(parent: Node3D, dish_type: String, ings: Array) -> void:
	var list := ings.duplicate()
	if list.is_empty():
		if dish_type == "ramen_shoyu":
			list = ["noodle_cooked", "broth_shoyu", "chashu"]
		elif dish_type == "onigiri_salmon":
			list = ["rice_cooked", "salmon_slice", "nori"]

	# 高湯
	if list.has("broth_shoyu") or list.has("broth_miso"):
		var soup := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.25
		sc.bottom_radius = 0.24
		sc.height = 0.04
		soup.mesh = sc
		soup.position.y = 0.15
		soup.material_override = _mat(Color("#c98a4b") if list.has("broth_miso") else Color("#8c512c"), 0.2)
		parent.add_child(soup)

	# 熟拉麵
	if list.has("noodle_cooked"):
		var noodle := MeshInstance3D.new()
		var ns := SphereMesh.new()
		ns.radius = 0.18
		ns.height = 0.12
		noodle.mesh = ns
		noodle.position.y = 0.18
		noodle.material_override = _mat(Color("#f2cc7e"), 0.65)
		parent.add_child(noodle)

	# 叉燒肉片
	if list.has("chashu"):
		var meat := MeshInstance3D.new()
		var mc := CylinderMesh.new()
		mc.top_radius = 0.11
		mc.bottom_radius = 0.11
		mc.height = 0.04
		meat.mesh = mc
		meat.position = Vector3(-0.08, 0.22, 0.04)
		meat.material_override = _mat(Color("#a85d42"), 0.6)
		parent.add_child(meat)

	# 溏心蛋（蛋白 + 橘黃蛋黃）
	if list.has("egg_soft"):
		var egg := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.08
		es.height = 0.06
		egg.mesh = es
		egg.position = Vector3(0.11, 0.22, -0.04)
		egg.material_override = _mat(Color("#fff8e7"), 0.4)
		parent.add_child(egg)

		var yolk := MeshInstance3D.new()
		var ys := SphereMesh.new()
		ys.radius = 0.045
		ys.height = 0.04
		yolk.mesh = ys
		yolk.position = Vector3(0.11, 0.24, -0.04)
		yolk.material_override = _mat(Color("#ff9f1c"), 0.3)
		parent.add_child(yolk)

	# 白飯 / 飯糰
	if list.has("rice_cooked"):
		var rice := MeshInstance3D.new()
		var rp := PrismMesh.new()
		rp.size = Vector3(0.28, 0.24, 0.16)
		rice.mesh = rp
		rice.position.y = 0.22
		rice.material_override = _mat(Color("#fffdf7"), 0.8)
		parent.add_child(rice)

	# 鮭魚片
	if list.has("salmon_slice"):
		var fish := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.18, 0.05, 0.14)
		fish.mesh = fb
		fish.position = Vector3(0.0, 0.28, 0.02)
		fish.material_override = _mat(Color("#ff8a75"), 0.35)
		parent.add_child(fish)

	# 海苔片
	if list.has("nori"):
		var nori := MeshInstance3D.new()
		var nb := BoxMesh.new()
		nb.size = Vector3(0.16, 0.14, 0.18)
		nori.mesh = nb
		nori.position = Vector3(0.0, 0.17, 0.0)
		nori.material_override = _mat(Color("#253237"), 0.85)
		parent.add_child(nori)


static func _build_matcha_cup(parent: Node3D) -> void:
	var cup := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.14
	cyl.bottom_radius = 0.11
	cyl.height = 0.22
	cup.mesh = cyl
	cup.position.y = 0.11
	cup.material_override = _mat(Color("#e9e0d2"), 0.45)
	parent.add_child(cup)

	var tea := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.12
	tc.bottom_radius = 0.12
	tc.height = 0.03
	tea.mesh = tc
	tea.position.y = 0.21
	tea.material_override = _mat(Color("#6a994e"), 0.35)
	parent.add_child(tea)


static func _build_single_ingredient(parent: Node3D, ing_type: String) -> void:
	var def := DataRegistry.get_ingredient(ing_type)
	var col := Color(str(def.get("color", "#f4c98e")))
	var m := MeshInstance3D.new()
	if ing_type == "salmon_raw" or ing_type == "salmon_slice":
		var b := BoxMesh.new()
		b.size = Vector3(0.28, 0.08 if ing_type == "salmon_slice" else 0.14, 0.18)
		m.mesh = b
		m.position.y = 0.08
	elif ing_type == "nori":
		var b := BoxMesh.new()
		b.size = Vector3(0.26, 0.03, 0.26)
		m.mesh = b
		m.position.y = 0.04
	else:
		var s := SphereMesh.new()
		s.radius = 0.16
		s.height = 0.18
		m.mesh = s
		m.position.y = 0.11
	m.material_override = _mat(col, 0.6)
	parent.add_child(m)


static func _mat(color: Color, roughness: float = 0.6) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat
