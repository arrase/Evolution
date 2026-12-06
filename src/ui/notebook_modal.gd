class_name EvoNotebookModal
extends Control

signal jump_to_hex_requested(hex_id: String, deme_id: String)
signal entry_clicked(from_hex: String, to_hex: String, event_type: String, reason: String)

const FILTER_KEYS: Array[String] = ["all", "conflict", "diplomacy", "economy", "ecology"]
const PAGE_SIZE: int = 40
const SEARCH_DEBOUNCE_SEC: float = 0.12
const SHELL_MIN_SIZE: Vector2 = Vector2(640.0, 420.0)
const SHELL_MAX_SIZE: Vector2 = Vector2(980.0, 660.0)

static var _italic_font: Font = null

var _world_state: EvoTypes.WorldState = null
var _active_filter: String = "all"
var _search_query: String = ""
var _settlement_filter_id: String = ""
var _display_limit: int = PAGE_SIZE
var _lang: String = "es"
var _suppress_settlement_signal: bool = false
var _suppress_search_signal: bool = false

var _shell: PanelContainer
var _title_label: Label
var _count_pill: EvoUiWidgets.StatusPill
var _close_btn: Button
var _search_edit: LineEdit
var _search_debounce_timer: Timer
var _settlement_opt: OptionButton
var _filter_buttons: Dictionary = {}
var _cards_vbox: VBoxContainer


static func clear_cache() -> void:
	_italic_font = null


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


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _shell != null:
		EvoUiWidgets.fit_modal_shell(self, _shell, SHELL_MIN_SIZE, SHELL_MAX_SIZE)


func _build_ui() -> void:
	var parts := EvoUiWidgets.build_modal_shell(self, "journal", SHELL_MIN_SIZE, SHELL_MAX_SIZE, close_modal, 10)
	_shell = parts["shell"]
	_title_label = parts["title_label"]
	_close_btn = parts["close_btn"]
	var main_vbox: VBoxContainer = parts["root_vbox"]
	var header_extras: HBoxContainer = parts["header_extras"]

	_count_pill = EvoUiWidgets.StatusPill.new()
	header_extras.add_child(_count_pill)

	_search_debounce_timer = Timer.new()
	_search_debounce_timer.one_shot = true
	_search_debounce_timer.wait_time = SEARCH_DEBOUNCE_SEC
	_search_debounce_timer.timeout.connect(_rebuild_entries)
	add_child(_search_debounce_timer)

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
	_search_edit.text_changed.connect(_on_search_changed)
	query_row.add_child(_search_edit)

	_settlement_opt = OptionButton.new()
	_settlement_opt.custom_minimum_size = Vector2(230.0, 0.0)
	_settlement_opt.clip_text = true
	_settlement_opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_settlement_opt.item_selected.connect(_on_settlement_selected)
	query_row.add_child(_settlement_opt)

	var filter_flow := HFlowContainer.new()
	filter_flow.add_theme_constant_override("h_separation", 6)
	filter_flow.add_theme_constant_override("v_separation", 6)
	toolbar_vbox.add_child(filter_flow)

	for f_key in FILTER_KEYS:
		var btn := Button.new()
		btn.pressed.connect(set_filter.bind(f_key))
		filter_flow.add_child(btn)
		_filter_buttons[f_key] = btn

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
	EvoUiWidgets.fit_modal_shell(self, _shell, SHELL_MIN_SIZE, SHELL_MAX_SIZE)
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
	if _title_label == null:
		return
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
	_search_debounce_timer.stop()
	_search_query = query.strip_edges().to_lower()
	_display_limit = PAGE_SIZE
	if _search_edit.text != query:
		_suppress_search_signal = true
		_search_edit.text = query
		_suppress_search_signal = false
	_rebuild_entries()


func set_settlement_filter(deme_id: String) -> void:
	_settlement_filter_id = deme_id
	_display_limit = PAGE_SIZE
	_sync_settlement_selection()
	_rebuild_entries()


func close_modal() -> void:
	_search_debounce_timer.stop()
	visible = false


func _update_labels() -> void:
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
		_cards_vbox.add_child(EvoUiWidgets.make_empty_label(EvoI18n.t(_lang, "chronicle.empty")))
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

	var title_lbl := Label.new()
	title_lbl.text = entry.title
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(title_lbl, "body")
	title_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	vbox.add_child(title_lbl)

	if entry.causal_explanation != "":
		var desc_lbl := Label.new()
		desc_lbl.text = entry.causal_explanation
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(desc_lbl, "secondary")
		vbox.add_child(desc_lbl)

	if entry.reason != "" and entry.reason != entry.causal_explanation:
		var quote_panel := PanelContainer.new()
		quote_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_quote_panel())
		vbox.add_child(quote_panel)

		var reason_lbl := Label.new()
		reason_lbl.text = "\"%s\"" % entry.reason
		reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason_lbl.add_theme_font_override("font", _get_italic_font())
		reason_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
		reason_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MESSAGE_WARM)
		quote_panel.add_child(reason_lbl)

	return card


func _make_faction_chip(entity_name: String, col: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(col, 0.55, 8, 2))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	pill.add_child(hb)

	hb.add_child(EvoUiWidgets.make_swatch(Vector2(7.0, 7.0), col))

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


func _on_search_changed(new_text: String) -> void:
	if _suppress_search_signal:
		return
	_search_query = new_text.strip_edges().to_lower()
	_display_limit = PAGE_SIZE
	if is_inside_tree():
		_search_debounce_timer.start()
	else:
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
