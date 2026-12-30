extends Node
## JSON 資料驅動註冊表（Autoload: DataRegistry）
## 統一載入並驗證 project/data/*.json，新增料理或家具只需編輯 JSON。

var ingredients: Dictionary = {}
var recipes: Dictionary = {}
var stations: Dictionary = {}
var perks: Array = []
var customers: Dictionary = {}
var expansions: Dictionary = {}
var is_loaded: bool = false


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	ingredients = _load_json_dict("res://data/ingredients.json")
	recipes = _load_json_dict("res://data/recipes.json")
	stations = _load_json_dict("res://data/stations.json")
	perks = _load_json_array("res://data/perks.json")
	customers = _load_json_dict("res://data/customers.json")
	expansions = _load_json_dict("res://data/expansions.json")
	is_loaded = true

	var summary := get_summary()
	print("[DataRegistry] Loaded data: ", summary)
	EventBus.data_loaded.emit(summary)


func get_summary() -> Dictionary:
	return {
		"ingredients": ingredients.size(),
		"recipes": recipes.size(),
		"stations": stations.size(),
		"perks": perks.size(),
		"regulars": customers.get("regulars", []).size(),
		"stages": expansions.get("stages", []).size(),
	}


func get_station(station_id: String) -> Dictionary:
	return stations.get(station_id, {})


func get_recipe(recipe_id: String) -> Dictionary:
	return recipes.get(recipe_id, {})


func get_ingredient(ingredient_id: String) -> Dictionary:
	return ingredients.get(ingredient_id, {})


func _load_json_dict(path: String) -> Dictionary:
	var parsed = _parse_json_file(path)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	push_warning("[DataRegistry] Expected Dictionary in %s" % path)
	return {}


func _load_json_array(path: String) -> Array:
	var parsed = _parse_json_file(path)
	if typeof(parsed) == TYPE_ARRAY:
		return parsed
	push_warning("[DataRegistry] Expected Array in %s" % path)
	return []


func _parse_json_file(path: String):
	if not FileAccess.file_exists(path):
		push_error("[DataRegistry] Missing data file: %s" % path)
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("[DataRegistry] Cannot open: %s" % path)
		return null
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_error("[DataRegistry] JSON parse error in %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data
