class_name EvoLabModal
extends Control

signal catalog_item_saved(item_type: String, item_data: Dictionary)
signal inject_trait_requested(deme_id: String, trait_id: String)
signal strategy_saved(strategy_id: String) # Retained for Wave 1 main.gd connection; save routes via catalog_item_saved
signal strategy_assigned(slot: String, strategy_id: String)

const SHELL_MIN_SIZE: Vector2 = Vector2(680.0, 460.0)
const SHELL_MAX_SIZE: Vector2 = Vector2(1080.0, 680.0)

var _world_state: EvoTypes.WorldState = null
var _lang: String = "es"
var _selected_deme_id: String = ""
var _current_tab: String = "strategy"
var _selected_id: String = ""
var _custom_counter: int = 0
var _strat_btn_style_cache: Dictionary = {}

# Shared form & shell controls
var tab_strategy_btn: Button
var tab_bio_btn: Button
var tab_cul_btn: Button
var item_list: VBoxContainer
var new_item_button: Button
var id_edit: LineEdit
var name_edit: LineEdit
var desc_edit: TextEdit
var save_item_button: Button

var _shell: PanelContainer
var _title_label: Label
var _close_btn: Button
var _form_header_lbl: Label
var _id_lbl: Label
var _name_lbl: Label
var _desc_lbl: Label
var _feedback_lbl: Label
var _strategy_tab: EvoLabStrategyTab
var _trait_tab: EvoLabTraitTab

# Typed accessors into child tab Controls (preserves external/test contracts)
var doctrine_edit: TextEdit:
	get: return _strategy_tab.doctrine_edit
var strategy_trait_checks: Dictionary:
	get: return _strategy_tab.trait_checks
var strategy_vector_chart: EvoUiWidgets.BipolarVectorChart:
	get: return _strategy_tab.vector_chart
var strategy_icon_option: OptionButton:
	get: return _strategy_tab.icon_option
var strategy_color_picker: ColorPickerButton:
	get: return _strategy_tab.color_picker
var use_strategy_a_button: Button:
	get: return _strategy_tab.use_strategy_a_button
var use_strategy_b_button: Button:
	get: return _strategy_tab.use_strategy_b_button
var enables_culture_check: CheckBox:
	get: return _trait_tab.enables_culture_check
var sliders: Dictionary:
	get: return _trait_tab.sliders
var balance_bar: ProgressBar:
	get: return _trait_tab.balance_bar
var balance_status_label: Label:
	get: return _trait_tab.balance_status_label
var auto_balance_button: Button:
	get: return _trait_tab.auto_balance_button
var inject_deme_option: OptionButton:
	get: return _trait_tab.inject_deme_option
var inject_button: Button:
	get: return _trait_tab.inject_button
var _thermo_overlay: Control:
	get: return _trait_tab.thermo_overlay


func _ready() -> void:
	if _title_label != null:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = EvoUiStyle.get_theme()
	_build_ui()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _shell != null:
		EvoUiWidgets.fit_modal_shell(self, _shell, SHELL_MIN_SIZE, SHELL_MAX_SIZE)


func _build_ui() -> void:
	var parts := EvoUiWidgets.build_modal_shell(self, "forge", SHELL_MIN_SIZE, SHELL_MAX_SIZE, close_modal, 10)
	_shell = parts["shell"]
	_title_label = parts["title_label"]
	_close_btn = parts["close_btn"]
	var main_vbox: VBoxContainer = parts["root_vbox"]

	var tabs_hbox := HBoxContainer.new()
	tabs_hbox.add_theme_constant_override("separation", 8)
	main_vbox.add_child(tabs_hbox)

	tab_strategy_btn = Button.new()
	tab_strategy_btn.pressed.connect(_switch_tab.bind("strategy"))
	tabs_hbox.add_child(tab_strategy_btn)

	tab_bio_btn = Button.new()
	tab_bio_btn.pressed.connect(_switch_tab.bind("biological"))
	tabs_hbox.add_child(tab_bio_btn)

	tab_cul_btn = Button.new()
	tab_cul_btn.pressed.connect(_switch_tab.bind("cultural"))
	tabs_hbox.add_child(tab_cul_btn)

	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 12)
	main_vbox.add_child(body_hbox)

	# Left Catalog Sidebar
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(284.0, 0.0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 10, EvoUiStyle.RADIUS_MD))
	body_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	new_item_button = Button.new()
	EvoUiStyle.style_button(new_item_button, "secondary")
	new_item_button.pressed.connect(_start_new_item)
	left_vbox.add_child(new_item_button)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(list_scroll)

	item_list = VBoxContainer.new()
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_list.add_theme_constant_override("separation", 6)
	list_scroll.add_child(item_list)

	# Right Editor Panel
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(14, 12, EvoUiStyle.RADIUS_MD))
	body_hbox.add_child(right_panel)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_panel.add_child(right_scroll)

	var form_vbox := VBoxContainer.new()
	form_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_vbox.add_theme_constant_override("separation", 8)
	right_scroll.add_child(form_vbox)

	_form_header_lbl = Label.new()
	EvoUiStyle.style_label(_form_header_lbl, "title")
	form_vbox.add_child(_form_header_lbl)

	var identity_row := HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 8)
	form_vbox.add_child(identity_row)

	_id_lbl = Label.new()
	EvoUiStyle.style_label(_id_lbl, "secondary")
	identity_row.add_child(_id_lbl)

	id_edit = LineEdit.new()
	id_edit.custom_minimum_size = Vector2(180.0, 0.0)
	identity_row.add_child(id_edit)

	_name_lbl = Label.new()
	EvoUiStyle.style_label(_name_lbl, "secondary")
	identity_row.add_child(_name_lbl)

	name_edit = LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_row.add_child(name_edit)

	var desc_row := HBoxContainer.new()
	desc_row.add_theme_constant_override("separation", 8)
	form_vbox.add_child(desc_row)

	_desc_lbl = Label.new()
	_desc_lbl.custom_minimum_size = Vector2(96.0, 0.0)
	EvoUiStyle.style_label(_desc_lbl, "secondary")
	desc_row.add_child(_desc_lbl)

	desc_edit = TextEdit.new()
	desc_edit.custom_minimum_size = Vector2(0.0, 44.0)
	desc_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	desc_row.add_child(desc_edit)

	_strategy_tab = EvoLabStrategyTab.new()
	_strategy_tab.setup(_lang)
	_strategy_tab.use_strategy_slot_requested.connect(_on_use_strategy_slot_pressed)
	form_vbox.add_child(_strategy_tab)

	_trait_tab = EvoLabTraitTab.new()
	_trait_tab.setup(_lang)
	_trait_tab.inject_requested.connect(_on_inject_pressed)
	_trait_tab.selected_deme_changed.connect(_on_inject_deme_changed)
	form_vbox.add_child(_trait_tab)

	save_item_button = Button.new()
	save_item_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_button(save_item_button, "primary")
	save_item_button.pressed.connect(_save_current_item)
	form_vbox.add_child(save_item_button)

	form_vbox.add_child(_strategy_tab.matchup_row)
	form_vbox.add_child(_trait_tab.inject_row)

	_feedback_lbl = Label.new()
	EvoUiStyle.style_label(_feedback_lbl, "secondary")
	_feedback_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_OK)
	form_vbox.add_child(_feedback_lbl)

	_strategy_tab.rebuild_trait_checks(_world_state, _lang)
	_start_new_item()


func setup(state: EvoTypes.WorldState, lang: String = "es", selected_deme_id: String = "") -> void:
	if _title_label == null:
		_ready()
	_world_state = state
	_lang = lang
	if selected_deme_id != "":
		_selected_deme_id = selected_deme_id
	elif _world_state != null and not _world_state.demes.has(_selected_deme_id):
		_selected_deme_id = str(_world_state.demes.keys()[0]) if not _world_state.demes.is_empty() else ""
	_feedback_lbl.text = ""
	_selected_deme_id = _trait_tab.rebuild_inject_deme_options(_world_state, _selected_deme_id)
	_strategy_tab.rebuild_trait_checks(_world_state, _lang)
	if _selected_id == "":
		_start_new_item()
	else:
		_load_selected_item_into_form()
		_update_labels()
		_rebuild_catalog_list()
		_trait_tab.update_thermodynamics_preview(_world_state, _lang)
		_strategy_tab.update_vector_preview(_world_state, _lang)


func open_modal(world_state: EvoTypes.WorldState, lang: String = "es", selected_deme_id: String = "") -> void:
	setup(world_state, lang, selected_deme_id)
	visible = true
	EvoUiWidgets.fit_modal_shell(self, _shell, SHELL_MIN_SIZE, SHELL_MAX_SIZE)


func refresh(world_state: EvoTypes.WorldState = null, selected_deme_id: String = "") -> void:
	if world_state != null:
		_world_state = world_state
	if selected_deme_id != "":
		_selected_deme_id = selected_deme_id
	if _title_label == null:
		return
	_selected_deme_id = _trait_tab.rebuild_inject_deme_options(_world_state, _selected_deme_id)
	_strategy_tab.rebuild_trait_checks(_world_state, _lang)
	_rebuild_catalog_list()
	_update_labels()
	_trait_tab.update_thermodynamics_preview(_world_state, _lang)
	_strategy_tab.update_vector_preview(_world_state, _lang)


func set_language(lang: String) -> void:
	_lang = lang
	if _title_label == null:
		return
	_selected_deme_id = _trait_tab.rebuild_inject_deme_options(_world_state, _selected_deme_id)
	_strategy_tab.rebuild_trait_checks(_world_state, _lang)
	if _selected_id != "":
		_load_selected_item_into_form()
	_update_labels()
	_rebuild_catalog_list()
	_trait_tab.update_thermodynamics_preview(_world_state, _lang)
	_strategy_tab.update_vector_preview(_world_state, _lang)


func close_modal() -> void:
	visible = false


func _switch_tab(tab: String) -> void:
	if _title_label == null:
		_ready()
	_current_tab = "strategy" if tab == "strategies" else tab
	_start_new_item()


func _start_new_item() -> void:
	if _title_label == null:
		_ready()
	_selected_id = ""
	_feedback_lbl.text = ""

	if _current_tab == "strategy":
		id_edit.text = _next_custom_id("strat")
		name_edit.text = EvoUiStyle.tr_text(_lang, "Estrategia Personalizada", "Custom Strategy")
		desc_edit.text = EvoUiStyle.tr_text(
			_lang,
			"Doctrina bio-cultural diseñada en el laboratorio para el duelo de estrategias.",
			"Bio-cultural doctrine crafted in the laboratory for the strategy duel."
		)
		_strategy_tab.init_new(_world_state, _lang)
	elif _current_tab == "biological":
		id_edit.text = _next_custom_id("bio")
		name_edit.text = EvoUiStyle.tr_text(_lang, "Adaptación Metabólica", "Metabolic Adaptation")
		desc_edit.text = EvoUiStyle.tr_text(_lang, "Rasgo biológico experimental diseñado en el laboratorio.", "Experimental biological trait crafted in the lab.")
		_trait_tab.init_new("biological", _world_state, _lang)
	else:
		id_edit.text = _next_custom_id("cul")
		name_edit.text = EvoUiStyle.tr_text(_lang, "Tradición Artesanal", "Artisanal Tradition")
		desc_edit.text = EvoUiStyle.tr_text(_lang, "Práctica cultural transmitida socialmente entre generaciones.", "Socially transmitted cultural practice across generations.")
		_trait_tab.init_new("cultural", _world_state, _lang)

	_update_labels()
	_rebuild_catalog_list()
	_trait_tab.update_thermodynamics_preview(_world_state, _lang)
	_strategy_tab.update_vector_preview(_world_state, _lang)


func _save_current_item() -> void:
	if _title_label == null:
		_ready()
	var clean_name := name_edit.text.strip_edges()
	if clean_name == "":
		clean_name = "Custom Item"
	var clean_desc := desc_edit.text.strip_edges()

	if _current_tab == "strategy":
		var target_id := _resolve_target_id("strat")
		var strat := _strategy_tab.build_strategy(target_id, clean_name, clean_desc, _world_state)
		strat.origin = "user"
		if _world_state != null:
			_world_state.strategies_catalog[strat.id] = strat
		_selected_id = strat.id
		id_edit.text = strat.id
		catalog_item_saved.emit("strategy", strat.to_dict())
		_rebuild_catalog_list()
		_update_labels()
		_strategy_tab.update_vector_preview(_world_state, _lang)
		_show_saved_feedback(strat.id)
	else:
		var prefix := "bio" if _current_tab == "biological" else "cul"
		var tr := _trait_tab.build_trait(_resolve_target_id(prefix), _current_tab, clean_name, clean_desc, _world_state, _lang)
		if _world_state != null:
			_world_state.traits_catalog[tr.id] = tr
		_selected_id = tr.id
		id_edit.text = tr.id
		_strategy_tab.rebuild_trait_checks(_world_state, _lang, true)
		catalog_item_saved.emit("trait", tr.to_dict())
		_rebuild_catalog_list()
		_update_labels()
		_show_saved_feedback(tr.id)


func _update_thermodynamics_preview() -> void:
	_trait_tab.update_thermodynamics_preview(_world_state, _lang)


func _auto_balance_vector() -> void:
	_trait_tab.auto_balance(_world_state, _lang)


func _on_catalog_strategy_clicked(strategy_id: String) -> void:
	if _world_state == null or not _world_state.strategies_catalog.has(strategy_id):
		return
	var strat: EvoTypes.StrategyDef = _world_state.strategies_catalog[strategy_id]
	_selected_id = strat.id
	id_edit.text = strat.id
	name_edit.text = EvoI18n.strategy_name(_lang, strat)
	desc_edit.text = EvoI18n.strategy_description(_lang, strat)
	_strategy_tab.load_strategy(strat, _world_state, _lang)
	_feedback_lbl.text = ""
	_update_labels()
	_rebuild_catalog_list()


func _on_catalog_trait_clicked(trait_id: String) -> void:
	if _world_state == null or not _world_state.traits_catalog.has(trait_id):
		return
	var tr: EvoTypes.TraitDef = _world_state.traits_catalog[trait_id]
	_selected_id = tr.id
	id_edit.text = tr.id
	name_edit.text = EvoI18n.trait_name(_lang, tr)
	desc_edit.text = EvoI18n.trait_description(_lang, tr)
	_trait_tab.load_trait(tr, _world_state, _lang)
	_feedback_lbl.text = ""
	_update_labels()
	_rebuild_catalog_list()
	_trait_tab.update_thermodynamics_preview(_world_state, _lang)


func _on_use_strategy_slot_pressed(slot: String) -> void:
	if _current_tab != "strategy":
		return
	if _world_state != null and _world_state.preset_id == "preset-four-realms":
		return
	var target_id := id_edit.text.strip_edges()
	if target_id == "":
		target_id = _selected_id
	var needs_save := (
		target_id == ""
		or _world_state == null
		or not _world_state.strategies_catalog.has(target_id)
		or _strategy_tab.is_form_dirty(
			_world_state.strategies_catalog[target_id],
			target_id,
			name_edit.text.strip_edges(),
			desc_edit.text.strip_edges(),
			_world_state,
			_lang
		)
	)
	if needs_save:
		_save_current_item()
	else:
		_selected_id = target_id
	strategy_assigned.emit(slot, _selected_id)
	_feedback_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_OK)
	_feedback_lbl.text = "%s: %s" % [
		EvoI18n.t(_lang, "lab_use_strat_a" if slot == "a" else "lab_use_strat_b"),
		_selected_id
	]


func _on_inject_deme_changed(deme_id: String) -> void:
	_selected_deme_id = deme_id
	_update_labels()


func _on_inject_pressed() -> void:
	if _current_tab not in ["biological", "cultural"] or _selected_deme_id == "" or _world_state == null or not _world_state.demes.has(_selected_deme_id):
		return
	var target_deme: EvoTypes.Deme = _world_state.demes[_selected_deme_id]
	if _current_tab == "cultural" and not EvoCatalog.deme_has_cultural_capacity(target_deme, _world_state.traits_catalog):
		_feedback_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_WARN)
		_feedback_lbl.text = EvoUiStyle.tr_text(
			_lang,
			"⚠ La aldea seleccionada carece de capacidad cultural (requiere Encefalización o Sociabilidad Instintiva).",
			"⚠ Selected settlement lacks cultural capacity (requires Encephalization or Instinctive Sociability)."
		)
		return

	var builtin_unmodified := (
		_selected_id != ""
		and _world_state.traits_catalog.has(_selected_id)
		and _trait_tab.is_builtin_unmodified(
			_world_state.traits_catalog[_selected_id],
			_current_tab,
			id_edit.text.strip_edges(),
			name_edit.text.strip_edges(),
			desc_edit.text.strip_edges(),
			_lang
		)
	)
	if not builtin_unmodified:
		_save_current_item()

	inject_trait_requested.emit(_selected_deme_id, _selected_id)
	_update_labels()

	var injected_ok := (
		_world_state.demes.has(_selected_deme_id)
		and (
			(_world_state.demes[_selected_deme_id] as EvoTypes.Deme).biological_trait_ids.has(_selected_id)
			or (_world_state.demes[_selected_deme_id] as EvoTypes.Deme).cultural_trait_ids.has(_selected_id)
		)
	)
	if injected_ok:
		_feedback_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_OK)
		_feedback_lbl.text = EvoUiStyle.tr_text(
			_lang,
			"✓ Rasgo '%s' inyectado en la aldea seleccionada." % name_edit.text,
			"✓ Trait '%s' injected into selected settlement." % name_edit.text
		)
	else:
		_feedback_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_WARN)
		_feedback_lbl.text = EvoUiStyle.tr_text(
			_lang,
			"⚠ No se pudo inyectar el rasgo '%s' (incompatibilidad o falta de capacidad cultural)." % name_edit.text,
			"⚠ Could not inject trait '%s' (incompatibility or missing cultural capacity)." % name_edit.text
		)


func _catalog_has_id(candidate: String) -> bool:
	if _world_state == null:
		return false
	return (
		_world_state.strategies_catalog.has(candidate)
		or _world_state.traits_catalog.has(candidate)
		or _world_state.decisions_catalog.has(candidate)
	)


func _next_custom_id(prefix: String) -> String:
	_custom_counter += 1
	var candidate := "%s-custom-%d" % [prefix, _custom_counter]
	while _catalog_has_id(candidate):
		_custom_counter += 1
		candidate = "%s-custom-%d" % [prefix, _custom_counter]
	return candidate


func _resolve_target_id(prefix: String) -> String:
	var manual_id := id_edit.text.strip_edges()
	if manual_id != "":
		return manual_id
	if _selected_id != "":
		return _selected_id
	return _next_custom_id(prefix)


func _show_saved_feedback(saved_id: String) -> void:
	_feedback_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_OK)
	_feedback_lbl.text = EvoUiStyle.tr_text(_lang, "✓ Guardado en el catálogo (%s)" % saved_id, "✓ Saved to catalog (%s)" % saved_id)


func _update_labels() -> void:
	var is_strat := (_current_tab == "strategy")
	_title_label.text = EvoUiStyle.tr_text(_lang, "Forja de Estrategias y Rasgos — Laboratorio Evolutivo", "Strategy & Trait Forge — Evolutionary Laboratory")
	_close_btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Cerrar (Esc)", "Close (Esc)")
	tab_strategy_btn.text = EvoI18n.t(_lang, "lab_tab_strat")
	tab_bio_btn.text = EvoI18n.t(_lang, "panel.traits_bio")
	tab_cul_btn.text = EvoI18n.t(_lang, "panel.traits_cul")

	EvoUiStyle.style_button(tab_strategy_btn, "active" if is_strat else "secondary")
	EvoUiStyle.style_button(tab_bio_btn, "active" if _current_tab == "biological" else "secondary")
	EvoUiStyle.style_button(tab_cul_btn, "active" if _current_tab == "cultural" else "secondary")

	new_item_button.text = EvoI18n.t(_lang, "lab_new_strat") if is_strat else EvoUiStyle.tr_text(_lang, "+ Crear Nuevo", "+ Create New")
	_id_lbl.text = "ID:"
	id_edit.placeholder_text = "strat-custom" if is_strat else "custom-id"
	_name_lbl.text = EvoUiStyle.tr_text(_lang, "Nombre:", "Name:")
	_desc_lbl.text = EvoUiStyle.tr_text(_lang, "Descripción:", "Description:")

	_strategy_tab.visible = is_strat
	_strategy_tab.matchup_row.visible = is_strat
	_trait_tab.visible = not is_strat
	_trait_tab.inject_row.visible = not is_strat

	_strategy_tab.refresh_labels(_lang, _world_state)
	_trait_tab.refresh_labels(_lang, _current_tab, _world_state, _selected_deme_id)

	save_item_button.text = EvoI18n.t(_lang, "lab_save_strat") if is_strat else EvoUiStyle.tr_text(_lang, "Guardar en el Catálogo", "Save to Catalog")
	if _selected_id == "":
		_form_header_lbl.text = EvoI18n.t(_lang, "lab_new_strat") if is_strat else EvoUiStyle.tr_text(_lang, "Nuevo Elemento Experimental", "New Experimental Item")
	else:
		_form_header_lbl.text = EvoUiStyle.tr_text(_lang, "Editando: %s" % _selected_id, "Editing: %s" % _selected_id)


func _get_strategy_button_styles(accent_col: Color, is_sel: bool) -> Dictionary:
	var key := "%s:%d" % [accent_col.to_html(), 1 if is_sel else 0]
	if _strat_btn_style_cache.has(key):
		return _strat_btn_style_cache[key]
	var bg_col := Color(accent_col.r, accent_col.g, accent_col.b, 0.24) if is_sel else EvoUiStyle.BG_ELEVATED
	var border_col := accent_col if is_sel else accent_col.lerp(EvoUiStyle.BORDER_DEFAULT, 0.45)
	var style_norm := EvoUiStyle.make_button_style(bg_col, border_col, 2 if is_sel else 1, 10, 6).duplicate() as StyleBoxFlat
	style_norm.border_width_left = 4
	var style_hov := EvoUiStyle.make_button_style(Color(accent_col.r, accent_col.g, accent_col.b, 0.30), accent_col, 2, 10, 6).duplicate() as StyleBoxFlat
	style_hov.border_width_left = 4
	var bundle := {"normal": style_norm, "hover": style_hov}
	_strat_btn_style_cache[key] = bundle
	return bundle


func _rebuild_catalog_list() -> void:
	for child in item_list.get_children():
		item_list.remove_child(child)
		child.queue_free()
	if _world_state == null:
		return

	if _current_tab == "strategy":
		var traits_word := "traits" if _lang == "en" else "rasgos"
		for strat_id in _world_state.strategies_catalog.keys():
			var strat: EvoTypes.StrategyDef = _world_state.strategies_catalog[strat_id]
			var btn := Button.new()
			var trait_count := strat.biological_trait_ids.size() + strat.cultural_trait_ids.size()
			btn.text = "%s %s (%d %s)" % [strat.icon, EvoI18n.strategy_name(_lang, strat), trait_count, traits_word]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.clip_text = true
			btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var accent_col := Color.from_string(strat.color, Color(EvoCatalog.COLOR_COOPERATION))
			var styles := _get_strategy_button_styles(accent_col, _selected_id == strat.id)
			btn.add_theme_stylebox_override("normal", styles["normal"] as StyleBoxFlat)
			btn.add_theme_stylebox_override("hover", styles["hover"] as StyleBoxFlat)
			btn.add_theme_stylebox_override("pressed", styles["hover"] as StyleBoxFlat)
			btn.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
			btn.add_theme_color_override("font_hover_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
			btn.pressed.connect(_on_catalog_strategy_clicked.bind(strat.id))
			item_list.add_child(btn)
	else:
		for t_id in _world_state.traits_catalog.keys():
			var t: EvoTypes.TraitDef = _world_state.traits_catalog[t_id]
			if t.category != _current_tab:
				continue
			var btn := Button.new()
			btn.text = EvoI18n.trait_name(_lang, t)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.clip_text = true
			btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			EvoUiStyle.style_button(btn, "active" if _selected_id == t.id else "secondary")
			btn.pressed.connect(_on_catalog_trait_clicked.bind(t.id))
			item_list.add_child(btn)


func _load_selected_item_into_form() -> void:
	if _world_state == null or _selected_id == "":
		return
	if _current_tab == "strategy" and _world_state.strategies_catalog.has(_selected_id):
		_on_catalog_strategy_clicked(_selected_id)
	elif _world_state.traits_catalog.has(_selected_id):
		_on_catalog_trait_clicked(_selected_id)
