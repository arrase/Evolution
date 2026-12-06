class_name EvoHudStatsStrip
extends RefCounted

const METRIC_IDS: Array[String] = [
	"population",
	"food_ratio",
	"salubrity_avg",
	"rural_hexes"
]

const SLOT_ORDER: Array[String] = ["A", "B", "C", "D"]
const DEFAULT_SLOT_COLORS: Dictionary = {
	"A": Color("#10b981"),
	"B": Color("#ef4444"),
	"C": Color("#f59e0b"),
	"D": Color("#a855f7")
}


class StatsHistoryChart extends Control:
	var history: Array[Dictionary] = []
	var metric: String = "population"
	var slot_meta: Dictionary = {} # slot -> {"color": Color, "name": String, "icon": String}
	var lang: String = "es"

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 20.0 or r.size.y < 20.0:
			return
		draw_rect(r, Color("#fbf2de"), true)
		draw_rect(r, EvoUiStyle.COLOR_PARCHMENT_BORDER, false, 1.0)

		var pad_l := 38.0
		var pad_r := 12.0
		var pad_t := 20.0
		var pad_b := 18.0
		var plot_w := maxf(10.0, r.size.x - pad_l - pad_r)
		var plot_h := maxf(10.0, r.size.y - pad_t - pad_b)
		var plot_rect := Rect2(pad_l, pad_t, plot_w, plot_h)

		var font := EvoUiStyle.get_ui_font()
		var active_slots: Array[String] = []
		for sl in SLOT_ORDER:
			if slot_meta.has(sl):
				active_slots.append(sl)
		if active_slots.is_empty():
			active_slots = ["A", "B"]

		var max_val := _default_ceiling(metric)
		for snap in history:
			for sl in active_slots:
				var sd := _snap_slot_dict(snap, sl)
				if not sd.is_empty():
					max_val = maxf(max_val, float(sd[metric]))

		for i in range(3):
			var frac := float(i) / 2.0
			var gy := plot_rect.position.y + plot_rect.size.y * (1.0 - frac)
			draw_line(
				Vector2(plot_rect.position.x, gy),
				Vector2(plot_rect.end.x, gy),
				Color(0.45, 0.30, 0.18, 0.22),
				1.0
			)
			var axis_lbl := _format_metric_value(metric, max_val * frac)
			draw_string(font, Vector2(4.0, gy + 4.0), axis_lbl, HORIZONTAL_ALIGNMENT_LEFT, pad_l - 6.0, 9, EvoUiStyle.COLOR_SEPIA)

		if history.is_empty():
			return

		var count := history.size()
		var last_snap: Dictionary = history[count - 1]
		var slot_w := plot_w / float(maxi(1, active_slots.size()))

		for s_idx in range(active_slots.size()):
			var sl := active_slots[s_idx]
			var meta: Dictionary = slot_meta.get(sl, {"color": DEFAULT_SLOT_COLORS.get(sl, Color("#10b981")), "name": sl, "icon": ""})
			var col: Color = meta["color"]
			var pts := PackedVector2Array()
			for i in range(count):
				var x_frac := float(i) / float(maxi(1, count - 1)) if count > 1 else 0.5
				var px := plot_rect.position.x + plot_rect.size.x * x_frac
				var sd := _snap_slot_dict(history[i], sl)
				var val := float(sd[metric]) if not sd.is_empty() else 0.0
				var py := plot_rect.position.y + plot_rect.size.y * (1.0 - clampf(val / max_val, 0.0, 1.0))
				pts.append(Vector2(px, py))

			if count >= 2:
				draw_polyline(pts, col, 2.4, true)
			draw_circle(pts[count - 1], 3.5, col)

			var last_sd := _snap_slot_dict(last_snap, sl)
			var last_str := _format_metric_value(metric, float(last_sd[metric]) if not last_sd.is_empty() else 0.0)
			var hdr := "%s%s: %s" % [str(meta["icon"]), str(meta["name"]), last_str]
			draw_string(font, Vector2(pad_l + float(s_idx) * slot_w, 13.0), hdr, HORIZONTAL_ALIGNMENT_LEFT, slot_w - 4.0, 9, col.darkened(0.15))

		var gen_first := int(history[0]["generation"])
		var gen_last := int(last_snap["generation"])
		draw_string(font, Vector2(pad_l, r.size.y - 4.0), "G%d" % gen_first, HORIZONTAL_ALIGNMENT_LEFT, 48.0, 9, EvoUiStyle.COLOR_SEPIA)
		draw_string(font, Vector2(plot_rect.end.x - 48.0, r.size.y - 4.0), "G%d" % gen_last, HORIZONTAL_ALIGNMENT_RIGHT, 48.0, 9, EvoUiStyle.COLOR_SEPIA)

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

	static func _default_ceiling(m: String) -> float:
		match m:
			"food_ratio":
				return 1.2
			"salubrity_avg":
				return 1.0
			"rural_hexes":
				return 4.0
		return 100.0

	static func _format_metric_value(m: String, val: float) -> String:
		match m:
			"food_ratio", "salubrity_avg":
				return "%d%%" % int(round(val * 100.0))
			"rural_hexes", "population":
				return "%d" % int(round(val))
		return "%.1f" % val


static func _make_slot_box(parent: HBoxContainer, slot: String, align_right: bool) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.visible = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.alignment = BoxContainer.ALIGNMENT_END if align_right else BoxContainer.ALIGNMENT_BEGIN
	hb.add_theme_constant_override("separation", 3)
	parent.add_child(hb)

	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(9, 9)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = DEFAULT_SLOT_COLORS.get(slot, Color("#10b981"))

	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if align_right else HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_WOOD_DARK)

	if align_right:
		hb.add_child(lbl)
		hb.add_child(sw)
	else:
		hb.add_child(sw)
		hb.add_child(lbl)
	return {"box": hb, "swatch": sw, "label": lbl}


static func build_stats_strip(hud: Control) -> void:
	hud._stats_strip_panel = PanelContainer.new()
	hud._stats_strip_panel.anchor_left = 0.5
	hud._stats_strip_panel.anchor_right = 0.5
	hud._stats_strip_panel.anchor_top = 0.0
	hud._stats_strip_panel.anchor_bottom = 0.0
	hud._stats_strip_panel.offset_left = -265
	hud._stats_strip_panel.offset_right = 265
	hud._stats_strip_panel.offset_top = 8
	hud._stats_strip_panel.offset_bottom = 38
	hud._stats_strip_panel.z_index = 20
	var pill_box := StyleBoxFlat.new()
	pill_box.bg_color = Color(EvoUiStyle.COLOR_PARCHMENT, 0.92)
	pill_box.border_color = EvoUiStyle.COLOR_GOLD_BEVEL
	pill_box.set_border_width_all(2)
	pill_box.set_corner_radius_all(14)
	pill_box.shadow_color = Color(0.08, 0.04, 0.01, 0.28)
	pill_box.shadow_size = 3
	pill_box.shadow_offset = Vector2(0, 1)
	pill_box.content_margin_left = 10
	pill_box.content_margin_right = 10
	pill_box.content_margin_top = 3
	pill_box.content_margin_bottom = 3
	hud._stats_strip_panel.add_theme_stylebox_override("panel", pill_box)
	hud.add_child(hud._stats_strip_panel)

	var main_hbox := HBoxContainer.new()
	main_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	main_hbox.add_theme_constant_override("separation", 6)
	hud._stats_strip_panel.add_child(main_hbox)

	var slot_widgets: Dictionary = {}
	slot_widgets["A"] = _make_slot_box(main_hbox, "A", false)
	slot_widgets["C"] = _make_slot_box(main_hbox, "C", false)

	var center_hbox := HBoxContainer.new()
	center_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_hbox.add_theme_constant_override("separation", 4)
	main_hbox.add_child(center_hbox)

	var center_lbl := Label.new()
	center_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center_lbl.add_theme_font_size_override("font_size", 10)
	center_lbl.add_theme_color_override("font_color", EvoUiStyle.COLOR_SEPIA)
	center_hbox.add_child(center_lbl)

	hud._stats_chart_toggle_btn = Button.new()
	hud._stats_chart_toggle_btn.text = "📈"
	hud._stats_chart_toggle_btn.custom_minimum_size = Vector2(24, 20)
	hud._stats_chart_toggle_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._stats_chart_toggle_btn.add_theme_font_size_override("font_size", 10)
	hud._stats_chart_toggle_btn.pressed.connect(func() -> void:
		hud._stats_chart_panel.visible = not hud._stats_chart_panel.visible
		EvoUiStyle.apply_button_active(hud._stats_chart_toggle_btn, hud._stats_chart_panel.visible)
		refresh_stats_strip(hud)
	)
	center_hbox.add_child(hud._stats_chart_toggle_btn)

	slot_widgets["D"] = _make_slot_box(main_hbox, "D", true)
	slot_widgets["B"] = _make_slot_box(main_hbox, "B", true)

	# Collapsible History Chart Drawer right below the pill
	hud._stats_chart_panel = PanelContainer.new()
	hud._stats_chart_panel.visible = false
	hud._stats_chart_panel.anchor_left = 0.5
	hud._stats_chart_panel.anchor_right = 0.5
	hud._stats_chart_panel.anchor_top = 0.0
	hud._stats_chart_panel.anchor_bottom = 0.0
	hud._stats_chart_panel.offset_left = -245
	hud._stats_chart_panel.offset_right = 245
	hud._stats_chart_panel.offset_top = 42
	hud._stats_chart_panel.offset_bottom = 198
	hud._stats_chart_panel.z_index = 25
	hud._stats_chart_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_wood_frame_box(4))
	hud.add_child(hud._stats_chart_panel)

	var chart_inner := PanelContainer.new()
	chart_inner.add_theme_stylebox_override("panel", EvoUiStyle.make_parchment_panel(5, false))
	hud._stats_chart_panel.add_child(chart_inner)

	var chart_vbox := VBoxContainer.new()
	chart_vbox.add_theme_constant_override("separation", 3)
	chart_inner.add_child(chart_vbox)

	var pills_row := HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 3)
	chart_vbox.add_child(pills_row)

	var metric_buttons: Dictionary = {}
	for m_id in METRIC_IDS:
		var m_btn := Button.new()
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_btn.add_theme_font_size_override("font_size", 10)
		m_btn.pressed.connect(func() -> void:
			hud._stats_chart_metric = m_id
			refresh_stats_strip(hud)
		)
		pills_row.add_child(m_btn)
		metric_buttons[m_id] = m_btn

	var chart_ctrl := StatsHistoryChart.new()
	chart_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart_ctrl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart_ctrl.custom_minimum_size = Vector2(0, 106)
	chart_vbox.add_child(chart_ctrl)

	hud.set_meta("_stats_slot_widgets", slot_widgets)
	hud.set_meta("_stats_center_lbl", center_lbl)
	hud.set_meta("_stats_metric_btns", metric_buttons)
	hud.set_meta("_stats_chart_ctrl", chart_ctrl)


static func _resolve_slot_meta(state: EvoTypes.WorldState, lang: String, slot: String, side_dict: Dictionary) -> Dictionary:
	var sid := str(side_dict.get("strategy_id", ""))
	if sid == "":
		sid = state.strategy_a_id if slot == "A" else (state.strategy_b_id if slot == "B" else "")
	var col: Color = DEFAULT_SLOT_COLORS.get(slot, Color("#10b981"))
	var icon := "🛡️"
	var full_name := slot
	var short_name := slot
	if state.strategies_catalog.has(sid):
		var sdef: EvoTypes.StrategyDef = state.strategies_catalog[sid]
		col = Color.from_string(sdef.color, col)
		icon = sdef.icon
		full_name = EvoI18n.strategy_name(lang, sdef)
		short_name = full_name.split(" ")[0]
		if short_name.length() > 7:
			short_name = short_name.substr(0, 6) + "."
	return {"color": col, "icon": icon, "full_name": full_name, "name": short_name}


static func refresh_stats_strip(hud: Control) -> void:
	if hud._stats_strip_panel == null or hud._world_state == null:
		return
	var state: EvoTypes.WorldState = hud._world_state
	var lang: String = hud._lang
	var stats := EvoTypes.compute_world_stats(state)
	var by_slot: Dictionary = stats["by_slot"]
	var slot_widgets: Dictionary = hud.get_meta("_stats_slot_widgets")
	var center_lbl := hud.get_meta("_stats_center_lbl") as Label

	var active_slots: Array[String] = []
	for sl in SLOT_ORDER:
		if by_slot.has(sl):
			active_slots.append(sl)
	if active_slots.is_empty():
		active_slots = ["A", "B"]

	var is_multipolar := active_slots.size() > 2
	var half_w := 315.0 if is_multipolar else 265.0
	if not is_equal_approx(hud._stats_strip_panel.offset_right, half_w):
		hud._stats_strip_panel.offset_left = -half_w
		hud._stats_strip_panel.offset_right = half_w

	var chart_meta: Dictionary = {}
	for sl in SLOT_ORDER:
		var w: Dictionary = slot_widgets[sl]
		var hb := w["box"] as HBoxContainer
		var show_sl := by_slot.has(sl) or (not is_multipolar and (sl == "A" or sl == "B"))
		hb.visible = show_sl
		if not show_sl:
			continue
		var sd: Dictionary = by_slot[sl] if by_slot.has(sl) else (stats["a"] if sl == "A" else stats["b"])
		var meta := _resolve_slot_meta(state, lang, sl, sd)
		chart_meta[sl] = meta
		(w["swatch"] as ColorRect).color = meta["color"] as Color
		var lbl := w["label"] as Label
		var align_right := (sl == "B" or sl == "D")
		lbl.text = _format_pill_side(meta, sd, align_right, is_multipolar)
		lbl.tooltip_text = "%s %s\n%s" % [str(meta["icon"]), str(meta["full_name"]), _format_side_subline(sd)]

	center_lbl.text = "🤝%d ⚔%d" % [
		int(stats["pacts"]),
		int(stats["wars"]) + int(stats["vendettas"])
	]
	center_lbl.tooltip_text = "🤝 %d · 🩸 %d · ⚔ %d" % [
		int(stats["pacts"]),
		int(stats["vendettas"]),
		int(stats["wars"])
	]
	hud._stats_chart_toggle_btn.tooltip_text = EvoUiStyle.tr_text(
		lang,
		"Mostrar / ocultar gráficas históricas",
		"Show / hide history charts"
	)

	if hud._stats_chart_panel != null and hud._stats_chart_panel.visible:
		var metric_buttons: Dictionary = hud.get_meta("_stats_metric_btns")
		for m_id in METRIC_IDS:
			var btn := metric_buttons[m_id] as Button
			btn.text = _metric_label(lang, m_id)
			EvoUiStyle.apply_button_active(btn, hud._stats_chart_metric == m_id)
		var chart_ctrl := hud.get_meta("_stats_chart_ctrl") as StatsHistoryChart
		chart_ctrl.history = [stats] if state.stats_history.is_empty() else state.stats_history
		chart_ctrl.metric = hud._stats_chart_metric
		chart_ctrl.slot_meta = chart_meta
		chart_ctrl.lang = lang
		chart_ctrl.queue_redraw()


static func _format_pill_side(meta: Dictionary, side: Dictionary, reverse_order: bool, compact: bool) -> String:
	var icon := str(meta["icon"])
	var v_cnt := int(side["villages"])
	var pop := int(side["population"])
	var delta := int(side["pop_delta"])
	var delta_str := "(%+d)" % delta if delta != 0 else ""
	var inf := int(side["infected"])
	var inf_str := (" ☣%d" % inf) if inf > 0 else ""
	if compact:
		if reverse_order:
			return "🏘%d 👥%d%s%s %s" % [v_cnt, pop, delta_str, inf_str, icon]
		return "%s 👥%d%s 🏘%d%s" % [icon, pop, delta_str, v_cnt, inf_str]
	var food_pct := int(round(float(side["food_ratio"]) * 100.0))
	var tag := "%s %s" % [icon, str(meta["name"])]
	if reverse_order:
		return "🍖%d%% 👥%d%s 🏘%d%s · %s" % [food_pct, pop, delta_str, v_cnt, inf_str, tag]
	return "%s · 🏘%d 👥%d%s 🍖%d%%%s" % [tag, v_cnt, pop, delta_str, food_pct, inf_str]


static func _format_side_subline(side: Dictionary) -> String:
	var food_pct := int(round(float(side["food_ratio"]) * 100.0))
	var sal_pct := int(round(float(side["salubrity_avg"]) * 100.0))
	var rural := int(side["rural_hexes"])
	var inf := int(side["infected"])
	var base := "🍖%d%% · ✚%d%% · 🌾%d" % [food_pct, sal_pct, rural]
	if inf > 0:
		return base + (" · ☣%d" % inf)
	return base


static func _metric_label(lang: String, metric_id: String) -> String:
	match metric_id:
		"population":
			return EvoUiStyle.tr_text(lang, "👥 Población", "👥 Population")
		"food_ratio":
			return EvoUiStyle.tr_text(lang, "🍖 Alimento %", "🍖 Food %")
		"salubrity_avg":
			return EvoUiStyle.tr_text(lang, "✚ Salubridad %", "✚ Salubrity %")
		"rural_hexes":
			return EvoUiStyle.tr_text(lang, "🌾 Territorio", "🌾 Territory")
	return metric_id
