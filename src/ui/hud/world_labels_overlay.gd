class_name EvoWorldLabelsOverlay
extends Control

const MAX_VISIBLE_BADGES: int = 5
const MAX_OFFSCREEN_PINGS: int = 3
const OFFSCREEN_MIN_PRIORITY: int = 60

const SAFE_TOP: float = 64.0
const SAFE_BOTTOM_PAD: float = 68.0
const SAFE_BOTTOM_BANNER_PAD: float = 104.0
const SAFE_BOTTOM_TRAY_PAD: float = 128.0
const SAFE_LEFT: float = 14.0
const SAFE_RIGHT_EXPANDED: float = 356.0
const SAFE_RIGHT_COLLAPSED: float = 16.0

const BG_PILL := Color("#0D141FE8")
const BG_TRACK := Color("#192434")
const BG_TIER_CHIP := Color("#1B2636")
const BORDER_NORMAL := Color("#304258E0")
const SHADOW_COL := Color(0.0, 0.0, 0.0, 0.48)

const DEOVERLAP_OFFSETS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.0, -26.0),
	Vector2(0.0, 26.0),
	Vector2(38.0, -18.0),
	Vector2(-38.0, -18.0),
	Vector2(38.0, 20.0),
	Vector2(-38.0, 20.0),
	Vector2(0.0, -52.0),
	Vector2(0.0, 52.0),
	Vector2(66.0, 0.0),
	Vector2(-66.0, 0.0),
	Vector2(56.0, -40.0),
	Vector2(-56.0, -40.0),
	Vector2(56.0, 42.0),
	Vector2(-56.0, 42.0),
	Vector2(0.0, -78.0),
	Vector2(88.0, -24.0),
	Vector2(-88.0, -24.0),
	Vector2(0.0, 78.0),
	Vector2(118.0, 0.0),
	Vector2(-118.0, 0.0),
	Vector2(118.0, 34.0),
	Vector2(-118.0, 34.0)
]

var camera_3d: Camera3D = null
var hud: EvoMainHud = null

var _lang: String = "es"
var _settlement_provider: Callable = Callable()
var _badges_provider: Callable = Callable()
var _revision_provider: Callable = Callable()
var _replay_active_provider: Callable = Callable()

var _font_ui: Font
var _font_bold: Font
var _font_mono: Font
var _box_normal: StyleBoxFlat
var _box_selected: StyleBoxFlat
var _box_hovered: StyleBoxFlat
var _box_lineage: StyleBoxFlat
var _box_glow: StyleBoxFlat
var _badge_box_cache: Dictionary = {}
var _badge_width_cache: Dictionary = {}

var _cached_settlement_entries: Array[Dictionary] = []
var _payload_dirty: bool = true
var _redraw_dirty: bool = true
var _last_data_rev: int = -1
var _last_cam_xform: Transform3D = Transform3D()
var _last_vp_size: Vector2 = Vector2.ZERO
var _last_hud_sig: int = -1


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_styles()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func setup(
	p_camera_3d: Camera3D,
	p_hud: EvoMainHud,
	p_settlement_provider: Callable,
	p_badges_provider: Callable,
	p_revision_provider: Callable,
	p_replay_active_provider: Callable = Callable()
) -> void:
	camera_3d = p_camera_3d
	hud = p_hud
	_settlement_provider = p_settlement_provider
	_badges_provider = p_badges_provider
	_revision_provider = p_revision_provider
	_replay_active_provider = p_replay_active_provider
	invalidate()


func set_language(lang: String) -> void:
	if _lang == lang:
		return
	_lang = lang
	_badge_width_cache.clear()
	invalidate()


func invalidate() -> void:
	_payload_dirty = true
	_redraw_dirty = true


func sync_dirty_state() -> bool:
	if not visible or camera_3d == null or not camera_3d.is_inside_tree():
		return false

	var data_rev := int(_revision_provider.call()) if _revision_provider.is_valid() else 0
	if _payload_dirty or data_rev != _last_data_rev:
		_last_data_rev = data_rev
		_payload_dirty = false
		_refresh_cached_settlement_payload()
		_redraw_dirty = true

	var cam_xform := camera_3d.global_transform
	var vp_size := get_viewport_rect().size
	var hud_sig := _compute_hud_layout_sig()
	var anim_active := _replay_active_provider.is_valid() and bool(_replay_active_provider.call())

	var needs_redraw := (
		_redraw_dirty
		or anim_active
		or cam_xform != _last_cam_xform
		or vp_size != _last_vp_size
		or hud_sig != _last_hud_sig
	)
	if not needs_redraw:
		return false

	_last_cam_xform = cam_xform
	_last_vp_size = vp_size
	_last_hud_sig = hud_sig
	_redraw_dirty = false
	return true


func _process(_delta: float) -> void:
	if sync_dirty_state() and DisplayServer.get_name() != "headless":
		queue_redraw()


func _draw() -> void:
	if camera_3d == null or not camera_3d.is_inside_tree():
		return
	if hud != null and hud.has_blocking_modal():
		return

	var vp_size := get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	if _payload_dirty:
		_payload_dirty = false
		_refresh_cached_settlement_payload()

	var safe_rect := _compute_safe_rect(vp_size)
	var occupied: Array[Rect2] = []

	if hud != null and hud.banners_toasts != null:
		if hud.banners_toasts.is_collapsed():
			occupied.append(Rect2(0.0, vp_size.y - 110.0, 340.0, 110.0))
		else:
			occupied.append(Rect2(0.0, vp_size.y - 302.0, 340.0, 302.0))

	var building_rects: Array[Rect2] = []
	_draw_settlement_nameplates(camera_3d, safe_rect, occupied, building_rects)
	for br in building_rects:
		occupied.append(br)
	var offscreen_candidates := _draw_interaction_badges(camera_3d, safe_rect, occupied)
	_draw_offscreen_pings(camera_3d, safe_rect, offscreen_candidates)


func _compute_hud_layout_sig() -> int:
	if hud == null:
		return 0
	var sig := 0
	if hud.has_blocking_modal():
		sig |= 1
	if hud.inspector_panel != null and hud.inspector_panel.is_collapsed():
		sig |= 2
	if hud.banners_toasts != null and hud.banners_toasts.is_collapsed():
		sig |= 4
	if hud.hotbar_dock != null:
		if hud.hotbar_dock.is_tray_open():
			sig |= 8
		if hud.hotbar_dock.is_status_banner_visible():
			sig |= 16
	return sig


func _refresh_cached_settlement_payload() -> void:
	_cached_settlement_entries.clear()
	if not _settlement_provider.is_valid():
		return
	var items: Array = _settlement_provider.call()
	for item_v in items:
		var item: Dictionary = item_v
		_cached_settlement_entries.append({
			"item": item,
			"layout": _measure_settlement_pill(item)
		})


func _compute_safe_rect(vp_size: Vector2) -> Rect2:
	var inspector_open := hud != null and hud.inspector_panel != null and not hud.inspector_panel.is_collapsed()
	var right_margin := SAFE_RIGHT_EXPANDED if inspector_open else SAFE_RIGHT_COLLAPSED
	var bottom_pad := SAFE_BOTTOM_PAD
	if hud != null and hud.hotbar_dock != null:
		if hud.hotbar_dock.is_tray_open():
			bottom_pad = SAFE_BOTTOM_TRAY_PAD
		elif hud.hotbar_dock.is_status_banner_visible():
			bottom_pad = SAFE_BOTTOM_BANNER_PAD
	var w := maxf(180.0, vp_size.x - SAFE_LEFT - right_margin)
	var h := maxf(160.0, vp_size.y - SAFE_TOP - bottom_pad)
	return Rect2(SAFE_LEFT, SAFE_TOP, w, h)


func _draw_settlement_nameplates(
	cam: Camera3D,
	safe_rect: Rect2,
	occupied: Array[Rect2],
	building_rects: Array[Rect2]
) -> void:
	var cam_back := cam.global_basis.z
	var south_xz := Vector3(cam_back.x, 0.0, cam_back.z)
	south_xz = south_xz.normalized() if south_xz.length_squared() > 1e-6 else Vector3.BACK
	var cam_right := cam.global_basis.x

	for entry in _cached_settlement_entries:
		var item: Dictionary = entry["item"]
		var layout: Dictionary = entry["layout"]
		var base_pos: Vector3 = item["base_world_pos"]
		var top_pos: Vector3 = item["top_world_pos"]
		if not cam.is_position_behind(base_pos) and not cam.is_position_behind(top_pos):
			var b2 := cam.unproject_position(base_pos)
			var t2 := cam.unproject_position(top_pos)
			var right_pos := base_pos + cam_right * 0.72
			var south_pos := base_pos + south_xz * 0.72
			var half_w := maxf(36.0, absf(cam.unproject_position(right_pos).x - b2.x)) if not cam.is_position_behind(right_pos) else 36.0
			var top_y := minf(b2.y, t2.y) - 8.0
			var bot_y := maxf(b2.y + 4.0, cam.unproject_position(south_pos).y) if not cam.is_position_behind(south_pos) else (b2.y + 4.0)
			building_rects.append(Rect2(Vector2(b2.x - half_w, top_y), Vector2(half_w * 2.0, maxf(26.0, bot_y - top_y))))

		var anchor_3d := base_pos + south_xz * 0.76
		if cam.is_position_behind(anchor_3d):
			continue

		var anchor_2d := cam.unproject_position(anchor_3d)
		if not safe_rect.grow(16.0).has_point(anchor_2d):
			continue

		var pill_size: Vector2 = layout["size"]
		var ideal_pos := Vector2(anchor_2d.x - pill_size.x * 0.5, anchor_2d.y + 4.0)
		var placed := _place_non_overlapping(ideal_pos, pill_size, safe_rect, occupied)
		if placed.size == Vector2.ZERO:
			continue

		occupied.append(placed.grow(6.0))

		var center_top := Vector2(placed.position.x + placed.size.x * 0.5, placed.position.y)
		if center_top.distance_to(anchor_2d) > 16.0:
			var fcol: Color = item["color"]
			draw_line(anchor_2d, center_top, Color(fcol.r, fcol.g, fcol.b, 0.55), 1.0, true)
			draw_circle(anchor_2d, 2.2, fcol)

		_render_settlement_pill(placed, item, layout)


func _measure_settlement_pill(item: Dictionary) -> Dictionary:
	var roman := str(item["roman"])
	var short_name := _truncate(str(item["name"]), 18)
	var pop_str := str(int(item["population"]))

	var roman_w := _font_mono.get_string_size(roman, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8.0
	var name_w := _font_bold.get_string_size(short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var pop_w := _font_mono.get_string_size(pop_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x

	var pips := _build_status_pips(item, _lang)
	var show_action := bool(item["is_selected"]) or bool(item["is_hovered"])
	var raw_act := str(item["action_label"]) if item.has("action_label") else str(EvoVisualPalette.get_interaction_callout(str(item["action_type"]), _lang)["label"])
	var action_label := _truncate(raw_act, 16)
	var action_w := (_font_bold.get_string_size(action_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0) if show_action else 0.0
	var has_footer := not pips.is_empty() or show_action

	var footer_w := 16.0
	for pip in pips:
		var pw := _font_bold.get_string_size(str(pip["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
		pip["width"] = pw
		footer_w += pw + 4.0
	if show_action:
		footer_w += action_w + 4.0

	var row1_w := 9.0 + roman_w + 5.0 + name_w + 10.0 + pop_w + 8.0
	var pill_w := clampf(maxf(row1_w, footer_w if has_footer else 0.0), 138.0, 260.0)
	var pill_h := 46.0 if has_footer else 30.0

	return {
		"size": Vector2(pill_w, pill_h),
		"roman": roman,
		"roman_w": roman_w,
		"name": short_name,
		"pop_str": pop_str,
		"pop_w": pop_w,
		"pips": pips,
		"action_label": action_label,
		"action_w": action_w,
		"show_action": show_action,
		"has_footer": has_footer
	}


func _build_status_pips(item: Dictionary, lang: String) -> Array[Dictionary]:
	var pips: Array[Dictionary] = []
	if bool(item["is_besieged"]):
		pips.append({"text": EvoVisualPalette.format_interaction_pill("siege", lang), "color": EvoUiStyle.STATUS_DANGER})
	if bool(item["is_infected"]):
		pips.append({"text": EvoVisualPalette.format_interaction_pill("epidemic", lang), "color": EvoVisualPalette.get_interaction_color("epidemic")})
	if bool(item["is_starving"]) and pips.size() < 2:
		pips.append({"text": EvoVisualPalette.format_interaction_pill("famine", lang), "color": EvoVisualPalette.get_interaction_color("famine")})
	var pacts := int(item["pact_count"])
	if pacts > 0 and pips.size() < 2:
		pips.append({"text": "🤝 ×%d" % pacts, "color": EvoVisualPalette.get_interaction_color("pact")})
	return pips


func _render_settlement_pill(rect: Rect2, item: Dictionary, layout: Dictionary) -> void:
	var is_sel := bool(item["is_selected"])
	var is_hov := bool(item["is_hovered"])
	var is_lin := bool(item["is_lineage_hl"])
	var fcol: Color = item["color"]

	if is_sel:
		draw_style_box(_box_glow, rect.grow(2.5))
		draw_style_box(_box_selected, rect)
	elif is_lin:
		draw_style_box(_box_lineage, rect)
	elif is_hov:
		draw_style_box(_box_hovered, rect)
	else:
		draw_style_box(_box_normal, rect)

	draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 3.0, 4.0, rect.size.y - 6.0), fcol, true)

	var x := rect.position.x + 9.0
	var top_y := rect.position.y + 4.0
	var roman_w := float(layout["roman_w"])
	var chip_rect := Rect2(x, top_y, roman_w, 14.0)
	draw_rect(chip_rect, BG_TIER_CHIP.lerp(fcol, 0.16), true)
	draw_rect(chip_rect, EvoUiStyle.ACCENT_GOLD_BRIGHT if is_sel else Color(fcol, 0.60), false, 1.0)
	draw_string(
		_font_mono,
		Vector2(x + 4.0, top_y + 10.5),
		str(layout["roman"]),
		HORIZONTAL_ALIGNMENT_LEFT,
		roman_w - 4.0,
		10,
		EvoUiStyle.ACCENT_GOLD_BRIGHT if is_sel else EvoUiStyle.TEXT_SECONDARY
	)

	var pop_str := str(layout["pop_str"])
	var pop_w := float(layout["pop_w"])
	var pop_x := rect.end.x - pop_w - 7.0
	var name_x := x + roman_w + 5.0
	var name_max_w := maxf(36.0, pop_x - name_x - 6.0)

	draw_string(
		_font_bold,
		Vector2(name_x, top_y + 11.0),
		str(layout["name"]),
		HORIZONTAL_ALIGNMENT_LEFT,
		name_max_w,
		11,
		EvoUiStyle.ACCENT_GOLD_BRIGHT if is_sel else EvoUiStyle.TEXT_PRIMARY
	)

	var pop_delta := int(item["pop_delta"])
	var pop_col := EvoUiStyle.TEXT_PRIMARY
	if pop_delta >= 8:
		pop_col = EvoUiStyle.STATUS_OK.lightened(0.25)
	elif pop_delta <= -8:
		pop_col = EvoUiStyle.STATUS_DANGER.lightened(0.20)
	draw_string(
		_font_mono,
		Vector2(pop_x, top_y + 11.0),
		pop_str,
		HORIZONTAL_ALIGNMENT_LEFT,
		pop_w + 4.0,
		11,
		pop_col
	)

	var bar_y := rect.position.y + 22.0
	var bar_total_w := rect.size.x - 16.0
	var gap := 4.0
	var left_w := (bar_total_w - gap) * 0.54
	var right_w := (bar_total_w - gap) - left_w

	var food_r := clampf(float(item["food_ratio"]), 0.0, 1.0)
	var food_col := EvoUiStyle.STATUS_OK if food_r >= 0.70 else (EvoUiStyle.STATUS_WARN if food_r >= 0.35 else EvoUiStyle.STATUS_DANGER)
	_draw_micro_bar(Rect2(x, bar_y, left_w, 3.0), food_r, food_col)

	var sal_r := clampf(float(item["salubrity"]), 0.0, 1.0)
	var sal_col := EvoVisualPalette.get_interaction_color("epidemic") if bool(item["is_infected"]) else (EvoUiStyle.STATUS_INFO if sal_r >= 0.70 else (EvoUiStyle.STATUS_WARN if sal_r >= 0.48 else EvoUiStyle.STATUS_DANGER))
	_draw_micro_bar(Rect2(x + left_w + gap, bar_y, right_w, 3.0), sal_r, sal_col)

	if bool(layout["has_footer"]):
		var fx := x
		var fy := rect.position.y + 28.0
		var pips: Array = layout["pips"]
		for pip_dict in pips:
			var txt := str(pip_dict["text"])
			var pcol: Color = pip_dict["color"]
			var pw := float(pip_dict["width"])
			var pr := Rect2(fx, fy, pw, 14.0)
			draw_rect(pr, Color(pcol.r, pcol.g, pcol.b, 0.22), true)
			draw_rect(pr, Color(pcol.r, pcol.g, pcol.b, 0.72), false, 1.0)
			draw_string(_font_bold, Vector2(fx + 5.0, fy + 10.6), txt, HORIZONTAL_ALIGNMENT_LEFT, pw - 4.0, 10, pcol.lightened(0.32))
			fx += pw + 4.0

		if bool(layout["show_action"]):
			var act_lbl := str(layout["action_label"])
			var act_col: Color = item["action_color"]
			var aw := float(layout["action_w"])
			var ax := rect.end.x - aw - 7.0
			if ax >= fx + 2.0:
				var ar := Rect2(ax, fy, aw, 14.0)
				draw_rect(ar, Color(act_col.r, act_col.g, act_col.b, 0.22), true)
				draw_rect(ar, Color(act_col.r, act_col.g, act_col.b, 0.68), false, 1.0)
				draw_string(_font_bold, Vector2(ax + 5.0, fy + 10.6), act_lbl, HORIZONTAL_ALIGNMENT_LEFT, aw - 4.0, 10, act_col.lightened(0.32))


func _draw_interaction_badges(
	cam: Camera3D,
	safe_rect: Rect2,
	occupied: Array[Rect2]
) -> Array[Dictionary]:
	if not _badges_provider.is_valid():
		return []
	var badges: Array = _badges_provider.call()
	var offscreen: Array[Dictionary] = []
	var drawn := 0

	for badge_v in badges:
		var badge: Dictionary = badge_v
		var wpos: Vector3 = badge["world_pos"]
		var prio := int(badge["priority"])
		var is_dimmed := float(badge["dim_factor"]) < 0.35
		var alpha := 0.42 if is_dimmed else 1.0
		var is_behind := cam.is_position_behind(wpos)
		var sp := cam.unproject_position(wpos) if not is_behind else Vector2(-9999.0, -9999.0)

		if is_behind or not safe_rect.has_point(sp):
			if prio >= OFFSCREEN_MIN_PRIORITY:
				offscreen.append(badge)
			continue

		if drawn >= MAX_VISIBLE_BADGES:
			continue

		var raw_label := str(badge["label"]).strip_edges()
		if raw_label == "":
			raw_label = EvoVisualPalette.format_interaction_pill(str(badge["event_type"]), _lang)
		var label_txt := _truncate(raw_label, 26)
		var envoy_txt := str(badge["envoy"]).strip_edges()
		var show_envoy := envoy_txt != "" and not is_dimmed and (drawn < 2 or prio >= 100)
		var quote_str := "«%s»" % _truncate(envoy_txt, 32) if show_envoy else ""

		var lbl_w := _measure_cached_width(_font_bold, label_txt, 10, "b:")
		var quote_w := _measure_cached_width(_font_ui, quote_str, 10, "u:") if show_envoy else 0.0
		var pill_w := clampf(maxf(lbl_w + 26.0, quote_w + 20.0), 70.0, 244.0)
		var pill_h := 36.0 if show_envoy else 22.0
		var pill_size := Vector2(pill_w, pill_h)

		var ideal_pos := Vector2(sp.x - pill_w * 0.5, sp.y - pill_h - 10.0)
		var placed := _place_non_overlapping(ideal_pos, pill_size, safe_rect, occupied)
		if placed.size == Vector2.ZERO:
			continue

		occupied.append(placed.grow(6.0))
		drawn += 1

		var col: Color = badge["color"]
		var ink_col := EvoUiStyle.get_parchment_ink_color(col)
		var edge_pt := sp.clamp(placed.position, placed.end)
		if edge_pt.distance_to(sp) > 16.0:
			draw_line(sp, edge_pt, Color(0.05, 0.08, 0.12, 0.45 * alpha), 2.4, true)
			draw_line(sp, edge_pt, Color(col.r, col.g, col.b, 0.90 * alpha), 1.2, true)
			draw_circle(sp, 3.2, Color(0.05, 0.08, 0.12, 0.55 * alpha))
			draw_circle(sp, 2.2, Color(col.r, col.g, col.b, 0.95 * alpha))

		var box := _get_badge_box(col, is_dimmed)
		if not is_dimmed and prio >= 100:
			draw_style_box(_box_glow, placed.grow(2.0))
		draw_style_box(box, placed)

		var strip_w := 2.5 if is_dimmed else 3.0
		var strip_col := Color(ink_col.r, ink_col.g, ink_col.b, 0.45 if is_dimmed else 1.0)
		draw_rect(Rect2(placed.position.x + 1.0, placed.position.y + 2.0, strip_w, placed.size.y - 4.0), strip_col, true)

		var dot_center := Vector2(placed.position.x + 10.0, placed.position.y + 11.0)
		var ink_alpha := 0.65 if is_dimmed else 1.0
		var semantic_ink := Color(ink_col.r, ink_col.g, ink_col.b, ink_alpha)
		draw_circle(dot_center, 3.0, semantic_ink)
		draw_string(
			_font_bold,
			Vector2(placed.position.x + 17.0, placed.position.y + 14.5),
			label_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			placed.size.x - 24.0,
			10,
			semantic_ink
		)

		if show_envoy:
			draw_string(
				_font_ui,
				Vector2(placed.position.x + 10.0, placed.position.y + 29.0),
				quote_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				placed.size.x - 18.0,
				10,
				EvoUiStyle.TEXT_MSG_INK_DIM if is_dimmed else EvoUiStyle.TEXT_MSG_INK
			)

	return offscreen


func _draw_offscreen_pings(
	cam: Camera3D,
	safe_rect: Rect2,
	candidates: Array[Dictionary]
) -> void:
	if candidates.is_empty():
		return

	var center := safe_rect.get_center()
	var inset := safe_rect.grow(-24.0)
	var half := inset.size * 0.5
	if half.x <= 10.0 or half.y <= 10.0:
		return

	var count := mini(MAX_OFFSCREEN_PINGS, candidates.size())
	var used_rects: Array[Rect2] = []

	for i in range(count):
		var badge := candidates[i]
		var wpos: Vector3 = badge["world_pos"]
		var raw := cam.unproject_position(wpos)
		var dir := raw - center
		if cam.is_position_behind(wpos):
			dir = -dir
		if dir.length_squared() < 1e-4:
			dir = Vector2.RIGHT
		dir = dir.normalized()

		var col: Color = badge["color"]
		var ink_col := EvoUiStyle.get_parchment_ink_color(col)
		var pill_txt := EvoVisualPalette.format_interaction_pill(str(badge["event_type"]), _lang)
		var txt_w := _measure_cached_width(_font_bold, pill_txt, 10, "b:")
		var pill_w := clampf(txt_w + 20.0, 66.0, 142.0)
		var pill_h := 22.0
		var pill_size := Vector2(pill_w, pill_h)

		var tx := (half.x / absf(dir.x)) if absf(dir.x) > 1e-4 else INF
		var ty := (half.y / absf(dir.y)) if absf(dir.y) > 1e-4 else INF
		var edge_pos := center + dir * minf(tx, ty)

		var min_p := safe_rect.position + Vector2(8.0, 8.0)
		var max_p := safe_rect.end - pill_size - Vector2(8.0, 8.0)
		if max_p.x < min_p.x or max_p.y < min_p.y:
			continue

		var perp := Vector2(-dir.y, dir.x)
		var pill_pos := (edge_pos - pill_size * 0.5).clamp(min_p, max_p)
		var pill_rect := Rect2(pill_pos, pill_size)
		for _try in range(4):
			var hit := false
			for prev_rect in used_rects:
				if pill_rect.intersects(prev_rect):
					pill_pos = (pill_pos + perp * (pill_h + 8.0)).clamp(min_p, max_p)
					pill_rect = Rect2(pill_pos, pill_size)
					hit = true
					break
			if not hit:
				break
		used_rects.append(pill_rect.grow(4.0))

		var box := _get_badge_box(col, false)
		draw_style_box(box, pill_rect)
		draw_rect(Rect2(pill_rect.position.x + 1.0, pill_rect.position.y + 2.0, 3.0, pill_rect.size.y - 4.0), ink_col, true)

		var rx := (pill_w * 0.5 + 3.0) / maxf(absf(dir.x), 0.01)
		var ry := (pill_h * 0.5 + 3.0) / maxf(absf(dir.y), 0.01)
		var base_c := pill_rect.get_center() + dir * minf(rx, ry)
		var tip := base_c + dir * 6.0
		var tri := PackedVector2Array([tip, base_c + perp * 4.5, base_c - perp * 4.5])
		draw_colored_polygon(tri, ink_col)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), EvoUiStyle.BG_MSG_PARCHMENT, 1.0, true)

		draw_string(
			_font_bold,
			Vector2(pill_rect.position.x + 10.0, pill_rect.position.y + 14.5),
			pill_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			pill_w - 16.0,
			10,
			ink_col
		)


func _measure_cached_width(font: Font, text: String, font_size: int, prefix: String) -> float:
	var key := prefix + text
	if _badge_width_cache.has(key):
		return float(_badge_width_cache[key])
	if _badge_width_cache.size() >= 192:
		_badge_width_cache.clear()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_badge_width_cache[key] = w
	return w


func _draw_micro_bar(rect: Rect2, ratio: float, fill_col: Color) -> void:
	draw_rect(rect, BG_TRACK, true)
	var fw := rect.size.x * clampf(ratio, 0.0, 1.0)
	if fw >= 1.0:
		draw_rect(Rect2(rect.position, Vector2(fw, rect.size.y)), fill_col, true)


func _place_non_overlapping(
	ideal_pos: Vector2,
	pill_size: Vector2,
	safe_rect: Rect2,
	occupied: Array[Rect2]
) -> Rect2:
	var min_p := safe_rect.position
	var max_p := safe_rect.end - pill_size
	if max_p.x < min_p.x or max_p.y < min_p.y:
		return Rect2()

	for off in DEOVERLAP_OFFSETS:
		var cand_pos := (ideal_pos + off).clamp(min_p, max_p)
		var cand := Rect2(cand_pos, pill_size)
		var overlaps := false
		for used in occupied:
			if cand.intersects(used):
				overlaps = true
				break
		if not overlaps:
			return cand

	return Rect2()


func _init_styles() -> void:
	_font_ui = EvoUiStyle.get_ui_font()
	_font_bold = EvoUiStyle.get_ui_semibold_font()
	_font_mono = EvoUiStyle.get_mono_font()

	_box_normal = _make_pill_box(BG_PILL, BORDER_NORMAL, 1, 6)
	_box_hovered = _make_pill_box(Color("#111924E6"), EvoUiStyle.ACCENT_BRASS, 1, 6)
	_box_selected = _make_pill_box(Color("#131D2BF0"), EvoUiStyle.ACCENT_GOLD_BRIGHT, 2, 6)
	_box_lineage = _make_pill_box(Color("#111D2BEB"), EvoUiStyle.STATUS_INFO, 2, 6)

	_box_glow = StyleBoxFlat.new()
	_box_glow.bg_color = Color(EvoUiStyle.ACCENT_BRASS, 0.22)
	_box_glow.set_corner_radius_all(8)
	_box_glow.anti_aliasing = true


func _get_badge_box(accent: Color, is_dimmed: bool = false) -> StyleBoxFlat:
	var key := "dim" if is_dimmed else accent.to_html(false)
	if _badge_box_cache.has(key):
		return _badge_box_cache[key] as StyleBoxFlat
	var bg: Color
	var border: Color
	var shadow_a: float
	if is_dimmed:
		bg = EvoUiStyle.BG_MSG_PARCHMENT_DIM
		border = Color(EvoUiStyle.BORDER_MSG_PARCHMENT.r, EvoUiStyle.BORDER_MSG_PARCHMENT.g, EvoUiStyle.BORDER_MSG_PARCHMENT.b, 0.55)
		shadow_a = SHADOW_COL.a * 0.42
	else:
		bg = EvoUiStyle.BG_MSG_PARCHMENT.lerp(accent, 0.07)
		bg.a = 0.96
		border = EvoUiStyle.BORDER_MSG_PARCHMENT
		shadow_a = SHADOW_COL.a
	var box := _make_pill_box(bg, border, 1, 5)
	box.shadow_color = Color(SHADOW_COL.r, SHADOW_COL.g, SHADOW_COL.b, shadow_a)
	_badge_box_cache[key] = box
	return box


static func _make_pill_box(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	box.anti_aliasing_size = 1.0
	box.shadow_color = SHADOW_COL
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 2)
	return box


static func _truncate(text: String, max_chars: int) -> String:
	if text.length() <= max_chars:
		return text
	return text.substr(0, max_chars - 1) + "…"
