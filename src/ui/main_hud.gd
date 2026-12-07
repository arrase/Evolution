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

const DEFAULT_EXPORT_PATH: String = "user://evolution_world_state.json"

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
var inspector_panel: EvoHudInspectorPanel
var banners_toasts: EvoHudBannersToasts

# Public references preserved for external & test access
var strategy_a_option: OptionButton
var strategy_b_option: OptionButton
var deme_strategy_label: Label

# Full-screen Modals
var notebook_modal: EvoNotebookModal
var tree_modal: EvoTreeModal
var lab_modal: EvoLabModal
var diplomacy_modal: EvoDiplomacyModal


func _ready() -> void:
	if top_bar != null:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = EvoUiStyle.get_theme()
	_build_ui()
	set_process_unhandled_key_input(true)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if has_blocking_modal():
		return
	if ke.keycode == KEY_TAB:
		hotbar_dock.cycle_lens()
		get_viewport().set_input_as_handled()
		return
	var slot_idx := _slot_index_for_keycode(ke.keycode)
	if slot_idx >= 0:
		hotbar_dock.select_hotbar_slot(slot_idx)
		get_viewport().set_input_as_handled()


func setup(world_state: EvoTypes.WorldState, lang: String = "es") -> void:
	if top_bar == null:
		_ready()
	set_language(lang, false)
	set_world_state(world_state, true)


func set_world_state(world_state: EvoTypes.WorldState, refresh_now: bool = true) -> void:
	_world_state = world_state
	_last_shown_macro_outcome = ""
	_highlighted_lineage_id = ""
	hotbar_dock.set_highlighted_lineage("")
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
	if refresh_now:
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
	if diplomacy_modal.visible:
		diplomacy_modal.refresh(_world_state, _lang)


func refresh_inspector_only(state: EvoTypes.WorldState = null) -> void:
	if state != null:
		_world_state = state
	if _world_state == null:
		return
	top_bar.refresh(_world_state, _lang)
	inspector_panel.refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)


func set_playing_state(is_playing: bool) -> void:
	_is_playing = is_playing
	hotbar_dock.set_playing_state(is_playing)


func set_thinking_progress(done: int, total: int, active: bool) -> void:
	top_bar.set_thinking_progress(done, total, active)


func set_language(lang: String, refresh_now: bool = true) -> void:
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
	diplomacy_modal.set_language(_lang)
	if refresh_now and _world_state != null:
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
		or diplomacy_modal.visible
	)


func close_top_modal() -> bool:
	if settings_modals.is_ollama_modal_visible():
		settings_modals.dismiss_ollama_modal()
		return true
	if diplomacy_modal.visible:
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


func clear_transient_banners() -> void:
	banners_toasts.clear_transient_banners()


func _set_startup_blocked(blocked: bool) -> void:
	settings_modals.set_startup_blocked(blocked)
	hotbar_dock.set_startup_blocked(blocked)


func _build_ui() -> void:
	# Godot GUI hit-testing follows reverse scene-tree order and ignores z_index,
	# so children are added back-to-front (base HUD -> floating popovers -> modals).

	# 1. Collapsible Right Inspector Panel
	inspector_panel = EvoHudInspectorPanel.new()
	add_child(inspector_panel)
	inspector_panel.setup(_lang)
	inspector_panel.deme_selected.connect(_on_inspector_deme_selected)
	inspector_panel.hex_jump_requested.connect(_on_modal_jump_to_hex)
	inspector_panel.lineage_highlight_requested.connect(_on_inspector_lineage_highlight)
	inspector_panel.open_forge_requested.connect(_on_open_forge_requested)
	inspector_panel.relation_hovered.connect(chronicle_entry_hovered.emit)
	inspector_panel.relation_unhovered.connect(chronicle_entry_unhovered.emit)
	inspector_panel.relation_clicked.connect(chronicle_entry_clicked.emit)
	deme_strategy_label = inspector_panel.get_strategy_label()

	# 2. Live Chronicle Feed, Milestone Banner & Toasts
	banners_toasts = EvoHudBannersToasts.new()
	add_child(banners_toasts)
	banners_toasts.setup(_lang)
	banners_toasts.entry_hovered.connect(chronicle_entry_hovered.emit)
	banners_toasts.entry_unhovered.connect(chronicle_entry_unhovered.emit)
	banners_toasts.entry_clicked.connect(chronicle_entry_clicked.emit)
	banners_toasts.open_full_chronicle_requested.connect(open_notebook_modal)

	# 3. Bottom Playback / Lenses / Interaction-Filter Dock & Terraform Tray
	hotbar_dock = EvoHudHotbarDock.new()
	hotbar_dock.setup(_lang)
	add_child(hotbar_dock)
	hotbar_dock.play_pause_toggled.connect(_on_hotbar_play_pause_toggled)
	hotbar_dock.step_requested.connect(step_generation_requested.emit)
	hotbar_dock.speed_cycled.connect(speed_changed.emit)
	hotbar_dock.follow_events_toggled.connect(follow_events_toggled.emit)
	hotbar_dock.lens_changed.connect(lens_changed.emit)
	hotbar_dock.legend_toggled.connect(_on_popover_opened.bind("legend"))
	hotbar_dock.interaction_filter_changed.connect(interaction_filter_changed.emit)
	hotbar_dock.intentions_toggled.connect(intentions_toggled.emit)
	hotbar_dock.fit_map_requested.connect(camera_preset_requested.emit.bind("fit", 0.0))
	hotbar_dock.tool_changed.connect(tool_changed.emit)
	hotbar_dock.sea_level_change_requested.connect(sea_level_change_requested.emit)

	# 4. Scoreboard + Top Command Bar
	stats_strip = EvoHudStatsStrip.new()
	stats_strip.setup(_lang)
	stats_strip.diplomacy_requested.connect(open_diplomacy_modal)
	stats_strip.chart_toggled.connect(_on_popover_opened.bind("chart"))

	top_bar = EvoHudTopBar.new()
	top_bar.setup(stats_strip, _lang)
	add_child(top_bar)

	strategy_a_option = top_bar.strategy_a_option
	strategy_b_option = top_bar.strategy_b_option

	top_bar.preset_selected.connect(preset_selected.emit)
	top_bar.matchup_changed.connect(matchup_changed.emit)
	top_bar.matchup_reset_requested.connect(matchup_reset_requested.emit)
	top_bar.matchup_popover_toggled.connect(_on_popover_opened.bind("matchup"))
	top_bar.notebook_requested.connect(open_notebook_modal)
	top_bar.tree_requested.connect(open_tree_modal)
	top_bar.diplomacy_requested.connect(open_diplomacy_modal)
	top_bar.lab_requested.connect(open_lab_modal)
	top_bar.settings_toggled.connect(_on_settings_toggled)

	# 5. Floating Popovers & Blocking Ollama Modal
	add_child(stats_strip.get_chart_drawer())
	add_child(top_bar.get_matchup_popover())

	settings_modals = EvoHudSettingsModals.new()
	settings_modals.setup(_lang)
	add_child(settings_modals)
	settings_modals.settings_popover_toggled.connect(_on_settings_popover_toggled)
	settings_modals.cognitive_settings_changed.connect(cognitive_settings_changed.emit)
	settings_modals.settings_changed.connect(settings_changed.emit)
	settings_modals.camera_preset_requested.connect(camera_preset_requested.emit)
	settings_modals.language_changed.connect(language_changed.emit)
	settings_modals.startup_blocked_changed.connect(_on_startup_blocked_changed)
	settings_modals.quit_requested.connect(quit_requested.emit)

	# 6. Full-screen Modals
	_build_modals()


func _build_modals() -> void:
	notebook_modal = EvoNotebookModal.new()
	notebook_modal.visible = false
	notebook_modal.z_index = 40
	notebook_modal.jump_to_hex_requested.connect(_on_modal_jump_to_hex)
	notebook_modal.entry_clicked.connect(chronicle_entry_clicked.emit)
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
	lab_modal.inject_trait_requested.connect(inject_trait_requested.emit)
	add_child(lab_modal)

	diplomacy_modal = EvoDiplomacyModal.new()
	diplomacy_modal.visible = false
	diplomacy_modal.z_index = 40
	diplomacy_modal.focus_pair_requested.connect(chronicle_entry_clicked.emit)
	diplomacy_modal.select_deme_requested.connect(_on_inspector_deme_selected)
	add_child(diplomacy_modal)


func _on_popover_opened(open: bool, popover_id: String) -> void:
	if open:
		_close_other_popovers(popover_id)


func _on_hotbar_play_pause_toggled(playing: bool) -> void:
	_is_playing = playing
	play_pause_toggled.emit(playing)


func _on_settings_popover_toggled(open: bool) -> void:
	top_bar.set_settings_active(open)
	if open:
		_close_other_popovers("settings")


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
	if diplomacy_modal.visible:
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


func _on_lab_item_saved(item_type: String, item_data: Dictionary) -> void:
	top_bar.refresh_strategies(_world_state, _lang)
	catalog_item_saved.emit(item_type, item_data)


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
