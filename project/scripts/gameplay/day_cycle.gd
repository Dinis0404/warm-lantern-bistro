class_name DayCycle
extends Node
## 悠閒日夜制管理器（PREP -> OPEN -> CLOSING -> SUMMARY -> PREP）
## 不強制趕人、無倒數懲罰，由玩家自主決定何時開店與打烊。

@export var world_path: NodePath
@export var customer_ai_path: NodePath

signal summary_ready(report: Dictionary)

var today_served: int = 0
var today_coins: int = 0
var today_hearts: int = 0
var _open_elapsed: float = 0.0

var _world: BistroWorld
var _customer_ai: CustomerAI


func _ready() -> void:
	if not world_path.is_empty():
		_world = get_node_or_null(world_path)
	if not customer_ai_path.is_empty():
		_customer_ai = get_node_or_null(customer_ai_path)

	EventBus.order_served.connect(_on_order_served)
	GameState.set_day_phase("PREP")
	_apply_lighting_for_phase("PREP", 0.0)


func _process(delta: float) -> void:
	if GameState.day_phase == "OPEN":
		_open_elapsed += delta
		# 柔和的日 -> 黃昏 -> 暖夜光影漸變（約 120 秒走完一輪，不強制結束）
		var t := clampf(_open_elapsed / 120.0, 0.0, 1.0)
		_apply_lighting_for_phase("OPEN", t)
	elif GameState.day_phase == "CLOSING":
		_apply_lighting_for_phase("CLOSING", 1.0)
		if _customer_ai == null or _customer_ai.get_active_customer_count() == 0:
			_enter_summary()


func start_business() -> void:
	if GameState.day_phase != "PREP":
		return
	today_served = 0
	today_coins = 0
	today_hearts = 0
	_open_elapsed = 0.0
	GameState.set_day_phase("OPEN")


func request_close_business() -> void:
	if GameState.day_phase != "OPEN":
		return
	GameState.set_day_phase("CLOSING")
	if _customer_ai == null or _customer_ai.get_active_customer_count() == 0:
		_enter_summary()


func start_next_day() -> void:
	if GameState.day_phase != "SUMMARY":
		return
	GameState.day += 1
	_open_elapsed = 0.0
	GameState.set_day_phase("PREP")
	_apply_lighting_for_phase("PREP", 0.0)
	SaveManager.save_slot()


func _enter_summary() -> void:
	if GameState.day_phase == "SUMMARY":
		return
	GameState.set_day_phase("SUMMARY")
	SaveManager.save_slot()
	summary_ready.emit({
		"day": GameState.day,
		"today_served": today_served,
		"today_coins": today_coins,
		"today_hearts": today_hearts,
		"total_coins": GameState.coins,
		"total_hearts": GameState.hearts,
	})


func _on_order_served(_cust_id: String, recipe_id: String, _prefs: Array, tips: int) -> void:
	var rec := DataRegistry.get_recipe(recipe_id)
	today_served += 1
	today_coins += int(rec.get("price", 80)) + tips
	today_hearts += int(rec.get("hearts", 2))


func _apply_lighting_for_phase(phase: String, t: float) -> void:
	if _world == null:
		return
	if phase == "PREP":
		_world.set_time_of_day_mood(0.0)
	elif phase == "OPEN":
		_world.set_time_of_day_mood(t)
	else:
		_world.set_time_of_day_mood(1.0)
