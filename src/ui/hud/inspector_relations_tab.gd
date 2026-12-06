class_name EvoInspectorRelationsTab
extends VBoxContainer

signal relation_hovered(from_hex: String, to_hex: String, event_type: String)
signal relation_unhovered()
signal relation_clicked(from_hex: String, to_hex: String, event_type: String, reason: String)

const ALERT_POOL_SIZE: int = 6
const INBOX_POOL_SIZE: int = 4
const NEIGHBOR_POOL_SIZE: int = 10
const NEIGHBOR_PILL_POOL_SIZE: int = 8
const MEMORY_POOL_SIZE: int = 8

var alerts_card: PanelContainer
var neighbor_cards: Array[Dictionary] = []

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
var _neighbors_overflow_lbl: Label
var _memory_hdr_lbl: Label
var _memory_empty_lbl: Label
var _memory_rows: Array[Dictionary] = []


func setup() -> void:
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	# 1. Pending Proposals, Siege & Casus Belli Alert Card
	var alerts_bundle := EvoUiWidgets.make_inspector_card(self, 6, EvoUiStyle.ACCENT_GOLD_BRIGHT)
	alerts_card = alerts_bundle["card"]
	alerts_card.visible = false
	var alerts_vb: VBoxContainer = alerts_bundle["vbox"]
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

		EvoUiWidgets.set_children_mouse_ignore(row_panel)
		var entry := {
			"panel": row_panel,
			"pill": pill,
			"label": lbl,
			"accent": Color.TRANSPARENT,
			"accent_hex": "",
			"compact": true,
			"from_hex": "",
			"to_hex": "",
			"event_type": "",
			"reason": ""
		}
		row_panel.mouse_entered.connect(_on_card_hovered.bind(entry))
		row_panel.mouse_exited.connect(_on_card_unhovered.bind(entry))
		row_panel.gui_input.connect(_on_card_gui_input.bind(entry))
		_alert_rows.append(entry)

	# 2. Diplomatic Comms Card (Inbox + Sent Envoy)
	var comms_bundle := EvoUiWidgets.make_inspector_card(self, 6, EvoUiStyle.STATUS_INFO)
	_comms_card = comms_bundle["card"]
	_comms_card.visible = false
	var comms_vb: VBoxContainer = comms_bundle["vbox"]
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

	# 3. Pooled Rich Neighbor Cards (10 pre-allocated + overflow indicator)
	_neighbors_hdr_lbl = _add_section_title(self)

	_neighbors_empty_lbl = Label.new()
	_neighbors_empty_lbl.visible = false
	_neighbors_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(_neighbors_empty_lbl, "secondary")
	add_child(_neighbors_empty_lbl)

	for _i in range(NEIGHBOR_POOL_SIZE):
		neighbor_cards.append(_create_neighbor_card())

	_neighbors_overflow_lbl = Label.new()
	_neighbors_overflow_lbl.visible = false
	_neighbors_overflow_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EvoUiStyle.style_label(_neighbors_overflow_lbl, "muted")
	add_child(_neighbors_overflow_lbl)

	# 4. Social Memory Timeline Card
	var mem_vb: VBoxContainer = EvoUiWidgets.make_inspector_card(self, 5)["vbox"]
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


func update_chrome(lang: String) -> void:
	_alerts_hdr_lbl.text = EvoI18n.t(lang, "ui.pending_proposals").to_upper()
	_comms_hdr_lbl.text = EvoI18n.t(lang, "ui.diplomatic_inbox").to_upper()
	_neighbors_hdr_lbl.text = EvoUiStyle.tr_text(lang, "VECINOS Y RELACIONES", "NEIGHBORS & BILATERAL TIES")
	_memory_hdr_lbl.text = EvoI18n.t(lang, "ui.social_memory").to_upper()


func refresh(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	_refresh_alerts(state, d, lang)
	_refresh_comms(state, d, lang)
	_refresh_neighbors(state, d, lang)
	_refresh_memory(d, lang)


func _refresh_alerts(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	var alerts := EvoHudInspectorFormatters.collect_pending_alerts(state, d, lang)
	alerts_card.visible = not alerts.is_empty()
	for i in range(ALERT_POOL_SIZE):
		var row := _alert_rows[i]
		var panel := row["panel"] as PanelContainer
		if i < alerts.size():
			var a := alerts[i]
			var col: Color = a["color"]
			var col_hex := col.to_html()
			panel.visible = true
			if str(row["accent_hex"]) != col_hex:
				row["accent_hex"] = col_hex
				panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(8, 5, EvoUiStyle.RADIUS_SM, col))
			(row["pill"] as EvoUiWidgets.StatusPill).set_status(str(a["pill"]), col, "", true)
			var txt := str(a["text"])
			if (row["label"] as Label).text != txt:
				(row["label"] as Label).text = txt
			row["accent"] = col
			row["from_hex"] = str(a["from_hex"])
			row["to_hex"] = str(a["to_hex"])
			row["event_type"] = str(a["event_type"])
			row["reason"] = txt
		else:
			panel.visible = false


func _refresh_comms(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	var has_inbox := not d.inbox.is_empty()
	var has_sent := d.last_envoy_sent.strip_edges() != ""
	_comms_card.visible = has_inbox or has_sent
	for i in range(INBOX_POOL_SIZE):
		var r := _inbox_rows[i]
		var box := r["box"] as VBoxContainer
		if i < d.inbox.size():
			var msg: Dictionary = d.inbox[i]
			box.visible = true
			var from_txt := str(msg["from_name"])
			var turn_txt := "T%d" % int(msg["turn"])
			var body_txt := "\"%s\"" % str(msg["text"])
			if (r["from"] as Label).text != from_txt:
				(r["from"] as Label).text = from_txt
			if (r["turn"] as Label).text != turn_txt:
				(r["turn"] as Label).text = turn_txt
			if (r["body"] as Label).text != body_txt:
				(r["body"] as Label).text = body_txt
		else:
			box.visible = false

	_sent_envoy_box.visible = has_sent
	if has_sent:
		var target_id := str(d.chosen_action["target"])
		var target_nm := EvoHudInspectorFormatters.clean_deme_name(state.demes[target_id]) if state.demes.has(target_id) else ""
		var pill_txt := EvoI18n.t(lang, "badge.envoy_sent")
		if target_nm != "":
			pill_txt += " → " + target_nm
		_sent_envoy_pill.set_status(pill_txt, EvoUiStyle.ACCENT_GOLD_BRIGHT, "", true)
		var envoy_txt := "\"%s\"" % d.last_envoy_sent.strip_edges()
		if _sent_envoy_lbl.text != envoy_txt:
			_sent_envoy_lbl.text = envoy_txt


func _refresh_neighbors(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> void:
	var rel_lines := EvoHudInspectorFormatters.build_deme_relations_lines(state, lang, d)
	var real_neighbors: Array[Dictionary] = []
	for item in rel_lines:
		if not bool(item["is_isolated"]):
			real_neighbors.append(item)

	_neighbors_empty_lbl.visible = real_neighbors.is_empty()
	if real_neighbors.is_empty():
		_neighbors_empty_lbl.text = EvoI18n.t(lang, "diplomacy.no_relations")

	var us_lbl := EvoI18n.t(lang, "diplomacy.us_to_them")
	var them_lbl := EvoI18n.t(lang, "diplomacy.them_to_us")

	for i in range(NEIGHBOR_POOL_SIZE):
		var card := neighbor_cards[i]
		var panel := card["panel"] as PanelContainer
		if i >= real_neighbors.size():
			panel.visible = false
			continue
		var item := real_neighbors[i]
		panel.visible = true

		var accent_col := EvoUiStyle.get_interaction_color(str(item["event_type"]))
		var accent_hex := accent_col.to_html()
		if str(card["accent_hex"]) != accent_hex:
			card["accent_hex"] = accent_hex
			panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD, accent_col))
		panel.tooltip_text = str(item["tooltip"])

		(card["swatch"] as ColorRect).color = item["color"] as Color
		var nm_txt := str(item["name"])
		if (card["name_lbl"] as Label).text != nm_txt:
			(card["name_lbl"] as Label).text = nm_txt
		var crd_txt := "(%s)" % str(item["hex_id"])
		if (card["coords_lbl"] as Label).text != crd_txt:
			(card["coords_lbl"] as Label).text = crd_txt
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
		var words_txt := "%s / %s" % [EvoHudInspectorFormatters.opinion_word(my_op, lang), EvoHudInspectorFormatters.opinion_word(their_op, lang)]
		if (card["op_words_lbl"] as Label).text != words_txt:
			(card["op_words_lbl"] as Label).text = words_txt

		_populate_neighbor_pills(card, d, item, lang)

		var my_g := float(item["my_grievance"])
		var my_f := float(item["my_favor"])
		var gf_lbl := card["gf_lbl"] as Label
		if my_g > 0.01 or my_f > 0.01:
			gf_lbl.visible = true
			var gf_txt := "%s %.0f%% · %s %.0f%%" % [
				EvoI18n.t(lang, "ui.grievance"), my_g * 100.0,
				EvoI18n.t(lang, "ui.favor"), my_f * 100.0
			]
			if gf_lbl.text != gf_txt:
				gf_lbl.text = gf_txt
		else:
			gf_lbl.visible = false

		var last_ev := str(item["last_event"])
		var last_ev_lbl := card["last_ev_lbl"] as Label
		var last_ev_text := EvoUiStyle.get_event_type_label(last_ev, lang) if last_ev != "" else ""
		last_ev_lbl.visible = last_ev_text != ""
		if last_ev_text != "" and last_ev_lbl.text != last_ev_text:
			last_ev_lbl.text = last_ev_text

		card["accent"] = accent_col
		card["from_hex"] = d.hex_id
		card["to_hex"] = str(item["hex_id"])
		card["event_type"] = str(item["event_type"])
		card["reason"] = last_ev_text

	var overflow_n := real_neighbors.size() - NEIGHBOR_POOL_SIZE
	_neighbors_overflow_lbl.visible = overflow_n > 0
	if overflow_n > 0:
		_neighbors_overflow_lbl.text = EvoUiStyle.tr_text(
			lang,
			"+%d contactos más (ver Diplomacia)" % overflow_n,
			"+%d more contacts (open Diplomacy)" % overflow_n
		)


func _populate_neighbor_pills(card: Dictionary, d: EvoTypes.Deme, item: Dictionary, lang: String) -> void:
	var pills_data: Array[Dictionary] = []
	if bool(item["is_besieging"]):
		pills_data.append({"text": "%s %dt" % [EvoI18n.t(lang, "badge.under_siege"), d.under_siege_turns], "color": EvoUiStyle.STATUS_DANGER})
	if int(item["pact_turns"]) > 0:
		pills_data.append({"text": "%s %dt" % [EvoI18n.t(lang, "badge.pact"), int(item["pact_turns"])], "color": EvoUiStyle.get_interaction_color("pact")})
	if int(item["feud_turns"]) > 0:
		pills_data.append({"text": "%s %dt" % [EvoI18n.t(lang, "badge.feud"), int(item["feud_turns"])], "color": EvoUiStyle.STATUS_DANGER})
	if str(item["vassal_of"]) != "" and int(item["vassal_turns"]) > 0:
		var v_txt := EvoI18n.t(lang, "badge.vassal") if str(item["vassal_of"]) == str(item["deme_id"]) else EvoI18n.t(lang, "badge.overlord")
		pills_data.append({"text": "%s %dt" % [v_txt, int(item["vassal_turns"])], "color": EvoUiStyle.get_interaction_color("vassal")})
	if int(item["truce_turns"]) > 0:
		pills_data.append({"text": "%s %dt" % [EvoI18n.t(lang, "badge.truce"), int(item["truce_turns"])], "color": EvoUiStyle.get_interaction_color("truce")})
	if int(item["trade_count"]) > 0:
		pills_data.append({"text": "%s ×%d" % [EvoI18n.t(lang, "badge.trades"), int(item["trade_count"])], "color": EvoUiStyle.STATUS_WARN})
	if int(item["casus_belli_turns"]) > 0:
		pills_data.append({"text": "%s %dt" % [EvoI18n.t(lang, "badge.casus_belli"), int(item["casus_belli_turns"])], "color": EvoUiStyle.get_interaction_color("betrayal")})
	if str(item["proposal_kind"]) != "":
		var p_kind := EvoHudInspectorFormatters.format_proposal_kind(str(item["proposal_kind"]), lang)
		pills_data.append({"text": "%s · %s" % [EvoI18n.t(lang, "badge.pending_offer"), p_kind], "color": EvoUiStyle.ACCENT_GOLD_BRIGHT})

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


func _refresh_memory(d: EvoTypes.Deme, lang: String) -> void:
	var mem_source: Array[String] = d.social_memory if not d.social_memory.is_empty() else d.memory
	_memory_empty_lbl.visible = mem_source.is_empty()
	if mem_source.is_empty():
		_memory_empty_lbl.text = EvoUiStyle.tr_text(lang, "Sin memoria social reciente.", "No recent social memory.")

	for i in range(MEMORY_POOL_SIZE):
		var mr := _memory_rows[i]
		var row := mr["row"] as HBoxContainer
		if i < mem_source.size():
			row.visible = true
			var line := mem_source[i]
			var colon := line.find(":")
			var tag_s := "•"
			var body_s := line
			if line.begins_with("T") and colon > 1 and colon <= 5:
				tag_s = line.substr(0, colon)
				body_s = line.substr(colon + 1).strip_edges()
			if (mr["tag"] as Label).text != tag_s:
				(mr["tag"] as Label).text = tag_s
			if (mr["text"] as Label).text != body_s:
				(mr["text"] as Label).text = body_s
		else:
			row.visible = false


func _create_neighbor_card() -> Dictionary:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD))
	add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vb.add_child(top)

	var swatch := EvoUiWidgets.make_swatch(Vector2(8, 16), EvoUiStyle.ACCENT_BRASS)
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

	var bars_row := HBoxContainer.new()
	bars_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_row.add_theme_constant_override("separation", 8)
	vb.add_child(bars_row)

	var bar_us := EvoUiWidgets.BipolarBar.new()
	var bar_them := EvoUiWidgets.BipolarBar.new()
	bars_row.add_child(bar_us)
	bars_row.add_child(bar_them)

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

	var gf_lbl := Label.new()
	gf_lbl.visible = false
	EvoUiStyle.style_label(gf_lbl, "mono")
	gf_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	gf_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	vb.add_child(gf_lbl)

	var last_ev_lbl := Label.new()
	last_ev_lbl.visible = false
	last_ev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EvoUiStyle.style_label(last_ev_lbl, "muted")
	vb.add_child(last_ev_lbl)

	EvoUiWidgets.set_children_mouse_ignore(panel)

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
		"accent_hex": "",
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


func _add_section_title(parent: VBoxContainer) -> Label:
	var lbl := Label.new()
	EvoUiStyle.style_label(lbl, "section")
	parent.add_child(lbl)
	return lbl


func _on_card_hovered(card: Dictionary) -> void:
	var panel := card["panel"] as PanelContainer
	var accent: Color = card["accent"]
	var is_compact := bool(card["compact"])
	var hov_col := EvoUiStyle.ACCENT_GOLD_BRIGHT if accent == Color.TRANSPARENT else accent.lightened(0.20)
	panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(8 if is_compact else 10, 5 if is_compact else 8, EvoUiStyle.RADIUS_SM if is_compact else EvoUiStyle.RADIUS_MD, hov_col))
	var to_h := str(card["to_hex"])
	if to_h != "":
		relation_hovered.emit(str(card["from_hex"]), to_h, str(card["event_type"]))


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
			var to_h := str(card["to_hex"])
			if to_h != "":
				relation_clicked.emit(str(card["from_hex"]), to_h, str(card["event_type"]), str(card["reason"]))
