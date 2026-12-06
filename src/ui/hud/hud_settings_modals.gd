class_name EvoHudSettingsModals
extends RefCounted


static func build_settings_popup(hud: Control) -> void:
	hud._settings_popup = PanelContainer.new()
	hud._settings_popup.visible = false
	hud._settings_popup.anchor_left = 1.0
	hud._settings_popup.anchor_right = 1.0
	hud._settings_popup.anchor_top = 0.0
	hud._settings_popup.anchor_bottom = 0.0
	hud._settings_popup.offset_left = -736
	hud._settings_popup.offset_right = -364
	hud._settings_popup.offset_top = 10
	hud._settings_popup.offset_bottom = 500
	hud._settings_popup.z_index = 30
	hud._settings_popup.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(8))
	hud.add_child(hud._settings_popup)

	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_panel(8, false))
	hud._settings_popup.add_child(inner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	inner.add_child(vbox)

	# Cognitive Engine & Ollama Model Card
	var diag_card := PanelContainer.new()
	diag_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(Color("#fbf2de"), EvoUiStyle.COLOR_GOLD_BEVEL, 6))
	vbox.add_child(diag_card)

	var diag_vbox := VBoxContainer.new()
	diag_vbox.add_theme_constant_override("separation", 5)
	diag_card.add_child(diag_vbox)

	hud._models_diag_lbl = Label.new()
	hud._models_diag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._models_diag_lbl.add_theme_font_size_override("font_size", 11)
	hud._models_diag_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	diag_vbox.add_child(hud._models_diag_lbl)

	# Cognitive Mode Row
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	diag_vbox.add_child(mode_row)

	hud._cognitive_mode_lbl = Label.new()
	hud._cognitive_mode_lbl.custom_minimum_size = Vector2(130, 0)
	hud._cognitive_mode_lbl.add_theme_font_size_override("font_size", 11)
	hud._cognitive_mode_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	mode_row.add_child(hud._cognitive_mode_lbl)

	hud._cognitive_mode_opt = OptionButton.new()
	hud._cognitive_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._cognitive_mode_opt.fit_to_longest_item = false
	hud._cognitive_mode_opt.clip_text = true
	hud._cognitive_mode_opt.add_theme_font_size_override("font_size", 11)
	hud._cognitive_mode_opt.item_selected.connect(hud._on_cognitive_mode_selected)
	mode_row.add_child(hud._cognitive_mode_opt)

	# Primary / Single Pinned Model Row
	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 6)
	diag_vbox.add_child(p_row)

	hud._primary_model_lbl = Label.new()
	hud._primary_model_lbl.custom_minimum_size = Vector2(130, 0)
	hud._primary_model_lbl.add_theme_font_size_override("font_size", 11)
	hud._primary_model_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	p_row.add_child(hud._primary_model_lbl)

	hud._primary_model_opt = OptionButton.new()
	hud._primary_model_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._primary_model_opt.fit_to_longest_item = false
	hud._primary_model_opt.clip_text = true
	hud._primary_model_opt.add_theme_font_size_override("font_size", 11)
	hud._primary_model_opt.item_selected.connect(hud._on_primary_model_selected)
	p_row.add_child(hud._primary_model_opt)

	# KV-Cache Hint
	hud._kv_hint_lbl = Label.new()
	hud._kv_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._kv_hint_lbl.add_theme_font_size_override("font_size", 10)
	hud._kv_hint_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	diag_vbox.add_child(hud._kv_hint_lbl)

	# Optional Dual-Model Duel Toggle
	hud._dual_duel_check = CheckBox.new()
	hud._dual_duel_check.add_theme_font_size_override("font_size", 11)
	hud._dual_duel_check.toggled.connect(hud._on_dual_duel_toggled)
	diag_vbox.add_child(hud._dual_duel_check)

	# Collapsible Secondary Model Row (visible only when Dual-Model Duel enabled)
	hud._secondary_row = HBoxContainer.new()
	hud._secondary_row.visible = EvoUserSettings.dual_model_duel
	hud._secondary_row.add_theme_constant_override("separation", 6)
	diag_vbox.add_child(hud._secondary_row)

	hud._secondary_model_lbl = Label.new()
	hud._secondary_model_lbl.custom_minimum_size = Vector2(130, 0)
	hud._secondary_model_lbl.add_theme_font_size_override("font_size", 11)
	hud._secondary_model_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	hud._secondary_row.add_child(hud._secondary_model_lbl)

	hud._secondary_model_opt = OptionButton.new()
	hud._secondary_model_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._secondary_model_opt.fit_to_longest_item = false
	hud._secondary_model_opt.clip_text = true
	hud._secondary_model_opt.add_theme_font_size_override("font_size", 11)
	hud._secondary_model_opt.item_selected.connect(hud._on_secondary_model_selected)
	hud._secondary_row.add_child(hud._secondary_model_opt)

	# Dedicated Full-Width Refresh Models Button
	hud._refresh_models_btn = Button.new()
	hud._refresh_models_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._refresh_models_btn.add_theme_font_size_override("font_size", 11)
	hud._refresh_models_btn.pressed.connect(hud._on_refresh_models_pressed)
	diag_vbox.add_child(hud._refresh_models_btn)

	# Language Row
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 6)
	vbox.add_child(lang_row)

	var lang_lbl := Label.new()
	lang_lbl.text = "🌐 Idioma / Language:"
	lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_row.add_child(lang_lbl)

	hud._lang_es_btn = Button.new()
	hud._lang_es_btn.text = "ES"
	hud._lang_es_btn.pressed.connect(hud._on_lang_selected.bind("es"))
	lang_row.add_child(hud._lang_es_btn)

	hud._lang_en_btn = Button.new()
	hud._lang_en_btn.text = "EN"
	hud._lang_en_btn.pressed.connect(hud._on_lang_selected.bind("en"))
	lang_row.add_child(hud._lang_en_btn)

	hud._auto_pause_check = CheckBox.new()
	hud._auto_pause_check.toggled.connect(hud._on_settings_toggled)
	vbox.add_child(hud._auto_pause_check)

	hud._unlimited_pressure_check = CheckBox.new()
	hud._unlimited_pressure_check.toggled.connect(hud._on_settings_toggled)
	vbox.add_child(hud._unlimited_pressure_check)

	hud._free_sandbox_check = CheckBox.new()
	hud._free_sandbox_check.toggled.connect(hud._on_settings_toggled)
	vbox.add_child(hud._free_sandbox_check)

	hud._cam_lbl = Label.new()
	hud._cam_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	vbox.add_child(hud._cam_lbl)

	var cam_flow := HFlowContainer.new()
	cam_flow.add_theme_constant_override("h_separation", 5)
	cam_flow.add_theme_constant_override("v_separation", 5)
	vbox.add_child(cam_flow)

	for deg in [32.0, 48.0, 68.0]:
		var b := Button.new()
		b.text = "%d°" % int(deg)
		b.pressed.connect(hud._on_cam_preset_pressed.bind("pitch", deg))
		cam_flow.add_child(b)

	var fit_cam_btn := Button.new()
	fit_cam_btn.text = "Mapa"
	fit_cam_btn.tooltip_text = "Vista de mapa completo (Tecla F / 0)"
	fit_cam_btn.pressed.connect(hud._on_cam_preset_pressed.bind("fit", 0.0))
	cam_flow.add_child(fit_cam_btn)

	var reset_cam_btn := Button.new()
	reset_cam_btn.text = "🎯 Reset"
	reset_cam_btn.pressed.connect(hud._on_cam_preset_pressed.bind("reset", 0.0))
	cam_flow.add_child(reset_cam_btn)


static func build_missing_models_modal(hud: Control) -> void:
	hud._missing_models_modal = ColorRect.new()
	hud._missing_models_modal.visible = false
	hud._missing_models_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud._missing_models_modal.color = Color(0.06, 0.04, 0.03, 0.72)
	hud._missing_models_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._missing_models_modal.z_index = 60
	hud.add_child(hud._missing_models_modal)

	var mm_card := PanelContainer.new()
	mm_card.anchor_left = 0.5
	mm_card.anchor_right = 0.5
	mm_card.anchor_top = 0.5
	mm_card.anchor_bottom = 0.5
	mm_card.offset_left = -230
	mm_card.offset_right = 230
	mm_card.offset_top = -120
	mm_card.offset_bottom = 120
	mm_card.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(8))
	hud._missing_models_modal.add_child(mm_card)

	var mm_inner := PanelContainer.new()
	mm_inner.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_panel(10, false))
	mm_card.add_child(mm_inner)

	var mm_vbox := VBoxContainer.new()
	mm_vbox.add_theme_constant_override("separation", 8)
	mm_inner.add_child(mm_vbox)

	hud._missing_models_title_lbl = Label.new()
	hud._missing_models_title_lbl.add_theme_font_size_override("font_size", 14)
	hud._missing_models_title_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	hud._missing_models_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mm_vbox.add_child(hud._missing_models_title_lbl)

	hud._missing_models_desc_lbl = Label.new()
	hud._missing_models_desc_lbl.add_theme_font_size_override("font_size", 11)
	hud._missing_models_desc_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_INK)
	hud._missing_models_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mm_vbox.add_child(hud._missing_models_desc_lbl)

	hud._missing_models_progress_bar = ProgressBar.new()
	hud._missing_models_progress_bar.visible = false
	hud._missing_models_progress_bar.min_value = 0.0
	hud._missing_models_progress_bar.max_value = 100.0
	hud._missing_models_progress_bar.value = 0.0
	hud._missing_models_progress_bar.show_percentage = true
	hud._missing_models_progress_bar.custom_minimum_size = Vector2(0, 16)
	EvoUiStyle.style_progress_bar(hud._missing_models_progress_bar, EvoUiStyle.COLOR_GREEN_OK)
	mm_vbox.add_child(hud._missing_models_progress_bar)

	hud._missing_models_status_lbl = Label.new()
	hud._missing_models_status_lbl.visible = false
	hud._missing_models_status_lbl.add_theme_font_size_override("font_size", 11)
	hud._missing_models_status_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	hud._missing_models_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mm_vbox.add_child(hud._missing_models_status_lbl)

	var mm_btns := HBoxContainer.new()
	mm_btns.alignment = BoxContainer.ALIGNMENT_END
	mm_btns.add_theme_constant_override("separation", 8)
	mm_vbox.add_child(mm_btns)

	hud._missing_models_skip_btn = Button.new()
	hud._missing_models_skip_btn.pressed.connect(hud._on_missing_models_skip_pressed)
	mm_btns.add_child(hud._missing_models_skip_btn)

	hud._missing_models_download_btn = Button.new()
	hud._missing_models_download_btn.pressed.connect(hud._on_missing_models_download_pressed)
	mm_btns.add_child(hud._missing_models_download_btn)


static func refresh_settings_static_labels(hud: Control) -> void:
	EvoUiStyle.apply_button_active(hud._lang_es_btn, hud._lang == "es")
	EvoUiStyle.apply_button_active(hud._lang_en_btn, hud._lang == "en")

	hud._cognitive_mode_lbl.text = "🧠 " + EvoI18n.t(hud._lang, "ui.cognitive_engine") + ":"
	hud._primary_model_lbl.text = (
		EvoUiStyle.tr_text(hud._lang, "Modelo Estrategia A:", "Strategy A Model:")
		if EvoUserSettings.dual_model_duel
		else EvoI18n.t(hud._lang, "ui.single_pinned_model") + ":"
	)
	hud._secondary_model_lbl.text = EvoUiStyle.tr_text(hud._lang, "Modelo Estrategia B:", "Strategy B Model:")
	hud._kv_hint_lbl.text = EvoUiStyle.tr_text(
		hud._lang,
		"💡 1 modelo fijo comparte caché KV en Ollama y evita recargas de VRAM.",
		"💡 1 pinned model shares Ollama's KV cache and prevents VRAM swaps."
	)
	hud._dual_duel_check.text = "⚔️ " + EvoI18n.t(hud._lang, "ui.dual_model_duel")
	hud._dual_duel_check.tooltip_text = EvoUiStyle.tr_text(
		hud._lang,
		"Asigna un segundo modelo a la Estrategia B. Aviso: alternar dos modelos en Ollama provoca intercambios de VRAM.",
		"Assigns a second model to Strategy B. Warning: switching between two models in Ollama causes VRAM swaps."
	)
	hud._refresh_models_btn.text = EvoUiStyle.tr_text(hud._lang, "🔄 Actualizar modelos Ollama", "🔄 Refresh Ollama models")
	hud._refresh_models_btn.tooltip_text = EvoUiStyle.tr_text(
		hud._lang,
		"Volver a consultar en Ollama los modelos descargados en la máquina",
		"Re-query Ollama for downloaded models on this machine"
	)
	refresh_decision_model_selectors(hud)
	hud._auto_pause_check.text = EvoUiStyle.tr_text(hud._lang, "Auto-pausa en hitos", "Auto-pause on milestones")
	hud._unlimited_pressure_check.text = EvoUiStyle.tr_text(hud._lang, "Energía Ilimitada", "Unlimited Energy")
	hud._free_sandbox_check.text = EvoUiStyle.tr_text(hud._lang, "Sandbox Libre", "Free Sandbox")
	hud._cam_lbl.text = EvoUiStyle.tr_text(hud._lang, "🎥 Ángulo y Rotación de Cámara:", "🎥 Camera Angle & Orbit:")


static func refresh_settings_popup(hud: Control) -> void:
	if hud._world_state == null:
		return
	var is_chat := EvoUserSettings.is_chat_json_mode()
	var mode_short := "Chat JSON" if is_chat else "SystemOne"
	var p_model := EvoUserSettings.get_active_model("A")
	var s_model := EvoUserSettings.get_active_model("B")
	var total_villages: int = hud._world_state.demes.size()
	var primary_count := 0
	var secondary_count := 0
	var avg_conf := 0.0
	for d_key in hud._world_state.demes.keys():
		var d: EvoTypes.Deme = hud._world_state.demes[d_key]
		if d.faction_slot == "B":
			secondary_count += 1
		else:
			primary_count += 1
		avg_conf += d.last_confidence
	if total_villages > 0:
		avg_conf /= float(total_villages)

	hud._settings_btn.text = ""
	hud._settings_btn.icon = EvoUiStyle.get_pixel_icon("settings_gear")
	if EvoUserSettings.dual_model_duel:
		hud._settings_btn.tooltip_text = "🧠 %s · A: %s (%d) · B: %s (%d)" % [mode_short, p_model, primary_count, s_model, secondary_count]
		hud._models_diag_lbl.text = EvoUiStyle.tr_text(
			hud._lang,
			"🧠 %s (%s):\n• Estrategia A (%s): %d aldeas\n• Estrategia B (%s): %d aldeas\n• Confianza media: %d%%" % [EvoI18n.t(hud._lang, "ui.cognitive_engine"), mode_short, p_model, primary_count, s_model, secondary_count, int(round(avg_conf * 100.0))],
			"🧠 %s (%s):\n• Strategy A (%s): %d villages\n• Strategy B (%s): %d villages\n• Avg confidence: %d%%" % [EvoI18n.t(hud._lang, "ui.cognitive_engine"), mode_short, p_model, primary_count, s_model, secondary_count, int(round(avg_conf * 100.0))]
		)
	else:
		hud._settings_btn.tooltip_text = "🧠 %s · %s (%d)" % [mode_short, p_model, total_villages]
		hud._models_diag_lbl.text = EvoUiStyle.tr_text(
			hud._lang,
			"🧠 %s (%s):\n• %s: %s (%d aldeas)\n• Confianza media: %d%%" % [EvoI18n.t(hud._lang, "ui.cognitive_engine"), mode_short, EvoI18n.t(hud._lang, "ui.single_pinned_model"), p_model, total_villages, int(round(avg_conf * 100.0))],
			"🧠 %s (%s):\n• %s: %s (%d villages)\n• Avg confidence: %d%%" % [EvoI18n.t(hud._lang, "ui.cognitive_engine"), mode_short, EvoI18n.t(hud._lang, "ui.single_pinned_model"), p_model, total_villages, int(round(avg_conf * 100.0))]
		)

	hud._primary_model_lbl.text = (
		EvoUiStyle.tr_text(hud._lang, "Modelo Estrategia A:", "Strategy A Model:")
		if EvoUserSettings.dual_model_duel
		else EvoI18n.t(hud._lang, "ui.single_pinned_model") + ":"
	)
	hud._suppress_cognitive_signal = true
	hud._dual_duel_check.set_pressed_no_signal(EvoUserSettings.dual_model_duel)
	hud._secondary_row.visible = EvoUserSettings.dual_model_duel
	hud._suppress_cognitive_signal = false

	if (hud._settings_popup != null and hud._settings_popup.visible) or (hud._primary_model_opt != null and hud._primary_model_opt.item_count == 0):
		refresh_decision_model_selectors(hud)

	hud._auto_pause_check.set_pressed_no_signal(hud._world_state.auto_pause_on_milestone)
	hud._unlimited_pressure_check.set_pressed_no_signal(hud._world_state.unlimited_pressure_mode)
	hud._free_sandbox_check.set_pressed_no_signal(hud._world_state.free_sandbox_mode)


static func refresh_decision_model_selectors(hud: Control) -> void:
	if hud._primary_model_opt == null or hud._secondary_model_opt == null:
		return
	hud._suppress_cognitive_signal = true

	if hud._cognitive_mode_opt != null:
		hud._cognitive_mode_opt.clear()
		hud._cognitive_mode_opt.add_item(EvoI18n.t(hud._lang, "ui.mode_chat_json"), 0)
		hud._cognitive_mode_opt.set_item_metadata(0, EvoUserSettings.MODE_CHAT_JSON)
		hud._cognitive_mode_opt.add_item(EvoI18n.t(hud._lang, "ui.mode_systemone_batched"), 1)
		hud._cognitive_mode_opt.set_item_metadata(1, EvoUserSettings.MODE_SYSTEMONE_BATCHED)
		hud._cognitive_mode_opt.select(0 if EvoUserSettings.is_chat_json_mode() else 1)

	if hud._dual_duel_check != null:
		hud._dual_duel_check.set_pressed_no_signal(EvoUserSettings.dual_model_duel)
	if hud._secondary_row != null:
		hud._secondary_row.visible = EvoUserSettings.dual_model_duel

	EvoDecisionModel.check_ollama_status(false)
	var is_chat := EvoUserSettings.is_chat_json_mode()
	var models: Array[String] = (
		EvoOllamaClient.get_available_chat_models()
		if is_chat
		else EvoOllamaClient.get_available_decision_models()
	)
	var p_model := EvoUserSettings.primary_model if is_chat else EvoUserSettings.systemone_model
	var s_model := EvoUserSettings.secondary_model

	hud._primary_model_opt.clear()
	hud._secondary_model_opt.clear()

	if models.is_empty():
		var empty_lbl := EvoUiStyle.tr_text(hud._lang, "Sin modelos descargados", "No models downloaded")
		hud._primary_model_opt.add_item("%s (%s)" % [p_model, empty_lbl], 0)
		hud._primary_model_opt.set_item_metadata(0, p_model)
		hud._primary_model_opt.disabled = true
		hud._secondary_model_opt.add_item("%s (%s)" % [s_model, empty_lbl], 0)
		hud._secondary_model_opt.set_item_metadata(0, s_model)
		hud._secondary_model_opt.disabled = true
		hud._suppress_cognitive_signal = false
		return

	hud._primary_model_opt.disabled = false
	hud._secondary_model_opt.disabled = false

	var p_idx := 0
	var s_idx := 0
	for i in range(models.size()):
		var m_tag := models[i]
		hud._primary_model_opt.add_item(m_tag, i)
		hud._primary_model_opt.set_item_metadata(i, m_tag)
		if m_tag == p_model:
			p_idx = i

		hud._secondary_model_opt.add_item(m_tag, i)
		hud._secondary_model_opt.set_item_metadata(i, m_tag)
		if m_tag == s_model:
			s_idx = i

	hud._primary_model_opt.select(p_idx)
	hud._secondary_model_opt.select(s_idx)
	hud._suppress_cognitive_signal = false
