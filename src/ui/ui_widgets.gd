class_name EvoUiWidgets
extends RefCounted

# ==============================================================================
# Obsidian Atlas — Reusable High-Craft Anti-Aliased UI Widgets
# ==============================================================================


class BipolarBar extends Control:
	var value: float = 0.0
	var title: String = ""
	var value_text: String = ""
	var positive_color: Color = EvoUiStyle.STATUS_OK
	var negative_color: Color = EvoUiStyle.STATUS_DANGER
	var show_header: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(72.0, 26.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func set_data(
		p_value: float,
		p_title: String = "",
		p_val_text: String = "",
		p_pos_col: Color = EvoUiStyle.STATUS_OK,
		p_neg_col: Color = EvoUiStyle.STATUS_DANGER,
		p_show_header: bool = true
	) -> void:
		var clamped := clampf(p_value, -1.0, 1.0)
		var resolved_val := p_val_text if p_val_text != "" else ("%+.2f" % clamped)
		if (
			is_equal_approx(value, clamped)
			and title == p_title
			and value_text == resolved_val
			and positive_color == p_pos_col
			and negative_color == p_neg_col
			and show_header == p_show_header
		):
			return
		value = clamped
		title = p_title
		value_text = resolved_val
		positive_color = p_pos_col
		negative_color = p_neg_col
		show_header = p_show_header
		custom_minimum_size.y = 26.0 if show_header else 10.0
		queue_redraw()

	func _draw() -> void:
		if size.x < 12.0 or size.y < 6.0:
			return
		var bar_y := 16.0 if show_header else maxf(1.0, (size.y - 7.0) * 0.5)
		var bar_h := 7.0

		if show_header:
			var ui_font := EvoUiStyle.get_ui_font()
			var mono_font := EvoUiStyle.get_mono_font()
			if title != "":
				draw_string(
					ui_font,
					Vector2(0.0, 11.0),
					title,
					HORIZONTAL_ALIGNMENT_LEFT,
					maxf(1.0, size.x - 44.0),
					EvoUiStyle.FONT_SIZE_XS,
					EvoUiStyle.TEXT_SECONDARY
				)
			var val_col := positive_color if value > 0.04 else (negative_color if value < -0.04 else EvoUiStyle.TEXT_MUTED)
			draw_string(
				mono_font,
				Vector2(size.x - 46.0, 11.0),
				value_text,
				HORIZONTAL_ALIGNMENT_RIGHT,
				46.0,
				EvoUiStyle.FONT_SIZE_XS,
				val_col
			)

		var track := Rect2(0.0, bar_y, size.x, bar_h)
		draw_rect(track, EvoUiStyle.BG_INPUT, true)
		draw_rect(track, EvoUiStyle.BORDER_SUBTLE, false, 1.0, true)

		var mid_x := size.x * 0.5
		var half_w := maxf(1.0, mid_x - 2.0)
		var fill_w := absf(value) * half_w
		if fill_w >= 1.0:
			if value >= 0.0:
				draw_rect(Rect2(mid_x + 0.5, bar_y + 1.0, fill_w, bar_h - 2.0), positive_color, true)
			else:
				draw_rect(Rect2(mid_x - 0.5 - fill_w, bar_y + 1.0, fill_w, bar_h - 2.0), negative_color, true)

		draw_line(
			Vector2(mid_x, bar_y - 1.5),
			Vector2(mid_x, bar_y + bar_h + 1.5),
			EvoUiStyle.TEXT_SECONDARY,
			1.4,
			true
		)


class StatusPill extends PanelContainer:
	var _dot: ColorRect
	var _glyph: VectorGlyph
	var _label: Label
	var _last_sig: String = ""

	func _init() -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 5)
		add_child(hb)

		_dot = ColorRect.new()
		_dot.custom_minimum_size = Vector2(6, 6)
		_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_dot)

		_glyph = VectorGlyph.new()
		_glyph.visible = false
		_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_glyph)

		_label = Label.new()
		_label.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font())
		_label.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_label)

	func set_status(
		text: String,
		color: Color,
		glyph_name: String = "",
		show_dot: bool = true
	) -> void:
		var sig := "%s|%s|%s|%s" % [text, color.to_html(), glyph_name, str(show_dot)]
		if sig == _last_sig:
			return
		_last_sig = sig
		add_theme_stylebox_override("panel", EvoUiStyle.make_pill_style(color, 0.72, 8, 2))
		var light_fg := color.lightened(0.32)
		_label.text = text
		_label.add_theme_color_override("font_color", light_fg)
		if glyph_name != "":
			_dot.visible = false
			_glyph.visible = true
			_glyph.set_glyph(glyph_name, light_fg, 12.0)
		else:
			_glyph.visible = false
			_dot.visible = show_dot
			_dot.color = color


class KpiCard extends PanelContainer:
	var title_label: Label
	var value_label: Label
	var subtitle_label: Label
	var delta_pill: StatusPill
	var meter_bar: ProgressBar
	var _last_meter_col_hex: String = ""

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		add_child(vb)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 4)
		vb.add_child(top_row)

		title_label = Label.new()
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.clip_text = true
		title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		EvoUiStyle.style_label(title_label, "section")
		top_row.add_child(title_label)

		delta_pill = StatusPill.new()
		delta_pill.visible = false
		top_row.add_child(delta_pill)

		var val_row := HBoxContainer.new()
		val_row.add_theme_constant_override("separation", 6)
		vb.add_child(val_row)

		value_label = Label.new()
		value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value_label.clip_text = true
		value_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		EvoUiStyle.style_label(value_label, "kpi")
		val_row.add_child(value_label)

		subtitle_label = Label.new()
		subtitle_label.visible = false
		subtitle_label.size_flags_vertical = Control.SIZE_SHRINK_END
		EvoUiStyle.style_label(subtitle_label, "muted")
		val_row.add_child(subtitle_label)

		meter_bar = ProgressBar.new()
		meter_bar.visible = false
		meter_bar.min_value = 0.0
		meter_bar.max_value = 100.0
		meter_bar.show_percentage = false
		meter_bar.custom_minimum_size = Vector2(0.0, 5.0)
		vb.add_child(meter_bar)

	func set_kpi(
		p_title: String,
		p_value: String,
		p_delta: String = "",
		p_delta_color: Color = EvoUiStyle.TEXT_SECONDARY,
		p_meter_pct: float = -1.0,
		p_meter_color: Color = EvoUiStyle.ACCENT_BRASS,
		p_subtitle: String = ""
	) -> void:
		var up_title := p_title.to_upper()
		if title_label.text != up_title:
			title_label.text = up_title
		if value_label.text != p_value:
			value_label.text = p_value
		if p_delta != "":
			if not delta_pill.visible:
				delta_pill.visible = true
			delta_pill.set_status(p_delta, p_delta_color, "", false)
		elif delta_pill.visible:
			delta_pill.visible = false
		if p_subtitle != "":
			if not subtitle_label.visible:
				subtitle_label.visible = true
			if subtitle_label.text != p_subtitle:
				subtitle_label.text = p_subtitle
		elif subtitle_label.visible:
			subtitle_label.visible = false
		if p_meter_pct >= 0.0:
			if not meter_bar.visible:
				meter_bar.visible = true
			var clamped_pct := clampf(p_meter_pct, 0.0, 100.0)
			if not is_equal_approx(meter_bar.value, clamped_pct):
				meter_bar.value = clamped_pct
			var col_hex := p_meter_color.to_html()
			if _last_meter_col_hex != col_hex:
				_last_meter_col_hex = col_hex
				EvoUiStyle.style_progress_bar(meter_bar, p_meter_color)
		elif meter_bar.visible:
			meter_bar.visible = false


class VectorGlyph extends Control:
	var glyph_name: String = "play"
	var glyph_color: Color = EvoUiStyle.TEXT_PRIMARY
	var glyph_size: float = 16.0

	func _init(p_name: String = "play", p_color: Color = EvoUiStyle.TEXT_PRIMARY, p_size: float = 16.0) -> void:
		glyph_name = p_name
		glyph_color = p_color
		glyph_size = p_size
		custom_minimum_size = Vector2(p_size, p_size)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_glyph(p_name: String, p_color: Color = EvoUiStyle.TEXT_PRIMARY, p_size: float = 16.0) -> void:
		if glyph_name == p_name and glyph_color == p_color and is_equal_approx(glyph_size, p_size):
			return
		glyph_name = p_name
		glyph_color = p_color
		glyph_size = p_size
		custom_minimum_size = Vector2(p_size, p_size)
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 6.0:
			return
		var c := size * 0.5
		var r := s * 0.40
		var w := clampf(s * 0.10, 1.3, 2.2)
		var col := glyph_color

		match glyph_name:
			"play":
				var tri := PackedVector2Array([
					c + Vector2(-r * 0.65, -r * 0.85),
					c + Vector2(r * 0.90, 0.0),
					c + Vector2(-r * 0.65, r * 0.85)
				])
				draw_colored_polygon(tri, col)
			"pause":
				var bw := maxf(2.2, r * 0.44)
				draw_rect(Rect2(c.x - r * 0.72, c.y - r * 0.82, bw, r * 1.64), col, true)
				draw_rect(Rect2(c.x + r * 0.72 - bw, c.y - r * 0.82, bw, r * 1.64), col, true)
			"step":
				var tri := PackedVector2Array([
					c + Vector2(-r * 0.82, -r * 0.78),
					c + Vector2(r * 0.36, 0.0),
					c + Vector2(-r * 0.82, r * 0.78)
				])
				draw_colored_polygon(tri, col)
				var bw := maxf(2.0, r * 0.34)
				draw_rect(Rect2(c.x + r * 0.48, c.y - r * 0.78, bw, r * 1.56), col, true)
			"conflict":
				# Crossed blades with crossguards
				draw_line(c + Vector2(-r * 0.82, r * 0.82), c + Vector2(r * 0.82, -r * 0.82), col, w, true)
				draw_line(c + Vector2(r * 0.82, r * 0.82), c + Vector2(-r * 0.82, -r * 0.82), col, w, true)
				draw_line(c + Vector2(-r * 0.68, r * 0.24), c + Vector2(-r * 0.24, r * 0.68), col, w, true)
				draw_line(c + Vector2(r * 0.68, r * 0.24), c + Vector2(r * 0.24, r * 0.68), col, w, true)
			"diplomacy":
				# Interlocking twin rings
				draw_arc(c + Vector2(-r * 0.36, 0.0), r * 0.56, 0.0, TAU, 20, col, w, true)
				draw_arc(c + Vector2(r * 0.36, 0.0), r * 0.56, 0.0, TAU, 20, col, w, true)
			"economy":
				# Balanced scales
				draw_line(c + Vector2(0.0, -r * 0.82), c + Vector2(0.0, r * 0.82), col, w, true)
				draw_line(c + Vector2(-r * 0.76, -r * 0.42), c + Vector2(r * 0.76, -r * 0.42), col, w, true)
				draw_line(c + Vector2(-r * 0.42, r * 0.82), c + Vector2(r * 0.42, r * 0.82), col, w, true)
				draw_arc(c + Vector2(-r * 0.66, r * 0.05), r * 0.32, 0.0, PI, 10, col, w, true)
				draw_arc(c + Vector2(r * 0.66, r * 0.05), r * 0.32, 0.0, PI, 10, col, w, true)
				draw_line(c + Vector2(-r * 0.66, -r * 0.42), c + Vector2(-r * 0.94, r * 0.05), col, w * 0.75, true)
				draw_line(c + Vector2(r * 0.66, -r * 0.42), c + Vector2(r * 0.94, r * 0.05), col, w * 0.75, true)
			"ecology":
				# Stylized leaf + central vein
				var leaf := PackedVector2Array([
					c + Vector2(-r * 0.76, r * 0.72),
					c + Vector2(-r * 0.68, -r * 0.28),
					c + Vector2(r * 0.78, -r * 0.78),
					c + Vector2(r * 0.34, r * 0.62)
				])
				draw_polyline(PackedVector2Array([leaf[0], leaf[1], leaf[2], leaf[3], leaf[0]]), col, w, true)
				draw_line(c + Vector2(-r * 0.82, r * 0.80), c + Vector2(r * 0.42, -r * 0.42), col, w * 0.85, true)
			"crown":
				var pts := PackedVector2Array([
					c + Vector2(-r * 0.84, r * 0.58),
					c + Vector2(-r * 0.90, -r * 0.48),
					c + Vector2(-r * 0.32, r * 0.05),
					c + Vector2(0.0, -r * 0.76),
					c + Vector2(r * 0.32, r * 0.05),
					c + Vector2(r * 0.90, -r * 0.48),
					c + Vector2(r * 0.84, r * 0.58)
				])
				draw_colored_polygon(pts, col)
			"shield":
				var pts := PackedVector2Array([
					c + Vector2(0.0, -r * 0.90),
					c + Vector2(r * 0.78, -r * 0.56),
					c + Vector2(r * 0.68, r * 0.26),
					c + Vector2(0.0, r * 0.92),
					c + Vector2(-r * 0.68, r * 0.26),
					c + Vector2(-r * 0.78, -r * 0.56),
					c + Vector2(0.0, -r * 0.90)
				])
				draw_polyline(pts, col, w, true)
				draw_line(c + Vector2(0.0, -r * 0.60), c + Vector2(0.0, r * 0.60), col, w * 0.75, true)
			"eye":
				var upper := PackedVector2Array()
				var lower := PackedVector2Array()
				for i in range(9):
					var t := float(i) / 8.0
					var x := lerpf(-r * 0.95, r * 0.95, t)
					var arc_y := sin(t * PI) * r * 0.58
					upper.append(c + Vector2(x, -arc_y))
					lower.append(c + Vector2(x, arc_y))
				draw_polyline(upper, col, w, true)
				draw_polyline(lower, col, w, true)
				draw_circle(c, r * 0.28, col)
			"fit":
				var k := r * 0.84
				var arm := r * 0.44
				for sx in [-1.0, 1.0]:
					for sy in [-1.0, 1.0]:
						var corner := c + Vector2(k * sx, k * sy)
						draw_line(corner, corner + Vector2(-arm * sx, 0.0), col, w, true)
						draw_line(corner, corner + Vector2(0.0, -arm * sy), col, w, true)
				draw_circle(c, r * 0.18, col)
			"tools":
				# Hammer / terrain chisel crossed
				draw_line(c + Vector2(-r * 0.72, r * 0.72), c + Vector2(r * 0.52, -r * 0.52), col, w, true)
				draw_line(c + Vector2(r * 0.14, -r * 0.86), c + Vector2(r * 0.86, -r * 0.14), col, w * 1.4, true)
				draw_line(c + Vector2(-r * 0.72, -r * 0.42), c + Vector2(r * 0.62, r * 0.74), col, w * 0.9, true)
			"gear":
				draw_arc(c, r * 0.56, 0.0, TAU, 20, col, w, true)
				draw_arc(c, r * 0.22, 0.0, TAU, 14, col, w * 0.9, true)
				for i in range(8):
					var a := float(i) * TAU / 8.0
					var dir := Vector2(cos(a), sin(a))
					draw_line(c + dir * (r * 0.56), c + dir * (r * 0.92), col, w * 1.1, true)
			"journal":
				var spine_top := c + Vector2(0.0, -r * 0.65)
				var spine_bot := c + Vector2(0.0, r * 0.75)
				draw_line(spine_top, spine_bot, col, w, true)
				draw_polyline(PackedVector2Array([
					spine_top,
					c + Vector2(-r * 0.85, -r * 0.78),
					c + Vector2(-r * 0.85, r * 0.56),
					spine_bot,
					c + Vector2(r * 0.85, r * 0.56),
					c + Vector2(r * 0.85, -r * 0.78),
					spine_top
				]), col, w, true)
			"tree":
				var root_p := c + Vector2(-r * 0.74, 0.0)
				var mid_p := c + Vector2(-r * 0.05, 0.0)
				var top_p := c + Vector2(r * 0.72, -r * 0.58)
				var bot_p := c + Vector2(r * 0.72, r * 0.58)
				draw_line(root_p, mid_p, col, w, true)
				draw_line(mid_p, top_p, col, w, true)
				draw_line(mid_p, bot_p, col, w, true)
				draw_circle(root_p, r * 0.22, col)
				draw_circle(top_p, r * 0.22, col)
				draw_circle(bot_p, r * 0.22, col)
			"forge":
				# Alchemical crucible / flask
				var flask := PackedVector2Array([
					c + Vector2(-r * 0.28, -r * 0.84),
					c + Vector2(r * 0.28, -r * 0.84),
					c + Vector2(r * 0.24, -r * 0.22),
					c + Vector2(r * 0.80, r * 0.76),
					c + Vector2(-r * 0.80, r * 0.76),
					c + Vector2(-r * 0.24, -r * 0.22),
					c + Vector2(-r * 0.28, -r * 0.84)
				])
				draw_polyline(flask, col, w, true)
				draw_line(c + Vector2(-r * 0.45, r * 0.30), c + Vector2(r * 0.45, r * 0.30), col, w * 0.85, true)
			"chart":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.82, -r * 0.80),
					c + Vector2(-r * 0.82, r * 0.78),
					c + Vector2(r * 0.86, r * 0.78)
				]), col, w * 0.9, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.62, r * 0.42),
					c + Vector2(-r * 0.14, -r * 0.08),
					c + Vector2(r * 0.24, r * 0.16),
					c + Vector2(r * 0.78, -r * 0.56)
				]), col, w, true)
			"collapse":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.34, -r * 0.64),
					c + Vector2(r * 0.42, 0.0),
					c + Vector2(-r * 0.34, r * 0.64)
				]), col, w, true)
			"expand":
				draw_polyline(PackedVector2Array([
					c + Vector2(r * 0.34, -r * 0.64),
					c + Vector2(-r * 0.42, 0.0),
					c + Vector2(r * 0.34, r * 0.64)
				]), col, w, true)
			"camera":
				var body := Rect2(c.x - r * 0.86, c.y - r * 0.52, r * 1.24, r * 1.04)
				draw_rect(body, col, false, w, true)
				var lens := PackedVector2Array([
					c + Vector2(r * 0.42, -r * 0.18),
					c + Vector2(r * 0.90, -r * 0.48),
					c + Vector2(r * 0.90, r * 0.48),
					c + Vector2(r * 0.42, r * 0.18)
				])
				draw_colored_polygon(lens, col)
			"weather_sun":
				draw_circle(c, r * 0.40, col)
				for i in range(8):
					var a := float(i) * TAU / 8.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c + d * (r * 0.60), c + d * (r * 0.94), col, w * 0.9, true)
			"weather_rain":
				draw_arc(c + Vector2(-r * 0.22, -r * 0.18), r * 0.42, PI, TAU, 12, col, w, true)
				draw_arc(c + Vector2(r * 0.28, -r * 0.12), r * 0.32, PI, TAU, 10, col, w, true)
				draw_line(c + Vector2(-r * 0.64, -r * 0.16), c + Vector2(r * 0.60, -r * 0.16), col, w, true)
				for rx in [-0.42, 0.0, 0.42]:
					draw_line(c + Vector2(r * rx, r * 0.18), c + Vector2(r * (rx - 0.16), r * 0.78), col, w * 0.9, true)
			"weather_frost":
				for i in range(3):
					var a := float(i) * PI / 3.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c - d * (r * 0.88), c + d * (r * 0.88), col, w * 0.9, true)
				draw_circle(c, r * 0.20, col)
			"weather_drought":
				draw_arc(c + Vector2(0.0, r * 0.08), r * 0.46, PI, TAU, 14, col, w, true)
				draw_line(c + Vector2(-r * 0.86, r * 0.12), c + Vector2(r * 0.86, r * 0.12), col, w, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.76, r * 0.56),
					c + Vector2(-r * 0.32, r * 0.38),
					c + Vector2(0.0, r * 0.66),
					c + Vector2(r * 0.38, r * 0.40),
					c + Vector2(r * 0.78, r * 0.58)
				]), col, w * 0.9, true)
			"chevron_down":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.64, -r * 0.30),
					c + Vector2(0.0, r * 0.42),
					c + Vector2(r * 0.64, -r * 0.30)
				]), col, w, true)
			"chevron_up":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.64, r * 0.30),
					c + Vector2(0.0, -r * 0.42),
					c + Vector2(r * 0.64, r * 0.30)
				]), col, w, true)
			"tool_inspect":
				# Magnifying glass
				var lens_c := c + Vector2(-r * 0.20, -r * 0.20)
				draw_arc(lens_c, r * 0.56, 0.0, TAU, 20, col, w, true)
				draw_arc(lens_c, r * 0.32, PI * 1.15, PI * 1.65, 8, col, w * 0.7, true)
				draw_line(lens_c + Vector2(r * 0.40, r * 0.40), c + Vector2(r * 0.86, r * 0.86), col, w * 1.25, true)
			"tool_tropical":
				# Lush multi-crown jungle canopy + trunk
				draw_line(c + Vector2(0.0, r * 0.18), c + Vector2(0.0, r * 0.86), col, w * 1.15, true)
				draw_line(c + Vector2(-r * 0.30, r * 0.86), c + Vector2(r * 0.30, r * 0.86), col, w * 0.85, true)
				draw_arc(c + Vector2(0.0, -r * 0.30), r * 0.44, PI * 0.95, TAU + 0.15, 16, col, w, true)
				draw_arc(c + Vector2(-r * 0.44, r * 0.02), r * 0.34, PI * 0.45, PI * 1.75, 12, col, w, true)
				draw_arc(c + Vector2(r * 0.44, r * 0.02), r * 0.34, -PI * 0.75, PI * 0.55, 12, col, w, true)
				draw_line(c + Vector2(-r * 0.48, r * 0.34), c + Vector2(r * 0.48, r * 0.34), col, w * 0.85, true)
			"tool_savanna":
				# Flat-top acacia tree
				draw_line(c + Vector2(0.0, r * 0.84), c + Vector2(0.0, -r * 0.08), col, w * 1.1, true)
				draw_line(c + Vector2(0.0, r * 0.12), c + Vector2(-r * 0.38, -r * 0.24), col, w * 0.85, true)
				draw_line(c + Vector2(0.0, r * 0.06), c + Vector2(r * 0.38, -r * 0.24), col, w * 0.85, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.86, -r * 0.24),
					c + Vector2(-r * 0.58, -r * 0.62),
					c + Vector2(r * 0.58, -r * 0.62),
					c + Vector2(r * 0.86, -r * 0.24),
					c + Vector2(-r * 0.86, -r * 0.24)
				]), col, w, true)
				draw_line(c + Vector2(-r * 0.42, r * 0.84), c + Vector2(r * 0.42, r * 0.84), col, w * 0.85, true)
			"tool_arid":
				# Saguaro cactus on desert ground
				draw_line(c + Vector2(0.0, -r * 0.78), c + Vector2(0.0, r * 0.82), col, w * 1.2, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.56, -r * 0.30),
					c + Vector2(-r * 0.56, r * 0.14),
					c + Vector2(0.0, r * 0.14)
				]), col, w, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(r * 0.56, -r * 0.46),
					c + Vector2(r * 0.56, -r * 0.04),
					c + Vector2(0.0, -r * 0.04)
				]), col, w, true)
				draw_line(c + Vector2(-r * 0.64, r * 0.82), c + Vector2(r * 0.64, r * 0.82), col, w * 0.85, true)
			"tool_tundra":
				# Layered conifer pine
				draw_polyline(PackedVector2Array([
					c + Vector2(0.0, -r * 0.86),
					c + Vector2(-r * 0.52, -r * 0.10),
					c + Vector2(r * 0.52, -r * 0.10),
					c + Vector2(0.0, -r * 0.86)
				]), col, w, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.26, -r * 0.10),
					c + Vector2(-r * 0.74, r * 0.52),
					c + Vector2(r * 0.74, r * 0.52),
					c + Vector2(r * 0.26, -r * 0.10)
				]), col, w, true)
				draw_line(c + Vector2(0.0, r * 0.52), c + Vector2(0.0, r * 0.88), col, w * 1.2, true)
			"tool_sealevel":
				# Double ocean waves + vertical level indicator
				for wy in [-0.14, 0.40]:
					var pts := PackedVector2Array()
					for i in range(9):
						var t := float(i) / 8.0
						var wx := lerpf(-r * 0.84, r * 0.84, t)
						var amp := sin(t * TAU) * r * 0.18
						pts.append(c + Vector2(wx, r * wy + amp))
					draw_polyline(pts, col, w, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.28, -r * 0.54),
					c + Vector2(0.0, -r * 0.84),
					c + Vector2(r * 0.28, -r * 0.54)
				]), col, w * 0.9, true)
			"tool_raise":
				# Mountain ridge + bold upward lift arrow
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.86, r * 0.78),
					c + Vector2(-r * 0.30, r * 0.08),
					c + Vector2(r * 0.06, r * 0.42),
					c + Vector2(r * 0.42, r * 0.16),
					c + Vector2(r * 0.86, r * 0.78)
				]), col, w, true)
				draw_line(c + Vector2(0.0, -r * 0.10), c + Vector2(0.0, -r * 0.82), col, w * 1.1, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.34, -r * 0.48),
					c + Vector2(0.0, -r * 0.84),
					c + Vector2(r * 0.34, -r * 0.48)
				]), col, w * 1.1, true)
			"tool_lower":
				# Valley basin + bold downward carve arrow
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.86, r * 0.16),
					c + Vector2(-r * 0.36, r * 0.78),
					c + Vector2(r * 0.36, r * 0.78),
					c + Vector2(r * 0.86, r * 0.16)
				]), col, w, true)
				draw_line(c + Vector2(0.0, -r * 0.82), c + Vector2(0.0, r * 0.24), col, w * 1.1, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.34, -r * 0.10),
					c + Vector2(0.0, r * 0.28),
					c + Vector2(r * 0.34, -r * 0.10)
				]), col, w * 1.1, true)
			"tool_enrich":
				# Sprout + fertile '+' badge
				draw_line(c + Vector2(-r * 0.16, r * 0.84), c + Vector2(-r * 0.16, -r * 0.18), col, w, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.16, r * 0.22),
					c + Vector2(-r * 0.72, -r * 0.04),
					c + Vector2(-r * 0.56, -r * 0.48),
					c + Vector2(-r * 0.16, -r * 0.16)
				]), col, w * 0.95, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.16, r * 0.02),
					c + Vector2(r * 0.26, -r * 0.26),
					c + Vector2(r * 0.14, -r * 0.62),
					c + Vector2(-r * 0.16, -r * 0.22)
				]), col, w * 0.95, true)
				var pc := c + Vector2(r * 0.56, r * 0.48)
				draw_line(pc + Vector2(-r * 0.26, 0.0), pc + Vector2(r * 0.26, 0.0), col, w * 1.1, true)
				draw_line(pc + Vector2(0.0, -r * 0.26), pc + Vector2(0.0, r * 0.26), col, w * 1.1, true)
			"tool_deplete":
				# Cracked barren earth + '-' badge
				draw_line(c + Vector2(-r * 0.84, r * 0.06), c + Vector2(r * 0.84, r * 0.06), col, w, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.38, r * 0.06),
					c + Vector2(-r * 0.12, r * 0.44),
					c + Vector2(-r * 0.32, r * 0.82)
				]), col, w * 0.95, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(r * 0.22, r * 0.06),
					c + Vector2(r * 0.04, r * 0.50),
					c + Vector2(r * 0.34, r * 0.82)
				]), col, w * 0.95, true)
				draw_line(c + Vector2(-r * 0.36, -r * 0.48), c + Vector2(r * 0.36, -r * 0.48), col, w * 1.25, true)
			_:
				draw_circle(c, r * 0.45, col)


class SparkChart extends Control:
	var series: Array[Dictionary] = [] # [{"name": String, "color": Color, "values": PackedFloat32Array}]
	var x_labels: PackedStringArray = PackedStringArray()
	var value_suffix: String = ""
	var min_ceiling: float = 10.0
	var _hover_idx: int = -1

	func _init() -> void:
		custom_minimum_size = Vector2(220.0, 128.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_exited.connect(_on_mouse_exited)

	func set_series(
		p_series: Array[Dictionary],
		p_x_labels: PackedStringArray = PackedStringArray(),
		p_value_suffix: String = "",
		p_min_ceiling: float = 10.0
	) -> void:
		series = p_series
		x_labels = p_x_labels
		value_suffix = p_value_suffix
		min_ceiling = maxf(1.0, p_min_ceiling)
		_hover_idx = -1
		queue_redraw()

	func _on_mouse_exited() -> void:
		if _hover_idx != -1:
			_hover_idx = -1
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseMotion) or series.is_empty():
			return
		var count := 0
		for s in series:
			count = maxi(count, (s["values"] as PackedFloat32Array).size())
		if count <= 0:
			return
		var plot := _plot_rect()
		if not plot.has_point(event.position):
			if _hover_idx != -1:
				_hover_idx = -1
				queue_redraw()
			return
		var frac := clampf((event.position.x - plot.position.x) / maxf(1.0, plot.size.x), 0.0, 1.0)
		var idx := int(round(frac * float(maxi(0, count - 1)))) if count > 1 else 0
		if idx != _hover_idx:
			_hover_idx = idx
			queue_redraw()

	func _plot_rect() -> Rect2:
		return Rect2(44.0, 22.0, maxf(16.0, size.x - 58.0), maxf(16.0, size.y - 42.0))

	func _format_val(v: float) -> String:
		if value_suffix == "%":
			return "%d%%" % int(round(v))
		return "%d%s" % [int(round(v)), value_suffix]

	func _draw() -> void:
		if size.x < 32.0 or size.y < 32.0:
			return
		var bounds := Rect2(Vector2.ZERO, size)
		draw_rect(bounds, EvoUiStyle.BG_INPUT, true)
		draw_rect(bounds, EvoUiStyle.BORDER_SUBTLE, false, 1.0, true)

		var plot := _plot_rect()
		var mono_font := EvoUiStyle.get_mono_font()
		var ui_font := EvoUiStyle.get_ui_semibold_font()

		var max_val := min_ceiling
		var count := 0
		for s in series:
			var vals: PackedFloat32Array = s["values"]
			count = maxi(count, vals.size())
			for v in vals:
				max_val = maxf(max_val, v)

		# Horizontal grid lines & Y axis labels
		for i in range(3):
			var frac := float(i) / 2.0
			var gy := plot.position.y + plot.size.y * (1.0 - frac)
			draw_line(Vector2(plot.position.x, gy), Vector2(plot.end.x, gy), EvoUiStyle.BORDER_SUBTLE, 1.0, true)
			draw_string(
				mono_font,
				Vector2(4.0, gy + 4.0),
				_format_val(max_val * frac),
				HORIZONTAL_ALIGNMENT_LEFT,
				36.0,
				EvoUiStyle.FONT_SIZE_XS,
				EvoUiStyle.TEXT_MUTED
			)

		if count <= 0 or series.is_empty():
			return

		# Series legend header + area fills + lines
		var legend_step := plot.size.x / float(maxi(1, series.size()))
		for s_idx in range(series.size()):
			var s := series[s_idx]
			var vals: PackedFloat32Array = s["values"]
			if vals.is_empty():
				continue
			var col: Color = s["color"]
			var pts := PackedVector2Array()
			var has_nonzero := false
			for i in range(vals.size()):
				var xf := float(i) / float(maxi(1, count - 1)) if count > 1 else 0.5
				var px := plot.position.x + plot.size.x * xf
				var v := vals[i]
				if v > 0.0:
					has_nonzero = true
				var py := plot.position.y + plot.size.y * (1.0 - clampf(v / max_val, 0.0, 1.0))
				pts.append(Vector2(px, py))

			if pts.size() >= 2:
				if has_nonzero:
					var poly := PackedVector2Array()
					poly.append(Vector2(pts[0].x, plot.end.y))
					for pt in pts:
						poly.append(pt)
					poly.append(Vector2(pts[pts.size() - 1].x, plot.end.y))
					draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.13))
				draw_polyline(pts, col, 2.2, true)
			draw_circle(pts[pts.size() - 1], 3.4, col)

			var lx := plot.position.x + float(s_idx) * legend_step
			draw_circle(Vector2(lx + 4.0, 11.0), 3.5, col)
			var hdr := "%s: %s" % [str(s["name"]), _format_val(vals[vals.size() - 1])]
			draw_string(ui_font, Vector2(lx + 11.0, 15.0), hdr, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, legend_step - 14.0), EvoUiStyle.FONT_SIZE_XS, EvoUiStyle.TEXT_PRIMARY)

		# X axis boundary labels
		if not x_labels.is_empty():
			draw_string(mono_font, Vector2(plot.position.x, size.y - 5.0), x_labels[0], HORIZONTAL_ALIGNMENT_LEFT, 56.0, EvoUiStyle.FONT_SIZE_XS, EvoUiStyle.TEXT_MUTED)
			draw_string(mono_font, Vector2(plot.end.x - 56.0, size.y - 5.0), x_labels[x_labels.size() - 1], HORIZONTAL_ALIGNMENT_RIGHT, 56.0, EvoUiStyle.FONT_SIZE_XS, EvoUiStyle.TEXT_MUTED)

		# Interactive hover crosshair + readout card
		if _hover_idx >= 0 and _hover_idx < count:
			var hx_frac := float(_hover_idx) / float(maxi(1, count - 1)) if count > 1 else 0.5
			var hx := plot.position.x + plot.size.x * hx_frac
			draw_line(Vector2(hx, plot.position.y), Vector2(hx, plot.end.y), Color(EvoUiStyle.ACCENT_BRASS, 0.75), 1.2, true)
			var rows: Array[Dictionary] = []
			for s in series:
				var vals: PackedFloat32Array = s["values"]
				if _hover_idx < vals.size():
					var v := vals[_hover_idx]
					var py := plot.position.y + plot.size.y * (1.0 - clampf(v / max_val, 0.0, 1.0))
					var col: Color = s["color"]
					draw_circle(Vector2(hx, py), 4.6, EvoUiStyle.BG_MODAL_SHELL)
					draw_circle(Vector2(hx, py), 3.4, col)
					rows.append({"text": "%s %s" % [str(s["name"]), _format_val(v)], "color": col})
			var box_w := 124.0
			var box_h := 18.0 + float(rows.size()) * 14.0
			var bx := hx + 8.0 if hx + box_w + 10.0 <= plot.end.x else hx - box_w - 8.0
			var by := plot.position.y + 4.0
			var box := Rect2(bx, by, box_w, box_h)
			draw_rect(box, EvoUiStyle.BG_ELEVATED, true)
			draw_rect(box, Color(EvoUiStyle.ACCENT_BRASS, 0.65), false, 1.0, true)
			var hdr_x := x_labels[_hover_idx] if _hover_idx < x_labels.size() else ("#%d" % _hover_idx)
			draw_string(mono_font, Vector2(bx + 7.0, by + 13.0), hdr_x, HORIZONTAL_ALIGNMENT_LEFT, box_w - 14.0, EvoUiStyle.FONT_SIZE_XS, EvoUiStyle.ACCENT_GOLD_BRIGHT)
			for r_i in range(rows.size()):
				var ry := by + 27.0 + float(r_i) * 14.0
				draw_circle(Vector2(bx + 10.0, ry - 3.5), 2.8, rows[r_i]["color"] as Color)
				draw_string(mono_font, Vector2(bx + 17.0, ry), str(rows[r_i]["text"]), HORIZONTAL_ALIGNMENT_LEFT, box_w - 22.0, EvoUiStyle.FONT_SIZE_XS, EvoUiStyle.TEXT_PRIMARY)


class BipolarVectorChart extends Control:
	const AXIS_DEFS: Array[Dictionary] = [
		{"key": "metabolic_cost", "invert": true, "unipolar": false},
		{"key": "extraction_efficiency", "invert": false, "unipolar": false},
		{"key": "ecological_impact", "invert": true, "unipolar": false},
		{"key": "spatial_mobility", "invert": false, "unipolar": false},
		{"key": "social_cohesion", "invert": false, "unipolar": false},
		{"key": "transmission_threshold", "invert": false, "unipolar": true}
	]

	var vector: EvoTypes.BiophysicalVector = EvoTypes.BiophysicalVector.new()
	var lang: String = "es"

	func _init() -> void:
		custom_minimum_size = Vector2(260.0, 126.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func set_vector(p_vec: EvoTypes.BiophysicalVector, p_lang: String = "es") -> void:
		vector = p_vec.duplicate_vec()
		lang = p_lang
		queue_redraw()

	func _axis_value(key: String) -> float:
		match key:
			"metabolic_cost":
				return vector.metabolic_cost
			"extraction_efficiency":
				return vector.extraction_efficiency
			"ecological_impact":
				return vector.ecological_impact
			"spatial_mobility":
				return vector.spatial_mobility
			"social_cohesion":
				return vector.social_cohesion
			"transmission_threshold":
				return vector.transmission_threshold
		return 0.0

	func _draw() -> void:
		if size.x < 80.0 or size.y < 40.0:
			return
		var ui_font := EvoUiStyle.get_ui_font()
		var mono_font := EvoUiStyle.get_mono_font()
		var row_h := size.y / float(AXIS_DEFS.size())
		var label_w := minf(148.0, size.x * 0.44)
		var val_w := 44.0
		var bar_x := label_w + 8.0
		var bar_w := maxf(32.0, size.x - bar_x - val_w - 6.0)
		var bar_h := 7.0

		for i in range(AXIS_DEFS.size()):
			var def := AXIS_DEFS[i]
			var key := str(def["key"])
			var invert := bool(def["invert"])
			var unipolar := bool(def["unipolar"])
			var val := _axis_value(key)
			var y0 := float(i) * row_h
			var text_y := y0 + row_h * 0.5 + 4.0
			var by := y0 + (row_h - bar_h) * 0.5

			var axis_lbl := EvoI18n.t(lang, "axis." + key)
			draw_string(ui_font, Vector2(0.0, text_y), axis_lbl, HORIZONTAL_ALIGNMENT_LEFT, label_w, EvoUiStyle.FONT_SIZE_XS, EvoUiStyle.TEXT_SECONDARY)

			var track := Rect2(bar_x, by, bar_w, bar_h)
			draw_rect(track, EvoUiStyle.BG_INPUT, true)
			draw_rect(track, EvoUiStyle.BORDER_SUBTLE, false, 1.0, true)

			var fill_col := EvoUiStyle.STATUS_INFO
			if unipolar:
				var fw := clampf(val, 0.0, 1.0) * (bar_w - 2.0)
				if fw >= 1.0:
					draw_rect(Rect2(bar_x + 1.0, by + 1.0, fw, bar_h - 2.0), EvoUiStyle.STATUS_CULTURE, true)
				fill_col = EvoUiStyle.STATUS_CULTURE
			else:
				var clamped := clampf(val, -1.0, 1.0)
				var is_good := (clamped < 0.0) if invert else (clamped > 0.0)
				fill_col = EvoUiStyle.STATUS_OK if is_good else EvoUiStyle.STATUS_WARN
				if absf(clamped) >= 0.45 and not is_good:
					fill_col = EvoUiStyle.STATUS_DANGER
				var mid_x := bar_x + bar_w * 0.5
				var fw := absf(clamped) * maxf(1.0, bar_w * 0.5 - 2.0)
				if fw >= 1.0:
					if clamped >= 0.0:
						draw_rect(Rect2(mid_x + 0.5, by + 1.0, fw, bar_h - 2.0), fill_col, true)
					else:
						draw_rect(Rect2(mid_x - 0.5 - fw, by + 1.0, fw, bar_h - 2.0), fill_col, true)
				draw_line(Vector2(mid_x, by - 1.5), Vector2(mid_x, by + bar_h + 1.5), EvoUiStyle.TEXT_SECONDARY, 1.2, true)

			var val_str := ("%.2f" % val) if unipolar else ("%+.2f" % val)
			var val_col := EvoUiStyle.TEXT_MUTED if is_zero_approx(val) else fill_col
			draw_string(mono_font, Vector2(size.x - val_w, text_y), val_str, HORIZONTAL_ALIGNMENT_RIGHT, val_w, EvoUiStyle.FONT_SIZE_XS, val_col)


# ==============================================================================
# Concise Widget Factory Helpers
# ==============================================================================

static func make_section_header(text: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.text = text.to_upper()
	EvoUiStyle.style_label(lbl, "section")
	hb.add_child(lbl)
	var line := HSeparator.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(line)
	return hb


static func make_icon_button(
	glyph_name: String,
	tooltip: String = "",
	variant: String = "ghost",
	glyph_size: float = 15.0,
	min_size: Vector2 = Vector2(30, 28)
) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = min_size
	btn.tooltip_text = tooltip
	EvoUiStyle.style_button(btn, variant)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(center)
	var col := _glyph_color_for_variant(variant)
	var glyph := VectorGlyph.new(glyph_name, col, glyph_size)
	center.add_child(glyph)
	btn.set_meta("_evo_glyph", glyph)
	return btn


static func set_icon_button_variant(btn: Button, variant: String, glyph_name: String = "") -> void:
	EvoUiStyle.style_button(btn, variant)
	if btn.has_meta("_evo_glyph"):
		var glyph := btn.get_meta("_evo_glyph") as VectorGlyph
		var name_to_use := glyph_name if glyph_name != "" else glyph.glyph_name
		glyph.set_glyph(name_to_use, _glyph_color_for_variant(variant), glyph.glyph_size)


static func _glyph_color_for_variant(variant: String) -> Color:
	match variant:
		"primary":
			return EvoUiStyle.TEXT_ON_ACCENT
		"active":
			return EvoUiStyle.ACCENT_GOLD_BRIGHT
		"danger":
			return Color("#FCA5A5")
		"ghost":
			return EvoUiStyle.TEXT_SECONDARY
	return EvoUiStyle.TEXT_PRIMARY


static func build_modal_shell(
	owner: Control,
	glyph_name: String,
	min_size: Vector2,
	max_size: Vector2,
	on_close: Callable,
	root_separation: int = 10
) -> Dictionary:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = EvoUiStyle.BG_BACKDROP
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			on_close.call()
	)
	owner.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owner.add_child(center)

	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", EvoUiStyle.make_modal_panel(16))
	center.add_child(shell)
	fit_modal_shell(owner, shell, min_size, max_size)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", root_separation)
	shell.add_child(root_vbox)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header_hbox)

	header_hbox.add_child(VectorGlyph.new(glyph_name, EvoUiStyle.ACCENT_GOLD_BRIGHT, 20.0))

	var title_label := Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(title_label, "display")
	header_hbox.add_child(title_label)

	var header_extras := HBoxContainer.new()
	header_extras.add_theme_constant_override("separation", 8)
	header_hbox.add_child(header_extras)

	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.custom_minimum_size = Vector2(32, 30)
	EvoUiStyle.style_button(close_btn, "ghost")
	close_btn.pressed.connect(on_close)
	header_hbox.add_child(close_btn)

	return {
		"shell": shell,
		"root_vbox": root_vbox,
		"header_hbox": header_hbox,
		"header_extras": header_extras,
		"title_label": title_label,
		"close_btn": close_btn
	}


static func fit_modal_shell(owner: Control, shell: PanelContainer, min_size: Vector2, max_size: Vector2) -> void:
	var vp := owner.get_viewport_rect().size if owner.is_inside_tree() else Vector2(1600.0, 960.0)
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1600.0, 960.0)
	shell.custom_minimum_size = Vector2(
		clampf(vp.x - 48.0, min_size.x, max_size.x),
		clampf(vp.y - 48.0, min_size.y, max_size.y)
	)


static func make_chip_button(
	variant: String = "secondary",
	min_h: float = 30.0,
	pad_h: int = 7,
	pad_v: int = 4,
	separation: int = 4
) -> Dictionary:
	var wrap := PanelContainer.new()
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0.0, min_h)
	EvoUiStyle.style_button(btn, variant)
	wrap.add_child(btn)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", pad_h)
	margin.add_theme_constant_override("margin_right", pad_h)
	margin.add_theme_constant_override("margin_top", pad_v)
	margin.add_theme_constant_override("margin_bottom", pad_v)
	wrap.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", separation)
	margin.add_child(hbox)

	return {"wrap": wrap, "btn": btn, "hbox": hbox}


static func make_swatch(size_px: Vector2, col: Color) -> ColorRect:
	var sw := ColorRect.new()
	sw.custom_minimum_size = size_px
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = col
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sw


static func make_empty_label(msg: String, min_h: float = 96.0) -> Label:
	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(0.0, min_h)
	EvoUiStyle.style_label(lbl, "secondary")
	return lbl


static func make_kv_row(
	key_str: String = "",
	val_str: String = "",
	val_col: Color = EvoUiStyle.TEXT_PRIMARY,
	val_style: String = "mono"
) -> Dictionary:
	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 6)

	var k_lbl := Label.new()
	k_lbl.text = key_str
	EvoUiStyle.style_label(k_lbl, "secondary")
	hbox.add_child(k_lbl)

	var v_lbl := Label.new()
	v_lbl.text = val_str
	v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_lbl.clip_text = true
	v_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(v_lbl, val_style)
	if val_style == "mono":
		v_lbl.add_theme_color_override("font_color", val_col)
	hbox.add_child(v_lbl)
	return {"row": hbox, "key": k_lbl, "val": v_lbl}


static func set_children_mouse_ignore(root: Control) -> void:
	for child in root.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			set_children_mouse_ignore(child as Control)


static func style_tab_pill(btn: Button, is_active: bool, pad_h: int = 5, pad_v: int = 4) -> void:
	var bg := Color(EvoUiStyle.ACCENT_BRASS, 0.22) if is_active else Color(0.0, 0.0, 0.0, 0.0)
	var border := EvoUiStyle.ACCENT_BRASS if is_active else EvoUiStyle.BORDER_SUBTLE
	var norm := EvoUiStyle.make_button_style(bg, border, 1, pad_h, pad_v)
	var hov := EvoUiStyle.make_button_style(
		Color(EvoUiStyle.ACCENT_BRASS, 0.28) if is_active else EvoUiStyle.BG_ELEVATED,
		EvoUiStyle.ACCENT_GOLD_BRIGHT if is_active else EvoUiStyle.BORDER_STRONG,
		1, pad_h, pad_v
	)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", norm)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_font_override("font", EvoUiStyle.get_ui_semibold_font() if is_active else EvoUiStyle.get_ui_font())
	btn.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	btn.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT if is_active else EvoUiStyle.TEXT_SECONDARY)
	btn.add_theme_color_override("font_hover_color", EvoUiStyle.TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)


static func make_inspector_card(parent: Control, sep: int = 6, accent: Color = Color.TRANSPARENT) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(10, 8, EvoUiStyle.RADIUS_MD, accent))
	parent.add_child(card)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", sep)
	card.add_child(vb)
	return {"card": card, "vbox": vb}


static func make_kv_pill_row(parent: VBoxContainer) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)
	parent.add_child(hb)

	var kl := Label.new()
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(kl, "secondary")
	kl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	hb.add_child(kl)

	var pill := StatusPill.new()
	hb.add_child(pill)
	return {"row": hb, "key": kl, "pill": pill}


static func make_meter_bar(parent: VBoxContainer, bar_h: float = 7.0) -> Dictionary:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	parent.add_child(vb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)

	var l_lbl := Label.new()
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_lbl.clip_text = true
	l_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	EvoUiStyle.style_label(l_lbl, "secondary")
	l_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	hb.add_child(l_lbl)

	var r_lbl := Label.new()
	EvoUiStyle.style_label(r_lbl, "mono")
	r_lbl.add_theme_font_size_override("font_size", EvoUiStyle.FONT_SIZE_XS)
	hb.add_child(r_lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, bar_h)
	EvoUiStyle.style_progress_bar(bar, EvoUiStyle.ACCENT_BRASS)
	vb.add_child(bar)
	return {"box": vb, "label": l_lbl, "value": r_lbl, "bar": bar, "col_hex": EvoUiStyle.ACCENT_BRASS.to_html()}


static func update_meter_bar(w: Dictionary, label_s: String, val_s: String, pct: float, col: Color) -> void:
	var l_lbl := w["label"] as Label
	if l_lbl.text != label_s:
		l_lbl.text = label_s
	var r_lbl := w["value"] as Label
	if r_lbl.text != val_s:
		r_lbl.text = val_s
	var bar := w["bar"] as ProgressBar
	var clamped := clampf(pct, 0.0, 100.0)
	if not is_equal_approx(bar.value, clamped):
		bar.value = clamped
	var col_hex := col.to_html()
	if str(w["col_hex"]) != col_hex:
		w["col_hex"] = col_hex
		EvoUiStyle.style_progress_bar(bar, col)
