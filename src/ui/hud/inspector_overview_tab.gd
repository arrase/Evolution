class_name EvoInspectorOverviewTab
extends VBoxContainer

signal tab_jump_requested(tab_id: String)

var posture_pill: EvoUiWidgets.StatusPill
var union_v_lbl: Label

var _kpi_pop: EvoUiWidgets.KpiCard
var _kpi_res: EvoUiWidgets.KpiCard
var _kpi_food: EvoUiWidgets.KpiCard
var _kpi_sal: EvoUiWidgets.KpiCard
var _fort_hdr_lbl: Label
var _wall_k_lbl: Label
var _wall_pill: EvoUiWidgets.StatusPill
var _posture_k_lbl: Label
var _union_row: HBoxContainer
var _union_k_lbl: Label
var _rep_k_lbl: Label
var _rep_pill: EvoUiWidgets.StatusPill
var _lin_k_lbl: Label
var _lin_v_lbl: Label
var _turn_hdr_lbl: Label
var _turn_dom_k_lbl: Label
var _turn_dom_v_lbl: Label
var _turn_ext_k_lbl: Label
var _turn_ext_v_lbl: Label
var _turn_reason_lbl: Label
var _jump_relations_btn: Button
var _jump_mind_btn: Button


func setup() -> void:
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)

	_kpi_pop = EvoUiWidgets.KpiCard.new()
	_kpi_res = EvoUiWidgets.KpiCard.new()
	_kpi_food = EvoUiWidgets.KpiCard.new()
	_kpi_sal = EvoUiWidgets.KpiCard.new()
	grid.add_child(_kpi_pop)
	grid.add_child(_kpi_res)
	grid.add_child(_kpi_food)
	grid.add_child(_kpi_sal)

	# Fortification & Standing Card
	var fort_vb: VBoxContainer = EvoUiWidgets.make_inspector_card(self, 6)["vbox"]
	_fort_hdr_lbl = _add_section_title(fort_vb)

	var wall_row := EvoUiWidgets.make_kv_pill_row(fort_vb)
	_wall_k_lbl = wall_row["key"]
	_wall_pill = wall_row["pill"]

	var posture_row := EvoUiWidgets.make_kv_pill_row(fort_vb)
	_posture_k_lbl = posture_row["key"]
	posture_pill = posture_row["pill"]

	var rep_row := EvoUiWidgets.make_kv_pill_row(fort_vb)
	_rep_k_lbl = rep_row["key"]
	_rep_pill = rep_row["pill"]

	var u_row := _make_kv_body_row(fort_vb)
	_union_row = u_row["row"]
	_union_k_lbl = u_row["key"]
	union_v_lbl = u_row["val"]
	_union_row.visible = false

	var l_row := _make_kv_body_row(fort_vb)
	_lin_k_lbl = l_row["key"]
	_lin_v_lbl = l_row["val"]

	# Active Turn Summary Card
	var turn_vb: VBoxContainer = EvoUiWidgets.make_inspector_card(self, 6, EvoUiStyle.ACCENT_BRASS)["vbox"]
	_turn_hdr_lbl = _add_section_title(turn_vb)

	var dom_row := _make_kv_body_row(turn_vb)
	_turn_dom_k_lbl = dom_row["key"]
	_turn_dom_v_lbl = dom_row["val"]

	var ext_row := _make_kv_body_row(turn_vb)
	_turn_ext_k_lbl = ext_row["key"]
	_turn_ext_v_lbl = ext_row["val"]

	_turn_reason_lbl = Label.new()
	_turn_reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_turn_reason_lbl.max_lines_visible = 3
	EvoUiStyle.style_label(_turn_reason_lbl, "secondary")
	turn_vb.add_child(_turn_reason_lbl)

	var quick_row := HBoxContainer.new()
	quick_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_row.add_theme_constant_override("separation", 6)
	turn_vb.add_child(quick_row)

	_jump_relations_btn = Button.new()
	_jump_relations_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_button(_jump_relations_btn, "secondary")
	_jump_relations_btn.pressed.connect(tab_jump_requested.emit.bind("relations"))
	quick_row.add_child(_jump_relations_btn)

	_jump_mind_btn = Button.new()
	_jump_mind_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_button(_jump_mind_btn, "secondary")
	_jump_mind_btn.pressed.connect(tab_jump_requested.emit.bind("mind"))
	quick_row.add_child(_jump_mind_btn)


func update_chrome(lang: String) -> void:
	_fort_hdr_lbl.text = EvoUiStyle.tr_text(lang, "FORTIFICACIÓN Y ESTATUS", "FORTIFICATION & STANDING")
	_wall_k_lbl.text = EvoI18n.t(lang, "inspector_defense_label")
	_posture_k_lbl.text = EvoI18n.t(lang, "badge.defense_posture")
	_rep_k_lbl.text = EvoI18n.t(lang, "badge.reputation")
	_union_k_lbl.text = EvoUiStyle.tr_text(lang, "Distritos", "Districts")
	_lin_k_lbl.text = EvoI18n.t(lang, "tool.phylo_tree")
	_turn_hdr_lbl.text = EvoUiStyle.tr_text(lang, "TURNO ACTIVO", "ACTIVE TURN SUMMARY")
	_turn_dom_k_lbl.text = EvoI18n.t(lang, "ui.policy_domestic")
	_turn_ext_k_lbl.text = EvoI18n.t(lang, "ui.policy_foreign")
	_jump_relations_btn.text = EvoI18n.t(lang, "insp.tab.relations") + " →"
	_jump_mind_btn.text = EvoI18n.t(lang, "insp.tab.mind") + " →"


func refresh(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	var tier_lbl := EvoUiStyle.get_village_tier_label(d.population, lang, d.merged_count, d.defense_tier, d.is_multi_hex())
	var pop_delta := ("%+d" % d.last_population_delta) if d.last_population_delta != 0 else "0"
	var pop_d_col := EvoUiStyle.STATUS_OK if d.last_population_delta > 0 else (EvoUiStyle.STATUS_DANGER if d.last_population_delta < 0 else EvoUiStyle.TEXT_MUTED)
	_kpi_pop.set_kpi(EvoI18n.t(lang, "panel.population"), str(d.population), pop_delta, pop_d_col, -1.0, EvoUiStyle.ACCENT_BRASS, d.get_village_roman())
	_kpi_pop.tooltip_text = "%d (%s) · %s" % [d.population, pop_delta, tier_lbl]

	var v_status := d.get_vital_status()
	var res_delta := "%+.0fE" % d.last_energy_delta
	var res_d_col := EvoUiStyle.STATUS_OK if d.last_energy_delta >= 0.0 else EvoUiStyle.STATUS_DANGER
	_kpi_res.set_kpi(EvoI18n.t(lang, "panel.reserves"), "%.0f" % d.energy_reserves, res_delta, res_d_col, -1.0, EvoUiStyle.ACCENT_BRASS, EvoUiStyle.get_vital_status_label(v_status, lang))
	_kpi_res.tooltip_text = "%.1f (%+.1f) · %s" % [d.energy_reserves, d.last_energy_delta, EvoUiStyle.get_vital_status_label(v_status, lang)]

	var food := EvoHudInspectorFormatters.format_food_intake_status(d)
	_kpi_food.set_kpi(EvoI18n.t(lang, "ui.food_adequacy"), str(food["value_text"]), "", EvoUiStyle.TEXT_SECONDARY, float(food["pct"]), food["color"] as Color, str(food["subtitle"]))
	_kpi_food.tooltip_text = str(food["right_text"])

	var sal := EvoHudInspectorFormatters.format_salubrity_status(d, lang)
	_kpi_sal.set_kpi(EvoI18n.t(lang, "ui.salubrity"), str(sal["value_text"]), str(sal["status_text"]), sal["color"] as Color, float(sal["pct"]), sal["color"] as Color, "")
	_kpi_sal.tooltip_text = str(sal["right_text"])

	var def_txt := EvoI18n.t(lang, "inspector_defense_%d" % clampi(d.defense_tier, 0, 3))
	var def_col := EvoUiStyle.STATUS_INFO if d.defense_tier >= 2 else (EvoUiStyle.ACCENT_BRASS if d.defense_tier == 1 else EvoUiStyle.TEXT_SECONDARY)
	_wall_pill.set_status(def_txt, def_col, "shield", false)

	var posture_txt := EvoUiStyle.get_defense_posture_label(d.defense_posture, lang)
	var pos_col := EvoUiStyle.STATUS_WARN if d.defense_posture == "mobilized_garrison" else (EvoUiStyle.STATUS_INFO if d.defense_posture == "patrol_fields" else EvoUiStyle.STATUS_OK)
	posture_pill.set_status(posture_txt, pos_col, "", true)

	var rep_word := EvoRelations.reputation_word(d.reputation, lang)
	_rep_pill.set_status("%+.2f · %s" % [d.reputation, rep_word], EvoHudInspectorFormatters.reputation_color(d.reputation), "", true)

	if d.is_multi_hex():
		_union_row.visible = true
		var coords_str := ") · (".join(d.urban_hex_ids)
		var next_u := EvoUiStyle.tr_text(lang, "%d distritos (%s)" % [d.urban_hex_ids.size(), coords_str], "%d united districts (%s)" % [d.urban_hex_ids.size(), coords_str])
		if union_v_lbl.text != next_u:
			union_v_lbl.text = next_u
	elif d.merged_count > 0:
		_union_row.visible = true
		var next_m := EvoI18n.t(lang, "inspector_merged_city", {"count": str(d.merged_count + 1)})
		if union_v_lbl.text != next_m:
			union_v_lbl.text = next_m
	else:
		_union_row.visible = false

	var lin_name := (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).name if state.lineage_tree.has(d.lineage_id) else d.lineage_id
	if _lin_v_lbl.text != lin_name:
		_lin_v_lbl.text = lin_name

	var dom_lbl := EvoHudInspectorFormatters.format_action_label(state, lang, d.domestic_action)
	if _turn_dom_v_lbl.text != dom_lbl:
		_turn_dom_v_lbl.text = dom_lbl
	var ext_lbl := EvoHudInspectorFormatters.format_action_label(state, lang, str(d.chosen_action["key"]))
	if _turn_ext_v_lbl.text != ext_lbl:
		_turn_ext_v_lbl.text = ext_lbl

	var reason_txt := EvoHudInspectorFormatters.resolve_reason_text(d, lang)
	if _turn_reason_lbl.text != reason_txt:
		_turn_reason_lbl.text = reason_txt
		_turn_reason_lbl.tooltip_text = reason_txt


func _add_section_title(parent: VBoxContainer) -> Label:
	var lbl := Label.new()
	EvoUiStyle.style_label(lbl, "section")
	parent.add_child(lbl)
	return lbl


func _make_kv_body_row(parent: VBoxContainer) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)
	parent.add_child(hb)

	var kl := Label.new()
	EvoUiStyle.style_label(kl, "secondary")
	kl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	hb.add_child(kl)

	var vl := Label.new()
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(vl, "body")
	vl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	hb.add_child(vl)
	return {"row": hb, "key": kl, "val": vl}
