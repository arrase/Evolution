class_name EvoMainHud
extends Control

signal preset_selected(preset_id: String)
signal matchup_changed(strategy_a_id: String, strategy_b_id: String)
signal matchup_reset_requested()
signal state_imported(new_state: EvoTypes.WorldState)
signal play_pause_toggled(is_playing: bool)
signal step_generation_requested()
signal speed_changed(speed_index: int)
signal follow_events_toggled(enabled: bool)
signal intentions_toggled(enabled: bool)
signal language_changed(lang: String)
signal settings_changed(auto_pause: bool, unlimited_pressure: bool, free_sandbox: bool)
signal decision_models_changed()
signal cognitive_settings_changed()
signal camera_preset_requested(action: String, value: float)
signal tool_changed(tool_id: String, sub_mode: String, brush_radius: int)
signal sea_level_change_requested(delta: float)
signal lens_changed(lens_id: String)
signal interaction_filter_changed(filter_id: String)
signal deme_selected(deme_id: String, hex_id: String)
signal hex_jump_requested(hex_id: String, deme_id: String)
signal lineage_highlight_requested(lineage_id: String)
signal inject_trait_requested(deme_id: String, trait_id: String)
signal catalog_item_saved(item_type: String, item_data: Dictionary)
signal chronicle_entry_hovered(from_hex: String, to_hex: String, event_type: String)
signal chronicle_entry_unhovered()
signal chronicle_entry_clicked(from_hex: String, to_hex: String, event_type: String, reason: String)
signal quit_requested()

const PRESET_LIST: Array[String] = EvoHudTopBar.PRESET_LIST
const DEFAULT_EXPORT_PATH: String = "user://evolution_world_state.json"
const HOTBAR_SLOTS_DEF: Array[Dictionary] = EvoHudHotbarDock.HOTBAR_SLOTS_DEF

var _world_state: EvoTypes.WorldState = null
var _lang: String = "es"
var _is_playing: bool = false
var _selected_hex_id: String = "0,0"
var _selected_deme_id: String = ""
var _highlighted_lineage_id: String = ""
var _last_shown_macro_outcome: String = ""

# Modular Obsidian Atlas HUD components
var top_bar: EvoHudTopBar
var stats_strip: EvoHudStatsStrip
var hotbar_dock: EvoHudHotbarDock
var settings_modals: EvoHudSettingsModals
var inspector_panel = null # EvoHudInspectorPanel (PanelContainer)
var banners_toasts = null # EvoHudBannersToasts (Control)

# Public references preserved for external & test access
var strategy_a_swatch: ColorRect
var strategy_a_option: OptionButton
var strategy_b_swatch: ColorRect
var strategy_b_option: OptionButton
var matchup_reset_button: Button
var deme_selector_option: OptionButton
var deme_strategy_label: Label

# Full-screen Modals
var notebook_modal: EvoNotebookModal
var tree_modal: EvoTreeModal
var lab_modal: EvoLabModal
var diplomacy_modal = null # EvoDiplomacyModal (Control)


func _ready() -> void:
	if top_bar != null:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = EvoUiStyle.get_theme()
	_build_ui()
	set_process(true)
	set_process_unhandled_key_input(true)


func _process(_delta: float) -> void:
	if settings_modals != null:
		settings_modals.poll_ollama(_world_state)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if get_viewport() != null:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
	if has_blocking_modal():
		return
	if ke.keycode == KEY_TAB:
		hotbar_dock.cycle_lens()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	var slot_idx := _slot_index_for_keycode(ke.keycode)
	if slot_idx >= 0:
		hotbar_dock.select_hotbar_slot(slot_idx)
		if get_viewport() != null and ke.keycode != KEY_0 and ke.keycode != KEY_KP_0:
			get_viewport().set_input_as_handled()


func setup(world_state: EvoTypes.WorldState, lang: String = "es") -> void:
	if top_bar == null:
		_ready()
	_lang = lang
	set_world_state(world_state)
	set_language(lang)


func set_world_state(world_state: EvoTypes.WorldState) -> void:
	_world_state = world_state
	_last_shown_macro_outcome = ""
	if _world_state != null:
		top_bar.refresh_strategies(_world_state, _lang)
		if _selected_deme_id == "" or not _world_state.demes.has(_selected_deme_id):
			if not _world_state.demes.is_empty():
				var first_id := str(_world_state.demes.keys()[0])
				_selected_deme_id = first_id
				_selected_hex_id = (_world_state.demes[first_id] as EvoTypes.Deme).hex_id
			else:
				_selected_deme_id = ""
		if not _world_state.cells.has(_selected_hex_id) and not _world_state.cells.is_empty():
			_selected_hex_id = str(_world_state.cells.keys()[0])
	refresh(_world_state)


func refresh(world_state: EvoTypes.WorldState = null, is_playing_override: Variant = null) -> void:
	if world_state != null:
		_world_state = world_state
	if is_playing_override is bool:
		_is_playing = bool(is_playing_override)
		hotbar_dock.set_playing_state(_is_playing)
	if _world_state == null:
		return

	if _world_state.macro_outcome_type == "":
		_last_shown_macro_outcome = ""
	elif _world_state.macro_outcome_type != _last_shown_macro_outcome:
		_last_shown_macro_outcome = _world_state.macro_outcome_type
		banners_toasts.show_milestone(
			_world_state.macro_outcome_title,
			_world_state.macro_outcome_summary,
			EvoUiStyle.ACCENT_GOLD_BRIGHT
		)

	top_bar.refresh(_world_state, _lang)
	top_bar.set_settings_tooltip(settings_modals.get_settings_summary_tooltip(_world_state))
	stats_strip.refresh(_world_state, _lang)
	hotbar_dock.refresh(_world_state, _lang)
	settings_modals.refresh(_world_state, _lang)
	inspector_panel.refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)
	banners_toasts.refresh(_world_state, _lang)

	if notebook_modal.visible:
		notebook_modal.refresh(_world_state)
	if tree_modal.visible:
		tree_modal.refresh(_world_state)
	if lab_modal.visible:
		lab_modal.refresh(_world_state, _selected_deme_id)
	if diplomacy_modal != null and diplomacy_modal.visible:
		diplomacy_modal.refresh(_world_state, _lang)


func refresh_inspector_only(state: EvoTypes.WorldState = null) -> void:
	if state != null:
		_world_state = state
	if _world_state == null:
		return
	top_bar.refresh(_world_state, _lang)
	inspector_panel.refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)


func refresh_strategies(state: EvoTypes.WorldState, lang: String = "es") -> void:
	top_bar.refresh_strategies(state, lang)


func set_playing_state(is_playing: bool) -> void:
	_is_playing = is_playing
	hotbar_dock.set_playing_state(is_playing)


func set_thinking_progress(done: int, total: int, active: bool) -> void:
	top_bar.set_thinking_progress(done, total, active)


func set_language(lang: String) -> void:
	_lang = lang
	top_bar.set_language(_lang)
	stats_strip.set_language(_lang)
	hotbar_dock.set_language(_lang)
	settings_modals.set_language(_lang)
	inspector_panel.set_language(_lang)
	banners_toasts.set_language(_lang)
	notebook_modal.set_language(_lang)
	tree_modal.set_language(_lang)
	lab_modal.set_language(_lang)
	if diplomacy_modal != null:
		diplomacy_modal.set_language(_lang)
	if _world_state != null:
		refresh(_world_state)


func get_selected_deme_id() -> String:
	return _selected_deme_id


func get_active_tool() -> String:
	return hotbar_dock.get_active_tool()


func get_active_sub_mode() -> String:
	return hotbar_dock.get_active_sub_mode()


func get_brush_radius() -> int:
	return hotbar_dock.get_brush_radius()


func get_interaction_filter() -> String:
	return hotbar_dock.get_interaction_filter()


func set_interaction_filter(filter_id: String) -> void:
	hotbar_dock.set_interaction_filter(filter_id, true)


func select_hex(hex_id: String) -> void:
	_selected_hex_id = hex_id
	if _world_state != null and _world_state.cells.has(hex_id):
		var cell: EvoTypes.HexCell = _world_state.cells[hex_id]
		if not cell.deme_ids.is_empty():
			if not cell.deme_ids.has(_selected_deme_id):
				_selected_deme_id = cell.deme_ids[0]
		else:
			_selected_deme_id = ""
			inspector_panel.set_tab("economy")
	if _world_state != null:
		inspector_panel.refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)


func select_deme(deme_id: String) -> void:
	if _world_state == null or not _world_state.demes.has(deme_id):
		return
	_selected_deme_id = deme_id
	var d: EvoTypes.Deme = _world_state.demes[deme_id]
	if not d.urban_hex_ids.has(_selected_hex_id):
		_selected_hex_id = d.hex_id
	if inspector_panel.is_collapsed():
		inspector_panel.set_collapsed(false)
	inspector_panel.refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)


func sync_selection(deme_id: String, hex_id: String) -> void:
	_selected_deme_id = deme_id
	_selected_hex_id = hex_id


func open_notebook_modal() -> void:
	_prepare_modal_open()
	notebook_modal.open_modal(_world_state, _lang)


func open_tree_modal(lineage_id: String = "") -> void:
	_prepare_modal_open()
	var target_lin := lineage_id
	if target_lin == "" and _world_state != null and _world_state.demes.has(_selected_deme_id):
		target_lin = (_world_state.demes[_selected_deme_id] as EvoTypes.Deme).lineage_id
	tree_modal.open_modal(_world_state, _lang, target_lin)


func open_lab_modal() -> void:
	_prepare_modal_open()
	lab_modal.open_modal(_world_state, _lang, _selected_deme_id)


func open_diplomacy_modal() -> void:
	if diplomacy_modal == null:
		return
	_prepare_modal_open()
	diplomacy_modal.open_modal(_world_state, _lang)


func has_blocking_modal() -> bool:
	return (
		settings_modals.is_startup_blocked()
		or settings_modals.is_ollama_modal_visible()
		or settings_modals.is_settings_open()
		or notebook_modal.visible
		or tree_modal.visible
		or lab_modal.visible
		or (diplomacy_modal != null and diplomacy_modal.visible)
	)


func close_top_modal() -> bool:
	if settings_modals.is_ollama_modal_visible():
		settings_modals.dismiss_ollama_modal()
		return true
	if diplomacy_modal != null and diplomacy_modal.visible:
		diplomacy_modal.close_modal()
		return true
	if notebook_modal.visible:
		notebook_modal.close_modal()
		return true
	if tree_modal.visible:
		tree_modal.close_modal()
		return true
	if lab_modal.visible:
		lab_modal.close_modal()
		return true
	if top_bar.is_matchup_open() or stats_strip.is_chart_open() or settings_modals.is_settings_open() or hotbar_dock.is_legend_open():
		_close_other_popovers("")
		return true
	if hotbar_dock.get_active_tool() != "inspect" or hotbar_dock.is_tray_open():
		hotbar_dock.select_hotbar_slot(0)
		return true
	return false


func show_milestone_banner(title: String, summary: String, is_macro: bool = false) -> void:
	banners_toasts.show_milestone(
		title,
		summary,
		EvoUiStyle.ACCENT_GOLD_BRIGHT if is_macro else EvoUiStyle.ACCENT_BRASS
	)


func _set_startup_blocked(blocked: bool) -> void:
	settings_modals.set_startup_blocked(blocked)
	hotbar_dock.set_startup_blocked(blocked)


func _build_ui() -> void:
	# 1. Scoreboard + Top Command Bar + Floating Popovers
	stats_strip = EvoHudStatsStrip.new()
	stats_strip.setup(_lang)
	stats_strip.diplomacy_requested.connect(open_diplomacy_modal)
	stats_strip.chart_toggled.connect(func(open: bool) -> void:
		if open:
			_close_other_popovers("chart")
	)

	top_bar = EvoHudTopBar.new()
	top_bar.setup(stats_strip, _lang)
	add_child(top_bar)
	add_child(top_bar.get_matchup_popover())
	add_child(stats_strip.get_chart_drawer())

	strategy_a_swatch = top_bar.strategy_a_swatch
	strategy_a_option = top_bar.strategy_a_option
	strategy_b_swatch = top_bar.strategy_b_swatch
	strategy_b_option = top_bar.strategy_b_option
	matchup_reset_button = top_bar.matchup_reset_button

	top_bar.preset_selected.connect(func(pid: String) -> void: preset_selected.emit(pid))
	top_bar.matchup_changed.connect(func(a: String, b: String) -> void: matchup_changed.emit(a, b))
	top_bar.matchup_reset_requested.connect(func() -> void: matchup_reset_requested.emit())
	top_bar.matchup_popover_toggled.connect(func(open: bool) -> void:
		if open:
			_close_other_popovers("matchup")
	)
	top_bar.notebook_requested.connect(open_notebook_modal)
	top_bar.tree_requested.connect(open_tree_modal)
	top_bar.diplomacy_requested.connect(open_diplomacy_modal)
	top_bar.lab_requested.connect(open_lab_modal)
	top_bar.settings_toggled.connect(_on_settings_toggled)

	# 2. Bottom Playback / Lenses / Interaction-Filter Dock & Terraform Tray
	hotbar_dock = EvoHudHotbarDock.new()
	hotbar_dock.setup(_lang)
	add_child(hotbar_dock)
	hotbar_dock.play_pause_toggled.connect(func(playing: bool) -> void:
		_is_playing = playing
		play_pause_toggled.emit(playing)
	)
	hotbar_dock.step_requested.connect(func() -> void: step_generation_requested.emit())
	hotbar_dock.speed_cycled.connect(func(idx: int) -> void: speed_changed.emit(idx))
	hotbar_dock.follow_events_toggled.connect(func(on: bool) -> void: follow_events_toggled.emit(on))
	hotbar_dock.lens_changed.connect(func(l_id: String) -> void: lens_changed.emit(l_id))
	hotbar_dock.legend_toggled.connect(func(open: bool) -> void:
		if open:
			_close_other_popovers("legend")
	)
	hotbar_dock.interaction_filter_changed.connect(func(f_id: String) -> void: interaction_filter_changed.emit(f_id))
	hotbar_dock.intentions_toggled.connect(func(on: bool) -> void: intentions_toggled.emit(on))
	hotbar_dock.fit_map_requested.connect(func() -> void: camera_preset_requested.emit("fit", 0.0))
	hotbar_dock.tool_changed.connect(func(t_id: String, sub: String, rad: int) -> void: tool_changed.emit(t_id, sub, rad))
	hotbar_dock.sea_level_change_requested.connect(func(delta: float) -> void: sea_level_change_requested.emit(delta))

	# 3. Settings Popover & Blocking Ollama Modal
	settings_modals = EvoHudSettingsModals.new()
	settings_modals.setup(_lang)
	add_child(settings_modals)
	settings_modals.settings_popover_toggled.connect(func(open: bool) -> void:
		top_bar.set_settings_active(open)
		if open:
			_close_other_popovers("settings")
	)
	settings_modals.cognitive_settings_changed.connect(_on_cognitive_settings_changed)
	settings_modals.decision_models_changed.connect(func() -> void: decision_models_changed.emit())
	settings_modals.settings_changed.connect(func(ap: bool, up: bool, fs: bool) -> void:
		if _world_state != null:
			top_bar.refresh(_world_state, _lang)
		settings_changed.emit(ap, up, fs)
	)
	settings_modals.camera_preset_requested.connect(func(act: String, val: float) -> void: camera_preset_requested.emit(act, val))
	settings_modals.language_changed.connect(func(new_lang: String) -> void:
		set_language(new_lang)
		language_changed.emit(new_lang)
	)
	settings_modals.export_requested.connect(_on_export_pressed)
	settings_modals.import_requested.connect(_on_import_pressed)
	settings_modals.startup_blocked_changed.connect(_on_startup_blocked_changed)
	settings_modals.quit_requested.connect(func() -> void: quit_requested.emit())

	# 4. Collapsible Right Inspector Panel (EvoHudInspectorPanel contract)
	inspector_panel = (load("res://src/ui/hud/hud_inspector_panel.gd") as Script).new()
	add_child(inspector_panel)
	inspector_panel.setup(_lang)
	inspector_panel.deme_selected.connect(_on_inspector_deme_selected)
	inspector_panel.hex_jump_requested.connect(_on_modal_jump_to_hex)
	inspector_panel.lineage_highlight_requested.connect(_on_inspector_lineage_highlight)
	inspector_panel.open_forge_requested.connect(_on_open_forge_requested)
	inspector_panel.relation_hovered.connect(_on_chronicle_entry_hovered)
	inspector_panel.relation_unhovered.connect(_on_chronicle_entry_unhovered)
	inspector_panel.relation_clicked.connect(_on_chronicle_entry_clicked)
	deme_selector_option = inspector_panel.get_deme_selector()
	deme_strategy_label = inspector_panel.get_strategy_label()

	# 5. Live Chronicle Feed, Milestone Banner & Toasts (EvoHudBannersToasts contract)
	banners_toasts = (load("res://src/ui/hud/hud_banners_toasts.gd") as Script).new()
	add_child(banners_toasts)
	banners_toasts.setup(_lang)
	banners_toasts.entry_hovered.connect(_on_chronicle_entry_hovered)
	banners_toasts.entry_unhovered.connect(_on_chronicle_entry_unhovered)
	banners_toasts.entry_clicked.connect(_on_chronicle_entry_clicked)
	banners_toasts.open_full_chronicle_requested.connect(open_notebook_modal)

	# 6. Full-screen Modals
	_build_modals()


func _build_modals() -> void:
	notebook_modal = EvoNotebookModal.new()
	notebook_modal.visible = false
	notebook_modal.z_index = 40
	notebook_modal.jump_to_hex_requested.connect(_on_modal_jump_to_hex)
	notebook_modal.entry_clicked.connect(_on_chronicle_entry_clicked)
	add_child(notebook_modal)

	tree_modal = EvoTreeModal.new()
	tree_modal.visible = false
	tree_modal.z_index = 40
	tree_modal.lineage_highlight_requested.connect(_on_lineage_highlight_from_modal)
	tree_modal.jump_to_hex_requested.connect(_on_modal_jump_to_hex)
	add_child(tree_modal)

	lab_modal = EvoLabModal.new()
	lab_modal.visible = false
	lab_modal.z_index = 40
	lab_modal.catalog_item_saved.connect(_on_lab_item_saved)
	lab_modal.inject_trait_requested.connect(_on_lab_inject_trait)
	add_child(lab_modal)

	if ResourceLoader.exists("res://src/ui/diplomacy_modal.gd"):
		diplomacy_modal = (load("res://src/ui/diplomacy_modal.gd") as Script).new()
		diplomacy_modal.visible = false
		diplomacy_modal.z_index = 40
		diplomacy_modal.focus_pair_requested.connect(_on_chronicle_entry_clicked)
		diplomacy_modal.select_deme_requested.connect(_on_inspector_deme_selected)
		add_child(diplomacy_modal)


func _close_other_popovers(except_id: String = "") -> void:
	if except_id != "matchup":
		top_bar.set_matchup_open(false)
	if except_id != "chart":
		stats_strip.set_chart_open(false)
	if except_id != "settings":
		settings_modals.set_settings_open(false)
		top_bar.set_settings_active(false)
	if except_id != "legend":
		hotbar_dock.set_legend_open(false)


func _prepare_modal_open() -> void:
	_close_other_popovers("")
	if notebook_modal.visible:
		notebook_modal.close_modal()
	if tree_modal.visible:
		tree_modal.close_modal()
	if lab_modal.visible:
		lab_modal.close_modal()
	if diplomacy_modal != null and diplomacy_modal.visible:
		diplomacy_modal.close_modal()


func _on_settings_toggled() -> void:
	var next_open := not settings_modals.is_settings_open()
	if next_open:
		_close_other_popovers("settings")
	settings_modals.set_settings_open(next_open)
	top_bar.set_settings_active(next_open)


func _on_startup_blocked_changed(blocked: bool) -> void:
	hotbar_dock.set_startup_blocked(blocked)
	if blocked and _is_playing:
		_is_playing = false
		hotbar_dock.set_playing_state(false)
		play_pause_toggled.emit(false)


func _on_cognitive_settings_changed() -> void:
	if cognitive_settings_changed.get_connections().is_empty():
		settings_modals.apply_decision_models_update(_world_state)
		if _world_state != null:
			refresh(_world_state)
	else:
		if _world_state != null:
			top_bar.refresh(_world_state, _lang)
			top_bar.set_settings_tooltip(settings_modals.get_settings_summary_tooltip(_world_state))
		cognitive_settings_changed.emit()


func _on_export_pressed() -> void:
	if _world_state == null:
		return
	var json_str := JSON.stringify(_world_state.to_dict(), "\t")
	var f := FileAccess.open(DEFAULT_EXPORT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(json_str)
		f.close()
	banners_toasts.show_toast(
		EvoUiStyle.tr_text(_lang, "Mundo exportado en %s" % DEFAULT_EXPORT_PATH, "World exported to %s" % DEFAULT_EXPORT_PATH),
		EvoUiStyle.STATUS_OK
	)


func _on_import_pressed() -> void:
	if not FileAccess.file_exists(DEFAULT_EXPORT_PATH):
		banners_toasts.show_toast(
			EvoUiStyle.tr_text(_lang, "No existe archivo JSON guardado aún", "No saved JSON file found yet"),
			EvoUiStyle.STATUS_WARN
		)
		return
	var f := FileAccess.open(DEFAULT_EXPORT_PATH, FileAccess.READ)
	if f == null:
		return
	var raw := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var imported := EvoTypes.WorldState.from_dict(parsed)
		set_world_state(imported)
		state_imported.emit(imported)
		banners_toasts.show_toast(
			EvoUiStyle.tr_text(_lang, "Mundo importado desde JSON", "World imported from JSON"),
			EvoUiStyle.STATUS_INFO
		)


func _on_inspector_deme_selected(deme_id: String, hex_id: String) -> void:
	select_deme(deme_id)
	deme_selected.emit(deme_id, hex_id)


func _on_inspector_lineage_highlight(lineage_id: String) -> void:
	_highlighted_lineage_id = "" if (lineage_id == "" or _highlighted_lineage_id == lineage_id) else lineage_id
	if _world_state != null:
		inspector_panel.refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)
	lineage_highlight_requested.emit(_highlighted_lineage_id)


func _on_open_forge_requested(deme_id: String) -> void:
	if deme_id != "":
		_selected_deme_id = deme_id
	open_lab_modal()


func _on_modal_jump_to_hex(hex_id: String, deme_id: String) -> void:
	if deme_id != "" and _world_state != null and _world_state.demes.has(deme_id):
		select_deme(deme_id)
	else:
		select_hex(hex_id)
	hex_jump_requested.emit(hex_id, deme_id)


func _on_lineage_highlight_from_modal(lineage_id: String) -> void:
	_highlighted_lineage_id = lineage_id
	if _world_state != null:
		inspector_panel.refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)
	lineage_highlight_requested.emit(lineage_id)


func _on_chronicle_entry_hovered(from_hex: String, to_hex: String, event_type: String) -> void:
	chronicle_entry_hovered.emit(from_hex, to_hex, event_type)


func _on_chronicle_entry_unhovered() -> void:
	chronicle_entry_unhovered.emit()


func _on_chronicle_entry_clicked(from_hex: String, to_hex: String, event_type: String, reason: String) -> void:
	chronicle_entry_clicked.emit(from_hex, to_hex, event_type, reason)


func _on_lab_item_saved(item_type: String, item_data: Dictionary) -> void:
	top_bar.refresh_strategies(_world_state, _lang)
	refresh(_world_state)
	catalog_item_saved.emit(item_type, item_data)


func _on_lab_inject_trait(deme_id: String, trait_id: String) -> void:
	if _world_state != null:
		EvoCatalog.inject_trait_into_deme(_world_state, deme_id, trait_id)
	inject_trait_requested.emit(deme_id, trait_id)
	refresh(_world_state)


static func _slot_index_for_keycode(keycode: int) -> int:
	match keycode:
		KEY_1, KEY_KP_1:
			return 0
		KEY_2, KEY_KP_2:
			return 1
		KEY_3, KEY_KP_3:
			return 2
		KEY_4, KEY_KP_4:
			return 3
		KEY_5, KEY_KP_5:
			return 4
		KEY_6, KEY_KP_6:
			return 5
		KEY_7, KEY_KP_7:
			return 6
		KEY_8, KEY_KP_8:
			return 7
		KEY_9, KEY_KP_9:
			return 8
		KEY_0, KEY_KP_0:
			return 9
	return -1
