class_name EvoHudHotbarDock
extends Control

signal play_pause_toggled(is_playing: bool)
signal step_requested()
signal speed_cycled(speed_index: int)
signal follow_events_toggled(enabled: bool)
signal lens_changed(lens_id: String)
signal legend_toggled(is_open: bool)
signal interaction_filter_changed(filter_id: String)
signal intentions_toggled(enabled: bool)
signal fit_map_requested()
signal tool_changed(tool_id: String, sub_mode: String, brush_radius: int)
signal sea_level_change_requested(delta: float)
signal lineage_clear_requested()

const HOTBAR_SLOTS_DEF: Array[Dictionary] = [
	{"slot": 0, "key": "1", "tool": "inspect", "sub": "", "icon": "tool_inspect", "cost": 0},
	{"slot": 1, "key": "2", "tool": "set_biome", "sub": "tropical_forest", "icon": "tool_tropical", "cost": 10},
	{"slot": 2, "key": "3", "tool": "set_biome", "sub": "savanna", "icon": "tool_savanna", "cost": 10},
	{"slot": 3, "key": "4", "tool": "set_biome", "sub": "arid_steppe", "icon": "tool_arid", "cost": 10},
	{"slot": 4, "key": "5", "tool": "set_biome", "sub": "tundra", "icon": "tool_tundra", "cost": 10},
	{"slot": 5, "key": "6", "tool": "adjust_altitude", "sub": "raise", "icon": "tool_raise", "cost": 15},
	{"slot": 6, "key": "7", "tool": "adjust_altitude", "sub": "lower", "icon": "tool_lower", "cost": 15},
	{"slot": 7, "key": "8", "tool": "adjust_carrying_capacity", "sub": "enrich", "icon": "tool_enrich", "cost": 10},
	{"slot": 8, "key": "9", "tool": "adjust_carrying_capacity", "sub": "deplete", "icon": "tool_deplete", "cost": 10},
	{"slot": 9, "key": "0", "tool": "sea_level", "sub": "sea_level", "icon": "tool_sealevel", "cost": 25}
]

const LENS_IDS: Array[String] = ["biome", "food", "health", "diplomacy", "territory"]
const INTERACTION_FILTER_IDS: Array[String] = ["all", "conflict", "diplomacy", "economy", "ecology"]
const SPEED_LABELS: Array[String] = ["0.5×", "1×", "3×"]

var play_button: Button
var step_button: Button
var speed_button: Button
var follow_events_button: Button
var intentions_button: Button

var _lang: String = "es"
var _last_state: EvoTypes.WorldState = null
var _is_playing: bool = false
var _startup_blocked: bool = false
var _speed_index: int = 1
var _active_lens: String = "biome"
var _interaction_filter: String = "all"
var _active_tool: String = "inspect"
var _active_sub_mode: String = "savanna"
var _brush_radius: int = 1
var _tray_open: bool = false
var _highlighted_lineage_id: String = ""
var _highlighted_lineage_name: String = ""
var _last_lens_banner_key: String = ""
var _last_legend_key: String = ""

var _play_glyph: EvoUiWidgets.VectorGlyph
var _play_lbl: Label
var _step_glyph: EvoUiWidgets.VectorGlyph
var _step_lbl: Label
var _lens_buttons: Dictionary = {} # lens_id -> Button
var _legend_btn: Button
var _filter_buttons: Dictionary = {} # filter_id -> Button
var _fit_btn: Button
var _tools_btn: Button
var _tools_glyph: EvoUiWidgets.VectorGlyph
var _tools_lbl: Label

var _tray_anchor: CenterContainer
var _tray_panel: PanelContainer
var _slot_buttons: Array[Button] = []
var _slot_glyphs: Array[EvoUiWidgets.VectorGlyph] = []
var _radius_1_btn: Button
var _radius_2_btn: Button
var _sub_row: HBoxContainer
var _sea_plus_btn: Button
var _sea_minus_btn: Button
var _extra_biome_btns: Dictionary = {} # biome_id -> Button

var _legend_panel: PanelContainer
var _legend_vbox: VBoxContainer

var _status_banner_anchor: CenterContainer
var _lens_banner: PanelContainer
var _lens_banner_title: Label
var _lens_swatches_row: HBoxContainer
var _lens_reset_btn: Button
var _lineage_chip: PanelContainer
var _lineage_chip_lbl: Label
var _lineage_clear_btn: Button


func setup(lang: String = "es") -> void:
	_lang = lang
	if play_button != null:
		set_language(lang)
		return

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 18

	_build_main_dock()
	_build_terraform_tray()
	_build_legend_popover()
	_build_status_banners()
	set_language(lang)


func refresh(state: EvoTypes.WorldState, lang: String) -> void:
	_last_state = state
	_lang = lang
	if _highlighted_lineage_id != "":
		_refresh_lineage_chip_label()
	if _legend_panel != null and _legend_panel.visible:
		_rebuild_legend_content()


func set_language(lang: String) -> void:
	_lang = lang
	_update_playback_visuals()
	_update_lens_visuals()
	_update_filter_visuals()
	_update_tools_visuals()
	_update_status_banners()
	if _legend_panel != null and _legend_panel.visible:
		_rebuild_legend_content()


func set_playing_state(is_playing: bool) -> void:
	_is_playing = is_playing
	_update_playback_visuals()


func set_startup_blocked(blocked: bool) -> void:
	_startup_blocked = blocked
	if play_button != null:
		play_button.disabled = blocked
	if step_button != null:
		step_button.disabled = blocked


func cycle_speed() -> void:
	_speed_index = (_speed_index + 1) % SPEED_LABELS.size()
	_update_playback_visuals()
	speed_cycled.emit(_speed_index)


func set_lens(lens_id: String, emit_sig: bool = false) -> void:
	if not LENS_IDS.has(lens_id):
		return
	_active_lens = lens_id
	_update_lens_visuals()
	_update_status_banners()
	if _legend_panel != null and _legend_panel.visible:
		_rebuild_legend_content()
	if emit_sig:
		lens_changed.emit(_active_lens)


func cycle_lens() -> void:
	var next_idx := (LENS_IDS.find(_active_lens) + 1) % LENS_IDS.size()
	set_lens(LENS_IDS[next_idx], true)


func set_interaction_filter(filter_id: String, emit_sig: bool = false) -> void:
	if not INTERACTION_FILTER_IDS.has(filter_id):
		return
	if _interaction_filter == filter_id and not emit_sig:
		return
	_interaction_filter = filter_id
	_update_filter_visuals()
	if emit_sig:
		interaction_filter_changed.emit(_interaction_filter)


func get_interaction_filter() -> String:
	return _interaction_filter


func select_hotbar_slot(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= HOTBAR_SLOTS_DEF.size():
		return
	var def: Dictionary = HOTBAR_SLOTS_DEF[slot_idx]
	_active_tool = str(def["tool"])
	var sub := str(def["sub"])
	if sub != "":
		_active_sub_mode = sub
	set_tray_open(_active_tool != "inspect")
	_update_tools_visuals()
	tool_changed.emit(_active_tool, _active_sub_mode, _brush_radius)


func set_tool(tool_id: String, sub_mode: String = "", emit_sig: bool = true) -> void:
	_active_tool = tool_id
	if sub_mode != "":
		_active_sub_mode = sub_mode
	elif tool_id == "set_biome" and not EvoTypes.BIOMES.has(_active_sub_mode):
		_active_sub_mode = "savanna"
	elif tool_id == "adjust_altitude" and not (_active_sub_mode in ["raise", "lower"]):
		_active_sub_mode = "raise"
	elif tool_id == "adjust_carrying_capacity" and not (_active_sub_mode in ["enrich", "deplete"]):
		_active_sub_mode = "enrich"
	set_tray_open(_active_tool != "inspect")
	_update_tools_visuals()
	if emit_sig:
		tool_changed.emit(_active_tool, _active_sub_mode, _brush_radius)


func set_brush_radius(radius: int, emit_sig: bool = true) -> void:
	_brush_radius = clampi(radius, 1, 2)
	_update_tools_visuals()
	if emit_sig:
		tool_changed.emit(_active_tool, _active_sub_mode, _brush_radius)


func set_tray_open(open: bool) -> void:
	if open and is_legend_open():
		set_legend_open(false)
	_tray_open = open
	if _tray_anchor != null:
		_tray_anchor.visible = open
	_update_tools_visuals()
	_update_status_banners()


func is_tray_open() -> bool:
	return _tray_open


func set_legend_open(open: bool) -> void:
	if _legend_panel == null or _legend_panel.visible == open:
		return
	if open and _tray_open:
		set_tray_open(false)
	_legend_panel.visible = open
	EvoUiStyle.style_button(_legend_btn, "active" if open else "ghost")
	if open:
		_rebuild_legend_content()
	_update_status_banners()


func is_legend_open() -> bool:
	return _legend_panel != null and _legend_panel.visible


func set_highlighted_lineage(lineage_id: String, lineage_name: String = "") -> void:
	_highlighted_lineage_id = lineage_id
	_highlighted_lineage_name = lineage_name
	_update_status_banners()


func is_status_banner_visible() -> bool:
	return _status_banner_anchor != null and _status_banner_anchor.visible


func get_active_tool() -> String:
	return _active_tool


func get_active_sub_mode() -> String:
	return _active_sub_mode


func get_brush_radius() -> int:
	return _brush_radius


func _build_main_dock() -> void:
	var center := CenterContainer.new()
	center.anchor_left = 0.0
	center.anchor_right = 1.0
	center.anchor_top = 1.0
	center.anchor_bottom = 1.0
	center.offset_top = -60
	center.offset_bottom = -12
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var dock := PanelContainer.new()
	dock.custom_minimum_size = Vector2(0, 48)
	dock.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(10, 6, EvoUiStyle.RADIUS_LG))
	center.add_child(dock)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	dock.add_child(row)

	# Cluster 1: Playback
	var play_cluster := HBoxContainer.new()
	play_cluster.alignment = BoxContainer.ALIGNMENT_CENTER
	play_cluster.add_theme_constant_override("separation", 4)
	row.add_child(play_cluster)

	var play_parts := _make_icon_label_button("play", "primary", func() -> void:
		if _startup_blocked:
			return
		_is_playing = not _is_playing
		_update_playback_visuals()
		play_pause_toggled.emit(_is_playing)
	)
	play_button = play_parts["btn"] as Button
	_play_glyph = play_parts["glyph"] as EvoUiWidgets.VectorGlyph
	_play_lbl = play_parts["lbl"] as Label
	play_cluster.add_child(play_parts["wrap"] as Control)

	var step_parts := _make_icon_label_button("step", "secondary", func() -> void:
		if _startup_blocked:
			return
		step_requested.emit()
	)
	step_button = step_parts["btn"] as Button
	_step_glyph = step_parts["glyph"] as EvoUiWidgets.VectorGlyph
	_step_lbl = step_parts["lbl"] as Label
	_step_lbl.text = "+1"
	EvoUiStyle.style_label(_step_lbl, "mono")
	play_cluster.add_child(step_parts["wrap"] as Control)

	speed_button = Button.new()
	speed_button.custom_minimum_size = Vector2(40, 32)
	EvoUiStyle.style_button(speed_button, "secondary")
	speed_button.add_theme_font_override("font", EvoUiStyle.get_mono_font())
	speed_button.pressed.connect(cycle_speed)
	play_cluster.add_child(speed_button)

	follow_events_button = EvoUiWidgets.make_icon_button("camera", "", "ghost", 15.0, Vector2(30, 32))
	follow_events_button.toggle_mode = true
	follow_events_button.button_pressed = false
	follow_events_button.toggled.connect(func(on: bool) -> void:
		EvoUiWidgets.set_icon_button_variant(follow_events_button, "active" if on else "ghost")
		follow_events_toggled.emit(on)
	)
	play_cluster.add_child(follow_events_button)

	row.add_child(VSeparator.new())

	# Cluster 2: Map Lenses + Legend Popover
	var lens_cluster := HBoxContainer.new()
	lens_cluster.alignment = BoxContainer.ALIGNMENT_CENTER
	lens_cluster.add_theme_constant_override("separation", 3)
	row.add_child(lens_cluster)

	for l_id in LENS_IDS:
		var l_btn := Button.new()
		l_btn.custom_minimum_size = Vector2(0, 32)
		EvoUiStyle.style_button(l_btn, "ghost")
		l_btn.pressed.connect(set_lens.bind(l_id, true))
		lens_cluster.add_child(l_btn)
		_lens_buttons[l_id] = l_btn

	_legend_btn = Button.new()
	_legend_btn.text = "?"
	_legend_btn.custom_minimum_size = Vector2(28, 32)
	EvoUiStyle.style_button(_legend_btn, "ghost")
	_legend_btn.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_legend_btn.pressed.connect(func() -> void:
		var next_open := not is_legend_open()
		set_legend_open(next_open)
		legend_toggled.emit(next_open)
	)
	lens_cluster.add_child(_legend_btn)

	row.add_child(VSeparator.new())

	# Cluster 3: Interaction Layer Filter + Intentions + Fit Map
	var filter_cluster := HBoxContainer.new()
	filter_cluster.alignment = BoxContainer.ALIGNMENT_CENTER
	filter_cluster.add_theme_constant_override("separation", 3)
	row.add_child(filter_cluster)

	var all_btn := Button.new()
	all_btn.custom_minimum_size = Vector2(38, 32)
	EvoUiStyle.style_button(all_btn, "active")
	all_btn.pressed.connect(set_interaction_filter.bind("all", true))
	filter_cluster.add_child(all_btn)
	_filter_buttons["all"] = all_btn

	for f_id: String in ["conflict", "diplomacy", "economy", "ecology"]:
		var f_btn := EvoUiWidgets.make_icon_button(f_id, "", "ghost", 14.0, Vector2(30, 32))
		f_btn.pressed.connect(set_interaction_filter.bind(f_id, true))
		filter_cluster.add_child(f_btn)
		_filter_buttons[f_id] = f_btn

	intentions_button = EvoUiWidgets.make_icon_button("eye", "", "ghost", 15.0, Vector2(30, 32))
	intentions_button.toggle_mode = true
	intentions_button.button_pressed = EvoUserSettings.show_intentions_overlay
	intentions_button.toggled.connect(func(on: bool) -> void:
		EvoUiWidgets.set_icon_button_variant(intentions_button, "active" if on else "ghost")
		intentions_toggled.emit(on)
	)
	filter_cluster.add_child(intentions_button)

	_fit_btn = EvoUiWidgets.make_icon_button("fit", "", "ghost", 15.0, Vector2(30, 32))
	_fit_btn.pressed.connect(fit_map_requested.emit)
	filter_cluster.add_child(_fit_btn)

	row.add_child(VSeparator.new())

	# Cluster 4: Terraform Tools Drawer Toggle
	var tools_parts := _make_icon_label_button("tools", "secondary", func() -> void:
		set_tray_open(not _tray_open)
	)
	_tools_btn = tools_parts["btn"] as Button
	_tools_glyph = tools_parts["glyph"] as EvoUiWidgets.VectorGlyph
	_tools_lbl = tools_parts["lbl"] as Label
	row.add_child(tools_parts["wrap"] as Control)


func _build_terraform_tray() -> void:
	_tray_anchor = CenterContainer.new()
	_tray_anchor.visible = false
	_tray_anchor.anchor_left = 0.0
	_tray_anchor.anchor_right = 1.0
	_tray_anchor.anchor_top = 1.0
	_tray_anchor.anchor_bottom = 1.0
	_tray_anchor.offset_top = -120
	_tray_anchor.offset_bottom = -66
	_tray_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_anchor.z_index = 22
	add_child(_tray_anchor)

	_tray_panel = PanelContainer.new()
	_tray_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(10, 6, EvoUiStyle.RADIUS_LG))
	_tray_anchor.add_child(_tray_panel)

	var tray_vb := VBoxContainer.new()
	tray_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	tray_vb.add_theme_constant_override("separation", 6)
	_tray_panel.add_child(tray_vb)

	_sub_row = HBoxContainer.new()
	_sub_row.visible = false
	_sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_sub_row.add_theme_constant_override("separation", 5)
	tray_vb.add_child(_sub_row)

	_sea_plus_btn = Button.new()
	_sea_plus_btn.custom_minimum_size = Vector2(0, 26)
	EvoUiStyle.style_button(_sea_plus_btn, "secondary")
	_sea_plus_btn.pressed.connect(sea_level_change_requested.emit.bind(0.05))
	_sub_row.add_child(_sea_plus_btn)

	_sea_minus_btn = Button.new()
	_sea_minus_btn.custom_minimum_size = Vector2(0, 26)
	EvoUiStyle.style_button(_sea_minus_btn, "secondary")
	_sea_minus_btn.pressed.connect(sea_level_change_requested.emit.bind(-0.05))
	_sub_row.add_child(_sea_minus_btn)

	_sub_row.add_child(VSeparator.new())

	for extra_b: String in ["coastal_shallows", "ocean", "high_mountain"]:
		var b_btn := Button.new()
		b_btn.custom_minimum_size = Vector2(0, 26)
		EvoUiStyle.style_button(b_btn, "secondary")
		b_btn.pressed.connect(set_tool.bind("set_biome", extra_b, true))
		_sub_row.add_child(b_btn)
		_extra_biome_btns[extra_b] = b_btn

	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 4)
	tray_vb.add_child(slots_row)

	_slot_buttons.clear()
	_slot_glyphs.clear()
	for slot_def in HOTBAR_SLOTS_DEF:
		var s_idx := int(slot_def["slot"])
		var key_str := str(slot_def["key"])
		var icon_name := str(slot_def["icon"])
		var cost_val := int(slot_def["cost"])

		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(40, 40)
		EvoUiStyle.style_button(slot_btn, "secondary")
		slot_btn.pressed.connect(select_hotbar_slot.bind(s_idx))
		slots_row.add_child(slot_btn)
		_slot_buttons.append(slot_btn)

		var overlay := Control.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(overlay)

		var key_lbl := Label.new()
		key_lbl.text = key_str
		key_lbl.position = Vector2(4, 1)
		EvoUiStyle.style_label(key_lbl, "mono")
		key_lbl.add_theme_font_size_override("font_size", 10)
		key_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MUTED)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(key_lbl)

		var glyph := EvoUiWidgets.VectorGlyph.new(icon_name, _slot_glyph_color(icon_name), 20.0)
		glyph.position = Vector2(10, 7)
		glyph.size = Vector2(20, 20)
		overlay.add_child(glyph)
		_slot_glyphs.append(glyph)

		if cost_val > 0:
			var cost_lbl := Label.new()
			cost_lbl.text = str(cost_val)
			cost_lbl.position = Vector2(14, 26)
			cost_lbl.size = Vector2(23, 12)
			cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			EvoUiStyle.style_label(cost_lbl, "mono")
			cost_lbl.add_theme_font_size_override("font_size", 10)
			cost_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
			cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(cost_lbl)

	slots_row.add_child(VSeparator.new())

	var rad_box := HBoxContainer.new()
	rad_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rad_box.add_theme_constant_override("separation", 3)
	slots_row.add_child(rad_box)

	_radius_1_btn = Button.new()
	_radius_1_btn.text = "1×"
	_radius_1_btn.custom_minimum_size = Vector2(36, 36)
	EvoUiStyle.style_button(_radius_1_btn, "active")
	_radius_1_btn.add_theme_font_override("font", EvoUiStyle.get_mono_font())
	_radius_1_btn.pressed.connect(set_brush_radius.bind(1, true))
	rad_box.add_child(_radius_1_btn)

	_radius_2_btn = Button.new()
	_radius_2_btn.text = "7×"
	_radius_2_btn.custom_minimum_size = Vector2(36, 36)
	EvoUiStyle.style_button(_radius_2_btn, "secondary")
	_radius_2_btn.add_theme_font_override("font", EvoUiStyle.get_mono_font())
	_radius_2_btn.pressed.connect(set_brush_radius.bind(2, true))
	rad_box.add_child(_radius_2_btn)


func _build_legend_popover() -> void:
	_legend_panel = PanelContainer.new()
	_legend_panel.visible = false
	_legend_panel.anchor_left = 0.5
	_legend_panel.anchor_right = 0.5
	_legend_panel.anchor_top = 1.0
	_legend_panel.anchor_bottom = 1.0
	_legend_panel.offset_left = -180
	_legend_panel.offset_right = 180
	_legend_panel.offset_top = -376
	_legend_panel.offset_bottom = -68
	_legend_panel.z_index = 30
	_legend_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(12, 10, EvoUiStyle.RADIUS_LG))
	add_child(_legend_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_legend_panel.add_child(scroll)

	_legend_vbox = VBoxContainer.new()
	_legend_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_legend_vbox)


func _build_status_banners() -> void:
	_status_banner_anchor = CenterContainer.new()
	_status_banner_anchor.visible = false
	_status_banner_anchor.anchor_left = 0.0
	_status_banner_anchor.anchor_right = 1.0
	_status_banner_anchor.anchor_top = 1.0
	_status_banner_anchor.anchor_bottom = 1.0
	_status_banner_anchor.offset_top = -98
	_status_banner_anchor.offset_bottom = -66
	_status_banner_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_banner_anchor.z_index = 21
	add_child(_status_banner_anchor)

	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 8)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_banner_anchor.add_child(strip)

	_lens_banner = PanelContainer.new()
	_lens_banner.visible = false
	_lens_banner.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(10, 4, EvoUiStyle.RADIUS_MD))
	strip.add_child(_lens_banner)

	var lens_hb := HBoxContainer.new()
	lens_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	lens_hb.add_theme_constant_override("separation", 8)
	_lens_banner.add_child(lens_hb)

	_lens_banner_title = Label.new()
	EvoUiStyle.style_label(_lens_banner_title, "secondary")
	_lens_banner_title.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_lens_banner_title.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	lens_hb.add_child(_lens_banner_title)

	lens_hb.add_child(VSeparator.new())

	_lens_swatches_row = HBoxContainer.new()
	_lens_swatches_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_lens_swatches_row.add_theme_constant_override("separation", 10)
	lens_hb.add_child(_lens_swatches_row)

	lens_hb.add_child(VSeparator.new())

	_lens_reset_btn = Button.new()
	_lens_reset_btn.custom_minimum_size = Vector2(0, 22)
	EvoUiStyle.style_button(_lens_reset_btn, "secondary")
	_lens_reset_btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_lens_reset_btn.pressed.connect(set_lens.bind("biome", true))
	lens_hb.add_child(_lens_reset_btn)

	_lineage_chip = PanelContainer.new()
	_lineage_chip.visible = false
	_lineage_chip.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 4, EvoUiStyle.RADIUS_MD, EvoUiStyle.ACCENT_GOLD_BRIGHT))
	strip.add_child(_lineage_chip)

	var lin_hb := HBoxContainer.new()
	lin_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	lin_hb.add_theme_constant_override("separation", 6)
	_lineage_chip.add_child(lin_hb)

	_lineage_chip_lbl = Label.new()
	EvoUiStyle.style_label(_lineage_chip_lbl, "secondary")
	_lineage_chip_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_lineage_chip_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	lin_hb.add_child(_lineage_chip_lbl)

	_lineage_clear_btn = Button.new()
	_lineage_clear_btn.text = "×"
	_lineage_clear_btn.custom_minimum_size = Vector2(22, 22)
	EvoUiStyle.style_button(_lineage_clear_btn, "ghost")
	_lineage_clear_btn.pressed.connect(func() -> void:
		set_highlighted_lineage("")
		lineage_clear_requested.emit()
	)
	lin_hb.add_child(_lineage_clear_btn)


func _update_status_banners() -> void:
	if _status_banner_anchor == null:
		return
	var blocked := _tray_open or is_legend_open()
	var show_lens := (_active_lens != "biome") and not blocked
	var show_lin := (_highlighted_lineage_id != "") and not blocked
	_lens_banner.visible = show_lens
	_lineage_chip.visible = show_lin
	_status_banner_anchor.visible = show_lens or show_lin

	if show_lens:
		_rebuild_lens_banner_swatches()
	if show_lin:
		_refresh_lineage_chip_label()


func _rebuild_lens_banner_swatches() -> void:
	var key := "%s:%s" % [_active_lens, _lang]
	if _last_lens_banner_key == key:
		return
	_last_lens_banner_key = key
	_lens_banner_title.text = EvoI18n.t(_lang, "lens." + _active_lens)
	_lens_reset_btn.text = EvoI18n.t(_lang, "lens.reset_biome")

	for child in _lens_swatches_row.get_children():
		_lens_swatches_row.remove_child(child)
		child.free()

	var swatches: Array[Array] = []
	match _active_lens:
		"food":
			swatches = [
				[EvoVisualPalette.LENS_COLORS["food_scarce"], EvoUiDomainMeta.tr_text(_lang, "Escaso", "Scarce")],
				[EvoVisualPalette.LENS_COLORS["food_moderate"], EvoUiDomainMeta.tr_text(_lang, "Moderado", "Moderate")],
				[EvoVisualPalette.LENS_COLORS["food_rich"], EvoUiDomainMeta.tr_text(_lang, "Rico", "Rich")],
				[EvoVisualPalette.LENS_COLORS["food_abundant"], EvoUiDomainMeta.tr_text(_lang, "Abundante", "Abundant")],
				[EvoUiStyle.STATUS_DANGER, EvoUiDomainMeta.tr_text(_lang, "Borde: degradado", "Rim: degraded")]
			]
		"health":
			swatches = [
				[EvoVisualPalette.LENS_COLORS["health_healthy"], EvoUiDomainMeta.tr_text(_lang, "Sana", "Healthy")],
				[EvoVisualPalette.LENS_COLORS["health_susceptible"], EvoUiDomainMeta.tr_text(_lang, "Susceptible", "Susceptible")],
				[EvoVisualPalette.LENS_COLORS["health_risk"], EvoUiDomainMeta.tr_text(_lang, "Riesgo", "At Risk")],
				[EvoVisualPalette.LENS_COLORS["health_epidemic"], EvoUiDomainMeta.tr_text(_lang, "Epidemia", "Epidemic")],
				[EvoVisualPalette.LENS_COLORS["health_immune"], EvoUiDomainMeta.tr_text(_lang, "Inmune", "Immune")]
			]
		"diplomacy":
			swatches = [
				[EvoUiStyle.ACCENT_GOLD_BRIGHT, EvoUiDomainMeta.tr_text(_lang, "Seleccionado", "Selected")],
				[EvoVisualPalette.LENS_COLORS["diplomacy_ally"], EvoUiDomainMeta.tr_text(_lang, "Aliado", "Ally")],
				[EvoVisualPalette.LENS_COLORS["diplomacy_trade"], EvoUiDomainMeta.tr_text(_lang, "Comercio", "Trade")],
				[EvoVisualPalette.LENS_COLORS["diplomacy_vassal"], EvoUiDomainMeta.tr_text(_lang, "Vasallo", "Vassal")],
				[EvoVisualPalette.LENS_COLORS["diplomacy_feud"], EvoUiDomainMeta.tr_text(_lang, "Rencor", "Feud")]
			]
		"territory":
			swatches = [
				[EvoVisualPalette.FACTION_SLOT_COLORS["A"], EvoUiDomainMeta.tr_text(_lang, "Dominio", "Realm")],
				[EvoUiStyle.ACCENT_GOLD_BRIGHT, EvoUiDomainMeta.tr_text(_lang, "Borde oro: Linaje", "Gold rim: Lineage")],
				[EvoUiStyle.TEXT_MUTED, EvoUiDomainMeta.tr_text(_lang, "Salvaje", "Wild")]
			]

	for item in swatches:
		var pair := HBoxContainer.new()
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		pair.add_theme_constant_override("separation", 4)
		_lens_swatches_row.add_child(pair)

		pair.add_child(EvoUiWidgets.make_swatch(Vector2(9, 9), item[0] as Color))

		var lbl := Label.new()
		lbl.text = str(item[1])
		EvoUiStyle.style_label(lbl, "secondary")
		lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
		pair.add_child(lbl)


func _refresh_lineage_chip_label() -> void:
	if _lineage_chip_lbl == null:
		return
	var disp := _highlighted_lineage_name
	if _last_state != null and _last_state.lineage_tree.has(_highlighted_lineage_id):
		disp = (_last_state.lineage_tree[_highlighted_lineage_id] as EvoTypes.LineageNode).name
	if disp == "":
		disp = _highlighted_lineage_id
	for pfx in ["Linaje del ", "Linaje de la ", "Linaje "]:
		if disp.begins_with(pfx):
			disp = disp.substr(pfx.length())
			break
	if disp.ends_with(" Lineage"):
		disp = disp.substr(0, disp.length() - 8)
	if disp.length() > 26:
		disp = disp.substr(0, 25) + "…"
	_lineage_chip_lbl.text = EvoI18n.t(_lang, "hud.lineage_highlight", {"name": disp})
	_lineage_clear_btn.tooltip_text = EvoI18n.t(_lang, "panel.clear_highlight")


func _make_icon_label_button(glyph_name: String, variant: String, cb: Callable) -> Dictionary:
	var chip := EvoUiWidgets.make_chip_button(variant, 32.0, 9, 4, 5)
	var btn: Button = chip["btn"]
	var hb: HBoxContainer = chip["hbox"]
	btn.pressed.connect(cb)

	var fg := EvoUiStyle.TEXT_ON_ACCENT if variant == "primary" else EvoUiStyle.TEXT_PRIMARY
	var glyph := EvoUiWidgets.VectorGlyph.new(glyph_name, fg, 13.0)
	hb.add_child(glyph)

	var lbl := Label.new()
	EvoUiStyle.style_label(lbl, "body")
	lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	lbl.add_theme_color_override("font_color", fg)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)

	return {"wrap": chip["wrap"], "btn": btn, "glyph": glyph, "lbl": lbl}


func _update_playback_visuals() -> void:
	if play_button == null:
		return
	var play_variant := "active" if _is_playing else "primary"
	var play_fg := EvoUiStyle.ACCENT_GOLD_BRIGHT if _is_playing else EvoUiStyle.TEXT_ON_ACCENT
	EvoUiStyle.style_button(play_button, play_variant)
	_play_glyph.set_glyph("pause" if _is_playing else "play", play_fg, 13.0)
	_play_lbl.text = EvoI18n.t(_lang, "top.pause" if _is_playing else "top.play")
	_play_lbl.add_theme_color_override("font_color", play_fg)
	play_button.tooltip_text = EvoUiDomainMeta.tr_text(_lang, "Reproducir / Pausar (Espacio)", "Play / Pause (Space)")

	step_button.tooltip_text = EvoI18n.t(_lang, "top.step")
	speed_button.text = SPEED_LABELS[_speed_index]
	EvoUiStyle.style_button(speed_button, "active" if _speed_index != 1 else "secondary")
	speed_button.tooltip_text = EvoUiDomainMeta.tr_text(_lang, "Velocidad de simulación", "Simulation speed")

	follow_events_button.tooltip_text = EvoUiDomainMeta.tr_text(
		_lang,
		"Seguir eventos clave del turno",
		"Follow key turn events"
	)
	EvoUiWidgets.set_icon_button_variant(
		follow_events_button,
		"active" if follow_events_button.button_pressed else "ghost"
	)


func _update_lens_visuals() -> void:
	for l_id in LENS_IDS:
		var btn := _lens_buttons[l_id] as Button
		btn.text = _lens_short_label(_lang, l_id)
		btn.tooltip_text = EvoI18n.t(_lang, "lens." + l_id)
		EvoUiStyle.style_button(btn, "active" if _active_lens == l_id else "ghost")
	_legend_btn.tooltip_text = EvoUiDomainMeta.tr_text(_lang, "Leyenda del mapa e interacciones", "Map & interaction legend")
	EvoUiStyle.style_button(_legend_btn, "active" if is_legend_open() else "ghost")


func _update_filter_visuals() -> void:
	var all_btn := _filter_buttons["all"] as Button
	all_btn.text = EvoI18n.t(_lang, "filter.interaction.all")
	all_btn.tooltip_text = EvoUiDomainMeta.tr_text(_lang, "Mostrar todas las interacciones", "Show all interactions")
	EvoUiStyle.style_button(all_btn, "active" if _interaction_filter == "all" else "ghost")

	for f_id: String in ["conflict", "diplomacy", "economy", "ecology"]:
		var btn := _filter_buttons[f_id] as Button
		var active := _interaction_filter == f_id
		btn.tooltip_text = EvoI18n.t(_lang, "filter.interaction." + f_id)
		_apply_semantic_filter_style(btn, f_id, active)

	intentions_button.tooltip_text = EvoI18n.t(_lang, "ui.intentions")
	intentions_button.set_pressed_no_signal(EvoUserSettings.show_intentions_overlay)
	EvoUiWidgets.set_icon_button_variant(
		intentions_button,
		"active" if EvoUserSettings.show_intentions_overlay else "ghost"
	)
	_fit_btn.tooltip_text = EvoI18n.t(_lang, "camera.fit_map") + " (F)"


func _apply_semantic_filter_style(btn: Button, filter_id: String, active: bool) -> void:
	if not active:
		EvoUiWidgets.set_icon_button_variant(btn, "ghost")
		return
	var accent := _filter_accent(filter_id)
	btn.remove_meta("_evo_btn_variant")
	var bg := Color(accent.r, accent.g, accent.b, 0.24)
	var style := EvoUiStyle.make_button_style(bg, accent, 2, 6, 4)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	btn.add_theme_stylebox_override("focus", style)
	var glyph := btn.get_meta("_evo_glyph") as EvoUiWidgets.VectorGlyph
	glyph.set_glyph(filter_id, accent.lightened(0.28), glyph.glyph_size)


func _update_tools_visuals() -> void:
	if _tools_btn == null:
		return
	var active_idx := get_active_hotbar_slot_index(_active_tool, _active_sub_mode)
	var is_editing := _active_tool != "inspect"
	var variant := "active" if (is_editing or _tray_open) else "secondary"
	var fg := EvoUiStyle.ACCENT_GOLD_BRIGHT if (is_editing or _tray_open) else EvoUiStyle.TEXT_PRIMARY
	EvoUiStyle.style_button(_tools_btn, variant)
	_tools_glyph.set_glyph("tools", fg, 13.0)
	_tools_lbl.add_theme_color_override("font_color", fg)

	if is_editing:
		var cost := int(HOTBAR_SLOTS_DEF[active_idx]["cost"])
		_tools_lbl.text = "%s · ⚡%d" % [_short_tool_name(_lang, active_idx), cost]
	else:
		_tools_lbl.text = EvoI18n.t(_lang, "ui.tools")
	_tools_btn.tooltip_text = EvoUiDomainMeta.tr_text(
		_lang,
		"Herramientas de terraformación (Teclas 1–0)",
		"Terraforming tools (Keys 1–0)"
	)

	for i in range(_slot_buttons.size()):
		var btn := _slot_buttons[i]
		var info := get_slot_title_and_desc(_lang, i)
		var icon_name := str(HOTBAR_SLOTS_DEF[i]["icon"])
		btn.tooltip_text = "[%s] %s\n%s" % [str(HOTBAR_SLOTS_DEF[i]["key"]), info["title"], info["desc"]]
		var is_sel := i == active_idx
		EvoUiStyle.style_button(btn, "active" if is_sel else "secondary")
		var base_col := _slot_glyph_color(icon_name)
		_slot_glyphs[i].set_glyph(icon_name, EvoUiStyle.ACCENT_GOLD_BRIGHT if is_sel else base_col, 20.0)

	_radius_1_btn.tooltip_text = EvoI18n.t(_lang, "tool.brush_small")
	_radius_2_btn.tooltip_text = EvoI18n.t(_lang, "tool.brush_large")
	EvoUiStyle.style_button(_radius_1_btn, "active" if _brush_radius == 1 else "secondary")
	EvoUiStyle.style_button(_radius_2_btn, "active" if _brush_radius == 2 else "secondary")

	var show_sub := (_active_tool == "sea_level") or (_active_tool == "set_biome" and _active_sub_mode in ["coastal_shallows", "ocean", "high_mountain"])
	_sub_row.visible = show_sub
	_tray_anchor.offset_top = -156 if show_sub else -120
	_sea_plus_btn.text = EvoUiDomainMeta.tr_text(_lang, "+5% Mar (⚡25)", "+5% Sea (⚡25)")
	_sea_minus_btn.text = EvoUiDomainMeta.tr_text(_lang, "-5% Mar (⚡25)", "-5% Sea (⚡25)")
	for extra_b in _extra_biome_btns.keys():
		var b_btn := _extra_biome_btns[extra_b] as Button
		b_btn.text = EvoUiDomainMeta.get_biome_label(str(extra_b), _lang)
		EvoUiStyle.style_button(b_btn, "active" if (_active_tool == "set_biome" and _active_sub_mode == str(extra_b)) else "secondary")


func _compute_legend_key() -> String:
	var key := "%s|%s" % [_active_lens, _lang]
	if _active_lens == "territory" and _last_state != null:
		var slot_parts: Array[String] = []
		var seen: Dictionary = {}
		for d: EvoTypes.Deme in _last_state.demes.values():
			if not seen.has(d.faction_slot):
				seen[d.faction_slot] = true
				slot_parts.append("%s:%s:%s" % [d.faction_slot, d.strategy_id, d.color])
		slot_parts.sort()
		key += "|" + ",".join(slot_parts)
	return key


func _rebuild_legend_content() -> void:
	var key := _compute_legend_key()
	if key == _last_legend_key:
		return
	_last_legend_key = key

	for child in _legend_vbox.get_children():
		_legend_vbox.remove_child(child)
		child.free()

	_legend_vbox.add_child(EvoUiWidgets.make_section_header(_lens_legend_title(_lang, _active_lens)))

	match _active_lens:
		"food":
			_add_legend_row(EvoVisualPalette.LENS_COLORS["food_scarce"], EvoUiDomainMeta.tr_text(_lang, "Escaso · Biomasa muy baja", "Scarce · Very low biomass"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["food_moderate"], EvoUiDomainMeta.tr_text(_lang, "Moderado · Reserva intermedia", "Moderate · Mid-level food"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["food_rich"], EvoUiDomainMeta.tr_text(_lang, "Rico · Alta fertilidad", "Rich · High fertility"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["food_abundant"], EvoUiDomainMeta.tr_text(_lang, "Abundante · Biomasa plena", "Abundant · Peak biomass"))
			_add_legend_row(EvoUiStyle.STATUS_DANGER, EvoUiDomainMeta.tr_text(_lang, "Borde rojo sólido · Suelo degradado (K/Kmax < 60%)", "Solid red rim · Degraded soil (K/Kmax < 60%)"))
		"health":
			_add_legend_row(EvoVisualPalette.LENS_COLORS["health_healthy"], EvoUiDomainMeta.tr_text(_lang, "Sana · Salubridad ≥ 70% (resiste contagio)", "Healthy · Salubrity ≥ 70% (resists contagion)"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["health_susceptible"], EvoUiDomainMeta.tr_text(_lang, "Susceptible · Salubridad 48–69%", "Susceptible · Salubrity 48–69%"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["health_risk"], EvoUiDomainMeta.tr_text(_lang, "En riesgo · Salubridad < 48%", "At Risk · Salubrity < 48%"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["health_epidemic"], EvoUiDomainMeta.tr_text(_lang, "Epidemia activa y contagio", "Active epidemic & contagion"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["health_immune"], EvoUiDomainMeta.tr_text(_lang, "Inmune · Inmunidad post-epidemia", "Immune · Post-epidemic immunity"))
		"diplomacy":
			_add_legend_row(EvoUiStyle.ACCENT_GOLD_BRIGHT, EvoUiDomainMeta.tr_text(_lang, "Asentamiento seleccionado", "Selected settlement"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["diplomacy_ally"], EvoUiDomainMeta.tr_text(_lang, "Aliado · Pacto formal activo", "Ally · Active formal pact"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["diplomacy_trade"], EvoUiDomainMeta.tr_text(_lang, "Comercio · Socio comercial", "Trade · Trading partner"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["diplomacy_vassal"], EvoUiDomainMeta.tr_text(_lang, "Vasallo / Señor tributario", "Vassal / Tributary overlord"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["diplomacy_feud"], EvoUiDomainMeta.tr_text(_lang, "Rencor · Asedio u hostilidad", "Feud · Siege or hostility"))
			_add_legend_row(EvoVisualPalette.LENS_COLORS["diplomacy_truce"], EvoUiDomainMeta.tr_text(_lang, "Tregua activa", "Active truce"))
		"territory":
			if _last_state != null:
				var shown: Dictionary = {}
				for d: EvoTypes.Deme in _last_state.demes.values():
					if shown.has(d.faction_slot):
						continue
					shown[d.faction_slot] = true
					var col := EvoVisualPalette.resolve_deme_color(d, _last_state, EvoUiStyle.STATUS_OK)
					var label := d.faction_slot
					if _last_state.strategies_catalog.has(d.strategy_id):
						var sdef: EvoTypes.StrategyDef = _last_state.strategies_catalog[d.strategy_id]
						label = EvoI18n.strategy_name(_lang, sdef)
					_add_legend_row(col, "%s · %s" % [d.faction_slot, label])
			_add_legend_row(EvoUiStyle.ACCENT_GOLD_BRIGHT, EvoUiDomainMeta.tr_text(_lang, "Borde dorado · Linaje resaltado", "Gold rim · Highlighted lineage"))
			_add_legend_row(EvoUiStyle.TEXT_MUTED, EvoUiDomainMeta.tr_text(_lang, "Tierra salvaje sin reclamar", "Unclaimed wild territory"))
		_:
			for b_id in EvoTypes.BIOMES:
				_add_legend_row(EvoVisualPalette.get_biome_color(b_id), EvoUiDomainMeta.get_biome_label(b_id, _lang))
			_add_legend_row(EvoUiStyle.STATUS_WARN, EvoUiDomainMeta.tr_text(_lang, "Clima · Sequía (-35%), Helada (-25%), Floración (+25%)", "Weather · Drought (-35%), Frost (-25%), Bloom (+25%)"))
			_add_legend_row(EvoVisualPalette.get_biome_color("arid_steppe").darkened(0.25), EvoUiDomainMeta.tr_text(_lang, "Salud ecológica · El suelo agotado (< 65% K) se seca", "Ecological health · Depleted soil (< 65% K) dries out"))
			_add_legend_row(EvoUiStyle.ACCENT_BRASS, EvoUiDomainMeta.tr_text(_lang, "Rutas en tierra · Caminos, arcos de pacto y caravanas", "Ground routes · Stone roads, pact arches & caravans"))

	_legend_vbox.add_child(EvoUiWidgets.make_section_header(
		EvoUiDomainMeta.tr_text(_lang, "Interacciones (Mapa 3D)", "Interactions (3D Map)")
	))
	_add_legend_row(EvoVisualPalette.get_interaction_color("war"), EvoUiDomainMeta.tr_text(_lang, "⚔ Guerra · 🏰 Asedio · 🔥 Saqueo · 💔 Traición", "⚔ War · 🏰 Siege · 🔥 Raid · 💔 Betrayal"))
	_add_legend_row(EvoVisualPalette.get_interaction_color("fortify"), EvoUiDomainMeta.tr_text(_lang, "🛡 Defensa · Asalto repelido · Refuerzo aliado", "🛡 Defense · Repelled assault · Allied support"))
	_add_legend_row(EvoVisualPalette.get_interaction_color("pact"), EvoUiDomainMeta.tr_text(_lang, "🤝 Pacto · ✚ Ayuda · 🌿 Simbiosis · 🕊 Tregua", "🤝 Pact · ✚ Aid · 🌿 Symbiosis · 🕊 Truce"))
	_add_legend_row(EvoVisualPalette.get_interaction_color("trade"), EvoUiDomainMeta.tr_text(_lang, "⚖ Comercio · 👑 Tributo", "⚖ Trade · 👑 Tribute"))
	_add_legend_row(EvoVisualPalette.get_interaction_color("vassal"), EvoUiDomainMeta.tr_text(_lang, "👑 Vasallaje · ✦ Innovación cultural", "👑 Vassalage · ✦ Cultural innovation"))
	_add_legend_row(EvoVisualPalette.get_interaction_color("colonize"), EvoUiDomainMeta.tr_text(_lang, "🌱 Colonización · 🏃 Refugiados · Migración", "🌱 Colonization · 🏃 Refugees · Migration"))
	_add_legend_row(EvoVisualPalette.get_interaction_color("epidemic"), EvoUiDomainMeta.tr_text(_lang, "☣ Epidemia · Contagio", "☣ Epidemic · Contagion"))


func _add_legend_row(col: Color, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_legend_vbox.add_child(row)

	row.add_child(EvoUiWidgets.make_swatch(Vector2(10, 10), col))

	var lbl := Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(lbl, "secondary")
	lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	row.add_child(lbl)


static func _slot_glyph_color(icon_name: String) -> Color:
	match icon_name:
		"tool_tropical":
			return (EvoVisualPalette.BIOME_COLORS["tropical_forest"] as Color).lightened(0.36)
		"tool_savanna":
			return (EvoVisualPalette.BIOME_COLORS["savanna"] as Color).lightened(0.34)
		"tool_arid":
			return (EvoVisualPalette.BIOME_COLORS["arid_steppe"] as Color).lightened(0.26)
		"tool_tundra":
			return (EvoVisualPalette.BIOME_COLORS["tundra"] as Color).lightened(0.38)
		"tool_raise":
			return EvoUiStyle.ACCENT_GOLD_BRIGHT
		"tool_lower":
			return EvoUiStyle.STATUS_WARN
		"tool_enrich":
			return EvoUiStyle.STATUS_OK
		"tool_deplete":
			return EvoUiStyle.STATUS_DANGER
		"tool_sealevel":
			return EvoUiStyle.STATUS_INFO
	return EvoUiStyle.TEXT_PRIMARY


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


static func get_slot_title_and_desc(lang: String, slot_idx: int) -> Dictionary:
	var titles_es := [
		["Observar", "Inspeccionar asentamientos y hábitats (Coste: 0)"],
		["Selva Tropical", "Plantar bosque tropical húmedo (Coste: ⚡10)"],
		["Sabana", "Sembrar sabana estacional (Coste: ⚡10)"],
		["Estepa Árida", "Transformar en estepa árida (Coste: ⚡10)"],
		["Tundra", "Congelar en tundra alpina (Coste: ⚡10)"],
		["Elevar Relieve", "Elevar terreno +0.18 altitud (Coste: ⚡15)"],
		["Hundir Relieve", "Excavar terreno -0.18 altitud (Coste: ⚡15)"],
		["Enriquecer Suelo", "Aumentar capacidad de carga +25% K (Coste: ⚡10)"],
		["Agotar Suelo", "Reducir capacidad de carga -25% K (Coste: ⚡10)"],
		["Mareas y Costas", "Nivel del mar ±5% y biomas costeros/montaña (Coste: ⚡25)"]
	]
	var titles_en := [
		["Observe", "Inspect settlements and habitats (Cost: 0)"],
		["Tropical Forest", "Plant humid tropical forest (Cost: ⚡10)"],
		["Savanna", "Sow seasonal savanna (Cost: ⚡10)"],
		["Arid Steppe", "Turn into arid steppe (Cost: ⚡10)"],
		["Tundra", "Freeze into alpine tundra (Cost: ⚡10)"],
		["Raise Terrain", "Raise terrain +0.18 altitude (Cost: ⚡15)"],
		["Lower Terrain", "Excavate terrain -0.18 altitude (Cost: ⚡15)"],
		["Enrich Soil", "Boost carrying capacity +25% K (Cost: ⚡10)"],
		["Deplete Soil", "Reduce carrying capacity -25% K (Cost: ⚡10)"],
		["Tides & Coasts", "Sea level ±5% and coastal/mountain biomes (Cost: ⚡25)"]
	]
	var arr := titles_en if lang == "en" else titles_es
	var pair: Array = arr[clampi(slot_idx, 0, 9)]
	return {"title": str(pair[0]), "desc": str(pair[1])}


static func _short_tool_name(lang: String, slot_idx: int) -> String:
	var names_es := ["Observar", "Selva", "Sabana", "Estepa", "Tundra", "Elevar", "Hundir", "+K", "-K", "Mareas"]
	var names_en := ["Inspect", "Forest", "Savanna", "Steppe", "Tundra", "Raise", "Lower", "+K", "-K", "Tides"]
	var arr := names_en if lang == "en" else names_es
	return str(arr[clampi(slot_idx, 0, 9)])


static func _lens_short_label(lang: String, lens_id: String) -> String:
	match lens_id:
		"biome":
			return EvoUiDomainMeta.tr_text(lang, "Bioma", "Biome")
		"food":
			return EvoUiDomainMeta.tr_text(lang, "Alimento", "Food")
		"health":
			return EvoUiDomainMeta.tr_text(lang, "Salud", "Health")
		"diplomacy":
			return EvoUiDomainMeta.tr_text(lang, "Diplom.", "Diplom.")
		"territory":
			return EvoUiDomainMeta.tr_text(lang, "Territ.", "Territ.")
	return lens_id


static func _lens_legend_title(lang: String, lens_id: String) -> String:
	match lens_id:
		"food":
			return EvoUiDomainMeta.tr_text(lang, "Lente · Alimento y Capacidad K", "Lens · Food & Capacity K")
		"health":
			return EvoUiDomainMeta.tr_text(lang, "Lente · Salubridad y Epidemias", "Lens · Salubrity & Epidemics")
		"diplomacy":
			return EvoUiDomainMeta.tr_text(lang, "Lente · Diplomacia y Relaciones", "Lens · Diplomacy & Relations")
		"territory":
			return EvoUiDomainMeta.tr_text(lang, "Lente · Dominio Territorial", "Lens · Territorial Control")
	return EvoUiDomainMeta.tr_text(lang, "Lente · Biomas", "Lens · Biomes")


static func _filter_accent(filter_id: String) -> Color:
	match filter_id:
		"conflict":
			return EvoVisualPalette.get_interaction_color("war")
		"diplomacy":
			return EvoVisualPalette.get_interaction_color("pact")
		"economy":
			return EvoVisualPalette.get_interaction_color("trade")
		"ecology":
			return EvoVisualPalette.get_interaction_color("colonize")
	return EvoUiStyle.ACCENT_BRASS
