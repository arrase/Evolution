class_name EvoLabTraitTab
extends VBoxContainer

signal inject_requested()
signal selected_deme_changed(deme_id: String)

const SLIDER_KEYS: Array[String] = [
	"metabolic_cost",
	"extraction_efficiency",
	"ecological_impact",
	"spatial_mobility",
	"social_cohesion",
	"transmission_threshold"
]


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
		var req_x := clampf(c_req / max_val, 0.0, 1.0) * size.x
		var act_x := clampf(c_actual / max_val, 0.0, 1.0) * size.x

		if not is_balanced and req_x > act_x + 1.0:
			draw_rect(
				Rect2(act_x, 1.0, req_x - act_x, size.y - 2.0),
				Color(EvoUiStyle.STATUS_DANGER.r, EvoUiStyle.STATUS_DANGER.g, EvoUiStyle.STATUS_DANGER.b, 0.28),
				true
			)

		var tick_col := EvoUiStyle.ACCENT_GOLD_BRIGHT if is_balanced else Color("#FCA5A5")
		var clamped_tick_x := clampf(req_x, 2.0, size.x - 2.0)
		draw_line(Vector2(clamped_tick_x, -2.0), Vector2(clamped_tick_x, size.y + 2.0), tick_col, 2.4, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(clamped_tick_x - 4.0, 0.0),
			Vector2(clamped_tick_x + 4.0, 0.0),
			Vector2(clamped_tick_x, 4.5)
		]), tick_col)

		var req_txt := "C_req %.2f" % c_req
		var lbl_w := 76.0
		var align := HORIZONTAL_ALIGNMENT_LEFT
		var lbl_x := clamped_tick_x + 6.0
		if lbl_x + lbl_w > size.x - 4.0:
			lbl_x = maxf(4.0, clamped_tick_x - lbl_w - 6.0)
			align = HORIZONTAL_ALIGNMENT_RIGHT
		draw_string(mono_font, Vector2(lbl_x, size.y * 0.5 + 4.0), req_txt, align, lbl_w, EvoUiStyle.FONT_SIZE_XS, tick_col)


var enables_culture_check: CheckBox
var sliders: Dictionary = {} # axis_key -> HSlider
var balance_bar: ProgressBar
var thermo_overlay: ThermoThresholdOverlay
var balance_status_label: Label
var auto_balance_button: Button
var inject_row: HBoxContainer
var inject_deme_option: OptionButton
var inject_button: Button

var _slider_title_labels: Dictionary = {}
var _slider_val_labels: Dictionary = {}
var _thermo_title_lbl: Label
var _thermo_metrics_lbl: Label
var _inject_deme_lbl: Label
var _updating_sliders: bool = false
var _world_state: EvoTypes.WorldState = null
var _lang: String = "es"


func setup(lang: String = "es") -> void:
	_lang = lang
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	enables_culture_check = CheckBox.new()
	add_child(enables_culture_check)

	var sliders_card := PanelContainer.new()
	sliders_card.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(12, 10, EvoUiStyle.RADIUS_MD))
	add_child(sliders_card)

	var sliders_vbox := VBoxContainer.new()
	sliders_vbox.add_theme_constant_override("separation", 6)
	sliders_card.add_child(sliders_vbox)

	for s_key in SLIDER_KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		sliders_vbox.add_child(row)

		var t_lbl := Label.new()
		t_lbl.custom_minimum_size = Vector2(216.0, 0.0)
		EvoUiStyle.style_label(t_lbl, "secondary")
		row.add_child(t_lbl)
		_slider_title_labels[s_key] = t_lbl

		var slider := HSlider.new()
		slider.min_value = 0.0 if s_key == "transmission_threshold" else -1.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = 0.20 if s_key == "transmission_threshold" else 0.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(_on_slider_changed)
		row.add_child(slider)
		sliders[s_key] = slider

		var v_lbl := Label.new()
		v_lbl.custom_minimum_size = Vector2(54.0, 0.0)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		EvoUiStyle.style_label(v_lbl, "mono")
		row.add_child(v_lbl)
		_slider_val_labels[s_key] = v_lbl

	# Live Thermodynamic Gauge Card
	var thermo_card := PanelContainer.new()
	thermo_card.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(12, 10, EvoUiStyle.RADIUS_MD))
	add_child(thermo_card)

	var thermo_vbox := VBoxContainer.new()
	thermo_vbox.add_theme_constant_override("separation", 8)
	thermo_card.add_child(thermo_vbox)

	var thermo_top := HBoxContainer.new()
	thermo_top.add_theme_constant_override("separation", 8)
	thermo_vbox.add_child(thermo_top)

	_thermo_title_lbl = Label.new()
	_thermo_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_thermo_title_lbl, "section")
	thermo_top.add_child(_thermo_title_lbl)

	auto_balance_button = Button.new()
	EvoUiStyle.style_button(auto_balance_button, "secondary")
	auto_balance_button.pressed.connect(func() -> void: auto_balance(_world_state, _lang))
	thermo_top.add_child(auto_balance_button)

	balance_bar = ProgressBar.new()
	balance_bar.min_value = 0.0
	balance_bar.max_value = 1.6
	balance_bar.show_percentage = false
	balance_bar.custom_minimum_size = Vector2(0.0, 22.0)
	thermo_vbox.add_child(balance_bar)

	thermo_overlay = ThermoThresholdOverlay.new()
	balance_bar.add_child(thermo_overlay)

	_thermo_metrics_lbl = Label.new()
	EvoUiStyle.style_label(_thermo_metrics_lbl, "mono")
	_thermo_metrics_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	thermo_vbox.add_child(_thermo_metrics_lbl)

	balance_status_label = Label.new()
	balance_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(balance_status_label, "secondary")
	thermo_vbox.add_child(balance_status_label)

	# Inject Row (hosted below Save button by EvoLabModal)
	inject_row = HBoxContainer.new()
	inject_row.add_theme_constant_override("separation", 8)

	_inject_deme_lbl = Label.new()
	EvoUiStyle.style_label(_inject_deme_lbl, "secondary")
	inject_row.add_child(_inject_deme_lbl)

	inject_deme_option = OptionButton.new()
	inject_deme_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inject_deme_option.item_selected.connect(_on_inject_deme_selected)
	inject_row.add_child(inject_deme_option)

	inject_button = Button.new()
	inject_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_button(inject_button, "secondary")
	inject_button.pressed.connect(inject_requested.emit)
	inject_row.add_child(inject_button)


func refresh_labels(lang: String, current_tab: String, world_state: EvoTypes.WorldState, selected_deme_id: String) -> void:
	_lang = lang
	_world_state = world_state
	enables_culture_check.text = EvoUiStyle.tr_text(
		lang,
		"Habilita transmisión cultural",
		"Enables cultural transmission"
	)
	enables_culture_check.visible = (current_tab == "biological")

	var bipolar_range := "(-1 a +1)" if lang == "es" else "(-1 to +1)"
	var unipolar_range := "(0 a +1)" if lang == "es" else "(0 to +1)"
	for s_key in SLIDER_KEYS:
		var rng := unipolar_range if s_key == "transmission_threshold" else bipolar_range
		(_slider_title_labels[s_key] as Label).text = "%s %s" % [EvoI18n.t(lang, "axis." + s_key), rng]

	_thermo_title_lbl.text = EvoUiStyle.tr_text(lang, "EQUILIBRIO TERMODINÁMICO EN VIVO", "LIVE THERMODYNAMIC BALANCE")
	auto_balance_button.text = EvoUiStyle.tr_text(lang, "Auto-Equilibrar Vector", "Auto-Balance Vector")
	_inject_deme_lbl.text = EvoUiStyle.tr_text(lang, "Aldea:", "Settlement:")
	inject_button.text = EvoUiStyle.tr_text(lang, "Inyectar en Aldea", "Inject into Settlement")
	inject_button.disabled = (selected_deme_id == "" or world_state == null or not world_state.demes.has(selected_deme_id))


func init_new(category: String, world_state: EvoTypes.WorldState, lang: String) -> void:
	_world_state = world_state
	_lang = lang
	if category == "biological":
		enables_culture_check.button_pressed = false
		set_vector(EvoTypes.BiophysicalVector.new(0.15, 0.30, 0.05, 0.20, 0.10, 0.20))
	else:
		set_vector(EvoTypes.BiophysicalVector.new(0.20, 0.35, 0.15, 0.10, 0.35, 0.45))


func load_trait(tr: EvoTypes.TraitDef, world_state: EvoTypes.WorldState, lang: String) -> void:
	_world_state = world_state
	_lang = lang
	enables_culture_check.button_pressed = tr.enables_cultural_transmission
	set_vector(tr.vector)


func set_vector(vec: EvoTypes.BiophysicalVector) -> void:
	_updating_sliders = true
	(sliders["metabolic_cost"] as HSlider).value = vec.metabolic_cost
	(sliders["extraction_efficiency"] as HSlider).value = vec.extraction_efficiency
	(sliders["ecological_impact"] as HSlider).value = vec.ecological_impact
	(sliders["spatial_mobility"] as HSlider).value = vec.spatial_mobility
	(sliders["social_cohesion"] as HSlider).value = vec.social_cohesion
	(sliders["transmission_threshold"] as HSlider).value = vec.transmission_threshold
	_updating_sliders = false
	_refresh_slider_value_labels()


func read_vector() -> EvoTypes.BiophysicalVector:
	return EvoTypes.BiophysicalVector.new(
		snappedf((sliders["metabolic_cost"] as HSlider).value, 0.01),
		snappedf((sliders["extraction_efficiency"] as HSlider).value, 0.01),
		snappedf((sliders["ecological_impact"] as HSlider).value, 0.01),
		snappedf((sliders["spatial_mobility"] as HSlider).value, 0.01),
		snappedf((sliders["social_cohesion"] as HSlider).value, 0.01),
		snappedf((sliders["transmission_threshold"] as HSlider).value, 0.01)
	)


func auto_balance(world_state: EvoTypes.WorldState, lang: String) -> void:
	var balanced := EvoThermodynamics.validate_and_balance_thermodynamics(read_vector(), false)
	set_vector(balanced)
	update_thermodynamics_preview(world_state, lang)


func update_thermodynamics_preview(world_state: EvoTypes.WorldState, lang: String) -> void:
	_world_state = world_state
	_lang = lang
	_refresh_slider_value_labels()
	var vec := read_vector()
	var free_mode := world_state.free_sandbox_mode if world_state != null else false
	var metrics := EvoThermodynamics.evaluate_thermodynamics(vec)
	var a_plus: float = float(metrics["positive_advantages"])
	var c_actual: float = float(metrics["current_cost"])
	var c_req: float = float(metrics["required_cost"])
	var is_bal: bool = free_mode or bool(metrics["is_balanced"])
	var bal_vec := EvoThermodynamics.validate_and_balance_thermodynamics(vec, free_mode)

	var gauge_max := maxf(1.5, maxf(c_actual, c_req) + 0.25)
	balance_bar.min_value = 0.0
	balance_bar.max_value = gauge_max
	balance_bar.value = clampf(c_actual, 0.0, gauge_max)
	EvoUiStyle.style_progress_bar(balance_bar, EvoUiStyle.STATUS_OK if is_bal else EvoUiStyle.STATUS_WARN)

	thermo_overlay.set_metrics(c_actual, c_req, gauge_max, is_bal)
	_thermo_metrics_lbl.text = "A+: %.2f   |   C_actual: %+.2f   |   C_req: %.2f" % [a_plus, c_actual, c_req]

	if is_bal:
		balance_status_label.text = EvoUiStyle.tr_text(
			lang,
			"✓ Viable — Cumple la Ley de Conservación Termodinámica (C_actual >= C_req).",
			"✓ Viable — Complies with Thermodynamic Conservation (C_actual >= C_req)."
		)
		balance_status_label.add_theme_color_override("font_color", EvoUiStyle.STATUS_OK)
	else:
		balance_status_label.text = EvoUiStyle.tr_text(
			lang,
			"⚠ Déficit energético: al guardar se auto-equilibrará a Coste Metabólico = %+.2f, Impacto Eco = %+.2f." % [bal_vec.metabolic_cost, bal_vec.ecological_impact],
			"⚠ Energy deficit: saving will auto-balance to Metabolic Cost = %+.2f, Eco Impact = %+.2f." % [bal_vec.metabolic_cost, bal_vec.ecological_impact]
		)
		balance_status_label.add_theme_color_override("font_color", EvoUiStyle.STATUS_WARN)


func build_trait(
	target_id: String,
	category: String,
	clean_name: String,
	clean_desc: String,
	world_state: EvoTypes.WorldState,
	lang: String
) -> EvoTypes.TraitDef:
	var free_mode := world_state.free_sandbox_mode if world_state != null else false
	var final_vec := EvoThermodynamics.validate_and_balance_thermodynamics(read_vector(), free_mode)
	set_vector(final_vec)
	update_thermodynamics_preview(world_state, lang)

	var tr := EvoTypes.TraitDef.new()
	tr.id = target_id
	tr.name = clean_name
	tr.description = clean_desc
	tr.category = category
	tr.origin = "user"
	tr.vector = final_vec
	tr.enables_cultural_transmission = enables_culture_check.button_pressed if category == "biological" else false
	if world_state != null and world_state.traits_catalog.has(tr.id):
		var prev_tr: EvoTypes.TraitDef = world_state.traits_catalog[tr.id]
		tr.mutually_exclusive_with = prev_tr.mutually_exclusive_with.duplicate()
	return tr


func is_builtin_unmodified(
	existing: EvoTypes.TraitDef,
	category: String,
	target_id: String,
	name_val: String,
	desc_val: String,
	lang: String
) -> bool:
	if existing.origin not in ["catalog", "base"]:
		return false
	if target_id != "" and target_id != existing.id:
		return false
	if name_val != EvoI18n.trait_name(lang, existing).strip_edges() and name_val != existing.name.strip_edges():
		return false
	if desc_val != EvoI18n.trait_description(lang, existing).strip_edges() and desc_val != existing.description.strip_edges():
		return false
	if category == "biological" and enables_culture_check.button_pressed != existing.enables_cultural_transmission:
		return false
	var form_vec := read_vector()
	var ex_vec := existing.vector
	return (
		is_equal_approx(form_vec.metabolic_cost, snappedf(ex_vec.metabolic_cost, 0.01))
		and is_equal_approx(form_vec.extraction_efficiency, snappedf(ex_vec.extraction_efficiency, 0.01))
		and is_equal_approx(form_vec.ecological_impact, snappedf(ex_vec.ecological_impact, 0.01))
		and is_equal_approx(form_vec.spatial_mobility, snappedf(ex_vec.spatial_mobility, 0.01))
		and is_equal_approx(form_vec.social_cohesion, snappedf(ex_vec.social_cohesion, 0.01))
		and is_equal_approx(form_vec.transmission_threshold, snappedf(ex_vec.transmission_threshold, 0.01))
	)


func rebuild_inject_deme_options(world_state: EvoTypes.WorldState, selected_deme_id: String) -> String:
	inject_deme_option.clear()
	if world_state == null or world_state.demes.is_empty():
		return ""
	var idx := 0
	var selected_idx := 0
	for did in world_state.demes.keys():
		var d: EvoTypes.Deme = world_state.demes[did]
		inject_deme_option.add_item(d.name, idx)
		inject_deme_option.set_item_metadata(idx, d.id)
		if d.id == selected_deme_id:
			selected_idx = idx
		idx += 1
	inject_deme_option.select(selected_idx)
	return str(inject_deme_option.get_item_metadata(selected_idx))


func _refresh_slider_value_labels() -> void:
	for s_key in SLIDER_KEYS:
		var val: float = (sliders[s_key] as HSlider).value
		var lbl: Label = _slider_val_labels[s_key]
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


func _on_slider_changed(_val: float) -> void:
	if _updating_sliders:
		return
	update_thermodynamics_preview(_world_state, _lang)


func _on_inject_deme_selected(index: int) -> void:
	if index >= 0 and index < inject_deme_option.item_count:
		selected_deme_changed.emit(str(inject_deme_option.get_item_metadata(index)))
