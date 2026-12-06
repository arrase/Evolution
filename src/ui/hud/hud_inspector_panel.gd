class_name EvoHudInspectorPanel
extends PanelContainer

signal deme_selected(deme_id: String, hex_id: String)
signal hex_jump_requested(hex_id: String, deme_id: String)
signal lineage_highlight_requested(lineage_id: String)
signal open_forge_requested(deme_id: String)
signal relation_hovered(from_hex: String, to_hex: String, event_type: String)
signal relation_unhovered()
signal relation_clicked(from_hex: String, to_hex: String, event_type: String, reason: String)

const TAB_IDS: Array[String] = ["overview", "relations", "economy", "mind"]
const CRISIS_POOL_SIZE: int = 5

var _built: bool = false
var _lang: String = "es"
var _active_tab: String = "overview"
var _collapsed: bool = false
var _was_uninhabited: bool = false
var _suppress_selector_signal: bool = false

var _world_state: EvoTypes.WorldState = null
var _selected_deme_id: String = ""
var _selected_hex_id: String = ""
var _highlighted_lineage_id: String = ""
var _last_selector_ids: Array[String] = []
var _last_styled_tab: String = ""
var _last_styled_lang: String = ""
var _last_strategy_col_hex: String = ""

# Header widgets
var _accent_bar: ColorRect
var _prev_btn: Button
var _deme_selector: OptionButton
var _next_btn: Button
var _collapsed_title_lbl: Label
var _collapse_btn: Button
var _header_meta_row: HBoxContainer
var _tier_pill: EvoUiWidgets.StatusPill
var _coords_lbl: Label
var _highlight_btn: Button
var _strategy_panel: PanelContainer
var _strategy_label: Label
var _crisis_flow: HFlowContainer
var _crisis_pills: Array[EvoUiWidgets.StatusPill] = []

# Body & 4 Modular Tab Controls
var _body_vbox: VBoxContainer
var _tab_buttons: Dictionary = {} # tab_id -> Button
var _scroll: ScrollContainer
var _empty_state_lbl: Label
var _overview_tab: EvoInspectorOverviewTab
var _relations_tab: EvoInspectorRelationsTab
var _economy_tab: EvoInspectorEconomyTab
var _mind_tab: EvoInspectorMindTab

# Typed accessors into child tab Controls (preserves external & test contracts)
var _union_v_lbl: Label:
	get: return _overview_tab.union_v_lbl
var _posture_pill: EvoUiWidgets.StatusPill:
	get: return _overview_tab.posture_pill
var _alerts_card: PanelContainer:
	get: return _relations_tab.alerts_card
var _sheet_relations: VBoxContainer:
	get: return _relations_tab
var _neighbor_cards: Array[Dictionary]:
	get: return _relations_tab.neighbor_cards
var _rural_card: PanelContainer:
	get: return _economy_tab.rural_card
var _rural_quota_pill: EvoUiWidgets.StatusPill:
	get: return _economy_tab.rural_quota_pill
var _rural_chips: Array[Button]:
	get: return _economy_tab.rural_chips
var _ethos_martial: EvoUiWidgets.BipolarBar:
	get: return _mind_tab.ethos_martial
var _ethos_mercantile: EvoUiWidgets.BipolarBar:
	get: return _mind_tab.ethos_mercantile
var _ethos_communal: EvoUiWidgets.BipolarBar:
	get: return _mind_tab.ethos_communal
var _delib_reason_lbl: Label:
	get: return _mind_tab.delib_reason_lbl
var _delib_plan_v_lbl: Label:
	get: return _mind_tab.delib_plan_v_lbl


func _ready() -> void:
	if not _built:
		setup(_lang)


func setup(lang: String = "es") -> void:
	_lang = lang
	if _built:
		set_language(lang)
		return
	_built = true
	theme = EvoUiStyle.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_layout_geometry()

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)

	_build_header(outer)

	_body_vbox = VBoxContainer.new()
	_body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_vbox.add_theme_constant_override("separation", 8)
	outer.add_child(_body_vbox)

	_build_tab_bar(_body_vbox)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_vbox.add_child(_scroll)

	var sheets_root := VBoxContainer.new()
	sheets_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheets_root.add_theme_constant_override("separation", 8)
	_scroll.add_child(sheets_root)

	_empty_state_lbl = Label.new()
	_empty_state_lbl.visible = false
	_empty_state_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_empty_state_lbl, "secondary")
	sheets_root.add_child(_empty_state_lbl)

	_overview_tab = EvoInspectorOverviewTab.new()
	_overview_tab.setup()
	_overview_tab.tab_jump_requested.connect(set_tab)
	sheets_root.add_child(_overview_tab)

	_relations_tab = EvoInspectorRelationsTab.new()
	_relations_tab.setup()
	_relations_tab.relation_hovered.connect(relation_hovered.emit)
	_relations_tab.relation_unhovered.connect(relation_unhovered.emit)
	_relations_tab.relation_clicked.connect(relation_clicked.emit)
	sheets_root.add_child(_relations_tab)

	_economy_tab = EvoInspectorEconomyTab.new()
	_economy_tab.setup()
	_economy_tab.hex_jump_requested.connect(hex_jump_requested.emit)
	_economy_tab.open_forge_requested.connect(func() -> void: open_forge_requested.emit(_selected_deme_id))
	sheets_root.add_child(_economy_tab)

	_mind_tab = EvoInspectorMindTab.new()
	_mind_tab.setup()
	sheets_root.add_child(_mind_tab)

	_apply_tab_visibility()
	_update_localized_chrome()


func set_language(lang: String) -> void:
	_lang = lang
	if not _built:
		return
	_update_localized_chrome()
	if _world_state != null:
		refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)


func set_tab(tab_id: String) -> void:
	if tab_id not in TAB_IDS:
		return
	_active_tab = tab_id
	if _built:
		_apply_tab_visibility()
		_scroll.scroll_vertical = 0
		if _world_state != null:
			_refresh_active_sheet()


func set_collapsed(collapsed: bool) -> void:
	if _collapsed == collapsed and _built:
		return
	_collapsed = collapsed
	if not _built:
		return
	_apply_layout_geometry()
	_body_vbox.visible = not _collapsed
	_prev_btn.visible = not _collapsed
	_deme_selector.visible = not _collapsed
	_next_btn.visible = not _collapsed
	_collapsed_title_lbl.visible = _collapsed
	EvoUiWidgets.set_icon_button_variant(_collapse_btn, "ghost", "expand" if _collapsed else "collapse")
	var has_deme := _world_state != null and _selected_deme_id != "" and _world_state.demes.has(_selected_deme_id)
	var has_cell := _world_state != null and _selected_hex_id != "" and _world_state.cells.has(_selected_hex_id)
	_refresh_header(has_deme, has_cell)
	if not _collapsed and _world_state != null:
		_refresh_active_sheet()


func is_collapsed() -> bool:
	return _collapsed


func get_deme_selector() -> OptionButton:
	return _deme_selector


func get_strategy_label() -> Label:
	return _strategy_label


func refresh(
	state: EvoTypes.WorldState,
	selected_deme_id: String,
	selected_hex_id: String,
	highlighted_lineage_id: String,
	lang: String
) -> void:
	if not _built:
		setup(lang)
	_world_state = state
	_selected_deme_id = selected_deme_id
	_selected_hex_id = selected_hex_id
	_highlighted_lineage_id = highlighted_lineage_id
	if _lang != lang:
		_lang = lang
		_update_localized_chrome()

	_sync_villages_selector()

	var has_deme := _world_state != null and _selected_deme_id != "" and _world_state.demes.has(_selected_deme_id)
	var has_cell := _world_state != null and _selected_hex_id != "" and _world_state.cells.has(_selected_hex_id)

	if not has_deme and has_cell:
		_was_uninhabited = true
		if _active_tab != "economy":
			_active_tab = "economy"
			_apply_tab_visibility()
	elif has_deme and _was_uninhabited:
		_was_uninhabited = false
		if _active_tab == "economy":
			_active_tab = "overview"
			_apply_tab_visibility()

	_refresh_header(has_deme, has_cell)
	if not _collapsed:
		_refresh_active_sheet()


static func format_active_pacts_summary(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> String:
	return EvoHudInspectorFormatters.format_active_pacts_summary(world_state, lang, d)


static func build_deme_relations_lines(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> Array[Dictionary]:
	return EvoHudInspectorFormatters.build_deme_relations_lines(world_state, lang, d)


# ==============================================================================
# Layout & Header Builders
# ==============================================================================

func _apply_layout_geometry() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	if _collapsed:
		anchor_bottom = 0.0
		offset_left = -244
		offset_right = -12
		offset_top = 64
		offset_bottom = 108
		add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(8, 6, EvoUiStyle.RADIUS_LG))
	else:
		anchor_bottom = 1.0
		offset_left = -348
		offset_right = -12
		offset_top = 64
		offset_bottom = -66
		add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(10, 8, EvoUiStyle.RADIUS_LG))


func _build_header(parent: VBoxContainer) -> void:
	var shell := HBoxContainer.new()
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_constant_override("separation", 8)
	parent.add_child(shell)

	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(4, 24)
	_accent_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_accent_bar.color = EvoUiStyle.ACCENT_BRASS
	shell.add_child(_accent_bar)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	shell.add_child(col)

	var nav_row := HBoxContainer.new()
	nav_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_row.add_theme_constant_override("separation", 4)
	col.add_child(nav_row)

	_prev_btn = Button.new()
	_prev_btn.text = "◀"
	_prev_btn.custom_minimum_size = Vector2(26, 28)
	EvoUiStyle.style_button(_prev_btn, "secondary")
	_prev_btn.pressed.connect(_on_cycle_deme.bind(-1))
	nav_row.add_child(_prev_btn)

	_deme_selector = OptionButton.new()
	_deme_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deme_selector.custom_minimum_size = Vector2(0, 28)
	_deme_selector.fit_to_longest_item = false
	_deme_selector.clip_text = true
	_deme_selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_deme_selector.item_selected.connect(_on_deme_selector_item_selected)
	nav_row.add_child(_deme_selector)

	_next_btn = Button.new()
	_next_btn.text = "▶"
	_next_btn.custom_minimum_size = Vector2(26, 28)
	EvoUiStyle.style_button(_next_btn, "secondary")
	_next_btn.pressed.connect(_on_cycle_deme.bind(1))
	nav_row.add_child(_next_btn)

	_collapsed_title_lbl = Label.new()
	_collapsed_title_lbl.visible = false
	_collapsed_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collapsed_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_collapsed_title_lbl.clip_text = true
	_collapsed_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(_collapsed_title_lbl, "body")
	nav_row.add_child(_collapsed_title_lbl)

	_collapse_btn = EvoUiWidgets.make_icon_button("collapse", "", "ghost", 14.0, Vector2(28, 28))
	_collapse_btn.pressed.connect(func() -> void: set_collapsed(not _collapsed))
	nav_row.add_child(_collapse_btn)

	_header_meta_row = HBoxContainer.new()
	_header_meta_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_meta_row.add_theme_constant_override("separation", 6)
	col.add_child(_header_meta_row)

	_tier_pill = EvoUiWidgets.StatusPill.new()
	_header_meta_row.add_child(_tier_pill)

	_coords_lbl = Label.new()
	_coords_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coords_lbl.clip_text = true
	_coords_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(_coords_lbl, "mono")
	_coords_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	_header_meta_row.add_child(_coords_lbl)

	_highlight_btn = Button.new()
	_highlight_btn.custom_minimum_size = Vector2(0, 24)
	EvoUiStyle.style_button(_highlight_btn, "ghost")
	_highlight_btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_highlight_btn.pressed.connect(_on_highlight_pressed)
	_header_meta_row.add_child(_highlight_btn)

	_strategy_panel = PanelContainer.new()
	_strategy_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strategy_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(EvoUiStyle.ACCENT_BRASS, 0.55, 10, 4))
	col.add_child(_strategy_panel)

	_strategy_label = Label.new()
	_strategy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_strategy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_strategy_label.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_strategy_label.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	_strategy_panel.add_child(_strategy_label)

	_crisis_flow = HFlowContainer.new()
	_crisis_flow.visible = false
	_crisis_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crisis_flow.add_theme_constant_override("h_separation", 5)
	_crisis_flow.add_theme_constant_override("v_separation", 4)
	col.add_child(_crisis_flow)

	for _i in range(CRISIS_POOL_SIZE):
		var pill := EvoUiWidgets.StatusPill.new()
		pill.visible = false
		_crisis_flow.add_child(pill)
		_crisis_pills.append(pill)


func _build_tab_bar(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	for tab_id in TAB_IDS:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 28)
		btn.pressed.connect(set_tab.bind(tab_id))
		row.add_child(btn)
		_tab_buttons[tab_id] = btn


# ==============================================================================
# Refresh Pipeline
# ==============================================================================

func _apply_tab_visibility() -> void:
	_overview_tab.visible = (_active_tab == "overview")
	_relations_tab.visible = (_active_tab == "relations")
	_economy_tab.visible = (_active_tab == "economy")
	_mind_tab.visible = (_active_tab == "mind")
	if _last_styled_tab == _active_tab and _last_styled_lang == _lang:
		return
	_last_styled_tab = _active_tab
	_last_styled_lang = _lang
	for tab_id in TAB_IDS:
		EvoUiWidgets.style_tab_pill(_tab_buttons[tab_id] as Button, tab_id == _active_tab, 5, 4)


func _update_localized_chrome() -> void:
	for tab_id in TAB_IDS:
		(_tab_buttons[tab_id] as Button).text = EvoI18n.t(_lang, "insp.tab." + tab_id)
	_collapse_btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Plegar / expandir inspector", "Collapse / expand inspector")
	_overview_tab.update_chrome(_lang)
	_relations_tab.update_chrome(_lang)
	_economy_tab.update_chrome(_lang)
	_mind_tab.update_chrome(_lang)
	_apply_tab_visibility()


func _sync_villages_selector() -> void:
	if _world_state == null or _world_state.demes.is_empty():
		_suppress_selector_signal = true
		if not _last_selector_ids.is_empty() or _deme_selector.item_count == 0:
			_deme_selector.clear()
			_deme_selector.add_item(EvoI18n.t(_lang, "panel.no_populations"), 0)
			_deme_selector.set_item_metadata(0, "")
			_last_selector_ids.clear()
		else:
			var no_pop := EvoI18n.t(_lang, "panel.no_populations")
			if _deme_selector.get_item_text(0) != no_pop:
				_deme_selector.set_item_text(0, no_pop)
		_deme_selector.disabled = true
		_prev_btn.disabled = true
		_next_btn.disabled = true
		_suppress_selector_signal = false
		return

	var deme_list: Array[EvoTypes.Deme] = []
	for d_id in _world_state.demes.keys():
		deme_list.append(_world_state.demes[d_id])
	deme_list.sort_custom(func(a: EvoTypes.Deme, b: EvoTypes.Deme) -> bool:
		if a.population != b.population:
			return a.population > b.population
		return a.id < b.id
	)

	var next_ids: Array[String] = []
	for d in deme_list:
		next_ids.append(d.id)

	var pop_unit := "pop." if _lang == "en" else "hab."
	var selected_idx := -1
	_suppress_selector_signal = true
	_deme_selector.disabled = false
	var can_cycle := deme_list.size() > 1
	_prev_btn.disabled = not can_cycle
	_next_btn.disabled = not can_cycle

	if next_ids != _last_selector_ids or _deme_selector.item_count != deme_list.size():
		_last_selector_ids = next_ids
		_deme_selector.clear()
		for i in range(deme_list.size()):
			var d := deme_list[i]
			var icon := EvoHudInspectorFormatters.resolve_deme_strategy_icon(_world_state, d)
			var lbl := "%s %s · %d %s" % [icon, EvoHudInspectorFormatters.clean_deme_name(d), d.population, pop_unit]
			_deme_selector.add_item(lbl, i)
			_deme_selector.set_item_metadata(i, d.id)
			if d.id == _selected_deme_id:
				selected_idx = i
	else:
		# Update labels in place so an open OptionButton popup stays open during live ticks
		for i in range(deme_list.size()):
			var d := deme_list[i]
			var icon := EvoHudInspectorFormatters.resolve_deme_strategy_icon(_world_state, d)
			var lbl := "%s %s · %d %s" % [icon, EvoHudInspectorFormatters.clean_deme_name(d), d.population, pop_unit]
			if _deme_selector.get_item_text(i) != lbl:
				_deme_selector.set_item_text(i, lbl)
			if d.id == _selected_deme_id:
				selected_idx = i

	if selected_idx >= 0 and _deme_selector.selected != selected_idx:
		_deme_selector.select(selected_idx)
	_suppress_selector_signal = false


func _refresh_header(has_deme: bool, has_cell: bool) -> void:
	if has_deme:
		var d: EvoTypes.Deme = _world_state.demes[_selected_deme_id]
		_accent_bar.color = Color.from_string(d.color, EvoUiStyle.ACCENT_BRASS)

		var coords_str := ") · (".join(d.urban_hex_ids) if d.is_multi_hex() else d.hex_id
		var col_title := "%s (%s)" % [EvoHudInspectorFormatters.clean_deme_name(d), d.hex_id]
		if _collapsed_title_lbl.text != col_title:
			_collapsed_title_lbl.text = col_title

		var tier_full := EvoUiStyle.get_village_tier_label(d.population, _lang, d.merged_count, d.defense_tier, d.is_multi_hex())
		_tier_pill.set_status(d.get_village_roman(), EvoUiStyle.ACCENT_BRASS, "", false)
		_tier_pill.tooltip_text = tier_full

		var next_coords := "(%s)" % coords_str
		if _coords_lbl.text != next_coords:
			_coords_lbl.text = next_coords
		var is_hl := _highlighted_lineage_id != "" and _highlighted_lineage_id == d.lineage_id
		var hl_txt := EvoI18n.t(_lang, "panel.clear_highlight") if is_hl else EvoI18n.t(_lang, "panel.highlight_lineage")
		if _highlight_btn.text != hl_txt:
			_highlight_btn.text = hl_txt
			EvoUiStyle.style_button(_highlight_btn, "active" if is_hl else "ghost")
			_highlight_btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)

		var strat_info := EvoHudInspectorFormatters.resolve_deme_strategy_info(_world_state, d, _lang)
		var strat_col: Color = strat_info["color"]
		var strat_col_hex := strat_col.to_html()
		if _last_strategy_col_hex != strat_col_hex:
			_last_strategy_col_hex = strat_col_hex
			_strategy_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(strat_col, 0.65, 10, 4))
			_strategy_label.add_theme_color_override("font_color", strat_col.lightened(0.32))
		var strat_txt := "%s %s: %s" % [str(strat_info["icon"]), EvoI18n.t(_lang, "insp_strategy"), str(strat_info["name"])]
		if _strategy_label.text != strat_txt:
			_strategy_label.text = strat_txt

		_refresh_crisis_chips(d)

		_header_meta_row.visible = not _collapsed
		_strategy_panel.visible = not _collapsed
		_crisis_flow.visible = not _collapsed and _has_visible_crisis_pills()
	elif has_cell:
		var cell: EvoTypes.HexCell = _world_state.cells[_selected_hex_id]
		_accent_bar.color = EvoUiStyle.get_biome_color(cell.biome)
		_collapsed_title_lbl.text = "%s (%d, %d)" % [EvoUiStyle.get_biome_label(cell.biome, _lang), cell.q, cell.r]
		_strategy_label.text = ""
		_clear_crisis_chips()
		_header_meta_row.visible = false
		_strategy_panel.visible = false
		_crisis_flow.visible = false
	else:
		_accent_bar.color = EvoUiStyle.TEXT_MUTED
		_collapsed_title_lbl.text = EvoI18n.t(_lang, "panel.uninhabited")
		_strategy_label.text = ""
		_clear_crisis_chips()
		_header_meta_row.visible = false
		_strategy_panel.visible = false
		_crisis_flow.visible = false


func _refresh_crisis_chips(d: EvoTypes.Deme) -> void:
	var chips: Array[Dictionary] = []
	if d.under_siege_turns > 0:
		var att_nm := EvoHudInspectorFormatters.clean_deme_name(_world_state.demes[d.besieged_by_id]) if _world_state.demes.has(d.besieged_by_id) else d.besieged_by_id
		chips.append({
			"text": "%s (%dt)" % [EvoI18n.t(_lang, "badge.under_siege").to_upper(), d.under_siege_turns],
			"color": EvoUiStyle.STATUS_DANGER,
			"tip": EvoUiStyle.tr_text(_lang, "Asediados por %s" % att_nm, "Besieged by %s" % att_nm)
		})
	if d.infection_turns > 0:
		chips.append({
			"text": "%s (%dt)" % [EvoI18n.t(_lang, "badge.epidemic").to_upper(), d.infection_turns],
			"color": EvoUiStyle.get_interaction_color("epidemic"),
			"tip": "%s: %d%%" % [EvoI18n.t(_lang, "ui.salubrity"), int(round(d.salubrity * 100.0))]
		})
	if d.get_vital_status() == "starving":
		chips.append({
			"text": EvoI18n.t(_lang, "badge.starving").to_upper(),
			"color": EvoUiStyle.STATUS_DANGER,
			"tip": "%s: %.0f (%+.0f)" % [EvoI18n.t(_lang, "panel.reserves"), d.energy_reserves, d.last_energy_delta]
		})
	if EvoHudInspectorFormatters.has_pending_proposal(_world_state, d):
		chips.append({
			"text": EvoI18n.t(_lang, "badge.pending_offer").to_upper(),
			"color": EvoUiStyle.ACCENT_GOLD_BRIGHT,
			"tip": EvoI18n.t(_lang, "ui.pending_proposals")
		})
	if not d.casus_belli.is_empty():
		var max_cb := 0
		for v in d.casus_belli.values():
			max_cb = maxi(max_cb, int(v))
		if max_cb > 0:
			chips.append({
				"text": "%s (%dt)" % [EvoI18n.t(_lang, "badge.casus_belli").to_upper(), max_cb],
				"color": EvoUiStyle.get_interaction_color("betrayal"),
				"tip": EvoI18n.t(_lang, "badge.casus_belli")
			})

	for i in range(CRISIS_POOL_SIZE):
		var pill := _crisis_pills[i]
		if i < chips.size():
			var c := chips[i]
			pill.visible = true
			pill.set_status(str(c["text"]), c["color"] as Color, "", true)
			pill.tooltip_text = str(c["tip"])
		else:
			pill.visible = false


func _clear_crisis_chips() -> void:
	for pill in _crisis_pills:
		pill.visible = false


func _has_visible_crisis_pills() -> bool:
	for pill in _crisis_pills:
		if pill.visible:
			return true
	return false


func _refresh_active_sheet() -> void:
	var has_deme := _world_state != null and _selected_deme_id != "" and _world_state.demes.has(_selected_deme_id)
	var has_cell := _world_state != null and _selected_hex_id != "" and _world_state.cells.has(_selected_hex_id)

	if not has_deme and _active_tab != "economy":
		_empty_state_lbl.visible = true
		_empty_state_lbl.text = EvoUiStyle.tr_text(_lang, "Selecciona un asentamiento en el mapa o en el selector superior.", "Select a settlement on the map or in the selector above.")
		_overview_tab.visible = false
		_relations_tab.visible = false
		_economy_tab.visible = false
		_mind_tab.visible = false
		return

	_empty_state_lbl.visible = false
	_apply_tab_visibility()

	match _active_tab:
		"overview":
			_overview_tab.refresh(_world_state, _world_state.demes[_selected_deme_id], _lang)
		"relations":
			_relations_tab.refresh(_world_state, _world_state.demes[_selected_deme_id], _lang)
		"economy":
			_economy_tab.refresh(_world_state, has_deme, _selected_deme_id, has_cell, _selected_hex_id, _lang)
		"mind":
			_mind_tab.refresh(_world_state, _world_state.demes[_selected_deme_id], _lang)


func _on_deme_selector_item_selected(index: int) -> void:
	if _suppress_selector_signal or index < 0 or index >= _deme_selector.item_count:
		return
	var deme_id := str(_deme_selector.get_item_metadata(index))
	if deme_id != "" and _world_state != null and _world_state.demes.has(deme_id):
		var d: EvoTypes.Deme = _world_state.demes[deme_id]
		deme_selected.emit(d.id, d.hex_id)


func _on_cycle_deme(step: int) -> void:
	if _deme_selector.item_count <= 1:
		return
	var cur := maxi(0, _deme_selector.selected)
	var next_idx := posmod(cur + step, _deme_selector.item_count)
	_deme_selector.select(next_idx)
	_on_deme_selector_item_selected(next_idx)


func _on_highlight_pressed() -> void:
	if _world_state == null or not _world_state.demes.has(_selected_deme_id):
		return
	var d: EvoTypes.Deme = _world_state.demes[_selected_deme_id]
	lineage_highlight_requested.emit("" if _highlighted_lineage_id == d.lineage_id else d.lineage_id)
