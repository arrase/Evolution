class_name EvoTreeModal
extends Control

signal lineage_highlight_requested(lineage_id: String)
signal jump_to_hex_requested(hex_id: String, deme_id: String)

const ZOOM_PRESETS: Array[float] = [0.75, 1.0, 1.25]

var _world_state: EvoTypes.WorldState = null
var _lang: String = "es"
var _selected_lineage_id: String = ""

var _shell: PanelContainer
var _title_label: Label
var _zoom_buttons: Dictionary = {}
var _fit_btn: Button
var _zoom_readout_lbl: Label
var _close_btn: Button
var _canvas: TreeCanvas
var _detail_vbox: VBoxContainer
var _highlight_btn: Button
var _clear_highlight_btn: Button


class TreeCanvas extends Control:
	signal node_clicked(lineage_id: String)
	signal zoom_changed(new_zoom: float)

	const NODE_W: float = 296.0
	const NODE_H: float = 128.0
	const COL_GAP: float = 88.0
	const ROW_GAP: float = 30.0
	const PAD_X: float = 48.0
	const PAD_Y: float = 48.0
	const MIN_ZOOM: float = 0.45
	const MAX_ZOOM: float = 1.80
	const BG_CANVAS: Color = Color("#0A0F16")
	const DOT_COLOR: Color = Color("#1C2736")
	const CARD_FILL: Color = Color("#131B26")
	const CARD_FILL_SELECTED: Color = Color("#1B2636")

	var world_state: EvoTypes.WorldState = null
	var lang: String = "es"
	var selected_id: String = ""
	var zoom: float = 1.0
	var pan_offset: Vector2 = Vector2.ZERO
	var node_rects: Dictionary = {} # lineage_id -> Rect2 (graph space)
	var children_map: Dictionary = {} # parent_id -> Array[String]
	var living_counts: Dictionary = {} # lineage_id -> int
	var diff_traits_map: Dictionary = {} # lineage_id -> Array[String] (display names)

	var _is_panning: bool = false
	var _drag_start_pos: Vector2 = Vector2.ZERO
	var _drag_moved: bool = false
	var _pending_fit: bool = false
	var _card_style_cache: Dictionary = {}

	func _init() -> void:
		clip_contents = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and _pending_fit and size.x >= 200.0 and size.y >= 150.0:
			_pending_fit = false
			call_deferred("fit_to_view")

	func rebuild_layout(state: EvoTypes.WorldState, p_lang: String, p_selected_id: String) -> void:
		world_state = state
		lang = p_lang
		selected_id = p_selected_id
		node_rects.clear()
		children_map.clear()
		living_counts.clear()
		diff_traits_map.clear()

		if world_state == null or world_state.lineage_tree.is_empty():
			queue_redraw()
			return

		for d_key in world_state.demes.keys():
			var d: EvoTypes.Deme = world_state.demes[d_key]
			if d.population > 0:
				living_counts[d.lineage_id] = int(living_counts.get(d.lineage_id, 0)) + 1

		var roots: Array[String] = []
		for l_id in world_state.lineage_tree.keys():
			var node: EvoTypes.LineageNode = world_state.lineage_tree[l_id]
			diff_traits_map[l_id] = _compute_diff_trait_names(node)
			if node.parent_id == "" or not world_state.lineage_tree.has(node.parent_id):
				roots.append(l_id)
			else:
				if not children_map.has(node.parent_id):
					children_map[node.parent_id] = []
				children_map[node.parent_id].append(l_id)

		roots.sort_custom(_sort_lineage_ids)
		for p_id in children_map.keys():
			(children_map[p_id] as Array).sort_custom(_sort_lineage_ids)

		var leaf_counter: Array[int] = [0]
		var max_depth: Array[int] = [0]
		for r_id in roots:
			_place_subtree(r_id, 0, leaf_counter, max_depth)

		queue_redraw()

	func set_zoom_centered(target_zoom: float) -> void:
		zoom_around(target_zoom, size * 0.5)

	func zoom_around(target_zoom: float, pivot_screen: Vector2) -> void:
		var clamped := clampf(target_zoom, MIN_ZOOM, MAX_ZOOM)
		if is_equal_approx(clamped, zoom):
			return
		var world_at_pivot := (pivot_screen - pan_offset) / zoom
		zoom = clamped
		pan_offset = pivot_screen - world_at_pivot * zoom
		zoom_changed.emit(zoom)
		queue_redraw()

	func fit_to_view() -> void:
		if node_rects.is_empty():
			zoom = 1.0
			pan_offset = Vector2.ZERO
			zoom_changed.emit(zoom)
			queue_redraw()
			return
		if size.x < 200.0 or size.y < 150.0:
			_pending_fit = true
			return
		_pending_fit = false
		var bounds := _content_bounds()
		var padded_w := bounds.size.x + PAD_X * 2.0
		var padded_h := bounds.size.y + PAD_Y * 2.0
		zoom = clampf(minf(size.x / maxf(1.0, padded_w), size.y / maxf(1.0, padded_h)), MIN_ZOOM, 1.25)
		var center_world := bounds.position + bounds.size * 0.5
		pan_offset = size * 0.5 - center_world * zoom
		zoom_changed.emit(zoom)
		queue_redraw()

	func _content_bounds() -> Rect2:
		var first := true
		var bounds := Rect2()
		for rect_v in node_rects.values():
			var r: Rect2 = rect_v
			if first:
				bounds = r
				first = false
			else:
				bounds = bounds.merge(r)
		return bounds

	func _sort_lineage_ids(a: String, b: String) -> bool:
		var na: EvoTypes.LineageNode = world_state.lineage_tree[a]
		var nb: EvoTypes.LineageNode = world_state.lineage_tree[b]
		if na.founded_generation != nb.founded_generation:
			return na.founded_generation < nb.founded_generation
		return a < b

	func _place_subtree(lineage_id: String, depth: int, leaf_counter: Array[int], max_depth: Array[int]) -> float:
		if depth > max_depth[0]:
			max_depth[0] = depth
		var x := PAD_X + float(depth) * (NODE_W + COL_GAP)
		var kids: Array = children_map[lineage_id] if children_map.has(lineage_id) else []
		if kids.is_empty():
			var row_idx := leaf_counter[0]
			leaf_counter[0] += 1
			var y := PAD_Y + float(row_idx) * (NODE_H + ROW_GAP)
			node_rects[lineage_id] = Rect2(Vector2(x, y), Vector2(NODE_W, NODE_H))
			return y

		var child_ys: Array[float] = []
		for k_id in kids:
			child_ys.append(_place_subtree(str(k_id), depth + 1, leaf_counter, max_depth))
		var mid_y := (child_ys[0] + child_ys[child_ys.size() - 1]) * 0.5
		node_rects[lineage_id] = Rect2(Vector2(x, mid_y), Vector2(NODE_W, NODE_H))
		return mid_y

	func _compute_diff_trait_names(node: EvoTypes.LineageNode) -> Array[String]:
		var result: Array[String] = []
		var diff_ids := EvoTreeModal.compute_new_trait_ids(world_state, node)
		for tid in diff_ids:
			if world_state.traits_catalog.has(tid):
				result.append(EvoI18n.trait_name(lang, world_state.traits_catalog[tid]))
			else:
				result.append(tid)
		return result

	func _w2s(p: Vector2) -> Vector2:
		return p * zoom + pan_offset

	func _s2w(p: Vector2) -> Vector2:
		return (p - pan_offset) / zoom

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				zoom_around(zoom * 1.12, mb.position)
				accept_event()
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				zoom_around(zoom / 1.12, mb.position)
				accept_event()
				return
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE:
				if mb.pressed:
					_is_panning = true
					_drag_start_pos = mb.position
					_drag_moved = false
					accept_event()
				else:
					var was_click := _is_panning and not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT
					_is_panning = false
					if was_click:
						var wpos := _s2w(mb.position)
						for l_id in node_rects.keys():
							if (node_rects[l_id] as Rect2).has_point(wpos):
								node_clicked.emit(str(l_id))
								break
					accept_event()
		elif event is InputEventMouseMotion and _is_panning:
			var mm := event as InputEventMouseMotion
			if mm.position.distance_to(_drag_start_pos) > 4.0:
				_drag_moved = true
			pan_offset += mm.relative
			queue_redraw()
			accept_event()

	func _get_card_box(is_sel: bool, border_col: Color, radius: int) -> StyleBoxFlat:
		var key := "%d:%s:%d" % [1 if is_sel else 0, border_col.to_html(), radius]
		if _card_style_cache.has(key):
			return _card_style_cache[key]
		var box := StyleBoxFlat.new()
		box.bg_color = CARD_FILL_SELECTED if is_sel else CARD_FILL
		box.border_color = border_col
		box.set_border_width_all(2 if is_sel else 1)
		box.set_corner_radius_all(radius)
		box.anti_aliasing = true
		box.anti_aliasing_size = 1.2
		box.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.34 if is_sel else 0.16)
		box.shadow_size = 12 if is_sel else 6
		box.shadow_offset = Vector2(0.0, 2.0)
		_card_style_cache[key] = box
		return box

	func _draw() -> void:
		# 1. Dark cartographic dot-grid backdrop
		draw_rect(Rect2(Vector2.ZERO, size), BG_CANVAS, true)
		var step := 24.0 * zoom
		while step < 14.0:
			step *= 2.0
		var ox := fposmod(pan_offset.x, step)
		var oy := fposmod(pan_offset.y, step)
		var dot_r := clampf(1.3 * zoom, 0.9, 2.0)
		var y := oy
		while y < size.y:
			var x := ox
			while x < size.x:
				draw_circle(Vector2(x, y), dot_r, DOT_COLOR)
				x += step
			y += step

		var ui_font := EvoUiStyle.get_ui_font()
		var semi_font := EvoUiStyle.get_ui_semibold_font()
		var mono_font := EvoUiStyle.get_mono_font()

		if world_state == null or node_rects.is_empty():
			var msg := EvoUiStyle.tr_text(lang, "Sin linajes registrados.", "No lineages recorded.")
			draw_string(ui_font, Vector2(40.0, 60.0), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, EvoUiStyle.TEXT_SECONDARY)
			return

		# 2. Divergence-coded Bezier branches
		for p_id in children_map.keys():
			if not node_rects.has(p_id):
				continue
			var p_rect: Rect2 = node_rects[p_id]
			var start_s := _w2s(Vector2(p_rect.end.x, p_rect.position.y + p_rect.size.y * 0.5))
			for k_id in children_map[p_id]:
				if not node_rects.has(k_id):
					continue
				var c_rect: Rect2 = node_rects[k_id]
				var finish_s := _w2s(Vector2(c_rect.position.x, c_rect.position.y + c_rect.size.y * 0.5))
				var c_node: EvoTypes.LineageNode = world_state.lineage_tree[k_id]
				_draw_branch_curve(start_s, finish_s, EvoTreeModal.divergence_color(c_node.divergence_reason))

		# 3. Rounded Obsidian lineage cards
		var title_sz := clampi(int(round(13.0 * zoom)), 8, 22)
		var sub_sz := clampi(int(round(11.0 * zoom)), 7, 18)
		var pill_sz := clampi(int(round(10.0 * zoom)), 7, 16)
		var corner_r := clampi(int(round(10.0 * zoom)), 4, 14)

		for l_id in node_rects.keys():
			var w_rect: Rect2 = node_rects[l_id]
			var s_pos := _w2s(w_rect.position)
			var s_size := w_rect.size * zoom
			var rect := Rect2(s_pos, s_size)
			if not Rect2(Vector2(-32.0, -32.0), size + Vector2(64.0, 64.0)).intersects(rect):
				continue

			var node: EvoTypes.LineageNode = world_state.lineage_tree[l_id]
			var is_sel: bool = (str(l_id) == selected_id)
			var lin_color := Color.from_string(node.color, Color("#E07A5F"))
			var div_color := EvoTreeModal.divergence_color(node.divergence_reason)
			var border_col := EvoUiStyle.ACCENT_GOLD_BRIGHT if is_sel else lin_color.lerp(EvoUiStyle.BORDER_STRONG, 0.25)

			var box := _get_card_box(is_sel, border_col, corner_r)
			box.draw(get_canvas_item(), rect)

			# Left lineage accent stripe
			var stripe_w := maxf(3.0, 4.5 * zoom)
			draw_rect(
				Rect2(rect.position + Vector2(2.0, 8.0 * zoom), Vector2(stripe_w, maxf(4.0, rect.size.y - 16.0 * zoom))),
				lin_color,
				true
			)

			# Emblem dot
			var emblem_c := rect.position + Vector2(20.0 * zoom, 22.0 * zoom)
			draw_circle(emblem_c, 6.5 * zoom, Color(lin_color, 0.28))
			draw_circle(emblem_c, 4.2 * zoom, lin_color)

			# Full lineage name (NO 20-char truncation — wraps cleanly up to 2 lines!)
			var gen_w := 44.0 * zoom
			var title_x := rect.position.x + 32.0 * zoom
			var title_max_w := maxf(24.0, rect.size.x - 42.0 * zoom - gen_w)
			draw_multiline_string(
				semi_font,
				Vector2(title_x, rect.position.y + 22.0 * zoom),
				node.name,
				HORIZONTAL_ALIGNMENT_LEFT,
				title_max_w,
				title_sz,
				2,
				EvoUiStyle.TEXT_PRIMARY
			)

			# Founded Generation badge top-right
			draw_string(
				mono_font,
				Vector2(rect.end.x - gen_w - 8.0 * zoom, rect.position.y + 22.0 * zoom),
				"G%d" % node.founded_generation,
				HORIZONTAL_ALIGNMENT_RIGHT,
				gen_w,
				sub_sz,
				EvoUiStyle.ACCENT_GOLD_BRIGHT
			)

			# Divergence reason + Living/Extinct status
			var reason_str := EvoUiStyle.get_divergence_reason_label(node.divergence_reason, lang)
			var row2_y := rect.position.y + 62.0 * zoom
			draw_string(
				semi_font,
				Vector2(rect.position.x + 14.0 * zoom, row2_y),
				reason_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				rect.size.x * 0.54,
				sub_sz,
				div_color.lightened(0.20)
			)

			var alive_cnt: int = int(living_counts.get(l_id, 0))
			var status_str := ""
			var status_col := EvoUiStyle.STATUS_OK
			if alive_cnt > 0:
				status_str = EvoUiStyle.tr_text(lang, "● %d vivas" % alive_cnt, "● %d alive" % alive_cnt)
			else:
				var ext_g := node.extinct_generation if node.extinct_generation >= 0 else world_state.generation
				status_str = EvoUiStyle.tr_text(lang, "✕ Ext. G%d" % ext_g, "✕ Ext. G%d" % ext_g)
				status_col = EvoUiStyle.STATUS_DANGER
			draw_string(
				mono_font,
				Vector2(rect.end.x - 108.0 * zoom, row2_y),
				status_str,
				HORIZONTAL_ALIGNMENT_RIGHT,
				98.0 * zoom,
				sub_sz,
				status_col
			)

			# Founder hex + total traits
			var row3_y := rect.position.y + 84.0 * zoom
			var total_traits := EvoTreeModal.all_node_trait_ids(node).size()
			var footer_str := EvoUiStyle.tr_text(
				lang,
				"Hex (%s) · %d rasgos" % [node.founder_hex_id, total_traits],
				"Hex (%s) · %d traits" % [node.founder_hex_id, total_traits]
			)
			draw_string(
				mono_font,
				Vector2(rect.position.x + 14.0 * zoom, row3_y),
				footer_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				rect.size.x - 24.0 * zoom,
				sub_sz,
				EvoUiStyle.TEXT_MUTED
			)

			# Parent -> Child trait diff badges (+Trait)
			var diffs: Array = diff_traits_map[l_id] if diff_traits_map.has(l_id) else []
			if not diffs.is_empty():
				var px := rect.position.x + 14.0 * zoom
				var py := rect.position.y + 96.0 * zoom
				var pill_h := 19.0 * zoom
				var max_x := rect.end.x - 10.0 * zoom
				var shown_badges := 0
				for d_idx in range(diffs.size()):
					var raw_t := str(diffs[d_idx])
					var label_t := "+" + (raw_t if raw_t.length() <= 16 else (raw_t.substr(0, 15) + "…"))
					var remaining := diffs.size() - d_idx
					if shown_badges >= 2 and remaining > 1:
						label_t = "+%d" % remaining
					var text_w := semi_font.get_string_size(label_t, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_sz).x
					var bw := minf(text_w + 12.0 * zoom, max_x - px)
					if bw < 26.0 * zoom:
						break
					var brect := Rect2(px, py, bw, pill_h)
					draw_rect(brect, Color(div_color.r, div_color.g, div_color.b, 0.22), true)
					draw_rect(brect, Color(div_color.r, div_color.g, div_color.b, 0.72), false, 1.0, true)
					draw_string(
						semi_font,
						Vector2(px + 6.0 * zoom, py + pill_h - 5.0 * zoom),
						label_t,
						HORIZONTAL_ALIGNMENT_LEFT,
						bw - 10.0 * zoom,
						pill_sz,
						div_color.lightened(0.32)
					)
					px += bw + 6.0 * zoom
					shown_badges += 1
					if shown_badges >= 2 and remaining > 1:
						break

	func _draw_branch_curve(start: Vector2, finish: Vector2, line_col: Color) -> void:
		var pts := PackedVector2Array()
		var steps := 22
		var mid_x := (start.x + finish.x) * 0.5
		var c1 := Vector2(mid_x, start.y)
		var c2 := Vector2(mid_x, finish.y)
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var omt := 1.0 - t
			var p := (omt * omt * omt) * start + (3.0 * omt * omt * t) * c1 + (3.0 * omt * t * t) * c2 + (t * t * t) * finish
			pts.append(p)
		var w := clampf(2.6 * zoom, 1.4, 4.2)
		draw_polyline(pts, Color(line_col.r, line_col.g, line_col.b, 0.22), w + 3.0, true)
		draw_polyline(pts, line_col, w, true)
		var pin_r := clampf(3.8 * zoom, 2.2, 5.5)
		draw_circle(start, pin_r, line_col.lightened(0.25))
		draw_circle(finish, pin_r, line_col)


static func divergence_color(reason: String) -> Color:
	match reason:
		"allopatric_speciation":
			return Color("#3B82F6")
		"baldwin_assimilation":
			return Color("#14B8A6")
		"cultural_schism":
			return Color("#A855F7")
	return EvoUiStyle.ACCENT_BRASS


static func all_node_trait_ids(node: EvoTypes.LineageNode) -> Array[String]:
	var combined: Array[String] = []
	for tid in node.acquired_trait_ids:
		if not combined.has(tid):
			combined.append(tid)
	for tid in node.biological_trait_ids:
		if not combined.has(tid):
			combined.append(tid)
	for tid in node.cultural_trait_ids:
		if not combined.has(tid):
			combined.append(tid)
	return combined


static func compute_new_trait_ids(state: EvoTypes.WorldState, node: EvoTypes.LineageNode) -> Array[String]:
	if state == null or node.parent_id == "" or not state.lineage_tree.has(node.parent_id):
		return []
	var parent_node: EvoTypes.LineageNode = state.lineage_tree[node.parent_id]
	var parent_set: Dictionary = {}
	for ptid in all_node_trait_ids(parent_node):
		parent_set[ptid] = true
	var diff: Array[String] = []
	for ctid in all_node_trait_ids(node):
		if not parent_set.has(ctid):
			diff.append(ctid)
	return diff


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
		clampf(vp.x - 48.0, 680.0, 1080.0),
		clampf(vp.y - 48.0, 440.0, 680.0)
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
	main_vbox.add_theme_constant_override("separation", 12)
	_shell.add_child(main_vbox)

	# Header + Zoom Toolbar
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 8)
	main_vbox.add_child(header_hbox)

	header_hbox.add_child(EvoUiWidgets.VectorGlyph.new("tree", EvoUiStyle.ACCENT_GOLD_BRIGHT, 20.0))

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(_title_label, "display")
	header_hbox.add_child(_title_label)

	var zoom_bar := PanelContainer.new()
	zoom_bar.add_theme_stylebox_override("panel", EvoUiStyle.make_elevated_panel(6, 4, EvoUiStyle.RADIUS_MD))
	header_hbox.add_child(zoom_bar)

	var zoom_hbox := HBoxContainer.new()
	zoom_hbox.add_theme_constant_override("separation", 4)
	zoom_bar.add_child(zoom_hbox)

	for zp in ZOOM_PRESETS:
		var zbtn := Button.new()
		zbtn.text = "%d%%" % int(round(zp * 100.0))
		zbtn.pressed.connect(_on_zoom_preset_pressed.bind(zp))
		EvoUiStyle.style_button(zbtn, "secondary")
		zoom_hbox.add_child(zbtn)
		_zoom_buttons[zp] = zbtn

	_fit_btn = Button.new()
	_fit_btn.pressed.connect(_on_fit_pressed)
	EvoUiStyle.style_button(_fit_btn, "secondary")
	zoom_hbox.add_child(_fit_btn)

	_zoom_readout_lbl = Label.new()
	_zoom_readout_lbl.custom_minimum_size = Vector2(44.0, 0.0)
	_zoom_readout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	EvoUiStyle.style_label(_zoom_readout_lbl, "mono")
	_zoom_readout_lbl.add_theme_color_override("font_color", EvoUiStyle.ACCENT_GOLD_BRIGHT)
	zoom_hbox.add_child(_zoom_readout_lbl)

	_close_btn = Button.new()
	_close_btn.text = "×"
	_close_btn.custom_minimum_size = Vector2(32, 30)
	EvoUiStyle.style_button(_close_btn, "ghost")
	_close_btn.pressed.connect(close_modal)
	header_hbox.add_child(_close_btn)

	# Body Split: Dark Dot-Grid Canvas (left) + Obsidian Detail Panel (right)
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 12)
	main_vbox.add_child(body_hbox)

	var canvas_frame := PanelContainer.new()
	canvas_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(2, 2, EvoUiStyle.RADIUS_MD))
	body_hbox.add_child(canvas_frame)

	_canvas = TreeCanvas.new()
	_canvas.node_clicked.connect(_on_node_clicked)
	_canvas.zoom_changed.connect(_on_canvas_zoom_changed)
	canvas_frame.add_child(_canvas)

	var side_panel := PanelContainer.new()
	side_panel.custom_minimum_size = Vector2(332.0, 0.0)
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_panel.add_theme_stylebox_override("panel", EvoUiStyle.make_card_panel(12, 12, EvoUiStyle.RADIUS_MD))
	body_hbox.add_child(side_panel)

	var side_vbox := VBoxContainer.new()
	side_vbox.add_theme_constant_override("separation", 10)
	side_panel.add_child(side_vbox)

	var side_scroll := ScrollContainer.new()
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_vbox.add_child(side_scroll)

	_detail_vbox = VBoxContainer.new()
	_detail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_vbox.add_theme_constant_override("separation", 8)
	side_scroll.add_child(_detail_vbox)

	var actions_vbox := VBoxContainer.new()
	actions_vbox.add_theme_constant_override("separation", 6)
	side_vbox.add_child(actions_vbox)

	_highlight_btn = Button.new()
	EvoUiStyle.style_button(_highlight_btn, "primary")
	_highlight_btn.pressed.connect(_on_highlight_pressed)
	actions_vbox.add_child(_highlight_btn)

	_clear_highlight_btn = Button.new()
	EvoUiStyle.style_button(_clear_highlight_btn, "ghost")
	_clear_highlight_btn.pressed.connect(_on_clear_highlight_pressed)
	actions_vbox.add_child(_clear_highlight_btn)

	_update_labels()
	_sync_zoom_toolbar(1.0)


func open_modal(world_state: EvoTypes.WorldState, lang: String = "es", initial_lineage_id: String = "") -> void:
	if _title_label == null:
		_ready()
	_world_state = world_state
	_lang = lang
	if initial_lineage_id != "" and _world_state != null and _world_state.lineage_tree.has(initial_lineage_id):
		_selected_lineage_id = initial_lineage_id
	elif _selected_lineage_id == "" or (_world_state != null and not _world_state.lineage_tree.has(_selected_lineage_id)):
		if _world_state != null and not _world_state.lineage_tree.is_empty():
			_selected_lineage_id = str(_world_state.lineage_tree.keys()[0])
	visible = true
	_fit_shell_to_viewport()
	_update_labels()
	_refresh_view()
	_canvas._pending_fit = true
	if _canvas.size.x >= 200.0 and _canvas.size.y >= 150.0:
		_canvas.fit_to_view()
	call_deferred("_fit_after_layout")


func _fit_after_layout() -> void:
	if not visible or _canvas == null:
		return
	_canvas.fit_to_view()


func refresh(world_state: EvoTypes.WorldState) -> void:
	_world_state = world_state
	if visible:
		_refresh_view()


func set_language(lang: String) -> void:
	_lang = lang
	_update_labels()
	if visible:
		_refresh_view()


func close_modal() -> void:
	visible = false


func set_zoom(target_zoom: float) -> void:
	if _canvas != null:
		_canvas.set_zoom_centered(target_zoom)


func fit_tree() -> void:
	if _canvas != null:
		_canvas.fit_to_view()


func _update_labels() -> void:
	if _title_label == null:
		return
	_title_label.text = EvoUiStyle.tr_text(
		_lang,
		"Árbol Filo-Cultural de Linajes",
		"Phylo-Cultural Lineage Tree"
	)
	_fit_btn.text = EvoUiStyle.tr_text(_lang, "Ajustar", "Fit")
	_close_btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Cerrar (Esc)", "Close (Esc)")
	_highlight_btn.text = EvoUiStyle.tr_text(_lang, "Resaltar Linaje en el Mapa", "Highlight Lineage on Map")
	_clear_highlight_btn.text = EvoUiStyle.tr_text(_lang, "Quitar Resaltado", "Clear Highlight")


func _sync_zoom_toolbar(z: float) -> void:
	if _zoom_readout_lbl != null:
		_zoom_readout_lbl.text = "%d%%" % int(round(z * 100.0))
	for zp in ZOOM_PRESETS:
		var btn: Button = _zoom_buttons[zp]
		EvoUiStyle.style_button(btn, "active" if absf(z - zp) < 0.03 else "secondary")


func _refresh_view() -> void:
	if _canvas == null:
		return
	_canvas.rebuild_layout(_world_state, _lang, _selected_lineage_id)
	_rebuild_detail_panel()


func _rebuild_detail_panel() -> void:
	for child in _detail_vbox.get_children():
		_detail_vbox.remove_child(child)
		child.queue_free()

	if _world_state == null or not _world_state.lineage_tree.has(_selected_lineage_id):
		_highlight_btn.disabled = true
		var empty_lbl := Label.new()
		empty_lbl.text = EvoUiStyle.tr_text(
			_lang,
			"Selecciona un nodo del árbol para inspeccionar su historia evolutiva.",
			"Select a node in the tree to inspect its evolutionary history."
		)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		EvoUiStyle.style_label(empty_lbl, "secondary")
		_detail_vbox.add_child(empty_lbl)
		return

	_highlight_btn.disabled = false
	var node: EvoTypes.LineageNode = _world_state.lineage_tree[_selected_lineage_id]
	var lin_color := Color.from_string(node.color, Color("#E07A5F"))
	var div_color := divergence_color(node.divergence_reason)

	# Lineage Title Header
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 8)
	_detail_vbox.add_child(header_hbox)

	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(14.0, 22.0)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.color = lin_color
	header_hbox.add_child(swatch)

	var name_lbl := Label.new()
	name_lbl.text = node.name
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EvoUiStyle.style_label(name_lbl, "title")
	header_hbox.add_child(name_lbl)

	var div_pill := EvoUiWidgets.StatusPill.new()
	div_pill.set_status(EvoUiStyle.get_divergence_reason_label(node.divergence_reason, _lang), div_color)
	_detail_vbox.add_child(div_pill)

	var living_demes: Array[EvoTypes.Deme] = []
	for d_key in _world_state.demes.keys():
		var d: EvoTypes.Deme = _world_state.demes[d_key]
		if d.lineage_id == node.id and d.population > 0:
			living_demes.append(d)

	_add_kv_row(
		EvoUiStyle.tr_text(_lang, "Fundación", "Founded"),
		"G%d · (%s)" % [node.founded_generation, node.founder_hex_id]
	)
	if node.parent_id != "" and _world_state.lineage_tree.has(node.parent_id):
		var p_node: EvoTypes.LineageNode = _world_state.lineage_tree[node.parent_id]
		_add_kv_row(EvoUiStyle.tr_text(_lang, "Ancestro", "Parent"), p_node.name)

	var status_text := ""
	var status_col := EvoUiStyle.STATUS_OK
	if living_demes.size() > 0:
		status_text = EvoUiStyle.tr_text(_lang, "%d aldeas vivas" % living_demes.size(), "%d living settlements" % living_demes.size())
	else:
		var ext_g := node.extinct_generation if node.extinct_generation >= 0 else _world_state.generation
		status_text = EvoUiStyle.tr_text(_lang, "Extinto en G%d" % ext_g, "Extinct at G%d" % ext_g)
		status_col = EvoUiStyle.STATUS_DANGER
	_add_kv_row(EvoUiStyle.tr_text(_lang, "Estado", "Status"), status_text, status_col)

	# Parent -> Child Trait Diff Badges
	var diff_ids := compute_new_trait_ids(_world_state, node)
	if not diff_ids.is_empty():
		_detail_vbox.add_child(EvoUiWidgets.make_section_header(
			EvoUiStyle.tr_text(_lang, "Rasgos Nuevos vs Ancestro", "New Traits vs Parent")
		))
		var diff_flow := HFlowContainer.new()
		diff_flow.add_theme_constant_override("h_separation", 6)
		diff_flow.add_theme_constant_override("v_separation", 6)
		_detail_vbox.add_child(diff_flow)
		for tid in diff_ids:
			var t_label := tid
			if _world_state.traits_catalog.has(tid):
				t_label = EvoI18n.trait_name(_lang, _world_state.traits_catalog[tid])
			var pill := EvoUiWidgets.StatusPill.new()
			pill.set_status("+" + t_label, div_color, "", false)
			diff_flow.add_child(pill)

	# Acquired traits pills
	var all_tids := all_node_trait_ids(node)
	_detail_vbox.add_child(EvoUiWidgets.make_section_header(
		EvoUiStyle.tr_text(_lang, "Rasgos (%d)" % all_tids.size(), "Traits (%d)" % all_tids.size())
	))

	if all_tids.is_empty():
		var no_t := Label.new()
		no_t.text = EvoI18n.t(_lang, "panel.no_traits")
		EvoUiStyle.style_label(no_t, "muted")
		_detail_vbox.add_child(no_t)
	else:
		var traits_flow := HFlowContainer.new()
		traits_flow.add_theme_constant_override("h_separation", 6)
		traits_flow.add_theme_constant_override("v_separation", 6)
		_detail_vbox.add_child(traits_flow)
		for t_id in all_tids:
			var t_name := t_id
			var pill_col := Color("#14B8A6")
			var tip := t_id
			if _world_state.traits_catalog.has(t_id):
				var t_def: EvoTypes.TraitDef = _world_state.traits_catalog[t_id]
				t_name = EvoI18n.trait_name(_lang, t_def)
				tip = EvoI18n.trait_description(_lang, t_def)
				if t_def.category == "cultural":
					pill_col = EvoUiStyle.STATUS_CULTURE
			var t_pill := EvoUiWidgets.StatusPill.new()
			t_pill.set_status(t_name, pill_col, "", true)
			t_pill.tooltip_text = tip
			traits_flow.add_child(t_pill)

	# Active settlements — clickable jump pills (direct Button children of _detail_vbox)
	if not living_demes.is_empty():
		_detail_vbox.add_child(EvoUiWidgets.make_section_header(
			EvoUiStyle.tr_text(_lang, "Asentamientos Activos", "Active Settlements")
		))
		var pop_unit := "pop" if _lang == "en" else "hab"
		for d in living_demes:
			var btn := Button.new()
			var d_coords := ") · (".join(d.urban_hex_ids) if d.is_multi_hex() else d.hex_id
			btn.text = "%s  [%s · %d %s · (%s)]" % [d.name, d.get_village_roman(), d.population, pop_unit, d_coords]
			btn.tooltip_text = EvoUiStyle.tr_text(_lang, "Ir a %s en el mapa" % d.name, "Jump to %s on map" % d.name)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			EvoUiStyle.style_button(btn, "secondary")
			btn.add_theme_stylebox_override("normal", EvoUiStyle.make_pill_style(lin_color, 0.55, 10, 5))
			btn.add_theme_stylebox_override("hover", EvoUiStyle.make_pill_style(lin_color.lightened(0.18), 0.90, 10, 5))
			btn.add_theme_color_override("font_color", EvoUiStyle.TEXT_PRIMARY)
			btn.pressed.connect(_on_village_jump_pressed.bind(d.hex_id, d.id))
			_detail_vbox.add_child(btn)


func _add_kv_row(key_str: String, val_str: String, val_col: Color = EvoUiStyle.TEXT_PRIMARY) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_detail_vbox.add_child(hbox)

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
	EvoUiStyle.style_label(v_lbl, "mono")
	v_lbl.add_theme_color_override("font_color", val_col)
	hbox.add_child(v_lbl)


func _on_zoom_preset_pressed(target_zoom: float) -> void:
	set_zoom(target_zoom)


func _on_fit_pressed() -> void:
	fit_tree()


func _on_canvas_zoom_changed(new_zoom: float) -> void:
	_sync_zoom_toolbar(new_zoom)


func _on_node_clicked(lineage_id: String) -> void:
	_selected_lineage_id = lineage_id
	_refresh_view()


func _on_highlight_pressed() -> void:
	if _selected_lineage_id != "":
		lineage_highlight_requested.emit(_selected_lineage_id)
		close_modal()


func _on_clear_highlight_pressed() -> void:
	lineage_highlight_requested.emit("")
	close_modal()


func _on_village_jump_pressed(hex_id: String, deme_id: String) -> void:
	jump_to_hex_requested.emit(hex_id, deme_id)
	close_modal()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_modal()
