extends Node
## 全域事件匯流排（Autoload: EventBus）
## 所有系統透過訊號解耦，方便日後擴充成就、季節活動、熟客劇情、動態 BGM。

signal day_phase_changed(new_phase: String, day_num: int)
signal order_served(customer_id: String, recipe_id: String, matched_prefs: Array, tips: int)
signal recipe_unlocked(recipe_id: String)
signal furniture_changed(action: String, station_data: Dictionary)
signal perk_selected(perk_id: String)
signal player_emoted(player_id: String, emote_id: String)
signal save_completed(slot_id: String)
signal camera_mode_changed(mode_name: String)
signal data_loaded(summary: Dictionary)
