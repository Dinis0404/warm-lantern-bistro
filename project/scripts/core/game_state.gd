extends Node
## 核心遊戲狀態（Autoload: GameState）
## 集中管理金幣、愛心、天數、已解鎖菜單、裝修配置與未來擴充欄位。

var shop_name: String = "暖燈雙人小館"
var day: int = 1
var day_phase: String = "PREP" # PREP | OPEN | CLOSING | SUMMARY
var coins: int = 300
var hearts: int = 0
var total_served: int = 0

var unlocked_recipes: Array[String] = []
var recipe_mastery: Dictionary = {}
var taken_perks: Array[String] = []
var buffs: Dictionary = {
	"cook_speed": 1.0,
	"bonus_tip": 0,
	"move_speed": 1.0,
}

var layout: Dictionary = {
	"placed": [],
	"warehouse": [],
}

var customization: Dictionary = {
	"floor_theme": "warm_oak",
	"wall_theme": "cream_wood",
	"curtain_style": "indigo_classic",
}

var guests_met: Dictionary = {}
var extensions: Dictionary = {}


func _ready() -> void:
	_init_defaults()


func _init_defaults() -> void:
	unlocked_recipes.clear()
	for rid in DataRegistry.recipes.keys():
		var rec: Dictionary = DataRegistry.recipes[rid]
		if rec.get("unlocked_by_default", false):
			unlocked_recipes.append(rid)

	if layout["placed"].is_empty():
		layout["placed"] = get_default_layout()


func get_default_layout() -> Array:
	return [
		# 後廚上排：生麵 -> 煮麵鍋 -> 高湯 -> 叉燒 -> 溏心蛋
		{"uid": "st_01", "type": "crate_noodle", "gx": 0, "gz": 0, "rot": 0},
		{"uid": "st_02", "type": "noodle_boiler", "gx": 1, "gz": 0, "rot": 0},
		{"uid": "st_03", "type": "soup_pot", "gx": 2, "gz": 0, "rot": 0},
		{"uid": "st_04", "type": "crate_chashu", "gx": 3, "gz": 0, "rot": 0},
		{"uid": "st_05", "type": "crate_egg", "gx": 4, "gz": 0, "rot": 0},
		# 後廚左側：碗盤架、電鍋、鮮魚、砧板、海苔、水槽、回收桶
		{"uid": "st_06", "type": "bowl_rack", "gx": 0, "gz": 1, "rot": 1},
		{"uid": "st_07", "type": "rice_cooker", "gx": 0, "gz": 2, "rot": 1},
		{"uid": "st_08", "type": "crate_salmon", "gx": 0, "gz": 3, "rot": 1},
		{"uid": "st_09", "type": "chopping_board", "gx": 0, "gz": 4, "rot": 1},
		{"uid": "st_10", "type": "crate_nori", "gx": 0, "gz": 5, "rot": 1},
		{"uid": "st_11", "type": "sink", "gx": 1, "gz": 5, "rot": 2},
		{"uid": "st_12", "type": "trash_bin", "gx": 2, "gz": 5, "rot": 2},
		# 傳菜吧台與抹茶茶台（廚房與用餐區交界）
		{"uid": "st_13", "type": "serve_bar", "gx": 4, "gz": 2, "rot": 1},
		{"uid": "st_14", "type": "counter", "gx": 4, "gz": 3, "rot": 1},
		{"uid": "st_15", "type": "tea_station", "gx": 4, "gz": 4, "rot": 1},
		# 用餐區與溫馨裝飾
		{"uid": "st_16", "type": "table_duo", "gx": 6, "gz": 1, "rot": 0},
		{"uid": "st_17", "type": "table_duo", "gx": 6, "gz": 4, "rot": 0},
		{"uid": "st_18", "type": "bonsai", "gx": 7, "gz": 0, "rot": 0},
		{"uid": "st_19", "type": "lantern_stand", "gx": 7, "gz": 5, "rot": 0},
	]


func get_cozy_tip_bonus() -> int:
	var total := int(buffs.get("bonus_tip", 0))
	for entry in layout.get("placed", []):
		var def := DataRegistry.get_station(str(entry.get("type", "")))
		total += int(def.get("cozy_bonus", 0)) * 5
	return total


func record_served_order(customer_id: String, recipe_id: String, earned_coins: int, earned_hearts: int) -> void:
	coins += earned_coins
	hearts += earned_hearts
	total_served += 1
	recipe_mastery[recipe_id] = int(recipe_mastery.get(recipe_id, 0)) + 1
	if not customer_id.is_empty():
		guests_met[customer_id] = int(guests_met.get(customer_id, 0)) + 1


func set_day_phase(new_phase: String) -> void:
	if day_phase == new_phase:
		return
	day_phase = new_phase
	EventBus.day_phase_changed.emit(day_phase, day)


func to_dict() -> Dictionary:
	return {
		"shop_name": shop_name,
		"day": day,
		"coins": coins,
		"hearts": hearts,
		"total_served": total_served,
		"unlocked_recipes": unlocked_recipes.duplicate(),
		"recipe_mastery": recipe_mastery.duplicate(true),
		"taken_perks": taken_perks.duplicate(),
		"buffs": buffs.duplicate(true),
		"layout": layout.duplicate(true),
		"customization": customization.duplicate(true),
		"guests_met": guests_met.duplicate(true),
		"extensions": extensions.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	shop_name = str(data.get("shop_name", shop_name))
	day = int(data.get("day", 1))
	coins = int(data.get("coins", 300))
	hearts = int(data.get("hearts", 0))
	total_served = int(data.get("total_served", 0))

	unlocked_recipes.clear()
	for r in data.get("unlocked_recipes", []):
		unlocked_recipes.append(str(r))
	if unlocked_recipes.is_empty():
		_init_defaults()

	recipe_mastery = data.get("recipe_mastery", {}).duplicate(true)
	taken_perks.clear()
	for p in data.get("taken_perks", []):
		taken_perks.append(str(p))

	var saved_buffs: Dictionary = data.get("buffs", {})
	for k in buffs.keys():
		if saved_buffs.has(k):
			buffs[k] = saved_buffs[k]

	var saved_layout: Dictionary = data.get("layout", {})
	if saved_layout.has("placed") and not saved_layout["placed"].is_empty():
		layout = saved_layout.duplicate(true)

	var saved_custom: Dictionary = data.get("customization", {})
	for k in customization.keys():
		if saved_custom.has(k):
			customization[k] = saved_custom[k]

	guests_met = data.get("guests_met", {}).duplicate(true)
	extensions = data.get("extensions", {}).duplicate(true)
