class_name EvoHudTopBar
extends PanelContainer

signal preset_selected(preset_id: String)
signal matchup_changed(strategy_a_id: String, strategy_b_id: String)
signal matchup_reset_requested()
signal matchup_popover_toggled(is_open: bool)
signal notebook_requested()
signal tree_requested()
signal diplomacy_requested()
signal lab_requested()
signal settings_toggled()

const PRESET_LIST: Array[String] = [
	"preset-rift-savanna",
	"preset-darwin-archipelago",
	"preset-finite-island",
	"preset-four-realms"
]

const BASE_STRATEGY_ORDER: Array[String] = [
	"strat-cooperation",
	"strat-expansion",
	"strat-trade",
	"strat-war",
	"strat-innovation"
]

# Public references exposed via EvoMainHud for external & test access
var preset_option: OptionButton
var strategy_a_swatch: ColorRect
var strategy_a_option: OptionButton
var strategy_b_swatch: ColorRect
var strategy_b_option: OptionButton
var matchup_reset_button: Button
var settings_button: Button

var _lang: String = "es"
var _last_state: EvoTypes.WorldState = null
var _suppress_strategy_signal: bool = false
var _last_preset_key: String = ""

var _center_slot: HBoxContainer
var _matchup_chip_btn: Button
var _chip_duel_box: HBoxContainer
var _chip_dot_a: ColorRect
var _chip_lbl_a: Label
var _chip_vs_lbl: Label
var _chip_dot_b: ColorRect
var _chip_lbl_b: Label
var _chip_four_box: HBoxContainer
var _chip_four_lbl: Label

var _matchup_popover: PanelContainer
var _popover_header_lbl: Label
var _popover_duel_box: VBoxContainer
var _popover_four_lbl: Label
var _model_a_lbl: Label
var _model_b_lbl: Label
var _popover_close_btn: Button

var _weather_pill: PanelContainer
var _weather_glyph: EvoUiWidgets.VectorGlyph
var _weather_phase_lbl: Label
var _weather_phase_sep: Label
var _gen_label: Label
var _sea_label: Label
var _last_weather_pill_key: String = ""
var _thinking_pill: PanelContainer
var _thinking_lbl: Label
var _pressure_pill: PanelContainer
var _pressure_lbl: Label
var _pressure_bar: ProgressBar

var _modal_nav: Dictionary = {} # key -> {"btn": Button, "lbl": Label}


func setup(stats_strip: EvoHudStatsStrip, lang: String = "es") -> void:
	_lang = lang
	if preset_option != null:
		set_language(lang)
		return

	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = 12
	offset_right = -12
	offset_top = 10
	offset_bottom = 56
	z_index = 20
	add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(8, 6, EvoUiStyle.RADIUS_LG))

	var root_hb := HBoxContainer.new()
	root_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	root_hb.add_theme_constant_override("separation", 6)
	add_child(root_hb)

	_build_left_cluster(root_hb)

	_center_slot = HBoxContainer.new()
	_center_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_slot.alignment = BoxContainer.ALIGNMENT_CENTER
	root_hb.add_child(_center_slot)
	if stats_strip != null:
		_center_slot.add_child(stats_strip)

	_build_right_cluster(root_hb)
	_build_matchup_popover()
	set_language(lang)


func get_matchup_popover() -> PanelContainer:
	return _matchup_popover


func set_matchup_open(open: bool) -> void:
	if _matchup_popover == null or _matchup_popover.visible == open:
		return
	_matchup_popover.visible = open
	EvoUiStyle.style_button(_matchup_chip_btn, "active" if open else "secondary")


func is_matchup_open() -> bool:
	return _matchup_popover != null and _matchup_popover.visible


func set_settings_active(active: bool) -> void:
	if settings_button != null:
		EvoUiWidgets.set_icon_button_variant(settings_button, "active" if active else "ghost")


func set_settings_tooltip(tip: String) -> void:
	if settings_button != null:
		settings_button.tooltip_text = tip


func set_thinking_progress(done: int, total: int, active: bool) -> void:
	if _thinking_pill == null:
		return
	if active and total > 0:
		_thinking_pill.visible = true
		_thinking_lbl.text = "🧠 %d/%d" % [done, total]
		_thinking_pill.tooltip_text = EvoI18n.t(_lang, "ui.deliberating")
	else:
		_thinking_pill.visible = false


func set_language(lang: String) -> void:
	_lang = lang
	_rebuild_preset_items()
	_update_static_texts()
	if _last_state != null:
		refresh_strategies(_last_state, _lang)
		refresh(_last_state, _lang)


func refresh(state: EvoTypes.WorldState, lang: String) -> void:
	_last_state = state
	_lang = lang
	if state == null or preset_option == null:
		return

	_rebuild_preset_items()
	if strategy_a_option.item_count != state.strategies_catalog.size():
		refresh_strategies(state, lang)
	else:
		_update_matchup_model_labels(state)

	var year_num := int(state.generation / 2) + 1
	_gen_label.text = EvoUiStyle.tr_text(
		lang,
		"A%d · G%d" % [year_num, state.generation],
		"Y%d · G%d" % [year_num, state.generation]
	)
	var sea_pct := int(round(state.sea_level * 100.0))
	_sea_label.text = "%d%%" % sea_pct

	var w_visual := _weather_visual(state.weather_phase)
	var w_col: Color = w_visual["color"] as Color
	_weather_glyph.set_glyph(str(w_visual["glyph"]), w_col, 14.0)

	var is_special_weather := state.weather_phase != "normal"
	_weather_phase_lbl.visible = is_special_weather
	_weather_phase_sep.visible = is_special_weather
	if is_special_weather:
		var short_w := EvoI18n.t(lang, "weather.short." + state.weather_phase)
		_weather_phase_lbl.text = "%s %dt" % [short_w, maxi(1, state.weather_turns_left)]
		_weather_phase_lbl.add_theme_color_override("font_color", w_col.lightened(0.28))
	if _last_weather_pill_key != state.weather_phase:
		_last_weather_pill_key = state.weather_phase
		var pill_box := EvoUiStyle.make_card_panel(6, 3, EvoUiStyle.RADIUS_MD, w_col) if is_special_weather else EvoUiStyle.make_card_panel(6, 3, EvoUiStyle.RADIUS_MD)
		_weather_pill.add_theme_stylebox_override("panel", pill_box)

	var season_lbl := EvoI18n.t(lang, "top.season." + state.season)
	var cur_w := EvoI18n.t(lang, "weather." + state.weather_phase)
	var cur_eff := EvoI18n.t(lang, "weather.effect." + state.weather_phase)
	var nxt_w := EvoI18n.t(lang, "weather." + state.next_weather_phase)
	_weather_pill.tooltip_text = "%s · %s (%s)\n%s\n%s: %d%%" % [
		season_lbl,
		cur_w,
		cur_eff,
		EvoI18n.t(lang, "weather.forecast", {"next": nxt_w, "turns": str(state.weather_turns_left)}),
		EvoI18n.t(lang, "tool.sea_level"),
		sea_pct
	]

	if state.unlimited_pressure_mode:
		_pressure_lbl.text = "⚡ ∞"
		_pressure_bar.value = 100.0
		EvoUiStyle.style_progress_bar(_pressure_bar, EvoUiStyle.ACCENT_GOLD_BRIGHT)
		_pressure_pill.tooltip_text = "%s: %s" % [
			EvoI18n.t(lang, "top.pressure_points"),
			EvoI18n.t(lang, "top.unlimited")
		]
	else:
		_pressure_lbl.text = "⚡ %d" % state.selective_pressure_points
		_pressure_bar.value = clampf(float(state.selective_pressure_points), 0.0, 100.0)
		var p_col := EvoUiStyle.STATUS_OK if state.selective_pressure_points >= 40 else EvoUiStyle.ACCENT_BRASS
		EvoUiStyle.style_progress_bar(_pressure_bar, p_col)
		_pressure_pill.tooltip_text = "%s: %d (+%d/g)" % [
			EvoI18n.t(lang, "top.pressure_points"),
			state.selective_pressure_points,
			state.selective_pressure_regen_per_turn
		]


func refresh_strategies(state: EvoTypes.WorldState, lang: String) -> void:
	_last_state = state
	_lang = lang
	if strategy_a_option == null or strategy_b_option == null:
		return

	var is_four_realms := state != null and state.preset_id == "preset-four-realms"
	_chip_duel_box.visible = not is_four_realms
	_chip_four_box.visible = is_four_realms
	_popover_duel_box.visible = not is_four_realms
	_popover_four_lbl.visible = is_four_realms
	_chip_four_lbl.text = EvoUiStyle.tr_text(lang, "4 Reinos ▾", "4 Realms ▾")
	_popover_four_lbl.text = EvoUiStyle.tr_text(
		lang,
		"Cuatro reinos multipolares con doctrinas fijas rodean la cuenca central.",
		"Four multipolar realms with distinct doctrines surround the central basin."
	)
	_popover_header_lbl.text = (
		EvoUiStyle.tr_text(lang, "4 Reinos Multipolares", "4 Multipolar Realms")
		if is_four_realms
		else EvoI18n.t(lang, "legend_strategies")
	)

	if state == null or state.strategies_catalog.is_empty():
		return

	var ordered_ids: Array[String] = []
	for base_id in BASE_STRATEGY_ORDER:
		if state.strategies_catalog.has(base_id):
			ordered_ids.append(base_id)

	var extra_ids: Array[String] = []
	for sid in state.strategies_catalog.keys():
		var s_str := str(sid)
		if not ordered_ids.has(s_str):
			extra_ids.append(s_str)
	extra_ids.sort()
	for extra_id in extra_ids:
		ordered_ids.append(extra_id)

	_suppress_strategy_signal = true
	strategy_a_option.clear()
	strategy_b_option.clear()

	var idx_a := 0
	var idx_b := mini(1, ordered_ids.size() - 1)
	for i in range(ordered_ids.size()):
		var sid := ordered_ids[i]
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[sid]
		var item_lbl := EvoI18n.strategy_name(lang, strat)
		strategy_a_option.add_item(item_lbl, i)
		strategy_a_option.set_item_metadata(i, sid)
		strategy_b_option.add_item(item_lbl, i)
		strategy_b_option.set_item_metadata(i, sid)
		if sid == state.strategy_a_id:
			idx_a = i
		if sid == state.strategy_b_id:
			idx_b = i

	strategy_a_option.select(idx_a)
	strategy_b_option.select(idx_b)
	_suppress_strategy_signal = false

	var strat_a: EvoTypes.StrategyDef = state.strategies_catalog[ordered_ids[idx_a]]
	var strat_b: EvoTypes.StrategyDef = state.strategies_catalog[ordered_ids[idx_b]]
	var col_a := Color.from_string(strat_a.color, EvoUiStyle.FACTION_SLOT_COLORS["A"])
	var col_b := Color.from_string(strat_b.color, EvoUiStyle.FACTION_SLOT_COLORS["B"])
	strategy_a_swatch.color = col_a
	strategy_b_swatch.color = col_b
	_chip_dot_a.color = col_a
	_chip_dot_b.color = col_b
	var name_a := EvoI18n.strategy_name(lang, strat_a)
	var name_b := EvoI18n.strategy_name(lang, strat_b)
	_chip_lbl_a.text = name_a.split(" ")[0]
	_chip_lbl_b.text = name_b.split(" ")[0]
	_matchup_chip_btn.tooltip_text = (
		EvoUiStyle.tr_text(lang, "4 Reinos Multipolares — clic para reiniciar", "4 Multipolar Realms — click to reset")
		if is_four_realms
		else "%s vs %s\n%s" % [name_a, name_b, EvoUiStyle.tr_text(lang, "Clic para configurar el duelo", "Click to configure duel")]
	)
	_update_matchup_model_labels(state)


func _build_left_cluster(parent: HBoxContainer) -> void:
	var left_hb := HBoxContainer.new()
	left_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_hb.add_theme_constant_override("separation", 5)
	parent.add_child(left_hb)

	preset_option = OptionButton.new()
	preset_option.custom_minimum_size = Vector2(150, 30)
	preset_option.fit_to_longest_item = false
	preset_option.clip_text = true
	preset_option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_option_button(preset_option)
	preset_option.item_selected.connect(_on_preset_item_selected)
	left_hb.add_child(preset_option)

	var chip_wrap := PanelContainer.new()
	chip_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip_wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	left_hb.add_child(chip_wrap)

	_matchup_chip_btn = Button.new()
	_matchup_chip_btn.custom_minimum_size = Vector2(0, 30)
	EvoUiStyle.style_button(_matchup_chip_btn, "secondary")
	_matchup_chip_btn.pressed.connect(_on_matchup_chip_pressed)
	chip_wrap.add_child(_matchup_chip_btn)

	var chip_margin := MarginContainer.new()
	chip_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_margin.add_theme_constant_override("margin_left", 7)
	chip_margin.add_theme_constant_override("margin_right", 7)
	chip_margin.add_theme_constant_override("margin_top", 4)
	chip_margin.add_theme_constant_override("margin_bottom", 4)
	chip_wrap.add_child(chip_margin)

	var chip_stack := HBoxContainer.new()
	chip_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	chip_margin.add_child(chip_stack)

	_chip_duel_box = HBoxContainer.new()
	_chip_duel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_duel_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_chip_duel_box.add_theme_constant_override("separation", 4)
	chip_stack.add_child(_chip_duel_box)

	_chip_dot_a = _make_swatch(7, EvoUiStyle.FACTION_SLOT_COLORS["A"])
	_chip_duel_box.add_child(_chip_dot_a)

	_chip_lbl_a = Label.new()
	EvoUiStyle.style_label(_chip_lbl_a, "secondary")
	_chip_lbl_a.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_chip_lbl_a.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	_chip_lbl_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_duel_box.add_child(_chip_lbl_a)

	_chip_vs_lbl = Label.new()
	_chip_vs_lbl.text = "vs"
	EvoUiStyle.style_label(_chip_vs_lbl, "muted")
	_chip_vs_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_duel_box.add_child(_chip_vs_lbl)

	_chip_dot_b = _make_swatch(7, EvoUiStyle.FACTION_SLOT_COLORS["B"])
	_chip_duel_box.add_child(_chip_dot_b)

	_chip_lbl_b = Label.new()
	EvoUiStyle.style_label(_chip_lbl_b, "secondary")
	_chip_lbl_b.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_chip_lbl_b.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	_chip_lbl_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_duel_box.add_child(_chip_lbl_b)

	var caret_lbl := Label.new()
	caret_lbl.text = "▾"
	EvoUiStyle.style_label(caret_lbl, "muted")
	caret_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_duel_box.add_child(caret_lbl)

	_chip_four_box = HBoxContainer.new()
	_chip_four_box.visible = false
	_chip_four_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_four_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_chip_four_box.add_theme_constant_override("separation", 3)
	chip_stack.add_child(_chip_four_box)

	for sl in EvoHudStatsStrip.SLOT_ORDER:
		_chip_four_box.add_child(_make_swatch(5, EvoUiStyle.FACTION_SLOT_COLORS[sl] as Color))

	_chip_four_lbl = Label.new()
	EvoUiStyle.style_label(_chip_four_lbl, "secondary")
	_chip_four_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_chip_four_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	_chip_four_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_four_box.add_child(_chip_four_lbl)


func _build_right_cluster(parent: HBoxContainer) -> void:
	var right_hb := HBoxContainer.new()
	right_hb.alignment = BoxContainer.ALIGNMENT_END
	right_hb.add_theme_constant_override("separation", 4)
	parent.add_child(right_hb)

	# Weather / Season / Sea-Level Pill
	_weather_pill = PanelContainer.new()
	_weather_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weather_pill.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(6, 3, EvoUiStyle.RADIUS_MD))
	right_hb.add_child(_weather_pill)

	var w_hb := HBoxContainer.new()
	w_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	w_hb.add_theme_constant_override("separation", 4)
	w_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_pill.add_child(w_hb)

	_weather_glyph = EvoUiWidgets.VectorGlyph.new("weather_sun", EvoUiStyle.ACCENT_GOLD_BRIGHT, 14.0)
	w_hb.add_child(_weather_glyph)

	_weather_phase_lbl = Label.new()
	_weather_phase_lbl.visible = false
	EvoUiStyle.style_label(_weather_phase_lbl, "secondary")
	_weather_phase_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_weather_phase_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_weather_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_hb.add_child(_weather_phase_lbl)

	_weather_phase_sep = Label.new()
	_weather_phase_sep.text = "·"
	_weather_phase_sep.visible = false
	EvoUiStyle.style_label(_weather_phase_sep, "muted")
	_weather_phase_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_hb.add_child(_weather_phase_sep)

	_gen_label = Label.new()
	_gen_label.text = "A1 · G0"
	EvoUiStyle.style_label(_gen_label, "mono")
	_gen_label.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	_gen_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_hb.add_child(_gen_label)

	var sea_sep := Label.new()
	sea_sep.text = "·"
	EvoUiStyle.style_label(sea_sep, "muted")
	sea_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_hb.add_child(sea_sep)

	_sea_label = Label.new()
	_sea_label.text = "12%"
	EvoUiStyle.style_label(_sea_label, "mono")
	_sea_label.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_sea_label.add_theme_color_override("font_color", EvoUiStyle.STATUS_INFO)
	_sea_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_hb.add_child(_sea_label)

	# Live AI Thinking Pill (visible only while Ollama deliberates)
	_thinking_pill = PanelContainer.new()
	_thinking_pill.visible = false
	_thinking_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_thinking_pill.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(EvoUiStyle.STATUS_WARN, 0.78, 6, 3))
	right_hb.add_child(_thinking_pill)

	_thinking_lbl = Label.new()
	EvoUiStyle.style_label(_thinking_lbl, "mono")
	_thinking_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_thinking_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	_thinking_pill.add_child(_thinking_lbl)

	# Selective Pressure / Mana Pill
	_pressure_pill = PanelContainer.new()
	_pressure_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pressure_pill.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(6, 3, EvoUiStyle.RADIUS_MD))
	right_hb.add_child(_pressure_pill)

	var p_hb := HBoxContainer.new()
	p_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	p_hb.add_theme_constant_override("separation", 4)
	p_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pressure_pill.add_child(p_hb)

	_pressure_lbl = Label.new()
	_pressure_lbl.text = "⚡ 30"
	EvoUiStyle.style_label(_pressure_lbl, "mono")
	_pressure_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_pressure_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	_pressure_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_hb.add_child(_pressure_lbl)

	_pressure_bar = ProgressBar.new()
	_pressure_bar.min_value = 0.0
	_pressure_bar.max_value = 100.0
	_pressure_bar.value = 30.0
	_pressure_bar.show_percentage = false
	_pressure_bar.custom_minimum_size = Vector2(44, 6)
	_pressure_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pressure_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	EvoUiStyle.style_progress_bar(_pressure_bar, EvoUiStyle.ACCENT_BRASS)
	p_hb.add_child(_pressure_bar)

	var div1 := VSeparator.new()
	right_hb.add_child(div1)

	# 4 Crisp Modal Shortcut Buttons
	_modal_nav["journal"] = _add_nav_button(right_hb, "journal", func() -> void: notebook_requested.emit())
	_modal_nav["tree"] = _add_nav_button(right_hb, "tree", func() -> void: tree_requested.emit())
	_modal_nav["diplomacy"] = _add_nav_button(right_hb, "diplomacy", func() -> void: diplomacy_requested.emit())
	_modal_nav["forge"] = _add_nav_button(right_hb, "forge", func() -> void: lab_requested.emit())

	var div2 := VSeparator.new()
	right_hb.add_child(div2)

	settings_button = EvoUiWidgets.make_icon_button("gear", "", "ghost", 15.0, Vector2(28, 30))
	settings_button.pressed.connect(func() -> void: settings_toggled.emit())
	right_hb.add_child(settings_button)


func _build_matchup_popover() -> void:
	_matchup_popover = PanelContainer.new()
	_matchup_popover.visible = false
	_matchup_popover.anchor_left = 0.0
	_matchup_popover.anchor_right = 0.0
	_matchup_popover.anchor_top = 0.0
	_matchup_popover.anchor_bottom = 0.0
	_matchup_popover.offset_left = 12
	_matchup_popover.offset_right = 424
	_matchup_popover.offset_top = 64
	_matchup_popover.offset_bottom = 246
	_matchup_popover.z_index = 32
	_matchup_popover.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(14, 12, EvoUiStyle.RADIUS_LG))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_matchup_popover.add_child(vb)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 6)
	vb.add_child(hdr_row)

	_popover_header_lbl = Label.new()
	_popover_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_popover_header_lbl, "title")
	hdr_row.add_child(_popover_header_lbl)

	_popover_close_btn = Button.new()
	_popover_close_btn.text = "×"
	_popover_close_btn.custom_minimum_size = Vector2(26, 26)
	EvoUiStyle.style_button(_popover_close_btn, "ghost")
	_popover_close_btn.pressed.connect(func() -> void:
		set_matchup_open(false)
		matchup_popover_toggled.emit(false)
	)
	hdr_row.add_child(_popover_close_btn)

	_popover_duel_box = VBoxContainer.new()
	_popover_duel_box.add_theme_constant_override("separation", 8)
	vb.add_child(_popover_duel_box)

	var row_a := _build_strategy_row("A", EvoUiStyle.FACTION_SLOT_COLORS["A"])
	strategy_a_swatch = row_a["swatch"] as ColorRect
	strategy_a_option = row_a["option"] as OptionButton
	_model_a_lbl = row_a["model_lbl"] as Label
	_popover_duel_box.add_child(row_a["container"] as Control)

	var row_b := _build_strategy_row("B", EvoUiStyle.FACTION_SLOT_COLORS["B"])
	strategy_b_swatch = row_b["swatch"] as ColorRect
	strategy_b_option = row_b["option"] as OptionButton
	_model_b_lbl = row_b["model_lbl"] as Label
	_popover_duel_box.add_child(row_b["container"] as Control)

	_popover_four_lbl = Label.new()
	_popover_four_lbl.visible = false
	_popover_four_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_popover_four_lbl, "secondary")
	vb.add_child(_popover_four_lbl)

	var foot_row := HBoxContainer.new()
	foot_row.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(foot_row)

	matchup_reset_button = Button.new()
	matchup_reset_button.custom_minimum_size = Vector2(0, 30)
	EvoUiStyle.style_button(matchup_reset_button, "primary")
	matchup_reset_button.pressed.connect(func() -> void:
		set_matchup_open(false)
		matchup_popover_toggled.emit(false)
		matchup_reset_requested.emit()
	)
	foot_row.add_child(matchup_reset_button)


func _build_strategy_row(slot_tag: String, default_col: Color) -> Dictionary:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 3)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	row.add_child(top)

	var sw := _make_swatch(12, default_col)
	top.add_child(sw)

	var tag_lbl := Label.new()
	tag_lbl.text = slot_tag
	tag_lbl.custom_minimum_size = Vector2(16, 0)
	EvoUiStyle.style_label(tag_lbl, "mono")
	tag_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	top.add_child(tag_lbl)

	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.custom_minimum_size = Vector2(0, 30)
	opt.fit_to_longest_item = false
	opt.clip_text = true
	opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_option_button(opt)
	opt.item_selected.connect(_on_strategy_option_selected)
	top.add_child(opt)

	var model_lbl := Label.new()
	EvoUiStyle.style_label(model_lbl, "mono")
	model_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	model_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MUTED)
	model_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(model_lbl)

	return {"container": row, "swatch": sw, "option": opt, "model_lbl": model_lbl}


func _add_nav_button(parent: HBoxContainer, glyph_name: String, cb: Callable) -> Dictionary:
	var wrap := PanelContainer.new()
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(wrap)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 30)
	EvoUiStyle.style_button(btn, "ghost")
	btn.pressed.connect(cb)
	wrap.add_child(btn)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	wrap.add_child(margin)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 4)
	margin.add_child(hb)

	var glyph := EvoUiWidgets.VectorGlyph.new(glyph_name, EvoUiStyle.TEXT_SECONDARY, 13.0)
	hb.add_child(glyph)

	var lbl := Label.new()
	EvoUiStyle.style_label(lbl, "secondary")
	lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)

	return {"btn": btn, "lbl": lbl, "glyph": glyph}


func _rebuild_preset_items() -> void:
	if preset_option == null:
		return
	var current_pid := _last_state.preset_id if _last_state != null else ""
	var preset_key := "%s:%s" % [_lang, current_pid]
	if _last_preset_key == preset_key and preset_option.item_count == PRESET_LIST.size():
		return
	_last_preset_key = preset_key
	var prev_sel := maxi(0, preset_option.selected)
	preset_option.clear()
	for i in range(PRESET_LIST.size()):
		var pid := PRESET_LIST[i]
		preset_option.add_item(EvoI18n.t(_lang, "preset." + pid + ".name"), i)
		preset_option.set_item_metadata(i, pid)
	var idx := PRESET_LIST.find(current_pid)
	if idx >= 0:
		preset_option.select(idx)
	elif prev_sel < preset_option.item_count:
		preset_option.select(prev_sel)
	preset_option.tooltip_text = EvoI18n.t(_lang, "top.new_world")


func _update_static_texts() -> void:
	if _modal_nav.is_empty():
		return
	(_modal_nav["journal"]["lbl"] as Label).text = EvoUiStyle.tr_text(_lang, "Diario", "Journal")
	(_modal_nav["journal"]["btn"] as Button).tooltip_text = EvoI18n.t(_lang, "tool.chronicle")
	(_modal_nav["tree"]["lbl"] as Label).text = EvoI18n.t(_lang, "tool.phylo_tree")
	(_modal_nav["tree"]["btn"] as Button).tooltip_text = EvoI18n.t(_lang, "tool.phylo_tree")
	(_modal_nav["diplomacy"]["lbl"] as Label).text = EvoI18n.t(_lang, "diplomacy.btn")
	(_modal_nav["diplomacy"]["btn"] as Button).tooltip_text = "%s (G)" % EvoI18n.t(_lang, "diplomacy.title")
	(_modal_nav["forge"]["lbl"] as Label).text = EvoUiStyle.tr_text(_lang, "Forja", "Forge")
	(_modal_nav["forge"]["btn"] as Button).tooltip_text = EvoI18n.t(_lang, "tool.catalog_lab")
	matchup_reset_button.text = EvoUiStyle.tr_text(_lang, "Reiniciar Duelo (Gen 0)", "Reset Duel (Gen 0)")
	matchup_reset_button.tooltip_text = EvoI18n.t(_lang, "hud_matchup_reset_tip")


func _update_matchup_model_labels(state: EvoTypes.WorldState) -> void:
	var model_a := EvoUserSettings.get_active_model("A")
	var model_b := EvoUserSettings.get_active_model("B")
	_model_a_lbl.text = "%s: %s" % [EvoUiStyle.tr_text(_lang, "Modelo", "Model"), model_a]
	_model_b_lbl.text = "%s: %s" % [EvoUiStyle.tr_text(_lang, "Modelo", "Model"), model_b]
	if state.strategies_catalog.has(state.strategy_a_id):
		strategy_a_option.tooltip_text = _build_strategy_tooltip(state, state.strategies_catalog[state.strategy_a_id], _lang, model_a)
	if state.strategies_catalog.has(state.strategy_b_id):
		strategy_b_option.tooltip_text = _build_strategy_tooltip(state, state.strategies_catalog[state.strategy_b_id], _lang, model_b)


func _on_preset_item_selected(index: int) -> void:
	var pid := str(preset_option.get_item_metadata(index))
	preset_selected.emit(pid)


func _on_matchup_chip_pressed() -> void:
	var next_open := not is_matchup_open()
	set_matchup_open(next_open)
	matchup_popover_toggled.emit(next_open)


func _on_strategy_option_selected(_index: int) -> void:
	if _suppress_strategy_signal or strategy_a_option == null or strategy_b_option == null:
		return
	var sel_a := maxi(0, strategy_a_option.selected)
	var sel_b := maxi(0, strategy_b_option.selected)
	var strat_a_id := str(strategy_a_option.get_item_metadata(sel_a)) if strategy_a_option.item_count > 0 else EvoCatalog.DEFAULT_STRATEGY_A_ID
	var strat_b_id := str(strategy_b_option.get_item_metadata(sel_b)) if strategy_b_option.item_count > 0 else EvoCatalog.DEFAULT_STRATEGY_B_ID
	matchup_changed.emit(strat_a_id, strat_b_id)


static func _make_swatch(sz: int, col: Color) -> ColorRect:
	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(sz, sz)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = col
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sw


static func _weather_visual(phase: String) -> Dictionary:
	match phase:
		"wet_bloom":
			return {"glyph": "weather_rain", "color": EvoUiStyle.STATUS_INFO}
		"drought":
			return {"glyph": "weather_drought", "color": EvoUiStyle.STATUS_WARN}
		"frost":
			return {"glyph": "weather_frost", "color": Color("#93C5FD")}
	return {"glyph": "weather_sun", "color": EvoUiStyle.ACCENT_GOLD_BRIGHT}


static func _build_strategy_tooltip(
	state: EvoTypes.WorldState,
	strat: EvoTypes.StrategyDef,
	lang: String,
	model_tag: String
) -> String:
	var s_name := EvoI18n.strategy_name(lang, strat)
	var s_desc := EvoI18n.strategy_description(lang, strat)
	var model_line := "%s: %s" % [EvoUiStyle.tr_text(lang, "Modelo Ollama", "Ollama Model"), model_tag]
	var trait_names: Array[String] = []
	for tid in strat.biological_trait_ids:
		if state.traits_catalog.has(tid):
			trait_names.append(EvoI18n.trait_name(lang, state.traits_catalog[tid]))
	for tid in strat.cultural_trait_ids:
		if state.traits_catalog.has(tid):
			trait_names.append(EvoI18n.trait_name(lang, state.traits_catalog[tid]))
	if trait_names.is_empty():
		return "%s\n%s\n%s" % [s_name, model_line, s_desc]
	return "%s\n%s\n%s\n%s: %s" % [
		s_name,
		model_line,
		s_desc,
		EvoI18n.t(lang, "lab_strat_traits"),
		", ".join(trait_names)
	]
