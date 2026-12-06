class_name EvoNotebookModal
extends Control

signal jump_to_hex_requested(hex_id: String, deme_id: String)
signal entry_clicked(from_hex: String, to_hex: String, event_type: String, reason: String)

const FILTER_KEYS: Array[String] = ["all", "conflict", "diplomacy", "economy", "ecology"]
const PAGE_SIZE: int = 40

static var _italic_font: Font = null

var _world_state: EvoTypes.WorldState = null
var _active_filter: String = "all"
var _search_query: String = ""
var _settlement_filter_id: String = ""
var _display_limit: int = PAGE_SIZE
var _lang: String = "es"
var _suppress_settlement_signal: bool = false

var _shell: PanelContainer
var _title_label: Label
var _count_pill: EvoUiWidgets.StatusPill
var _close_btn: Button
var _search_edit: LineEdit
var _settlement_opt: OptionButton
var _filter_buttons: Dictionary = {}
var _cards_vbox: VBoxContainer


static func _get_italic_font() -> Font:
	if _italic_font == null:
		var fv := FontVariation.new()
		fv.base_font = EvoUiStyle.get_ui_font()
		fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.18, 1.0), Vector2.ZERO)
		_italic_font = fv
	return _italic_font


func _ready() -> void:
	if _title_label != null:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = EvoUiStyle.get_theme()
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _shell != null:
		_fit_shell_to_viewport()


func _fit_shell_to_viewport() -> void:
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1600.0, 960.0)
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1600.0, 960.0)
	_shell.custom_minimum_size = Vector2(
		clampf(vp.x - 48.0, 640.0, 980.0),
		clampf(vp.y - 48.0, 420.0, 660.0)
	)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = EvoUiStyle.BG_BACKDROP
	backdrop.gui_input.connect(_on_backdrop_input)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_shell = PanelContainer.new()
	_shell.add_theme_stylebox_override("panel", EvoUiStyle.make_modal_panel(16))
	center.add_child(_shell)
	_fit_shell_to_viewport()

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	_shell.add_child(main_vbox)

	# Header
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 10)
	main_vbox.add_child(header_hbox)

	header_hbox.add_child(EvoUiWidgets.VectorGlyph.new("journal", EvoUiStyle.ACCENT_GOLD_BRIGHT, 20.0))

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_title_label, "display")
	header_hbox.add_child(_title_label)

	_count_pill = EvoUiWidgets.StatusPill.new()
	header_hbox.add_child(_count_pill)

	_close_btn = Button.new()
	_close_btn.text = "×"
	_close_btn.custom_minimum_size = Vector2(32, 30)
	EvoUiStyle.style_button(_close_btn, "ghost")
	_close_btn.pressed.connect(close_modal)
	header_hbox.add_child(_close_btn)

	# Search + Settlement + Category Filters Bar
	var toolbar_panel := PanelContainer.new()
	toolbar_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(10, 8, EvoUiStyle.RADIUS_MD))
	main_vbox.add_child(toolbar_panel)

	var toolbar_vbox := VBoxContainer.new()
	toolbar_vbox.add_theme_constant_override("separation", 8)
	toolbar_panel.add_child(toolbar_vbox)

	var query_row := HBoxContainer.new()
	query_row.add_theme_constant_override("separation", 8)
	toolbar_vbox.add_child(query_row)

	_search_edit = LineEdit.new()
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.clear_button_enabled = true
	EvoUiStyle.style_line_edit(_search_edit)
	_search_edit.text_changed.connect(_on_search_changed)
	query_row.add_child(_search_edit)

	_settlement_opt = OptionButton.new()
	_settlement_opt.custom_minimum_size = Vector2(230.0, 0.0)
	_settlement_opt.clip_text = true
	_settlement_opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_option_button(_settlement_opt)
	_settlement_opt.item_selected.connect(_on_settlement_selected)
	query_row.add_child(_settlement_opt)

	var filter_flow := HFlowContainer.new()
	filter_flow.add_theme_constant_override("h_separation", 6)
	filter_flow.add_theme_constant_override("v_separation", 6)
	toolbar_vbox.add_child(filter_flow)

	for f_key in FILTER_KEYS:
		var btn := Button.new()
		btn.pressed.connect(_on_filter_pressed.bind(f_key))
		filter_flow.add_child(btn)
		_filter_buttons[f_key] = btn

	# Scrollable Chronicle Feed
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	_cards_vbox = VBoxContainer.new()
	_cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_cards_vbox)

	_update_labels()


func open_modal(world_state: EvoTypes.WorldState, lang: String = "es") -> void:
	if _title_label == null:
		_ready()
	_world_state = world_state
	_lang = lang
	_display_limit = PAGE_SIZE
	visible = true
	_fit_shell_to_viewport()
	_rebuild_settlement_options()
	_update_labels()
	_rebuild_entries()


func refresh(world_state: EvoTypes.WorldState) -> void:
	_world_state = world_state
	if visible:
		_rebuild_settlement_options()
		_rebuild_entries()


func set_language(lang: String) -> void:
	_lang = lang
	_rebuild_settlement_options()
	_update_labels()
	if visible:
		_rebuild_entries()


func set_filter(filter_key: String) -> void:
	_active_filter = filter_key
	_display_limit = PAGE_SIZE
	_update_filter_buttons()
	_rebuild_entries()


func set_search_query(query: String) -> void:
	_search_query = query.strip_edges().to_lower()
	_display_limit = PAGE_SIZE
	if _search_edit != null and _search_edit.text != query:
		_search_edit.text = query
	_rebuild_entries()


func set_settlement_filter(deme_id: String) -> void:
	_settlement_filter_id = deme_id
	_display_limit = PAGE_SIZE
	_sync_settlement_selection()
	_rebuild_entries()


func close_modal() -> void:
	visible = false


func _update_labels() -> void:
	if _title_label == null:
		return
	_title_label.text = EvoUiStyle.tr_text(
		_lang,
		"Cuaderno del Naturalista — Crónica Evolutiva",
		"Naturalist's Notebook — Evolutionary Chronicle"
	)
	_close_btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Cerrar (Esc)", "Close (Esc)")
	_search_edit.placeholder_text = EvoI18n.t(_lang, "chronicle.search_placeholder")
	_update_filter_buttons()


func _update_filter_buttons() -> void:
	for f_key in FILTER_KEYS:
		var btn: Button = _filter_buttons[f_key]
		btn.text = EvoI18n.t(_lang, "filter.interaction." + f_key)
		EvoUiStyle.style_button(btn, "active" if _active_filter == f_key else "secondary")


func _rebuild_settlement_options() -> void:
	if _settlement_opt == null:
		return
	_suppress_settlement_signal = true
	_settlement_opt.clear()
	_settlement_opt.add_item(EvoI18n.t(_lang, "chronicle.all_settlements"), 0)
	_settlement_opt.set_item_metadata(0, "")

	var living: Array[EvoTypes.Deme] = []
	if _world_state != null:
		for d: EvoTypes.Deme in _world_state.demes.values():
			if d.population > 0:
				living.append(d)
	living.sort_custom(func(a: EvoTypes.Deme, b: EvoTypes.Deme) -> bool:
		return a.name.nocasecmp_to(b.name) < 0
	)

	var found := false
	for i in range(living.size()):
		var d := living[i]
		var idx := i + 1
		_settlement_opt.add_item("%s (%s)" % [d.name, d.hex_id], idx)
		_settlement_opt.set_item_metadata(idx, d.id)
		if d.id == _settlement_filter_id:
			_settlement_opt.select(idx)
			found = true

	if not found:
		_settlement_filter_id = ""
		_settlement_opt.select(0)
	_suppress_settlement_signal = false


func _sync_settlement_selection() -> void:
	if _settlement_opt == null:
		return
	_suppress_settlement_signal = true
	for i in range(_settlement_opt.item_count):
		if str(_settlement_opt.get_item_metadata(i)) == _settlement_filter_id:
			_settlement_opt.select(i)
			_suppress_settlement_signal = false
			return
	_settlement_opt.select(0)
	_suppress_settlement_signal = false


func _matches_entry(entry: EvoTypes.ChronicleEntry, selected_deme_name: String) -> bool:
	if not EvoUiStyle.matches_interaction_filter(entry.event_type, _active_filter):
		return false
	if _settlement_filter_id != "":
		var id_match := (entry.deme_id == _settlement_filter_id or entry.target_deme_id == _settlement_filter_id)
		var name_match := selected_deme_name != "" and (entry.actor_name == selected_deme_name or entry.target_name == selected_deme_name)
		if not id_match and not name_match:
			return false
	if _search_query != "":
		var haystack := "%s %s %s %s %s %s %s %s" % [
			entry.title,
			entry.causal_explanation,
			entry.actor_name,
			entry.target_name,
			entry.reason,
			entry.hex_id,
			EvoUiStyle.get_event_type_label(entry.event_type, _lang),
			EvoUiStyle.format_interaction_pill(entry.event_type, _lang)
		]
		if not haystack.to_lower().contains(_search_query):
			return false
	return true


func _rebuild_entries() -> void:
	if _cards_vbox == null:
		return
	for child in _cards_vbox.get_children():
		_cards_vbox.remove_child(child)
		child.queue_free()

	if _world_state == null:
		_count_pill.set_status("0", EvoUiStyle.TEXT_MUTED, "", false)
		return

	var selected_deme_name := ""
	if _settlement_filter_id != "" and _world_state.demes.has(_settlement_filter_id):
		selected_deme_name = (_world_state.demes[_settlement_filter_id] as EvoTypes.Deme).name

	var filtered: Array[EvoTypes.ChronicleEntry] = []
	for i in range(_world_state.chronicle.size() - 1, -1, -1):
		var entry: EvoTypes.ChronicleEntry = _world_state.chronicle[i]
		if _matches_entry(entry, selected_deme_name):
			filtered.append(entry)

	_count_pill.set_status(
		EvoUiStyle.tr_text(_lang, "%d entradas" % filtered.size(), "%d entries" % filtered.size()),
		EvoUiStyle.ACCENT_BRASS,
		"",
		false
	)

	if filtered.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = EvoI18n.t(_lang, "chronicle.empty")
		EvoUiStyle.style_label(empty_lbl, "secondary")
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.custom_minimum_size = Vector2(0.0, 96.0)
		_cards_vbox.add_child(empty_lbl)
		return

	var count_to_show := mini(filtered.size(), _display_limit)
	var last_gen := -9999
	for i in range(count_to_show):
		var entry := filtered[i]
		if entry.generation != last_gen:
			last_gen = entry.generation
			var gen_title := EvoI18n.t(_lang, "chronicle.generation_header", {"gen": str(entry.generation)})
			_cards_vbox.add_child(EvoUiWidgets.make_section_header(gen_title))
		_cards_vbox.add_child(_create_entry_card(entry))

	var remaining := filtered.size() - count_to_show
	if remaining > 0:
		var more_step := mini(PAGE_SIZE, remaining)
		var more_btn := Button.new()
		more_btn.text = EvoI18n.t(_lang, "chronicle.load_more", {"count": str(more_step)}) + " (%d)" % remaining
		more_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		more_btn.custom_minimum_size = Vector2(240.0, 34.0)
		EvoUiStyle.style_button(more_btn, "secondary")
		more_btn.pressed.connect(_on_load_more_pressed)
		_cards_vbox.add_child(more_btn)


func _create_entry_card(entry: EvoTypes.ChronicleEntry) -> Control:
	var ev_color := EvoUiStyle.get_interaction_color(entry.event_type)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(12, 10, EvoUiStyle.RADIUS_MD, ev_color))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# Row 1: Type Pill + Actor -> Target Faction Chips + Coords + View on Map
	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(top_hbox)

	var type_pill := EvoUiWidgets.StatusPill.new()
	type_pill.set_status(EvoUiStyle.format_interaction_pill(entry.event_type, _lang), ev_color, "", false)
	top_hbox.add_child(type_pill)

	if entry.actor_name != "":
		top_hbox.add_child(_make_faction_chip(entry.actor_name, _resolve_entity_color(entry.deme_id, entry.lineage_id)))
		if entry.target_name != "":
			var arrow := Label.new()
			arrow.text = "→"
			EvoUiStyle.style_label(arrow, "muted")
			top_hbox.add_child(arrow)
			top_hbox.add_child(_make_faction_chip(entry.target_name, _resolve_entity_color(entry.target_deme_id, "")))

	var hex_lbl := Label.new()
	if entry.target_hex_id != "" and entry.target_hex_id != entry.hex_id:
		hex_lbl.text = "(%s) → (%s)" % [entry.hex_id, entry.target_hex_id]
	else:
		hex_lbl.text = "(%s)" % entry.hex_id
	EvoUiStyle.style_label(hex_lbl, "muted")
	hex_lbl.add_theme_font_override("font", EvoUiStyle.get_mono_font())
	top_hbox.add_child(hex_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(spacer)

	var jump_reason := entry.reason if entry.reason != "" else entry.causal_explanation
	var jump_btn := Button.new()
	jump_btn.text = EvoI18n.t(_lang, "diplomacy.view_on_map")
	EvoUiStyle.style_button(jump_btn, "secondary")
	jump_btn.pressed.connect(_on_jump_pressed.bind(entry.hex_id, entry.target_hex_id, entry.deme_id, entry.event_type, jump_reason))
	top_hbox.add_child(jump_btn)

	# Row 2: Title
	var title_lbl := Label.new()
	title_lbl.text = entry.title
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(title_lbl, "body")
	title_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	vbox.add_child(title_lbl)

	# Row 3: Causal explanation
	if entry.causal_explanation != "":
		var desc_lbl := Label.new()
		desc_lbl.text = entry.causal_explanation
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(desc_lbl, "secondary")
		vbox.add_child(desc_lbl)

	# Row 4: Italic AI-thought / envoy quote callout
	if entry.reason != "" and entry.reason != entry.causal_explanation:
		var quote_panel := PanelContainer.new()
		quote_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 6, EvoUiStyle.RADIUS_SM, EvoUiStyle.ACCENT_BRASS))
		vbox.add_child(quote_panel)

		var reason_lbl := Label.new()
		reason_lbl.text = "\"%s\"" % entry.reason
		reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason_lbl.add_theme_font_override("font", _get_italic_font())
		reason_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
		reason_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
		quote_panel.add_child(reason_lbl)

	return card


func _make_faction_chip(entity_name: String, col: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(col, 0.55, 8, 2))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	pill.add_child(hb)

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(7.0, 7.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = col
	hb.add_child(dot)

	var lbl := Label.new()
	lbl.text = entity_name
	lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	hb.add_child(lbl)
	return pill


func _resolve_entity_color(deme_id: String, lineage_id: String) -> Color:
	if _world_state != null:
		if deme_id != "" and _world_state.demes.has(deme_id):
			var d: EvoTypes.Deme = _world_state.demes[deme_id]
			if _world_state.strategies_catalog.has(d.strategy_id):
				return Color.from_string((_world_state.strategies_catalog[d.strategy_id] as EvoTypes.StrategyDef).color, EvoUiStyle.ACCENT_BRASS)
			return Color.from_string(d.color, EvoUiStyle.ACCENT_BRASS)
		if lineage_id != "" and _world_state.lineage_tree.has(lineage_id):
			return Color.from_string((_world_state.lineage_tree[lineage_id] as EvoTypes.LineageNode).color, EvoUiStyle.ACCENT_BRASS)
	return EvoUiStyle.ACCENT_BRASS


func _on_filter_pressed(filter_key: String) -> void:
	set_filter(filter_key)


func _on_search_changed(new_text: String) -> void:
	_search_query = new_text.strip_edges().to_lower()
	_display_limit = PAGE_SIZE
	_rebuild_entries()


func _on_settlement_selected(index: int) -> void:
	if _suppress_settlement_signal or index < 0 or index >= _settlement_opt.item_count:
		return
	_settlement_filter_id = str(_settlement_opt.get_item_metadata(index))
	_display_limit = PAGE_SIZE
	_rebuild_entries()


func _on_load_more_pressed() -> void:
	_display_limit += PAGE_SIZE
	_rebuild_entries()


func _on_jump_pressed(from_hex: String, to_hex: String, deme_id: String, event_type: String, reason: String) -> void:
	jump_to_hex_requested.emit(from_hex, deme_id)
	entry_clicked.emit(from_hex, to_hex, event_type, reason)
	close_modal()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_modal()
