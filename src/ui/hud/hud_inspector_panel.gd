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
const ALERT_POOL_SIZE: int = 6
const INBOX_POOL_SIZE: int = 4
const NEIGHBOR_POOL_SIZE: int = 10
const NEIGHBOR_PILL_POOL_SIZE: int = 7
const MEMORY_POOL_SIZE: int = 8
const RURAL_CHIP_POOL_SIZE: int = 6
const TRAIT_POOL_SIZE: int = 16
const DOM_POLICY_POOL_SIZE: int = 4
const EXT_POLICY_POOL_SIZE: int = 4
const POSTURE_POLICY_POOL_SIZE: int = 3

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
var _last_villages_sig: String = ""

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

# Body & Navigation
var _body_vbox: VBoxContainer
var _tab_buttons: Dictionary = {} # tab_id -> Button
var _scroll: ScrollContainer
var _empty_state_lbl: Label
var _sheet_overview: VBoxContainer
var _sheet_relations: VBoxContainer
var _sheet_economy: VBoxContainer
var _sheet_mind: VBoxContainer

# Tab 1: Overview
var _kpi_pop: EvoUiWidgets.KpiCard
var _kpi_res: EvoUiWidgets.KpiCard
var _kpi_food: EvoUiWidgets.KpiCard
var _kpi_sal: EvoUiWidgets.KpiCard
var _fort_hdr_lbl: Label
var _wall_k_lbl: Label
var _wall_pill: EvoUiWidgets.StatusPill
var _posture_k_lbl: Label
var _posture_pill: EvoUiWidgets.StatusPill
var _union_row: HBoxContainer
var _union_k_lbl: Label
var _union_v_lbl: Label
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

# Tab 2: Relations
var _alerts_card: PanelContainer
var _alerts_hdr_lbl: Label
var _alert_rows: Array[Dictionary] = []
var _comms_card: PanelContainer
var _comms_hdr_lbl: Label
var _inbox_rows: Array[Dictionary] = []
var _sent_envoy_box: VBoxContainer
var _sent_envoy_pill: EvoUiWidgets.StatusPill
var _sent_envoy_lbl: Label
var _neighbors_hdr_lbl: Label
var _neighbors_empty_lbl: Label
var _neighbor_cards: Array[Dictionary] = []
var _memory_hdr_lbl: Label
var _memory_empty_lbl: Label
var _memory_rows: Array[Dictionary] = []

# Tab 3: Economy & Ecology
var _habitat_card: PanelContainer
var _habitat_hdr_lbl: Label
var _biome_pill: EvoUiWidgets.StatusPill
var _hab_coords_lbl: Label
var _temp_k_lbl: Label
var _temp_v_lbl: Label
var _hum_k_lbl: Label
var _hum_v_lbl: Label
var _alt_k_lbl: Label
var _alt_v_lbl: Label
var _biomass_bar: Dictionary = {}
var _eco_health_bar: Dictionary = {}
var _land_use_row: HBoxContainer
var _land_use_k_lbl: Label
var _land_use_v_lbl: Label
var _ruins_pill: EvoUiWidgets.StatusPill
var _rural_card: PanelContainer
var _rural_hdr_lbl: Label
var _rural_quota_pill: EvoUiWidgets.StatusPill
var _rural_yield_lbl: Label
var _rural_chips: Array[Button] = []
var _rural_empty_lbl: Label
var _evo_card: PanelContainer
var _evo_hdr_lbl: Label
var _baldwin_bar: Dictionary = {}
var _innov_bar: Dictionary = {}
var _isol_bar: Dictionary = {}
var _traits_hdr_lbl: Label
var _traits_empty_lbl: Label
var _trait_badges: Array[Dictionary] = []
var _open_forge_btn: Button

# Tab 4: Mind & Agency
var _mind_model_hdr_lbl: Label
var _mind_model_lbl: Label
var _mind_delib_pill: EvoUiWidgets.StatusPill
var _mind_conf_bar: Dictionary = {}
var _ethos_hdr_lbl: Label
var _ethos_martial: EvoUiWidgets.BipolarBar
var _ethos_mercantile: EvoUiWidgets.BipolarBar
var _ethos_communal: EvoUiWidgets.BipolarBar
var _delib_hdr_lbl: Label
var _delib_reason_lbl: Label
var _delib_plan_k_lbl: Label
var _delib_plan_v_lbl: Label
var _delib_outcome_k_lbl: Label
var _delib_outcome_v_lbl: Label
var _policy_dom_hdr_lbl: Label
var _policy_dom_bars: Array[Dictionary] = []
var _policy_ext_hdr_lbl: Label
var _policy_ext_bars: Array[Dictionary] = []
var _policy_pos_hdr_lbl: Label
var _policy_pos_bars: Array[Dictionary] = []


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

	_sheet_overview = _make_sheet_vbox(sheets_root)
	_sheet_relations = _make_sheet_vbox(sheets_root)
	_sheet_economy = _make_sheet_vbox(sheets_root)
	_sheet_mind = _make_sheet_vbox(sheets_root)

	_build_overview_sheet()
	_build_relations_sheet()
	_build_economy_sheet()
	_build_mind_sheet()

	_apply_tab_visibility()
	_update_localized_chrome()


func set_language(lang: String) -> void:
	_lang = lang
	if not _built:
		return
	_last_villages_sig = ""
	_update_localized_chrome()
	if _world_state != null:
		refresh(_world_state, _selected_deme_id, _selected_hex_id, _highlighted_lineage_id, _lang)


func set_tab(tab_id: String) -> void:
	if tab_id not in TAB_IDS:
		return
	_active_tab = tab_id
	if _built:
		_apply_tab_visibility()
		if _scroll != null:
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
	_header_meta_row.visible = not _collapsed and _selected_deme_id != ""
	_strategy_panel.visible = not _collapsed and _selected_deme_id != ""
	_crisis_flow.visible = not _collapsed and _has_visible_crisis_pills()
	EvoUiWidgets.set_icon_button_variant(_collapse_btn, "ghost", "expand" if _collapsed else "collapse")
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
		_last_villages_sig = ""
		_update_localized_chrome()

	_rebuild_villages_selector()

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
# Layout & Builders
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


func _make_sheet_vbox(parent: VBoxContainer) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.visible = false
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	parent.add_child(vb)
	return vb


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

	# Row 1: Settlement selector & collapse control (also serves as 44px collapsed pill)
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
	EvoUiStyle.style_option_button(_deme_selector)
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

	# Row 2: Roman Tier badge, mono coords, Lineage Highlight toggle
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

	# Row 3: Strategy Pill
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

	# Row 4: Dynamic Crisis Alert Chips (pooled, hidden when none active)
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


func _build_overview_sheet() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_sheet_overview.add_child(grid)

	_kpi_pop = EvoUiWidgets.KpiCard.new()
	_kpi_res = EvoUiWidgets.KpiCard.new()
	_kpi_food = EvoUiWidgets.KpiCard.new()
	_kpi_sal = EvoUiWidgets.KpiCard.new()
	grid.add_child(_kpi_pop)
	grid.add_child(_kpi_res)
	grid.add_child(_kpi_food)
	grid.add_child(_kpi_sal)

	# Fortification & Standing Card
	var fort_card := _make_card(_sheet_overview)
	var fort_vb := _make_card_vbox(fort_card, 6)
	_fort_hdr_lbl = _add_section_title(fort_vb)

	var wall_row := _make_kv_pill_row(fort_vb)
	_wall_k_lbl = wall_row["key"]
	_wall_pill = wall_row["pill"]

	var posture_row := _make_kv_pill_row(fort_vb)
	_posture_k_lbl = posture_row["key"]
	_posture_pill = posture_row["pill"]

	var rep_row := _make_kv_pill_row(fort_vb)
	_rep_k_lbl = rep_row["key"]
	_rep_pill = rep_row["pill"]

	var u_row := _make_kv_text_row(fort_vb)
	_union_row = u_row["row"]
	_union_k_lbl = u_row["key"]
	_union_v_lbl = u_row["val"]
	_union_row.visible = false

	var l_row := _make_kv_text_row(fort_vb)
	_lin_k_lbl = l_row["key"]
	_lin_v_lbl = l_row["val"]

	# Active Turn Summary Card
	var turn_card := _make_card(_sheet_overview, EvoUiStyle.ACCENT_BRASS)
	var turn_vb := _make_card_vbox(turn_card, 6)
	_turn_hdr_lbl = _add_section_title(turn_vb)

	var dom_row := _make_kv_text_row(turn_vb)
	_turn_dom_k_lbl = dom_row["key"]
	_turn_dom_v_lbl = dom_row["val"]

	var ext_row := _make_kv_text_row(turn_vb)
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
	_jump_relations_btn.pressed.connect(set_tab.bind("relations"))
	quick_row.add_child(_jump_relations_btn)

	_jump_mind_btn = Button.new()
	_jump_mind_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_button(_jump_mind_btn, "secondary")
	_jump_mind_btn.pressed.connect(set_tab.bind("mind"))
	quick_row.add_child(_jump_mind_btn)


func _build_relations_sheet() -> void:
	# 1. Pending Proposals & Casus Belli Alert Card
	_alerts_card = _make_card(_sheet_relations, EvoUiStyle.ACCENT_GOLD_BRIGHT)
	_alerts_card.visible = false
	var alerts_vb := _make_card_vbox(_alerts_card, 6)
	_alerts_hdr_lbl = _add_section_title(alerts_vb)

	for _i in range(ALERT_POOL_SIZE):
		var row_panel := PanelContainer.new()
		row_panel.visible = false
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		row_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(8, 5, EvoUiStyle.RADIUS_SM))
		alerts_vb.add_child(row_panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		row_panel.add_child(vb)

		var pill := EvoUiWidgets.StatusPill.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		vb.add_child(pill)

		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(lbl, "body")
		lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
		vb.add_child(lbl)

		_set_children_mouse_ignore(row_panel)
		var entry := {"panel": row_panel, "pill": pill, "label": lbl, "accent": Color.TRANSPARENT, "compact": true, "from_hex": "", "to_hex": "", "event_type": "", "reason": ""}
		row_panel.mouse_entered.connect(_on_card_hovered.bind(entry))
		row_panel.mouse_exited.connect(_on_card_unhovered.bind(entry))
		row_panel.gui_input.connect(_on_card_gui_input.bind(entry))
		_alert_rows.append(entry)

	# 2. Diplomatic Comms Card (Inbox + Sent Envoy)
	_comms_card = _make_card(_sheet_relations, EvoUiStyle.STATUS_INFO)
	_comms_card.visible = false
	var comms_vb := _make_card_vbox(_comms_card, 6)
	_comms_hdr_lbl = _add_section_title(comms_vb)

	for _i in range(INBOX_POOL_SIZE):
		var msg_vb := VBoxContainer.new()
		msg_vb.visible = false
		msg_vb.add_theme_constant_override("separation", 2)
		comms_vb.add_child(msg_vb)

		var top_hb := HBoxContainer.new()
		top_hb.add_theme_constant_override("separation", 6)
		msg_vb.add_child(top_hb)

		var from_lbl := Label.new()
		from_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		from_lbl.clip_text = true
		from_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		from_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
		from_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		from_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_INFO)
		top_hb.add_child(from_lbl)

		var turn_lbl := Label.new()
		EvoUiStyle.style_label(turn_lbl, "mono")
		turn_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		turn_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MUTED)
		top_hb.add_child(turn_lbl)

		var body_lbl := Label.new()
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(body_lbl, "secondary")
		msg_vb.add_child(body_lbl)

		_inbox_rows.append({"box": msg_vb, "from": from_lbl, "turn": turn_lbl, "body": body_lbl})

	_sent_envoy_box = VBoxContainer.new()
	_sent_envoy_box.visible = false
	_sent_envoy_box.add_theme_constant_override("separation", 3)
	comms_vb.add_child(_sent_envoy_box)

	_sent_envoy_pill = EvoUiWidgets.StatusPill.new()
	_sent_envoy_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_sent_envoy_box.add_child(_sent_envoy_pill)

	_sent_envoy_lbl = Label.new()
	_sent_envoy_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_sent_envoy_lbl, "secondary")
	_sent_envoy_box.add_child(_sent_envoy_lbl)

	# 3. Pooled Rich Neighbor Cards (10 pre-allocated)
	_neighbors_hdr_lbl = _add_section_title(_sheet_relations)

	_neighbors_empty_lbl = Label.new()
	_neighbors_empty_lbl.visible = false
	_neighbors_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_neighbors_empty_lbl, "secondary")
	_sheet_relations.add_child(_neighbors_empty_lbl)

	for _i in range(NEIGHBOR_POOL_SIZE):
		_neighbor_cards.append(_create_neighbor_card(_sheet_relations))

	# 4. Social Memory Timeline Card
	var mem_card := _make_card(_sheet_relations)
	var mem_vb := _make_card_vbox(mem_card, 5)
	_memory_hdr_lbl = _add_section_title(mem_vb)

	_memory_empty_lbl = Label.new()
	_memory_empty_lbl.visible = false
	_memory_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_memory_empty_lbl, "secondary")
	mem_vb.add_child(_memory_empty_lbl)

	for _i in range(MEMORY_POOL_SIZE):
		var row := HBoxContainer.new()
		row.visible = false
		row.add_theme_constant_override("separation", 6)
		mem_vb.add_child(row)

		var tag_lbl := Label.new()
		tag_lbl.custom_minimum_size = Vector2(30, 0)
		tag_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		EvoUiStyle.style_label(tag_lbl, "mono")
		tag_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		tag_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_BRASS)
		row.add_child(tag_lbl)

		var txt_lbl := Label.new()
		txt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(txt_lbl, "secondary")
		txt_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		row.add_child(txt_lbl)

		_memory_rows.append({"row": row, "tag": tag_lbl, "text": txt_lbl})


func _create_neighbor_card(parent: VBoxContainer) -> Dictionary:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD))
	parent.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	# Top row: swatch + full neighbor name + mono coords
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vb.add_child(top)

	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(8, 16)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(swatch)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	name_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	name_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	top.add_child(name_lbl)

	var coords_lbl := Label.new()
	coords_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	EvoUiStyle.style_label(coords_lbl, "mono")
	coords_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	coords_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MUTED)
	top.add_child(coords_lbl)

	# Strategy badge + localized opinion words micro-row
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 6)
	vb.add_child(meta_row)

	var strat_pill := EvoUiWidgets.StatusPill.new()
	meta_row.add_child(strat_pill)

	var op_words_lbl := Label.new()
	op_words_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	op_words_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	op_words_lbl.clip_text = true
	op_words_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(op_words_lbl, "muted")
	meta_row.add_child(op_words_lbl)

	# Dual Bilateral BipolarBars side-by-side
	var bars_row := HBoxContainer.new()
	bars_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_row.add_theme_constant_override("separation", 8)
	vb.add_child(bars_row)

	var bar_us := EvoUiWidgets.BipolarBar.new()
	var bar_them := EvoUiWidgets.BipolarBar.new()
	bars_row.add_child(bar_us)
	bars_row.add_child(bar_them)

	# StatusPills flow (pooled 7)
	var pills_flow := HFlowContainer.new()
	pills_flow.visible = false
	pills_flow.add_theme_constant_override("h_separation", 4)
	pills_flow.add_theme_constant_override("v_separation", 4)
	vb.add_child(pills_flow)

	var status_pills: Array[EvoUiWidgets.StatusPill] = []
	for _p in range(NEIGHBOR_PILL_POOL_SIZE):
		var sp := EvoUiWidgets.StatusPill.new()
		sp.visible = false
		pills_flow.add_child(sp)
		status_pills.append(sp)

	# Grievance vs Favor micro-readout
	var gf_lbl := Label.new()
	gf_lbl.visible = false
	EvoUiStyle.style_label(gf_lbl, "mono")
	gf_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	gf_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	vb.add_child(gf_lbl)

	# Last event line
	var last_ev_lbl := Label.new()
	last_ev_lbl.visible = false
	last_ev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(last_ev_lbl, "muted")
	vb.add_child(last_ev_lbl)

	_set_children_mouse_ignore(panel)

	var card := {
		"panel": panel,
		"swatch": swatch,
		"name_lbl": name_lbl,
		"coords_lbl": coords_lbl,
		"strat_pill": strat_pill,
		"op_words_lbl": op_words_lbl,
		"bar_us": bar_us,
		"bar_them": bar_them,
		"pills_flow": pills_flow,
		"status_pills": status_pills,
		"gf_lbl": gf_lbl,
		"last_ev_lbl": last_ev_lbl,
		"accent": Color.TRANSPARENT,
		"compact": false,
		"from_hex": "",
		"to_hex": "",
		"event_type": "",
		"reason": ""
	}
	panel.mouse_entered.connect(_on_card_hovered.bind(card))
	panel.mouse_exited.connect(_on_card_unhovered.bind(card))
	panel.gui_input.connect(_on_card_gui_input.bind(card))
	return card


func _build_economy_sheet() -> void:
	# 1. Habitat Hex Card (also shown when an empty hex is clicked!)
	_habitat_card = _make_card(_sheet_economy)
	var hab_vb := _make_card_vbox(_habitat_card, 6)

	var hab_top := HBoxContainer.new()
	hab_top.add_theme_constant_override("separation", 6)
	hab_vb.add_child(hab_top)

	_habitat_hdr_lbl = Label.new()
	_habitat_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_habitat_hdr_lbl, "section")
	hab_top.add_child(_habitat_hdr_lbl)

	_hab_coords_lbl = Label.new()
	EvoUiStyle.style_label(_hab_coords_lbl, "mono")
	_hab_coords_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_hab_coords_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	hab_top.add_child(_hab_coords_lbl)

	var biome_row := HBoxContainer.new()
	biome_row.add_theme_constant_override("separation", 6)
	hab_vb.add_child(biome_row)

	_biome_pill = EvoUiWidgets.StatusPill.new()
	biome_row.add_child(_biome_pill)

	_ruins_pill = EvoUiWidgets.StatusPill.new()
	_ruins_pill.visible = false
	biome_row.add_child(_ruins_pill)

	var env_row := HBoxContainer.new()
	env_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	env_row.add_theme_constant_override("separation", 6)
	hab_vb.add_child(env_row)

	var t_tile := _make_mini_kpi(env_row)
	_temp_k_lbl = t_tile["key"]
	_temp_v_lbl = t_tile["val"]
	var h_tile := _make_mini_kpi(env_row)
	_hum_k_lbl = h_tile["key"]
	_hum_v_lbl = h_tile["val"]
	var a_tile := _make_mini_kpi(env_row)
	_alt_k_lbl = a_tile["key"]
	_alt_v_lbl = a_tile["val"]

	_biomass_bar = _make_meter_bar(hab_vb, 7.0)
	_eco_health_bar = _make_meter_bar(hab_vb, 7.0)

	var lu_row := _make_kv_text_row(hab_vb)
	_land_use_row = lu_row["row"]
	_land_use_k_lbl = lu_row["key"]
	_land_use_v_lbl = lu_row["val"]
	_land_use_row.visible = false

	# 2. Rural Hinterland Card
	_rural_card = _make_card(_sheet_economy)
	var rural_vb := _make_card_vbox(_rural_card, 6)

	var rural_top := HBoxContainer.new()
	rural_top.add_theme_constant_override("separation", 6)
	rural_vb.add_child(rural_top)

	_rural_hdr_lbl = Label.new()
	_rural_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_rural_hdr_lbl, "section")
	rural_top.add_child(_rural_hdr_lbl)

	_rural_quota_pill = EvoUiWidgets.StatusPill.new()
	rural_top.add_child(_rural_quota_pill)

	_rural_yield_lbl = Label.new()
	EvoUiStyle.style_label(_rural_yield_lbl, "mono")
	_rural_yield_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_rural_yield_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	rural_vb.add_child(_rural_yield_lbl)

	var rural_flow := HFlowContainer.new()
	rural_flow.add_theme_constant_override("h_separation", 5)
	rural_flow.add_theme_constant_override("v_separation", 5)
	rural_vb.add_child(rural_flow)

	for _i in range(RURAL_CHIP_POOL_SIZE):
		var chip := Button.new()
		chip.visible = false
		chip.custom_minimum_size = Vector2(0, 26)
		EvoUiStyle.style_button(chip, "secondary")
		chip.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		chip.pressed.connect(_on_rural_chip_pressed.bind(chip))
		rural_flow.add_child(chip)
		_rural_chips.append(chip)

	_rural_empty_lbl = Label.new()
	_rural_empty_lbl.visible = false
	_rural_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_rural_empty_lbl, "muted")
	rural_vb.add_child(_rural_empty_lbl)

	# 3. Evolution & Traits Card
	_evo_card = _make_card(_sheet_economy)
	var evo_vb := _make_card_vbox(_evo_card, 6)
	_evo_hdr_lbl = _add_section_title(evo_vb)

	_baldwin_bar = _make_meter_bar(evo_vb, 7.0)
	_innov_bar = _make_meter_bar(evo_vb, 7.0)
	_isol_bar = _make_meter_bar(evo_vb, 7.0)

	var div := HSeparator.new()
	evo_vb.add_child(div)

	_traits_hdr_lbl = Label.new()
	EvoUiStyle.style_label(_traits_hdr_lbl, "section")
	evo_vb.add_child(_traits_hdr_lbl)

	_traits_empty_lbl = Label.new()
	_traits_empty_lbl.visible = false
	EvoUiStyle.style_label(_traits_empty_lbl, "muted")
	evo_vb.add_child(_traits_empty_lbl)

	var traits_flow := HFlowContainer.new()
	traits_flow.add_theme_constant_override("h_separation", 5)
	traits_flow.add_theme_constant_override("v_separation", 5)
	evo_vb.add_child(traits_flow)

	for _i in range(TRAIT_POOL_SIZE):
		var badge := PanelContainer.new()
		badge.visible = false
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		traits_flow.add_child(badge)

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
		lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		badge.add_child(lbl)

		_trait_badges.append({"panel": badge, "label": lbl})

	_open_forge_btn = Button.new()
	_open_forge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_open_forge_btn.custom_minimum_size = Vector2(0, 32)
	EvoUiStyle.style_button(_open_forge_btn, "primary")
	_open_forge_btn.pressed.connect(func() -> void: open_forge_requested.emit(_selected_deme_id))
	evo_vb.add_child(_open_forge_btn)


func _build_mind_sheet() -> void:
	# 1. Cognitive Identity Card
	var model_card := _make_card(_sheet_mind)
	var model_vb := _make_card_vbox(model_card, 6)

	var model_top := HBoxContainer.new()
	model_top.add_theme_constant_override("separation", 6)
	model_vb.add_child(model_top)

	_mind_model_hdr_lbl = Label.new()
	_mind_model_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_mind_model_hdr_lbl, "section")
	model_top.add_child(_mind_model_hdr_lbl)

	_mind_delib_pill = EvoUiWidgets.StatusPill.new()
	_mind_delib_pill.visible = false
	model_top.add_child(_mind_delib_pill)

	_mind_model_lbl = Label.new()
	_mind_model_lbl.clip_text = true
	_mind_model_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(_mind_model_lbl, "mono")
	_mind_model_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	model_vb.add_child(_mind_model_lbl)

	_mind_conf_bar = _make_meter_bar(model_vb, 7.0)

	# 2. 3-Axis Bipolar Cultural Ethos Card
	var ethos_card := _make_card(_sheet_mind)
	var ethos_vb := _make_card_vbox(ethos_card, 6)
	_ethos_hdr_lbl = _add_section_title(ethos_vb)

	_ethos_martial = EvoUiWidgets.BipolarBar.new()
	_ethos_mercantile = EvoUiWidgets.BipolarBar.new()
	_ethos_communal = EvoUiWidgets.BipolarBar.new()
	ethos_vb.add_child(_ethos_martial)
	ethos_vb.add_child(_ethos_mercantile)
	ethos_vb.add_child(_ethos_communal)

	# 3. Deliberation Card (Full reason, plan, outcome)
	var delib_card := _make_card(_sheet_mind, EvoUiStyle.ACCENT_BRASS)
	var delib_vb := _make_card_vbox(delib_card, 6)
	_delib_hdr_lbl = _add_section_title(delib_vb)

	_delib_reason_lbl = Label.new()
	_delib_reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_delib_reason_lbl, "body")
	_delib_reason_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	delib_vb.add_child(_delib_reason_lbl)

	_delib_plan_k_lbl = Label.new()
	_delib_plan_k_lbl.visible = false
	EvoUiStyle.style_label(_delib_plan_k_lbl, "section")
	delib_vb.add_child(_delib_plan_k_lbl)

	_delib_plan_v_lbl = Label.new()
	_delib_plan_v_lbl.visible = false
	_delib_plan_v_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_delib_plan_v_lbl, "secondary")
	delib_vb.add_child(_delib_plan_v_lbl)

	_delib_outcome_k_lbl = Label.new()
	_delib_outcome_k_lbl.visible = false
	EvoUiStyle.style_label(_delib_outcome_k_lbl, "section")
	delib_vb.add_child(_delib_outcome_k_lbl)

	_delib_outcome_v_lbl = Label.new()
	_delib_outcome_v_lbl.visible = false
	_delib_outcome_v_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_delib_outcome_v_lbl, "secondary")
	delib_vb.add_child(_delib_outcome_v_lbl)

	# 4. Policy Distributions Card (Domestic, Foreign, Defense Posture)
	var pol_card := _make_card(_sheet_mind)
	var pol_vb := _make_card_vbox(pol_card, 6)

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


# ==============================================================================
# Refresh Pipeline (Zero queue_free Churn)
# ==============================================================================

func _apply_tab_visibility() -> void:
	_sheet_overview.visible = (_active_tab == "overview")
	_sheet_relations.visible = (_active_tab == "relations")
	_sheet_economy.visible = (_active_tab == "economy")
	_sheet_mind.visible = (_active_tab == "mind")
	for tab_id in TAB_IDS:
		var btn: Button = _tab_buttons[tab_id]
		var is_active := (tab_id == _active_tab)
		var bg := Color(EvoUiStyle.ACCENT_BRASS, 0.22) if is_active else Color(0.0, 0.0, 0.0, 0.0)
		var border := EvoUiStyle.ACCENT_BRASS if is_active else EvoUiStyle.BORDER_SUBTLE
		var norm := EvoUiStyle.make_button_style(bg, border, 1, 5, 4)
		var hov := EvoUiStyle.make_button_style(Color(EvoUiStyle.ACCENT_BRASS, 0.28) if is_active else EvoUiStyle.BG_ELEVATED, EvoUiStyle.ACCENT_GOLD_BRIGHT if is_active else EvoUiStyle.BORDER_STRONG, 1, 5, 4)
		btn.add_theme_stylebox_override("normal", norm)
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_stylebox_override("pressed", norm)
		btn.add_theme_stylebox_override("focus", hov)
		btn.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font() if is_active else EvoUiStyle.get_ui_font())
		btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		btn.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT if is_active else EvoUiStyle.TEXT_SECONDARY)
		btn.add_theme_color_override("font_hover_color", EvoUiStyle.TEXT_PRIMARY)
		btn.add_theme_color_override("font_pressed_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)


func _update_localized_chrome() -> void:
	for tab_id in TAB_IDS:
		var btn: Button = _tab_buttons[tab_id]
		btn.text = EvoI18n.t(_lang, "insp.tab." + tab_id)

	_fort_hdr_lbl.text = EvoUiStyle.tr_text(_lang, "FORTIFICACIÓN Y ESTATUS", "FORTIFICATION & STANDING")
	_wall_k_lbl.text = EvoI18n.t(_lang, "inspector_defense_label")
	_posture_k_lbl.text = EvoI18n.t(_lang, "badge.defense_posture")
	_rep_k_lbl.text = EvoI18n.t(_lang, "badge.reputation")
	_union_k_lbl.text = EvoUiStyle.tr_text(_lang, "Distritos", "Districts")
	_lin_k_lbl.text = EvoI18n.t(_lang, "tool.phylo_tree")
	_turn_hdr_lbl.text = EvoUiStyle.tr_text(_lang, "TURNO ACTIVO", "ACTIVE TURN SUMMARY")
	_turn_dom_k_lbl.text = EvoI18n.t(_lang, "ui.policy_domestic")
	_turn_ext_k_lbl.text = EvoI18n.t(_lang, "ui.policy_foreign")
	_jump_relations_btn.text = EvoI18n.t(_lang, "insp.tab.relations") + " →"
	_jump_mind_btn.text = EvoI18n.t(_lang, "insp.tab.mind") + " →"

	_alerts_hdr_lbl.text = EvoI18n.t(_lang, "ui.pending_proposals").to_upper()
	_comms_hdr_lbl.text = EvoI18n.t(_lang, "ui.diplomatic_inbox").to_upper()
	_neighbors_hdr_lbl.text = EvoUiStyle.tr_text(_lang, "VECINOS Y RELACIONES", "NEIGHBORS & BILATERAL TIES")
	_memory_hdr_lbl.text = EvoI18n.t(_lang, "ui.social_memory").to_upper()

	_habitat_hdr_lbl.text = EvoI18n.t(_lang, "panel.habitat").to_upper()
	_temp_k_lbl.text = EvoI18n.t(_lang, "panel.temperature").to_upper()
	_hum_k_lbl.text = EvoI18n.t(_lang, "panel.humidity").to_upper()
	_alt_k_lbl.text = EvoI18n.t(_lang, "panel.altitude").to_upper()
	_land_use_k_lbl.text = EvoUiStyle.tr_text(_lang, "Uso del suelo", "Land use")
	_rural_hdr_lbl.text = EvoI18n.t(_lang, "badge.rural_hinterland").to_upper()
	_evo_hdr_lbl.text = EvoI18n.t(_lang, "panel.milestones").to_upper()
	_traits_hdr_lbl.text = EvoUiStyle.tr_text(_lang, "RASGOS Y TRADICIONES", "TRAITS & TRADITIONS")
	_open_forge_btn.text = EvoI18n.t(_lang, "ui.open_forge")

	_mind_model_hdr_lbl.text = EvoI18n.t(_lang, "ui.cognitive_engine").to_upper()
	_ethos_hdr_lbl.text = EvoI18n.t(_lang, "ui.ethos").to_upper()
	_delib_hdr_lbl.text = EvoI18n.t(_lang, "ui.why_decision").to_upper()
	_delib_plan_k_lbl.text = EvoI18n.t(_lang, "ui.current_plan").to_upper()
	_delib_outcome_k_lbl.text = EvoI18n.t(_lang, "ui.last_outcome").to_upper()
	_policy_dom_hdr_lbl.text = EvoI18n.t(_lang, "ui.policy_domestic").to_upper()
	_policy_ext_hdr_lbl.text = EvoI18n.t(_lang, "ui.policy_foreign").to_upper()
	_policy_pos_hdr_lbl.text = EvoI18n.t(_lang, "ui.policy_posture").to_upper()
	_collapse_btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Plegar / expandir inspector", "Collapse / expand inspector")


func _rebuild_villages_selector() -> void:
	if _world_state == null or _world_state.demes.is_empty():
		_suppress_selector_signal = true
		_deme_selector.clear()
		_deme_selector.add_item(EvoI18n.t(_lang, "panel.no_populations"), 0)
		_deme_selector.set_item_metadata(0, "")
		_deme_selector.disabled = true
		_prev_btn.disabled = true
		_next_btn.disabled = true
		_last_villages_sig = ""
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

	var sig_parts: Array[String] = [_lang]
	for d in deme_list:
		sig_parts.append("%s:%d:%s:%s" % [d.id, d.population, d.strategy_id, d.name])
	var sig := "|".join(sig_parts)

	var selected_idx := -1
	_suppress_selector_signal = true
	if _last_villages_sig != sig:
		_last_villages_sig = sig
		_deme_selector.clear()
		_deme_selector.disabled = false
		var can_cycle := deme_list.size() > 1
		_prev_btn.disabled = not can_cycle
		_next_btn.disabled = not can_cycle
		var pop_unit := "pop." if _lang == "en" else "hab."
		for i in range(deme_list.size()):
			var d := deme_list[i]
			var icon := EvoHudInspectorFormatters.resolve_deme_strategy_icon(_world_state, d)
			var lbl := "%s %s · %d %s" % [icon, EvoHudInspectorFormatters.clean_deme_name(d), d.population, pop_unit]
			_deme_selector.add_item(lbl, i)
			_deme_selector.set_item_metadata(i, d.id)
			if d.id == _selected_deme_id:
				selected_idx = i
	else:
		for i in range(deme_list.size()):
			if deme_list[i].id == _selected_deme_id:
				selected_idx = i
				break

	if selected_idx >= 0 and _deme_selector.selected != selected_idx:
		_deme_selector.select(selected_idx)
	_suppress_selector_signal = false


func _refresh_header(has_deme: bool, has_cell: bool) -> void:
	if has_deme:
		var d: EvoTypes.Deme = _world_state.demes[_selected_deme_id]
		var faction_col := Color.from_string(d.color, EvoUiStyle.ACCENT_BRASS)
		_accent_bar.color = faction_col

		var coords_str := ") · (".join(d.urban_hex_ids) if d.is_multi_hex() else d.hex_id
		_collapsed_title_lbl.text = "%s (%s)" % [EvoHudInspectorFormatters.clean_deme_name(d), d.hex_id]

		var tier_full := EvoUiStyle.get_village_tier_label(d.population, _lang, d.merged_count, d.defense_tier, d.is_multi_hex())
		_tier_pill.set_status(d.get_village_roman(), EvoUiStyle.ACCENT_BRASS, "", false)
		_tier_pill.tooltip_text = tier_full

		_coords_lbl.text = "(%s)" % coords_str
		var is_hl := _highlighted_lineage_id != "" and _highlighted_lineage_id == d.lineage_id
		_highlight_btn.text = EvoI18n.t(_lang, "panel.clear_highlight") if is_hl else EvoI18n.t(_lang, "panel.highlight_lineage")
		EvoUiStyle.style_button(_highlight_btn, "active" if is_hl else "ghost")
		_highlight_btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)

		var strat_info := EvoHudInspectorFormatters.resolve_deme_strategy_info(_world_state, d, _lang)
		var strat_col: Color = strat_info["color"]
		_strategy_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(strat_col, 0.65, 10, 4))
		_strategy_label.text = "%s %s: %s" % [str(strat_info["icon"]), EvoI18n.t(_lang, "insp_strategy"), str(strat_info["name"])]
		_strategy_label.add_theme_color_override("font_color", strat_col.lightened(0.32))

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
		var att_nm := d.besieged_by_id
		if _world_state.demes.has(d.besieged_by_id):
			att_nm = EvoHudInspectorFormatters.clean_deme_name(_world_state.demes[d.besieged_by_id])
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
		_empty_state_lbl.text = EvoUiStyle.tr_text(
			_lang,
			"Selecciona un asentamiento en el mapa o en el selector superior.",
			"Select a settlement on the map or in the selector above."
		)
		_sheet_overview.visible = false
		_sheet_relations.visible = false
		_sheet_economy.visible = false
		_sheet_mind.visible = false
		return

	_empty_state_lbl.visible = false
	_apply_tab_visibility()

	match _active_tab:
		"overview":
			_refresh_overview(_world_state.demes[_selected_deme_id])
		"relations":
			_refresh_relations(_world_state.demes[_selected_deme_id])
		"economy":
			_refresh_economy(has_deme, has_cell)
		"mind":
			_refresh_mind(_world_state.demes[_selected_deme_id])


func _refresh_overview(d: EvoTypes.Deme) -> void:
	var tier_lbl := EvoUiStyle.get_village_tier_label(d.population, _lang, d.merged_count, d.defense_tier, d.is_multi_hex())
	var pop_delta := ("%+d" % d.last_population_delta) if d.last_population_delta != 0 else "0"
	var pop_d_col := EvoUiStyle.STATUS_OK if d.last_population_delta > 0 else (EvoUiStyle.STATUS_DANGER if d.last_population_delta < 0 else EvoUiStyle.TEXT_MUTED)
	_kpi_pop.set_kpi(EvoI18n.t(_lang, "panel.population"), str(d.population), pop_delta, pop_d_col, -1.0, EvoUiStyle.ACCENT_BRASS, d.get_village_roman())
	_kpi_pop.tooltip_text = "%d (%s) · %s" % [d.population, pop_delta, tier_lbl]

	var v_status := d.get_vital_status()
	var res_delta := "%+.0fE" % d.last_energy_delta
	var res_d_col := EvoUiStyle.STATUS_OK if d.last_energy_delta >= 0.0 else EvoUiStyle.STATUS_DANGER
	_kpi_res.set_kpi(EvoI18n.t(_lang, "panel.reserves"), "%.0f" % d.energy_reserves, res_delta, res_d_col, -1.0, EvoUiStyle.ACCENT_BRASS, EvoUiStyle.get_vital_status_label(v_status, _lang))
	_kpi_res.tooltip_text = "%.1f (%+.1f) · %s" % [d.energy_reserves, d.last_energy_delta, EvoUiStyle.get_vital_status_label(v_status, _lang)]

	var food := EvoHudInspectorFormatters.format_food_intake_status(d)
	_kpi_food.set_kpi(EvoI18n.t(_lang, "ui.food_adequacy"), str(food["value_text"]), "", EvoUiStyle.TEXT_SECONDARY, float(food["pct"]), food["color"] as Color, str(food["subtitle"]))
	_kpi_food.tooltip_text = str(food["right_text"])

	var sal := EvoHudInspectorFormatters.format_salubrity_status(d, _lang)
	_kpi_sal.set_kpi(EvoI18n.t(_lang, "ui.salubrity"), str(sal["value_text"]), str(sal["status_text"]), sal["color"] as Color, float(sal["pct"]), sal["color"] as Color, "")
	_kpi_sal.tooltip_text = str(sal["right_text"])

	var def_txt := EvoI18n.t(_lang, "inspector_defense_%d" % clampi(d.defense_tier, 0, 3))
	var def_col := EvoUiStyle.STATUS_INFO if d.defense_tier >= 2 else (EvoUiStyle.ACCENT_BRASS if d.defense_tier == 1 else EvoUiStyle.TEXT_SECONDARY)
	_wall_pill.set_status(def_txt, def_col, "shield", false)

	var posture_txt := EvoUiStyle.get_defense_posture_label(d.defense_posture, _lang)
	var pos_col := EvoUiStyle.STATUS_WARN if d.defense_posture == "mobilized_garrison" else (EvoUiStyle.STATUS_INFO if d.defense_posture == "patrol_fields" else EvoUiStyle.STATUS_OK)
	_posture_pill.set_status(posture_txt, pos_col, "", true)

	var rep_word := EvoRelations.reputation_word(d.reputation, _lang)
	_rep_pill.set_status("%+.2f · %s" % [d.reputation, rep_word], EvoHudInspectorFormatters.reputation_color(d.reputation), "", true)

	if d.is_multi_hex():
		_union_row.visible = true
		var coords_str := ") · (".join(d.urban_hex_ids)
		_union_v_lbl.text = EvoUiStyle.tr_text(
			_lang,
			"%d distritos (%s)" % [d.urban_hex_ids.size(), coords_str],
			"%d united districts (%s)" % [d.urban_hex_ids.size(), coords_str]
		)
	elif d.merged_count > 0:
		_union_row.visible = true
		_union_v_lbl.text = EvoI18n.t(_lang, "inspector_merged_city", {"count": str(d.merged_count + 1)})
	else:
		_union_row.visible = false

	var lin_name := d.lineage_id
	if _world_state.lineage_tree.has(d.lineage_id):
		lin_name = (_world_state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).name
	_lin_v_lbl.text = lin_name

	_turn_dom_v_lbl.text = EvoHudInspectorFormatters.format_action_label(_world_state, _lang, d.domestic_action)
	_turn_ext_v_lbl.text = EvoHudInspectorFormatters.format_action_label(_world_state, _lang, str(d.chosen_action["key"]))

	var reason_txt := _resolve_reason_text(d)
	_turn_reason_lbl.text = reason_txt
	_turn_reason_lbl.tooltip_text = reason_txt


func _refresh_relations(d: EvoTypes.Deme) -> void:
	# 1. Pending Proposals, Siege & Casus Belli Alert Card
	var alerts := EvoHudInspectorFormatters.collect_pending_alerts(_world_state, d, _lang)
	_alerts_card.visible = not alerts.is_empty()
	for i in range(ALERT_POOL_SIZE):
		var row := _alert_rows[i]
		var panel := row["panel"] as PanelContainer
		if i < alerts.size():
			var a := alerts[i]
			var col: Color = a["color"]
			panel.visible = true
			panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(8, 5, EvoUiStyle.RADIUS_SM, col))
			(row["pill"] as EvoUiWidgets.StatusPill).set_status(str(a["pill"]), col, "", true)
			(row["label"] as Label).text = str(a["text"])
			row["accent"] = col
			row["from_hex"] = str(a["from_hex"])
			row["to_hex"] = str(a["to_hex"])
			row["event_type"] = str(a["event_type"])
			row["reason"] = str(a["text"])
		else:
			panel.visible = false

	# 2. Diplomatic Comms Card (Incoming Inbox + Outgoing Envoy)
	var has_inbox := not d.inbox.is_empty()
	var has_sent := d.last_envoy_sent.strip_edges() != ""
	_comms_card.visible = has_inbox or has_sent
	for i in range(INBOX_POOL_SIZE):
		var r := _inbox_rows[i]
		var box := r["box"] as VBoxContainer
		if i < d.inbox.size():
			var msg: Dictionary = d.inbox[i]
			box.visible = true
			(r["from"] as Label).text = str(msg["from_name"])
			(r["turn"] as Label).text = "T%d" % int(msg["turn"])
			(r["body"] as Label).text = "\"%s\"" % str(msg["text"])
		else:
			box.visible = false

	_sent_envoy_box.visible = has_sent
	if has_sent:
		var target_id := str(d.chosen_action["target"])
		var target_nm := EvoHudInspectorFormatters.clean_deme_name(_world_state.demes[target_id]) if _world_state.demes.has(target_id) else ""
		var pill_txt := EvoI18n.t(_lang, "badge.envoy_sent")
		if target_nm != "":
			pill_txt += " → " + target_nm
		_sent_envoy_pill.set_status(pill_txt, EvoUiStyle.ACCENT_GOLD_BRIGHT, "", true)
		_sent_envoy_lbl.text = "\"%s\"" % d.last_envoy_sent.strip_edges()

	# 3. Pooled Rich Neighbor Cards
	var rel_lines := EvoHudInspectorFormatters.build_deme_relations_lines(_world_state, _lang, d)
	var real_neighbors: Array[Dictionary] = []
	for item in rel_lines:
		if not bool(item["is_isolated"]):
			real_neighbors.append(item)

	_neighbors_empty_lbl.visible = real_neighbors.is_empty()
	if real_neighbors.is_empty():
		_neighbors_empty_lbl.text = EvoI18n.t(_lang, "diplomacy.no_relations")

	var us_lbl := EvoI18n.t(_lang, "diplomacy.us_to_them")
	var them_lbl := EvoI18n.t(_lang, "diplomacy.them_to_us")

	for i in range(NEIGHBOR_POOL_SIZE):
		var card := _neighbor_cards[i]
		var panel := card["panel"] as PanelContainer
		if i >= real_neighbors.size():
			panel.visible = false
			continue
		var item := real_neighbors[i]
		panel.visible = true

		var accent_col := EvoUiStyle.get_interaction_color(str(item["event_type"]))
		panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD, accent_col))
		panel.tooltip_text = str(item["tooltip"])

		(card["swatch"] as ColorRect).color = item["color"] as Color
		(card["name_lbl"] as Label).text = str(item["name"])
		(card["coords_lbl"] as Label).text = "(%s)" % str(item["hex_id"])
		(card["strat_pill"] as EvoUiWidgets.StatusPill).set_status(
			"%s %s" % [str(item["strategy_icon"]), str(item["strategy_name"])],
			item["strategy_color"] as Color,
			"",
			false
		)

		var my_op := float(item["my_opinion"])
		var their_op := float(item["their_opinion"])
		(card["bar_us"] as EvoUiWidgets.BipolarBar).set_data(my_op, us_lbl, "%+.2f" % my_op)
		(card["bar_them"] as EvoUiWidgets.BipolarBar).set_data(their_op, them_lbl, "%+.2f" % their_op)
		(card["op_words_lbl"] as Label).text = "%s / %s" % [
			EvoHudInspectorFormatters.opinion_word(my_op, _lang),
			EvoHudInspectorFormatters.opinion_word(their_op, _lang)
		]

		# Populate StatusPills for this neighbor
		var pills_data: Array[Dictionary] = []
		if bool(item["is_besieging"]):
			pills_data.append({"text": "%s %dt" % [EvoI18n.t(_lang, "badge.under_siege"), d.under_siege_turns], "color": EvoUiStyle.STATUS_DANGER})
		if int(item["pact_turns"]) > 0:
			pills_data.append({"text": "%s %dt" % [EvoI18n.t(_lang, "badge.pact"), int(item["pact_turns"])], "color": EvoUiStyle.get_interaction_color("pact")})
		if int(item["feud_turns"]) > 0:
			pills_data.append({"text": "%s %dt" % [EvoI18n.t(_lang, "badge.feud"), int(item["feud_turns"])], "color": EvoUiStyle.STATUS_DANGER})
		if str(item["vassal_of"]) != "" and int(item["vassal_turns"]) > 0:
			var v_txt := EvoI18n.t(_lang, "badge.vassal") if str(item["vassal_of"]) == str(item["deme_id"]) else EvoI18n.t(_lang, "badge.overlord")
			pills_data.append({"text": "%s %dt" % [v_txt, int(item["vassal_turns"])], "color": EvoUiStyle.get_interaction_color("vassal")})
		if int(item["truce_turns"]) > 0:
			pills_data.append({"text": "%s %dt" % [EvoI18n.t(_lang, "badge.truce"), int(item["truce_turns"])], "color": EvoUiStyle.get_interaction_color("truce")})
		if int(item["trade_count"]) > 0:
			pills_data.append({"text": "%s ×%d" % [EvoI18n.t(_lang, "badge.trades"), int(item["trade_count"])], "color": EvoUiStyle.STATUS_WARN})
		if int(item["casus_belli_turns"]) > 0:
			pills_data.append({"text": "%s %dt" % [EvoI18n.t(_lang, "badge.casus_belli"), int(item["casus_belli_turns"])], "color": EvoUiStyle.get_interaction_color("betrayal")})
		if str(item["proposal_kind"]) != "":
			var p_kind := EvoHudInspectorFormatters.format_proposal_kind(str(item["proposal_kind"]), _lang)
			pills_data.append({"text": "%s · %s" % [EvoI18n.t(_lang, "badge.pending_offer"), p_kind], "color": EvoUiStyle.ACCENT_GOLD_BRIGHT})

		var pills_flow := card["pills_flow"] as HFlowContainer
		var status_pills: Array = card["status_pills"]
		pills_flow.visible = not pills_data.is_empty()
		for p_i in range(NEIGHBOR_PILL_POOL_SIZE):
			var sp := status_pills[p_i] as EvoUiWidgets.StatusPill
			if p_i < pills_data.size():
				sp.visible = true
				sp.set_status(str(pills_data[p_i]["text"]), pills_data[p_i]["color"] as Color, "", false)
			else:
				sp.visible = false

		var my_g := float(item["my_grievance"])
		var my_f := float(item["my_favor"])
		var gf_lbl := card["gf_lbl"] as Label
		if my_g > 0.01 or my_f > 0.01:
			gf_lbl.visible = true
			gf_lbl.text = "%s %.0f%% · %s %.0f%%" % [
				EvoI18n.t(_lang, "ui.grievance"), my_g * 100.0,
				EvoI18n.t(_lang, "ui.favor"), my_f * 100.0
			]
		else:
			gf_lbl.visible = false

		var last_ev := str(item["last_event"])
		var last_ev_lbl := card["last_ev_lbl"] as Label
		var last_ev_text := EvoUiStyle.get_event_type_label(last_ev, _lang) if last_ev != "" else ""
		last_ev_lbl.visible = last_ev_text != ""
		if last_ev_text != "":
			last_ev_lbl.text = last_ev_text

		card["accent"] = accent_col
		card["from_hex"] = d.hex_id
		card["to_hex"] = str(item["hex_id"])
		card["event_type"] = str(item["event_type"])
		card["reason"] = last_ev_text

	# 4. Social Memory Timeline (newest-first with mono T# tags)
	var mem_source: Array[String] = d.social_memory if not d.social_memory.is_empty() else d.memory
	_memory_empty_lbl.visible = mem_source.is_empty()
	if mem_source.is_empty():
		_memory_empty_lbl.text = EvoUiStyle.tr_text(_lang, "Sin memoria social reciente.", "No recent social memory.")

	for i in range(MEMORY_POOL_SIZE):
		var mr := _memory_rows[i]
		var row := mr["row"] as HBoxContainer
		if i < mem_source.size():
			row.visible = true
			var line := mem_source[i]
			var colon := line.find(":")
			if line.begins_with("T") and colon > 1 and colon <= 5:
				(mr["tag"] as Label).text = line.substr(0, colon)
				(mr["text"] as Label).text = line.substr(colon + 1).strip_edges()
			else:
				(mr["tag"] as Label).text = "•"
				(mr["text"] as Label).text = line
		else:
			row.visible = false


func _refresh_economy(has_deme: bool, has_cell: bool) -> void:
	var target_hex_id := _selected_hex_id
	if not has_cell and has_deme:
		target_hex_id = (_world_state.demes[_selected_deme_id] as EvoTypes.Deme).hex_id
		has_cell = _world_state.cells.has(target_hex_id)

	_habitat_card.visible = has_cell
	if has_cell:
		var cell: EvoTypes.HexCell = _world_state.cells[target_hex_id]
		_hab_coords_lbl.text = "(%d, %d)" % [cell.q, cell.r]
		_biome_pill.set_status(EvoUiStyle.get_biome_label(cell.biome, _lang), EvoUiStyle.get_biome_color(cell.biome), "", true)

		_ruins_pill.visible = cell.has_ruins
		if cell.has_ruins:
			var r_txt := EvoUiStyle.tr_text(_lang, "Ruinas", "Ruins")
			if cell.ruin_turns > 0:
				r_txt += " (%dt)" % cell.ruin_turns
			_ruins_pill.set_status(r_txt, EvoUiStyle.STATUS_WARN, "", true)

		_temp_v_lbl.text = "%+.2f" % cell.temperature
		_hum_v_lbl.text = "%d%%" % int(round(cell.humidity * 100.0))
		_alt_v_lbl.text = "%.2f" % cell.altitude

		var r_pct := clampf(cell.current_resources / maxf(1.0, cell.carrying_capacity) * 100.0, 0.0, 100.0)
		_update_meter_bar(
			_biomass_bar,
			EvoI18n.t(_lang, "panel.food"),
			"%.0f / %.0f" % [cell.current_resources, cell.carrying_capacity],
			r_pct,
			EvoUiStyle.ACCENT_BRASS
		)

		var k_ratio := clampf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)
		var k_col := EvoUiStyle.STATUS_OK if k_ratio >= 0.85 else (EvoUiStyle.STATUS_WARN if k_ratio >= 0.60 else EvoUiStyle.STATUS_DANGER)
		_update_meter_bar(
			_eco_health_bar,
			EvoI18n.t(_lang, "panel.health"),
			"%.0f / %.0f (%d%%)" % [cell.carrying_capacity, cell.carrying_capacity_max, int(round(k_ratio * 100.0))],
			k_ratio * 100.0,
			k_col
		)

		if cell.land_use in ["crops", "pasture"] and cell.owner_deme_id != "":
			_land_use_row.visible = true
			var lu_lbl := EvoUiStyle.tr_text(_lang, "Cultivos", "Crops") if cell.land_use == "crops" else EvoUiStyle.tr_text(_lang, "Pastizales", "Pasture")
			var owner_nm := cell.owner_deme_id
			if _world_state.demes.has(cell.owner_deme_id):
				owner_nm = EvoHudInspectorFormatters.clean_deme_name(_world_state.demes[cell.owner_deme_id])
			_land_use_v_lbl.text = "%s · %s" % [lu_lbl, owner_nm]
		else:
			_land_use_row.visible = false

	_rural_card.visible = has_deme
	_evo_card.visible = has_deme
	if not has_deme:
		return

	var d: EvoTypes.Deme = _world_state.demes[_selected_deme_id]

	# Rural Hinterland Card
	var rural := EvoHudInspectorFormatters.collect_rural_hinterland(_world_state, d)
	var cells: Array[EvoTypes.HexCell] = rural["cells"]
	var quota: int = rural["quota"]
	var yield_est: float = rural["yield_est"]
	var q_col := EvoUiStyle.STATUS_OK if (quota > 0 and cells.size() >= quota) else (EvoUiStyle.ACCENT_BRASS if cells.size() > 0 else EvoUiStyle.TEXT_MUTED)
	_rural_quota_pill.set_status("%d / %d" % [cells.size(), quota], q_col, "", false)
	_rural_yield_lbl.text = EvoUiStyle.tr_text(
		_lang,
		"Rendimiento rural estimado: +%.0f / turno" % yield_est,
		"Estimated rural yield: +%.0f / turn" % yield_est
	)

	_rural_empty_lbl.visible = cells.is_empty()
	if cells.is_empty():
		_rural_empty_lbl.text = EvoUiStyle.tr_text(
			_lang,
			"Sin tierras rurales reclamadas (requiere nivel Aldea II+).",
			"No claimed rural hinterland (requires Village tier II+)."
		)

	for i in range(RURAL_CHIP_POOL_SIZE):
		var chip := _rural_chips[i]
		if i < cells.size():
			var rc := cells[i]
			var kind_s := EvoUiStyle.tr_text(_lang, "Cultivos", "Crops") if rc.land_use == "crops" else EvoUiStyle.tr_text(_lang, "Pastizal", "Pasture")
			chip.visible = true
			chip.text = "%s (%s)" % [kind_s, rc.id]
			chip.tooltip_text = "%s · R %.0f / K %.0f" % [EvoUiStyle.get_biome_label(rc.biome, _lang), rc.current_resources, rc.carrying_capacity]
			chip.set_meta("_hex_id", rc.id)
		else:
			chip.visible = false

	# Evolution & Traits Card
	var max_baldwin := 0
	for b_k in d.baldwin_counters.keys():
		max_baldwin = maxi(max_baldwin, int(d.baldwin_counters[b_k]))
	_update_meter_bar(
		_baldwin_bar,
		EvoI18n.t(_lang, "panel.baldwin"),
		"%d / 8 gen" % max_baldwin,
		clampf(float(max_baldwin) / 8.0 * 100.0, 0.0, 100.0),
		Color("#14B8A6")
	)

	var innov_pct := clampf(d.innovation_counter * 100.0, 0.0, 100.0)
	_update_meter_bar(
		_innov_bar,
		EvoI18n.t(_lang, "panel.innovation"),
		"%d%%" % int(round(innov_pct)),
		innov_pct,
		EvoUiStyle.STATUS_CULTURE
	)

	_update_meter_bar(
		_isol_bar,
		EvoI18n.t(_lang, "panel.isolation"),
		"%d / 10 gen" % d.isolation_turns,
		clampf(float(d.isolation_turns) / 10.0 * 100.0, 0.0, 100.0),
		EvoUiStyle.STATUS_INFO
	)

	var all_traits: Array[Dictionary] = []
	for t_id in d.biological_trait_ids:
		all_traits.append(EvoHudInspectorFormatters.format_trait_info(_world_state, t_id, false, _lang))
	for t_id in d.cultural_trait_ids:
		all_traits.append(EvoHudInspectorFormatters.format_trait_info(_world_state, t_id, true, _lang))

	_traits_empty_lbl.visible = all_traits.is_empty()
	if all_traits.is_empty():
		_traits_empty_lbl.text = EvoI18n.t(_lang, "panel.no_traits")

	for i in range(TRAIT_POOL_SIZE):
		var tb := _trait_badges[i]
		var panel := tb["panel"] as PanelContainer
		if i < all_traits.size():
			var ti := all_traits[i]
			var is_cul := bool(ti["is_cultural"])
			var col := EvoUiStyle.STATUS_CULTURE if is_cul else Color("#14B8A6")
			panel.visible = true
			panel.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(col, 0.72, 8, 3))
			panel.tooltip_text = str(ti["tooltip"])
			var lbl := tb["label"] as Label
			lbl.text = ("◆ " if is_cul else "● ") + str(ti["name"])
			lbl.add_theme_color_override("font_color", col.lightened(0.38))
		else:
			panel.visible = false


func _refresh_mind(d: EvoTypes.Deme) -> void:
	var is_pending := EvoDecisionModel.has_pending_jobs() and d.last_confidence <= 0.001 and d.last_reason == ""
	_mind_model_lbl.text = d.decision_model_tag
	_mind_delib_pill.visible = is_pending
	if is_pending:
		_mind_delib_pill.set_status(EvoI18n.t(_lang, "ui.deliberating") + "…", EvoUiStyle.STATUS_WARN, "", true)

	var conf_pct := clampf(d.last_confidence * 100.0, 0.0, 100.0)
	_update_meter_bar(
		_mind_conf_bar,
		EvoUiStyle.tr_text(_lang, "Confianza decisional", "Decision confidence"),
		EvoI18n.t(_lang, "ui.evaluating") if is_pending else ("%d%%" % int(round(conf_pct))),
		conf_pct,
		EvoUiStyle.ACCENT_BRASS if not is_pending else EvoUiStyle.STATUS_WARN
	)

	var em := float(d.ethos["martial"]) if d.ethos.has("martial") else 0.0
	var ec := float(d.ethos["mercantile"]) if d.ethos.has("mercantile") else 0.0
	var eo := float(d.ethos["communal"]) if d.ethos.has("communal") else 0.0
	_ethos_martial.set_data(em, EvoI18n.t(_lang, "ui.ethos_martial"), "%+.2f" % em, EvoUiStyle.STATUS_DANGER, EvoUiStyle.STATUS_INFO)
	_ethos_mercantile.set_data(ec, EvoI18n.t(_lang, "ui.ethos_mercantile"), "%+.2f" % ec, EvoUiStyle.STATUS_WARN, EvoUiStyle.TEXT_SECONDARY)
	_ethos_communal.set_data(eo, EvoI18n.t(_lang, "ui.ethos_communal"), "%+.2f" % eo, EvoUiStyle.STATUS_OK, Color("#F97316"))

	_delib_reason_lbl.text = _resolve_reason_text(d)

	var has_plan := d.current_plan != ""
	_delib_plan_k_lbl.visible = has_plan
	_delib_plan_v_lbl.visible = has_plan
	if has_plan:
		_delib_plan_v_lbl.text = d.current_plan

	var has_out := d.last_outcome != ""
	_delib_outcome_k_lbl.visible = has_out
	_delib_outcome_v_lbl.visible = has_out
	if has_out:
		_delib_outcome_v_lbl.text = d.last_outcome

	_update_policy_pool(_policy_dom_bars, d.domestic_probabilities, d.domestic_forecasts, d.domestic_action, false)
	_update_policy_pool(_policy_ext_bars, d.action_probabilities, d.action_forecasts, str(d.chosen_action["key"]), false)
	_update_policy_pool(_policy_pos_bars, d.posture_probabilities, d.posture_forecasts, d.defense_posture, true)


func _resolve_reason_text(d: EvoTypes.Deme) -> String:
	var is_pending := EvoDecisionModel.has_pending_jobs() and d.last_confidence <= 0.001 and d.last_reason == ""
	if is_pending:
		return EvoI18n.t(_lang, "ui.deliberating") + "…"
	if d.last_reason != "":
		return d.last_reason
	var chosen_key := str(d.chosen_action["key"])
	if chosen_key != "none" and d.action_forecasts.has(chosen_key):
		return str(d.action_forecasts[chosen_key])
	if d.domestic_forecasts.has(d.domestic_action):
		return str(d.domestic_forecasts[d.domestic_action])
	return EvoUiStyle.tr_text(_lang, "Evaluación inicial de hábitat.", "Initial habitat evaluation.")


func _update_policy_pool(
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
		var lbl_str := EvoUiStyle.get_defense_posture_label(key, _lang) if is_posture else EvoHudInspectorFormatters.format_action_label(_world_state, _lang, key)
		if is_chosen:
			lbl_str = "★ " + lbl_str
		var forecast := str(forecasts[key]) if forecasts.has(key) else ""
		box.tooltip_text = forecast if forecast != "" else lbl_str
		(w["label"] as Label).text = lbl_str
		(w["label"] as Label).add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT if is_chosen else EvoUiStyle.TEXT_PRIMARY)
		(w["value"] as Label).text = "%d%%" % int(round(prob * 100.0))
		var bar := w["bar"] as ProgressBar
		bar.value = clampf(prob * 100.0, 0.0, 100.0)
		EvoUiStyle.style_progress_bar(bar, EvoUiStyle.ACCENT_BRASS if is_chosen else EvoUiStyle.BORDER_STRONG)
		var sub := w["sub"] as Label
		sub.visible = is_chosen and forecast != ""
		if sub.visible:
			sub.text = forecast


# ==============================================================================
# Signals & Interaction Handlers
# ==============================================================================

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
	var next_id := "" if _highlighted_lineage_id == d.lineage_id else d.lineage_id
	lineage_highlight_requested.emit(next_id)


func _on_rural_chip_pressed(chip: Button) -> void:
	var hex_id := str(chip.get_meta("_hex_id", ""))
	if hex_id != "":
		hex_jump_requested.emit(hex_id, "")


func _on_card_hovered(card: Dictionary) -> void:
	var panel := card["panel"] as PanelContainer
	var accent: Color = card["accent"]
	var is_compact := bool(card["compact"])
	var hov_col := EvoUiStyle.ACCENT_GOLD_BRIGHT if accent == Color.TRANSPARENT else accent.lightened(0.20)
	var hov_box := EvoUiStyle.make_card_panel(8 if is_compact else 10, 5 if is_compact else 8, EvoUiStyle.RADIUS_SM if is_compact else EvoUiStyle.RADIUS_MD, hov_col)
	panel.add_theme_stylebox_override("panel", hov_box)
	var from_h := str(card["from_hex"])
	var to_h := str(card["to_hex"])
	var ev_t := str(card["event_type"])
	if to_h != "":
		relation_hovered.emit(from_h, to_h, ev_t)


func _on_card_unhovered(card: Dictionary) -> void:
	var panel := card["panel"] as PanelContainer
	var accent: Color = card["accent"]
	var is_compact := bool(card["compact"])
	panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(8 if is_compact else 10, 5 if is_compact else 8, EvoUiStyle.RADIUS_SM if is_compact else EvoUiStyle.RADIUS_MD, accent))
	relation_unhovered.emit()


func _on_card_gui_input(event: InputEvent, card: Dictionary) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var from_h := str(card["from_hex"])
			var to_h := str(card["to_hex"])
			var ev_t := str(card["event_type"])
			var reason := str(card["reason"])
			if to_h != "":
				relation_clicked.emit(from_h, to_h, ev_t, reason)


# ==============================================================================
# Concise Reusable Sub-Element Builders
# ==============================================================================

func _make_card(parent: Control, accent: Color = Color.TRANSPARENT) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD, accent))
	parent.add_child(card)
	return card


func _make_card_vbox(card: PanelContainer, sep: int) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", sep)
	card.add_child(vb)
	return vb


func _add_section_title(parent: VBoxContainer) -> Label:
	var lbl := Label.new()
	EvoUiStyle.style_label(lbl, "section")
	parent.add_child(lbl)
	return lbl


func _make_kv_text_row(parent: VBoxContainer) -> Dictionary:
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


func _make_kv_pill_row(parent: VBoxContainer) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)
	parent.add_child(hb)

	var kl := Label.new()
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(kl, "secondary")
	kl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	hb.add_child(kl)

	var pill := EvoUiWidgets.StatusPill.new()
	hb.add_child(pill)
	return {"row": hb, "key": kl, "pill": pill}


func _make_mini_kpi(parent: HBoxContainer) -> Dictionary:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(6, 5, EvoUiStyle.RADIUS_SM))
	parent.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	box.add_child(vb)

	var kl := Label.new()
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.clip_text = true
	kl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(kl, "muted")
	vb.add_child(kl)

	var vl := Label.new()
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EvoUiStyle.style_label(vl, "mono")
	vl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_MD)
	vb.add_child(vl)
	return {"key": kl, "val": vl}


func _make_meter_bar(parent: VBoxContainer, bar_h: float = 7.0) -> Dictionary:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	parent.add_child(vb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)

	var l_lbl := Label.new()
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_lbl.clip_text = true
	l_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(l_lbl, "secondary")
	l_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	hb.add_child(l_lbl)

	var r_lbl := Label.new()
	EvoUiStyle.style_label(r_lbl, "mono")
	r_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	hb.add_child(r_lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, bar_h)
	EvoUiStyle.style_progress_bar(bar, EvoUiStyle.ACCENT_BRASS)
	vb.add_child(bar)
	return {"box": vb, "label": l_lbl, "value": r_lbl, "bar": bar}


func _update_meter_bar(w: Dictionary, label_s: String, val_s: String, pct: float, col: Color) -> void:
	(w["label"] as Label).text = label_s
	(w["value"] as Label).text = val_s
	var bar := w["bar"] as ProgressBar
	bar.value = clampf(pct, 0.0, 100.0)
	EvoUiStyle.style_progress_bar(bar, col)


func _make_policy_bar(parent: VBoxContainer) -> Dictionary:
	var w := _make_meter_bar(parent, 6.0)
	var box := w["box"] as VBoxContainer
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var sub := Label.new()
	sub.visible = false
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(sub, "muted")
	box.add_child(sub)
	w["sub"] = sub
	return w


func _set_children_mouse_ignore(root: Control) -> void:
	for child in root.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_set_children_mouse_ignore(child as Control)
