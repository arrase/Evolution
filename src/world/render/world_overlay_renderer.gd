class_name EvoWorldOverlayRenderer
extends RefCounted

const C_SELECTION := Color("#fde047")
const EDGE_DIR_MAP: Array[int] = [0, 5, 4, 3, 2, 1]

static var _unit_circle_16: PackedVector2Array = PackedVector2Array()
static var _unit_circle_19: PackedVector2Array = PackedVector2Array()

static var _spotlight_from_hex: String = ""
static var _spotlight_to_hex: String = ""
static var _spotlight_event_type: String = ""
static var _show_intentions: bool = true
static var _intentions_synced: bool = false

static var _territory_border_cache: Array[Dictionary] = []
static var _territory_cache_sig: Array = []
static var _display_pop: Dictionary = {} # deme_id -> float


static func set_spotlight_event(from_hex: String, to_hex: String, event_type: String = "") -> void:
	_spotlight_from_hex = from_hex
	_spotlight_to_hex = to_hex
	_spotlight_event_type = event_type


static func clear_spotlight_event() -> void:
	_spotlight_from_hex = ""
	_spotlight_to_hex = ""
	_spotlight_event_type = ""


static func set_show_intentions(enabled: bool) -> void:
	_show_intentions = enabled
	_intentions_synced = true


static func invalidate_caches() -> void:
	_territory_border_cache.clear()
	_territory_cache_sig.clear()


static func _ensure_unit_circles() -> void:
	if not _unit_circle_16.is_empty():
		return
	_unit_circle_16.resize(16)
	for i in range(16):
		var a := TAU * float(i) / 16.0
		_unit_circle_16[i] = Vector2(cos(a), sin(a))
	_unit_circle_19.resize(19)
	for i in range(19):
		var a := TAU * float(i) / 18.0
		_unit_circle_19[i] = Vector2(cos(a), sin(a))


static func _resolve_deme_strategy_visuals(
	world_state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	lang: String = "es"
) -> Dictionary:
	var fallback_color := Color.from_string(deme.color, Color(0.88, 0.48, 0.37))
	var slot_tag := deme.faction_slot if deme.faction_slot != "" else ("B" if EvoTypes._is_side_b_deme(world_state, deme) else "A")
	if world_state.strategies_catalog.has(deme.strategy_id):
		var strategy: EvoTypes.StrategyDef = world_state.strategies_catalog[deme.strategy_id]
		return {
			"icon": strategy.icon,
			"color": Color.from_string(strategy.color, fallback_color),
			"name": EvoI18n.strategy_name(lang, strategy),
			"slot_tag": slot_tag
		}
	return {
		"icon": "🛡️",
		"color": fallback_color,
		"name": deme.name,
		"slot_tag": slot_tag
	}


static func _short_deme_name(deme: EvoTypes.Deme) -> String:
	var s := deme.name.strip_edges()
	var paren := s.rfind("(")
	if paren > 0:
		s = s.substr(0, paren).strip_edges()
	for filler in [" Hominids", " Homínidos", " Clan", " Tribe", " Tribu", " Founders", " Fundadores", " Lineage", " Linaje"]:
		s = s.replace(filler, "")
	s = s.strip_edges()
	if s.length() > 16:
		var parts := s.split(" ", false)
		if parts.size() >= 2 and (parts[0].length() + parts[1].length() + 1) <= 16:
			s = parts[0] + " " + parts[1]
		else:
			s = s.substr(0, 15) + "…"
	return s if s != "" else deme.id


static func decision_label(state: EvoTypes.WorldState, lang: String, action_type: String) -> String:
	if state.decisions_catalog.has(action_type):
		return EvoI18n.decision_name(lang, state.decisions_catalog[action_type])
	var key := "decision." + action_type + ".name"
	var res := EvoI18n.t(lang, key)
	return res if res != key else action_type


static func _action_icon_name(action_type: String, fallback_archetype: String) -> String:
	match action_type:
		"forage":
			return "icon_forage"
		"intensify":
			return "icon_overexploit"
		"fortify":
			return "icon_defense"
		"innovate":
			return "icon_innovate"
		"settle":
			return "icon_migrate"
		"trade", "pay_tribute":
			return "icon_exchange"
		"aid":
			return "icon_cooperate"
		"offer_pact", "accept_pact":
			return "icon_pact"
		"break_pact":
			return "icon_broken_link"
		"unite", "accept_union":
			return "icon_merge"
		"demand_tribute":
			return "icon_tribute"
		"raid":
			return "icon_raid"
		"betray":
			return "icon_betrayal"
		"conquer", "revolt":
			return "icon_war"
	return "icon_" + fallback_archetype


static func _intention_color(action_type: String) -> Color:
	match action_type:
		"raid", "demand_tribute":
			return Color("#f97316")
		"conquer", "revolt":
			return Color("#ef4444")
		"betray":
			return Color("#e11d48")
		"break_pact":
			return Color("#fb923c")
		"offer_pact", "accept_pact", "aid":
			return Color("#34d399")
		"unite", "accept_union":
			return Color("#fbbf24")
		"trade", "pay_tribute":
			return Color("#38bdf8")
		"settle":
			return Color("#fde047")
		"fortify":
			return Color("#60a5fa")
		"innovate":
			return Color("#c084fc")
		"intensify":
			return Color("#f59e0b")
	return Color("#cbd5e1")


static func _trust_color(trust: float) -> Color:
	if trust < -0.35:
		return Color("#ef4444")
	if trust > 0.25:
		return Color("#10b981")
	return Color("#f59e0b")


static func draw_centered_sprite(
	ci: CanvasItem,
	sprite_name: String,
	center_pos: Vector2,
	scale_val: float,
	modulate_col: Color = Color.WHITE
) -> void:
	var tex: ImageTexture = EvoPixelArtGen.get_texture(sprite_name)
	var sz: Vector2 = tex.get_size() * (scale_val * 0.25)
	ci.draw_texture_rect(
		tex,
		Rect2(Vector2(center_pos.x - sz.x * 0.5, center_pos.y - sz.y * 0.78), sz),
		false,
		modulate_col
	)


static func draw_ellipse_filled(ci: CanvasItem, center: Vector2, rx: float, ry: float, col: Color) -> void:
	_ensure_unit_circles()
	var pts := PackedVector2Array()
	pts.resize(16)
	for i in range(16):
		var u := _unit_circle_16[i]
		pts[i] = Vector2(center.x + u.x * rx, center.y + u.y * ry)
	ci.draw_colored_polygon(pts, col)


static func draw_ellipse_outline(
	ci: CanvasItem,
	center: Vector2,
	rx: float,
	ry: float,
	col: Color,
	width: float
) -> void:
	_ensure_unit_circles()
	var pts := PackedVector2Array()
	pts.resize(19)
	for i in range(19):
		var u := _unit_circle_19[i]
		pts[i] = Vector2(center.x + u.x * rx, center.y + u.y * ry)
	ci.draw_polyline(pts, col, width)


static func init_particles(particles: Array[Dictionary]) -> void:
	particles.clear()
	for i in range(42):
		particles.append({
			"x": float((i * 97) % 1600),
			"y": float((i * 53) % 960),
			"speed": 14.0 + float((i * 19) % 22),
			"phase": float(i) * 0.65,
			"size": 2.0 + float(i % 2)
		})


static func update_particles(r: Node2D, delta: float) -> void:
	if r.world_state == null:
		return
	if not _intentions_synced:
		_show_intentions = EvoUserSettings.show_intentions_overlay
		_intentions_synced = true

	var state: EvoTypes.WorldState = r.world_state
	var vp_size := r.get_viewport_rect().size if r.is_inside_tree() else Vector2(1600.0, 960.0)
	var is_wet: bool = state.season == "wet_warm"
	for p in r._particles:
		var spd: float = p["speed"]
		var ph: float = p["phase"] + delta * 1.4
		p["phase"] = ph
		if is_wet:
			p["y"] = fposmod(float(p["y"]) - spd * 0.45 * delta, vp_size.y)
			p["x"] = fposmod(float(p["x"]) + sin(ph) * 14.0 * delta, vp_size.x)
		else:
			p["y"] = fposmod(float(p["y"]) + spd * 1.15 * delta, vp_size.y)
			p["x"] = fposmod(float(p["x"]) + cos(ph) * 18.0 * delta, vp_size.x)

	# Smoothly ease displayed population values over ~0.45s
	var pop_ease := 1.0 - exp(-9.0 * delta)
	var pop_changed := false
	for did in state.demes.keys():
		var d: EvoTypes.Deme = state.demes[did]
		var target_p := float(d.population)
		if not _display_pop.has(did):
			_display_pop[did] = target_p
		else:
			var cur_p := float(_display_pop[did])
			if absf(target_p - cur_p) > 0.35:
				var next_p := lerpf(cur_p, target_p, pop_ease)
				if absf(target_p - next_p) <= 0.45:
					next_p = target_p
				_display_pop[did] = next_p
				if roundi(cur_p) != roundi(next_p):
					pop_changed = true
	if _display_pop.size() > state.demes.size() + 8:
		for k in _display_pop.keys():
			if not state.demes.has(k):
				_display_pop.erase(k)
	if pop_changed:
		r._overlay_dirty = true

	var now: float = r._anim_time
	if int((now - delta) * 12.0) != int(now * 12.0):
		var need_anim := _spotlight_from_hex != "" or _spotlight_to_hex != ""
		if not need_anim:
			for rel: EvoTypes.Relation in state.relations.values():
				if rel.proposal_kind != "":
					need_anim = true
					break
		if not need_anim and _show_intentions:
			for d: EvoTypes.Deme in state.demes.values():
				if str(d.chosen_action["target"]) != "":
					need_anim = true
					break
		if need_anim:
			r._overlay_dirty = true


static func draw_overlay(r: Node2D) -> void:
	if r.world_state == null:
		return
	if not _intentions_synced:
		_show_intentions = EvoUserSettings.show_intentions_overlay
		_intentions_synced = true
	r._deme_hit_rects.clear()
	draw_brush_radius_overlay(r)
	_draw_active_lens_overlay(r)
	_draw_last_turn_trail(r)
	_draw_live_intentions_overlay(r)
	_draw_pending_proposals(r)
	_draw_relational_focus_overlay(r)
	_draw_spotlight_overlay(r)
	EvoEventFxRenderer.draw_event_underlay(r)
	_draw_deme_billboards(r)
	_draw_pending_proposal_bubbles(r)
	EvoEventFxRenderer.draw_event_floating_texts(r)
	draw_seasonal_particles(r)


static func draw_brush_radius_overlay(r: Node2D) -> void:
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var zoom_val: float = r.camera.zoom_level if r.camera != null else 1.0
	var inv_zoom: float = clampf(1.0 / maxf(0.05, zoom_val), 0.8, 3.2)
	var brush_col := Color("#38bdf8") if r.active_tool == "inspect" else Color("#fb923c")
	for hex_id in r._brush_hexes:
		if hex_id == r.selected_hex_id or not r._hex_polys.has(hex_id):
			continue
		var top_pts: PackedVector2Array = r._hex_polys[hex_id]
		var pts := PackedVector2Array()
		pts.resize(7)
		for i in range(7):
			pts[i] = to_screen * top_pts[i % 6]
		ci.draw_polyline(pts, brush_col, 2.2 * sqrt(inv_zoom))

	if r.selected_hex_id != "" and r._hex_polys.has(r.selected_hex_id):
		var sel_pts: PackedVector2Array = r._hex_polys[r.selected_hex_id]
		var pts := PackedVector2Array()
		pts.resize(7)
		for i in range(7):
			pts[i] = to_screen * sel_pts[i % 6]
		ci.draw_polyline(pts, C_SELECTION, 3.0 * sqrt(inv_zoom))


static func _sample_bezier(p_a: Vector2, ctrl: Vector2, p_b: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return (u * u) * p_a + (2.0 * u * t) * ctrl + (t * t) * p_b


static func _draw_dashed_screen_line(ci: CanvasItem, p_a: Vector2, p_b: Vector2, col: Color, width: float) -> void:
	var dist := p_a.distance_to(p_b)
	if dist < 4.0:
		return
	var steps := maxi(4, int(dist / 16.0))
	var dashes := PackedVector2Array()
	for i in range(steps):
		var t0 := float(i) / float(steps)
		var t1 := minf(1.0, (float(i) + 0.56) / float(steps))
		dashes.append(p_a.lerp(p_b, t0))
		dashes.append(p_a.lerp(p_b, t1))
	if dashes.size() >= 2:
		ci.draw_multiline(dashes, col, width)


static func _draw_dotted_bezier_arc(
	ci: CanvasItem,
	p_a: Vector2,
	ctrl: Vector2,
	p_b: Vector2,
	col: Color,
	width: float,
	phase_offset: float,
	with_arrow: bool
) -> Vector2:
	var approx_len := p_a.distance_to(ctrl) + ctrl.distance_to(p_b)
	var segs := clampi(int(approx_len / 14.0), 6, 36)
	var shadow_dashes := PackedVector2Array()
	var main_dashes := PackedVector2Array()
	var shadow_col := Color(0.06, 0.03, 0.02, 0.58 * col.a)

	for i in range(segs):
		var s0 := (float(i) + phase_offset) / float(segs)
		if s0 >= 0.96:
			s0 -= 1.0
		var s1 := s0 + 0.52 / float(segs)
		var c0 := clampf(s0, 0.0, 0.96)
		var c1 := clampf(s1, 0.0, 0.96)
		if c1 - c0 < 0.008:
			continue
		var a_pt := _sample_bezier(p_a, ctrl, p_b, c0)
		var b_pt := _sample_bezier(p_a, ctrl, p_b, c1)
		shadow_dashes.append(a_pt)
		shadow_dashes.append(b_pt)
		main_dashes.append(a_pt)
		main_dashes.append(b_pt)

	if shadow_dashes.size() >= 2:
		ci.draw_multiline(shadow_dashes, shadow_col, width + 2.0)
		ci.draw_multiline(main_dashes, col, width)

	if with_arrow:
		_draw_arc_arrowhead(ci, p_a, ctrl, p_b, col)

	return _sample_bezier(p_a, ctrl, p_b, 0.50)


static func _draw_arc_arrowhead(ci: CanvasItem, p_a: Vector2, ctrl: Vector2, p_b: Vector2, col: Color, scale_val: float = 1.0) -> void:
	var tip := _sample_bezier(p_a, ctrl, p_b, 0.98)
	var prev := _sample_bezier(p_a, ctrl, p_b, 0.90)
	var fallback_dir := (p_b - p_a).normalized() if p_a.distance_to(p_b) > 0.01 else Vector2.RIGHT
	var dir := (tip - prev).normalized() if tip.distance_to(prev) > 0.01 else fallback_dir
	var perp := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([
		tip + dir * (5.5 * scale_val),
		tip - dir * (6.5 * scale_val) + perp * (4.8 * scale_val),
		tip - dir * (6.5 * scale_val) - perp * (4.8 * scale_val)
	])
	ci.draw_colored_polygon(tri, col)


static func _draw_solid_bezier_arc(
	ci: CanvasItem,
	p_a: Vector2,
	ctrl: Vector2,
	p_b: Vector2,
	col: Color,
	width: float,
	with_arrow: bool = false
) -> Vector2:
	var steps := 18
	var pts := PackedVector2Array()
	pts.resize(steps + 1)
	for i in range(steps + 1):
		pts[i] = _sample_bezier(p_a, ctrl, p_b, float(i) / float(steps))
	ci.draw_polyline(pts, Color(0.06, 0.03, 0.02, 0.56 * col.a), width + 2.2)
	ci.draw_polyline(pts, col, width)
	if with_arrow:
		_draw_arc_arrowhead(ci, p_a, ctrl, p_b, col)
	return _sample_bezier(p_a, ctrl, p_b, 0.50)


static func _draw_double_bezier_arc(
	ci: CanvasItem,
	p_a: Vector2,
	ctrl: Vector2,
	p_b: Vector2,
	col: Color,
	width: float
) -> Vector2:
	var diff := p_b - p_a
	var perp := Vector2(-diff.y, diff.x).normalized() if diff.length() > 1.0 else Vector2.UP
	var steps := 18
	var pts_l := PackedVector2Array()
	var pts_r := PackedVector2Array()
	var pts_c := PackedVector2Array()
	pts_l.resize(steps + 1)
	pts_r.resize(steps + 1)
	pts_c.resize(steps + 1)
	for i in range(steps + 1):
		var pt := _sample_bezier(p_a, ctrl, p_b, float(i) / float(steps))
		pts_c[i] = pt
		pts_l[i] = pt + perp * 2.4
		pts_r[i] = pt - perp * 2.4
	ci.draw_polyline(pts_c, Color(0.04, 0.14, 0.10, 0.72 * col.a), width + 4.8)
	ci.draw_polyline(pts_l, col, width)
	ci.draw_polyline(pts_r, col.lightened(0.22), width)
	return _sample_bezier(p_a, ctrl, p_b, 0.50)


static func _draw_jagged_bezier_arc(
	ci: CanvasItem,
	p_a: Vector2,
	ctrl: Vector2,
	p_b: Vector2,
	col: Color,
	width: float
) -> Vector2:
	var diff := p_b - p_a
	var perp := Vector2(-diff.y, diff.x).normalized() if diff.length() > 1.0 else Vector2.UP
	var steps := 18
	var pts := PackedVector2Array()
	pts.resize(steps + 1)
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var base := _sample_bezier(p_a, ctrl, p_b, t)
		var jag := 0.0 if (i == 0 or i == steps) else (4.2 if i % 2 == 1 else -4.2)
		pts[i] = base + perp * jag
	ci.draw_polyline(pts, Color(0.12, 0.02, 0.02, 0.70 * col.a), width + 2.2)
	ci.draw_polyline(pts, col, width)
	return _sample_bezier(p_a, ctrl, p_b, 0.50)


static func _closest_urban_hex_pair(
	r: Node2D,
	state: EvoTypes.WorldState,
	d_a: EvoTypes.Deme,
	d_b: EvoTypes.Deme
) -> Array[String]:
	var best_ha := d_a.hex_id
	var best_hb := d_b.hex_id
	var best_dist := 999999
	for ha in d_a.urban_hex_ids:
		if not state.cells.has(ha) or not r._hex_centers.has(ha):
			continue
		var ca: EvoTypes.HexCell = state.cells[ha]
		for hb in d_b.urban_hex_ids:
			if not state.cells.has(hb) or not r._hex_centers.has(hb):
				continue
			var cb: EvoTypes.HexCell = state.cells[hb]
			var hd := HexMath.hex_distance(ca.q, ca.r, cb.q, cb.r)
			if hd < best_dist:
				best_dist = hd
				best_ha = ha
				best_hb = hb
	return [best_ha, best_hb]


static func _draw_compact_tag_pill(
	ci: CanvasItem,
	font: Font,
	center: Vector2,
	text_str: String,
	border_col: Color,
	text_col: Color,
	font_size: int,
	alpha: float = 1.0
) -> Rect2:
	var txt_w := font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pw := maxf(34.0, txt_w + 12.0)
	var ph := 17.0
	var rect := Rect2(center.x - pw * 0.5, center.y - ph * 0.5, pw, ph)
	var b_col := border_col
	b_col.a *= alpha
	var t_col := text_col
	t_col.a *= alpha
	ci.draw_rect(Rect2(rect.position + Vector2(0.0, 2.0), rect.size), Color(0.0, 0.0, 0.0, 0.36 * alpha), true)
	ci.draw_rect(rect, Color(0.10, 0.06, 0.03, 0.92 * alpha), true)
	ci.draw_rect(rect, b_col, false, 1.3)
	ci.draw_string(
		font,
		Vector2(rect.position.x, rect.position.y + 12.5),
		text_str,
		HORIZONTAL_ALIGNMENT_CENTER,
		pw,
		font_size,
		t_col
	)
	return rect


static func _draw_last_turn_trail(r: Node2D) -> void:
	var state: EvoTypes.WorldState = r.world_state
	var events_src: Array[Dictionary] = state.last_turn_events
	if events_src.is_empty():
		events_src = state.turn_events
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var active_edges: Dictionary = {}
	var now: float = r._anim_time
	for fx in r._fx_active:
		if now >= float(fx["start"]) and now <= float(fx["start"]) + float(fx["life"]):
			active_edges[str(fx["from_hex"]) + ">" + str(fx["to_hex"])] = true

	var drawn_keys: Dictionary = {}
	for ev in events_src:
		if not ev.has("from_hex") or not ev.has("to_hex"):
			continue
		var from_hex := str(ev["from_hex"])
		var to_hex := str(ev["to_hex"])
		if from_hex == "" or to_hex == "" or from_hex == to_hex:
			continue
		if not r._hex_centers.has(from_hex) or not r._hex_centers.has(to_hex):
			continue
		var edge_key := from_hex + ">" + to_hex
		if active_edges.has(edge_key) or drawn_keys.has(edge_key):
			continue
		drawn_keys[edge_key] = true

		var ev_type := str(ev["type"])
		var p_a: Vector2 = to_screen * (r._hex_centers[from_hex] as Vector2)
		var p_b: Vector2 = to_screen * (r._hex_centers[to_hex] as Vector2)
		var diff := p_b - p_a
		var dist := diff.length()
		if dist < 8.0:
			continue
		var dir := diff / dist
		var s_pt := p_a + dir * minf(20.0, dist * 0.16)
		var e_pt := p_b - dir * minf(22.0, dist * 0.18)
		var ctrl := EvoEventFxRenderer.arc_control_point(s_pt, e_pt, from_hex, to_hex, 0.22)
		var col := EvoEventFxRenderer.get_event_color(ev_type)
		col.a = 0.52
		var mid_pt := _draw_solid_bezier_arc(ci, s_pt, ctrl, e_pt, col, 2.2, true)
		var icon_name := EvoEventFxRenderer.get_event_icon_name(ev_type)
		EvoEventFxRenderer._draw_icon_medallion(ci, mid_pt, icon_name, col, 0.68, 9.0)


static func _resolve_action_endpoints(r: Node2D, state: EvoTypes.WorldState, deme: EvoTypes.Deme, target_str: String) -> Array[String]:
	var orig_hex := deme.hex_id
	var dest_hex := ""
	if state.demes.has(target_str):
		var target_deme: EvoTypes.Deme = state.demes[target_str]
		return _closest_urban_hex_pair(r, state, deme, target_deme)
	if state.cells.has(target_str):
		dest_hex = target_str
		var t_cell: EvoTypes.HexCell = state.cells[dest_hex]
		var best_d := 999999
		for uh in deme.urban_hex_ids:
			if state.cells.has(uh) and r._hex_centers.has(uh):
				var uc: EvoTypes.HexCell = state.cells[uh]
				var d_val := HexMath.hex_distance(uc.q, uc.r, t_cell.q, t_cell.r)
				if d_val < best_d:
					best_d = d_val
					orig_hex = uh
	return [orig_hex, dest_hex]


static func _draw_live_intentions_overlay(r: Node2D) -> void:
	if not _show_intentions:
		return
	var state: EvoTypes.WorldState = r.world_state
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var font := EvoUiStyle.get_ui_font()
	var focus_id: String = r.hovered_deme_id if r.hovered_deme_id != "" else r.selected_deme_id
	var phase := fposmod(r._anim_time * 1.15, 1.0)

	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		var chosen: Dictionary = deme.chosen_action
		var act_type := str(chosen["type"]) if chosen.has("type") else ""
		var target_str := str(chosen["target"]) if chosen.has("target") else ""
		if target_str == "" or act_type == "" or act_type == "none":
			continue
		var pair := _resolve_action_endpoints(r, state, deme, target_str)
		var orig_hex := pair[0]
		var dest_hex := pair[1]
		if dest_hex == "" or orig_hex == dest_hex or not r._hex_centers.has(orig_hex) or not r._hex_centers.has(dest_hex):
			continue
		var p_from: Vector2 = to_screen * (r._hex_centers[orig_hex] as Vector2)
		var p_to: Vector2 = to_screen * (r._hex_centers[dest_hex] as Vector2)
		var diff := p_to - p_from
		var dist := diff.length()
		if dist < 8.0:
			continue
		var dir := diff / dist
		var s_pt := p_from + dir * minf(22.0, dist * 0.16)
		var e_pt := p_to - dir * minf(24.0, dist * 0.18)
		var ctrl := EvoEventFxRenderer.arc_control_point(s_pt, e_pt, orig_hex, dest_hex, 0.30)
		var is_focused: bool = (did == focus_id)
		var int_col := _intention_color(act_type)
		int_col.a = 0.94 if is_focused else 0.44
		var apex := _draw_dotted_bezier_arc(ci, s_pt, ctrl, e_pt, int_col, 2.5 if is_focused else 1.8, phase, true)
		if is_focused:
			var act_label := "%s %s" % [EvoEventFxRenderer.get_event_glyph(act_type), decision_label(state, r.lang, act_type)]
			_draw_compact_tag_pill(ci, font, apex + Vector2(0.0, -5.0), act_label, int_col, Color("#fffbeb"), 10)


static func _draw_spotlight_overlay(r: Node2D) -> void:
	if _spotlight_from_hex == "" and _spotlight_to_hex == "":
		return
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var pulse := 0.72 + 0.28 * sin(r._anim_time * 7.5)
	var col := EvoEventFxRenderer.get_event_color(_spotlight_event_type) if _spotlight_event_type != "" else C_SELECTION
	var glow := col.lightened(0.25)
	glow.a = 0.95 * pulse

	for hid in [_spotlight_from_hex, _spotlight_to_hex]:
		if hid != "" and r._hex_polys.has(hid) and r._hex_centers.has(hid):
			var center: Vector2 = r._hex_centers[hid]
			var top_pts: PackedVector2Array = r._hex_polys[hid]
			var ring := PackedVector2Array()
			ring.resize(7)
			for i in range(7):
				ring[i] = to_screen * center.lerp(top_pts[i % 6], 0.94)
			ci.draw_polyline(ring, Color(0.05, 0.03, 0.01, 0.65), 6.5)
			ci.draw_polyline(ring, glow, 3.8)

	if _spotlight_from_hex != "" and _spotlight_to_hex != "" and _spotlight_from_hex != _spotlight_to_hex:
		if r._hex_centers.has(_spotlight_from_hex) and r._hex_centers.has(_spotlight_to_hex):
			var p_a: Vector2 = to_screen * (r._hex_centers[_spotlight_from_hex] as Vector2)
			var p_b: Vector2 = to_screen * (r._hex_centers[_spotlight_to_hex] as Vector2)
			if p_a.distance_to(p_b) > 8.0:
				var ctrl := EvoEventFxRenderer.arc_control_point(p_a, p_b, _spotlight_from_hex, _spotlight_to_hex, 0.28)
				var mid := _draw_solid_bezier_arc(ci, p_a, ctrl, p_b, glow, 4.0, true)
				if _spotlight_event_type != "":
					var icon_name := EvoEventFxRenderer.get_event_icon_name(_spotlight_event_type)
					EvoEventFxRenderer._draw_icon_medallion(ci, mid, icon_name, glow, 1.0, 12.5)


static func _proposal_visuals(kind: String) -> Dictionary:
	match kind:
		"pact":
			return {"bubble": "🤝?", "color": Color("#34d399")}
		"union":
			return {"bubble": "🏛?", "color": Color("#fbbf24")}
		"tribute":
			return {"bubble": "🪙!", "color": Color("#f59e0b")}
	return {}


static func _draw_pending_proposals(r: Node2D) -> void:
	var state: EvoTypes.WorldState = r.world_state
	if state.relations.is_empty():
		return
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var phase := fposmod(r._anim_time * 1.6, 1.0)

	for pk_var in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk_var]
		if rel.proposal_kind not in ["pact", "union", "tribute"] or rel.proposal_from == "":
			continue
		var parts := str(pk_var).split("__")
		if parts.size() != 2 or not state.demes.has(parts[0]) or not state.demes.has(parts[1]):
			continue
		var sender_id := rel.proposal_from
		var receiver_id := parts[1] if parts[0] == sender_id else (parts[0] if parts[1] == sender_id else "")
		if receiver_id == "":
			continue
		var sender: EvoTypes.Deme = state.demes[sender_id]
		var receiver: EvoTypes.Deme = state.demes[receiver_id]
		var hex_pair := _closest_urban_hex_pair(r, state, sender, receiver)
		if not r._hex_centers.has(hex_pair[0]) or not r._hex_centers.has(hex_pair[1]):
			continue

		var p_from: Vector2 = to_screen * (r._hex_centers[hex_pair[0]] as Vector2)
		var p_to: Vector2 = to_screen * (r._hex_centers[hex_pair[1]] as Vector2)
		var diff := p_to - p_from
		var dist := diff.length()
		if dist < 8.0:
			continue
		var dir := diff / dist
		var s_pt := p_from + dir * minf(22.0, dist * 0.16)
		var e_pt := p_to - dir * minf(24.0, dist * 0.18)
		var ctrl := EvoEventFxRenderer.arc_control_point(s_pt, e_pt, hex_pair[0], hex_pair[1], 0.24)
		var vis := _proposal_visuals(rel.proposal_kind)
		var arc_col: Color = vis["color"]
		arc_col.a = 0.88
		_draw_dotted_bezier_arc(ci, s_pt, ctrl, e_pt, arc_col, 2.4, phase, true)


static func _draw_pending_proposal_bubbles(r: Node2D) -> void:
	var state: EvoTypes.WorldState = r.world_state
	if state.relations.is_empty():
		return
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var font := EvoUiStyle.get_ui_font()
	var bob := sin(r._anim_time * 4.2) * 2.0
	var slot_by_receiver: Dictionary = {}

	for pk_var in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk_var]
		if rel.proposal_kind not in ["pact", "union", "tribute"] or rel.proposal_from == "":
			continue
		var parts := str(pk_var).split("__")
		if parts.size() != 2 or not state.demes.has(parts[0]) or not state.demes.has(parts[1]):
			continue
		var sender_id := rel.proposal_from
		var receiver_id := parts[1] if parts[0] == sender_id else (parts[0] if parts[1] == sender_id else "")
		if receiver_id == "":
			continue
		var receiver: EvoTypes.Deme = state.demes[receiver_id]
		if not r._hex_centers.has(receiver.hex_id):
			continue

		var vis := _proposal_visuals(rel.proposal_kind)
		var col: Color = vis["color"]
		var bubble_text := str(vis["bubble"])
		var recv_slot: int = int(slot_by_receiver[receiver_id]) if slot_by_receiver.has(receiver_id) else 0
		slot_by_receiver[receiver_id] = recv_slot + 1

		var recv_screen: Vector2 = to_screen * (r._hex_centers[receiver.hex_id] as Vector2)
		var bubble_center := recv_screen + Vector2(34.0 + float(recv_slot) * 38.0, -34.0 + bob)
		var bw := 34.0
		var bh := 20.0
		var rect := Rect2(bubble_center.x - bw * 0.5, bubble_center.y - bh * 0.5, bw, bh)

		var tail_tip := Vector2(rect.position.x - 5.0, rect.end.y - 3.0)
		var tail_pts := PackedVector2Array([
			tail_tip,
			Vector2(rect.position.x + 1.0, rect.end.y - 9.0),
			Vector2(rect.position.x + 6.0, rect.end.y - 1.0)
		])
		ci.draw_rect(Rect2(rect.position + Vector2(0.0, 2.0), rect.size), Color(0.0, 0.0, 0.0, 0.40), true)
		ci.draw_colored_polygon(tail_pts, col)
		ci.draw_rect(rect, Color(0.10, 0.06, 0.03, 0.95), true)
		ci.draw_rect(rect, col, false, 1.6)
		ci.draw_string(
			font,
			Vector2(rect.position.x, rect.position.y + 14.0),
			bubble_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			bw,
			11,
			Color("#fffbeb")
		)
		r._deme_hit_rects.append({
			"rect": rect.grow(2.0),
			"deme_id": receiver.id,
			"hex_id": receiver.hex_id
		})


static func _draw_relational_focus_overlay(r: Node2D) -> void:
	var focus_id: String = r.hovered_deme_id if r.hovered_deme_id != "" else r.selected_deme_id
	var state: EvoTypes.WorldState = r.world_state
	if focus_id == "" or not state.demes.has(focus_id):
		return

	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var font := EvoUiStyle.get_ui_font()
	var focus_deme: EvoTypes.Deme = state.demes[focus_id]
	var strat_vis := _resolve_deme_strategy_visuals(state, focus_deme, r.lang)
	var faction_col: Color = strat_vis["color"]
	var has_cap: bool = r._hex_centers.has(focus_deme.hex_id)
	var cap_screen: Vector2 = (to_screen * (r._hex_centers[focus_deme.hex_id] as Vector2)) if has_cap else Vector2.ZERO

	# 1. Rural hexes owned by focus_deme: faction corner brackets + faint tether
	var corner_col := faction_col.lightened(0.24)
	corner_col.a = 0.88
	var tether_col := faction_col.lightened(0.18)
	tether_col.a = 0.34
	for hex_id in r._rural_cell_ids:
		if not state.cells.has(hex_id) or not r._hex_polys.has(hex_id) or not r._hex_centers.has(hex_id):
			continue
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		if cell.owner_deme_id != focus_id or not cell.deme_ids.is_empty():
			continue
		var center: Vector2 = r._hex_centers[hex_id]
		var top_pts: PackedVector2Array = r._hex_polys[hex_id]
		var bracket_lines := PackedVector2Array()
		for v_i in range(6):
			var c_cur: Vector2 = to_screen * center.lerp(top_pts[v_i], 0.90)
			var c_prev: Vector2 = to_screen * center.lerp(top_pts[(v_i + 5) % 6], 0.90)
			var c_next: Vector2 = to_screen * center.lerp(top_pts[(v_i + 1) % 6], 0.90)
			bracket_lines.append(c_cur)
			bracket_lines.append(c_cur.lerp(c_prev, 0.24))
			bracket_lines.append(c_cur)
			bracket_lines.append(c_cur.lerp(c_next, 0.24))
		ci.draw_multiline(bracket_lines, corner_col, 2.0)

		if has_cap:
			var rural_screen: Vector2 = to_screen * center
			var diff_r := cap_screen - rural_screen
			var dist_r := diff_r.length()
			if dist_r > 18.0:
				var dir_r := diff_r / dist_r
				_draw_dashed_screen_line(
					ci,
					rural_screen + dir_r * minf(16.0, dist_r * 0.18),
					cap_screen - dir_r * minf(22.0, dist_r * 0.22),
					tether_col,
					1.4
				)

	# 2. Diplomatic arcs toward demes with active pact, feud, vassalage, truce, or non-neutral trust
	if r.active_lens != "diplomacy":
		for pk_var in state.relations.keys():
			var partner_id := EvoTypes.pair_partner(str(pk_var), focus_id)
			if partner_id == "" or not state.demes.has(partner_id):
				continue
			var rel: EvoTypes.Relation = state.relations[pk_var]
			var partner: EvoTypes.Deme = state.demes[partner_id]
			var has_status := rel.pact_turns > 0 or rel.feud_turns > 0 or rel.truce_turns > 0 or (rel.vassal_of != "" and rel.vassal_turns > 0)
			if not has_status and absf(rel.trust) < 0.12:
				continue
			_draw_relation_arc(r, ci, to_screen, font, focus_deme, partner, rel, 0.88)

	# 3. Focused intention arc when global intentions overlay is toggled off
	if not _show_intentions:
		var chosen: Dictionary = focus_deme.chosen_action
		var target_str := str(chosen["target"]) if chosen.has("target") else ""
		var act_type := str(chosen["type"]) if chosen.has("type") else ""
		if target_str != "" and act_type != "" and act_type != "none":
			var pair := _resolve_action_endpoints(r, state, focus_deme, target_str)
			if pair[1] != "" and pair[0] != pair[1] and r._hex_centers.has(pair[0]) and r._hex_centers.has(pair[1]):
				var p_from: Vector2 = to_screen * (r._hex_centers[pair[0]] as Vector2)
				var p_to: Vector2 = to_screen * (r._hex_centers[pair[1]] as Vector2)
				var diff_i := p_to - p_from
				var dist_i := diff_i.length()
				if dist_i >= 8.0:
					var dir_i := diff_i / dist_i
					var s_i := p_from + dir_i * minf(22.0, dist_i * 0.16)
					var e_i := p_to - dir_i * minf(24.0, dist_i * 0.18)
					var ctrl_i := EvoEventFxRenderer.arc_control_point(s_i, e_i, pair[0], pair[1], 0.30)
					var int_col := _intention_color(act_type)
					int_col.a = 0.94
					var apex := _draw_dotted_bezier_arc(ci, s_i, ctrl_i, e_i, int_col, 2.4, 0.0, true)
					var act_label := "%s %s" % [EvoEventFxRenderer.get_event_glyph(act_type), decision_label(state, r.lang, act_type)]
					_draw_compact_tag_pill(ci, font, apex + Vector2(0.0, -4.0), act_label, int_col, Color("#fffbeb"), 10)


static func _draw_relation_arc(
	r: Node2D,
	ci: CanvasItem,
	to_screen: Transform2D,
	font: Font,
	d_a: EvoTypes.Deme,
	d_b: EvoTypes.Deme,
	rel: EvoTypes.Relation,
	alpha: float
) -> void:
	var state: EvoTypes.WorldState = r.world_state
	var hex_pair := _closest_urban_hex_pair(r, state, d_a, d_b)
	if not r._hex_centers.has(hex_pair[0]) or not r._hex_centers.has(hex_pair[1]):
		return
	var p_a: Vector2 = to_screen * (r._hex_centers[hex_pair[0]] as Vector2)
	var p_b: Vector2 = to_screen * (r._hex_centers[hex_pair[1]] as Vector2)
	var diff := p_b - p_a
	var dist := diff.length()
	if dist < 8.0:
		return
	var dir := diff / dist
	var s_pt := p_a + dir * minf(20.0, dist * 0.15)
	var e_pt := p_b - dir * minf(20.0, dist * 0.15)
	var ctrl := EvoEventFxRenderer.arc_control_point(s_pt, e_pt, hex_pair[0], hex_pair[1], 0.20)

	var mid_pt: Vector2
	var pill_col: Color
	var tag_str: String

	if rel.pact_turns > 0:
		pill_col = Color("#10b981")
		pill_col.a = alpha
		mid_pt = _draw_double_bezier_arc(ci, s_pt, ctrl, e_pt, pill_col, 2.5)
		tag_str = "%+.2f 🤝 %dt" % [rel.trust, rel.pact_turns]
	elif rel.feud_turns > 0:
		pill_col = Color("#ef4444")
		pill_col.a = alpha
		mid_pt = _draw_jagged_bezier_arc(ci, s_pt, ctrl, e_pt, pill_col, 2.6)
		tag_str = "%+.2f ⚔ %dt" % [rel.trust, rel.feud_turns]
	elif rel.vassal_of != "" and rel.vassal_turns > 0:
		pill_col = Color("#c084fc")
		pill_col.a = alpha
		var vassal_is_a := (rel.vassal_of == d_b.id)
		var v_from := s_pt if vassal_is_a else e_pt
		var v_to := e_pt if vassal_is_a else s_pt
		mid_pt = _draw_solid_bezier_arc(ci, v_from, ctrl, v_to, pill_col, 2.8, true)
		tag_str = "👑 %dt" % rel.vassal_turns
	elif rel.truce_turns > 0:
		pill_col = Color("#f59e0b")
		pill_col.a = alpha
		mid_pt = _draw_dotted_bezier_arc(ci, s_pt, ctrl, e_pt, pill_col, 2.2, 0.0, false)
		tag_str = "🏳 %dt" % rel.truce_turns
	else:
		pill_col = _trust_color(rel.trust)
		pill_col.a = alpha * 0.85
		mid_pt = _draw_solid_bezier_arc(ci, s_pt, ctrl, e_pt, pill_col, 2.0, false)
		tag_str = "%+.2f" % rel.trust

	_draw_compact_tag_pill(ci, font, mid_pt, tag_str, pill_col, Color("#fef3c7"), 10, alpha)


static func _draw_lens_icon_pill(
	ci: CanvasItem,
	font: Font,
	pos: Vector2,
	icon_name: String,
	text_str: String,
	border_col: Color
) -> void:
	var txt_w := font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x if text_str != "" else 0.0
	var pill_w := maxf(44.0, txt_w + 26.0) if text_str != "" else 22.0
	var pill_h := 19.0
	var rect := Rect2(pos.x - pill_w * 0.5, pos.y - pill_h * 0.5, pill_w, pill_h)
	ci.draw_rect(Rect2(rect.position + Vector2(0.0, 1.5), rect.size), Color(0.0, 0.0, 0.0, 0.34), true)
	ci.draw_rect(rect, Color(0.10, 0.06, 0.03, 0.94), true)
	ci.draw_rect(rect, border_col, false, 1.5)
	var tex: ImageTexture = EvoPixelArtGen.get_texture(icon_name)
	ci.draw_texture_rect(
		tex,
		Rect2(rect.position + Vector2(3.0, 2.5), Vector2(14.0, 14.0)),
		false
	)
	if text_str != "":
		ci.draw_string(
			font,
			Vector2(rect.position.x + 20.0, rect.position.y + 13.5),
			text_str,
			HORIZONTAL_ALIGNMENT_LEFT,
			pill_w - 22.0,
			10,
			Color("#fef3c7")
		)


static func _resolve_cell_owner_deme(state: EvoTypes.WorldState, cell: EvoTypes.HexCell) -> EvoTypes.Deme:
	if not cell.deme_ids.is_empty() and state.demes.has(cell.deme_ids[0]):
		return state.demes[cell.deme_ids[0]]
	if (cell.land_use == "crops" or cell.land_use == "pasture") and cell.owner_deme_id != "" and state.demes.has(cell.owner_deme_id):
		return state.demes[cell.owner_deme_id]
	return null


static func _ensure_territory_border_cache(r: Node2D, state: EvoTypes.WorldState) -> void:
	var sig: Array = [state.get_instance_id(), state.generation, state.demes.size(), r._built_yaw, r._built_pitch]
	if _territory_cache_sig == sig and not _territory_border_cache.is_empty():
		return
	_territory_cache_sig = sig
	_territory_border_cache.clear()
	for hex_id in state.cells.keys():
		if not r._hex_polys.has(hex_id) or not r._hex_centers.has(hex_id):
			continue
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		if r._is_water(cell):
			continue
		var owner := _resolve_cell_owner_deme(state, cell)
		if owner == null:
			continue
		var owner_slot := owner.faction_slot if owner.faction_slot != "" else ("B" if EvoTypes._is_side_b_deme(state, owner) else "A")
		var strat_col := EvoPropFloraRenderer.resolve_deme_strategy_color(state, owner).lightened(0.18)
		var center: Vector2 = r._hex_centers[hex_id]
		var top_pts: PackedVector2Array = r._hex_polys[hex_id]
		for e in range(6):
			var nb_id: String = r._neighbor_id(cell, EDGE_DIR_MAP[e])
			var same_domain := false
			if state.cells.has(nb_id):
				var nb_cell: EvoTypes.HexCell = state.cells[nb_id]
				if not r._is_water(nb_cell):
					var nb_owner := _resolve_cell_owner_deme(state, nb_cell)
					if nb_owner != null:
						var nb_slot := nb_owner.faction_slot if nb_owner.faction_slot != "" else ("B" if EvoTypes._is_side_b_deme(state, nb_owner) else "A")
						same_domain = (nb_slot == owner_slot and nb_owner.strategy_id == owner.strategy_id)
			if not same_domain:
				_territory_border_cache.append({
					"a": center.lerp(top_pts[e], 0.94),
					"b": center.lerp(top_pts[(e + 1) % 6], 0.94),
					"color": strat_col
				})


static func _draw_active_lens_overlay(r: Node2D) -> void:
	var lens: String = r.active_lens
	if lens == "biome":
		return
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var state: EvoTypes.WorldState = r.world_state
	var font := EvoUiStyle.get_ui_font()
	var zoom_val: float = r.camera.zoom_level if r.camera != null else 1.0
	var inv_zoom: float = clampf(1.0 / maxf(0.05, zoom_val), 0.8, 3.2)

	if lens == "diplomacy":
		# 1. Multi-hex walled union links
		for d: EvoTypes.Deme in state.demes.values():
			if not d.is_multi_hex():
				continue
			var n_urb := d.urban_hex_ids.size()
			for i in range(n_urb):
				var h_a := d.urban_hex_ids[i]
				if not state.cells.has(h_a) or not r._hex_centers.has(h_a):
					continue
				var c_a: EvoTypes.HexCell = state.cells[h_a]
				for j in range(i + 1, n_urb):
					var h_b := d.urban_hex_ids[j]
					if not state.cells.has(h_b) or not r._hex_centers.has(h_b):
						continue
					var c_b: EvoTypes.HexCell = state.cells[h_b]
					if HexMath.hex_distance(c_a.q, c_a.r, c_b.q, c_b.r) != 1:
						continue
					var p_a: Vector2 = to_screen * (r._hex_centers[h_a] as Vector2)
					var p_b: Vector2 = to_screen * (r._hex_centers[h_b] as Vector2)
					var diff := p_b - p_a
					var perp := Vector2(-diff.y, diff.x).normalized() if diff.length() > 1.0 else Vector2.UP
					ci.draw_line(p_a, p_b, Color(0.08, 0.04, 0.02, 0.75), 9.0)
					ci.draw_line(p_a + perp * 2.5, p_b + perp * 2.5, Color("#fbbf24"), 2.6)
					ci.draw_line(p_a - perp * 2.5, p_b - perp * 2.5, Color("#fbbf24"), 2.6)
					_draw_lens_icon_pill(ci, font, (p_a + p_b) * 0.5, "icon_merge", "", Color("#fbbf24"))

		# 2. Curved trust/status arcs for ALL pairs in social contact or with active relation state
		var drawn_pairs: Dictionary = {}
		var deme_ids := state.demes.keys()
		for i in range(deme_ids.size()):
			var d_a: EvoTypes.Deme = state.demes[deme_ids[i]]
			for j in range(i + 1, deme_ids.size()):
				var d_b: EvoTypes.Deme = state.demes[deme_ids[j]]
				var pk := EvoTypes.make_pair_key(d_a.id, d_b.id)
				var has_rel := state.relations.has(pk)
				var in_contact := EvoActionMenu.has_social_contact(d_a, d_b, state)
				if not in_contact and not has_rel:
					continue
				var rel: EvoTypes.Relation = state.relations[pk] if has_rel else EvoTypes.Relation.new()
				if not in_contact and rel.pact_turns <= 0 and rel.feud_turns <= 0 and rel.truce_turns <= 0 and rel.vassal_turns <= 0 and absf(rel.trust) < 0.05:
					continue
				drawn_pairs[pk] = true
				_draw_relation_arc(r, ci, to_screen, font, d_a, d_b, rel, 0.92)

		# 3. Directional offset curved flow arrows (including trade, aid, colonize, revolt, vassal)
		for flow in state.active_flows:
			if not r._hex_centers.has(flow.from_hex_id) or not r._hex_centers.has(flow.to_hex_id):
				continue
			if flow.from_hex_id == flow.to_hex_id:
				continue
			var ft := flow.flow_type
			if ft in ["rural_farm", "merge", "pact"]:
				continue
			var p_a: Vector2 = to_screen * (r._hex_centers[flow.from_hex_id] as Vector2)
			var p_b: Vector2 = to_screen * (r._hex_centers[flow.to_hex_id] as Vector2)
			var diff := p_b - p_a
			var dist := diff.length()
			if dist < 8.0:
				continue
			var dir := diff / dist
			var s_pt := p_a + dir * minf(24.0, dist * 0.20)
			var e_pt := p_b - dir * minf(28.0, dist * 0.22)
			var ctrl := EvoEventFxRenderer.arc_control_point(s_pt, e_pt, flow.from_hex_id, flow.to_hex_id, 0.28)
			var col := EvoEventFxRenderer.get_event_color(ft)
			col.a = 0.90
			_draw_solid_bezier_arc(ci, s_pt, ctrl, e_pt, col, 3.0, true)
			var med_pos := EvoEventFxRenderer.sample_bezier(s_pt, ctrl, e_pt, 0.34)
			var icon_name := EvoEventFxRenderer.get_event_icon_name(ft)
			EvoEventFxRenderer._draw_icon_medallion(ci, med_pos, icon_name, col, 0.92, 9.5)

	elif lens == "health":
		var pulse := 0.65 + 0.35 * sin(r._anim_time * 6.0)
		for village in r._villages:
			var deme: EvoTypes.Deme = village["deme"]
			var hex_id: String = village["hex_id"]
			if not r._hex_polys.has(hex_id) or not r._hex_centers.has(hex_id):
				continue
			var center: Vector2 = r._hex_centers[hex_id]
			var top_pts: PackedVector2Array = r._hex_polys[hex_id]
			var ring_pts := PackedVector2Array()
			ring_pts.resize(7)
			for i in range(7):
				ring_pts[i] = to_screen * center.lerp(top_pts[i % 6], 0.82)
			var screen_center: Vector2 = to_screen * center
			if deme.infection_turns > 0:
				var inf_col := Color(0.52, 0.80, 0.09, 0.88 * pulse)
				ci.draw_polyline(ring_pts, inf_col, 4.5 * sqrt(inv_zoom))
				if bool(village["is_capital"]):
					_draw_lens_icon_pill(
						ci,
						font,
						screen_center + Vector2(0.0, -34.0),
						"icon_epidemic",
						"%dt" % deme.infection_turns,
						Color("#84cc16")
					)
			elif deme.immunity_turns > 0:
				ci.draw_polyline(ring_pts, Color("#06b6d4"), 3.2 * sqrt(inv_zoom))
				if bool(village["is_capital"]):
					_draw_lens_icon_pill(
						ci,
						font,
						screen_center + Vector2(0.0, -34.0),
						"icon_immune",
						"%dt" % deme.immunity_turns,
						Color("#06b6d4")
					)
			elif deme.salubrity < 0.45:
				ci.draw_polyline(ring_pts, Color("#f59e0b"), 3.0 * sqrt(inv_zoom))

	elif lens == "territory":
		_ensure_territory_border_cache(r, state)
		var out_w := 6.4 * sqrt(inv_zoom)
		var in_w := 3.8 * sqrt(inv_zoom)
		for seg in _territory_border_cache:
			var c0: Vector2 = to_screen * (seg["a"] as Vector2)
			var c1: Vector2 = to_screen * (seg["b"] as Vector2)
			ci.draw_line(c0, c1, Color("#23150c"), out_w)
			ci.draw_line(c0, c1, seg["color"] as Color, in_w)

	elif lens == "food":
		var is_macro := zoom_val < 0.30
		for village in r._villages:
			if not bool(village["is_capital"]):
				continue
			var deme: EvoTypes.Deme = village["deme"]
			var v_pos: Vector2 = village["pos"]
			var foot_pos: Vector2 = (to_screen * (v_pos + Vector2(0.0, 54.0))) + Vector2(0.0, 8.0 if is_macro else 0.0)
			var ratio := (deme.last_food_intake / maxf(1.0, deme.last_food_need)) if deme.last_food_need > 0.0 else 1.0
			var pct := int(round(clampf(ratio, 0.0, 2.5) * 100.0))
			var col := Color("#10b981") if pct >= 100 else (Color("#f59e0b") if pct >= 75 else Color("#ef4444"))
			_draw_lens_icon_pill(ci, font, foot_pos + Vector2(0.0, -40.0), "icon_forage", "%d%%" % pct, col)

		for hex_id in r._rural_cell_ids:
			if not state.cells.has(hex_id) or not r._hex_centers.has(hex_id):
				continue
			var cell: EvoTypes.HexCell = state.cells[hex_id]
			var screen_center: Vector2 = to_screen * (r._hex_centers[hex_id] as Vector2)
			var icon_name := "icon_forage" if cell.land_use == "crops" else "icon_cooperate"
			var col := Color("#eab308") if cell.land_use == "crops" else Color("#10b981")
			_draw_lens_icon_pill(ci, font, screen_center + Vector2(0.0, 26.0), icon_name, "", col)


static func _build_vassal_flags(state: EvoTypes.WorldState) -> Dictionary:
	var flags: Dictionary = {} # deme_id -> "vassal" | "overlord"
	for pk_var in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk_var]
		if rel.vassal_of == "" or rel.vassal_turns <= 0:
			continue
		var parts := str(pk_var).split("__")
		if parts.size() != 2:
			continue
		var vassal_id := parts[1] if parts[0] == rel.vassal_of else parts[0]
		flags[vassal_id] = "vassal"
		if not flags.has(rel.vassal_of):
			flags[rel.vassal_of] = "overlord"
	return flags


static func _draw_deme_billboards(r: Node2D) -> void:
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var zoom_val: float = r.camera.zoom_level if r.camera != null else 1.0
	var is_macro: bool = zoom_val < 0.30
	var inv_zoom: float = clampf(1.0 / maxf(0.05, zoom_val), 0.8, 3.2)
	var vp_size := r.get_viewport_rect().size if r.is_inside_tree() else Vector2(1600.0, 960.0)
	var screen_cull_rect := Rect2(Vector2(-240.0, -200.0), vp_size + Vector2(480.0, 400.0))
	var vassal_flags := _build_vassal_flags(r.world_state)
	var eval_pending := EvoDecisionModel.has_pending_jobs()

	_draw_rural_territory_overlays(r, to_screen, screen_cull_rect)

	for village in r._villages:
		var v_pos: Vector2 = village["pos"]
		var screen_pos: Vector2 = to_screen * v_pos
		if not screen_cull_rect.has_point(screen_pos):
			continue
		var deme: EvoTypes.Deme = village["deme"]
		var hex_id: String = village["hex_id"]
		var is_dimmed: bool = village["is_dimmed"]
		var alpha := 0.48 if is_dimmed else 0.96
		var strat_vis: Dictionary = village["strat_visuals"]
		var strat_color: Color = strat_vis["color"]

		_draw_hex_strategy_ring(r, hex_id, screen_pos, strat_color, alpha)

		var is_merged: bool = deme.merged_count > 0 or deme.is_multi_hex()
		var plinth_r: float = (58.0 if is_merged else 52.0) * zoom_val
		var plaza_screen: Vector2 = to_screen * (v_pos + Vector2(0.0, 8.0))
		var modulate_col: Color = village["modulate"]
		if bool(village["in_siege"]) or deme.under_siege_turns > 0:
			var siege_pulse := 0.65 + 0.35 * sin(r._anim_time * 6.5)
			var siege_r := plinth_r + 12.5 * zoom_val
			draw_ellipse_outline(
				ci,
				plaza_screen,
				siege_r,
				siege_r * 0.58,
				Color(0.98, 0.32, 0.12, 0.88 * siege_pulse) * modulate_col,
				3.4 * sqrt(inv_zoom)
			)
		if deme.id == r.selected_deme_id:
			var sel_r := plinth_r + 11.0 * zoom_val
			draw_ellipse_outline(ci, plaza_screen, sel_r, sel_r * 0.58, C_SELECTION, 4.2 * sqrt(inv_zoom))
		elif deme.id == r.hovered_deme_id:
			var hov_r := plinth_r + 9.5 * zoom_val
			draw_ellipse_outline(ci, plaza_screen, hov_r, hov_r * 0.58, Color(1.0, 0.92, 0.68, 0.88), 2.8 * sqrt(inv_zoom))

		var raw_bldg_rect: Rect2 = to_screen * (village["hit_rect"] as Rect2)
		var min_center_rect := Rect2(screen_pos - Vector2(26.0, 26.0), Vector2(52.0, 52.0))
		r._deme_hit_rects.append({
			"rect": raw_bldg_rect.merge(min_center_rect),
			"deme_id": deme.id,
			"hex_id": hex_id
		})

		if bool(village["is_capital"]):
			var foot_pos: Vector2 = (to_screen * (v_pos + Vector2(0.0, 54.0))) + Vector2(0.0, 8.0 if is_macro else 0.0)
			draw_village_billboard(r, village, foot_pos, str(vassal_flags.get(deme.id, "")), eval_pending)


static func _draw_rural_territory_overlays(r: Node2D, to_screen: Transform2D, screen_cull_rect: Rect2) -> void:
	var ci: Node2D = r._overlay_layer
	var state: EvoTypes.WorldState = r.world_state
	var font := EvoUiStyle.get_ui_font()
	for hex_id in r._rural_cell_ids:
		if not state.cells.has(hex_id) or not r._hex_centers.has(hex_id) or not r._hex_polys.has(hex_id):
			continue
		var cell: EvoTypes.HexCell = state.cells[hex_id]
		if not cell.deme_ids.is_empty() or not (cell.land_use in ["crops", "pasture"]) or cell.owner_deme_id == "":
			continue
		var center: Vector2 = r._hex_centers[hex_id]
		var screen_pos: Vector2 = to_screen * center
		if not screen_cull_rect.has_point(screen_pos):
			continue
		var owner_deme: EvoTypes.Deme
		var strat_color: Color
		if r._village_by_deme_id.has(cell.owner_deme_id):
			var owner_village: Dictionary = r._village_by_deme_id[cell.owner_deme_id]
			owner_deme = owner_village["deme"]
			strat_color = owner_village["strat_color"]
		elif state.demes.has(cell.owner_deme_id):
			owner_deme = state.demes[cell.owner_deme_id]
			strat_color = _resolve_deme_strategy_visuals(state, owner_deme, r.lang)["color"]
		else:
			continue
		var top_pts: PackedVector2Array = r._hex_polys[hex_id]
		var border_pts := PackedVector2Array()
		border_pts.resize(7)
		for i in range(7):
			border_pts[i] = to_screen * center.lerp(top_pts[i % 6], 0.86)
		var ring_col := strat_color
		ring_col.a = 0.34
		ci.draw_polyline(border_pts, ring_col, 1.5)

		if hex_id == r.selected_hex_id or hex_id == r.hovered_hex_id:
			var tag_str := _short_deme_name(owner_deme)
			var txt_w := font.get_string_size(tag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var pill_w := maxf(76.0, txt_w + 26.0)
			var pill_h := 18.0
			var pill_rect := Rect2(screen_pos.x - pill_w * 0.5, screen_pos.y - 30.0, pill_w, pill_h)
			ci.draw_rect(pill_rect, Color(0.11, 0.07, 0.04, 0.88), true)
			ci.draw_rect(pill_rect, strat_color, false, 1.4)
			var icon_name := "icon_forage" if cell.land_use == "crops" else "icon_cooperate"
			var icon_tex: ImageTexture = EvoPixelArtGen.get_texture(icon_name)
			ci.draw_texture_rect(
				icon_tex,
				Rect2(pill_rect.position + Vector2(3.0, 2.0), Vector2(14.0, 14.0)),
				false
			)
			ci.draw_string(
				font,
				Vector2(pill_rect.position.x + 20.0, pill_rect.position.y + 13.0),
				tag_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				pill_w - 23.0,
				10,
				Color("#fef3c7")
			)


static func _draw_hex_strategy_ring(
	r: Node2D,
	hex_id: String,
	screen_pos: Vector2,
	strat_color: Color,
	alpha: float
) -> void:
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	if r._hex_polys.has(hex_id) and r._hex_centers.has(hex_id):
		var top_pts: PackedVector2Array = r._hex_polys[hex_id]
		var center: Vector2 = r._hex_centers[hex_id]
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		for i in range(7):
			var corner := top_pts[i % 6]
			outer_pts.append(to_screen * center.lerp(corner, 0.90))
			inner_pts.append(to_screen * center.lerp(corner, 0.84))
		var glow_col := strat_color
		glow_col.a = 0.24 * alpha
		ci.draw_polyline(outer_pts, glow_col, 5.0)
		var ring_col := strat_color.lightened(0.15)
		ring_col.a = 0.72 * alpha
		ci.draw_polyline(outer_pts, ring_col, 2.2)
		var crest_col := strat_color
		crest_col.a = 0.34 * alpha
		ci.draw_polyline(inner_pts, crest_col, 1.4)
	else:
		var fallback_col := strat_color
		fallback_col.a = 0.65 * alpha
		draw_ellipse_outline(ci, screen_pos, 64.0, 37.0, fallback_col, 2.2)


static func _short_posture_text(posture: String, lang: String) -> String:
	var is_en := lang == "en"
	match posture:
		"patrol_fields":
			return "🛡 Patrol" if is_en else "🛡 Patrulla"
		"mobilized_garrison":
			return "⚔ Garrison" if is_en else "⚔ Guarnición"
	return "🌾 Open" if is_en else "🌾 Abierta"


static func _compact_traits_summary(state: EvoTypes.WorldState, deme: EvoTypes.Deme, lang: String) -> String:
	var bio_n := deme.biological_trait_ids.size()
	var cul_n := deme.cultural_trait_ids.size()
	var summary := "🧬%d 🔥%d" % [bio_n, cul_n]
	var labels: Array[String] = []
	var combined := deme.cultural_trait_ids + deme.biological_trait_ids
	for tid in combined:
		if state.traits_catalog.has(tid):
			var full_name := EvoI18n.trait_name(lang, state.traits_catalog[tid])
			var word := full_name.split(" ")[0]
			if word.length() > 11:
				word = word.substr(0, 10) + "…"
			labels.append(word)
			if labels.size() >= 2:
				break
	if not labels.is_empty():
		summary += " · " + ", ".join(labels)
	return summary


static func _collect_crisis_pips(village: Dictionary, deme: EvoTypes.Deme, vassal_role: String) -> Array[Dictionary]:
	var pips: Array[Dictionary] = []
	if deme.under_siege_turns > 0 or bool(village["in_siege"]):
		pips.append({"glyph": "🔥", "col": Color("#ef4444")})
	if deme.infection_turns > 0:
		pips.append({"glyph": "☣", "col": Color("#84cc16")})
	if deme.get_vital_status() == "starving":
		pips.append({"glyph": "🌾!", "col": Color("#f59e0b")})
	if vassal_role == "vassal":
		pips.append({"glyph": "👑", "col": Color("#c084fc")})
	if deme.defense_posture == "mobilized_garrison":
		pips.append({"glyph": "⚔", "col": Color("#f97316")})
	elif deme.defense_posture == "patrol_fields":
		pips.append({"glyph": "🛡", "col": Color("#38bdf8")})
	return pips


static func draw_village_billboard(
	r: Node2D,
	village: Dictionary,
	pos: Vector2,
	vassal_role: String = "",
	eval_pending: bool = false
) -> void:
	var ci: Node2D = r._overlay_layer
	var state: EvoTypes.WorldState = r.world_state
	var deme: EvoTypes.Deme = village["deme"]
	var is_dimmed: bool = village["is_dimmed"]
	var font := EvoUiStyle.get_ui_font()
	var zoom_val: float = r.camera.zoom_level if r.camera != null else 1.0
	var is_macro: bool = zoom_val < 0.30

	var strat_vis: Dictionary = village["strat_visuals"]
	var strat_color: Color = strat_vis["color"]
	var strat_icon: String = str(strat_vis["icon"])
	var disp_pop: int = roundi(float(_display_pop[deme.id])) if _display_pop.has(deme.id) else deme.population

	var is_selected: bool = deme.id == r.selected_deme_id
	var is_hovered: bool = deme.id == r.hovered_deme_id
	var is_highlighted: bool = r.highlighted_lineage_id != "" and deme.lineage_id == r.highlighted_lineage_id
	var alpha := 0.48 if is_dimmed else 0.96

	var tier_roman := deme.get_village_roman()
	var main_text := "%s %d" % [strat_icon, disp_pop] if is_macro else "%s · %d" % [_short_deme_name(deme), disp_pop]
	var font_sz := 10 if is_macro else 11
	var shield_w := 16.0 if is_macro else 34.0
	var txt_w := font.get_string_size(main_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
	var badge_w := shield_w + maxf(46.0 if is_macro else 84.0, txt_w + 14.0)
	var badge_h := 20.0 if is_macro else 24.0
	var rect := Rect2(pos.x - badge_w * 0.5, pos.y - badge_h * 0.5, badge_w, badge_h)

	if is_selected or is_hovered or is_highlighted:
		var glow_col := C_SELECTION if is_selected else strat_color.lightened(0.30)
		glow_col.a = 0.45 * alpha
		ci.draw_rect(rect.grow(2.0), glow_col, false, 2.0)

	# Drop shadow + dark wood base
	ci.draw_rect(Rect2(rect.position + Vector2(0.0, 2.5), rect.size), Color(0.0, 0.0, 0.0, 0.42 * alpha), true)
	ci.draw_rect(rect, Color(0.10, 0.06, 0.04, 0.94 * alpha), true)

	# Left heraldic crest [Strategy Color + Strategy Icon + Roman Tier]
	var shield_rect := Rect2(rect.position, Vector2(shield_w, badge_h))
	var shield_fill := strat_color.darkened(0.18)
	shield_fill.a = 0.96 * alpha
	ci.draw_rect(shield_rect, shield_fill, true)
	var crest_top := strat_color.lightened(0.10)
	crest_top.a = 0.45 * alpha
	ci.draw_rect(Rect2(shield_rect.position, Vector2(shield_w, badge_h * 0.46)), crest_top, true)
	if deme.secondary_color != "":
		var sec_col := Color.from_string(deme.secondary_color, strat_color)
		sec_col.a = 0.78 * alpha
		ci.draw_rect(Rect2(shield_rect.position.x, shield_rect.end.y - 4.0, shield_w, 4.0), sec_col, true)

	var shield_border := strat_color.lightened(0.18)
	var shield_border_w := 1.4
	if deme.defense_tier == 1:
		shield_border = Color("#b45309")
		shield_border_w = 1.8
	elif deme.defense_tier == 2:
		shield_border = Color("#cbd5e1")
		shield_border_w = 2.0
	elif deme.defense_tier >= 3:
		shield_border = Color("#fbbf24")
		shield_border_w = 2.4
	shield_border.a = alpha
	ci.draw_rect(shield_rect, shield_border, false, shield_border_w)

	var crest_txt := tier_roman if is_macro else ("%s%s" % [strat_icon, tier_roman])
	ci.draw_string(
		font,
		Vector2(shield_rect.position.x, shield_rect.position.y + (13.5 if is_macro else 15.5)),
		crest_txt,
		HORIZONTAL_ALIGNMENT_CENTER,
		shield_w,
		9 if is_macro else 10,
		Color(1.0, 0.98, 0.92, alpha)
	)

	# Center label: Unique Short Name · Pop (or Icon Pop at macro zoom)
	var pop_col := Color("#fde047") if is_selected else Color("#fef3c7")
	pop_col.a = alpha
	ci.draw_string(
		font,
		Vector2(rect.position.x + shield_w + 6.0, rect.position.y + (13.5 if is_macro else 15.0)),
		main_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		badge_w - shield_w - 10.0,
		font_sz,
		pop_col
	)

	# Bottom 3 px micro-bar for reserves (left) and salubrity/health (right)
	var is_starving := deme.get_vital_status() == "starving"
	var bar_x := rect.position.x + shield_w + 1.0
	var bar_total_w := rect.end.x - bar_x - 1.0
	var bar_y := rect.end.y - 3.0
	var half_w := maxf(4.0, (bar_total_w - 2.0) * 0.5)

	var res_cap := maxf(45.0, float(deme.population) * 1.1)
	var res_ratio := clampf(deme.energy_reserves / res_cap, 0.06, 1.0)
	var res_col := Color("#ef4444") if is_starving else Color("#fbbf24")
	res_col.a = alpha
	ci.draw_rect(Rect2(bar_x, bar_y, half_w, 3.0), Color(0.0, 0.0, 0.0, 0.56 * alpha), true)
	ci.draw_rect(Rect2(bar_x, bar_y, half_w * res_ratio, 3.0), res_col, true)

	var sal_ratio := clampf(deme.salubrity, 0.06, 1.0)
	var sal_col := Color("#10b981") if deme.salubrity >= 0.70 else (Color("#f59e0b") if deme.salubrity >= 0.40 else Color("#ef4444"))
	if deme.infection_turns > 0:
		sal_col = Color("#84cc16")
	sal_col.a = alpha
	var sal_x := bar_x + half_w + 2.0
	ci.draw_rect(Rect2(sal_x, bar_y, half_w, 3.0), Color(0.0, 0.0, 0.0, 0.56 * alpha), true)
	ci.draw_rect(Rect2(sal_x, bar_y, half_w * sal_ratio, 3.0), sal_col, true)

	var border_col := (
		C_SELECTION
		if is_selected
		else (strat_color.lightened(0.35) if (is_hovered or is_highlighted) else strat_color)
	)
	border_col.a = alpha
	var border_w := 2.0 if is_selected else (1.7 if (is_hovered or is_highlighted) else 1.3)
	ci.draw_rect(rect, border_col, false, border_w)

	var hit_rect := rect

	# 2-Slot Action & Status Chip cleanly above the nameplate
	var chosen: Dictionary = deme.chosen_action
	var ext_type := str(chosen["type"]) if chosen.has("type") else "none"
	var ext_target := str(chosen["target"]) if chosen.has("target") else ""
	var act_type := ext_type if ext_type != "none" else deme.domestic_action
	var is_thinking := eval_pending and deme.last_confidence <= 0.001 and deme.last_reason == ""
	var crisis_pips := _collect_crisis_pips(village, deme, vassal_role)

	if not is_macro or not crisis_pips.is_empty():
		var chip_y := rect.position.y - 10.5
		var act_text := "⏳"
		var act_col := Color("#fbbf24")
		if not is_thinking:
			var glyph := EvoEventFxRenderer.get_event_glyph(act_type)
			var verb := decision_label(state, r.lang, act_type)
			var arrow_s := " →" if (ext_type != "none" and ext_target != "") else ""
			act_text = glyph if is_macro else ("%s %s%s" % [glyph, verb, arrow_s])
			act_col = _intention_color(act_type)
		var chip_rect := _draw_compact_tag_pill(ci, font, Vector2(pos.x, chip_y), act_text, act_col, Color("#fffbeb"), 9, alpha)
		hit_rect = hit_rect.merge(chip_rect)

		if not crisis_pips.is_empty():
			var pip_x := rect.end.x + 11.0
			for p_i in range(mini(3, crisis_pips.size())):
				var pip: Dictionary = crisis_pips[p_i]
				var p_col: Color = pip["col"]
				var p_rect := Rect2(pip_x - 9.0, rect.position.y + 2.0, 18.0, 18.0)
				ci.draw_rect(p_rect, Color(0.10, 0.06, 0.03, 0.94 * alpha), true)
				ci.draw_rect(p_rect, Color(p_col.r, p_col.g, p_col.b, alpha), false, 1.4)
				ci.draw_string(font, Vector2(p_rect.position.x, p_rect.position.y + 13.0), str(pip["glyph"]), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 10, Color(1, 1, 1, alpha))
				hit_rect = hit_rect.merge(p_rect)
				pip_x += 20.0

	if is_selected or is_hovered:
		var conf_str := ("⏳ " + EvoI18n.t(r.lang, "ui.evaluating")) if is_thinking else ("🧠 %d%%" % int(round(deme.last_confidence * 100.0)))
		var line1 := "%s · %s" % [_short_posture_text(deme.defense_posture, r.lang), conf_str]
		var line2 := _compact_traits_summary(state, deme, r.lang)
		var has_reason := deme.last_reason != ""
		var line3 := ("💬 " + deme.last_reason) if has_reason else ""
		if line3.length() > 38:
			line3 = line3.substr(0, 37) + "…"
		var w1 := font.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var w2 := font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var w3 := font.get_string_size(line3, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x if has_reason else 0.0
		var detail_w := clampf(maxf(badge_w, maxf(maxf(w1, w2), w3) + 14.0), badge_w, 232.0)
		var detail_h := 40.0 if has_reason else 28.0
		var detail_rect := Rect2(pos.x - detail_w * 0.5, rect.end.y + 2.0, detail_w, detail_h)

		ci.draw_rect(Rect2(detail_rect.position + Vector2(0.0, 2.0), detail_rect.size), Color(0.0, 0.0, 0.0, 0.36 * alpha), true)
		ci.draw_rect(detail_rect, Color(0.09, 0.06, 0.03, 0.94 * alpha), true)
		ci.draw_rect(detail_rect, border_col, false, 1.2)

		var l1_col := Color("#fef3c7")
		l1_col.a = alpha
		ci.draw_string(font, Vector2(detail_rect.position.x + 6.0, detail_rect.position.y + 12.0), line1, HORIZONTAL_ALIGNMENT_LEFT, detail_w - 12.0, 10, l1_col)
		var l2_col := Color("#cbd5e1")
		l2_col.a = alpha
		ci.draw_string(font, Vector2(detail_rect.position.x + 6.0, detail_rect.position.y + 23.5), line2, HORIZONTAL_ALIGNMENT_LEFT, detail_w - 12.0, 9, l2_col)
		if has_reason:
			var l3_col := Color("#fde68a")
			l3_col.a = alpha
			ci.draw_string(font, Vector2(detail_rect.position.x + 6.0, detail_rect.position.y + 35.0), line3, HORIZONTAL_ALIGNMENT_LEFT, detail_w - 12.0, 9, l3_col)
		hit_rect = hit_rect.merge(detail_rect)

	r._deme_hit_rects.append({"rect": hit_rect, "deme_id": deme.id, "hex_id": str(village["hex_id"])})


static func draw_seasonal_particles(r: Node2D) -> void:
	var ci: Node2D = r._overlay_layer
	var is_wet: bool = r.world_state.season == "wet_warm"
	for p in r._particles:
		var sz: float = p["size"]
		var glow := 0.45 + 0.35 * sin(float(p["phase"]) * 2.0)
		var col := Color(1.0, 0.88, 0.38, glow) if is_wet else Color(0.90, 0.96, 1.0, glow)
		ci.draw_rect(Rect2(Vector2(float(p["x"]), float(p["y"])), Vector2(sz, sz)), col, true)
