class_name EvoInspectorMindTab
extends VBoxContainer

const DOM_POLICY_POOL_SIZE: int = 4
const EXT_POLICY_POOL_SIZE: int = 4
const POSTURE_POLICY_POOL_SIZE: int = 3

var ethos_martial: EvoUiWidgets.BipolarBar
var ethos_mercantile: EvoUiWidgets.BipolarBar
var ethos_communal: EvoUiWidgets.BipolarBar
var delib_reason_lbl: Label
var delib_plan_v_lbl: Label

var _model_hdr_lbl: Label
var _model_lbl: Label
var _delib_pill: EvoUiWidgets.StatusPill
var _conf_bar: Dictionary = {}
var _ethos_hdr_lbl: Label
var _delib_hdr_lbl: Label
var _delib_plan_k_lbl: Label
var _delib_outcome_k_lbl: Label
var _delib_outcome_v_lbl: Label
var _policy_dom_hdr_lbl: Label
var _policy_dom_bars: Array[Dictionary] = []
var _policy_ext_hdr_lbl: Label
var _policy_ext_bars: Array[Dictionary] = []
var _policy_pos_hdr_lbl: Label
var _policy_pos_bars: Array[Dictionary] = []


func setup() -> void:
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	# 1. Cognitive Identity Card
	var model_vb: VBoxContainer = EvoUiWidgets.make_inspector_card(self, 6)["vbox"]
	var model_top := HBoxContainer.new()
	model_top.add_theme_constant_override("separation", 6)
	model_vb.add_child(model_top)

	_model_hdr_lbl = Label.new()
	_model_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_model_hdr_lbl, "section")
	model_top.add_child(_model_hdr_lbl)

	_delib_pill = EvoUiWidgets.StatusPill.new()
	_delib_pill.visible = false
	model_top.add_child(_delib_pill)

	_model_lbl = Label.new()
	_model_lbl.clip_text = true
	_model_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(_model_lbl, "mono")
	_model_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	model_vb.add_child(_model_lbl)

	_conf_bar = EvoUiWidgets.make_meter_bar(model_vb, 7.0)

	# 2. 3-Axis Bipolar Cultural Ethos Card
	var ethos_vb: VBoxContainer = EvoUiWidgets.make_inspector_card(self, 6)["vbox"]
	_ethos_hdr_lbl = _add_section_title(ethos_vb)
	ethos_martial = EvoUiWidgets.BipolarBar.new()
	ethos_mercantile = EvoUiWidgets.BipolarBar.new()
	ethos_communal = EvoUiWidgets.BipolarBar.new()
	ethos_vb.add_child(ethos_martial)
	ethos_vb.add_child(ethos_mercantile)
	ethos_vb.add_child(ethos_communal)

	# 3. Deliberation Card
	var delib_vb: VBoxContainer = EvoUiWidgets.make_inspector_card(self, 6, EvoUiStyle.ACCENT_BRASS)["vbox"]
	_delib_hdr_lbl = _add_section_title(delib_vb)

	delib_reason_lbl = Label.new()
	delib_reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(delib_reason_lbl, "body")
	delib_reason_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	delib_vb.add_child(delib_reason_lbl)

	_delib_plan_k_lbl = _add_section_title(delib_vb)
	_delib_plan_k_lbl.visible = false

	delib_plan_v_lbl = Label.new()
	delib_plan_v_lbl.visible = false
	delib_plan_v_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(delib_plan_v_lbl, "secondary")
	delib_vb.add_child(delib_plan_v_lbl)

	_delib_outcome_k_lbl = _add_section_title(delib_vb)
	_delib_outcome_k_lbl.visible = false

	_delib_outcome_v_lbl = Label.new()
	_delib_outcome_v_lbl.visible = false
	_delib_outcome_v_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_delib_outcome_v_lbl, "secondary")
	delib_vb.add_child(_delib_outcome_v_lbl)

	# 4. Policy Distributions Card
	var pol_vb: VBoxContainer = EvoUiWidgets.make_inspector_card(self, 6)["vbox"]
	_policy_dom_hdr_lbl = _add_section_title(pol_vb)
	for _i in range(DOM_POLICY_POOL_SIZE):
		_policy_dom_bars.append(_make_policy_bar(pol_vb))

	pol_vb.add_child(HSeparator.new())
	_policy_ext_hdr_lbl = _add_section_title(pol_vb)
	for _i in range(EXT_POLICY_POOL_SIZE):
		_policy_ext_bars.append(_make_policy_bar(pol_vb))

	pol_vb.add_child(HSeparator.new())
	_policy_pos_hdr_lbl = _add_section_title(pol_vb)
	for _i in range(POSTURE_POLICY_POOL_SIZE):
		_policy_pos_bars.append(_make_policy_bar(pol_vb))


func update_chrome(lang: String) -> void:
	_model_hdr_lbl.text = EvoI18n.t(lang, "ui.cognitive_engine").to_upper()
	_ethos_hdr_lbl.text = EvoI18n.t(lang, "ui.ethos").to_upper()
	_delib_hdr_lbl.text = EvoI18n.t(lang, "ui.why_decision").to_upper()
	_delib_plan_k_lbl.text = EvoI18n.t(lang, "ui.current_plan").to_upper()
	_delib_outcome_k_lbl.text = EvoI18n.t(lang, "ui.last_outcome").to_upper()
	_policy_dom_hdr_lbl.text = EvoI18n.t(lang, "ui.policy_domestic").to_upper()
	_policy_ext_hdr_lbl.text = EvoI18n.t(lang, "ui.policy_foreign").to_upper()
	_policy_pos_hdr_lbl.text = EvoI18n.t(lang, "ui.policy_posture").to_upper()


func refresh(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	var is_pending := EvoDecisionModel.has_pending_jobs() and d.last_confidence <= 0.001 and d.last_reason == ""
	if _model_lbl.text != d.decision_model_tag:
		_model_lbl.text = d.decision_model_tag
	_delib_pill.visible = is_pending
	if is_pending:
		_delib_pill.set_status(EvoI18n.t(lang, "ui.deliberating") + "…", EvoUiStyle.STATUS_WARN, "", true)

	var conf_pct := clampf(d.last_confidence * 100.0, 0.0, 100.0)
	EvoUiWidgets.update_meter_bar(
		_conf_bar,
		EvoUiStyle.tr_text(lang, "Confianza decisional", "Decision confidence"),
		EvoI18n.t(lang, "ui.evaluating") if is_pending else ("%d%%" % int(round(conf_pct))),
		conf_pct,
		EvoUiStyle.ACCENT_BRASS if not is_pending else EvoUiStyle.STATUS_WARN
	)

	var em := float(d.ethos["martial"])
	var ec := float(d.ethos["mercantile"])
	var eo := float(d.ethos["communal"])
	var c_mar := EvoHudInspectorFormatters.ethos_bar_colors("martial")
	var c_mer := EvoHudInspectorFormatters.ethos_bar_colors("mercantile")
	var c_com := EvoHudInspectorFormatters.ethos_bar_colors("communal")
	ethos_martial.set_data(em, EvoI18n.t(lang, "ui.ethos_martial"), "%+.2f" % em, c_mar[0], c_mar[1])
	ethos_mercantile.set_data(ec, EvoI18n.t(lang, "ui.ethos_mercantile"), "%+.2f" % ec, c_mer[0], c_mer[1])
	ethos_communal.set_data(eo, EvoI18n.t(lang, "ui.ethos_communal"), "%+.2f" % eo, c_com[0], c_com[1])

	var reason_txt := EvoHudInspectorFormatters.resolve_reason_text(d, lang)
	if delib_reason_lbl.text != reason_txt:
		delib_reason_lbl.text = reason_txt

	var has_plan := d.current_plan != ""
	_delib_plan_k_lbl.visible = has_plan
	delib_plan_v_lbl.visible = has_plan
	if has_plan and delib_plan_v_lbl.text != d.current_plan:
		delib_plan_v_lbl.text = d.current_plan

	var has_out := d.last_outcome != ""
	_delib_outcome_k_lbl.visible = has_out
	_delib_outcome_v_lbl.visible = has_out
	if has_out and _delib_outcome_v_lbl.text != d.last_outcome:
		_delib_outcome_v_lbl.text = d.last_outcome

	_update_policy_pool(state, lang, _policy_dom_bars, d.domestic_probabilities, d.domestic_forecasts, d.domestic_action, false)
	_update_policy_pool(state, lang, _policy_ext_bars, d.action_probabilities, d.action_forecasts, str(d.chosen_action["key"]), false)
	_update_policy_pool(state, lang, _policy_pos_bars, d.posture_probabilities, d.posture_forecasts, d.defense_posture, true)


func _update_policy_pool(
	state: EvoTypes.WorldState,
	lang: String,
	pool: Array[Dictionary],
	probs: Dictionary,
	forecasts: Dictionary,
	selected_key: String,
	is_posture: bool
) -> void:
	var keys := probs.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ka := str(a)
		var kb := str(b)
		if ka == selected_key and kb != selected_key:
			return true
		if kb == selected_key and ka != selected_key:
			return false
		return float(probs[a]) > float(probs[b])
	)
	for i in range(pool.size()):
		var w := pool[i]
		var box := w["box"] as VBoxContainer
		if i >= keys.size():
			box.visible = false
			continue
		box.visible = true
		var key := str(keys[i])
		var prob := float(probs[key])
		var is_chosen := (key == selected_key)
		var lbl_str := EvoUiStyle.get_defense_posture_label(key, lang) if is_posture else EvoHudInspectorFormatters.format_action_label(state, lang, key)
		if is_chosen:
			lbl_str = "★ " + lbl_str
		var forecast := str(forecasts[key]) if forecasts.has(key) else ""
		box.tooltip_text = forecast if forecast != "" else lbl_str
		EvoUiWidgets.update_meter_bar(w, lbl_str, "%d%%" % int(round(prob * 100.0)), prob * 100.0, EvoUiStyle.ACCENT_BRASS if is_chosen else EvoUiStyle.BORDER_STRONG)
		var chosen_flag := 1 if is_chosen else 0
		if int(w["chosen_flag"]) != chosen_flag:
			w["chosen_flag"] = chosen_flag
			(w["label"] as Label).add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT if is_chosen else EvoUiStyle.TEXT_PRIMARY)
		var sub := w["sub"] as Label
		sub.visible = is_chosen and forecast != ""
		if sub.visible and sub.text != forecast:
			sub.text = forecast


func _add_section_title(parent: VBoxContainer) -> Label:
	var lbl := Label.new()
	EvoUiStyle.style_label(lbl, "section")
	parent.add_child(lbl)
	return lbl


func _make_policy_bar(parent: VBoxContainer) -> Dictionary:
	var w := EvoUiWidgets.make_meter_bar(parent, 6.0)
	var box := w["box"] as VBoxContainer
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var sub := Label.new()
	sub.visible = false
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(sub, "muted")
	box.add_child(sub)
	w["sub"] = sub
	w["chosen_flag"] = -1
	return w
