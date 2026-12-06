class_name EvoHudHotbarDock
extends RefCounted

const HOTBAR_SLOTS_DEF: Array[Dictionary] = [
	{"slot": 0, "key": "1", "tool": "inspect", "sub": "", "icon": "slot_inspect", "cost": 0},
	{"slot": 1, "key": "2", "tool": "set_biome", "sub": "tropical_forest", "icon": "slot_tropical", "cost": 10},
	{"slot": 2, "key": "3", "tool": "set_biome", "sub": "savanna", "icon": "slot_savanna", "cost": 10},
	{"slot": 3, "key": "4", "tool": "set_biome", "sub": "arid_steppe", "icon": "slot_arid", "cost": 10},
	{"slot": 4, "key": "5", "tool": "set_biome", "sub": "tundra", "icon": "slot_tundra", "cost": 10},
	{"slot": 5, "key": "6", "tool": "adjust_altitude", "sub": "raise", "icon": "slot_raise", "cost": 15},
	{"slot": 6, "key": "7", "tool": "adjust_altitude", "sub": "lower", "icon": "slot_lower", "cost": 15},
	{"slot": 7, "key": "8", "tool": "adjust_carrying_capacity", "sub": "enrich", "icon": "slot_enrich", "cost": 10},
	{"slot": 8, "key": "9", "tool": "adjust_carrying_capacity", "sub": "deplete", "icon": "slot_deplete", "cost": 10},
	{"slot": 9, "key": "0", "tool": "sea_level", "sub": "sea_level", "icon": "slot_sealevel", "cost": 25}
]


static func build_bottom_hotbar(hud: Control) -> void:
	# 1. Floating Sub-Options Bar (appears right above the hotbar when Sea Level / extra biomes active)
	hud._sub_options_panel = PanelContainer.new()
	hud._sub_options_panel.visible = false
	hud._sub_options_panel.anchor_left = 0.5
	hud._sub_options_panel.anchor_right = 0.5
	hud._sub_options_panel.anchor_top = 1.0
	hud._sub_options_panel.anchor_bottom = 1.0
	hud._sub_options_panel.offset_left = -464
	hud._sub_options_panel.offset_right = 8
	hud._sub_options_panel.offset_top = -88
	hud._sub_options_panel.offset_bottom = -54
	hud._sub_options_panel.z_index = 16
	hud._sub_options_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(4))
	hud.add_child(hud._sub_options_panel)

	hud._sub_options_flow = HFlowContainer.new()
	hud._sub_options_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	hud._sub_options_flow.add_theme_constant_override("h_separation", 4)
	hud._sub_options_flow.add_theme_constant_override("v_separation", 3)
	hud._sub_options_panel.add_child(hud._sub_options_flow)

	# 2. Compact 10-Slot Inventory Hotbar + Brush Radius Switcher
	var hotbar_frame := PanelContainer.new()
	hotbar_frame.anchor_left = 0.5
	hotbar_frame.anchor_right = 0.5
	hotbar_frame.anchor_top = 1.0
	hotbar_frame.anchor_bottom = 1.0
	hotbar_frame.offset_left = -464
	hotbar_frame.offset_right = 8
	hotbar_frame.offset_top = -50
	hotbar_frame.offset_bottom = -6
	hotbar_frame.z_index = 15
	hotbar_frame.add_theme_stylebox_override("panel", EvoUiStyle.make_hotbar_frame_box(5, 3))
	hud.add_child(hotbar_frame)

	var hb_row := HBoxContainer.new()
	hb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hb_row.add_theme_constant_override("separation", 3)
	hotbar_frame.add_child(hb_row)

	hud._hotbar_slot_buttons.clear()
	for slot_def in HOTBAR_SLOTS_DEF:
		var s_idx: int = int(slot_def["slot"])
		var key_str: String = str(slot_def["key"])
		var icon_key: String = str(slot_def["icon"])
		var cost_val: int = int(slot_def["cost"])
		var tool_id: String = str(slot_def["tool"])

		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(38, 38)
		slot_btn.pressed.connect(hud._on_hotbar_slot_pressed.bind(s_idx))
		hb_row.add_child(slot_btn)
		hud._hotbar_slot_buttons.append(slot_btn)

		if not hud._tool_buttons.has(tool_id):
			hud._tool_buttons[tool_id] = slot_btn

		var slot_overlay := Control.new()
		slot_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		slot_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(slot_overlay)

		var key_lbl := Label.new()
		key_lbl.text = key_str
		key_lbl.position = Vector2(3, 0)
		key_lbl.add_theme_font_size_override("font_size", 9)
		key_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_overlay.add_child(key_lbl)

		var icon_rect := TextureRect.new()
		icon_rect.texture = EvoUiStyle.get_pixel_icon(icon_key)
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.position = Vector2(9, 7)
		icon_rect.size = Vector2(20, 20)
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_overlay.add_child(icon_rect)

		if cost_val > 0:
			var cost_lbl := Label.new()
			cost_lbl.text = "⚡%d" % cost_val
			cost_lbl.position = Vector2(11, 25)
			cost_lbl.size = Vector2(25, 12)
			cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cost_lbl.add_theme_font_size_override("font_size", 8)
			cost_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
			cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_overlay.add_child(cost_lbl)

	var v_sep := VSeparator.new()
	hb_row.add_child(v_sep)

	var brush_vbox := VBoxContainer.new()
	brush_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	brush_vbox.add_theme_constant_override("separation", 2)
	hb_row.add_child(brush_vbox)

	hud._radius_1_btn = Button.new()
	hud._radius_1_btn.custom_minimum_size = Vector2(46, 18)
	hud._radius_1_btn.add_theme_font_size_override("font_size", 9)
	hud._radius_1_btn.pressed.connect(hud._on_brush_radius_pressed.bind(1))
	brush_vbox.add_child(hud._radius_1_btn)

	hud._radius_2_btn = Button.new()
	hud._radius_2_btn.custom_minimum_size = Vector2(46, 18)
	hud._radius_2_btn.add_theme_font_size_override("font_size", 9)
	hud._radius_2_btn.pressed.connect(hud._on_brush_radius_pressed.bind(2))
	brush_vbox.add_child(hud._radius_2_btn)

	# 3. Compact Lens Dock + Fit Map + Legend Toggle paired beside the hotbar
	hud._lens_strip_panel = PanelContainer.new()
	hud._lens_strip_panel.anchor_left = 0.5
	hud._lens_strip_panel.anchor_right = 0.5
	hud._lens_strip_panel.anchor_top = 1.0
	hud._lens_strip_panel.anchor_bottom = 1.0
	hud._lens_strip_panel.offset_left = 14
	hud._lens_strip_panel.offset_right = 468
	hud._lens_strip_panel.offset_top = -42
	hud._lens_strip_panel.offset_bottom = -6
	hud._lens_strip_panel.z_index = 15
	hud._lens_strip_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_hotbar_frame_box(5, 3))
	hud.add_child(hud._lens_strip_panel)

	var lens_hbox := HBoxContainer.new()
	lens_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lens_hbox.add_theme_constant_override("separation", 3)
	hud._lens_strip_panel.add_child(lens_hbox)

	hud._lens_buttons.clear()
	for l_id in ["biome", "food", "health", "diplomacy", "territory"]:
		var l_btn := Button.new()
		l_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_btn.add_theme_font_size_override("font_size", 10)
		l_btn.pressed.connect(hud._on_lens_pressed.bind(l_id))
		lens_hbox.add_child(l_btn)
		hud._lens_buttons[l_id] = l_btn

	var fit_map_btn := Button.new()
	fit_map_btn.text = "Mapa"
	fit_map_btn.tooltip_text = "Vista de mapa completo (Tecla F / 0)"
	fit_map_btn.add_theme_font_size_override("font_size", 10)
	fit_map_btn.pressed.connect(hud._on_cam_preset_pressed.bind("fit", 0.0))
	lens_hbox.add_child(fit_map_btn)
	hud.set_meta("_fit_map_btn", fit_map_btn)

	hud._legend_toggle_btn = Button.new()
	hud._legend_toggle_btn.custom_minimum_size = Vector2(28, 0)
	hud._legend_toggle_btn.add_theme_font_size_override("font_size", 10)
	hud._legend_toggle_btn.pressed.connect(hud._on_legend_toggle_pressed)
	lens_hbox.add_child(hud._legend_toggle_btn)


static func build_legend_panel(hud: Control) -> void:
	hud._legend_panel = PanelContainer.new()
	hud._legend_panel.visible = false
	hud._legend_panel.anchor_left = 0.5
	hud._legend_panel.anchor_right = 0.5
	hud._legend_panel.anchor_top = 1.0
	hud._legend_panel.anchor_bottom = 1.0
	hud._legend_panel.offset_left = 184
	hud._legend_panel.offset_right = 468
	hud._legend_panel.offset_top = -274
	hud._legend_panel.offset_bottom = -46
	hud._legend_panel.z_index = 22
	hud._legend_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(4))
	hud.add_child(hud._legend_panel)

	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_panel(5, false))
	hud._legend_panel.add_child(inner)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)

	hud._legend_vbox = VBoxContainer.new()
	hud._legend_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._legend_vbox.add_theme_constant_override("separation", 3)
	scroll.add_child(hud._legend_vbox)


static func get_slot_title_and_desc(lang: String, slot_idx: int) -> Dictionary:
	var titles_es := [
		["🔍 Lupa del Naturalista", "Inspeccionar aldeas y hábitats (Coste: 0)"],
		["🌴 Semillas de Selva", "Plantar Bosque Tropical húmedo (Coste: ⚡10)"],
		["🌾 Semillas de Sabana", "Sembrar Sabana estacional (Coste: ⚡10)"],
		["🌵 Polvo del Desierto", "Transformar en Estepa Árida (Coste: ⚡10)"],
		["❄️ Cristal Boreal", "Congelar en Tundra alpina (Coste: ⚡10)"],
		["⛰️ Cincel de Cumbre", "Elevar Terreno +0.18 altitud (Coste: ⚡15)"],
		["⛏️ Pico de Valle", "Excavar Terreno -0.18 altitud (Coste: ⚡15)"],
		["💧 Regadera Dorada", "Enriquecer Fertilidad +25% K (Coste: ⚡10)"],
		["🔥 Hoz de Sequía", "Agotar Fertilidad -25% K (Coste: ⚡10)"],
		["🐚 Caracola de Mareas", "Nivel del Mar ±5% y Costas (Coste: ⚡25)"]
	]
	var titles_en := [
		["🔍 Naturalist's Loupe", "Inspect villages and habitats (Cost: 0)"],
		["🌴 Jungle Seeds", "Plant humid Tropical Forest (Cost: ⚡10)"],
		["🌾 Savanna Seeds", "Sow seasonal Savanna (Cost: ⚡10)"],
		["🌵 Desert Dust", "Turn into Arid Steppe (Cost: ⚡10)"],
		["❄️ Boreal Crystal", "Freeze into alpine Tundra (Cost: ⚡10)"],
		["⛰️ Peak Chisel", "Raise Terrain +0.18 altitude (Cost: ⚡15)"],
		["⛏️ Valley Pickaxe", "Excavate Terrain -0.18 altitude (Cost: ⚡15)"],
		["💧 Golden Watering Can", "Enrich Fertility +25% K (Cost: ⚡10)"],
		["🔥 Drought Sickle", "Deplete Fertility -25% K (Cost: ⚡10)"],
		["🐚 Tidal Conch", "Sea Level ±5% & Shallows (Cost: ⚡25)"]
	]
	var arr := titles_en if lang == "en" else titles_es
	var pair: Array = arr[clampi(slot_idx, 0, 9)]
	return {"title": str(pair[0]), "desc": str(pair[1])}


static func get_active_hotbar_slot_index(active_tool: String, active_sub_mode: String) -> int:
	if active_tool == "inspect":
		return 0
	if active_tool == "set_biome":
		match active_sub_mode:
			"tropical_forest":
				return 1
			"savanna":
				return 2
			"arid_steppe":
				return 3
			"tundra":
				return 4
			_:
				return 9
	if active_tool == "adjust_altitude":
		return 5 if active_sub_mode == "raise" else 6
	if active_tool == "adjust_carrying_capacity":
		return 7 if active_sub_mode == "enrich" else 8
	if active_tool == "sea_level":
		return 9
	return 0


static func update_hotbar_visuals(hud: Control) -> void:
	if hud._hotbar_slot_buttons.is_empty():
		return
	var visual_key := "%s|%s|%s" % [hud._active_tool, hud._active_sub_mode, hud._lang]
	if visual_key == hud._last_hotbar_visual_key:
		return
	hud._last_hotbar_visual_key = visual_key
	var active_idx := get_active_hotbar_slot_index(hud._active_tool, hud._active_sub_mode)
	for i in range(hud._hotbar_slot_buttons.size()):
		var btn: Button = hud._hotbar_slot_buttons[i]
		var info := get_slot_title_and_desc(hud._lang, i)
		btn.tooltip_text = "[%s] %s\n%s" % [str(HOTBAR_SLOTS_DEF[i]["key"]), info["title"], info["desc"]]
		EvoUiStyle.apply_hotbar_slot_style(btn, i == active_idx)


static func rebuild_sub_tool_options(hud: Control) -> void:
	if hud._sub_options_flow == null:
		return
	for child in hud._sub_options_flow.get_children():
		child.queue_free()

	var show_tidal_bar: bool = (hud._active_tool == "sea_level") or (hud._active_tool == "set_biome" and hud._active_sub_mode in ["coastal_shallows", "ocean", "high_mountain"])
	if not show_tidal_bar:
		hud._sub_options_panel.visible = false
		return

	hud._sub_options_panel.visible = true

	var plus_sea := Button.new()
	plus_sea.text = EvoUiStyle.tr_text(hud._lang, "🌊 +5% Mar (⚡25)", "🌊 +5% Sea (⚡25)")
	plus_sea.pressed.connect(hud._on_sea_level_btn_pressed.bind(0.05))
	hud._sub_options_flow.add_child(plus_sea)

	var minus_sea := Button.new()
	minus_sea.text = EvoUiStyle.tr_text(hud._lang, "🌊 -5% Mar (⚡25)", "🌊 -5% Sea (⚡25)")
	minus_sea.pressed.connect(hud._on_sea_level_btn_pressed.bind(-0.05))
	hud._sub_options_flow.add_child(minus_sea)

	for extra_b in ["coastal_shallows", "ocean", "high_mountain"]:
		var b_btn := Button.new()
		b_btn.text = EvoUiStyle.get_biome_label(extra_b, hud._lang)
		b_btn.icon = EvoUiStyle.get_pixel_icon(extra_b)
		EvoUiStyle.apply_button_active(b_btn, hud._active_tool == "set_biome" and hud._active_sub_mode == extra_b)
		b_btn.pressed.connect(func() -> void:
			hud._active_tool = "set_biome"
			hud._on_sub_mode_selected(extra_b)
			hud._update_hotbar_visuals()
		)
		hud._sub_options_flow.add_child(b_btn)


static func rebuild_legend_content(hud: Control) -> void:
	refresh_legend_for_hud(hud, hud._world_state, hud._lang)


static func refresh_legend_for_hud(hud: Control, state: EvoTypes.WorldState, lang: String = "es") -> void:
	if hud._legend_vbox == null:
		return
	for child in hud._legend_vbox.get_children():
		child.queue_free()

	if state != null and not state.strategies_catalog.is_empty():
		var strat_header := Label.new()
		strat_header.text = "⚔️ %s" % EvoI18n.t(lang, "legend_strategies")
		strat_header.add_theme_font_size_override("font_size", 11)
		strat_header.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
		hud._legend_vbox.add_child(strat_header)

		var active_strat_ids: Array[String] = []
		if state.strategy_a_id != "" and state.strategies_catalog.has(state.strategy_a_id):
			active_strat_ids.append(state.strategy_a_id)
		if state.strategy_b_id != "" and state.strategies_catalog.has(state.strategy_b_id) and not active_strat_ids.has(state.strategy_b_id):
			active_strat_ids.append(state.strategy_b_id)

		for d_id in state.demes.keys():
			var d: EvoTypes.Deme = state.demes[d_id]
			var sid := d.strategy_id
			if sid == "" and state.lineage_tree.has(d.lineage_id):
				sid = (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).strategy_id
			if sid != "" and state.strategies_catalog.has(sid) and not active_strat_ids.has(sid):
				active_strat_ids.append(sid)

		for sid in active_strat_ids:
			var strat: EvoTypes.StrategyDef = state.strategies_catalog[sid]
			var v_count := 0
			var total_pop := 0
			for d_id in state.demes.keys():
				var d: EvoTypes.Deme = state.demes[d_id]
				var d_sid := d.strategy_id
				if d_sid == "" and state.lineage_tree.has(d.lineage_id):
					d_sid = (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).strategy_id
				if d_sid == sid:
					v_count += 1
					total_pop += d.population

			var s_row := HBoxContainer.new()
			s_row.add_theme_constant_override("separation", 4)
			hud._legend_vbox.add_child(s_row)

			var s_sw := ColorRect.new()
			s_sw.custom_minimum_size = Vector2(10, 10)
			s_sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			s_sw.color = Color.from_string(strat.color, Color("#10B981"))
			s_row.add_child(s_sw)

			var s_name := EvoI18n.strategy_name(lang, strat)
			var s_lbl_text := ""
			if lang == "en":
				var v_word := "village" if v_count == 1 else "villages"
				s_lbl_text = "%s %s (%d %s · %d pop.)" % [strat.icon, s_name, v_count, v_word, total_pop]
			else:
				var v_word := "aldea" if v_count == 1 else "aldeas"
				s_lbl_text = "%s %s (%d %s · %d hab.)" % [strat.icon, s_name, v_count, v_word, total_pop]

			var s_lbl := Label.new()
			s_lbl.text = s_lbl_text
			s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			s_lbl.add_theme_font_size_override("font_size", 10)
			s_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_INK)
			s_row.add_child(s_lbl)

		var sep := HSeparator.new()
		hud._legend_vbox.add_child(sep)

	var title := Label.new()
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)
	hud._legend_vbox.add_child(title)

	match hud._active_lens:
		"food":
			title.text = EvoUiStyle.tr_text(lang, "🌾 Lente: Alimento y Capacidad K", "🌾 Lens: Food & Capacity K")
			_add_legend_row(hud._legend_vbox, Color("#16a34a"), EvoUiStyle.tr_text(lang, "R/Kmax ≥ 65% · Biomasa abundante", "R/Kmax ≥ 65% · Abundant biomass"), "icon_forage")
			_add_legend_row(hud._legend_vbox, Color("#eab308"), EvoUiStyle.tr_text(lang, "R/Kmax 30–64% · Alimento moderado", "R/Kmax 30–64% · Moderate food"))
			_add_legend_row(hud._legend_vbox, Color("#92400e"), EvoUiStyle.tr_text(lang, "R/Kmax < 30% · Suelo agotado", "R/Kmax < 30% · Depleted resources"))
			_add_legend_row(hud._legend_vbox, Color("#f59e0b"), EvoUiStyle.tr_text(lang, "Borde discontinuo · K/Kmax degradado (< 85%)", "Dashed border · Degraded K/Kmax (< 85%)"))
			_add_legend_row(hud._legend_vbox, Color("#22c55e"), EvoUiStyle.tr_text(lang, "🌾 Cápsula % ingesta sobre aldea (≥100% verde · <75% rojo)", "🌾 Adequacy % pill above village (≥100% green · <75% red)"), "icon_forage")
		"health":
			title.text = EvoUiStyle.tr_text(lang, "✚ Lente: Salubridad y Epidemias", "✚ Lens: Salubrity & Epidemics")
			_add_legend_row(hud._legend_vbox, Color("#10b981"), EvoUiStyle.tr_text(lang, "Salubridad ≥ 75% · Sana (resiste contagio)", "Salubrity ≥ 75% · Healthy (resists contagion)"))
			_add_legend_row(hud._legend_vbox, Color("#f59e0b"), EvoUiStyle.tr_text(lang, "Salubridad 40–74% · Susceptible (< 70%)", "Salubrity 40–74% · Susceptible (< 70%)"))
			_add_legend_row(hud._legend_vbox, Color("#ef4444"), EvoUiStyle.tr_text(lang, "Salubridad < 35% · Crítica (riesgo de brote)", "Salubrity < 35% · Critical (outbreak risk)"))
			_add_legend_row(hud._legend_vbox, Color("#84cc16"), EvoUiStyle.tr_text(lang, "☣ Miasma epidémico activo + turnos", "☣ Active epidemic miasma + turns"), "icon_epidemic")
			_add_legend_row(hud._legend_vbox, Color("#06b6d4"), EvoUiStyle.tr_text(lang, "🛡️ Anillo cian de inmunidad temporal", "🛡️ Cyan ring of temporary immunity"), "icon_immune")
			_add_legend_row(hud._legend_vbox, Color("#a3e635"), EvoUiStyle.tr_text(lang, "➔ Flecha de contagio epidémico", "➔ Epidemic contagion arrow"), "icon_epidemic")
		"diplomacy":
			title.text = EvoUiStyle.tr_text(lang, "🤝 Lente: Diplomacia y Relaciones", "🤝 Lens: Diplomacy & Relations")
			_add_legend_row(hud._legend_vbox, Color("#10b981"), EvoUiStyle.tr_text(lang, "Arco de confianza: + Verde · ± Ámbar · − Carmesí", "Trust arc: + Emerald · ± Amber · − Crimson"), "icon_cooperate")
			_add_legend_row(hud._legend_vbox, Color("#10b981"), EvoUiStyle.tr_text(lang, "🤝 Pacto activo (doble arco esmeralda)", "🤝 Active pact (emerald double arc)"), "icon_pact")
			_add_legend_row(hud._legend_vbox, Color("#be123c"), EvoUiStyle.tr_text(lang, "🩸 Vendetta / Enemistad (arco dentado carmesí)", "🩸 Active feud (jagged crimson arc)"), "icon_vendetta")
			_add_legend_row(hud._legend_vbox, Color("#c084fc"), EvoUiStyle.tr_text(lang, "👑 Vasallaje (arco púrpura/oro vasallo ➔ señor)", "👑 Vassalage (purple/gold arc vassal ➔ overlord)"), "icon_tribute")
			_add_legend_row(hud._legend_vbox, Color("#38bdf8"), EvoUiStyle.tr_text(lang, "🕊️ Tregua activa (arco cian discontinuo)", "🕊️ Active truce (dashed cyan arc)"))
			_add_legend_row(hud._legend_vbox, Color("#34d399"), EvoUiStyle.tr_text(lang, "🤝 Comercio / Ayuda · ⚔️ Guerra / Saqueo / Revuelta", "🤝 Trade / Aid · ⚔️ War / Raid / Revolt"), "icon_war")
			_add_legend_row(hud._legend_vbox, Color("#eab308"), EvoUiStyle.tr_text(lang, "🧱 Unión Amurallada (enlace dorado)", "🧱 Walled Union (golden link)"), "icon_merge")
		"territory":
			var is_multipolar := state != null and state.preset_id == "preset-four-realms"
			title.text = EvoUiStyle.tr_text(
				lang,
				"🚩 Lente: Dominio Territorial Multipolar" if is_multipolar else "🚩 Lente: Dominio Territorial A vs. B",
				"🚩 Lens: Multipolar Territorial Control" if is_multipolar else "🚩 Lens: Territorial Control A vs. B"
			)
			if is_multipolar and state != null:
				var shown_slots: Dictionary = {}
				for d_id in state.demes.keys():
					var d: EvoTypes.Deme = state.demes[d_id]
					if shown_slots.has(d.faction_slot):
						continue
					shown_slots[d.faction_slot] = true
					var s_col := Color("#10b981")
					var s_label := d.faction_slot
					if state.strategies_catalog.has(d.strategy_id):
						var s_def: EvoTypes.StrategyDef = state.strategies_catalog[d.strategy_id]
						s_col = Color.from_string(s_def.color, s_col)
						s_label = "%s %s" % [s_def.icon, EvoI18n.strategy_name(lang, s_def)]
					_add_legend_row(hud._legend_vbox, s_col, EvoUiStyle.tr_text(lang, "Dominio %s (urbano y rural)" % s_label, "%s Control (urban & rural)" % s_label))
			else:
				var col_a := Color("#10b981")
				var col_b := Color("#ef4444")
				if state != null:
					if state.strategies_catalog.has(state.strategy_a_id):
						col_a = Color.from_string((state.strategies_catalog[state.strategy_a_id] as EvoTypes.StrategyDef).color, col_a)
					if state.strategies_catalog.has(state.strategy_b_id):
						col_b = Color.from_string((state.strategies_catalog[state.strategy_b_id] as EvoTypes.StrategyDef).color, col_b)
				_add_legend_row(hud._legend_vbox, col_a, EvoUiStyle.tr_text(lang, "Dominio Estrategia A (urbano y rural)", "Strategy A Control (urban & rural)"))
				_add_legend_row(hud._legend_vbox, col_b, EvoUiStyle.tr_text(lang, "Dominio Estrategia B (urbano y rural)", "Strategy B Control (urban & rural)"))
			_add_legend_row(hud._legend_vbox, Color("#fbbf24"), EvoUiStyle.tr_text(lang, "Frontera exterior continua de cada bando", "Continuous outer border per realm"))
			_add_legend_row(hud._legend_vbox, Color("#94a3b8"), EvoUiStyle.tr_text(lang, "Tierra salvaje sin reclamar", "Unclaimed wild territory"))
		_:
			title.text = EvoUiStyle.tr_text(lang, "🌿 Lente: Bioma y Asentamientos", "🌿 Lens: Biome & Settlements")
			for b_id in EvoTypes.BIOMES:
				_add_legend_row(hud._legend_vbox, EvoUiStyle.get_biome_color(b_id), EvoUiStyle.get_biome_label(b_id, lang), b_id)
			var tier_lbl := Label.new()
			tier_lbl.text = EvoUiStyle.tr_text(
				lang,
				"Aldeas: I Campamento · II Aldea · III Villa · IV Metrópolis\nRural: 🌾 Cultivos · 🐑 Pastos · 🏚️ Ruinas · 🏰 Murallas (Nv.1–3)",
				"Villages: I Camp · II Village · III Town · IV Metropolis\nRural: 🌾 Crops · 🐑 Pasture · 🏚️ Ruins · 🏰 Perimeter Walls (Lv.1–3)"
			)
			tier_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tier_lbl.add_theme_font_size_override("font_size", 10)
			tier_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
			hud._legend_vbox.add_child(tier_lbl)


static func _add_legend_row(vbox: VBoxContainer, color: Color, text: String, icon_key: String = "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	vbox.add_child(row)

	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(10, 10)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = color
	row.add_child(sw)

	if icon_key != "":
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(12, 12)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.texture = EvoUiStyle.get_pixel_icon(icon_key)
		row.add_child(icon_rect)

	var lbl := Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_INK)
	row.add_child(lbl)
