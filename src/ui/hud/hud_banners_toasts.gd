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

var _built: bool = false
var _lang: String = "es"
var _active_filter: String = "all"
var _collapsed: bool = false
var _visible_entry_count: int = 0
var _world_state: EvoTypes.WorldState = null
var _last_feed_key: String = ""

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
	EvoUiWidgets.set_icon_button_variant(_collapse_btn, "ghost", "expand" if _collapsed else "collapse")
	_update_feed_geometry()


func is_collapsed() -> bool:
	return _collapsed


func get_visible_entry_count() -> int:
	return _visible_entry_count


func show_milestone(title: String, summary: String, accent: Color = EvoUiStyle.ACCENT_BRASS) -> void:
	if not _built:
		setup(_lang)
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
	_milestone_banner.add_theme_stylebox_override("panel", style)
	_milestone_title_lbl.text = title
	_milestone_title_lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	_milestone_summary_lbl.text = summary
	_milestone_summary_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MESSAGE_WARM)
	_milestone_summary_lbl.visible = summary != ""
	_milestone_banner.modulate.a = 1.0
	_milestone_banner.visible = true
	_milestone_timer = MILESTONE_HOLD_SEC + MILESTONE_FADE_SEC
	if _toast_anchor != null and _toast_pill.visible:
		_toast_anchor.offset_top = 124
		_toast_anchor.offset_bottom = 158


func show_toast(message: String, color: Color = EvoUiStyle.ACCENT_GOLD_BRIGHT) -> void:
	if not _built:
		setup(_lang)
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
	_toast_pill.add_theme_stylebox_override("panel", style)
	_toast_dot.color = color
	_toast_lbl.text = message if message.length() <= 92 else (message.substr(0, 91) + "…")
	_toast_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	_toast_anchor.offset_top = 124 if _milestone_banner.visible else 64
	_toast_anchor.offset_bottom = _toast_anchor.offset_top + 34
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
	_toast_anchor.offset_top = 64
	_toast_anchor.offset_bottom = 98


func _process(delta: float) -> void:
	if _milestone_timer > 0.0 and _milestone_banner != null and _milestone_banner.visible:
		_milestone_timer -= delta
		if _milestone_timer <= 0.0:
			_milestone_timer = 0.0
			_milestone_banner.visible = false
			_milestone_banner.modulate.a = 1.0
		elif _milestone_timer < MILESTONE_FADE_SEC:
			_milestone_banner.modulate.a = clampf(_milestone_timer / MILESTONE_FADE_SEC, 0.0, 1.0)

	if _toast_timer > 0.0 and _toast_pill != null and _toast_pill.visible:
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
	var last_id := (_world_state.chronicle[-1] as EvoTypes.ChronicleEntry).id if not _world_state.chronicle.is_empty() else ""
	var feed_key := "%d:%d:%s:%d:%d:%s:%s" % [
		_world_state.get_instance_id(),
		_world_state.generation,
		last_id,
		_world_state.chronicle.size(),
		live_events.size(),
		_active_filter,
		_lang
	]
	if _last_feed_key == feed_key:
		return
	_last_feed_key = feed_key

	var rows_data := _collect_feed_rows(_world_state, live_events)
	var shown := mini(rows_data.size(), POOL_SIZE)
	_visible_entry_count = shown

	for i in range(POOL_SIZE):
		var slot := _row_pool[i]
		var panel := slot["panel"] as PanelContainer
		if i >= shown:
			panel.visible = false
			continue
		var item := rows_data[i]
		var ev_type := str(item["event_type"])
		var is_current := bool(item["is_current"])
		var ev_col := EvoUiStyle.get_interaction_color(ev_type)
		var styles := _get_row_styles(ev_type, is_current, ev_col)

		panel.visible = true
		panel.tooltip_text = str(item["tooltip"])
		if str(slot["style_key"]) != str(styles["key"]):
			slot["style_key"] = str(styles["key"])
			panel.add_theme_stylebox_override("panel", styles["normal"] as StyleBoxFlat)

		var gen_lbl := slot["gen_lbl"] as Label
		gen_lbl.text = "G%d" % int(item["generation"])
		gen_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT if is_current else EvoUiStyle.TEXT_MUTED)

		var tag_pill := slot["tag_pill"] as PanelContainer
		var pill_key := ev_col.to_html()
		if str(slot["tag_pill_key"]) != pill_key:
			slot["tag_pill_key"] = pill_key
			tag_pill.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(ev_col, 0.65, 6, 1))
		var tag_lbl := slot["tag_lbl"] as Label
		tag_lbl.text = EvoUiStyle.format_interaction_pill(ev_type, _lang)
		tag_lbl.add_theme_color_override("font_color", ev_col.lightened(0.32))

		(slot["actors_lbl"] as Label).text = str(item["line1"])

		var badge_lbl := slot["badge_lbl"] as Label
		var badge_txt := str(item["badge"])
		badge_lbl.visible = badge_txt != ""
		if badge_lbl.visible:
			badge_lbl.text = badge_txt
			badge_lbl.add_theme_color_override("font_color", item["badge_color"] as Color)

		var sub_lbl := slot["sub_lbl"] as Label
		var line2_txt := str(item["line2"])
		sub_lbl.text = line2_txt
		sub_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MESSAGE_WARM if line2_txt.begins_with("\"") else EvoUiStyle.TEXT_SECONDARY)

		slot["normal_style"] = styles["normal"]
		slot["hover_style"] = styles["hover"]
		slot["from_hex"] = str(item["from_hex"])
		slot["to_hex"] = str(item["to_hex"])
		slot["event_type"] = ev_type
		slot["reason"] = str(item["reason"])

	_empty_lbl.visible = (shown == 0)
	_feed_count_pill.set_status(str(rows_data.size()), EvoUiStyle.ACCENT_BRASS if rows_data.size() > 0 else EvoUiStyle.TEXT_MUTED, "", false)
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

	# Header Row
	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 6)
	outer.add_child(header)

	var icon := EvoUiWidgets.VectorGlyph.new("journal", EvoUiStyle.ACCENT_BRASS, 14.0)
	header.add_child(icon)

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
	_open_full_btn.pressed.connect(func() -> void: open_full_chronicle_requested.emit())
	header.add_child(_open_full_btn)

	_collapse_btn = EvoUiWidgets.make_icon_button("collapse", "", "ghost", 13.0, Vector2(26, 24))
	_collapse_btn.pressed.connect(func() -> void: set_collapsed(not _collapsed))
	header.add_child(_collapse_btn)

	# Collapsible Body
	_feed_body_vbox = VBoxContainer.new()
	_feed_body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feed_body_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_feed_body_vbox.add_theme_constant_override("separation", 6)
	outer.add_child(_feed_body_vbox)

	# 5 Semantic Filter Pills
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

	# Scrollable Pooled 2-Line Rows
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

	# Line 1: G# | TAG | Actor -> Target | Magnitude/Casualties Badge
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

	# Line 2: Concise verb / reason / envoy excerpt
	var sub_lbl := Label.new()
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_lbl.clip_text = true
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(sub_lbl, "secondary")
	sub_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	vb.add_child(sub_lbl)

	_set_children_mouse_ignore(panel)

	var slot := {
		"panel": panel,
		"gen_lbl": gen_lbl,
		"tag_pill": tag_pill,
		"tag_pill_key": "",
		"tag_lbl": tag_lbl,
		"actors_lbl": actors_lbl,
		"badge_lbl": badge_lbl,
		"sub_lbl": sub_lbl,
		"style_key": "",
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

	_toast_dot = ColorRect.new()
	_toast_dot.custom_minimum_size = Vector2(7, 7)
	_toast_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toast_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_toast_dot)

	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	_toast_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_toast_lbl)


# ==============================================================================
# Feed Data Collection & Formatting
# ==============================================================================

func _collect_feed_rows(state: EvoTypes.WorldState, live_events: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []

	# Index live turn_events for magnitude/casualties/envoy enrichment on current-gen chronicle entries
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

		# Include live-only inter-group interactions (ally_support, trade_blocked, refugee_flight, city_split, envoy, pillage)
		if ev_t in LIVE_ONLY_EVENT_TYPES and EvoUiStyle.matches_interaction_filter(ev_t, _active_filter):
			rows.append(_build_live_event_row(state.generation, ev_d))

	# Scan chronicle newest-first
	var filtered: Array[EvoTypes.ChronicleEntry] = []
	var min_scan := maxi(0, state.chronicle.size() - MAX_CHRONICLE_SCAN)
	for i in range(state.chronicle.size() - 1, min_scan - 1, -1):
		var ce: EvoTypes.ChronicleEntry = state.chronicle[i]
		if EvoUiStyle.matches_interaction_filter(ce.event_type, _active_filter):
			filtered.append(ce)

	var idx := 0
	while idx < filtered.size() and rows.size() < POOL_SIZE + 20:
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

	return rows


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
	if _coord_strip_regex == null:
		_coord_strip_regex = RegEx.create_from_string("(?i)(?:\\s+(?:en|at|in))?\\s*\\(-?\\d+,\\s*-?\\d+\\)")
	return _coord_strip_regex.sub(cleaned, "", true).strip_edges()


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
# Internal State & Event Handlers
# ==============================================================================

func _clear_feed_rows() -> void:
	_visible_entry_count = 0
	for slot in _row_pool:
		(slot["panel"] as PanelContainer).visible = false
	_empty_lbl.visible = true
	_feed_count_pill.set_status("0", EvoUiStyle.TEXT_MUTED, "", false)
	_update_feed_geometry()


func _update_feed_geometry() -> void:
	if _feed_panel == null:
		return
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
		var is_active := (f_id == _active_filter)
		btn.text = EvoI18n.t(_lang, "filter.interaction." + f_id)
		var bg := Color(EvoUiStyle.ACCENT_BRASS, 0.22) if is_active else Color(0.0, 0.0, 0.0, 0.0)
		var border := EvoUiStyle.ACCENT_BRASS if is_active else EvoUiStyle.BORDER_SUBTLE
		var norm := EvoUiStyle.make_button_style(bg, border, 1, 4, 2)
		var hov := EvoUiStyle.make_button_style(Color(EvoUiStyle.ACCENT_BRASS, 0.28) if is_active else EvoUiStyle.BG_ELEVATED, EvoUiStyle.ACCENT_GOLD_BRIGHT if is_active else EvoUiStyle.BORDER_STRONG, 1, 4, 2)
		btn.add_theme_stylebox_override("normal", norm)
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_stylebox_override("pressed", norm)
		btn.add_theme_stylebox_override("focus", hov)
		btn.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font() if is_active else EvoUiStyle.get_ui_font())
		btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		btn.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT if is_active else EvoUiStyle.TEXT_SECONDARY)
		btn.add_theme_color_override("font_hover_color", EvoUiStyle.TEXT_PRIMARY)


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
			var from_h := str(slot["from_hex"])
			var to_h := str(slot["to_hex"])
			var ev_t := str(slot["event_type"])
			var reason := str(slot["reason"])
			entry_clicked.emit(from_h, to_h, ev_t, reason)


func _set_children_mouse_ignore(root: Control) -> void:
	for child in root.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_set_children_mouse_ignore(child as Control)
