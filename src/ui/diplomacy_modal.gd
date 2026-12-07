class_name EvoDiplomacyModal
extends Control

signal focus_pair_requested(from_hex: String, to_hex: String, event_type: String, reason: String)
signal select_deme_requested(deme_id: String, hex_id: String)

const MATRIX_FILTERS: Array[String] = ["all", "pacts", "feuds", "vassals", "proposals"]
const INTERACTION_SECTIONS: Array[String] = ["conflict", "diplomacy", "economy", "ecology"]
const SLOT_ORDER: Array[String] = ["A", "B", "C", "D"]
const SHELL_MIN_SIZE: Vector2 = Vector2(640.0, 420.0)
const SHELL_MAX_SIZE: Vector2 = Vector2(1140.0, 680.0)

const STANDINGS_COLUMNS: Array[Dictionary] = [
	{"key": "diplomacy.col.faction", "w": 160.0, "align": HORIZONTAL_ALIGNMENT_LEFT, "expand": true},
	{"key": "diplomacy.col.settlements", "w": 108.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.population", "w": 94.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.reserves", "w": 74.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.food", "w": 70.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.salubrity", "w": 86.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.rural", "w": 70.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.pacts", "w": 58.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.feuds", "w": 74.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.vassals", "w": 74.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false},
	{"key": "diplomacy.col.ethos", "w": 112.0, "align": HORIZONTAL_ALIGNMENT_RIGHT, "expand": false}
]

var _world_state: EvoTypes.WorldState = null
var _lang: String = "es"
var _active_tab: int = 0
var _matrix_filter: String = "all"
var _dirty_tabs: Array[bool] = [true, true, true]
var _cached_stats: Dictionary = {}

var _shell: PanelContainer
var _title_label: Label
var _gen_pill: EvoUiWidgets.StatusPill
var _pacts_pill: EvoUiWidgets.StatusPill
var _feuds_pill: EvoUiWidgets.StatusPill
var _close_btn: Button
var _tab_bar: TabBar

var _matrix_page: VBoxContainer
var _matrix_filter_buttons: Dictionary = {}
var _matrix_list_vbox: VBoxContainer

var _interactions_page: VBoxContainer
var _interactions_list_vbox: VBoxContainer

var _standings_page: VBoxContainer
var _standings_vbox: VBoxContainer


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
	var parts := EvoUiWidgets.build_modal_shell(self, "diplomacy", SHELL_MIN_SIZE, SHELL_MAX_SIZE, close_modal, 12)
	_shell = parts["shell"]
	_title_label = parts["title_label"]
	_close_btn = parts["close_btn"]
	var root_vbox: VBoxContainer = parts["root_vbox"]
	var header_extras: HBoxContainer = parts["header_extras"]

	_gen_pill = EvoUiWidgets.StatusPill.new()
	header_extras.add_child(_gen_pill)
	_pacts_pill = EvoUiWidgets.StatusPill.new()
	header_extras.add_child(_pacts_pill)
	_feuds_pill = EvoUiWidgets.StatusPill.new()
	header_extras.add_child(_feuds_pill)

	_tab_bar = TabBar.new()
	_tab_bar.tab_alignment = TabBar.ALIGNMENT_LEFT
	_tab_bar.add_tab("")
	_tab_bar.add_tab("")
	_tab_bar.add_tab("")
	_tab_bar.tab_changed.connect(_on_tab_changed)
	root_vbox.add_child(_tab_bar)

	root_vbox.add_child(HSeparator.new())

	# Tab 1: Relations Matrix
	_matrix_page = _make_tab_page(root_vbox, true)
	var filter_row := HFlowContainer.new()
	filter_row.add_theme_constant_override("h_separation", 8)
	filter_row.add_theme_constant_override("v_separation", 6)
	_matrix_page.add_child(filter_row)

	for fk in MATRIX_FILTERS:
		var fbtn := Button.new()
		fbtn.pressed.connect(set_matrix_filter.bind(fk))
		filter_row.add_child(fbtn)
		_matrix_filter_buttons[fk] = fbtn

	var matrix_scroll := _make_scroll(false)
	_matrix_page.add_child(matrix_scroll)
	_matrix_list_vbox = _make_scroll_list(matrix_scroll, 8)

	# Tab 2: Active Turn Interactions
	_interactions_page = _make_tab_page(root_vbox, false)
	var interactions_scroll := _make_scroll(false)
	_interactions_page.add_child(interactions_scroll)
	_interactions_list_vbox = _make_scroll_list(interactions_scroll, 10)

	# Tab 3: Faction Standings (horizontal scroll enabled so wide table never clips)
	_standings_page = _make_tab_page(root_vbox, false)
	var standings_scroll := _make_scroll(true)
	_standings_page.add_child(standings_scroll)
	_standings_vbox = _make_scroll_list(standings_scroll, 12)

	_update_static_labels()


func open_modal(state: EvoTypes.WorldState, lang: String = "es") -> void:
	if _title_label == null:
		_ready()
	_world_state = state
	_lang = lang
	visible = true
	EvoUiWidgets.fit_modal_shell(self, _shell, SHELL_MIN_SIZE, SHELL_MAX_SIZE)
	_update_static_labels()
	_mark_all_dirty_and_rebuild_active()


func refresh(state: EvoTypes.WorldState, lang: String = "") -> void:
	_world_state = state
	if lang != "":
		_lang = lang
	if _title_label == null:
		return
	if visible:
		_update_static_labels()
		_mark_all_dirty_and_rebuild_active()
	else:
		_dirty_tabs = [true, true, true]


func set_language(lang: String) -> void:
	_lang = lang
	if _title_label == null:
		return
	_update_static_labels()
	if visible:
		_mark_all_dirty_and_rebuild_active()
	else:
		_dirty_tabs = [true, true, true]


func close_modal() -> void:
	visible = false


func set_active_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 2)
	if _tab_bar.current_tab != _active_tab:
		_tab_bar.current_tab = _active_tab
	_sync_tab_visibility()
	if visible and _dirty_tabs[_active_tab]:
		_ensure_active_tab_built()


func set_matrix_filter(filter_id: String) -> void:
	if MATRIX_FILTERS.has(filter_id):
		_matrix_filter = filter_id
		_dirty_tabs[0] = true
		if visible and _active_tab == 0:
			_ensure_active_tab_built()


func _make_tab_page(parent: VBoxContainer, is_vis: bool) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.visible = is_vis
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)
	return page


func _make_scroll(allow_horizontal: bool) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if allow_horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	return scroll


func _make_scroll_list(scroll: ScrollContainer, sep: int) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", sep)
	scroll.add_child(vb)
	return vb


func _sync_tab_visibility() -> void:
	_matrix_page.visible = (_active_tab == 0)
	_interactions_page.visible = (_active_tab == 1)
	_standings_page.visible = (_active_tab == 2)


func _update_static_labels() -> void:
	_title_label.text = EvoI18n.t(_lang, "diplomacy.title")
	_close_btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Cerrar (Esc)", "Close (Esc)")
	_tab_bar.set_tab_title(0, EvoI18n.t(_lang, "diplomacy.tab.matrix"))
	_tab_bar.set_tab_title(1, EvoI18n.t(_lang, "diplomacy.tab.interactions"))
	_tab_bar.set_tab_title(2, EvoI18n.t(_lang, "diplomacy.tab.standings"))
	_sync_tab_visibility()


func _mark_all_dirty_and_rebuild_active() -> void:
	_cached_stats = EvoWorldStats.compute_world_stats(_world_state) if _world_state != null else {}
	_update_header_pills(_cached_stats)
	_dirty_tabs = [true, true, true]
	_ensure_active_tab_built()


func _ensure_active_tab_built() -> void:
	match _active_tab:
		0:
			_rebuild_matrix()
		1:
			_rebuild_interactions()
		2:
			if _cached_stats.is_empty() and _world_state != null:
				_cached_stats = EvoWorldStats.compute_world_stats(_world_state)
			_rebuild_standings(_cached_stats)
	_dirty_tabs[_active_tab] = false


func _update_header_pills(stats: Dictionary) -> void:
	if _world_state == null or stats.is_empty():
		_gen_pill.set_status("G0", EvoUiStyle.ACCENT_BRASS, "", false)
		_pacts_pill.set_status("0", EvoUiStyle.STATUS_OK, "diplomacy", false)
		_feuds_pill.set_status("0", EvoUiStyle.STATUS_DANGER, "conflict", false)
		return
	_gen_pill.set_status("G%d" % _world_state.generation, EvoUiStyle.ACCENT_BRASS, "", false)
	_pacts_pill.set_status(
		"%s %d" % [EvoI18n.t(_lang, "diplomacy.col.pacts"), int(stats["pacts"])],
		EvoUiStyle.STATUS_OK,
		"diplomacy",
		false
	)
	_feuds_pill.set_status(
		"%s %d" % [EvoI18n.t(_lang, "diplomacy.col.feuds"), int(stats["vendettas"])],
		EvoUiStyle.STATUS_DANGER,
		"conflict",
		false
	)


# ==============================================================================
# Tab 1 — Relations Matrix
# ==============================================================================

func _collect_active_relations() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if _world_state == null:
		return items
	for pk in _world_state.relations.keys():
		var rel: EvoTypes.Relation = _world_state.relations[pk]
		var id_a := rel.id_a
		var id_b := rel.id_b
		if id_a == "" or id_b == "":
			var parts := str(pk).split("__")
			if parts.size() == 2:
				id_a = parts[0]
				id_b = parts[1]
		if not _world_state.demes.has(id_a) or not _world_state.demes.has(id_b):
			continue
		var da: EvoTypes.Deme = _world_state.demes[id_a]
		var db: EvoTypes.Deme = _world_state.demes[id_b]
		if da.population <= 0 or db.population <= 0:
			continue
		var cb_ab := int(da.casus_belli[id_b]) if da.casus_belli.has(id_b) else 0
		var cb_ba := int(db.casus_belli[id_a]) if db.casus_belli.has(id_a) else 0
		var salience := EvoHudInspectorFormatters.relation_salience(rel, maxi(cb_ab, cb_ba))
		items.append({
			"rel": rel,
			"deme_a": da,
			"deme_b": db,
			"cb_ab": cb_ab,
			"cb_ba": cb_ba,
			"salience": salience
		})
	items.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return float(x["salience"]) > float(y["salience"])
	)
	return items


func _matches_matrix_filter(item: Dictionary, filter_id: String) -> bool:
	var rel: EvoTypes.Relation = item["rel"]
	match filter_id:
		"pacts":
			return rel.pact_turns > 0
		"feuds":
			return rel.feud_turns > 0
		"vassals":
			return rel.vassal_turns > 0 and rel.vassal_of != ""
		"proposals":
			return rel.proposal_kind != ""
	return true


func _matrix_filter_label(filter_id: String) -> String:
	match filter_id:
		"all":
			return EvoI18n.t(_lang, "filter.interaction.all")
		"pacts":
			return EvoI18n.t(_lang, "diplomacy.col.pacts")
		"feuds":
			return EvoI18n.t(_lang, "diplomacy.col.feuds")
		"vassals":
			return EvoI18n.t(_lang, "diplomacy.col.vassals")
		"proposals":
			return EvoI18n.t(_lang, "ui.pending_proposals")
	return filter_id


func _rebuild_matrix() -> void:
	_clear_vbox(_matrix_list_vbox)
	var all_items := _collect_active_relations()
	for fk in MATRIX_FILTERS:
		var cnt := 0
		for it in all_items:
			if _matches_matrix_filter(it, fk):
				cnt += 1
		var btn: Button = _matrix_filter_buttons[fk]
		btn.text = "%s (%d)" % [_matrix_filter_label(fk), cnt]
		EvoUiStyle.style_button(btn, "active" if _matrix_filter == fk else "secondary")

	var shown := 0
	for it in all_items:
		if not _matches_matrix_filter(it, _matrix_filter):
			continue
		_matrix_list_vbox.add_child(_create_relation_card(it))
		shown += 1

	if shown == 0:
		_matrix_list_vbox.add_child(EvoUiWidgets.make_empty_label(EvoI18n.t(_lang, "diplomacy.no_relations")))


func _dominant_relation_visual(rel: EvoTypes.Relation) -> Dictionary:
	if rel.feud_turns > 0:
		return {"type": "war", "accent": EvoUiStyle.get_interaction_color("feud")}
	if rel.vassal_turns > 0 and rel.vassal_of != "":
		return {"type": "vassal", "accent": EvoUiStyle.get_interaction_color("vassal")}
	if rel.pact_turns > 0:
		return {"type": "pact", "accent": EvoUiStyle.get_interaction_color("pact")}
	if rel.proposal_kind != "":
		var prop_type := "offer_pact" if rel.proposal_kind == "pact" else ("offer_union" if rel.proposal_kind == "union" else "demand_tribute")
		return {"type": prop_type, "accent": EvoUiStyle.ACCENT_BRASS}
	if rel.truce_turns > 0:
		return {"type": "truce", "accent": EvoUiStyle.get_interaction_color("truce")}
	if rel.trade_count > 0:
		return {"type": "trade", "accent": EvoUiStyle.get_interaction_color("trade")}
	return {"type": "diplomacy", "accent": EvoUiStyle.BORDER_DEFAULT}


func _create_relation_card(item: Dictionary) -> Control:
	var rel: EvoTypes.Relation = item["rel"]
	var da: EvoTypes.Deme = item["deme_a"]
	var db: EvoTypes.Deme = item["deme_b"]
	var vis := _dominant_relation_visual(rel)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(12, 10, EvoUiStyle.RADIUS_MD, vis["accent"] as Color))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)
	top_row.add_child(_make_deme_chip_button(da))

	var sep_lbl := Label.new()
	sep_lbl.text = "↔"
	EvoUiStyle.style_label(sep_lbl, "secondary")
	top_row.add_child(sep_lbl)
	top_row.add_child(_make_deme_chip_button(db))

	var pills_flow := HFlowContainer.new()
	pills_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pills_flow.add_theme_constant_override("h_separation", 6)
	pills_flow.add_theme_constant_override("v_separation", 4)
	top_row.add_child(pills_flow)
	_populate_relation_pills(pills_flow, rel, da, db, int(item["cb_ab"]), int(item["cb_ba"]))

	var last_ev_label := EvoUiStyle.get_event_type_label(rel.last_event, _lang) if rel.last_event != "" else ""
	var reason_txt := last_ev_label if last_ev_label != "" else ("%s ↔ %s" % [da.name, db.name])
	var map_btn := Button.new()
	map_btn.text = EvoI18n.t(_lang, "diplomacy.view_on_map")
	EvoUiStyle.style_button(map_btn, "secondary")
	map_btn.pressed.connect(_emit_focus_pair.bind(da.hex_id, db.hex_id, str(vis["type"]), reason_txt))
	top_row.add_child(map_btn)

	vb.add_child(_build_relation_bars_row(rel, da, db))

	if last_ev_label != "":
		var ev_lbl := Label.new()
		ev_lbl.text = "%s: %s" % [EvoI18n.t(_lang, "diplomacy.col.last_event"), last_ev_label]
		ev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(ev_lbl, "secondary")
		vb.add_child(ev_lbl)

	return card


func _populate_relation_pills(
	pills_flow: HFlowContainer,
	rel: EvoTypes.Relation,
	da: EvoTypes.Deme,
	db: EvoTypes.Deme,
	cb_ab: int,
	cb_ba: int
) -> void:
	if rel.pact_turns > 0:
		var p := EvoUiWidgets.StatusPill.new()
		p.set_status("%s %dt" % [EvoI18n.t(_lang, "badge.pact"), rel.pact_turns], EvoUiStyle.get_interaction_color("pact"), "diplomacy", false)
		pills_flow.add_child(p)
	if rel.feud_turns > 0:
		var p := EvoUiWidgets.StatusPill.new()
		p.set_status("%s %dt" % [EvoI18n.t(_lang, "badge.feud"), rel.feud_turns], EvoUiStyle.get_interaction_color("feud"), "conflict", false)
		pills_flow.add_child(p)
	if rel.vassal_turns > 0 and rel.vassal_of != "":
		var overlord_name := da.name if rel.vassal_of == da.id else db.name
		var vassal_name := db.name if rel.vassal_of == da.id else da.name
		var p := EvoUiWidgets.StatusPill.new()
		p.set_status(
			"%s: %s (%dt)" % [EvoI18n.t(_lang, "badge.vassal"), _short_name(vassal_name), rel.vassal_turns],
			EvoUiStyle.get_interaction_color("vassal"),
			"crown",
			false
		)
		p.tooltip_text = "%s → %s (%s %dt)" % [vassal_name, overlord_name, EvoI18n.t(_lang, "badge.overlord"), rel.vassal_turns]
		pills_flow.add_child(p)
	if rel.truce_turns > 0:
		var p := EvoUiWidgets.StatusPill.new()
		p.set_status("%s %dt" % [EvoI18n.t(_lang, "badge.truce"), rel.truce_turns], EvoUiStyle.get_interaction_color("truce"), "shield", false)
		pills_flow.add_child(p)
	if rel.proposal_kind != "":
		var proposer_name := da.name if rel.proposal_from == da.id else db.name
		var kind_label := EvoHudInspectorFormatters.format_proposal_kind(rel.proposal_kind, _lang)
		var prop_txt := "%s (%s)" % [EvoI18n.t(_lang, "badge.pending_offer"), kind_label]
		if rel.proposal_kind == "tribute" and rel.proposal_amount > 0.0:
			prop_txt = "%s (%.0f)" % [prop_txt, rel.proposal_amount]
		var p := EvoUiWidgets.StatusPill.new()
		p.set_status(prop_txt, EvoUiStyle.ACCENT_BRASS)
		p.tooltip_text = "%s → %s" % [proposer_name, kind_label]
		pills_flow.add_child(p)
	if cb_ab > 0 or cb_ba > 0:
		var p := EvoUiWidgets.StatusPill.new()
		p.set_status("%s %dt" % [EvoI18n.t(_lang, "badge.casus_belli"), maxi(cb_ab, cb_ba)], EvoUiStyle.get_interaction_color("betrayal"), "conflict", false)
		pills_flow.add_child(p)


func _build_relation_bars_row(rel: EvoTypes.Relation, da: EvoTypes.Deme, db: EvoTypes.Deme) -> HBoxContainer:
	var mid_row := HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 16)

	var op_ab := rel.get_opinion_from(da.id)
	var op_ba := rel.get_opinion_from(db.id)

	var bar_ab := EvoUiWidgets.BipolarBar.new()
	bar_ab.set_data(op_ab, "%s → %s" % [_short_name(da.name), _short_name(db.name)], "%+.2f" % op_ab)
	mid_row.add_child(bar_ab)

	var bar_ba := EvoUiWidgets.BipolarBar.new()
	bar_ba.set_data(op_ba, "%s → %s" % [_short_name(db.name), _short_name(da.name)], "%+.2f" % op_ba)
	mid_row.add_child(bar_ba)

	var stats_box := VBoxContainer.new()
	stats_box.custom_minimum_size = Vector2(220.0, 0.0)
	stats_box.add_theme_constant_override("separation", 2)
	mid_row.add_child(stats_box)

	var trade_lbl := Label.new()
	trade_lbl.text = "%s ×%d" % [EvoI18n.t(_lang, "badge.trades"), rel.trade_count]
	EvoUiStyle.style_label(trade_lbl, "mono")
	trade_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_WARN if rel.trade_count > 0 else EvoUiStyle.TEXT_MUTED)
	stats_box.add_child(trade_lbl)

	var g_max := maxf(rel.get_grievance(da.id), rel.get_grievance(db.id))
	var f_max := maxf(rel.get_favor(da.id), rel.get_favor(db.id))
	var gf_lbl := Label.new()
	gf_lbl.text = "%s %d%%/%d%%  ·  %s %d%%/%d%%" % [
		EvoI18n.t(_lang, "ui.grievance"),
		int(round(rel.get_grievance(da.id) * 100.0)),
		int(round(rel.get_grievance(db.id) * 100.0)),
		EvoI18n.t(_lang, "ui.favor"),
		int(round(rel.get_favor(da.id) * 100.0)),
		int(round(rel.get_favor(db.id) * 100.0))
	]
	EvoUiStyle.style_label(gf_lbl, "muted")
	if g_max >= 0.35:
		gf_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_DANGER)
	elif f_max >= 0.25:
		gf_lbl.add_theme_color_override("font_color", EvoUiStyle.STATUS_OK)
	stats_box.add_child(gf_lbl)
	return mid_row


# ==============================================================================
# Tab 2 — Active Turn Interactions
# ==============================================================================

func _collect_turn_interactions() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _world_state == null:
		return entries
	var source_events: Array[Dictionary] = _world_state.turn_events if not _world_state.turn_events.is_empty() else _world_state.last_turn_events
	var seen_pairs: Dictionary = {}

	for ev in source_events:
		entries.append(ev)
		seen_pairs["%s|%s|%s" % [str(ev["type"]), str(ev["from_deme"]), str(ev["to_deme"])]] = true

	for fl in _world_state.active_flows:
		var sig := "%s|%s|%s" % [fl.flow_type, fl.from_deme_id, fl.to_deme_id]
		if seen_pairs.has(sig):
			continue
		if fl.flow_type == "exchange" and seen_pairs.has("trade|%s|%s" % [fl.from_deme_id, fl.to_deme_id]):
			continue
		if fl.flow_type == "epidemic" and seen_pairs.has("epidemic_spread|%s|%s" % [fl.from_deme_id, fl.to_deme_id]):
			continue
		seen_pairs[sig] = true
		entries.append({
			"type": fl.flow_type,
			"from_hex": fl.from_hex_id,
			"to_hex": fl.to_hex_id,
			"from_deme": fl.from_deme_id,
			"to_deme": fl.to_deme_id,
			"actor_name": _resolve_deme_name(fl.from_deme_id),
			"target_name": _resolve_deme_name(fl.to_deme_id),
			"magnitude": fl.intensity,
			"casualties": 0,
			"is_flow": true
		})
	return entries


func _rebuild_interactions() -> void:
	_clear_vbox(_interactions_list_vbox)
	var all_events := _collect_turn_interactions()
	if all_events.is_empty():
		_interactions_list_vbox.add_child(EvoUiWidgets.make_empty_label(EvoI18n.t(_lang, "diplomacy.no_interactions")))
		return

	var grouped: Dictionary = {"conflict": [], "diplomacy": [], "economy": [], "ecology": []}
	for ev in all_events:
		var cat := EvoUiStyle.get_interaction_category(str(ev["type"]))
		if not grouped.has(cat):
			cat = "ecology"
		(grouped[cat] as Array).append(ev)

	for sec_id in INTERACTION_SECTIONS:
		var bucket: Array = grouped[sec_id]
		if bucket.is_empty():
			continue
		var hdr := EvoUiWidgets.make_section_header("%s (%d)" % [_section_title(sec_id), bucket.size()])
		var glyph := EvoUiWidgets.VectorGlyph.new(sec_id, _section_color(sec_id), 14.0)
		hdr.add_child(glyph)
		hdr.move_child(glyph, 0)
		_interactions_list_vbox.add_child(hdr)

		for ev in bucket:
			_interactions_list_vbox.add_child(_create_interaction_card(ev as Dictionary))


func _create_interaction_card(ev: Dictionary) -> Control:
	var ev_type := str(ev["type"])
	var ev_color := EvoUiStyle.get_interaction_color(ev_type)
	var from_hex := str(ev["from_hex"])
	var to_hex := str(ev["to_hex"])
	var from_deme := str(ev["from_deme"])
	var to_deme := str(ev["to_deme"])
	var actor_name := str(ev["actor_name"])
	if actor_name == "" and from_deme != "":
		actor_name = _resolve_deme_name(from_deme)
	var target_name := str(ev["target_name"])
	if target_name == "" and to_deme != "":
		target_name = _resolve_deme_name(to_deme)
	var magnitude := float(ev["magnitude"])
	var casualties := int(ev["casualties"])
	var reason := str(ev["reason"]) if ev.has("reason") else ""
	var envoy := str(ev["envoy"]) if ev.has("envoy") else ""

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(12, 8, EvoUiStyle.RADIUS_MD, ev_color))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	var type_pill := EvoUiWidgets.StatusPill.new()
	type_pill.set_status(EvoUiStyle.format_interaction_pill(ev_type, _lang), ev_color, "", false)
	top_row.add_child(type_pill)

	if actor_name != "":
		var actor_hex_col := str(ev["actor_color"]) if ev.has("actor_color") else ""
		top_row.add_child(EvoUiWidgets.make_swatch(Vector2(10.0, 10.0), _resolve_deme_color(from_deme, actor_hex_col)))
		var act_lbl := Label.new()
		act_lbl.text = actor_name
		EvoUiStyle.style_label(act_lbl, "body")
		top_row.add_child(act_lbl)

	if target_name != "":
		var arr_lbl := Label.new()
		arr_lbl.text = "→"
		EvoUiStyle.style_label(arr_lbl, "muted")
		top_row.add_child(arr_lbl)
		top_row.add_child(EvoUiWidgets.make_swatch(Vector2(10.0, 10.0), _resolve_deme_color(to_deme, "")))
		var tgt_lbl := Label.new()
		tgt_lbl.text = target_name
		EvoUiStyle.style_label(tgt_lbl, "body")
		top_row.add_child(tgt_lbl)

	var coords_lbl := Label.new()
	coords_lbl.text = "(%s) → (%s)" % [from_hex, to_hex] if (to_hex != "" and to_hex != from_hex) else ("(%s)" % from_hex)
	EvoUiStyle.style_label(coords_lbl, "muted")
	top_row.add_child(coords_lbl)

	if casualties > 0:
		var cas_pill := EvoUiWidgets.StatusPill.new()
		cas_pill.set_status("-%d" % casualties, EvoUiStyle.STATUS_DANGER, "", false)
		top_row.add_child(cas_pill)
	if magnitude >= 1.0 and not (ev.has("is_flow") and bool(ev["is_flow"])):
		var mag_pill := EvoUiWidgets.StatusPill.new()
		mag_pill.set_status("+%d" % int(round(magnitude)), ev_color, "", false)
		top_row.add_child(mag_pill)
	if ev_type == "trade" and ev.has("mutual"):
		var tr_pill := EvoUiWidgets.StatusPill.new()
		tr_pill.set_status(EvoI18n.t(_lang, "badge.mutual" if bool(ev["mutual"]) else "badge.unilateral"), EvoUiStyle.STATUS_WARN, "", false)
		top_row.add_child(tr_pill)
	if ev_type == "aid" and ev.has("is_rescue") and bool(ev["is_rescue"]):
		var rescue_pill := EvoUiWidgets.StatusPill.new()
		rescue_pill.set_status(EvoI18n.t(_lang, "badge.famine_rescue"), EvoUiStyle.STATUS_OK, "", false)
		top_row.add_child(rescue_pill)
	if ev_type == "proposal_rejected" and ev.has("casus_belli") and bool(ev["casus_belli"]):
		var cb_pill := EvoUiWidgets.StatusPill.new()
		cb_pill.set_status(EvoI18n.t(_lang, "badge.casus_belli"), EvoUiStyle.get_interaction_color("betrayal"), "", false)
		top_row.add_child(cb_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	var map_btn := Button.new()
	map_btn.text = EvoI18n.t(_lang, "diplomacy.view_on_map")
	EvoUiStyle.style_button(map_btn, "secondary")
	var focus_reason := reason if reason != "" else (envoy if envoy != "" else EvoUiStyle.get_event_type_label(ev_type, _lang))
	map_btn.pressed.connect(_emit_focus_pair.bind(from_hex, to_hex, ev_type, focus_reason))
	top_row.add_child(map_btn)

	if reason != "":
		var r_lbl := Label.new()
		r_lbl.text = reason
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(r_lbl, "secondary")
		vb.add_child(r_lbl)

	if envoy != "":
		var quote_panel := PanelContainer.new()
		quote_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_quote_panel(10, 5))
		vb.add_child(quote_panel)
		var q_lbl := Label.new()
		q_lbl.text = "\"%s\"" % envoy
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(q_lbl, "secondary")
		q_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_MESSAGE_WARM)
		quote_panel.add_child(q_lbl)

	return card


# ==============================================================================
# Tab 3 — Faction Standings
# ==============================================================================

func _rebuild_standings(stats: Dictionary) -> void:
	_clear_vbox(_standings_vbox)
	if _world_state == null or stats.is_empty():
		return

	var by_slot: Dictionary = stats["by_slot"]
	var active_slots: Array[String] = []
	for sl in SLOT_ORDER:
		if by_slot.has(sl):
			active_slots.append(sl)
	if active_slots.is_empty():
		active_slots = ["A", "B"]

	var agg := _aggregate_slot_standings(active_slots)
	_standings_vbox.add_child(_build_standings_header())

	var ethos_cards_row := HBoxContainer.new()
	ethos_cards_row.add_theme_constant_override("separation", 10)

	for sl in active_slots:
		var sd: Dictionary = by_slot[sl] if by_slot.has(sl) else (stats["a"] if sl == "A" else stats["b"])
		var meta := _resolve_slot_meta(sl, sd)
		var acc: Dictionary = agg["ethos"][sl]
		var w := maxf(1.0, float(acc["weight"]))
		var em := float(acc["martial"]) / w
		var ec := float(acc["mercantile"]) / w
		var eo := float(acc["communal"]) / w

		_standings_vbox.add_child(_build_standings_row(sl, sd, meta, agg, em, ec, eo))
		ethos_cards_row.add_child(_build_ethos_card(meta, em, ec, eo))

	_standings_vbox.add_child(EvoUiWidgets.make_section_header(EvoI18n.t(_lang, "ui.ethos")))
	_standings_vbox.add_child(ethos_cards_row)


func _aggregate_slot_standings(active_slots: Array[String]) -> Dictionary:
	var slot_pacts: Dictionary = {}
	var slot_feuds: Dictionary = {}
	var slot_vassals: Dictionary = {}
	var slot_ethos: Dictionary = {}
	var slot_lead_deme: Dictionary = {}

	for sl in active_slots:
		slot_pacts[sl] = 0
		slot_feuds[sl] = 0
		slot_vassals[sl] = 0
		slot_ethos[sl] = {"martial": 0.0, "mercantile": 0.0, "communal": 0.0, "weight": 0.0}
		slot_lead_deme[sl] = null

	for d: EvoTypes.Deme in _world_state.demes.values():
		if d.population <= 0:
			continue
		var sl := _resolve_deme_slot(d)
		if not slot_ethos.has(sl):
			continue
		var acc: Dictionary = slot_ethos[sl]
		var w := float(d.population)
		acc["martial"] = float(acc["martial"]) + float(d.ethos["martial"]) * w
		acc["mercantile"] = float(acc["mercantile"]) + float(d.ethos["mercantile"]) * w
		acc["communal"] = float(acc["communal"]) + float(d.ethos["communal"]) * w
		acc["weight"] = float(acc["weight"]) + w
		var cur_lead: EvoTypes.Deme = slot_lead_deme[sl]
		if cur_lead == null or d.population > cur_lead.population:
			slot_lead_deme[sl] = d

	for rel: EvoTypes.Relation in _world_state.relations.values():
		if not _world_state.demes.has(rel.id_a) or not _world_state.demes.has(rel.id_b):
			continue
		var da: EvoTypes.Deme = _world_state.demes[rel.id_a]
		var db: EvoTypes.Deme = _world_state.demes[rel.id_b]
		if da.population <= 0 or db.population <= 0:
			continue
		var sl_a := _resolve_deme_slot(da)
		var sl_b := _resolve_deme_slot(db)
		if rel.pact_turns > 0:
			if slot_pacts.has(sl_a):
				slot_pacts[sl_a] = int(slot_pacts[sl_a]) + 1
			if sl_b != sl_a and slot_pacts.has(sl_b):
				slot_pacts[sl_b] = int(slot_pacts[sl_b]) + 1
		if rel.feud_turns > 0:
			if slot_feuds.has(sl_a):
				slot_feuds[sl_a] = int(slot_feuds[sl_a]) + 1
			if sl_b != sl_a and slot_feuds.has(sl_b):
				slot_feuds[sl_b] = int(slot_feuds[sl_b]) + 1
		if rel.vassal_turns > 0 and rel.vassal_of != "" and _world_state.demes.has(rel.vassal_of):
			var overlord_slot := _resolve_deme_slot(_world_state.demes[rel.vassal_of])
			if slot_vassals.has(overlord_slot):
				slot_vassals[overlord_slot] = int(slot_vassals[overlord_slot]) + 1

	return {
		"pacts": slot_pacts,
		"feuds": slot_feuds,
		"vassals": slot_vassals,
		"ethos": slot_ethos,
		"lead": slot_lead_deme
	}


func _build_standings_header() -> PanelContainer:
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(10, 7, EvoUiStyle.RADIUS_SM))

	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 5)
	header_panel.add_child(h_row)

	for cd in STANDINGS_COLUMNS:
		var hl := Label.new()
		hl.text = EvoI18n.t(_lang, str(cd["key"])).to_upper()
		hl.custom_minimum_size = Vector2(float(cd["w"]), 0.0)
		hl.horizontal_alignment = int(cd["align"])
		hl.clip_text = true
		hl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if bool(cd["expand"]):
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		EvoUiStyle.style_label(hl, "section")
		h_row.add_child(hl)
	return header_panel


func _build_standings_row(
	sl: String,
	sd: Dictionary,
	meta: Dictionary,
	agg: Dictionary,
	em: float,
	ec: float,
	eo: float
) -> PanelContainer:
	var f_col: Color = meta["color"]
	var row_card := PanelContainer.new()
	row_card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD, f_col))

	var r_box := HBoxContainer.new()
	r_box.add_theme_constant_override("separation", 5)
	row_card.add_child(r_box)

	var lead_deme: EvoTypes.Deme = agg["lead"][sl]
	var f_btn := Button.new()
	f_btn.text = "%s [%s] %s" % [str(meta["icon"]), sl, str(meta["name"])]
	f_btn.custom_minimum_size = Vector2(160.0, 0.0)
	f_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	f_btn.clip_text = true
	f_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_button(f_btn, "ghost")
	f_btn.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	if lead_deme != null:
		f_btn.pressed.connect(_emit_select_deme.bind(lead_deme.id, lead_deme.hex_id))
	else:
		f_btn.disabled = true
	r_box.add_child(f_btn)

	var pop := int(sd["population"])
	var pop_delta := int(sd["pop_delta"])
	var pop_str := "%d (%+d)" % [pop, pop_delta] if pop_delta != 0 else ("%d" % pop)
	var pop_col := EvoUiStyle.STATUS_OK if pop_delta > 0 else (EvoUiStyle.STATUS_DANGER if pop_delta < 0 else EvoUiStyle.TEXT_PRIMARY)

	var food_ratio := float(sd["food_ratio"])
	var sal_ratio := float(sd["salubrity_avg"])
	var pacts_n := int(agg["pacts"][sl])
	var feuds_n := int(agg["feuds"][sl])
	var vassals_n := int(agg["vassals"][sl])

	r_box.add_child(_make_table_cell("%d" % int(sd["villages"]), 108.0, EvoUiStyle.TEXT_PRIMARY))
	r_box.add_child(_make_table_cell(pop_str, 94.0, pop_col))
	r_box.add_child(_make_table_cell("%.0f" % float(sd["reserves"]), 74.0, EvoUiStyle.TEXT_PRIMARY))
	r_box.add_child(_make_table_cell("%d%%" % int(round(food_ratio * 100.0)), 70.0, EvoHudInspectorFormatters.food_ratio_color(food_ratio)))
	r_box.add_child(_make_table_cell("%d%%" % int(round(sal_ratio * 100.0)), 86.0, EvoHudInspectorFormatters.salubrity_color(sal_ratio)))
	r_box.add_child(_make_table_cell("%d" % int(sd["rural_hexes"]), 70.0, EvoUiStyle.TEXT_SECONDARY))
	r_box.add_child(_make_table_cell("%d" % pacts_n, 58.0, EvoUiStyle.STATUS_OK if pacts_n > 0 else EvoUiStyle.TEXT_MUTED))
	r_box.add_child(_make_table_cell("%d" % feuds_n, 74.0, EvoUiStyle.STATUS_DANGER if feuds_n > 0 else EvoUiStyle.TEXT_MUTED))
	r_box.add_child(_make_table_cell("%d" % vassals_n, 74.0, EvoUiStyle.STATUS_CULTURE if vassals_n > 0 else EvoUiStyle.TEXT_MUTED))

	var dom_ethos := _dominant_ethos_info(em, ec, eo)
	var ethos_wrap := CenterContainer.new()
	ethos_wrap.custom_minimum_size = Vector2(112.0, 0.0)
	var ethos_pill := EvoUiWidgets.StatusPill.new()
	ethos_pill.set_status(str(dom_ethos["label"]), dom_ethos["color"] as Color, "", true)
	ethos_wrap.add_child(ethos_pill)
	r_box.add_child(ethos_wrap)
	return row_card


func _build_ethos_card(meta: Dictionary, em: float, ec: float, eo: float) -> PanelContainer:
	var ec_card := PanelContainer.new()
	ec_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ec_card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD, meta["color"] as Color))

	var ec_vb := VBoxContainer.new()
	ec_vb.add_theme_constant_override("separation", 6)
	ec_card.add_child(ec_vb)

	var ec_title := Label.new()
	ec_title.text = "%s %s" % [str(meta["icon"]), str(meta["name"])]
	ec_title.clip_text = true
	ec_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(ec_title, "title")
	ec_vb.add_child(ec_title)

	var c_mar := EvoHudInspectorFormatters.ethos_bar_colors("martial")
	var b_mar := EvoUiWidgets.BipolarBar.new()
	b_mar.set_data(em, EvoI18n.t(_lang, "ui.ethos_martial"), "%+.2f" % em, c_mar[0], c_mar[1])
	ec_vb.add_child(b_mar)

	var c_mer := EvoHudInspectorFormatters.ethos_bar_colors("mercantile")
	var b_mer := EvoUiWidgets.BipolarBar.new()
	b_mer.set_data(ec, EvoI18n.t(_lang, "ui.ethos_mercantile"), "%+.2f" % ec, c_mer[0], c_mer[1])
	ec_vb.add_child(b_mer)

	var c_com := EvoHudInspectorFormatters.ethos_bar_colors("communal")
	var b_com := EvoUiWidgets.BipolarBar.new()
	b_com.set_data(eo, EvoI18n.t(_lang, "ui.ethos_communal"), "%+.2f" % eo, c_com[0], c_com[1])
	ec_vb.add_child(b_com)
	return ec_card


# ==============================================================================
# Shared Small UI & Domain Helpers
# ==============================================================================

func _clear_vbox(vb: VBoxContainer) -> void:
	for child in vb.get_children():
		vb.remove_child(child)
		child.queue_free()


func _make_table_cell(text_val: String, min_w: float, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.custom_minimum_size = Vector2(min_w, 0.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	EvoUiStyle.style_label(lbl, "mono")
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _make_deme_chip_button(d: EvoTypes.Deme) -> Control:
	var col := _resolve_deme_color(d.id, d.color)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(EvoUiWidgets.make_swatch(Vector2(10.0, 10.0), col))

	var btn := Button.new()
	btn.text = "%s (%s)" % [EvoHudInspectorFormatters.clean_deme_name(d), d.hex_id]
	EvoUiStyle.style_button(btn, "ghost")
	btn.add_theme_stylebox_override("normal", EvoUiStyle.make_pill_style(col, 0.65, 10, 3))
	btn.add_theme_stylebox_override("hover", EvoUiStyle.make_pill_style(col.lightened(0.15), 0.90, 10, 3))
	btn.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	btn.pressed.connect(_emit_select_deme.bind(d.id, d.hex_id))
	hb.add_child(btn)
	return hb


func _resolve_deme_slot(d: EvoTypes.Deme) -> String:
	if d.faction_slot != "":
		return d.faction_slot
	return "B" if EvoWorldStats._is_side_b_deme(_world_state, d) else "A"


func _resolve_slot_meta(slot: String, side_dict: Dictionary) -> Dictionary:
	var sid := str(side_dict["strategy_id"]) if side_dict.has("strategy_id") else ""
	if sid == "" and _world_state != null:
		sid = _world_state.strategy_a_id if slot == "A" else (_world_state.strategy_b_id if slot == "B" else "")
	var col: Color = EvoUiStyle.FACTION_SLOT_COLORS[slot] if EvoUiStyle.FACTION_SLOT_COLORS.has(slot) else EvoUiStyle.ACCENT_BRASS
	var icon := "🛡️"
	var display_name := slot
	if _world_state != null and _world_state.strategies_catalog.has(sid):
		var sdef: EvoTypes.StrategyDef = _world_state.strategies_catalog[sid]
		col = Color.from_string(sdef.color, col)
		icon = sdef.icon
		display_name = EvoI18n.strategy_name(_lang, sdef)
	return {"color": col, "icon": icon, "name": display_name}


func _resolve_deme_name(deme_id: String) -> String:
	if _world_state != null and _world_state.demes.has(deme_id):
		return (_world_state.demes[deme_id] as EvoTypes.Deme).name
	return deme_id


func _resolve_deme_color(deme_id: String, fallback_hex: String) -> Color:
	if _world_state != null and _world_state.demes.has(deme_id):
		var d: EvoTypes.Deme = _world_state.demes[deme_id]
		if _world_state.strategies_catalog.has(d.strategy_id):
			return Color.from_string((_world_state.strategies_catalog[d.strategy_id] as EvoTypes.StrategyDef).color, EvoUiStyle.ACCENT_BRASS)
		return Color.from_string(d.color, EvoUiStyle.ACCENT_BRASS)
	if fallback_hex != "":
		return Color.from_string(fallback_hex, EvoUiStyle.ACCENT_BRASS)
	return EvoUiStyle.ACCENT_BRASS


func _short_name(full_name: String) -> String:
	var idx := full_name.find(" (")
	var base := full_name.substr(0, idx) if idx > 0 else full_name
	return base if base.length() <= 18 else (base.substr(0, 17) + "…")


func _dominant_ethos_info(em: float, ec: float, eo: float) -> Dictionary:
	var best_val := em
	var best_key := "ui.ethos_martial"
	var best_col := EvoUiStyle.STATUS_DANGER
	if ec > best_val:
		best_val = ec
		best_key = "ui.ethos_mercantile"
		best_col = EvoUiStyle.STATUS_WARN
	if eo > best_val:
		best_val = eo
		best_key = "ui.ethos_communal"
		best_col = EvoUiStyle.get_interaction_color("pact")
	if best_val < 0.08:
		return {"label": EvoUiStyle.tr_text(_lang, "Equilibrado", "Balanced"), "color": EvoUiStyle.TEXT_SECONDARY}
	return {"label": "%s %+.2f" % [EvoI18n.t(_lang, best_key), best_val], "color": best_col}


func _section_title(sec_id: String) -> String:
	match sec_id:
		"conflict":
			return EvoI18n.t(_lang, "filter.interaction.conflict")
		"diplomacy":
			return EvoI18n.t(_lang, "filter.interaction.diplomacy")
		"economy":
			return EvoUiStyle.tr_text(_lang, "Economía y Tributo", "Economy & Tribute")
		"ecology":
			return EvoUiStyle.tr_text(_lang, "Ecología y Migración", "Ecology & Migration")
	return sec_id


func _section_color(sec_id: String) -> Color:
	match sec_id:
		"conflict":
			return EvoUiStyle.STATUS_DANGER
		"diplomacy":
			return EvoUiStyle.STATUS_OK
		"economy":
			return EvoUiStyle.STATUS_WARN
	return EvoUiStyle.STATUS_INFO


func _on_tab_changed(tab_idx: int) -> void:
	_active_tab = tab_idx
	_sync_tab_visibility()
	if visible and _dirty_tabs[_active_tab]:
		_ensure_active_tab_built()


func _emit_focus_pair(from_hex: String, to_hex: String, event_type: String, reason: String) -> void:
	focus_pair_requested.emit(from_hex, to_hex, event_type, reason)
	close_modal()


func _emit_select_deme(deme_id: String, hex_id: String) -> void:
	select_deme_requested.emit(deme_id, hex_id)
	close_modal()
