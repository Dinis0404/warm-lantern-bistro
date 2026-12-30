class_name PerkSystem
extends Node
## 小館靈感卡系統（純正向獎勵：二選一，解鎖新食譜或暖心增益，零負面懲罰）

@export var layout_controller_path: NodePath

signal perk_choices_ready(choices: Array)

var _layout_ctrl: GridLayoutController
var _next_perk_served: int = 3


func _ready() -> void:
	if not layout_controller_path.is_empty():
		_layout_ctrl = get_node_or_null(layout_controller_path)
	_next_perk_served = maxi(3, GameState.total_served + 3)
	EventBus.order_served.connect(_on_order_served)


func _on_order_served(_cust_id: String, _recipe_id: String, _prefs: Array, _tips: int) -> void:
	if GameState.total_served >= _next_perk_served:
		_next_perk_served += 3
		offer_perk_choices()


func offer_perk_choices() -> void:
	var pool: Array = []
	for p in DataRegistry.perks:
		var perk: Dictionary = p
		if str(perk.get("type", "")) == "recipe":
			var rid := str(perk.get("recipe_id", ""))
			if GameState.unlocked_recipes.has(rid):
				continue
		pool.append(perk)

	if pool.is_empty():
		return

	pool.shuffle()
	var choices := pool.slice(0, mini(2, pool.size()))
	perk_choices_ready.emit(choices)


func apply_perk(perk: Dictionary) -> String:
	var pid := str(perk.get("id", ""))
	if not GameState.taken_perks.has(pid):
		GameState.taken_perks.append(pid)

	var ptype := str(perk.get("type", ""))
	if ptype == "recipe":
		var rid := str(perk.get("recipe_id", ""))
		if not rid.is_empty() and not GameState.unlocked_recipes.has(rid):
			GameState.unlocked_recipes.append(rid)
			EventBus.recipe_unlocked.emit(rid)
		# 解鎖味噌拉麵時貼心贈送味噌高湯鍋到倉庫或店面！
		if rid == "ramen_miso":
			GameState.layout["warehouse"].append("soup_pot_miso")
			EventBus.furniture_changed.emit("perk_gift", {"type": "soup_pot_miso"})
	elif ptype == "buff":
		var stat := str(perk.get("stat", ""))
		var amt := float(perk.get("amount", 0.0))
		if stat == "bonus_tip":
			GameState.buffs["bonus_tip"] = int(GameState.buffs.get("bonus_tip", 0)) + int(amt)
		else:
			GameState.buffs[stat] = float(GameState.buffs.get(stat, 1.0)) + amt

	EventBus.perk_selected.emit(pid)
	SaveManager.save_slot()
	return "獲得靈感卡：%s！" % str(perk.get("title", pid))
