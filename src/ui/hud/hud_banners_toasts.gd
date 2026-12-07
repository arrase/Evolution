class_name EvoHudBannersToasts
extends Control

signal entry_hovered(from_hex: String, to_hex: String, event_type: String)
signal entry_unhovered()
signal entry_clicked(from_hex: String, to_hex: String, event_type: String, reason: String)
signal open_full_chronicle_requested()

const POOL_SIZE: int = 30
const MAX_CHRONICLE_SCAN: int = 200
const FILTER_IDS: Array[String] = ["all", "conflict", "diplomacy", "economy", "ecology"]

const GROUPABLE_ENV_TYPES: Array[String] = [
	"famine",
	"plague",
	"epidemic",
	"epidemic_spread",
	"epidemic_recovered",
	"tragedy_of_commons"
]

const LIVE_ONLY_EVENT_TYPES: Array[String] = [
	"ally_support",
	"trade_blocked",
	"refugee_flight",
	"city_split",
	"envoy",
	"pillage"
]

const URGENT_EVENT_TYPES: Array[String] = [
	"war",
	"conquer",
	"siege",
	"betrayal",
	"betray",
	"revolt",
	"famine",
	"epidemic",
	"epidemic_spread",
	"plague",
	"extinction",
	"total_extinction"
]

const MILESTONE_HOLD_SEC: float = 4.5
const MILESTONE_FADE_SEC: float = 0.4
const TOAST_HOLD_SEC: float = 3.6
const TOAST_FADE_SEC: float = 0.35

static var _coord_strip_regex: RegEx = null
static var _badge_regex: RegEx = null
static var _row_style_cache: Dictionary = {}
static var _milestone_style_cache: Dictionary = {}
static var _toast_style_cache: Dictionary = {}

var _built: bool = false
var _lang: String = "es"
var _active_filter: String = "all"
var _collapsed: bool = false
var _visible_entry_count: int = 0
var _world_state: EvoTypes.WorldState = null
var _last_feed_key: String = ""
var _last_geom_state: int = -1

# Chronicle Feed Widgets
var _feed_panel: PanelContainer
var _feed_title_lbl: Label
var _feed_count_pill: EvoUiWidgets.StatusPill
var _open_full_btn: Button
var _collapse_btn: Button
var _feed_body_vbox: VBoxContainer
var _filter_buttons: Dictionary = {}
var _row_pool: Array[Dictionary] = []
var _empty_lbl: Label

# Milestone Banner Widgets
var _milestone_banner: PanelContainer
var _milestone_title_lbl: Label
var _milestone_summary_lbl: Label
var _milestone_timer: float = 0.0

# Toast Pill Widgets
var _toast_anchor: CenterContainer
var _toast_pill: PanelContainer
var _toast_dot: ColorRect
var _toast_lbl: Label
var _toast_timer: float = 0.0


static func clear_cache() -> void:
	_coord_strip_regex = null
	_badge_regex = null
	_row_style_cache.clear()
	_milestone_style_cache.clear()
	_toast_style_cache.clear()


func _ready() -> void:
	if not _built:
		setup(_lang)


func setup(lang: String = "es") -> void:
	_lang = lang
	if _built:
		set_language(lang)
		return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = EvoUiStyle.get_theme()

	_build_chronicle_feed()
	_build_milestone_banner()
	_build_toast_pill()
	_update_localized_chrome()
	_update_feed_geometry()
	set_process(true)


func set_language(lang: String) -> void:
	_lang = lang
	if not _built:
		return
	_last_feed_key = ""
	_update_localized_chrome()
	if _world_state != null:
		refresh(_world_state, _lang)


func set_collapsed(collapsed: bool) -> void:
	if _collapsed == collapsed and _built:
		return
	_collapsed = collapsed
	if not _built:
		return
	_feed_body_vbox.visible = not _collapsed
	_open_full_btn.visible = not _collapsed
	EvoUiWidgets.set_icon_button_variant(_collapse_btn, "ghost", "chevron_up" if _collapsed else "chevron_down")
	_update_feed_geometry()
	if not _collapsed and _world_state != null:
		_last_feed_key = ""
		refresh(_world_state, _lang)


func is_collapsed() -> bool:
	return _collapsed


func get_visible_entry_count() -> int:
	return _visible_entry_count


func show_milestone(title: String, summary: String, accent: Color = EvoUiStyle.ACCENT_BRASS) -> void:
	if not _built:
		setup(_lang)
	_milestone_banner.add_theme_stylebox_override("panel", _get_milestone_style(accent))
	_milestone_title_lbl.text = title
	_milestone_title_lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	_milestone_summary_lbl.text = summary
	_milestone_summary_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MESSAGE_WARM)
	_milestone_summary_lbl.visible = summary != ""
	_milestone_banner.modulate.a = 1.0
	_milestone_banner.visible = true
	_milestone_timer = MILESTONE_HOLD_SEC + MILESTONE_FADE_SEC
	_sync_toast_anchor_offset()


func show_toast(message: String, color: Color = EvoUiStyle.ACCENT_GOLD_BRIGHT) -> void:
	if not _built:
		setup(_lang)
	_toast_pill.add_theme_stylebox_override("panel", _get_toast_style(color))
	_toast_dot.color = color
	_toast_lbl.text = message if message.length() <= 92 else (message.substr(0, 91) + "…")
	_toast_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	_sync_toast_anchor_offset()
	_toast_pill.modulate.a = 1.0
	_toast_pill.visible = true
	_toast_timer = TOAST_HOLD_SEC + TOAST_FADE_SEC


func clear_transient_banners() -> void:
	_milestone_timer = 0.0
	_toast_timer = 0.0
	if not _built:
		return
	_milestone_banner.visible = false
	_milestone_banner.modulate.a = 1.0
	_toast_pill.visible = false
	_toast_pill.modulate.a = 1.0
	_sync_toast_anchor_offset()


func _process(delta: float) -> void:
	if _milestone_timer > 0.0 and _milestone_banner.visible:
		_milestone_timer -= delta
		if _milestone_timer <= 0.0:
			_milestone_timer = 0.0
			_milestone_banner.visible = false
			_milestone_banner.modulate.a = 1.0
			_sync_toast_anchor_offset()
		elif _milestone_timer < MILESTONE_FADE_SEC:
			_milestone_banner.modulate.a = clampf(_milestone_timer / MILESTONE_FADE_SEC, 0.0, 1.0)

	if _toast_timer > 0.0 and _toast_pill.visible:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_timer = 0.0
			_toast_pill.visible = false
			_toast_pill.modulate.a = 1.0
		elif _toast_timer < TOAST_FADE_SEC:
			_toast_pill.modulate.a = clampf(_toast_timer / TOAST_FADE_SEC, 0.0, 1.0)


func refresh(state: EvoTypes.WorldState, lang: String) -> void:
	if not _built:
		setup(lang)
	_world_state = state
	if _lang != lang:
		_lang = lang
		_last_feed_key = ""
		_update_localized_chrome()

	if _world_state == null:
		_clear_feed_rows()
		_last_feed_key = ""
		return

	var live_events := _world_state.turn_events if not _world_state.turn_events.is_empty() else _world_state.last_turn_events
	if _collapsed:
		_last_feed_key = ""
		var total_collapsed := _count_matching_entries(_world_state, live_events)
		_feed_count_pill.set_status(str(total_collapsed), EvoUiStyle.ACCENT_BRASS if total_collapsed > 0 else EvoUiStyle.TEXT_MUTED, "", false)
		return

	var last_id := (_world_state.chronicle[-1] as EvoTypes.ChronicleEntry).id if not _world_state.chronicle.is_empty() else ""
	var last_gen := (_world_state.chronicle[-1] as EvoTypes.ChronicleEntry).generation if not _world_state.chronicle.is_empty() else -1
	var has_current_gen_chronicle := last_gen == _world_state.generation
	var feed_key := "%d:%d:%s:%d:%d:%s:%s" % [
		_world_state.get_instance_id(),
		_world_state.generation if (has_current_gen_chronicle or not live_events.is_empty()) else -1,
		last_id,
		_world_state.chronicle.size(),
		live_events.size(),
		_active_filter,
		_lang
	]
	if _last_feed_key == feed_key:
		return
	_last_feed_key = feed_key

	var collected := _collect_feed_rows(_world_state, live_events)
	var rows_data: Array[Dictionary] = collected["rows"]
	var total_count: int = int(collected["total_count"])
	var shown := mini(rows_data.size(), POOL_SIZE)
	_visible_entry_count = shown

	for i in range(POOL_SIZE):
		var slot := _row_pool[i]
		var panel := slot["panel"] as PanelContainer
		if i >= shown:
			if bool(slot["visible"]):
				slot["visible"] = false
				panel.visible = false
			continue
		var item := rows_data[i]
		var ev_type := str(item["event_type"])
		var is_current := bool(item["is_current"])
		var ev_col := EvoUiStyle.get_interaction_color(ev_type)
		var styles := _get_row_styles(ev_type, is_current, ev_col)

		if not bool(slot["visible"]):
			slot["visible"] = true
			panel.visible = true
		var next_tip := str(item["tooltip"])
		if str(slot["tooltip"]) != next_tip:
			slot["tooltip"] = next_tip
			panel.tooltip_text = next_tip
		if str(slot["style_key"]) != str(styles["key"]):
			slot["style_key"] = str(styles["key"])
			panel.add_theme_stylebox_override("panel", styles["normal"] as StyleBoxFlat)

		var gen_lbl := slot["gen_lbl"] as Label
		var next_gen_txt := "G%d" % int(item["generation"])
		if str(slot["gen_txt"]) != next_gen_txt:
			slot["gen_txt"] = next_gen_txt
			gen_lbl.text = next_gen_txt
		var cur_flag := 1 if is_current else 0
		if int(slot["gen_is_cur"]) != cur_flag:
			slot["gen_is_cur"] = cur_flag
			gen_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT if is_current else EvoUiStyle.TEXT_MUTED)

		var tag_pill := slot["tag_pill"] as PanelContainer
		var pill_key := ev_col.to_html()
		if str(slot["tag_pill_key"]) != pill_key:
			slot["tag_pill_key"] = pill_key
			tag_pill.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(ev_col, 0.65, 6, 1))
			(slot["tag_lbl"] as Label).add_theme_color_override("font_color", ev_col.lightened(0.32))
		var next_tag_txt := EvoUiStyle.format_interaction_pill(ev_type, _lang)
		if str(slot["tag_txt"]) != next_tag_txt:
			slot["tag_txt"] = next_tag_txt
			(slot["tag_lbl"] as Label).text = next_tag_txt

		var next_line1 := str(item["line1"])
		if str(slot["line1"]) != next_line1:
			slot["line1"] = next_line1
			(slot["actors_lbl"] as Label).text = next_line1

		var badge_lbl := slot["badge_lbl"] as Label
		var badge_txt := str(item["badge"])
		var badge_vis := badge_txt != ""
		if bool(slot["badge_vis"]) != badge_vis:
			slot["badge_vis"] = badge_vis
			badge_lbl.visible = badge_vis
		if badge_vis:
			if str(slot["badge_txt"]) != badge_txt:
				slot["badge_txt"] = badge_txt
				badge_lbl.text = badge_txt
			var badge_col: Color = item["badge_color"] as Color
			var badge_col_hex := badge_col.to_html()
			if str(slot["badge_col_hex"]) != badge_col_hex:
				slot["badge_col_hex"] = badge_col_hex
				badge_lbl.add_theme_color_override("font_color", badge_col)

		var sub_lbl := slot["sub_lbl"] as Label
		var line2_txt := str(item["line2"])
		if str(slot["line2"]) != line2_txt:
			slot["line2"] = line2_txt
			sub_lbl.text = line2_txt
		var warm_flag := 1 if line2_txt.begins_with("\"") else 0
		if int(slot["sub_warm"]) != warm_flag:
			slot["sub_warm"] = warm_flag
			sub_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MESSAGE_WARM if warm_flag == 1 else EvoUiStyle.TEXT_SECONDARY)

		slot["normal_style"] = styles["normal"]
		slot["hover_style"] = styles["hover"]
		slot["from_hex"] = str(item["from_hex"])
		slot["to_hex"] = str(item["to_hex"])
		slot["event_type"] = ev_type
		slot["reason"] = str(item["reason"])

	var is_empty := (shown == 0)
	if _empty_lbl.visible != is_empty:
		_empty_lbl.visible = is_empty
	_feed_count_pill.set_status(str(total_count), EvoUiStyle.ACCENT_BRASS if total_count > 0 else EvoUiStyle.TEXT_MUTED, "", false)
	_update_feed_geometry()


# ==============================================================================
# UI Builders
# ==============================================================================

func _build_chronicle_feed() -> void:
	_feed_panel = PanelContainer.new()
	_feed_panel.anchor_left = 0.0
	_feed_panel.anchor_right = 0.0
	_feed_panel.anchor_top = 1.0
	_feed_panel.anchor_bottom = 1.0
	_feed_panel.offset_left = 12
	_feed_panel.offset_right = 330
	_feed_panel.offset_top = -296
	_feed_panel.offset_bottom = -68
	_feed_panel.z_index = 18
	_feed_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_feed_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(10, 6, EvoUiStyle.RADIUS_LG))
	add_child(_feed_panel)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 6)
	_feed_panel.add_child(outer)

	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 6)
	outer.add_child(header)

	header.add_child(EvoUiWidgets.VectorGlyph.new("journal", EvoUiStyle.ACCENT_BRASS, 14.0))

	_feed_title_lbl = Label.new()
	_feed_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feed_title_lbl.clip_text = true
	_feed_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_feed_title_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_feed_title_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	_feed_title_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	header.add_child(_feed_title_lbl)

	_feed_count_pill = EvoUiWidgets.StatusPill.new()
	_feed_count_pill.set_status("0", EvoUiStyle.TEXT_MUTED, "", false)
	header.add_child(_feed_count_pill)

	_open_full_btn = Button.new()
	_open_full_btn.custom_minimum_size = Vector2(0, 24)
	EvoUiStyle.style_button(_open_full_btn, "ghost")
	_open_full_btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	_open_full_btn.pressed.connect(open_full_chronicle_requested.emit)
	header.add_child(_open_full_btn)

	_collapse_btn = EvoUiWidgets.make_icon_button("chevron_down", "", "ghost", 13.0, Vector2(26, 24))
	_collapse_btn.pressed.connect(func() -> void: set_collapsed(not _collapsed))
	header.add_child(_collapse_btn)

	_feed_body_vbox = VBoxContainer.new()
	_feed_body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feed_body_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_feed_body_vbox.add_theme_constant_override("separation", 6)
	outer.add_child(_feed_body_vbox)

	var filters_row := HBoxContainer.new()
	filters_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filters_row.add_theme_constant_override("separation", 3)
	_feed_body_vbox.add_child(filters_row)

	for f_id in FILTER_IDS:
		var f_btn := Button.new()
		f_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f_btn.custom_minimum_size = Vector2(0, 24)
		f_btn.pressed.connect(_on_filter_pressed.bind(f_id))
		filters_row.add_child(f_btn)
		_filter_buttons[f_id] = f_btn

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_feed_body_vbox.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 4)
	scroll.add_child(list_vb)

	_empty_lbl = Label.new()
	_empty_lbl.visible = true
	EvoUiStyle.style_label(_empty_lbl, "muted")
	list_vb.add_child(_empty_lbl)

	_row_pool.clear()
	for _i in range(POOL_SIZE):
		_row_pool.append(_create_pooled_row(list_vb))


func _create_pooled_row(parent: VBoxContainer) -> Dictionary:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(panel)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var line1 := HBoxContainer.new()
	line1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line1.add_theme_constant_override("separation", 5)
	vb.add_child(line1)

	var gen_lbl := Label.new()
	EvoUiStyle.style_label(gen_lbl, "mono")
	gen_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	line1.add_child(gen_lbl)

	var tag_pill := PanelContainer.new()
	tag_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line1.add_child(tag_pill)

	var tag_lbl := Label.new()
	tag_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	tag_lbl.add_theme_font_size_override("font_size", 10)
	tag_pill.add_child(tag_lbl)

	var actors_lbl := Label.new()
	actors_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actors_lbl.clip_text = true
	actors_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	actors_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	actors_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	actors_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	line1.add_child(actors_lbl)

	var badge_lbl := Label.new()
	badge_lbl.visible = false
	badge_lbl.add_theme_font_override("font", EvoUiStyle.get_mono_font())
	badge_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	line1.add_child(badge_lbl)

	var sub_lbl := Label.new()
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_lbl.clip_text = true
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(sub_lbl, "secondary")
	sub_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	vb.add_child(sub_lbl)

	EvoUiWidgets.set_children_mouse_ignore(panel)

	var slot := {
		"panel": panel,
		"gen_lbl": gen_lbl,
		"tag_pill": tag_pill,
		"tag_lbl": tag_lbl,
		"actors_lbl": actors_lbl,
		"badge_lbl": badge_lbl,
		"sub_lbl": sub_lbl,
		"visible": false,
		"tooltip": "",
		"style_key": "",
		"gen_txt": "",
		"gen_is_cur": -1,
		"tag_pill_key": "",
		"tag_txt": "",
		"line1": "",
		"badge_vis": false,
		"badge_txt": "",
		"badge_col_hex": "",
		"line2": "",
		"sub_warm": -1,
		"normal_style": null,
		"hover_style": null,
		"from_hex": "",
		"to_hex": "",
		"event_type": "",
		"reason": ""
	}
	panel.mouse_entered.connect(_on_row_hovered.bind(slot))
	panel.mouse_exited.connect(_on_row_unhovered.bind(slot))
	panel.gui_input.connect(_on_row_gui_input.bind(slot))
	return slot


func _build_milestone_banner() -> void:
	_milestone_banner = PanelContainer.new()
	_milestone_banner.visible = false
	_milestone_banner.anchor_left = 0.5
	_milestone_banner.anchor_right = 0.5
	_milestone_banner.anchor_top = 0.0
	_milestone_banner.anchor_bottom = 0.0
	_milestone_banner.offset_left = -225
	_milestone_banner.offset_right = 225
	_milestone_banner.offset_top = 66
	_milestone_banner.offset_bottom = 118
	_milestone_banner.z_index = 25
	_milestone_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_milestone_banner)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_milestone_banner.add_child(hb)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	_milestone_title_lbl = Label.new()
	_milestone_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_milestone_title_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_milestone_title_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_MD)
	vb.add_child(_milestone_title_lbl)

	_milestone_summary_lbl = Label.new()
	_milestone_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_milestone_summary_lbl, "secondary")
	_milestone_summary_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	vb.add_child(_milestone_summary_lbl)

	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.custom_minimum_size = Vector2(26, 26)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	EvoUiStyle.style_button(close_btn, "ghost")
	close_btn.pressed.connect(func() -> void:
		_milestone_timer = 0.0
		_milestone_banner.visible = false
		_sync_toast_anchor_offset()
	)
	hb.add_child(close_btn)


func _build_toast_pill() -> void:
	_toast_anchor = CenterContainer.new()
	_toast_anchor.anchor_left = 0.0
	_toast_anchor.anchor_right = 1.0
	_toast_anchor.anchor_top = 0.0
	_toast_anchor.anchor_bottom = 0.0
	_toast_anchor.offset_top = 64
	_toast_anchor.offset_bottom = 98
	_toast_anchor.z_index = 26
	_toast_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_anchor)

	_toast_pill = PanelContainer.new()
	_toast_pill.visible = false
	_toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_anchor.add_child(_toast_pill)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_pill.add_child(hb)

	_toast_dot = EvoUiWidgets.make_swatch(Vector2(7, 7), EvoUiStyle.ACCENT_GOLD_BRIGHT)
	hb.add_child(_toast_dot)

	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_toast_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_toast_lbl)


func _sync_toast_anchor_offset() -> void:
	var top_y := 124 if _milestone_banner.visible else 64
	if _toast_anchor.offset_top != top_y:
		_toast_anchor.offset_top = top_y
		_toast_anchor.offset_bottom = top_y + 34


# ==============================================================================
# Feed Data Collection & Formatting
# ==============================================================================

func _count_matching_entries(state: EvoTypes.WorldState, live_events: Array) -> int:
	var total := 0
	for ev in live_events:
		if ev is Dictionary:
			var ev_t := str((ev as Dictionary)["type"])
			if ev_t in LIVE_ONLY_EVENT_TYPES and EvoUiStyle.matches_interaction_filter(ev_t, _active_filter):
				total += 1
	if _active_filter == "all":
		return total + state.chronicle.size()
	for ce: EvoTypes.ChronicleEntry in state.chronicle:
		if EvoUiStyle.matches_interaction_filter(ce.event_type, _active_filter):
			total += 1
	return total


func _collect_feed_rows(state: EvoTypes.WorldState, live_events: Array) -> Dictionary:
	var rows: Array[Dictionary] = []
	var live_only_count := 0

	var live_by_pair: Dictionary = {}
	var live_by_hex: Dictionary = {}
	for ev in live_events:
		if not (ev is Dictionary):
			continue
		var ev_d: Dictionary = ev
		var ev_t := str(ev_d["type"])
		var pair_k := "%s|%s|%s" % [ev_t, str(ev_d["from_deme"]), str(ev_d["to_deme"])]
		live_by_pair[pair_k] = ev_d
		live_by_hex["%s|%s" % [ev_t, str(ev_d["from_hex"])]] = ev_d

		if ev_t in LIVE_ONLY_EVENT_TYPES and EvoUiStyle.matches_interaction_filter(ev_t, _active_filter):
			live_only_count += 1
			if rows.size() < POOL_SIZE:
				rows.append(_build_live_event_row(state.generation, ev_d))

	var filtered: Array[EvoTypes.ChronicleEntry] = []
	var min_scan := maxi(0, state.chronicle.size() - MAX_CHRONICLE_SCAN)
	for i in range(state.chronicle.size() - 1, min_scan - 1, -1):
		var ce: EvoTypes.ChronicleEntry = state.chronicle[i]
		if EvoUiStyle.matches_interaction_filter(ce.event_type, _active_filter):
			filtered.append(ce)

	var total_count := live_only_count + state.chronicle.size()
	if _active_filter != "all":
		total_count = live_only_count + filtered.size()
		for i in range(min_scan - 1, -1, -1):
			if EvoUiStyle.matches_interaction_filter((state.chronicle[i] as EvoTypes.ChronicleEntry).event_type, _active_filter):
				total_count += 1

	var idx := 0
	while idx < filtered.size() and rows.size() < POOL_SIZE:
		var lead := filtered[idx]
		var group_count := 1
		var tip_blocks: Array[String] = [_build_chronicle_tooltip(lead)]
		if lead.event_type in GROUPABLE_ENV_TYPES:
			while idx + group_count < filtered.size():
				var nxt := filtered[idx + group_count]
				if nxt.generation != lead.generation or nxt.event_type != lead.event_type:
					break
				tip_blocks.append(_build_chronicle_tooltip(nxt))
				group_count += 1

		var live_match: Dictionary = {}
		if lead.generation == state.generation:
			var pair_k := "%s|%s|%s" % [lead.event_type, lead.deme_id, lead.target_deme_id]
			var hex_k := "%s|%s" % [lead.event_type, lead.hex_id]
			if live_by_pair.has(pair_k):
				live_match = live_by_pair[pair_k]
			elif live_by_hex.has(hex_k):
				live_match = live_by_hex[hex_k]

		rows.append(_build_chronicle_row(lead, group_count, live_match, state.generation, "\n\n".join(tip_blocks)))
		idx += group_count

	return {"rows": rows, "total_count": total_count}


func _build_live_event_row(generation: int, ev: Dictionary) -> Dictionary:
	var ev_t := str(ev["type"])
	var actor := _clean_text(str(ev["actor_name"])) if ev.has("actor_name") else ""
	var target := _clean_text(str(ev["target_name"])) if ev.has("target_name") else ""
	var verb := EvoI18n.event_verb(ev_t, _lang)
	var line1 := ("%s → %s" % [actor, target]) if (actor != "" and target != "") else (actor if actor != "" else verb)

	var mag := float(ev["magnitude"]) if ev.has("magnitude") else 0.0
	var cas := int(ev["casualties"]) if ev.has("casualties") else 0
	var badge_info := _format_metric_badge(ev_t, mag, cas, 1)

	var envoy := str(ev["envoy"]).strip_edges() if ev.has("envoy") else ""
	var reason := str(ev["reason"]).strip_edges() if ev.has("reason") else ""
	var detail := ""
	if envoy != "":
		detail = "\"%s\"" % envoy
	elif reason != "":
		detail = reason
	elif ev_t == "trade_blocked" and ev.has("cause"):
		detail = EvoUiStyle.tr_text(_lang, "Bloqueado (%s)" % str(ev["cause"]), "Blocked (%s)" % str(ev["cause"]))
	elif ev_t == "ally_support" and ev.has("role"):
		detail = EvoUiStyle.tr_text(_lang, "Refuerzo (%s)" % str(ev["role"]), "Reinforcement (%s)" % str(ev["role"]))
	var line2 := detail if detail != "" else EvoUiStyle.get_event_type_label(ev_t, _lang)

	var from_hex := str(ev["from_hex"])
	var to_hex := str(ev["to_hex"])
	var tip := "G%d · %s (%s → %s)\n%s" % [generation, EvoUiStyle.get_event_type_label(ev_t, _lang), from_hex, to_hex, line2]
	return {
		"generation": generation,
		"event_type": ev_t,
		"is_current": true,
		"line1": line1,
		"line2": line2,
		"badge": str(badge_info["text"]),
		"badge_color": badge_info["color"] as Color,
		"tooltip": tip,
		"from_hex": from_hex,
		"to_hex": to_hex,
		"reason": reason if reason != "" else (envoy if envoy != "" else line2)
	}


func _build_chronicle_row(
	lead: EvoTypes.ChronicleEntry,
	group_count: int,
	live_match: Dictionary,
	current_gen: int,
	tooltip_text: String
) -> Dictionary:
	var clean_actor := _clean_text(lead.actor_name)
	var clean_target := _clean_text(lead.target_name)
	var clean_title := _clean_text(lead.title)
	var line1 := ""
	if clean_actor != "" and clean_target != "":
		line1 = "%s → %s" % [clean_actor, clean_target]
	elif clean_actor != "":
		line1 = clean_actor
	else:
		line1 = clean_title

	var mag := float(live_match["magnitude"]) if live_match.has("magnitude") else 0.0
	var cas := int(live_match["casualties"]) if live_match.has("casualties") else 0
	var badge_info := _format_metric_badge(lead.event_type, mag, cas, group_count)
	if str(badge_info["text"]) == "":
		badge_info = _extract_badge_from_title(lead.title)

	var envoy := str(live_match["envoy"]).strip_edges() if live_match.has("envoy") else ""
	var detail := ""
	if envoy != "":
		detail = "\"%s\"" % envoy
	elif lead.reason.strip_edges() != "":
		detail = lead.reason.strip_edges()
	elif clean_title != "" and clean_title != line1:
		detail = clean_title
	else:
		detail = lead.causal_explanation.strip_edges()

	var line2 := detail if detail != "" else EvoUiStyle.get_event_type_label(lead.event_type, _lang)
	return {
		"generation": lead.generation,
		"event_type": lead.event_type,
		"is_current": lead.generation == current_gen,
		"line1": line1,
		"line2": line2,
		"badge": str(badge_info["text"]),
		"badge_color": badge_info["color"] as Color,
		"tooltip": tooltip_text,
		"from_hex": lead.hex_id,
		"to_hex": lead.target_hex_id,
		"reason": lead.reason if lead.reason != "" else lead.causal_explanation
	}


func _format_metric_badge(event_type: String, magnitude: float, casualties: int, group_count: int) -> Dictionary:
	if group_count > 1:
		return {"text": "×%d" % group_count, "color": EvoUiStyle.STATUS_WARN}
	if casualties > 0:
		return {"text": "-%d" % casualties, "color": EvoUiStyle.STATUS_DANGER}
	if magnitude >= 1.0:
		var is_harm := event_type in ["famine", "epidemic", "epidemic_spread", "plague", "extinction", "pillage", "raid"]
		var prefix := "-" if event_type in ["famine", "epidemic", "epidemic_spread", "plague", "extinction"] else "+"
		var col := EvoUiStyle.STATUS_DANGER if is_harm else EvoUiStyle.STATUS_OK
		if event_type in ["trade", "tribute", "demand_tribute", "pillage", "raid"]:
			col = EvoUiStyle.STATUS_WARN
		return {"text": "%s%d" % [prefix, int(round(magnitude))], "color": col}
	return {"text": "", "color": EvoUiStyle.TEXT_MUTED}


func _extract_badge_from_title(raw_title: String) -> Dictionary:
	if not ("(" in raw_title):
		return {"text": "", "color": EvoUiStyle.TEXT_MUTED}
	if _badge_regex == null:
		_badge_regex = RegEx.create_from_string("\\(([+-]\\d+)\\)")
	var m := _badge_regex.search(raw_title)
	if m != null:
		var token := m.get_string(1)
		var col := EvoUiStyle.STATUS_DANGER if token.begins_with("-") else EvoUiStyle.STATUS_OK
		return {"text": token, "color": col}
	return {"text": "", "color": EvoUiStyle.TEXT_MUTED}


func _build_chronicle_tooltip(entry: EvoTypes.ChronicleEntry) -> String:
	var header := "G%d · (%s) · %s" % [entry.generation, entry.hex_id, entry.title]
	var parts: Array[String] = [header]
	if entry.causal_explanation != "":
		parts.append(entry.causal_explanation)
	if entry.reason != "":
		parts.append("\"%s\"" % entry.reason)
	return "\n".join(parts)


static func _clean_text(raw: String) -> String:
	var cleaned := raw.strip_edges()
	if cleaned == "":
		return ""
	for prefix in ["Hito Evolutivo en ", "Evolutionary Milestone in ", "Pérdida Cultural: ", "Cultural Loss: "]:
		if cleaned.begins_with(prefix):
			cleaned = cleaned.substr(prefix.length()).strip_edges()
			break
	if not ("(" in cleaned):
		return cleaned
	if _coord_strip_regex == null:
		_coord_strip_regex = RegEx.create_from_string("(?i)(?:\\s+(?:en|at|in))?\\s*\\(-?\\d+,\\s*-?\\d+\\)")
	return _coord_strip_regex.sub(cleaned, "", true).strip_edges()


# ==============================================================================
# Cached StyleBox Factories
# ==============================================================================

func _get_milestone_style(accent: Color) -> StyleBoxFlat:
	var key := accent.to_html()
	if _milestone_style_cache.has(key):
		return _milestone_style_cache[key] as StyleBoxFlat
	var style := StyleBoxFlat.new()
	style.bg_color = EvoUiStyle.BG_MODAL_SHELL
	style.border_color = accent
	style.set_border_width_all(0)
	style.border_width_top = 3
	style.set_corner_radius_all(EvoUiStyle.RADIUS_MD)
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	style.content_margin_left = 14
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 16
	style.shadow_offset = Vector2(0, 6)
	_milestone_style_cache[key] = style
	return style


func _get_toast_style(color: Color) -> StyleBoxFlat:
	var key := color.to_html()
	if _toast_style_cache.has(key):
		return _toast_style_cache[key] as StyleBoxFlat
	var style := StyleBoxFlat.new()
	var bg := EvoUiStyle.BG_MODAL_SHELL.lerp(color, 0.16)
	bg.a = 0.96
	style.bg_color = bg
	style.border_color = Color(color.r, color.g, color.b, 0.88)
	style.set_border_width_all(1)
	style.set_corner_radius_all(EvoUiStyle.RADIUS_PILL)
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 4)
	_toast_style_cache[key] = style
	return style


func _get_row_styles(event_type: String, is_current: bool, ev_col: Color) -> Dictionary:
	var key := "%s:%d" % [event_type, 1 if is_current else 0]
	if _row_style_cache.has(key):
		return _row_style_cache[key]
	var bg := Color("#162131F2") if is_current else Color("#101722E8")
	if event_type in URGENT_EVENT_TYPES:
		bg = bg.lerp(ev_col, 0.09)
	var bg_hov := Color("#1E2C42FA")
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = ev_col
	normal.set_border_width_all(0)
	normal.border_width_left = 3
	normal.set_corner_radius_all(EvoUiStyle.RADIUS_SM)
	normal.anti_aliasing = true
	normal.anti_aliasing_size = 1.0
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg_hov
	hover.border_color = ev_col.lightened(0.18)

	var bundle := {"key": key, "normal": normal, "hover": hover}
	_row_style_cache[key] = bundle
	return bundle


# ==============================================================================
# Static Turn Headline Toast Formatters (reused by EvoMainController)
# ==============================================================================

static func format_turn_toast(
	state: EvoTypes.WorldState,
	prev_weather: String,
	prev_sea: float,
	lang: String
) -> Dictionary:
	if state == null:
		return {}
	if state.weather_phase != prev_weather:
		var w_msg := EvoI18n.t(lang, "toast.weather." + state.weather_phase, {"turns": str(maxi(1, state.weather_turns_left))})
		var w_col := EvoUiStyle.ACCENT_GOLD_BRIGHT
		match state.weather_phase:
			"drought":
				w_col = EvoUiStyle.STATUS_WARN
			"frost":
				w_col = Color("#93C5FD")
			"wet_bloom":
				w_col = EvoUiStyle.STATUS_INFO
		return {"text": w_msg, "color": w_col}

	if absf(state.sea_level - prev_sea) > 0.005:
		var pct := str(int(round(state.sea_level * 100.0)))
		if state.sea_level > prev_sea:
			return {"text": EvoI18n.t(lang, "toast.sea_rise", {"pct": pct}), "color": EvoUiStyle.STATUS_INFO}
		return {"text": EvoI18n.t(lang, "toast.sea_fall", {"pct": pct}), "color": Color("#2DD4BF")}

	return build_turn_headline_toast(state, lang)


static func build_turn_headline_toast(state: EvoTypes.WorldState, lang: String) -> Dictionary:
	if state == null or state.turn_events.is_empty():
		return {}
	var ranked: Array[Dictionary] = []
	var seen_pairs: Dictionary = {}
	for ev in state.turn_events:
		var ev_type := str(ev["type"])
		if ev_type == "weather" or ev_type == "none":
			continue
		var rank := turn_event_priority(ev_type)
		if rank >= 50:
			continue
		var fa := str(ev["from_deme"])
		var fb := str(ev["to_deme"])
		var pair_sig := "%s|%s" % [ev_type, EvoRelationsStore.make_pair_key(fa, fb) if (fa != "" and fb != "") else fa]
		if ev_type in ["trade", "pact", "walled_union", "union", "merge", "symbiosis"] and seen_pairs.has(pair_sig):
			continue
		seen_pairs[pair_sig] = true
		ranked.append({"rank": rank, "ev": ev})

	if ranked.is_empty():
		return {}
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["rank"]) < int(b["rank"])
	)

	var snippets: Array[String] = []
	var count := mini(2, ranked.size())
	for i in range(count):
		snippets.append(format_headline_event(ranked[i]["ev"] as Dictionary, lang))

	var top_type := str((ranked[0]["ev"] as Dictionary)["type"])
	return {
		"text": "G%d · %s" % [state.generation, " · ".join(snippets)],
		"color": EvoUiStyle.get_interaction_color(top_type)
	}


static func format_headline_event(ev: Dictionary, lang: String) -> String:
	var ev_type := str(ev["type"])
	var callout := EvoUiStyle.get_interaction_callout(ev_type, lang)
	var icon := str(callout["icon"])
	var lbl := str(callout["label"])
	var actor := short_toast_actor(str(ev["actor_name"]))
	var target := short_toast_actor(str(ev["target_name"]))
	var cas := int(ev["casualties"])
	var mag := int(round(float(ev["magnitude"])))
	var delta_str := ""
	if cas > 0:
		delta_str = " (-%d)" % cas
	elif mag > 0 and ev_type in ["raid", "pillage", "trade", "aid", "tribute", "demand_tribute"]:
		delta_str = " (+%d)" % mag

	if actor != "" and target != "" and actor != target:
		if ev_type in ["pact", "walled_union", "union", "merge", "trade", "symbiosis"]:
			return "%s %s: %s ↔ %s%s" % [icon, lbl, actor, target, delta_str]
		if ev_type in ["war", "conquer", "raid", "pillage", "siege", "betrayal", "revolt", "tribute", "demand_tribute", "aid", "epidemic_spread"]:
			return "%s %s → %s%s" % [icon, actor, target, delta_str]
		return "%s %s · %s → %s%s" % [icon, lbl, actor, target, delta_str]
	if actor != "":
		return "%s %s · %s%s" % [icon, lbl, actor, delta_str]
	return "%s %s" % [icon, lbl]


static func short_toast_actor(raw_name: String) -> String:
	var s := raw_name.strip_edges()
	var paren_idx := s.find(" (")
	if paren_idx > 0:
		s = s.substr(0, paren_idx).strip_edges()
	for prefix in ["Homínidos del ", "Homínidos de la ", "Clan del ", "Clan de la "]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length()).strip_edges()
			break
	for suffix in [" Hominids", " Clan"]:
		if s.ends_with(suffix):
			s = s.substr(0, s.length() - suffix.length()).strip_edges()
			break
	if s.length() > 16:
		return s.substr(0, 15) + "…"
	return s


static func turn_event_priority(ev_type: String) -> int:
	match ev_type:
		"extinction", "total_extinction":
			return 0
		"speciation", "allopatric_speciation", "cultural_schism":
			return 1
		"union", "walled_union", "absorption", "merge":
			return 2
		"betrayal", "revolt":
			return 3
		"war":
			return 4
		"siege":
			return 5
		"raid", "pillage":
			return 6
		"raid_repelled", "war_repelled":
			return 7
		"vassal", "pact", "break_pact":
			return 8
		"epidemic", "epidemic_spread", "famine", "tragedy_of_commons":
			return 9
		"tribute", "demand_tribute", "aid":
			return 10
		"colonize", "refugee_flight", "city_split":
			return 11
		"trade", "symbiosis", "offer_pact", "offer_union":
			return 12
		"cultural_innovation", "baldwin_trait", "fortify":
			return 14
		"proposal_rejected", "envoy", "ally_support", "trade_blocked":
			return 16
	return 99


# ==============================================================================
# Internal State & Event Handlers
# ==============================================================================

func _clear_feed_rows() -> void:
	_visible_entry_count = 0
	for slot in _row_pool:
		if bool(slot["visible"]):
			slot["visible"] = false
			(slot["panel"] as PanelContainer).visible = false
	_empty_lbl.visible = true
	_feed_count_pill.set_status("0", EvoUiStyle.TEXT_MUTED, "", false)
	_update_feed_geometry()


func _update_feed_geometry() -> void:
	var next_state := 0 if _collapsed else (1 if _visible_entry_count == 0 else 2)
	if next_state == _last_geom_state:
		return
	_last_geom_state = next_state
	_feed_panel.offset_left = 12
	_feed_panel.offset_right = 330
	_feed_panel.offset_bottom = -68
	if _collapsed:
		_feed_panel.offset_top = -106
	elif _visible_entry_count == 0:
		_feed_panel.offset_top = -172
	else:
		_feed_panel.offset_top = -296


func _update_localized_chrome() -> void:
	_feed_title_lbl.text = EvoI18n.t(_lang, "tool.chronicle")
	_open_full_btn.text = EvoI18n.t(_lang, "chronicle.open_full")
	_empty_lbl.text = EvoI18n.t(_lang, "chronicle.empty")
	_collapse_btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Plegar / expandir crónica", "Collapse / expand chronicle")
	_style_filter_buttons()


func _style_filter_buttons() -> void:
	for f_id in FILTER_IDS:
		var btn: Button = _filter_buttons[f_id]
		btn.text = EvoI18n.t(_lang, "filter.interaction." + f_id)
		EvoUiWidgets.style_tab_pill(btn, f_id == _active_filter, 4, 2)


func _on_filter_pressed(filter_id: String) -> void:
	if _active_filter == filter_id:
		return
	_active_filter = filter_id
	_last_feed_key = ""
	_style_filter_buttons()
	if _world_state != null:
		refresh(_world_state, _lang)


func _on_row_hovered(slot: Dictionary) -> void:
	var panel := slot["panel"] as PanelContainer
	if slot["hover_style"] != null:
		panel.add_theme_stylebox_override("panel", slot["hover_style"] as StyleBoxFlat)
	var from_h := str(slot["from_hex"])
	var to_h := str(slot["to_hex"])
	var ev_t := str(slot["event_type"])
	if from_h != "" or to_h != "":
		entry_hovered.emit(from_h, to_h, ev_t)


func _on_row_unhovered(slot: Dictionary) -> void:
	var panel := slot["panel"] as PanelContainer
	if slot["normal_style"] != null:
		panel.add_theme_stylebox_override("panel", slot["normal_style"] as StyleBoxFlat)
	entry_unhovered.emit()


func _on_row_gui_input(event: InputEvent, slot: Dictionary) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			entry_clicked.emit(
				str(slot["from_hex"]),
				str(slot["to_hex"]),
				str(slot["event_type"]),
				str(slot["reason"])
			)
