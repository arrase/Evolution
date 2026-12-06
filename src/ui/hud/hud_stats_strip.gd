class_name EvoHudStatsStrip
extends HBoxContainer

signal diplomacy_requested()
signal chart_toggled(is_open: bool)

const SLOT_ORDER: Array[String] = ["A", "B", "C", "D"]
const METRIC_IDS: Array[String] = [
	"population",
	"food_ratio",
	"salubrity_avg",
	"rural_hexes",
	"diplomacy"
]
const DEFAULT_SLOT_COLORS: Dictionary = {
	"A": Color("#10B981"),
	"B": Color("#EF4444"),
	"C": Color("#F59E0B"),
	"D": Color("#A855F7")
}

var _lang: String = "es"
var _last_state: EvoTypes.WorldState = null
var _active_metric: String = "population"

var _slot_cards: Dictionary = {} # slot -> Dictionary of widgets
var _pulse_btn: Button
var _pacts_lbl: Label
var _conflicts_lbl: Label
var _vassals_lbl: Label
var _chart_toggle_btn: Button

var _chart_drawer: PanelContainer
var _metric_buttons: Dictionary = {} # metric_id -> Button
var _spark_chart: EvoUiWidgets.SparkChart
var _chart_close_btn: Button


func setup(lang: String = "es") -> void:
	_lang = lang
	if not _slot_cards.is_empty():
		set_language(lang)
		return
	alignment = BoxContainer.ALIGNMENT_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation", 6)

	_slot_cards["A"] = _build_slot_pill("A")
	_slot_cards["C"] = _build_slot_pill("C")
	_build_diplomacy_pulse()
	_build_chart_toggle()
	_slot_cards["D"] = _build_slot_pill("D")
	_slot_cards["B"] = _build_slot_pill("B")

	_build_chart_drawer()
	set_language(lang)


func get_chart_drawer() -> PanelContainer:
	return _chart_drawer


func set_language(lang: String) -> void:
	_lang = lang
	if _chart_toggle_btn != null:
		_chart_toggle_btn.tooltip_text = EvoUiStyle.tr_text(
			_lang,
			"Gráficas históricas de tendencias",
			"Historical trend charts"
		)
	for m_id in METRIC_IDS:
		if _metric_buttons.has(m_id):
			var btn := _metric_buttons[m_id] as Button
			btn.text = _metric_label(_lang, m_id)
			EvoUiStyle.style_button(btn, "active" if _active_metric == m_id else "ghost")
	if _last_state != null:
		refresh(_last_state, _lang)


func set_chart_open(open: bool) -> void:
	if _chart_drawer == null or _chart_drawer.visible == open:
		return
	_chart_drawer.visible = open
	EvoUiWidgets.set_icon_button_variant(_chart_toggle_btn, "active" if open else "ghost")
	if open and _last_state != null:
		_refresh_chart(_last_state)


func is_chart_open() -> bool:
	return _chart_drawer != null and _chart_drawer.visible


func get_visible_slot_count() -> int:
	var count := 0
	for sl in SLOT_ORDER:
		if _slot_cards.has(sl) and ((_slot_cards[sl] as Dictionary)["panel"] as Control).visible:
			count += 1
	return count


func refresh(state: EvoTypes.WorldState, lang: String) -> void:
	_last_state = state
	_lang = lang
	if state == null or _slot_cards.is_empty():
		return

	var stats := EvoTypes.compute_world_stats(state)
	var by_slot: Dictionary = stats["by_slot"]
	var active_slots := _resolve_active_slots(by_slot)
	var compact := active_slots.size() > 2
	add_theme_constant_override("separation", 4 if compact else 6)

	for sl in SLOT_ORDER:
		var w: Dictionary = _slot_cards[sl]
		var panel := w["panel"] as PanelContainer
		var show_sl := by_slot.has(sl) or (not compact and (sl == "A" or sl == "B"))
		panel.visible = show_sl
		if not show_sl:
			continue
		var sd: Dictionary = by_slot[sl] if by_slot.has(sl) else (stats["a"] if sl == "A" else stats["b"])
		var meta := _resolve_slot_meta(state, lang, sl, sd, compact)
		var col: Color = meta["color"]
		var style_key := "%s:%d" % [col.to_html(), 1 if compact else 0]
		if str(panel.get_meta("_accent_hex", "")) != style_key:
			panel.set_meta("_accent_hex", style_key)
			panel.add_theme_stylebox_override(
				"panel",
				EvoUiStyle.make_card_panel(6 if compact else 8, 2 if compact else 3, EvoUiStyle.RADIUS_MD, col)
			)
		(w["hbox"] as HBoxContainer).add_theme_constant_override("separation", 4 if compact else 5)

		(w["swatch"] as ColorRect).color = col
		(w["name_lbl"] as Label).text = str(meta["short_name"])

		var pop := int(sd["population"])
		var delta := int(sd["pop_delta"])
		var villages := int(sd["villages"])
		var food_pct := int(round(float(sd["food_ratio"]) * 100.0))
		var sal_pct := int(round(float(sd["salubrity_avg"]) * 100.0))
		var infected := int(sd["infected"])
		var starving := int(sd["starving"])
		var rural := int(sd["rural_hexes"])

		(w["pop_lbl"] as Label).text = str(pop)
		var delta_lbl := w["delta_lbl"] as Label
		if delta != 0:
			delta_lbl.visible = true
			delta_lbl.text = "%+d" % delta
			delta_lbl.add_theme_color_override(
				"font_color",
				EvoUiStyle.STATUS_OK if delta > 0 else EvoUiStyle.STATUS_DANGER
			)
		else:
			delta_lbl.visible = false

		var villages_lbl := w["villages_lbl"] as Label
		villages_lbl.visible = not compact
		villages_lbl.text = "· %d" % villages

		var status_dot := w["status_dot"] as ColorRect
		status_dot.visible = not compact
		if infected > 0:
			status_dot.color = EvoUiStyle.get_interaction_color("epidemic")
		elif starving > 0 or food_pct < 75:
			status_dot.color = EvoUiStyle.STATUS_DANGER
		elif food_pct < 98:
			status_dot.color = EvoUiStyle.STATUS_WARN
		else:
			status_dot.color = EvoUiStyle.STATUS_OK

		var tip_lines: Array[String] = [
			"%s (%s)" % [str(meta["full_name"]), sl],
			"%s: %d (%+d) · %s: %d" % [
				EvoI18n.t(lang, "diplomacy.col.population"),
				pop,
				delta,
				EvoI18n.t(lang, "diplomacy.col.settlements"),
				villages
			],
			"%s: %d%% · %s: %d%% · %s: %d" % [
				EvoI18n.t(lang, "diplomacy.col.food"),
				food_pct,
				EvoI18n.t(lang, "diplomacy.col.salubrity"),
				sal_pct,
				EvoI18n.t(lang, "diplomacy.col.rural"),
				rural
			]
		]
		if infected > 0:
			tip_lines.append("%s: %d" % [EvoI18n.t(lang, "badge.epidemic"), infected])
		panel.tooltip_text = "\n".join(tip_lines)

	var pacts := int(stats["pacts"])
	var conflicts := int(stats["wars"]) + int(stats["vendettas"])
	var vassals := _count_vassals(state)
	_pacts_lbl.text = str(pacts)
	_conflicts_lbl.text = str(conflicts)
	_vassals_lbl.text = str(vassals)
	_pulse_btn.tooltip_text = "%s\n%s: %d · %s: %d · %s: %d" % [
		EvoI18n.t(lang, "diplomacy.title"),
		EvoI18n.t(lang, "diplomacy.col.pacts"),
		pacts,
		EvoI18n.t(lang, "filter.interaction.conflict"),
		conflicts,
		EvoI18n.t(lang, "diplomacy.col.vassals"),
		vassals
	]

	if _chart_drawer != null and _chart_drawer.visible:
		_refresh_chart(state)


func _build_slot_pill(slot: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var default_col: Color = DEFAULT_SLOT_COLORS[slot]
	panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(8, 3, EvoUiStyle.RADIUS_MD, default_col))
	add_child(panel)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)

	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(7, 7)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = default_col
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sw)

	var name_lbl := Label.new()
	EvoUiStyle.style_label(name_lbl, "secondary")
	name_lbl.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
	name_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	name_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(name_lbl)

	var pop_lbl := Label.new()
	EvoUiStyle.style_label(pop_lbl, "mono")
	pop_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_SM)
	pop_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(pop_lbl)

	var delta_lbl := Label.new()
	delta_lbl.visible = false
	EvoUiStyle.style_label(delta_lbl, "mono")
	delta_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	delta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(delta_lbl)

	var villages_lbl := Label.new()
	EvoUiStyle.style_label(villages_lbl, "mono")
	villages_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	villages_lbl.add_theme_color_override("font_color", EvoUiStyle.TEXT_SECONDARY)
	villages_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(villages_lbl)

	var status_dot := ColorRect.new()
	status_dot.custom_minimum_size = Vector2(6, 6)
	status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_dot.color = EvoUiStyle.STATUS_OK
	status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(status_dot)

	return {
		"panel": panel,
		"hbox": hb,
		"swatch": sw,
		"name_lbl": name_lbl,
		"pop_lbl": pop_lbl,
		"delta_lbl": delta_lbl,
		"villages_lbl": villages_lbl,
		"status_dot": status_dot
	}


func _build_diplomacy_pulse() -> void:
	var wrap := PanelContainer.new()
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(wrap)

	_pulse_btn = Button.new()
	_pulse_btn.custom_minimum_size = Vector2(0, 28)
	EvoUiStyle.style_button(_pulse_btn, "secondary")
	_pulse_btn.pressed.connect(func() -> void: diplomacy_requested.emit())
	wrap.add_child(_pulse_btn)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 7)
	margin.add_theme_constant_override("margin_right", 7)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	wrap.add_child(margin)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hb)

	_pacts_lbl = _add_pulse_counter(hb, "diplomacy", EvoUiStyle.get_interaction_color("pact"))
	_conflicts_lbl = _add_pulse_counter(hb, "conflict", EvoUiStyle.get_interaction_color("war"))
	_vassals_lbl = _add_pulse_counter(hb, "crown", EvoUiStyle.get_interaction_color("vassal"))


func _add_pulse_counter(parent: HBoxContainer, glyph_name: String, col: Color) -> Label:
	var pair := HBoxContainer.new()
	pair.alignment = BoxContainer.ALIGNMENT_CENTER
	pair.add_theme_constant_override("separation", 2)
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pair)

	var glyph := EvoUiWidgets.VectorGlyph.new(glyph_name, col, 12.0)
	pair.add_child(glyph)

	var lbl := Label.new()
	lbl.text = "0"
	EvoUiStyle.style_label(lbl, "mono")
	lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	lbl.add_theme_color_override("font_color", col.lightened(0.28))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_child(lbl)
	return lbl


func _build_chart_toggle() -> void:
	_chart_toggle_btn = EvoUiWidgets.make_icon_button("chart", "", "ghost", 15.0, Vector2(26, 28))
	_chart_toggle_btn.pressed.connect(_on_chart_toggle_pressed)
	add_child(_chart_toggle_btn)


func _build_chart_drawer() -> void:
	_chart_drawer = PanelContainer.new()
	_chart_drawer.visible = false
	_chart_drawer.anchor_left = 0.5
	_chart_drawer.anchor_right = 0.5
	_chart_drawer.anchor_top = 0.0
	_chart_drawer.anchor_bottom = 0.0
	_chart_drawer.offset_left = -280
	_chart_drawer.offset_right = 280
	_chart_drawer.offset_top = 64
	_chart_drawer.offset_bottom = 274
	_chart_drawer.z_index = 30
	_chart_drawer.add_theme_stylebox_override("panel", EvoUiStyle.make_glass_panel(12, 10, EvoUiStyle.RADIUS_LG))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_chart_drawer.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	vb.add_child(top_row)

	for m_id in METRIC_IDS:
		var m_btn := Button.new()
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_btn.custom_minimum_size = Vector2(0, 26)
		EvoUiStyle.style_button(m_btn, "active" if m_id == _active_metric else "ghost")
		m_btn.pressed.connect(_on_metric_selected.bind(m_id))
		top_row.add_child(m_btn)
		_metric_buttons[m_id] = m_btn

	_chart_close_btn = Button.new()
	_chart_close_btn.text = "×"
	_chart_close_btn.custom_minimum_size = Vector2(26, 26)
	EvoUiStyle.style_button(_chart_close_btn, "ghost")
	_chart_close_btn.pressed.connect(func() -> void:
		set_chart_open(false)
		chart_toggled.emit(false)
	)
	top_row.add_child(_chart_close_btn)

	_spark_chart = EvoUiWidgets.SparkChart.new()
	_spark_chart.custom_minimum_size = Vector2(0, 152)
	vb.add_child(_spark_chart)


func _on_chart_toggle_pressed() -> void:
	var next_open := not is_chart_open()
	set_chart_open(next_open)
	chart_toggled.emit(next_open)


func _on_metric_selected(metric_id: String) -> void:
	_active_metric = metric_id
	for m_id in METRIC_IDS:
		EvoUiStyle.style_button(_metric_buttons[m_id] as Button, "active" if m_id == _active_metric else "ghost")
	if _last_state != null:
		_refresh_chart(_last_state)


func _refresh_chart(state: EvoTypes.WorldState) -> void:
	var current_stats := EvoTypes.compute_world_stats(state)
	var history: Array[Dictionary] = []
	if state.stats_history.is_empty():
		history.append(current_stats)
	else:
		history = state.stats_history
	var x_labels := PackedStringArray()
	for snap in history:
		x_labels.append("G%d" % int(snap["generation"]))

	var series: Array[Dictionary] = []
	if _active_metric == "diplomacy":
		var pacts_vals := PackedFloat32Array()
		var conflicts_vals := PackedFloat32Array()
		var unions_vals := PackedFloat32Array()
		for snap in history:
			pacts_vals.append(float(snap["pacts"]))
			conflicts_vals.append(float(int(snap["wars"]) + int(snap["vendettas"])))
			unions_vals.append(float(snap["unions"]))
		series.append({
			"name": EvoI18n.t(_lang, "diplomacy.col.pacts"),
			"color": EvoUiStyle.get_interaction_color("pact"),
			"values": pacts_vals
		})
		series.append({
			"name": EvoI18n.t(_lang, "filter.interaction.conflict"),
			"color": EvoUiStyle.get_interaction_color("war"),
			"values": conflicts_vals
		})
		series.append({
			"name": EvoUiStyle.tr_text(_lang, "Uniones", "Unions"),
			"color": EvoUiStyle.get_interaction_color("walled_union"),
			"values": unions_vals
		})
		_spark_chart.set_series(series, x_labels, "", 4.0)
		return

	var by_slot: Dictionary = current_stats["by_slot"]
	var active_slots := _resolve_active_slots(by_slot)
	var is_pct := _active_metric in ["food_ratio", "salubrity_avg"]
	var scale := 100.0 if is_pct else 1.0
	var suffix := "%" if is_pct else ""
	var ceiling := 100.0
	if _active_metric == "food_ratio":
		ceiling = 120.0
	elif _active_metric == "rural_hexes":
		ceiling = 6.0

	for sl in active_slots:
		var cur_sd: Dictionary = by_slot[sl] if by_slot.has(sl) else (current_stats["a"] if sl == "A" else current_stats["b"])
		var meta := _resolve_slot_meta(state, _lang, sl, cur_sd, false)
		var vals := PackedFloat32Array()
		for snap in history:
			var sd := _snap_slot_dict(snap, sl)
			vals.append(float(sd[_active_metric]) * scale if not sd.is_empty() else 0.0)
		series.append({
			"name": str(meta["short_name"]),
			"color": meta["color"] as Color,
			"values": vals
		})
	_spark_chart.set_series(series, x_labels, suffix, ceiling)


static func _resolve_active_slots(by_slot: Dictionary) -> Array[String]:
	var active: Array[String] = []
	for sl in SLOT_ORDER:
		if by_slot.has(sl):
			active.append(sl)
	if active.is_empty():
		return ["A", "B"]
	return active


static func _snap_slot_dict(snap: Dictionary, slot: String) -> Dictionary:
	if snap.has("by_slot"):
		var bs: Dictionary = snap["by_slot"]
		if bs.has(slot):
			return bs[slot] as Dictionary
	if slot == "A" and snap.has("a"):
		return snap["a"] as Dictionary
	if slot == "B" and snap.has("b"):
		return snap["b"] as Dictionary
	return {}


static func _count_vassals(state: EvoTypes.WorldState) -> int:
	var count := 0
	for rel_val in state.relations.values():
		var rel: EvoTypes.Relation = rel_val
		if rel.vassal_turns > 0 and rel.vassal_of != "":
			count += 1
	return count


static func _resolve_slot_meta(
	state: EvoTypes.WorldState,
	lang: String,
	slot: String,
	side_dict: Dictionary,
	compact: bool
) -> Dictionary:
	var sid := str(side_dict["strategy_id"]) if side_dict.has("strategy_id") else ""
	if sid == "":
		sid = state.strategy_a_id if slot == "A" else (state.strategy_b_id if slot == "B" else "")
	var col: Color = DEFAULT_SLOT_COLORS[slot]
	var full_name := slot
	if state.strategies_catalog.has(sid):
		var sdef: EvoTypes.StrategyDef = state.strategies_catalog[sid]
		col = Color.from_string(sdef.color, col)
		full_name = EvoI18n.strategy_name(lang, sdef)
	return {
		"color": col,
		"full_name": full_name,
		"short_name": _short_strategy_name(sid, full_name, compact, lang)
	}


static func _short_strategy_name(strategy_id: String, full_name: String, compact: bool, lang: String = "es") -> String:
	if compact:
		match strategy_id:
			"strat-cooperation":
				return EvoUiStyle.tr_text(lang, "Alian", "Coop")
			"strat-expansion":
				return EvoUiStyle.tr_text(lang, "Expan", "Exp")
			"strat-trade":
				return EvoUiStyle.tr_text(lang, "Merc", "Trade")
			"strat-war":
				return EvoUiStyle.tr_text(lang, "Horda", "War")
			"strat-innovation":
				return EvoUiStyle.tr_text(lang, "Tecno", "Tech")
		var w := full_name.split(" ")[0]
		return w.substr(0, 5) if w.length() > 5 else w
	var first_word := full_name.split(" ")[0]
	return first_word.substr(0, 12) if first_word.length() > 12 else first_word


static func _metric_label(lang: String, metric_id: String) -> String:
	match metric_id:
		"population":
			return EvoI18n.t(lang, "diplomacy.col.population")
		"food_ratio":
			return EvoI18n.t(lang, "diplomacy.col.food") + " %"
		"salubrity_avg":
			return EvoI18n.t(lang, "diplomacy.col.salubrity") + " %"
		"rural_hexes":
			return EvoUiStyle.tr_text(lang, "Territorio", "Territory")
		"diplomacy":
			return EvoI18n.t(lang, "diplomacy.btn")
	return metric_id
