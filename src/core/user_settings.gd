class_name EvoUserSettings
extends RefCounted

const MODE_CHAT_JSON: String = "chat_json"
const MODE_SYSTEMONE_BATCHED: String = "systemone_batched"

const DEFAULT_COGNITIVE_MODE: String = MODE_CHAT_JSON
const DEFAULT_PRIMARY_MODEL: String = "gemma4:e4b-it-qat"
const DEFAULT_SYSTEMONE_MODEL: String = "tev1:4b"
const DEFAULT_SECONDARY_MODEL: String = "tev1:4b"

static var cognitive_mode: String = DEFAULT_COGNITIVE_MODE
static var primary_model: String = DEFAULT_PRIMARY_MODEL
static var systemone_model: String = DEFAULT_SYSTEMONE_MODEL
static var secondary_model: String = DEFAULT_SECONDARY_MODEL
static var dual_model_duel: bool = false
static var show_intentions_overlay: bool = false
static var config_path_override: String = ""


static func is_chat_json_mode() -> bool:
	return cognitive_mode == MODE_CHAT_JSON


static func get_active_model(faction_slot: String = "") -> String:
	if dual_model_duel and faction_slot == "B":
		return secondary_model
	if cognitive_mode == MODE_SYSTEMONE_BATCHED:
		return systemone_model
	return primary_model


static func get_config_dir() -> String:
	if config_path_override != "":
		return config_path_override.get_base_dir()
	return OS.get_user_data_dir()


static func _get_legacy_config_dir() -> String:
	var home := OS.get_environment("HOME")
	return home.path_join(".config/Evolution") if home != "" else ""


static func get_config_path() -> String:
	if config_path_override != "":
		return config_path_override
	return get_config_dir().path_join("settings.json")


static func _resolve_read_path(primary_path: String, legacy_filename: String) -> String:
	if FileAccess.file_exists(primary_path):
		return primary_path
	if config_path_override == "":
		var legacy_dir := _get_legacy_config_dir()
		if legacy_dir != "":
			var legacy_path := legacy_dir.path_join(legacy_filename)
			if FileAccess.file_exists(legacy_path):
				return legacy_path
	return ""


static func load_settings() -> void:
	var path := _resolve_read_path(get_config_path(), "settings.json")
	if path == "":
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return
	var data := parsed as Dictionary
	if data.has("cognitive_mode") and str(data["cognitive_mode"]) in [MODE_CHAT_JSON, MODE_SYSTEMONE_BATCHED]:
		cognitive_mode = str(data["cognitive_mode"])
	if data.has("primary_model") and str(data["primary_model"]).strip_edges() != "":
		primary_model = str(data["primary_model"]).strip_edges()
	if data.has("systemone_model") and str(data["systemone_model"]).strip_edges() != "":
		systemone_model = str(data["systemone_model"]).strip_edges()
	if data.has("secondary_model") and str(data["secondary_model"]).strip_edges() != "":
		secondary_model = str(data["secondary_model"]).strip_edges()
	if data.has("dual_model_duel"):
		dual_model_duel = bool(data["dual_model_duel"])
	if data.has("show_intentions_overlay"):
		show_intentions_overlay = bool(data["show_intentions_overlay"])


static func save_settings() -> void:
	DirAccess.make_dir_recursive_absolute(get_config_dir())
	var file := FileAccess.open(get_config_path(), FileAccess.WRITE)
	if file == null:
		return
	var payload := {
		"cognitive_mode": cognitive_mode,
		"primary_model": primary_model,
		"systemone_model": systemone_model,
		"secondary_model": secondary_model,
		"dual_model_duel": dual_model_duel,
		"show_intentions_overlay": show_intentions_overlay
	}
	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.close()


static func get_user_catalog_path() -> String:
	return get_config_dir().path_join("user_catalog.json")


static func save_user_catalog(state: EvoTypes.WorldState) -> void:
	if state == null:
		return
	DirAccess.make_dir_recursive_absolute(get_config_dir())
	var file := FileAccess.open(get_user_catalog_path(), FileAccess.WRITE)
	if file == null:
		return
	var strategies_arr: Array = []
	for sid in state.strategies_catalog.keys():
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[sid]
		if strat.origin in ["user", "custom"]:
			strategies_arr.append(strat.to_dict())
	var traits_arr: Array = []
	for tid in state.traits_catalog.keys():
		var tr: EvoTypes.TraitDef = state.traits_catalog[tid]
		if tr.origin in ["user", "custom"]:
			traits_arr.append(tr.to_dict())
	var payload := {
		"strategies": strategies_arr,
		"traits": traits_arr
	}
	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.close()


static func load_user_catalog_into(state: EvoTypes.WorldState) -> void:
	if state == null:
		return
	var path := _resolve_read_path(get_user_catalog_path(), "user_catalog.json")
	if path == "":
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return
	var data := parsed as Dictionary
	var loaded_traits := false
	if data.has("traits") and data["traits"] is Array:
		for item in data["traits"]:
			if item is Dictionary:
				var tr := EvoTypes.TraitDef.from_dict(item as Dictionary)
				state.traits_catalog[tr.id] = tr
				loaded_traits = true
	if loaded_traits:
		state.bump_traits_catalog_version()
	if data.has("strategies") and data["strategies"] is Array:
		for item in data["strategies"]:
			if item is Dictionary:
				var strat := EvoTypes.StrategyDef.from_dict(item as Dictionary)
				state.strategies_catalog[strat.id] = strat
