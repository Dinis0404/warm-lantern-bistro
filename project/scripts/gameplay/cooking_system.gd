class_name CookingSystem
extends RefCounted
## 日式料理組裝、配對與客製喜好判定（零懲罰設計）

const DISH_ALLOWED_INGREDIENTS: Array[String] = [
	"noodle_cooked",
	"broth_shoyu",
	"broth_miso",
	"chashu",
	"egg_soft",
	"scallion",
	"rice_cooked",
	"salmon_slice",
	"nori",
]


static func make_item(item_type: String, ingredients: Array = []) -> Dictionary:
	return {
		"type": item_type,
		"ingredients": ingredients.duplicate(),
	}


static func is_container_dish(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	var t := str(item.get("type", ""))
	return t == "bowl" or t.begins_with("ramen_") or t.begins_with("onigiri_") or t.begins_with("sushi_")


static func can_add_ingredient(dish: Dictionary, ing_type: String) -> bool:
	if not is_container_dish(dish):
		return false
	if not DISH_ALLOWED_INGREDIENTS.has(ing_type):
		return false
	var list: Array = dish.get("ingredients", [])
	return not list.has(ing_type)


static func add_ingredient_to_dish(dish: Dictionary, ing_type: String) -> bool:
	if not can_add_ingredient(dish, ing_type):
		return false
	var list: Array = dish.get("ingredients", [])
	list.append(ing_type)
	dish["ingredients"] = list
	var resolved := resolve_recipe_from_ingredients(list)
	if not resolved.is_empty():
		dish["type"] = resolved
	return true


static func resolve_recipe_from_ingredients(list: Array) -> String:
	# 優先匹配需要最多基礎食材的食譜（例如味噌拉麵 > 醬油拉麵）
	var best_id := ""
	var best_len := 0
	for rid in DataRegistry.recipes.keys():
		var rec: Dictionary = DataRegistry.recipes[rid]
		var needs: Array = rec.get("base_ingredients", [])
		if needs.is_empty():
			continue
		var all_present := true
		for req in needs:
			if not list.has(req):
				all_present = false
				break
		if all_present and needs.size() > best_len:
			best_len = needs.size()
			best_id = str(rid)
	return best_id


static func evaluate_order(order_recipe_id: String, pref_tag: String, served_item: Dictionary) -> Dictionary:
	if served_item.is_empty():
		return {"matched": false}
	var item_type := str(served_item.get("type", ""))
	var ings: Array = served_item.get("ingredients", [])

	var matched := (item_type == order_recipe_id)
	if not matched and not ings.is_empty():
		matched = (resolve_recipe_from_ingredients(ings) == order_recipe_id)
	if not matched:
		return {"matched": false}

	var matched_prefs: Array[String] = []
	var bonus_coins := 0
	var bonus_hearts := 0

	if pref_tag == "add_egg" and ings.has("egg_soft"):
		matched_prefs.append("add_egg")
		bonus_coins += 25
		bonus_hearts += 1
	elif pref_tag == "extra_nori" and ings.has("nori"):
		matched_prefs.append("extra_nori")
		bonus_coins += 15
		bonus_hearts += 1
	elif pref_tag == "extra_warm" and item_type == "matcha":
		matched_prefs.append("extra_warm")
		bonus_coins += 15
		bonus_hearts += 1

	return {
		"matched": true,
		"matched_prefs": matched_prefs,
		"bonus_coins": bonus_coins,
		"bonus_hearts": bonus_hearts,
	}


static func get_item_display_name(item: Dictionary) -> String:
	if item.is_empty():
		return "空手"
	var t := str(item.get("type", ""))
	if t == "bowl":
		var ings: Array = item.get("ingredients", [])
		if ings.is_empty():
			return "潔淨拉麵碗"
		return "組裝中 (%d 料)" % ings.size()
	if t == "dirty_bowl":
		return "待洗碗盤"
	var rec := DataRegistry.get_recipe(t)
	if not rec.is_empty():
		return str(rec.get("name", t))
	var ing := DataRegistry.get_ingredient(t)
	if not ing.is_empty():
		return str(ing.get("name", t))
	return t


static func get_pref_label(pref_tag: String) -> String:
	match pref_tag:
		"add_egg":
			return "想加溏心蛋"
		"extra_nori":
			return "喜歡香海苔"
		"extra_warm":
			return "熱熱喝最棒"
		"no_scallion":
			return "少蔥清爽"
		_:
			return ""
