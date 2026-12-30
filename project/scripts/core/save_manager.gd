extends Node
## 自動存檔管理器（Autoload: SaveManager）
## 支援版本號遷移、原子寫入（避免壞檔）與定時靜默備份。

const SAVE_DIR := "user://saves"
const SAVE_VERSION := 1
const AUTO_SAVE_INTERVAL := 60.0

var active_slot: String = "save_slot_01"
var _auto_save_timer: float = 0.0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	# 啟動時若有存檔則自動讀取
	load_slot(active_slot)
	EventBus.day_phase_changed.connect(_on_day_phase_changed)
	EventBus.furniture_changed.connect(_on_furniture_changed)


func _process(delta: float) -> void:
	_auto_save_timer += delta
	if _auto_save_timer >= AUTO_SAVE_INTERVAL:
		_auto_save_timer = 0.0
		save_slot(active_slot)


func get_slot_path(slot_id: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, slot_id]


func save_slot(slot_id: String = active_slot) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var payload := GameState.to_dict()
	payload["version"] = SAVE_VERSION
	payload["saved_at"] = Time.get_datetime_string_from_system()

	var target_path := get_slot_path(slot_id)
	var tmp_path := target_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("[SaveManager] Failed to write temp save: %s" % tmp_path)
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()

	# 原子替換舊檔，避免中途斷電導致存檔損毀
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_target := ProjectSettings.globalize_path(target_path)
	var err := DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		push_error("[SaveManager] Atomic rename failed (%d)" % err)
		return false

	EventBus.save_completed.emit(slot_id)
	return true


func load_slot(slot_id: String = active_slot) -> bool:
	var path := get_slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()

	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("[SaveManager] Corrupted save ignored: %s" % path)
		return false

	var migrated := _migrate_if_needed(json.data)
	GameState.from_dict(migrated)
	print("[SaveManager] Loaded save slot: %s (day %d)" % [slot_id, GameState.day])
	return true


func _migrate_if_needed(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 1))
	if v < SAVE_VERSION:
		# 未來升級版本號時在此補齊新欄位預設值
		data["version"] = SAVE_VERSION
	return data


func _on_day_phase_changed(new_phase: String, _day_num: int) -> void:
	if new_phase == "SUMMARY":
		save_slot(active_slot)


func _on_furniture_changed(_action: String, _station_data: Dictionary) -> void:
	save_slot(active_slot)
