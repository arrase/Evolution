class_name EvoHudInspectorPanel
extends RefCounted

const POLICY_POOL_SIZE: int = 3
const REL_POOL_SIZE: int = 8
const INBOX_POOL_SIZE: int = 4


static func _make_pooled_bar(parent: VBoxContainer, bar_h: float = 7.0) -> Dictionary:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(vb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	vb.add_child(hb)

	var l_lbl := Label.new()
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_lbl.clip_text = true
	l_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l_lbl.add_theme_font_size_override("font_size", 10)
	l_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_INK)
	hb.add_child(l_lbl)

	var r_lbl := Label.new()
	r_lbl.add_theme_font_size_override("font_size", 10)
	r_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	hb.add_child(r_lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, bar_h)
	EvoUiStyle.style_progress_bar(bar, EvoUiStyle.COLOR_GOLD_BEVEL)
	vb.add_child(bar)
	return {"box": vb, "label": l_lbl, "value": r_lbl, "bar": bar}


static func _make_ethos_bar(parent: HBoxContainer, fill_col: Color) -> Dictionary:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 1)
	parent.add_child(vb)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	vb.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 50.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	EvoUiStyle.style_progress_bar(bar, fill_col)
	vb.add_child(bar)
	return {"label": lbl, "bar": bar}


static func build_right_scroll_inspector(hud: Control) -> void:
	hud._inspector_frame = PanelContainer.new()
	hud._inspector_frame.anchor_left = 1.0
	hud._inspector_frame.anchor_right = 1.0
	hud._inspector_frame.anchor_top = 0.0
	hud._inspector_frame.anchor_bottom = 1.0
	hud._inspector_frame.offset_left = -308
	hud._inspector_frame.offset_right = -8
	hud._inspector_frame.offset_top = 100
	hud._inspector_frame.offset_bottom = -16
	hud._inspector_frame.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(4))
	hud.add_child(hud._inspector_frame)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 3)
	hud._inspector_frame.add_child(outer_vbox)

	# Wooden Scroll Roller Header
	var header_box := PanelContainer.new()
	header_box.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_header_box(5, 3))
	outer_vbox.add_child(header_box)

	var header_vbox := VBoxContainer.new()
	header_vbox.add_theme_constant_override("separation", 3)
	header_box.add_child(header_vbox)

	# Row 1: Compact Village Selector Row
	var village_sel_row := HBoxContainer.new()
	village_sel_row.add_theme_constant_override("separation", 3)
	header_vbox.add_child(village_sel_row)

	hud._inspector_header_swatch = ColorRect.new()
	hud._inspector_header_swatch.custom_minimum_size = Vector2(10, 18)
	hud._inspector_header_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._inspector_header_swatch.color = Color("#E07A5F")
	village_sel_row.add_child(hud._inspector_header_swatch)

	hud._village_prev_btn = Button.new()
	hud._village_prev_btn.text = "◀"
	hud._village_prev_btn.custom_minimum_size = Vector2(20, 20)
	hud._village_prev_btn.add_theme_font_size_override("font_size", 10)
	hud._village_prev_btn.pressed.connect(hud._on_village_cycle_pressed.bind(-1))
	village_sel_row.add_child(hud._village_prev_btn)

	hud._village_selector_opt = OptionButton.new()
	hud._village_selector_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._village_selector_opt.fit_to_longest_item = false
	hud._village_selector_opt.clip_text = true
	hud._village_selector_opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud._village_selector_opt.add_theme_font_size_override("font_size", 10)
	hud._village_selector_opt.item_selected.connect(hud._on_village_selector_item_selected)
	village_sel_row.add_child(hud._village_selector_opt)

	hud.deme_selector_option = hud._village_selector_opt

	hud._village_next_btn = Button.new()
	hud._village_next_btn.text = "▶"
	hud._village_next_btn.custom_minimum_size = Vector2(20, 20)
	hud._village_next_btn.add_theme_font_size_override("font_size", 10)
	hud._village_next_btn.pressed.connect(hud._on_village_cycle_pressed.bind(1))
	village_sel_row.add_child(hud._village_next_btn)

	hud._inspector_minimize_btn = Button.new()
	hud._inspector_minimize_btn.text = "▾"
	hud._inspector_minimize_btn.custom_minimum_size = Vector2(20, 20)
	hud._inspector_minimize_btn.add_theme_font_size_override("font_size", 10)
	hud._inspector_minimize_btn.tooltip_text = "▾ / ▸"
	hud._inspector_minimize_btn.pressed.connect(hud._on_toggle_inspector_minimize)
	village_sel_row.add_child(hud._inspector_minimize_btn)

	# Row 2: Cognitive Model Badge + Lineage Highlight Button
	var h_top := HBoxContainer.new()
	h_top.add_theme_constant_override("separation", 4)
	header_vbox.add_child(h_top)

	var model_badge_panel := PanelContainer.new()
	model_badge_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	model_badge_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_badge_style(Color("#271306"), EvoUiStyle.COLOR_GOLD_BEVEL))
	h_top.add_child(model_badge_panel)

	hud._inspector_model_badge_lbl = Label.new()
	hud._inspector_model_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._inspector_model_badge_lbl.clip_text = true
	hud._inspector_model_badge_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud._inspector_model_badge_lbl.add_theme_font_size_override("font_size", 10)
	hud._inspector_model_badge_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_CREAM_TEXT)
	model_badge_panel.add_child(hud._inspector_model_badge_lbl)

	hud._inspector_header_hl_btn = Button.new()
	hud._inspector_header_hl_btn.add_theme_font_size_override("font_size", 10)
	hud._inspector_header_hl_btn.pressed.connect(hud._on_header_highlight_pressed)
	h_top.add_child(hud._inspector_header_hl_btn)

	# Row 3: Prominent Village Strategy Badge
	hud._strategy_badge_panel = PanelContainer.new()
	hud._strategy_badge_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._strategy_badge_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_badge_style(Color("#271306"), Color("#10B981")))
	header_vbox.add_child(hud._strategy_badge_panel)

	hud.deme_strategy_label = Label.new()
	hud.deme_strategy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.deme_strategy_label.clip_text = true
	hud.deme_strategy_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.deme_strategy_label.add_theme_font_size_override("font_size", 10)
	hud.deme_strategy_label.add_theme_color_override("font_color", Color("#10B981"))
	hud._strategy_badge_panel.add_child(hud.deme_strategy_label)

	# Collapsible Scroll Body
	hud._inspector_body_vbox = VBoxContainer.new()
	hud._inspector_body_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud._inspector_body_vbox.add_theme_constant_override("separation", 3)
	outer_vbox.add_child(hud._inspector_body_vbox)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 3)
	hud._inspector_body_vbox.add_child(tabs_row)

	hud._tab_deme_btn = Button.new()
	hud._tab_deme_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._tab_deme_btn.add_theme_font_size_override("font_size", 10)
	hud._tab_deme_btn.pressed.connect(hud._on_inspector_tab_pressed.bind("deme"))
	tabs_row.add_child(hud._tab_deme_btn)

	hud._tab_traits_btn = Button.new()
	hud._tab_traits_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._tab_traits_btn.add_theme_font_size_override("font_size", 10)
	hud._tab_traits_btn.pressed.connect(hud._on_inspector_tab_pressed.bind("traits"))
	tabs_row.add_child(hud._tab_traits_btn)

	hud._tab_habitat_btn = Button.new()
	hud._tab_habitat_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._tab_habitat_btn.add_theme_font_size_override("font_size", 10)
	hud._tab_habitat_btn.pressed.connect(hud._on_inspector_tab_pressed.bind("habitat"))
	tabs_row.add_child(hud._tab_habitat_btn)

	var parchment_body := PanelContainer.new()
	parchment_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parchment_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parchment_body.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_panel(5, false))
	hud._inspector_body_vbox.add_child(parchment_body)

	hud._inspector_scroll = ScrollContainer.new()
	hud._inspector_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._inspector_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud._inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parchment_body.add_child(hud._inspector_scroll)

	var sheets_holder := VBoxContainer.new()
	sheets_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheets_holder.add_theme_constant_override("separation", 4)
	hud._inspector_scroll.add_child(sheets_holder)

	hud._deme_sheet_vbox = VBoxContainer.new()
	hud._deme_sheet_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._deme_sheet_vbox.add_theme_constant_override("separation", 4)
	sheets_holder.add_child(hud._deme_sheet_vbox)

	hud._traits_sheet_vbox = VBoxContainer.new()
	hud._traits_sheet_vbox.visible = false
	hud._traits_sheet_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._traits_sheet_vbox.add_theme_constant_override("separation", 4)
	sheets_holder.add_child(hud._traits_sheet_vbox)

	hud._hex_sheet_vbox = VBoxContainer.new()
	hud._hex_sheet_vbox.visible = false
	hud._hex_sheet_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._hex_sheet_vbox.add_theme_constant_override("separation", 4)
	sheets_holder.add_child(hud._hex_sheet_vbox)

	_build_pooled_deme_sheet(hud)


static func _build_pooled_deme_sheet(hud: Control) -> void:
	var w: Dictionary = {}
	hud._insp_widgets = w

	var empty_lbl := Label.new()
	empty_lbl.visible = false
	empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_lbl.add_theme_font_size_override("font_size", 11)
	empty_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	hud._deme_sheet_vbox.add_child(empty_lbl)
	w["empty_lbl"] = empty_lbl

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 4)
	hud._deme_sheet_vbox.add_child(body)
	w["body"] = body

	# 1. Compact 2-Column Vitals Summary Card
	var vitals_card := PanelContainer.new()
	vitals_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(Color("#fbf2de"), EvoUiStyle.COLOR_PARCHMENT_BORDER, 4))
	body.add_child(vitals_card)

	var v_vbox := VBoxContainer.new()
	v_vbox.add_theme_constant_override("separation", 3)
	vitals_card.add_child(v_vbox)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 2)
	v_vbox.add_child(grid)

	for key in ["pop_lbl", "def_lbl", "res_lbl", "posture_lbl"]:
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_INK)
		grid.add_child(lbl)
		w[key] = lbl

	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 6)
	v_vbox.add_child(bars_row)

	var food_vb := VBoxContainer.new()
	food_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_row.add_child(food_vb)
	w["food_bar"] = _make_pooled_bar(food_vb, 6.0)

	var sal_vb := VBoxContainer.new()
	sal_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_row.add_child(sal_vb)
	w["sal_bar"] = _make_pooled_bar(sal_vb, 6.0)

	var meta_lbl := Label.new()
	meta_lbl.clip_text = true
	meta_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meta_lbl.add_theme_font_size_override("font_size", 10)
	meta_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	v_vbox.add_child(meta_lbl)
	w["meta_lbl"] = meta_lbl

	var union_lbl := Label.new()
	union_lbl.visible = false
	union_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	union_lbl.add_theme_font_size_override("font_size", 10)
	union_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	v_vbox.add_child(union_lbl)
	w["union_lbl"] = union_lbl

	# 2. Decisions & Policy Bars Card (Pooled 3 Domestic + 3 Foreign)
	var dec_card := PanelContainer.new()
	dec_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(Color("#fbf2de"), EvoUiStyle.COLOR_PARCHMENT_BORDER, 4))
	body.add_child(dec_card)

	var dec_vbox := VBoxContainer.new()
	dec_vbox.add_theme_constant_override("separation", 3)
	dec_card.add_child(dec_vbox)

	var eval_lbl := Label.new()
	eval_lbl.visible = false
	eval_lbl.add_theme_font_size_override("font_size", 10)
	eval_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_AMBER_WARN)
	dec_vbox.add_child(eval_lbl)
	w["eval_lbl"] = eval_lbl

	var dom_title := Label.new()
	dom_title.add_theme_font_size_override("font_size", 10)
	dom_title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	dec_vbox.add_child(dom_title)
	w["dom_title"] = dom_title

	var dom_bars: Array[Dictionary] = []
	for _i in range(POLICY_POOL_SIZE):
		dom_bars.append(_make_pooled_bar(dec_vbox, 6.0))
	w["dom_bars"] = dom_bars

	var ext_title := Label.new()
	ext_title.add_theme_font_size_override("font_size", 10)
	ext_title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	dec_vbox.add_child(ext_title)
	w["ext_title"] = ext_title

	var ext_bars: Array[Dictionary] = []
	for _i in range(POLICY_POOL_SIZE):
		ext_bars.append(_make_pooled_bar(dec_vbox, 6.0))
	w["ext_bars"] = ext_bars

	# 3. Prominent "Why This Decision" Card (Ethos + AI Reason + Plan + Diplomatic Inbox)
	var why_card := PanelContainer.new()
	why_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(Color("#fff8e1"), EvoUiStyle.COLOR_GOLD_BEVEL, 5))
	body.add_child(why_card)

	var why_vbox := VBoxContainer.new()
	why_vbox.add_theme_constant_override("separation", 3)
	why_card.add_child(why_vbox)

	var why_title := Label.new()
	why_title.add_theme_font_size_override("font_size", 10)
	why_title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	why_vbox.add_child(why_title)
	w["why_title"] = why_title

	var ethos_row := HBoxContainer.new()
	ethos_row.add_theme_constant_override("separation", 4)
	why_vbox.add_child(ethos_row)
	w["ethos_martial"] = _make_ethos_bar(ethos_row, Color("#ef4444"))
	w["ethos_mercantile"] = _make_ethos_bar(ethos_row, Color("#f59e0b"))
	w["ethos_communal"] = _make_ethos_bar(ethos_row, Color("#10b981"))

	var why_reason := Label.new()
	why_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why_reason.add_theme_font_size_override("font_size", 10)
	why_reason.add_theme_color_override("font_color", EvoUiStyle.COLOR_INK)
	why_vbox.add_child(why_reason)
	w["why_reason"] = why_reason

	var why_plan := Label.new()
	why_plan.visible = false
	why_plan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why_plan.add_theme_font_size_override("font_size", 10)
	why_plan.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	why_vbox.add_child(why_plan)
	w["why_plan"] = why_plan

	var inbox_title := Label.new()
	inbox_title.visible = false
	inbox_title.add_theme_font_size_override("font_size", 10)
	inbox_title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	why_vbox.add_child(inbox_title)
	w["inbox_title"] = inbox_title

	var inbox_lbls: Array[Label] = []
	for _i in range(INBOX_POOL_SIZE):
		var il := Label.new()
		il.visible = false
		il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		il.add_theme_font_size_override("font_size", 10)
		il.add_theme_color_override("font_color", EvoUiStyle.COLOR_BLUE_INFO)
		why_vbox.add_child(il)
		inbox_lbls.append(il)
	w["inbox_lbls"] = inbox_lbls

	# 4. Clickable Relations Card (Pooled Neighbor Rows)
	var rel_card := PanelContainer.new()
	rel_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(Color("#f4e2b8"), EvoUiStyle.COLOR_PARCHMENT_BORDER, 4))
	body.add_child(rel_card)

	var rel_vbox := VBoxContainer.new()
	rel_vbox.add_theme_constant_override("separation", 2)
	rel_card.add_child(rel_vbox)

	var rel_title := Label.new()
	rel_title.add_theme_font_size_override("font_size", 10)
	rel_title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	rel_vbox.add_child(rel_title)
	w["rel_title"] = rel_title

	var rel_btns: Array[Button] = []
	for _i in range(REL_POOL_SIZE):
		var rb := Button.new()
		rb.visible = false
		rb.flat = true
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rb.clip_text = true
		rb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rb.add_theme_font_size_override("font_size", 10)
		rb.add_theme_color_override("font_hover_color", EvoUiStyle.COLOR_WOOD_DARK)
		rb.mouse_entered.connect(_on_rel_row_hovered.bind(hud, rb))
		rb.mouse_exited.connect(func() -> void: hud.chronicle_entry_unhovered.emit())
		rb.pressed.connect(_on_rel_row_pressed.bind(hud, rb))
		rel_vbox.add_child(rb)
		rel_btns.append(rb)
	w["rel_btns"] = rel_btns

	# 5. Recent Social Memory Card (Newest-First)
	var mem_card := PanelContainer.new()
	mem_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(Color("#fbf2de"), EvoUiStyle.COLOR_PARCHMENT_BORDER, 4))
	body.add_child(mem_card)

	var mem_lbl := Label.new()
	mem_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mem_lbl.add_theme_font_size_override("font_size", 10)
	mem_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	mem_card.add_child(mem_lbl)
	w["mem_lbl"] = mem_lbl


static func _on_rel_row_hovered(hud: Control, btn: Button) -> void:
	var from_h := str(btn.get_meta("_rel_from_hex", ""))
	var to_h := str(btn.get_meta("_rel_to_hex", ""))
	var ev_t := str(btn.get_meta("_rel_type", ""))
	if to_h != "":
		hud.chronicle_entry_hovered.emit(from_h, to_h, ev_t)


static func _on_rel_row_pressed(hud: Control, btn: Button) -> void:
	var from_h := str(btn.get_meta("_rel_from_hex", ""))
	var to_h := str(btn.get_meta("_rel_to_hex", ""))
	var to_d := str(btn.get_meta("_rel_deme_id", ""))
	var ev_t := str(btn.get_meta("_rel_type", ""))
	var last_ev := str(btn.get_meta("_rel_last_ev", ""))
	if to_h != "":
		hud._on_modal_jump_to_hex(to_h, to_d)
		hud.chronicle_entry_clicked.emit(from_h, to_h, ev_t, last_ev)


static func rebuild_villages_list(hud: Control) -> void:
	if hud._village_selector_opt == null:
		return

	if hud._world_state == null or hud._world_state.demes.is_empty():
		hud._village_selector_opt.clear()
		hud._village_selector_opt.add_item(EvoUiStyle.tr_text(hud._lang, "🏘️ 0 Aldeas Vivas", "🏘️ 0 Living Villages"), 0)
		hud._village_selector_opt.set_item_metadata(0, "")
		hud._village_selector_opt.disabled = true
		hud._village_prev_btn.disabled = true
		hud._village_next_btn.disabled = true
		hud.set_meta("_last_villages_sig", "")
		return

	var deme_list: Array[EvoTypes.Deme] = []
	for d_id in hud._world_state.demes.keys():
		deme_list.append(hud._world_state.demes[d_id])
	deme_list.sort_custom(func(a: EvoTypes.Deme, b: EvoTypes.Deme) -> bool: return a.population > b.population)

	var sig_parts: Array[String] = [hud._lang]
	for d in deme_list:
		sig_parts.append("%s:%d:%s" % [d.id, d.population, d.strategy_id])
	var sig := "|".join(sig_parts)

	var selected_idx := -1
	if str(hud.get_meta("_last_villages_sig", "")) != sig:
		hud.set_meta("_last_villages_sig", sig)
		hud._village_selector_opt.clear()
		hud._village_selector_opt.disabled = false
		var can_cycle := deme_list.size() > 1
		hud._village_prev_btn.disabled = not can_cycle
		hud._village_next_btn.disabled = not can_cycle
		var pop_unit := "pop." if hud._lang == "en" else "hab."
		for i in range(deme_list.size()):
			var d := deme_list[i]
			var strat_icon := EvoHudInspectorFormatters.resolve_deme_strategy_icon(hud._world_state, d)
			var item_lbl := "%s %s — %d %s" % [strat_icon, EvoHudInspectorFormatters.format_deme_with_hex(d), d.population, pop_unit]
			hud._village_selector_opt.add_item(item_lbl, i)
			hud._village_selector_opt.set_item_metadata(i, d.id)
			if d.id == hud._selected_deme_id:
				selected_idx = i
	else:
		for i in range(deme_list.size()):
			if deme_list[i].id == hud._selected_deme_id:
				selected_idx = i
				break

	if selected_idx >= 0 and hud._village_selector_opt.selected != selected_idx:
		hud._village_selector_opt.select(selected_idx)


static func rebuild_deme_sheet(hud: Control) -> void:
	if hud._deme_sheet_vbox == null or hud._traits_sheet_vbox == null:
		return
	var w: Dictionary = hud._insp_widgets
	if hud._inspector_tab == "traits":
		for child in hud._traits_sheet_vbox.get_children():
			child.queue_free()

	if hud._world_state == null or hud._selected_deme_id == "" or not hud._world_state.demes.has(hud._selected_deme_id):
		hud._inspector_model_badge_lbl.text = EvoUiStyle.tr_text(hud._lang, "🌿 Sin aldea seleccionada", "🌿 No village selected")
		hud._inspector_header_hl_btn.visible = false
		hud._strategy_badge_panel.visible = false
		hud.deme_strategy_label.text = ""
		var msg := EvoUiStyle.tr_text(
			hud._lang,
			"Selecciona una aldea en el selector superior o en el mapa para abrir su pergamino.",
			"Select a village in the top selector or on the map to open its scroll."
		)
		if hud._inspector_tab == "traits":
			var empty_lbl := Label.new()
			empty_lbl.text = msg
			empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_lbl.add_theme_font_size_override("font_size", 11)
			empty_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
			hud._traits_sheet_vbox.add_child(empty_lbl)
		else:
			(w["empty_lbl"] as Label).text = msg
			(w["empty_lbl"] as Label).visible = true
			(w["body"] as VBoxContainer).visible = false
		return

	var state: EvoTypes.WorldState = hud._world_state
	var lang: String = hud._lang
	var d: EvoTypes.Deme = state.demes[hud._selected_deme_id]
	var lin_name := d.lineage_id
	if state.lineage_tree.has(d.lineage_id):
		lin_name = (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).name

	var strat_id := d.strategy_id
	if strat_id == "" and state.lineage_tree.has(d.lineage_id):
		strat_id = (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).strategy_id
	var strat_icon := "🛡️"
	var strat_name := strat_id if strat_id != "" else "—"
	var strat_color_hex := d.color
	if state.strategies_catalog.has(strat_id):
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[strat_id]
		strat_icon = strat.icon
		strat_name = EvoI18n.strategy_name(lang, strat)
		strat_color_hex = strat.color

	var strat_col := Color.from_string(strat_color_hex, Color("#10B981"))
	hud._strategy_badge_panel.visible = true
	hud._strategy_badge_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_badge_style(Color("#271306"), strat_col))
	hud.deme_strategy_label.text = "🛡️ %s: %s %s" % [EvoI18n.t(lang, "insp_strategy"), strat_icon, strat_name]
	hud.deme_strategy_label.add_theme_color_override("font_color", strat_col)

	hud._inspector_header_swatch.color = Color.from_string(d.color, Color("#E07A5F"))
	hud._inspector_header_hl_btn.visible = true
	var is_hl: bool = (hud._highlighted_lineage_id == d.lineage_id and hud._highlighted_lineage_id != "")
	hud._inspector_header_hl_btn.text = EvoUiStyle.tr_text(lang, "✨ Linaje", "✨ Lineage")
	EvoUiStyle.apply_button_active(hud._inspector_header_hl_btn, is_hl)

	var is_pending: bool = (bool(hud._thinking_active) or EvoDecisionModel.has_pending_jobs()) and d.last_confidence <= 0.001 and d.last_reason == ""
	var conf_str := ("⏳ " + EvoI18n.t(lang, "ui.evaluating")) if is_pending else ("%d%%" % int(round(d.last_confidence * 100.0)))
	var coords_str := ") · (".join(d.urban_hex_ids) if d.is_multi_hex() else d.hex_id
	hud._inspector_model_badge_lbl.text = "🧠 %s · %s · 📍 (%s)" % [d.decision_model_tag, conf_str, coords_str]

	if hud._inspector_tab == "traits":
		EvoHudInspectorFormatters.populate_traits_sheet(hud, d)
		return

	(w["empty_lbl"] as Label).visible = false
	(w["body"] as VBoxContainer).visible = true

	# 1. Update Compact 2-Column Vitals Grid in place
	var pop_unit := "pop." if lang == "en" else "hab."
	var pop_delta_str := " (%+d)" % d.last_population_delta if d.last_population_delta != 0 else ""
	var tier_lbl := EvoUiStyle.get_village_tier_label(d.population, lang, d.merged_count, d.defense_tier, d.is_multi_hex())
	(w["pop_lbl"] as Label).text = "👥 %d%s · %s" % [d.population, pop_delta_str, d.get_village_roman()]
	(w["pop_lbl"] as Label).tooltip_text = "%d %s%s · %s" % [d.population, pop_unit, pop_delta_str, tier_lbl]

	var def_txt := EvoI18n.t(lang, "inspector_defense_%d" % clampi(d.defense_tier, 0, 3))
	(w["def_lbl"] as Label).text = "🏰 " + def_txt
	(w["def_lbl"] as Label).tooltip_text = def_txt

	var v_status := d.get_vital_status()
	var heart := EvoUiStyle.get_vital_status_heart(v_status)
	(w["res_lbl"] as Label).text = "🍯 %.0f (%+.0f) %s" % [d.energy_reserves, d.last_energy_delta, heart]
	(w["res_lbl"] as Label).tooltip_text = "%s · %s" % [EvoUiStyle.get_vital_status_label(v_status, lang), "%+.1f" % d.last_energy_delta]

	var posture_txt := EvoUiStyle.get_defense_posture_label(d.defense_posture, lang)
	(w["posture_lbl"] as Label).text = posture_txt
	(w["posture_lbl"] as Label).tooltip_text = posture_txt

	var food_info := EvoHudInspectorFormatters.format_food_intake_status(d)
	_update_bar_widget(w["food_bar"], "🍖", str(food_info["right_text"]), float(food_info["pct"]), food_info["color"] as Color, "")

	var sal_info := EvoHudInspectorFormatters.format_salubrity_status(d, lang)
	_update_bar_widget(w["sal_bar"], "🏥", str(sal_info["right_text"]), float(sal_info["pct"]), sal_info["color"] as Color, "")

	(w["meta_lbl"] as Label).text = "🛡️ %s · ⚖️ %+.2f (%s)" % [lin_name, d.reputation, EvoRelations.reputation_word(d.reputation)]

	var union_lbl := w["union_lbl"] as Label
	if d.is_multi_hex():
		union_lbl.visible = true
		union_lbl.text = "🧱 " + EvoUiStyle.tr_text(
			lang,
			"%d distritos unidos (%s)" % [d.urban_hex_ids.size(), coords_str],
			"%d united districts (%s)" % [d.urban_hex_ids.size(), coords_str]
		)
	elif d.merged_count > 0:
		union_lbl.visible = true
		union_lbl.text = "🏛️ " + EvoI18n.t(lang, "inspector_merged_city", {"count": str(d.merged_count + 1)})
	else:
		union_lbl.visible = false

	# 2. Update Pooled Policy Bars (with Forecast Tooltips!)
	var eval_lbl := w["eval_lbl"] as Label
	eval_lbl.visible = is_pending
	if is_pending:
		eval_lbl.text = "⏳ " + EvoI18n.t(lang, "ui.evaluating")
	(w["dom_title"] as Label).text = EvoUiStyle.tr_text(lang, "🏠 Economía Interna:", "🏠 Domestic Focus:")
	(w["ext_title"] as Label).text = EvoUiStyle.tr_text(lang, "🌍 Política Exterior:", "🌍 Foreign Action:")
	_update_policy_bars(w["dom_bars"], state, lang, d.domestic_probabilities, d.domestic_forecasts, d.domestic_action)
	_update_policy_bars(w["ext_bars"], state, lang, d.action_probabilities, d.action_forecasts, str(d.chosen_action["key"]))

	# 3. Update "Why This Decision" Card (Ethos + Reason + Plan + Inbox)
	(w["why_title"] as Label).text = "💡 %s · %s" % [EvoI18n.t(lang, "ui.why_decision"), EvoI18n.t(lang, "ui.ethos")]
	var em := float(d.ethos.get("martial", 0.0))
	var ec := float(d.ethos.get("mercantile", 0.0))
	var eo := float(d.ethos.get("communal", 0.0))
	_update_ethos_widget(w["ethos_martial"], "⚔ %s %+.2f" % [EvoI18n.t(lang, "ui.ethos_martial").substr(0, 4), em], em)
	_update_ethos_widget(w["ethos_mercantile"], "⚖ %s %+.2f" % [EvoI18n.t(lang, "ui.ethos_mercantile").substr(0, 4), ec], ec)
	_update_ethos_widget(w["ethos_communal"], "🤝 %s %+.2f" % [EvoI18n.t(lang, "ui.ethos_communal").substr(0, 4), eo], eo)

	var why_reason := w["why_reason"] as Label
	if is_pending:
		why_reason.text = "⏳ " + EvoI18n.t(lang, "ui.deliberating") + "…"
	elif d.last_reason != "":
		why_reason.text = "💬 " + d.last_reason
	else:
		var chosen_key := str(d.chosen_action["key"])
		if chosen_key != "none" and d.action_forecasts.has(chosen_key):
			why_reason.text = "🎯 " + str(d.action_forecasts[chosen_key])
		elif d.domestic_forecasts.has(d.domestic_action):
			why_reason.text = "🏠 " + str(d.domestic_forecasts[d.domestic_action])
		else:
			why_reason.text = EvoUiStyle.tr_text(lang, "Evaluación inicial de hábitat.", "Initial habitat evaluation.")

	var why_plan := w["why_plan"] as Label
	why_plan.visible = d.current_plan != ""
	if why_plan.visible:
		why_plan.text = "🎯 %s: %s" % [EvoI18n.t(lang, "ui.current_plan"), d.current_plan]

	var inbox_title := w["inbox_title"] as Label
	var inbox_lbls: Array = w["inbox_lbls"]
	var has_inbox := not d.inbox.is_empty()
	inbox_title.visible = has_inbox
	if has_inbox:
		inbox_title.text = "📨 " + EvoI18n.t(lang, "ui.diplomatic_inbox") + ":"
	for i in range(inbox_lbls.size()):
		var il := inbox_lbls[i] as Label
		if i < d.inbox.size():
			var msg_d: Dictionary = d.inbox[i]
			il.visible = true
			il.text = "💬 %s: \"%s\"" % [str(msg_d.get("from_name", "")), str(msg_d.get("text", ""))]
		else:
			il.visible = false

	# 4. Update Pooled Clickable Relations Rows
	(w["rel_title"] as Label).text = EvoUiStyle.tr_text(lang, "🤝 Relaciones y Confianza:", "🤝 Relations & Trust:")
	var rel_lines := build_deme_relations_lines(state, lang, d)
	var rel_btns: Array = w["rel_btns"]
	for i in range(rel_btns.size()):
		var rb := rel_btns[i] as Button
		if i < rel_lines.size():
			var item: Dictionary = rel_lines[i]
			rb.visible = true
			rb.text = str(item["text"])
			rb.tooltip_text = str(item["tooltip"])
			var txt_col := EvoUiStyle.COLOR_RED_DANGER if bool(item["danger"]) else EvoUiStyle.COLOR_INK
			rb.add_theme_color_override("font_color", txt_col)
			rb.set_meta("_rel_from_hex", d.hex_id)
			rb.set_meta("_rel_to_hex", str(item["hex_id"]))
			rb.set_meta("_rel_deme_id", str(item["deme_id"]))
			rb.set_meta("_rel_type", str(item["event_type"]))
			rb.set_meta("_rel_last_ev", str(item["last_event"]))
		else:
			rb.visible = false

	# 5. Update Newest-First Social Memory Card
	var mem_parts: Array[String] = []
	if d.last_outcome != "":
		mem_parts.append("📜 " + d.last_outcome)
	if not d.social_memory.is_empty():
		var top_mem := d.social_memory.slice(0, mini(6, d.social_memory.size()))
		for m_line in top_mem:
			mem_parts.append("• " + m_line)
	elif not d.memory.is_empty():
		var recent := d.memory.slice(0, mini(4, d.memory.size()))
		for m_line in recent:
			mem_parts.append("• " + m_line)
	(w["mem_lbl"] as Label).text = "\n".join(mem_parts) if not mem_parts.is_empty() else EvoUiStyle.tr_text(lang, "Sin memoria social reciente.", "No recent social memory.")


static func _update_bar_widget(w_bar: Dictionary, label_s: String, val_s: String, pct: float, col: Color, tip: String) -> void:
	(w_bar["box"] as VBoxContainer).tooltip_text = tip
	(w_bar["label"] as Label).text = label_s
	(w_bar["value"] as Label).text = val_s
	var bar := w_bar["bar"] as ProgressBar
	bar.value = pct
	EvoUiStyle.style_progress_bar(bar, col)


static func _update_ethos_widget(ew: Dictionary, label_s: String, axis_val: float) -> void:
	(ew["label"] as Label).text = label_s
	(ew["bar"] as ProgressBar).value = clampf((axis_val + 1.0) * 50.0, 2.0, 100.0)


static func _update_policy_bars(
	pool: Array,
	state: EvoTypes.WorldState,
	lang: String,
	probs: Dictionary,
	forecasts: Dictionary,
	selected_key: String
) -> void:
	var prob_keys := probs.keys()
	prob_keys.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ka := str(a)
		var kb := str(b)
		if ka == selected_key and kb != selected_key:
			return true
		if kb == selected_key and ka != selected_key:
			return false
		return float(probs[a]) > float(probs[b])
	)
	for i in range(pool.size()):
		var w_bar: Dictionary = pool[i]
		var box := w_bar["box"] as VBoxContainer
		if i >= prob_keys.size():
			box.visible = false
			continue
		box.visible = true
		var act_key := str(prob_keys[i])
		var prob := float(probs[act_key])
		var parsed := EvoActionMenu.parse_key(act_key)
		var act_type := str(parsed["type"])
		var act_target := str(parsed["target"])
		var act_lbl_str := act_type
		if state.decisions_catalog.has(act_type):
			act_lbl_str = EvoI18n.decision_name(lang, state.decisions_catalog[act_type])
		if act_target != "":
			if state.demes.has(act_target):
				act_lbl_str += " → " + EvoHudInspectorFormatters.format_short_deme_label(state.demes[act_target])
			else:
				act_lbl_str += " → (%s)" % act_target
		var is_chosen := (act_key == selected_key)
		if is_chosen:
			act_lbl_str = "★ " + act_lbl_str
		var tip := str(forecasts[act_key]) if forecasts.has(act_key) else act_lbl_str
		_update_bar_widget(
			w_bar,
			act_lbl_str,
			"%d%%" % int(round(prob * 100.0)),
			prob * 100.0,
			EvoUiStyle.COLOR_GOLD_BEVEL if is_chosen else EvoUiStyle.COLOR_SEPIA,
			tip
		)


static func rebuild_hex_sheet(hud: Control) -> void:
	if hud._hex_sheet_vbox == null:
		return
	for child in hud._hex_sheet_vbox.get_children():
		child.queue_free()

	if hud._world_state == null or not hud._world_state.cells.has(hud._selected_hex_id):
		return

	var cell: EvoTypes.HexCell = hud._world_state.cells[hud._selected_hex_id]
	if hud._selected_deme_id == "" or not hud._world_state.demes.has(hud._selected_deme_id):
		hud._inspector_header_swatch.color = EvoUiStyle.get_biome_color(cell.biome)
		hud._inspector_model_badge_lbl.text = EvoUiStyle.tr_text(hud._lang, "🌿 Parcela sin aldeas · 📍 (%s)" % hud._selected_hex_id, "🌿 Uninhabited parcel · 📍 (%s)" % hud._selected_hex_id)
		hud._inspector_header_hl_btn.visible = false
		hud._strategy_badge_panel.visible = false

	var bio_row := HBoxContainer.new()
	bio_row.add_theme_constant_override("separation", 8)
	hud._hex_sheet_vbox.add_child(bio_row)

	var bio_icon := TextureRect.new()
	bio_icon.custom_minimum_size = Vector2(24, 24)
	bio_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bio_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bio_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bio_icon.texture = EvoUiStyle.get_pixel_icon(cell.biome)
	bio_row.add_child(bio_icon)

	var title := Label.new()
	title.text = "%s (%d, %d)" % [EvoUiStyle.get_biome_label(cell.biome, hud._lang), cell.q, cell.r]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	bio_row.add_child(title)

	EvoHudInspectorFormatters.populate_hex_metrics(hud, cell)


static func format_active_pacts_summary(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> String:
	return EvoHudInspectorFormatters.format_active_pacts_summary(world_state, lang, d)


static func build_deme_relations_lines(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> Array[Dictionary]:
	return EvoHudInspectorFormatters.build_deme_relations_lines(world_state, lang, d)
