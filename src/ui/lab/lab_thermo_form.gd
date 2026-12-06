class_name EvoLabThermoForm
extends RefCounted


class ThermoThresholdOverlay extends Control:
	var c_actual: float = 0.0
	var c_req: float = 0.0
	var max_val: float = 1.6
	var is_balanced: bool = true

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_metrics(p_actual: float, p_req: float, p_max: float, p_balanced: bool) -> void:
		c_actual = p_actual
		c_req = p_req
		max_val = maxf(0.1, p_max)
		is_balanced = p_balanced
		queue_redraw()

	func _draw() -> void:
		if size.x < 24.0 or size.y < 8.0:
			return
		var mono_font := EvoUiStyle.get_mono_font()
		var req_frac := clampf(c_req / max_val, 0.0, 1.0)
		var act_frac := clampf(c_actual / max_val, 0.0, 1.0)
		var req_x := req_frac * size.x
		var act_x := act_frac * size.x

		# Deficit zone between C_actual and C_req when unbalanced
		if not is_balanced and req_x > act_x + 1.0:
			draw_rect(
				Rect2(act_x, 1.0, req_x - act_x, size.y - 2.0),
				Color(EvoUiStyle.STATUS_DANGER.r, EvoUiStyle.STATUS_DANGER.g, EvoUiStyle.STATUS_DANGER.b, 0.28),
				true
			)

		# Crisp C_req threshold tick marker + diamond caps
		var tick_col := EvoUiStyle.ACCENT_GOLD_BRIGHT if is_balanced else Color("#FCA5A5")
		var clamped_tick_x := clampf(req_x, 2.0, size.x - 2.0)
		draw_line(
			Vector2(clamped_tick_x, -2.0),
			Vector2(clamped_tick_x, size.y + 2.0),
			tick_col,
			2.4,
			true
		)
		var top_cap := PackedVector2Array([
			Vector2(clamped_tick_x - 4.0, 0.0),
			Vector2(clamped_tick_x + 4.0, 0.0),
			Vector2(clamped_tick_x, 4.5)
		])
		draw_colored_polygon(top_cap, tick_col)

		# Crisp inline C_req label anchored beside tick
		var req_txt := "C_req %.2f" % c_req
		var lbl_w := 76.0
		var align := HORIZONTAL_ALIGNMENT_LEFT
		var lbl_x := clamped_tick_x + 6.0
		if lbl_x + lbl_w > size.x - 4.0:
			lbl_x = maxf(4.0, clamped_tick_x - lbl_w - 6.0)
			align = HORIZONTAL_ALIGNMENT_RIGHT
		draw_string(
			mono_font,
			Vector2(lbl_x, size.y * 0.5 + 4.0),
			req_txt,
			align,
			lbl_w,
			EvoUiStyle.FONT_SIZE_XS,
			tick_col
		)


static func build_thermo_form(modal: Control, form_vbox: VBoxContainer) -> void:
	modal.enables_culture_check = CheckBox.new()
	form_vbox.add_child(modal.enables_culture_check)

	# 6 Biophysical Axis Sliders Card
	modal._sliders_card = PanelContainer.new()
	modal._sliders_card.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(12, 10, EvoUiStyle.RADIUS_MD))
	form_vbox.add_child(modal._sliders_card)

	var sliders_vbox := VBoxContainer.new()
	sliders_vbox.add_theme_constant_override("separation", 6)
	modal._sliders_card.add_child(sliders_vbox)

	for s_key in modal.SLIDER_KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		sliders_vbox.add_child(row)

		var t_lbl := Label.new()
		t_lbl.custom_minimum_size = Vector2(216.0, 0.0)
		EvoUiStyle.style_label(t_lbl, "secondary")
		row.add_child(t_lbl)
		modal._slider_title_labels[s_key] = t_lbl

		var slider := HSlider.new()
		slider.min_value = 0.0 if s_key == "transmission_threshold" else -1.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = 0.20 if s_key == "transmission_threshold" else 0.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(modal._on_slider_value_changed.bind(s_key))
		row.add_child(slider)
		modal.sliders[s_key] = slider

		var v_lbl := Label.new()
		v_lbl.custom_minimum_size = Vector2(54.0, 0.0)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		EvoUiStyle.style_label(v_lbl, "mono")
		row.add_child(v_lbl)
		modal._slider_val_labels[s_key] = v_lbl

	# Live Thermodynamic Energy Gauge Card (with C_req threshold tick marker)
	modal._thermo_card = PanelContainer.new()
	modal._thermo_card.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(12, 10, EvoUiStyle.RADIUS_MD))
	form_vbox.add_child(modal._thermo_card)

	var thermo_vbox := VBoxContainer.new()
	thermo_vbox.add_theme_constant_override("separation", 8)
	modal._thermo_card.add_child(thermo_vbox)

	var thermo_top := HBoxContainer.new()
	thermo_top.add_theme_constant_override("separation", 8)
	thermo_vbox.add_child(thermo_top)

	modal._thermo_title_lbl = Label.new()
	modal._thermo_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(modal._thermo_title_lbl, "section")
	thermo_top.add_child(modal._thermo_title_lbl)

	modal.auto_balance_button = Button.new()
	EvoUiStyle.style_button(modal.auto_balance_button, "secondary")
	modal.auto_balance_button.pressed.connect(modal._auto_balance_vector)
	thermo_top.add_child(modal.auto_balance_button)

	modal.balance_bar = ProgressBar.new()
	modal.balance_bar.min_value = 0.0
	modal.balance_bar.max_value = 1.6
	modal.balance_bar.show_percentage = false
	modal.balance_bar.custom_minimum_size = Vector2(0.0, 22.0)
	thermo_vbox.add_child(modal.balance_bar)

	var overlay := ThermoThresholdOverlay.new()
	modal.balance_bar.add_child(overlay)
	modal._thermo_overlay = overlay

	modal._thermo_metrics_lbl = Label.new()
	EvoUiStyle.style_label(modal._thermo_metrics_lbl, "mono")
	modal._thermo_metrics_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	thermo_vbox.add_child(modal._thermo_metrics_lbl)

	modal.balance_status_label = Label.new()
	modal.balance_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(modal.balance_status_label, "secondary")
	thermo_vbox.add_child(modal.balance_status_label)


static func init_new_trait_or_decision(modal: Control) -> void:
	if modal._current_tab == "biological":
		modal.id_edit.text = modal._next_custom_id("bio")
		modal.name_edit.text = EvoUiStyle.tr_text(modal._lang, "Adaptación Metabólica", "Metabolic Adaptation")
		modal.desc_edit.text = EvoUiStyle.tr_text(
			modal._lang,
			"Rasgo biológico experimental diseñado en el laboratorio.",
			"Experimental biological trait crafted in the lab."
		)
		modal.enables_culture_check.button_pressed = false
		set_vector_to_sliders(modal, EvoTypes.BiophysicalVector.new(0.15, 0.30, 0.05, 0.20, 0.10, 0.20))
	else:
		modal.id_edit.text = modal._next_custom_id("cul")
		modal.name_edit.text = EvoUiStyle.tr_text(modal._lang, "Tradición Artesanal", "Artisanal Tradition")
		modal.desc_edit.text = EvoUiStyle.tr_text(
			modal._lang,
			"Práctica cultural transmitida socialmente entre generaciones.",
			"Socially transmitted cultural practice across generations."
		)
		set_vector_to_sliders(modal, EvoTypes.BiophysicalVector.new(0.20, 0.35, 0.15, 0.10, 0.35, 0.45))


static func save_trait_or_decision(modal: Control, clean_name: String, clean_desc: String) -> void:
	var raw_vec := read_vector_from_sliders(modal)
	var free_mode: bool = modal._world_state.free_sandbox_mode if modal._world_state != null else false
	var final_vec := raw_vec if free_mode else EvoUiStyle.balance_vector(raw_vec)
	set_vector_to_sliders(modal, final_vec)
	update_thermodynamics_preview(modal)

	var prefix := "bio" if modal._current_tab == "biological" else "cul"
	var tr := EvoTypes.TraitDef.new()
	tr.id = modal._resolve_target_id(prefix)
	tr.name = clean_name
	tr.description = clean_desc
	tr.category = modal._current_tab
	tr.origin = "user"
	tr.vector = final_vec
	tr.enables_cultural_transmission = modal.enables_culture_check.button_pressed if modal._current_tab == "biological" else false
	if modal._world_state != null and modal._world_state.traits_catalog.has(tr.id):
		var prev_tr: EvoTypes.TraitDef = modal._world_state.traits_catalog[tr.id]
		tr.mutually_exclusive_with = prev_tr.mutually_exclusive_with.duplicate()
	if modal._world_state != null:
		modal._world_state.traits_catalog[tr.id] = tr
		EvoUserSettings.save_user_catalog(modal._world_state)
	modal._selected_id = tr.id
	modal.id_edit.text = tr.id
	modal._rebuild_strategy_trait_checks()
	modal.catalog_item_saved.emit("trait", tr.to_dict())
	modal._rebuild_catalog_list()
	modal._update_labels()
	modal._show_saved_feedback(tr.id)


static func refresh_thermo_labels(modal: Control, is_strat: bool) -> void:
	modal.enables_culture_check.text = EvoUiStyle.tr_text(
		modal._lang,
		"Habilita transmisión cultural (enablesCulturalTransmission)",
		"Enables cultural transmission (enablesCulturalTransmission)"
	)

	modal.enables_culture_check.visible = (modal._current_tab == "biological")
	modal._sliders_card.visible = not is_strat
	modal._thermo_card.visible = not is_strat

	var slider_names_es := {
		"metabolic_cost": "Coste Metabólico (-1 a +1)",
		"extraction_efficiency": "Eficiencia de Extracción (-1 a +1)",
		"ecological_impact": "Impacto Ecológico (-1 a +1)",
		"spatial_mobility": "Movilidad Espacial (-1 a +1)",
		"social_cohesion": "Cohesión Social (-1 a +1)",
		"transmission_threshold": "Umbral de Transmisión (0 a +1)"
	}
	var slider_names_en := {
		"metabolic_cost": "Metabolic Cost (-1 to +1)",
		"extraction_efficiency": "Extraction Efficiency (-1 to +1)",
		"ecological_impact": "Ecological Impact (-1 to +1)",
		"spatial_mobility": "Spatial Mobility (-1 to +1)",
		"social_cohesion": "Social Cohesion (-1 to +1)",
		"transmission_threshold": "Transmission Threshold (0 to +1)"
	}
	for s_key in modal.SLIDER_KEYS:
		var lbl: Label = modal._slider_title_labels[s_key]
		lbl.text = str(slider_names_en[s_key]) if modal._lang == "en" else str(slider_names_es[s_key])

	modal._thermo_title_lbl.text = EvoUiStyle.tr_text(
		modal._lang,
		"EQUILIBRIO TERMODINÁMICO EN VIVO",
		"LIVE THERMODYNAMIC BALANCE"
	)
	modal.auto_balance_button.text = EvoUiStyle.tr_text(modal._lang, "Auto-Equilibrar Vector", "Auto-Balance Vector")


static func auto_balance_vector(modal: Control) -> void:
	var vec := read_vector_from_sliders(modal)
	var balanced := EvoUiStyle.balance_vector(vec)
	set_vector_to_sliders(modal, balanced)
	update_thermodynamics_preview(modal)


static func on_catalog_trait_clicked(modal: Control, trait_id: String) -> void:
	if modal._world_state == null or not modal._world_state.traits_catalog.has(trait_id):
		return
	var tr: EvoTypes.TraitDef = modal._world_state.traits_catalog[trait_id]
	modal._selected_id = tr.id
	modal.id_edit.text = tr.id
	modal.name_edit.text = EvoI18n.trait_name(modal._lang, tr)
	modal.desc_edit.text = EvoI18n.trait_description(modal._lang, tr)
	modal.enables_culture_check.button_pressed = tr.enables_cultural_transmission
	set_vector_to_sliders(modal, tr.vector)
	modal._feedback_lbl.text = ""
	modal._update_labels()
	modal._rebuild_catalog_list()
	update_thermodynamics_preview(modal)


static func set_vector_to_sliders(modal: Control, vec: EvoTypes.BiophysicalVector) -> void:
	modal._updating_sliders = true
	(modal.sliders["metabolic_cost"] as HSlider).value = vec.metabolic_cost
	(modal.sliders["extraction_efficiency"] as HSlider).value = vec.extraction_efficiency
	(modal.sliders["ecological_impact"] as HSlider).value = vec.ecological_impact
	(modal.sliders["spatial_mobility"] as HSlider).value = vec.spatial_mobility
	(modal.sliders["social_cohesion"] as HSlider).value = vec.social_cohesion
	(modal.sliders["transmission_threshold"] as HSlider).value = vec.transmission_threshold
	modal._updating_sliders = false
	refresh_slider_value_labels(modal)


static func read_vector_from_sliders(modal: Control) -> EvoTypes.BiophysicalVector:
	return EvoTypes.BiophysicalVector.new(
		snappedf((modal.sliders["metabolic_cost"] as HSlider).value, 0.01),
		snappedf((modal.sliders["extraction_efficiency"] as HSlider).value, 0.01),
		snappedf((modal.sliders["ecological_impact"] as HSlider).value, 0.01),
		snappedf((modal.sliders["spatial_mobility"] as HSlider).value, 0.01),
		snappedf((modal.sliders["social_cohesion"] as HSlider).value, 0.01),
		snappedf((modal.sliders["transmission_threshold"] as HSlider).value, 0.01)
	)


static func refresh_slider_value_labels(modal: Control) -> void:
	for s_key in modal.SLIDER_KEYS:
		var val: float = (modal.sliders[s_key] as HSlider).value
		var lbl: Label = modal._slider_val_labels[s_key]
		lbl.text = "%+.2f" % val if s_key != "transmission_threshold" else "%.2f" % val
		var col := EvoUiStyle.TEXT_MUTED
		if not is_zero_approx(val):
			if s_key == "transmission_threshold":
				col = EvoUiStyle.STATUS_CULTURE
			elif s_key == "metabolic_cost" or s_key == "ecological_impact":
				col = EvoUiStyle.STATUS_OK if val < 0.0 else EvoUiStyle.STATUS_WARN
			else:
				col = EvoUiStyle.STATUS_OK if val > 0.0 else EvoUiStyle.STATUS_WARN
		lbl.add_theme_color_override("font_color", col)


static func update_thermodynamics_preview(modal: Control) -> void:
	if modal._thermo_metrics_lbl == null:
		return
	refresh_slider_value_labels(modal)
	var vec := read_vector_from_sliders(modal)
	var free_mode: bool = modal._world_state.free_sandbox_mode if modal._world_state != null else false
	var eval_res := EvoUiStyle.evaluate_thermodynamics(vec, free_mode)
	var a_plus: float = float(eval_res["a_plus"])
	var c_actual: float = float(eval_res["c_actual"])
	var c_req: float = float(eval_res["c_req"])
	var is_bal: bool = bool(eval_res["is_balanced"])
	var bal_vec: EvoTypes.BiophysicalVector = eval_res["balanced_vector"]

	var gauge_max := maxf(1.5, maxf(c_actual, c_req) + 0.25)
	modal.balance_bar.min_value = 0.0
	modal.balance_bar.max_value = gauge_max
	modal.balance_bar.value = clampf(c_actual, 0.0, gauge_max)
	EvoUiStyle.style_progress_bar(modal.balance_bar, EvoUiStyle.STATUS_OK if is_bal else EvoUiStyle.STATUS_WARN)

	if modal._thermo_overlay is ThermoThresholdOverlay:
		(modal._thermo_overlay as ThermoThresholdOverlay).set_metrics(c_actual, c_req, gauge_max, is_bal)

	modal._thermo_metrics_lbl.text = "A+: %.2f   |   C_actual: %+.2f   |   C_req: %.2f" % [a_plus, c_actual, c_req]

	if is_bal:
		modal.balance_status_label.text = EvoUiStyle.tr_text(
			modal._lang,
			"✓ Viable — Cumple la Ley de Conservación Termodinámica (C_actual >= C_req).",
			"✓ Viable — Complies with Thermodynamic Conservation (C_actual >= C_req)."
		)
		modal.balance_status_label.add_theme_color_override("font_color", EvoUiStyle.STATUS_OK)
	else:
		modal.balance_status_label.text = EvoUiStyle.tr_text(
			modal._lang,
			"⚠ Déficit energético: al guardar se auto-equilibrará a Coste Metabólico = %+.2f, Impacto Eco = %+.2f." % [bal_vec.metabolic_cost, bal_vec.ecological_impact],
			"⚠ Energy deficit: saving will auto-balance to Metabolic Cost = %+.2f, Eco Impact = %+.2f." % [bal_vec.metabolic_cost, bal_vec.ecological_impact]
		)
		modal.balance_status_label.add_theme_color_override("font_color", EvoUiStyle.STATUS_WARN)


static func on_slider_value_changed(modal: Control, _val: float, _key: String) -> void:
	if modal._updating_sliders:
		return
	update_thermodynamics_preview(modal)
