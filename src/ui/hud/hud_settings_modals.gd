class_name EvoHudSettingsModals
extends Control

signal settings_popover_toggled(is_open: bool)
signal cognitive_config_requested(patch: Dictionary)
signal cognitive_settings_changed()
signal decision_models_changed()
signal ollama_refresh_requested()
signal ollama_pull_requested(models: Array[String])
signal ollama_pull_cancel_requested()
signal settings_changed(auto_pause: bool, unlimited_pressure: bool, free_sandbox: bool)
signal camera_preset_requested(action: String, value: float)
signal language_changed(lang: String)
signal export_requested()
signal import_requested()
signal startup_blocked_changed(blocked: bool)
signal quit_requested()

const CAMERA_PRESETS: Array[Dictionary] = [
	{"i18n": "camera.low_diorama", "action": "pitch", "value": 30.0},
	{"i18n": "camera.isometric", "action": "pitch", "value": 55.0},
	{"i18n": "camera.tactical", "action": "pitch", "value": 58.0},
	{"i18n": "camera.strategic_top", "action": "pitch", "value": 72.0},
	{"i18n": "camera.fit_map", "action": "fit", "value": 0.0},
	{"i18n": "camera.reset_orbit", "action": "reset_orbit", "value": 0.0}
]

var _lang: String = "es"
var _last_state: EvoTypes.WorldState = null
var _last_status: Dictionary = {}
var _suppress_cognitive_signal: bool = false
var _startup_models_checked: bool = false
var _ollama_startup_blocked: bool = false
var _pull_in_progress: bool = false
var _pending_missing_models: Array[String] = []
var _awaiting_probe_revision: int = -1
var _awaiting_models_refresh: bool = false

# Settings Popover widgets
var _settings_popup: PanelContainer
var _title_lbl: Label
var _ollama_status_pill: EvoUiWidgets.StatusPill
var _models_diag_lbl: Label
var _cognitive_mode_lbl: Label
var _cognitive_mode_opt: OptionButton
var _primary_model_lbl: Label
var _primary_model_opt: OptionButton
var _kv_hint_lbl: Label
var _dual_duel_check: CheckBox
var _secondary_row: HBoxContainer
var _secondary_model_lbl: Label
var _secondary_model_opt: OptionButton
var _refresh_models_btn: Button

var _rules_hdr_lbl: Label
var _auto_pause_check: CheckBox
var _unlimited_pressure_check: CheckBox
var _free_sandbox_check: CheckBox

var _cam_hdr_lbl: Label
var _cam_buttons: Array[Button] = []

var _data_hdr_lbl: Label
var _lang_lbl: Label
var _lang_es_btn: Button
var _lang_en_btn: Button
var _export_btn: Button
var _import_btn: Button

# Blocking Ollama Offline / Missing Models Modal widgets
var _ollama_modal: ColorRect
var _modal_title_lbl: Label
var _modal_desc_lbl: Label
var _modal_progress_bar: ProgressBar
var _modal_status_lbl: Label
var _modal_retry_btn: Button
var _modal_download_btn: Button
var _modal_skip_btn: Button


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _settings_popup != null:
		_fit_settings_popup()


func setup(lang: String = "es") -> void:
	_lang = lang
	if _settings_popup != null:
		set_language(lang)
		return

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 35

	_build_settings_popover()
	_build_ollama_modal()
	set_language(lang)


func set_settings_open(open: bool) -> void:
	if _settings_popup == null or _settings_popup.visible == open:
		return
	_settings_popup.visible = open
	if open:
		_fit_settings_popup()
		_begin_models_refresh()
		if _last_state != null:
			refresh(_last_state, _lang)


func is_settings_open() -> bool:
	return _settings_popup != null and _settings_popup.visible


func is_ollama_modal_visible() -> bool:
	return _ollama_modal != null and _ollama_modal.visible


func is_startup_blocked() -> bool:
	return _ollama_startup_blocked


func set_startup_blocked(blocked: bool) -> void:
	if _ollama_startup_blocked == blocked:
		return
	_ollama_startup_blocked = blocked
	startup_blocked_changed.emit(blocked)


func set_language(lang: String) -> void:
	_lang = lang
	if _settings_popup == null:
		return

	_title_lbl.text = EvoUiDomainMeta.tr_text(_lang, "Ajustes y Motor IA", "Settings & AI Engine")
	_cognitive_mode_lbl.text = EvoI18n.t(_lang, "ui.cognitive_engine")
	_primary_model_lbl.text = (
		EvoUiDomainMeta.tr_text(_lang, "Modelo Estrategia A", "Strategy A Model")
		if EvoUserSettings.dual_model_duel
		else EvoI18n.t(_lang, "ui.single_pinned_model")
	)
	_secondary_model_lbl.text = EvoUiDomainMeta.tr_text(_lang, "Modelo Estrategia B", "Strategy B Model")
	_kv_hint_lbl.text = EvoUiDomainMeta.tr_text(
		_lang,
		"1 modelo fijo comparte caché KV en Ollama y evita recargas de VRAM.",
		"1 pinned model shares Ollama's KV cache and prevents VRAM swaps."
	)
	_dual_duel_check.text = EvoI18n.t(_lang, "ui.dual_model_duel")
	_dual_duel_check.tooltip_text = EvoUiDomainMeta.tr_text(
		_lang,
		"Asigna un segundo modelo a la Estrategia B (alternar dos modelos causa recargas de VRAM).",
		"Assigns a second model to Strategy B (switching two models causes VRAM swaps)."
	)
	_refresh_models_btn.text = EvoUiDomainMeta.tr_text(_lang, "Actualizar modelos Ollama", "Refresh Ollama models")

	_rules_hdr_lbl.text = EvoUiDomainMeta.tr_text(_lang, "REGLAS DEL MUNDO", "WORLD RULES")
	_auto_pause_check.text = EvoI18n.t(_lang, "top.auto_pause")
	_unlimited_pressure_check.text = EvoUiDomainMeta.tr_text(_lang, "Presión ambiental ilimitada", "Unlimited selective pressure")
	_free_sandbox_check.text = EvoUiDomainMeta.tr_text(_lang, "Sandbox libre (sin ley termodinámica)", "Free sandbox (no thermodynamic law)")

	_cam_hdr_lbl.text = EvoI18n.t(_lang, "camera.title").to_upper()
	for i in range(CAMERA_PRESETS.size()):
		var preset := CAMERA_PRESETS[i]
		var lbl := EvoI18n.t(_lang, str(preset["i18n"]))
		_cam_buttons[i].text = lbl
		_cam_buttons[i].tooltip_text = "%s (%d°)" % [lbl, int(preset["value"])] if str(preset["action"]) == "pitch" else lbl

	_data_hdr_lbl.text = EvoUiDomainMeta.tr_text(_lang, "IDIOMA Y GUARDADO", "LANGUAGE & DATA")
	_lang_lbl.text = EvoI18n.t(_lang, "top.lang")
	EvoUiStyle.style_button(_lang_es_btn, "active" if _lang == "es" else "secondary")
	EvoUiStyle.style_button(_lang_en_btn, "active" if _lang == "en" else "secondary")
	_export_btn.text = EvoI18n.t(_lang, "top.export_json")
	_import_btn.text = EvoI18n.t(_lang, "top.import_json")

	refresh_decision_model_selectors()


func refresh(state: EvoTypes.WorldState, lang: String) -> void:
	_last_state = state
	_lang = lang
	if state == null or _settings_popup == null:
		return

	var status := _resolve_status()
	_update_ollama_status_pill(status)

	var is_chat := EvoUserSettings.is_chat_json_mode()
	var mode_short := "Chat JSON" if is_chat else "SystemOne"
	var p_model := EvoUserSettings.get_active_model("A")
	var s_model := EvoUserSettings.get_active_model("B")
	var total_villages := state.demes.size()
	var primary_count := 0
	var secondary_count := 0
	var avg_conf := 0.0
	for d: EvoTypes.Deme in state.demes.values():
		if d.faction_slot == "B":
			secondary_count += 1
		else:
			primary_count += 1
		avg_conf += d.last_confidence
	if total_villages > 0:
		avg_conf /= float(total_villages)
	var conf_pct := int(round(avg_conf * 100.0))

	if EvoUserSettings.dual_model_duel:
		_models_diag_lbl.text = "%s · A: %s (%d) · B: %s (%d) · Conf. %d%%" % [
			mode_short, p_model, primary_count, s_model, secondary_count, conf_pct
		]
	else:
		_models_diag_lbl.text = EvoUiDomainMeta.tr_text(
			_lang,
			"%s · %s (%d aldeas) · Conf. %d%%" % [mode_short, p_model, total_villages, conf_pct],
			"%s · %s (%d villages) · Conf. %d%%" % [mode_short, p_model, total_villages, conf_pct]
		)

	_primary_model_lbl.text = (
		EvoUiDomainMeta.tr_text(_lang, "Modelo Estrategia A", "Strategy A Model")
		if EvoUserSettings.dual_model_duel
		else EvoI18n.t(_lang, "ui.single_pinned_model")
	)
	_suppress_cognitive_signal = true
	_dual_duel_check.set_pressed_no_signal(EvoUserSettings.dual_model_duel)
	_secondary_row.visible = EvoUserSettings.dual_model_duel
	_suppress_cognitive_signal = false

	if _settings_popup.visible or _primary_model_opt.item_count == 0:
		refresh_decision_model_selectors(status)

	_auto_pause_check.set_pressed_no_signal(state.auto_pause_on_milestone)
	_unlimited_pressure_check.set_pressed_no_signal(state.unlimited_pressure_mode)
	_free_sandbox_check.set_pressed_no_signal(state.free_sandbox_mode)


func get_settings_summary_tooltip(state: EvoTypes.WorldState) -> String:
	var mode_short := "Chat JSON" if EvoUserSettings.is_chat_json_mode() else "SystemOne"
	var p_model := EvoUserSettings.get_active_model("A")
	var total := state.demes.size() if state != null else 0
	if EvoUserSettings.dual_model_duel:
		var s_model := EvoUserSettings.get_active_model("B")
		return "%s · A: %s · B: %s" % [mode_short, p_model, s_model]
	return "%s · %s (%d)" % [mode_short, p_model, total]


func refresh_decision_model_selectors(status_override: Dictionary = {}) -> void:
	if _primary_model_opt == null or _secondary_model_opt == null:
		return
	_suppress_cognitive_signal = true

	_cognitive_mode_opt.clear()
	_cognitive_mode_opt.add_item(EvoI18n.t(_lang, "ui.mode_chat_json"), 0)
	_cognitive_mode_opt.set_item_metadata(0, EvoUserSettings.MODE_CHAT_JSON)
	_cognitive_mode_opt.add_item(EvoI18n.t(_lang, "ui.mode_systemone_batched"), 1)
	_cognitive_mode_opt.set_item_metadata(1, EvoUserSettings.MODE_SYSTEMONE_BATCHED)
	_cognitive_mode_opt.select(0 if EvoUserSettings.is_chat_json_mode() else 1)

	_dual_duel_check.set_pressed_no_signal(EvoUserSettings.dual_model_duel)
	_secondary_row.visible = EvoUserSettings.dual_model_duel

	var status := status_override if not status_override.is_empty() else _resolve_status()
	_update_ollama_status_pill(status)
	var is_chat := EvoUserSettings.is_chat_json_mode()
	var raw_models: Array = status["chat_models"] if is_chat else status["decision_models"]
	var p_model := EvoUserSettings.primary_model if is_chat else EvoUserSettings.systemone_model
	var s_model := EvoUserSettings.secondary_model

	_primary_model_opt.clear()
	_secondary_model_opt.clear()

	if raw_models.is_empty():
		var empty_lbl := EvoUiDomainMeta.tr_text(_lang, "Sin modelos descargados", "No models downloaded")
		_primary_model_opt.add_item("%s (%s)" % [p_model, empty_lbl], 0)
		_primary_model_opt.set_item_metadata(0, p_model)
		_primary_model_opt.disabled = true
		_secondary_model_opt.add_item("%s (%s)" % [s_model, empty_lbl], 0)
		_secondary_model_opt.set_item_metadata(0, s_model)
		_secondary_model_opt.disabled = true
		_suppress_cognitive_signal = false
		return

	_primary_model_opt.disabled = false
	_secondary_model_opt.disabled = false

	var p_idx := 0
	var s_idx := 0
	for i in range(raw_models.size()):
		var m_tag := str(raw_models[i])
		_primary_model_opt.add_item(m_tag, i)
		_primary_model_opt.set_item_metadata(i, m_tag)
		if m_tag == p_model:
			p_idx = i
		_secondary_model_opt.add_item(m_tag, i)
		_secondary_model_opt.set_item_metadata(i, m_tag)
		if m_tag == s_model:
			s_idx = i

	_primary_model_opt.select(p_idx)
	_secondary_model_opt.select(s_idx)
	_suppress_cognitive_signal = false


func apply_ollama_snapshot(
	state: EvoTypes.WorldState,
	status: Dictionary,
	pull_st: Dictionary = {}
) -> void:
	_last_state = state
	_last_status = status

	var status_rev := int(status["status_revision"]) if status.has("status_revision") else 0
	var probe_running := bool(status["probe_running"]) if status.has("probe_running") else false
	var probe_settled := bool(status["probed"]) and not probe_running and status_rev > _awaiting_probe_revision

	if _awaiting_models_refresh and probe_settled:
		_awaiting_models_refresh = false
		_awaiting_probe_revision = -1
		if _refresh_models_btn != null:
			_refresh_models_btn.disabled = false
		refresh_decision_model_selectors(status)
		if state != null:
			refresh(state, _lang)

	if not _startup_models_checked and probe_settled:
		_startup_models_checked = true
		_awaiting_probe_revision = -1
		if _modal_retry_btn != null:
			_modal_retry_btn.disabled = false
		refresh_decision_model_selectors(status)
		if not bool(status["connected"]):
			show_ollama_offline_popup()
		else:
			var missing: Array = status["missing_models"]
			if not missing.is_empty():
				_pending_missing_models.clear()
				for m in missing:
					_pending_missing_models.append(str(m))
				show_missing_models_popup(_pending_missing_models)
			else:
				_ollama_modal.visible = false
				set_startup_blocked(false)

	if _pull_in_progress and _ollama_modal != null and _ollama_modal.visible and not pull_st.is_empty():
		if bool(pull_st["running"]):
			_modal_progress_bar.value = float(pull_st["percent"])
			_modal_status_lbl.text = str(pull_st["status_text"])
		elif bool(pull_st["done"]):
			_pull_in_progress = false
			set_startup_blocked(false)
			_ollama_modal.visible = false
			apply_decision_models_update(state)
		elif bool(pull_st["failed"]):
			_pull_in_progress = false
			_modal_download_btn.disabled = false
			_modal_status_lbl.text = EvoUiDomainMeta.tr_text(
				_lang,
				"Error al descargar los modelos desde Ollama.",
				"Failed to download models from Ollama."
			)


func poll_ollama(state: EvoTypes.WorldState) -> void:
	var status := EvoDecisionModel.check_ollama_status(false)
	var pull_st := EvoOllamaClient.get_pull_state() if _pull_in_progress else {}
	apply_ollama_snapshot(state, status, pull_st)


func show_ollama_offline_popup() -> void:
	if _ollama_modal == null:
		return
	set_startup_blocked(true)
	_modal_title_lbl.text = EvoUiDomainMeta.tr_text(_lang, "Ollama está desconectado", "Ollama Is Offline")
	_modal_desc_lbl.text = EvoUiDomainMeta.tr_text(
		_lang,
		"No se ha podido conectar con el servidor local de Ollama (http://127.0.0.1:11434).\n\nEvolution requiere que Ollama esté activo para que los modelos cognitivos gobiernen las poblaciones.",
		"Could not connect to the local Ollama server (http://127.0.0.1:11434).\n\nEvolution requires Ollama to be running so cognitive models can govern populations."
	)
	_modal_progress_bar.visible = false
	_modal_progress_bar.value = 0.0
	_modal_status_lbl.visible = false
	_modal_download_btn.visible = false
	_modal_retry_btn.visible = true
	_modal_retry_btn.disabled = false
	_modal_retry_btn.text = EvoUiDomainMeta.tr_text(_lang, "Reintentar conexión", "Retry connection")
	_modal_skip_btn.text = EvoUiDomainMeta.tr_text(_lang, "Cerrar aplicación", "Close application")
	_ollama_modal.visible = true


func show_missing_models_popup(missing_models: Array) -> void:
	if _ollama_modal == null or missing_models.is_empty():
		return
	set_startup_blocked(true)
	var models_str := ", ".join(PackedStringArray(missing_models))
	_modal_title_lbl.text = EvoUiDomainMeta.tr_text(_lang, "Modelo de Ollama no descargado", "Missing Ollama Model")
	_modal_desc_lbl.text = EvoUiDomainMeta.tr_text(
		_lang,
		"El modelo configurado para el motor cognitivo activo no está disponible en Ollama:\n• %s\n\nDescárgalo automáticamente para iniciar la simulación." % models_str,
		"The model configured for the active cognitive engine is not downloaded in Ollama:\n• %s\n\nDownload it automatically to start the simulation." % models_str
	)
	_modal_progress_bar.visible = false
	_modal_progress_bar.value = 0.0
	_modal_status_lbl.visible = false
	_modal_retry_btn.visible = false
	_modal_download_btn.visible = true
	_modal_download_btn.disabled = false
	_modal_download_btn.text = EvoUiDomainMeta.tr_text(_lang, "Descargar automáticamente", "Download automatically")
	_modal_skip_btn.text = EvoUiDomainMeta.tr_text(_lang, "Cerrar aplicación", "Close application")
	_ollama_modal.visible = true


func dismiss_ollama_modal() -> void:
	if _pull_in_progress:
		_pull_in_progress = false
		ollama_pull_cancel_requested.emit()
	if _ollama_modal != null:
		_ollama_modal.visible = false
	quit_requested.emit()


func apply_decision_models_update(state: EvoTypes.WorldState) -> void:
	_last_state = state
	cognitive_settings_changed.emit()
	decision_models_changed.emit()


func _resolve_status() -> Dictionary:
	if not _last_status.is_empty():
		return _last_status
	_last_status = EvoDecisionModel.check_ollama_status(false)
	return _last_status


func _fit_settings_popup() -> void:
	if _settings_popup == null:
		return
	var vp_h := get_viewport_rect().size.y if is_inside_tree() else 960.0
	if vp_h <= 0.0:
		vp_h = 960.0
	_settings_popup.offset_top = 64.0
	_settings_popup.offset_bottom = minf(616.0, maxf(240.0, vp_h - 76.0))


func _begin_models_refresh() -> void:
	var st := _resolve_status()
	_awaiting_probe_revision = int(st["status_revision"]) if st.has("status_revision") else 0
	_awaiting_models_refresh = true
	if _refresh_models_btn != null:
		_refresh_models_btn.disabled = true
	if _ollama_status_pill != null:
		_ollama_status_pill.set_status(EvoUiDomainMeta.tr_text(_lang, "Comprobando", "Checking"), EvoUiStyle.STATUS_WARN)
	ollama_refresh_requested.emit()


func _build_settings_popover() -> void:
	_settings_popup = PanelContainer.new()
	_settings_popup.visible = false
	_settings_popup.anchor_left = 1.0
	_settings_popup.anchor_right = 1.0
	_settings_popup.anchor_top = 0.0
	_settings_popup.anchor_bottom = 0.0
	_settings_popup.offset_left = -392
	_settings_popup.offset_right = -12
	_fit_settings_popup()
	_settings_popup.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(14, 12, EvoUiStyle.RADIUS_LG))
	add_child(_settings_popup)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 10)
	_settings_popup.add_child(outer_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	outer_vb.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_title_lbl, "title")
	hdr.add_child(_title_lbl)

	_ollama_status_pill = EvoUiWidgets.StatusPill.new()
	hdr.add_child(_ollama_status_pill)

	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.custom_minimum_size = Vector2(26, 26)
	EvoUiStyle.style_button(close_btn, "ghost")
	close_btn.pressed.connect(func() -> void:
		set_settings_open(false)
		settings_popover_toggled.emit(false)
	)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vb.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	# Section 1: Cognitive Engine
	var diag_card := PanelContainer.new()
	diag_card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 10, EvoUiStyle.RADIUS_MD))
	vbox.add_child(diag_card)

	var diag_vb := VBoxContainer.new()
	diag_vb.add_theme_constant_override("separation", 6)
	diag_card.add_child(diag_vb)

	_models_diag_lbl = Label.new()
	_models_diag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_models_diag_lbl, "mono")
	_models_diag_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_models_diag_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	diag_vb.add_child(_models_diag_lbl)

	_cognitive_mode_lbl = Label.new()
	EvoUiStyle.style_label(_cognitive_mode_lbl, "secondary")
	diag_vb.add_child(_cognitive_mode_lbl)

	_cognitive_mode_opt = OptionButton.new()
	_cognitive_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cognitive_mode_opt.custom_minimum_size = Vector2(0, 28)
	_cognitive_mode_opt.fit_to_longest_item = false
	_cognitive_mode_opt.clip_text = true
	EvoUiStyle.style_option_button(_cognitive_mode_opt)
	_cognitive_mode_opt.item_selected.connect(_on_cognitive_mode_selected)
	diag_vb.add_child(_cognitive_mode_opt)

	_primary_model_lbl = Label.new()
	EvoUiStyle.style_label(_primary_model_lbl, "secondary")
	diag_vb.add_child(_primary_model_lbl)

	_primary_model_opt = OptionButton.new()
	_primary_model_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primary_model_opt.custom_minimum_size = Vector2(0, 28)
	_primary_model_opt.fit_to_longest_item = false
	_primary_model_opt.clip_text = true
	EvoUiStyle.style_option_button(_primary_model_opt)
	_primary_model_opt.item_selected.connect(_on_primary_model_selected)
	diag_vb.add_child(_primary_model_opt)

	_kv_hint_lbl = Label.new()
	_kv_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_kv_hint_lbl, "muted")
	diag_vb.add_child(_kv_hint_lbl)

	_dual_duel_check = CheckBox.new()
	_dual_duel_check.toggled.connect(_on_dual_duel_toggled)
	diag_vb.add_child(_dual_duel_check)

	_secondary_row = HBoxContainer.new()
	_secondary_row.visible = EvoUserSettings.dual_model_duel
	_secondary_row.add_theme_constant_override("separation", 6)
	diag_vb.add_child(_secondary_row)

	_secondary_model_lbl = Label.new()
	_secondary_model_lbl.custom_minimum_size = Vector2(126, 0)
	EvoUiStyle.style_label(_secondary_model_lbl, "secondary")
	_secondary_row.add_child(_secondary_model_lbl)

	_secondary_model_opt = OptionButton.new()
	_secondary_model_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_secondary_model_opt.custom_minimum_size = Vector2(0, 28)
	_secondary_model_opt.fit_to_longest_item = false
	_secondary_model_opt.clip_text = true
	EvoUiStyle.style_option_button(_secondary_model_opt)
	_secondary_model_opt.item_selected.connect(_on_secondary_model_selected)
	_secondary_row.add_child(_secondary_model_opt)

	_refresh_models_btn = Button.new()
	_refresh_models_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refresh_models_btn.custom_minimum_size = Vector2(0, 28)
	EvoUiStyle.style_button(_refresh_models_btn, "secondary")
	_refresh_models_btn.pressed.connect(_on_refresh_models_pressed)
	diag_vb.add_child(_refresh_models_btn)

	# Section 2: World Rules
	var rules_hdr := _make_section_row()
	_rules_hdr_lbl = rules_hdr["lbl"] as Label
	vbox.add_child(rules_hdr["row"] as Control)

	_auto_pause_check = CheckBox.new()
	_auto_pause_check.toggled.connect(_on_world_rule_toggled)
	vbox.add_child(_auto_pause_check)

	_unlimited_pressure_check = CheckBox.new()
	_unlimited_pressure_check.toggled.connect(_on_world_rule_toggled)
	vbox.add_child(_unlimited_pressure_check)

	_free_sandbox_check = CheckBox.new()
	_free_sandbox_check.toggled.connect(_on_world_rule_toggled)
	vbox.add_child(_free_sandbox_check)

	# Section 3: 3D Camera Presets (3x2 grid)
	var cam_hdr := _make_section_row()
	_cam_hdr_lbl = cam_hdr["lbl"] as Label
	vbox.add_child(cam_hdr["row"] as Control)

	var cam_grid := GridContainer.new()
	cam_grid.columns = 3
	cam_grid.add_theme_constant_override("h_separation", 6)
	cam_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(cam_grid)

	_cam_buttons.clear()
	for preset in CAMERA_PRESETS:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 28)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		EvoUiStyle.style_button(btn, "secondary")
		btn.pressed.connect(camera_preset_requested.emit.bind(str(preset["action"]), float(preset["value"])))
		cam_grid.add_child(btn)
		_cam_buttons.append(btn)

	# Section 4: Language & Save/Load JSON
	var data_hdr := _make_section_row()
	_data_hdr_lbl = data_hdr["lbl"] as Label
	vbox.add_child(data_hdr["row"] as Control)

	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 6)
	vbox.add_child(lang_row)

	_lang_lbl = Label.new()
	_lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_lang_lbl, "secondary")
	lang_row.add_child(_lang_lbl)

	_lang_es_btn = Button.new()
	_lang_es_btn.text = "ES"
	_lang_es_btn.custom_minimum_size = Vector2(48, 28)
	_lang_es_btn.pressed.connect(language_changed.emit.bind("es"))
	lang_row.add_child(_lang_es_btn)

	_lang_en_btn = Button.new()
	_lang_en_btn.text = "EN"
	_lang_en_btn.custom_minimum_size = Vector2(48, 28)
	_lang_en_btn.pressed.connect(language_changed.emit.bind("en"))
	lang_row.add_child(_lang_en_btn)

	var io_row := HBoxContainer.new()
	io_row.add_theme_constant_override("separation", 6)
	vbox.add_child(io_row)

	_export_btn = Button.new()
	_export_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_export_btn.custom_minimum_size = Vector2(0, 30)
	EvoUiStyle.style_button(_export_btn, "secondary")
	_export_btn.pressed.connect(export_requested.emit)
	io_row.add_child(_export_btn)

	_import_btn = Button.new()
	_import_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_import_btn.custom_minimum_size = Vector2(0, 30)
	EvoUiStyle.style_button(_import_btn, "secondary")
	_import_btn.pressed.connect(import_requested.emit)
	io_row.add_child(_import_btn)


func _build_ollama_modal() -> void:
	_ollama_modal = ColorRect.new()
	_ollama_modal.visible = false
	_ollama_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ollama_modal.color = EvoUiStyle.BG_BACKDROP
	_ollama_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_ollama_modal.z_index = 25
	add_child(_ollama_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ollama_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(468, 0)
	card.add_theme_stylebox_override("panel", EvoUiStyle.make_modal_panel(18))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_modal_title_lbl = Label.new()
	_modal_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_modal_title_lbl, "display")
	vb.add_child(_modal_title_lbl)

	_modal_desc_lbl = Label.new()
	_modal_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_modal_desc_lbl, "body")
	vb.add_child(_modal_desc_lbl)

	_modal_progress_bar = ProgressBar.new()
	_modal_progress_bar.visible = false
	_modal_progress_bar.min_value = 0.0
	_modal_progress_bar.max_value = 100.0
	_modal_progress_bar.value = 0.0
	_modal_progress_bar.show_percentage = true
	_modal_progress_bar.custom_minimum_size = Vector2(0, 18)
	EvoUiStyle.style_progress_bar(_modal_progress_bar, EvoUiStyle.STATUS_OK)
	vb.add_child(_modal_progress_bar)

	_modal_status_lbl = Label.new()
	_modal_status_lbl.visible = false
	_modal_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_modal_status_lbl, "secondary")
	vb.add_child(_modal_status_lbl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)

	_modal_skip_btn = Button.new()
	_modal_skip_btn.custom_minimum_size = Vector2(0, 32)
	EvoUiStyle.style_button(_modal_skip_btn, "danger")
	_modal_skip_btn.pressed.connect(dismiss_ollama_modal)
	btns.add_child(_modal_skip_btn)

	_modal_retry_btn = Button.new()
	_modal_retry_btn.visible = false
	_modal_retry_btn.custom_minimum_size = Vector2(0, 32)
	EvoUiStyle.style_button(_modal_retry_btn, "primary")
	_modal_retry_btn.pressed.connect(_on_retry_ollama_pressed)
	btns.add_child(_modal_retry_btn)

	_modal_download_btn = Button.new()
	_modal_download_btn.custom_minimum_size = Vector2(0, 32)
	EvoUiStyle.style_button(_modal_download_btn, "primary")
	_modal_download_btn.pressed.connect(_on_download_models_pressed)
	btns.add_child(_modal_download_btn)


func _make_section_row() -> Dictionary:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	EvoUiStyle.style_label(lbl, "section")
	hb.add_child(lbl)
	var line := HSeparator.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(line)
	return {"row": hb, "lbl": lbl}


func _update_ollama_status_pill(status: Dictionary) -> void:
	if _ollama_status_pill == null:
		return
	var probing := not bool(status["probed"]) or bool(status.get("probe_running", false)) or _awaiting_models_refresh
	if probing:
		_ollama_status_pill.set_status(EvoUiDomainMeta.tr_text(_lang, "Comprobando", "Checking"), EvoUiStyle.STATUS_WARN)
	elif bool(status["connected"]):
		_ollama_status_pill.set_status("Ollama Online", EvoUiStyle.STATUS_OK)
	else:
		_ollama_status_pill.set_status("Ollama Offline", EvoUiStyle.STATUS_DANGER)


func _on_cognitive_mode_selected(index: int) -> void:
	if _suppress_cognitive_signal or index < 0 or index >= _cognitive_mode_opt.item_count:
		return
	var mode_id := str(_cognitive_mode_opt.get_item_metadata(index))
	if mode_id == "" or mode_id == EvoUserSettings.cognitive_mode:
		return
	cognitive_config_requested.emit({"cognitive_mode": mode_id})


func _on_dual_duel_toggled(toggled_on: bool) -> void:
	if _suppress_cognitive_signal:
		return
	_secondary_row.visible = toggled_on
	cognitive_config_requested.emit({"dual_model_duel": toggled_on})


func _on_primary_model_selected(index: int) -> void:
	if _suppress_cognitive_signal or index < 0 or index >= _primary_model_opt.item_count:
		return
	var selected_tag := str(_primary_model_opt.get_item_metadata(index))
	if selected_tag == "":
		return
	if EvoUserSettings.is_chat_json_mode():
		if selected_tag == EvoUserSettings.primary_model:
			return
		cognitive_config_requested.emit({"primary_model": selected_tag})
	else:
		if selected_tag == EvoUserSettings.systemone_model:
			return
		cognitive_config_requested.emit({"systemone_model": selected_tag})


func _on_secondary_model_selected(index: int) -> void:
	if _suppress_cognitive_signal or index < 0 or index >= _secondary_model_opt.item_count:
		return
	var selected_tag := str(_secondary_model_opt.get_item_metadata(index))
	if selected_tag == "" or selected_tag == EvoUserSettings.secondary_model:
		return
	cognitive_config_requested.emit({"secondary_model": selected_tag})


func _on_refresh_models_pressed() -> void:
	_begin_models_refresh()


func _on_world_rule_toggled(_pressed: bool) -> void:
	settings_changed.emit(
		_auto_pause_check.button_pressed,
		_unlimited_pressure_check.button_pressed,
		_free_sandbox_check.button_pressed
	)


func _on_retry_ollama_pressed() -> void:
	var st := _resolve_status()
	_awaiting_probe_revision = int(st["status_revision"]) if st.has("status_revision") else 0
	_startup_models_checked = false
	_modal_retry_btn.disabled = true
	_modal_status_lbl.visible = true
	_modal_status_lbl.text = EvoUiDomainMeta.tr_text(_lang, "Reconectando con Ollama...", "Reconnecting to Ollama...")
	ollama_refresh_requested.emit()


func _on_download_models_pressed() -> void:
	if _pending_missing_models.is_empty():
		_ollama_modal.visible = false
		set_startup_blocked(false)
		return
	_pull_in_progress = true
	_modal_download_btn.disabled = true
	_modal_progress_bar.visible = true
	_modal_progress_bar.value = 0.0
	_modal_status_lbl.visible = true
	_modal_status_lbl.text = EvoUiDomainMeta.tr_text(
		_lang,
		"Iniciando descarga desde Ollama...",
		"Starting download from Ollama..."
	)
	ollama_pull_requested.emit(_pending_missing_models.duplicate())
