class_name EvoHudTopBar
extends RefCounted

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


class SeasonTidePortrait extends Control:
	var is_wet_warm: bool = true
	var sea_level_ratio: float = 0.12

	func _init() -> void:
		clip_contents = true

	func set_state(p_wet_warm: bool, p_sea_level: float) -> void:
		if is_wet_warm != p_wet_warm or not is_equal_approx(sea_level_ratio, p_sea_level):
			is_wet_warm = p_wet_warm
			sea_level_ratio = clampf(p_sea_level, 0.0, 0.60)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 10.0 or r.size.y < 10.0:
			return
		var sc := clampf(minf(r.size.x, r.size.y) / 72.0, 0.52, 1.0)
		var sky_top := Color("#7dd3fc") if is_wet_warm else Color("#334155")
		var sky_bot := Color("#fef08a") if is_wet_warm else Color("#94a3b8")
		var steps := 10
		for i in range(steps):
			var t := float(i) / float(steps)
			var y0 := r.size.y * t
			var h0 := r.size.y / float(steps) + 1.0
			draw_rect(Rect2(0, y0, r.size.x, h0), sky_top.lerp(sky_bot, t), true)

		if is_wet_warm:
			var sun_c := Vector2(r.size.x * 0.72, r.size.y * 0.24)
			draw_circle(sun_c, 12.0 * sc, Color(1.0, 0.85, 0.25, 0.35))
			draw_circle(sun_c, 8.0 * sc, Color("#f59e0b"))
			draw_circle(sun_c, 5.5 * sc, Color("#fef08a"))
		else:
			var moon_c := Vector2(r.size.x * 0.74, r.size.y * 0.22)
			draw_circle(moon_c, 7.0 * sc, Color("#e2e8f0"))
			draw_circle(moon_c + Vector2(2.2 * sc, -1.3 * sc), 5.5 * sc, sky_top)
			for fx in [0.18, 0.36, 0.56, 0.78, 0.28, 0.66]:
				var sx := r.size.x * float(fx)
				var sy := float(int(sx * 1.7) % int(maxf(12.0, r.size.y * 0.50))) + 4.0
				draw_rect(Rect2(sx, sy, 2, 2), Color("#f8fafc"), true)

		var water_frac := clampf(0.18 + sea_level_ratio * 0.55, 0.14, 0.48)
		var water_h := r.size.y * water_frac
		var water_y := r.size.y - water_h

		var hill_back := Color("#15803d") if is_wet_warm else Color("#64748b")
		var hill_front := Color("#22c55e") if is_wet_warm else Color("#cbd5e1")
		var horizon_y := minf(r.size.y * 0.52, water_y - 4.0)
		var back_poly := PackedVector2Array([
			Vector2(0.0, water_y),
			Vector2(0.0, horizon_y + 3.0 * sc),
			Vector2(r.size.x * 0.26, horizon_y - 3.0 * sc),
			Vector2(r.size.x * 0.54, horizon_y + 2.0 * sc),
			Vector2(r.size.x * 0.78, horizon_y - 2.0 * sc),
			Vector2(r.size.x, horizon_y + 2.5 * sc),
			Vector2(r.size.x, water_y),
		])
		draw_colored_polygon(back_poly, hill_back)
		var front_poly := PackedVector2Array([
			Vector2(0.0, water_y),
			Vector2(0.0, horizon_y + 5.5 * sc),
			Vector2(r.size.x * 0.36, horizon_y + 1.0 * sc),
			Vector2(r.size.x * 0.66, horizon_y + 4.0 * sc),
			Vector2(r.size.x, horizon_y + 1.5 * sc),
			Vector2(r.size.x, water_y),
		])
		draw_colored_polygon(front_poly, hill_front)

		var tx := r.size.x * 0.32
		var ty := horizon_y - 0.5
		draw_rect(Rect2(tx - 1.0, ty - 2.5 * sc, 2.0, 4.5 * sc), Color("#5c3218"), true)
		draw_circle(Vector2(tx, ty - 4.0 * sc), maxf(2.2, 3.4 * sc), Color("#166534") if is_wet_warm else Color("#f1f5f9"))

		var sea_col := Color("#0284c7") if is_wet_warm else Color("#1e3a8a")
		var foam_col := Color("#7dd3fc") if is_wet_warm else Color("#bae6fd")
		draw_rect(Rect2(0, water_y, r.size.x, water_h), sea_col, true)
		draw_rect(Rect2(0, water_y, r.size.x, 1.5), foam_col, true)

		draw_rect(r, EvoUiStyle.COLOR_WOOD_DARK, false, 1.0)
		for corner in [Vector2(2, 2), Vector2(r.size.x - 4, 2), Vector2(2, r.size.y - 4), Vector2(r.size.x - 4, r.size.y - 4)]:
			draw_rect(Rect2(corner, Vector2(2, 2)), EvoUiStyle.COLOR_GOLD_BRIGHT, true)


static func build_top_left_valley_sign_and_medallions(hud: Control) -> void:
	var sign_frame := PanelContainer.new()
	sign_frame.anchor_left = 0.0
	sign_frame.anchor_right = 0.0
	sign_frame.anchor_top = 0.0
	sign_frame.anchor_bottom = 0.0
	sign_frame.offset_left = 8
	sign_frame.offset_right = 336
	sign_frame.offset_top = 8
	sign_frame.offset_bottom = 96
	sign_frame.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(4))
	hud.add_child(sign_frame)

	var sign_vbox := VBoxContainer.new()
	sign_vbox.add_theme_constant_override("separation", 3)
	sign_frame.add_child(sign_vbox)

	# Row 1: World Preset Selector + Compact Save/Load Buttons
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 3)
	sign_vbox.add_child(preset_row)

	hud._preset_option = OptionButton.new()
	hud._preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._preset_option.fit_to_longest_item = false
	hud._preset_option.clip_text = true
	hud._preset_option.add_theme_font_size_override("font_size", 10)
	hud._preset_option.item_selected.connect(hud._on_preset_selected)
	preset_row.add_child(hud._preset_option)

	hud._export_btn = Button.new()
	hud._export_btn.custom_minimum_size = Vector2(24, 22)
	hud._export_btn.add_theme_font_size_override("font_size", 10)
	hud._export_btn.pressed.connect(hud._on_export_pressed)
	preset_row.add_child(hud._export_btn)

	hud._import_btn = Button.new()
	hud._import_btn.custom_minimum_size = Vector2(24, 22)
	hud._import_btn.add_theme_font_size_override("font_size", 10)
	hud._import_btn.pressed.connect(hud._on_import_pressed)
	preset_row.add_child(hud._import_btn)

	# Row 2A: 1v1 Strategy Matchup Selector Panel
	hud._matchup_card = PanelContainer.new()
	hud._matchup_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(EvoUiStyle.COLOR_PARCHMENT_ALT, EvoUiStyle.COLOR_GOLD_BEVEL, 3))
	sign_vbox.add_child(hud._matchup_card)

	var matchup_row := HBoxContainer.new()
	matchup_row.add_theme_constant_override("separation", 3)
	hud._matchup_card.add_child(matchup_row)

	var sw_a := ColorRect.new()
	sw_a.custom_minimum_size = Vector2(10, 10)
	sw_a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw_a.color = Color("#10B981")
	matchup_row.add_child(sw_a)

	var opt_a := OptionButton.new()
	opt_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_a.fit_to_longest_item = false
	opt_a.clip_text = true
	opt_a.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt_a.add_theme_font_size_override("font_size", 10)
	opt_a.item_selected.connect(hud._on_strategy_option_selected)
	matchup_row.add_child(opt_a)

	var vs_lbl := Label.new()
	vs_lbl.text = "⚔️"
	vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_lbl.add_theme_font_size_override("font_size", 10)
	matchup_row.add_child(vs_lbl)

	var sw_b := ColorRect.new()
	sw_b.custom_minimum_size = Vector2(10, 10)
	sw_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw_b.color = Color("#EF4444")
	matchup_row.add_child(sw_b)

	var opt_b := OptionButton.new()
	opt_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_b.fit_to_longest_item = false
	opt_b.clip_text = true
	opt_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt_b.add_theme_font_size_override("font_size", 10)
	opt_b.item_selected.connect(hud._on_strategy_option_selected)
	matchup_row.add_child(opt_b)

	var reset_btn := Button.new()
	reset_btn.text = "🔄"
	reset_btn.custom_minimum_size = Vector2(24, 20)
	reset_btn.add_theme_font_size_override("font_size", 10)
	reset_btn.pressed.connect(hud._on_matchup_reset_pressed)
	matchup_row.add_child(reset_btn)

	hud.strategy_a_swatch = sw_a
	hud.strategy_a_option = opt_a
	hud.matchup_vs_label = vs_lbl
	hud.strategy_b_swatch = sw_b
	hud.strategy_b_option = opt_b
	hud.matchup_reset_button = reset_btn

	# Row 2B: Multipolar 4-Realms Badge (shown only on preset-four-realms)
	hud._four_realms_badge = PanelContainer.new()
	hud._four_realms_badge.visible = false
	hud._four_realms_badge.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(EvoUiStyle.COLOR_PARCHMENT_ALT, EvoUiStyle.COLOR_GOLD_BEVEL, 3))
	sign_vbox.add_child(hud._four_realms_badge)

	var fr_row := HBoxContainer.new()
	fr_row.add_theme_constant_override("separation", 4)
	hud._four_realms_badge.add_child(fr_row)

	hud._four_realms_lbl = Label.new()
	hud._four_realms_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._four_realms_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._four_realms_lbl.clip_text = true
	hud._four_realms_lbl.add_theme_font_size_override("font_size", 10)
	hud._four_realms_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	fr_row.add_child(hud._four_realms_lbl)

	var fr_reset_btn := Button.new()
	fr_reset_btn.text = "🔄"
	fr_reset_btn.custom_minimum_size = Vector2(24, 20)
	fr_reset_btn.add_theme_font_size_override("font_size", 10)
	fr_reset_btn.pressed.connect(hud._on_matchup_reset_pressed)
	fr_row.add_child(fr_reset_btn)

	# Row 3: 3 Artifact Buttons (Diario, Linajes, Forja)
	var artifacts_row := HBoxContainer.new()
	artifacts_row.add_theme_constant_override("separation", 3)
	sign_vbox.add_child(artifacts_row)

	hud._notebook_btn = Button.new()
	hud._notebook_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._notebook_btn.add_theme_font_size_override("font_size", 10)
	hud._notebook_btn.pressed.connect(hud.open_notebook_modal)
	artifacts_row.add_child(hud._notebook_btn)

	hud._tree_btn = Button.new()
	hud._tree_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._tree_btn.add_theme_font_size_override("font_size", 10)
	hud._tree_btn.pressed.connect(hud._on_tree_btn_pressed)
	artifacts_row.add_child(hud._tree_btn)

	hud._lab_btn = Button.new()
	hud._lab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._lab_btn.add_theme_font_size_override("font_size", 10)
	hud._lab_btn.pressed.connect(hud.open_lab_modal)
	artifacts_row.add_child(hud._lab_btn)


static func build_top_right_clock(hud: Control) -> void:
	var clock_frame := PanelContainer.new()
	clock_frame.anchor_left = 1.0
	clock_frame.anchor_right = 1.0
	clock_frame.anchor_top = 0.0
	clock_frame.anchor_bottom = 0.0
	clock_frame.offset_left = -308
	clock_frame.offset_right = -8
	clock_frame.offset_top = 8
	clock_frame.offset_bottom = 96
	clock_frame.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(4))
	hud.add_child(clock_frame)

	var clock_hbox := HBoxContainer.new()
	clock_hbox.add_theme_constant_override("separation", 5)
	clock_frame.add_child(clock_hbox)

	# Left: Compact Illustrated Season & Tide Window
	var portrait_card := PanelContainer.new()
	portrait_card.custom_minimum_size = Vector2(46, 0)
	portrait_card.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_card(EvoUiStyle.COLOR_WOOD_DARK, EvoUiStyle.COLOR_GOLD_BEVEL, 2))
	clock_hbox.add_child(portrait_card)

	var portrait_vbox := VBoxContainer.new()
	portrait_vbox.add_theme_constant_override("separation", 1)
	portrait_card.add_child(portrait_vbox)

	hud._season_portrait = SeasonTidePortrait.new()
	hud._season_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._season_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud._season_portrait.custom_minimum_size = Vector2(40, 46)
	portrait_vbox.add_child(hud._season_portrait)

	var tide_row := HBoxContainer.new()
	tide_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tide_row.add_theme_constant_override("separation", 2)
	portrait_vbox.add_child(tide_row)

	hud._sea_level_label = Label.new()
	hud._sea_level_label.text = "🌊 12%"
	hud._sea_level_label.add_theme_font_size_override("font_size", 9)
	hud._sea_level_label.add_theme_color_override("font_color", EvoUiStyle.COLOR_GOLD_TEXT)
	tide_row.add_child(hud._sea_level_label)

	# Right: Generation Dial, Weather Forecast, Time Controls & Mana Bar
	var dial_panel := PanelContainer.new()
	dial_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dial_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_panel(4, false))
	clock_hbox.add_child(dial_panel)

	var dial_vbox := VBoxContainer.new()
	dial_vbox.add_theme_constant_override("separation", 2)
	dial_panel.add_child(dial_vbox)

	# Row 1: Generation + Thinking Progress Badge + Weather Phase Forecast
	var gen_row := HBoxContainer.new()
	gen_row.add_theme_constant_override("separation", 4)
	dial_vbox.add_child(gen_row)

	hud._gen_label = Label.new()
	hud._gen_label.text = "📅 Gen 0"
	hud._gen_label.add_theme_font_size_override("font_size", 10)
	hud._gen_label.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	gen_row.add_child(hud._gen_label)

	hud._thinking_badge_lbl = Label.new()
	hud._thinking_badge_lbl.visible = false
	hud._thinking_badge_lbl.add_theme_font_size_override("font_size", 10)
	hud._thinking_badge_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_AMBER_WARN)
	gen_row.add_child(hud._thinking_badge_lbl)

	hud._season_label = Label.new()
	hud._season_label.visible = false
	gen_row.add_child(hud._season_label)

	hud._weather_badge_lbl = Label.new()
	hud._weather_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._weather_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud._weather_badge_lbl.clip_text = true
	hud._weather_badge_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud._weather_badge_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._weather_badge_lbl.add_theme_font_size_override("font_size", 9)
	hud._weather_badge_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	gen_row.add_child(hud._weather_badge_lbl)

	# Row 2: Time Controls + Intentions Toggle + Follow Events + Settings Gear
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 2)
	dial_vbox.add_child(time_row)

	hud._play_btn = Button.new()
	hud._play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._play_btn.add_theme_font_size_override("font_size", 10)
	hud._play_btn.pressed.connect(hud._on_play_pressed)
	time_row.add_child(hud._play_btn)

	hud._step_btn = Button.new()
	hud._step_btn.add_theme_font_size_override("font_size", 10)
	hud._step_btn.pressed.connect(hud._on_step_pressed)
	time_row.add_child(hud._step_btn)

	hud._speed_btn = Button.new()
	hud._speed_btn.add_theme_font_size_override("font_size", 10)
	hud._speed_btn.pressed.connect(hud._on_speed_pressed)
	time_row.add_child(hud._speed_btn)

	hud._intentions_btn = Button.new()
	hud._intentions_btn.toggle_mode = true
	hud._intentions_btn.button_pressed = EvoUserSettings.show_intentions_overlay
	hud._intentions_btn.text = "👁"
	hud._intentions_btn.custom_minimum_size = Vector2(22, 21)
	hud._intentions_btn.add_theme_font_size_override("font_size", 10)
	hud._intentions_btn.toggled.connect(hud._on_intentions_toggled)
	time_row.add_child(hud._intentions_btn)

	hud._follow_events_btn = Button.new()
	hud._follow_events_btn.toggle_mode = true
	hud._follow_events_btn.button_pressed = false
	hud._follow_events_btn.text = "🎥"
	hud._follow_events_btn.custom_minimum_size = Vector2(22, 21)
	hud._follow_events_btn.add_theme_font_size_override("font_size", 10)
	hud._follow_events_btn.toggled.connect(hud._on_follow_events_toggled)
	time_row.add_child(hud._follow_events_btn)

	hud._settings_btn = Button.new()
	hud._settings_btn.icon = EvoUiStyle.get_pixel_icon("settings_gear")
	hud._settings_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._settings_btn.custom_minimum_size = Vector2(22, 21)
	hud._settings_btn.pressed.connect(hud._on_settings_btn_pressed)
	time_row.add_child(hud._settings_btn)

	# Row 3: Compact Single-Row Selective Pressure / Mana Bar
	var mana_box := PanelContainer.new()
	mana_box.add_theme_stylebox_override("panel", EvoUiStyle.make_badge_style(EvoUiStyle.COLOR_WOOD_DARK, EvoUiStyle.COLOR_GOLD_BEVEL))
	dial_vbox.add_child(mana_box)

	var mana_hbox := HBoxContainer.new()
	mana_hbox.add_theme_constant_override("separation", 5)
	mana_box.add_child(mana_hbox)

	hud._pressure_label = Label.new()
	hud._pressure_label.text = "⚡ 30 · +15/g"
	hud._pressure_label.add_theme_color_override("font_color", EvoUiStyle.COLOR_GOLD_TEXT)
	hud._pressure_label.add_theme_font_size_override("font_size", 9)
	mana_hbox.add_child(hud._pressure_label)

	hud._pressure_bar = ProgressBar.new()
	hud._pressure_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._pressure_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._pressure_bar.min_value = 0.0
	hud._pressure_bar.max_value = 100.0
	hud._pressure_bar.value = 30.0
	hud._pressure_bar.show_percentage = false
	hud._pressure_bar.custom_minimum_size = Vector2(42, 6)
	EvoUiStyle.style_progress_bar(hud._pressure_bar, Color("#22c55e"))
	mana_hbox.add_child(hud._pressure_bar)


static func update_thinking_badge(hud: Control) -> void:
	if hud._thinking_badge_lbl == null:
		return
	if hud._thinking_active and hud._thinking_total > 0:
		hud._thinking_badge_lbl.visible = true
		hud._thinking_badge_lbl.text = "🧠 %d/%d" % [hud._thinking_done, hud._thinking_total]
		hud._thinking_badge_lbl.tooltip_text = EvoI18n.t(hud._lang, "ui.deliberating")
	else:
		hud._thinking_badge_lbl.visible = false


static func build_settings_popup(hud: Control) -> void:
	EvoHudSettingsModals.build_settings_popup(hud)
	hud._settings_popup.offset_left = -694
	hud._settings_popup.offset_right = -314
	hud._settings_popup.offset_top = 44
	hud._settings_popup.offset_bottom = 472


static func refresh_strategies_for_hud(hud: Control, state: EvoTypes.WorldState, lang: String = "es") -> void:
	if hud.strategy_a_option == null or hud.strategy_b_option == null:
		return

	hud.matchup_vs_label.text = EvoI18n.t(lang, "hud_matchup_vs")
	hud.matchup_reset_button.text = EvoI18n.t(lang, "hud_matchup_reset")
	hud.matchup_reset_button.tooltip_text = EvoI18n.t(lang, "hud_matchup_reset_tip")

	var is_four_realms := state != null and state.preset_id == "preset-four-realms"
	if hud._matchup_card != null:
		hud._matchup_card.visible = not is_four_realms
	if hud._four_realms_badge != null:
		hud._four_realms_badge.visible = is_four_realms
		if is_four_realms and hud._four_realms_lbl != null:
			hud._four_realms_lbl.text = EvoUiStyle.tr_text(
				lang,
				"🤝 · ⚔️ · ⚖️ · 🔬 4 Reinos Multipolar",
				"🤝 · ⚔️ · ⚖️ · 🔬 4 Multipolar Realms"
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

	hud._suppress_strategy_signal = true
	hud.strategy_a_option.clear()
	hud.strategy_b_option.clear()

	var idx_a := 0
	var idx_b := mini(1, ordered_ids.size() - 1)
	for i in range(ordered_ids.size()):
		var sid := ordered_ids[i]
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[sid]
		var item_lbl := "%s %s" % [strat.icon, EvoI18n.strategy_name(lang, strat)]
		hud.strategy_a_option.add_item(item_lbl, i)
		hud.strategy_a_option.set_item_metadata(i, sid)
		hud.strategy_b_option.add_item(item_lbl, i)
		hud.strategy_b_option.set_item_metadata(i, sid)
		if sid == state.strategy_a_id:
			idx_a = i
		if sid == state.strategy_b_id:
			idx_b = i

	hud.strategy_a_option.select(idx_a)
	hud.strategy_b_option.select(idx_b)
	hud._suppress_strategy_signal = false

	var strat_a: EvoTypes.StrategyDef = state.strategies_catalog[ordered_ids[idx_a]]
	var strat_b: EvoTypes.StrategyDef = state.strategies_catalog[ordered_ids[idx_b]]
	hud.strategy_a_swatch.color = Color.from_string(strat_a.color, Color("#10B981"))
	hud.strategy_b_swatch.color = Color.from_string(strat_b.color, Color("#EF4444"))
	hud.strategy_a_option.tooltip_text = _build_strategy_tooltip(state, strat_a, lang, EvoUserSettings.get_active_model("A"))
	hud.strategy_b_option.tooltip_text = _build_strategy_tooltip(state, strat_b, lang, EvoUserSettings.get_active_model("B"))


static func _build_strategy_tooltip(
	state: EvoTypes.WorldState,
	strat: EvoTypes.StrategyDef,
	lang: String,
	model_tag: String
) -> String:
	var s_name := EvoI18n.strategy_name(lang, strat)
	var s_desc := EvoI18n.strategy_description(lang, strat)
	var model_line := "🧠 %s: %s" % [EvoUiStyle.tr_text(lang, "Modelo Ollama", "Ollama Model"), model_tag]
	var trait_names: Array[String] = []
	for tid in strat.biological_trait_ids:
		if state.traits_catalog.has(tid):
			trait_names.append(EvoI18n.trait_name(lang, state.traits_catalog[tid]))
	for tid in strat.cultural_trait_ids:
		if state.traits_catalog.has(tid):
			trait_names.append(EvoI18n.trait_name(lang, state.traits_catalog[tid]))
	var traits_line := ", ".join(trait_names)
	if traits_line == "":
		return "%s %s\n%s\n%s" % [strat.icon, s_name, model_line, s_desc]
	return "%s %s\n%s\n%s\n%s: %s" % [
		strat.icon,
		s_name,
		model_line,
		s_desc,
		EvoI18n.t(lang, "lab_strat_traits"),
		traits_line
	]


static func _weather_icon(phase: String) -> String:
	match phase:
		"wet_bloom":
			return "🌧"
		"drought":
			return "🏜"
		"frost":
			return "❄"
	return "☀"


static func update_static_labels(hud: Control) -> void:
	if hud._preset_option == null:
		return

	var preset_key := "%s:%s" % [hud._lang, hud._world_state.preset_id if hud._world_state != null else ""]
	if str(hud.get_meta("_last_preset_key", "")) != preset_key or hud._preset_option.item_count != PRESET_LIST.size():
		hud.set_meta("_last_preset_key", preset_key)
		var prev_sel := maxi(0, hud._preset_option.selected)
		hud._preset_option.clear()
		var preset_names_es := [
			"🌍 El Valle del Rift",
			"🏝️ Archipiélago de Darwin",
			"🗿 La Isla Finita",
			"🏛️ Cuenca de las Cuatro Tierras"
		]
		var preset_names_en := [
			"🌍 The Rift Valley",
			"🏝️ Darwin's Archipelago",
			"🗿 The Finite Island",
			"🏛️ The Crossroads Basin"
		]
		for i in range(PRESET_LIST.size()):
			var lbl_str: String = preset_names_en[i] if hud._lang == "en" else preset_names_es[i]
			hud._preset_option.add_item(lbl_str, i)
			hud._preset_option.set_item_metadata(i, PRESET_LIST[i])
		if hud._world_state != null:
			var idx := PRESET_LIST.find(hud._world_state.preset_id)
			if idx >= 0:
				hud._preset_option.select(idx)
		elif prev_sel < hud._preset_option.item_count:
			hud._preset_option.select(prev_sel)

	refresh_strategies_for_hud(hud, hud._world_state, hud._lang)

	hud._export_btn.text = "💾"
	hud._export_btn.tooltip_text = EvoUiStyle.tr_text(hud._lang, "Exportar Mundo (JSON)", "Export World (JSON)")
	hud._import_btn.text = "📂"
	hud._import_btn.tooltip_text = EvoUiStyle.tr_text(hud._lang, "Importar Mundo (JSON)", "Import World (JSON)")

	hud._play_btn.text = EvoUiStyle.tr_text(hud._lang, "⏸ Pausa", "⏸ Pause") if hud._is_playing else EvoUiStyle.tr_text(hud._lang, "▶ Play", "▶ Play")
	EvoUiStyle.apply_button_active(hud._play_btn, hud._is_playing)

	hud._step_btn.text = EvoUiStyle.tr_text(hud._lang, "⏭ +1", "⏭ +1")
	var speed_labels := ["🐢 0.5x", "▶ 1x", "⏩ 3x"]
	hud._speed_btn.text = str(speed_labels[clampi(hud._speed_index, 0, 2)])
	EvoUiStyle.apply_button_active(hud._speed_btn, hud._speed_index != 1)

	hud._intentions_btn.text = "👁"
	hud._intentions_btn.tooltip_text = EvoI18n.t(hud._lang, "ui.intentions")
	hud._intentions_btn.set_pressed_no_signal(EvoUserSettings.show_intentions_overlay)
	EvoUiStyle.apply_button_active(hud._intentions_btn, EvoUserSettings.show_intentions_overlay)

	hud._follow_events_btn.text = "🎥"
	hud._follow_events_btn.tooltip_text = EvoUiStyle.tr_text(hud._lang, "Seguir eventos clave del turno", "Follow key turn events")
	EvoUiStyle.apply_button_active(hud._follow_events_btn, hud._follow_events_btn.button_pressed)

	hud._notebook_btn.text = EvoUiStyle.tr_text(hud._lang, "📖 Diario", "📖 Journal")
	hud._tree_btn.text = EvoUiStyle.tr_text(hud._lang, "🌳 Linajes", "🌳 Lineages")
	hud._lab_btn.text = EvoUiStyle.tr_text(hud._lang, "⚗️ Forja", "⚗️ Forge")

	EvoHudSettingsModals.refresh_settings_static_labels(hud)

	hud._radius_1_btn.text = "◯ 1x"
	hud._radius_1_btn.tooltip_text = EvoUiStyle.tr_text(hud._lang, "Pincel de 1 hexágono", "1-hex brush")
	hud._radius_2_btn.text = "◎ 7x"
	hud._radius_2_btn.tooltip_text = EvoUiStyle.tr_text(hud._lang, "Pincel de 7 hexágonos", "7-hex brush")
	EvoUiStyle.apply_button_active(hud._radius_1_btn, hud._brush_radius == 1)
	EvoUiStyle.apply_button_active(hud._radius_2_btn, hud._brush_radius == 2)

	for l_id in ["biome", "food", "health", "diplomacy", "territory"]:
		var l_btn := hud._lens_buttons[l_id] as Button
		l_btn.text = EvoI18n.t(hud._lang, "lens." + l_id)
		EvoUiStyle.apply_button_active(l_btn, hud._active_lens == l_id)

	var fit_map_btn := hud.get_meta("_fit_map_btn", null) as Button
	if fit_map_btn != null:
		fit_map_btn.text = EvoUiStyle.tr_text(hud._lang, "Mapa", "Map")
		fit_map_btn.tooltip_text = EvoUiStyle.tr_text(hud._lang, "Vista de mapa completo (Tecla F / 0)", "Full map view (Key F / 0)")

	hud._legend_toggle_btn.text = "🗺️"
	hud._legend_toggle_btn.tooltip_text = EvoUiStyle.tr_text(hud._lang, "🗺️ Leyenda", "🗺️ Legend")
	EvoUiStyle.apply_button_active(hud._legend_toggle_btn, hud._legend_panel.visible)

	hud._tab_deme_btn.text = EvoUiStyle.tr_text(hud._lang, "🧠 Aldea", "🧠 Village")
	hud._tab_traits_btn.text = EvoUiStyle.tr_text(hud._lang, "🧬 Rasgos", "🧬 Traits")
	hud._tab_habitat_btn.text = EvoUiStyle.tr_text(hud._lang, "🌿 Hábitat", "🌿 Habitat")
	EvoUiStyle.apply_button_active(hud._tab_deme_btn, hud._inspector_tab == "deme")
	EvoUiStyle.apply_button_active(hud._tab_traits_btn, hud._inspector_tab == "traits")
	EvoUiStyle.apply_button_active(hud._tab_habitat_btn, hud._inspector_tab == "habitat")
	update_thinking_badge(hud)


static func update_top_bar_state(hud: Control) -> void:
	if hud._world_state == null:
		return
	var state: EvoTypes.WorldState = hud._world_state
	if hud.strategy_a_option != null and hud.strategy_a_option.item_count != state.strategies_catalog.size():
		refresh_strategies_for_hud(hud, state, hud._lang)
	var year_num := int(state.generation / 2) + 1
	hud._gen_label.text = EvoUiStyle.tr_text(
		hud._lang,
		"📅 A%d · G%d" % [year_num, state.generation],
		"📅 Y%d · G%d" % [year_num, state.generation]
	)
	var is_wet: bool = (state.season == "wet_warm")
	hud._season_label.text = EvoUiStyle.tr_text(hud._lang, "☀️ Primavera Cálida", "☀️ Warm Spring") if is_wet else EvoUiStyle.tr_text(hud._lang, "❄️ Invierno Seco", "❄️ Dry Winter")

	var cur_w := EvoI18n.t(hud._lang, "weather." + state.weather_phase)
	var nxt_w := EvoI18n.t(hud._lang, "weather." + state.next_weather_phase)
	var w_txt := "%s %s" % [_weather_icon(state.weather_phase), cur_w]
	if state.next_weather_phase != state.weather_phase:
		w_txt += " → %s %s" % [_weather_icon(state.next_weather_phase), nxt_w]
	hud._weather_badge_lbl.text = w_txt
	hud._weather_badge_lbl.tooltip_text = "%s\n%s" % [
		hud._season_label.text,
		EvoI18n.t(hud._lang, "weather.forecast", {"next": nxt_w, "turns": str(state.weather_turns_left)})
	]

	var sea_pct := int(round(state.sea_level * 100.0))
	hud._sea_level_label.text = "🌊 %d%%" % sea_pct
	hud._season_portrait.set_state(is_wet, state.sea_level)

	if state.unlimited_pressure_mode:
		hud._pressure_label.text = EvoUiStyle.tr_text(hud._lang, "⚡ ∞ Maná", "⚡ ∞ Mana")
		hud._pressure_bar.value = 100.0
	else:
		hud._pressure_label.text = "⚡ %d · +%d/g" % [state.selective_pressure_points, state.selective_pressure_regen_per_turn]
		hud._pressure_bar.value = clampf(float(state.selective_pressure_points), 0.0, 100.0)

	update_thinking_badge(hud)
	EvoHudSettingsModals.refresh_settings_popup(hud)


static func refresh_decision_model_selectors(hud: Control) -> void:
	EvoHudSettingsModals.refresh_decision_model_selectors(hud)
