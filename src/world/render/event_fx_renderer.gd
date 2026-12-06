class_name EvoEventFxRenderer
extends RefCounted

const BEAT1_TYPES: Array[String] = [
	"offer_pact", "offer_union", "demand_tribute", "break_pact", "proposal_rejected", "envoy"
]

const BEAT2_TYPES: Array[String] = [
	"trade", "aid", "raid", "raid_repelled", "war", "war_repelled", "siege",
	"betrayal", "revolt", "pillage", "tribute", "pact", "walled_union",
	"union", "merge", "absorption", "symbiosis"
]

const DIRECTIONAL_TYPES: Array[String] = [
	"war", "war_repelled", "siege", "raid", "raid_repelled", "revolt",
	"tribute", "demand_tribute", "vassal", "betrayal", "break_pact",
	"colonize", "absorption", "epidemic_spread", "symbiosis", "pillage",
	"offer_pact", "offer_union", "proposal_rejected", "aid", "trade", "envoy"
]

const BILATERAL_TYPES: Array[String] = ["pact", "walled_union", "union", "merge"]
const REPELLED_TYPES: Array[String] = ["raid_repelled", "war_repelled"]
const DELTA_MAGNITUDE_TYPES: Array[String] = [
	"raid", "pillage", "betrayal", "war", "revolt", "tribute",
	"aid", "trade", "colonize", "absorption", "vassal"
]


static func _short_name(raw: String) -> String:
	var s := raw.strip_edges()
	var paren := s.rfind("(")
	if paren > 0:
		s = s.substr(0, paren).strip_edges()
	for filler in [" Hominids", " Homínidos", " Clan", " Tribe", " Tribu", " Lineage", " Linaje", " Founders", " Fundadores"]:
		s = s.replace(filler, "")
	s = s.strip_edges()
	if s.length() > 12:
		var parts := s.split(" ", false)
		if parts.size() >= 2 and (parts[0].length() + parts[1].length() + 1) <= 13:
			s = parts[0] + " " + parts[1]
		else:
			s = s.substr(0, 11) + "…"
	return s


static func _resolve_actor_label(state: EvoTypes.WorldState, ev: Dictionary, deme_key: String, name_key: String) -> String:
	if ev.has(name_key) and str(ev[name_key]) != "":
		return _short_name(str(ev[name_key]))
	var did := str(ev[deme_key]) if ev.has(deme_key) else ""
	if did != "" and state != null and state.demes.has(did):
		return _short_name((state.demes[did] as EvoTypes.Deme).name)
	return ""


static func _make_fx_item(state: EvoTypes.WorldState, ev: Dictionary, beat: int, start_t: float, life_t: float, is_spotlight: bool = false) -> Dictionary:
	var item := ev.duplicate()
	var from_hex := str(ev["from_hex"]) if ev.has("from_hex") else ""
	var to_hex := str(ev["to_hex"]) if ev.has("to_hex") else from_hex
	item["from_hex"] = from_hex
	item["to_hex"] = to_hex if to_hex != "" else from_hex
	if not item.has("magnitude"):
		item["magnitude"] = float(ev["amount"]) if ev.has("amount") else 0.0
	if not item.has("casualties"):
		item["casualties"] = 0
	item["beat"] = beat
	item["start"] = start_t
	item["life"] = life_t
	item["spotlight"] = is_spotlight
	item["actor_label"] = _resolve_actor_label(state, ev, "from_deme", "actor_name")
	item["target_label"] = _resolve_actor_label(state, ev, "to_deme", "target_name")
	return item


static func enqueue_turn(r: Node2D, state: EvoTypes.WorldState, speed_scale: float = 1.0) -> void:
	var now: float = r._anim_time
	for existing in r._fx_active:
		var ex_start := float(existing["start"])
		var ex_end := ex_start + float(existing["life"])
		if ex_end > now + 0.22:
			existing["life"] = maxf(0.05, (now - ex_start) + 0.22)

	if state == null or state.turn_events.is_empty():
		r.set_meta("_fx_replay_end", now)
		return

	var beat1: Array[Dictionary] = []
	var beat2: Array[Dictionary] = []
	var beat3: Array[Dictionary] = []
	for ev in state.turn_events:
		var ev_type := str(ev["type"])
		if BEAT1_TYPES.has(ev_type):
			beat1.append(ev)
		elif BEAT2_TYPES.has(ev_type):
			beat2.append(ev)
		else:
			beat3.append(ev)

	var total_dur := clampf(1.60 / pow(maxf(0.25, speed_scale), 0.70), 0.75, 2.20)
	var has_b1 := not beat1.is_empty()
	var has_b2 := not beat2.is_empty()
	var b2_offset := (total_dur * 0.24) if has_b1 else 0.0
	var b3_offset := (total_dur * 0.64) if (has_b1 and has_b2) else ((total_dur * 0.42) if (has_b1 or has_b2) else 0.0)
	var max_end := now

	if has_b1:
		var b1_life := maxf(0.55, total_dur * 0.44)
		var b1_step := minf(0.08, (total_dur * 0.10) / float(maxi(1, beat1.size())))
		for i in range(beat1.size()):
			var st := now + float(i) * b1_step
			r._fx_active.append(_make_fx_item(state, beat1[i], 1, st, b1_life))
			max_end = maxf(max_end, st + b1_life)

	if has_b2:
		var b2_life := maxf(0.68, total_dur * 0.54)
		var b2_span := total_dur * 0.20
		var b2_step := clampf(b2_span / float(maxi(1, beat2.size())), 0.04, 0.16)
		for i in range(beat2.size()):
			var st := now + b2_offset + float(i) * b2_step
			r._fx_active.append(_make_fx_item(state, beat2[i], 2, st, b2_life))
			max_end = maxf(max_end, st + b2_life)

	if not beat3.is_empty():
		var b3_life := maxf(0.55, total_dur * 0.42)
		var b3_step := minf(0.06, (total_dur * 0.08) / float(maxi(1, beat3.size())))
		for i in range(beat3.size()):
			var st := now + b3_offset + float(i) * b3_step
			r._fx_active.append(_make_fx_item(state, beat3[i], 3, st, b3_life))
			max_end = maxf(max_end, st + b3_life)

	r.set_meta("_fx_replay_end", max_end)


static func replay_single_event(r: Node2D, ev: Dictionary) -> void:
	if ev.is_empty():
		return
	var idx: int = (r._fx_active as Array).size() - 1
	while idx >= 0:
		if bool((r._fx_active[idx] as Dictionary).get("spotlight", false)):
			r._fx_active.remove_at(idx)
		idx -= 1
	var ev_type := str(ev["type"])
	var beat := 1 if BEAT1_TYPES.has(ev_type) else (2 if BEAT2_TYPES.has(ev_type) else 3)
	r._fx_active.append(_make_fx_item(r.world_state, ev, beat, r._anim_time, 1.35, true))


static func is_replay_complete(r: Node2D) -> bool:
	var replay_end := float(r.get_meta("_fx_replay_end", 0.0))
	return r._anim_time >= replay_end


static func has_active_fx(r: Node2D) -> bool:
	var now: float = r._anim_time
	for ev in r._fx_active:
		if now <= float(ev["start"]) + float(ev["life"]):
			return true
	return false


static func get_event_icon_name(ev_type: String) -> String:
	match ev_type:
		"war", "revolt":
			return "icon_war"
		"war_repelled", "raid_repelled", "fortify", "defense":
			return "icon_defense"
		"siege":
			return "icon_siege"
		"raid", "pillage":
			return "icon_raid"
		"betrayal":
			return "icon_betrayal"
		"break_pact", "proposal_rejected":
			return "icon_broken_link"
		"vendetta":
			return "icon_vendetta"
		"pact", "offer_pact":
			return "icon_pact"
		"aid", "envoy":
			return "icon_cooperate"
		"trade", "symbiosis":
			return "icon_exchange"
		"tribute", "demand_tribute", "vassal":
			return "icon_tribute"
		"walled_union", "offer_union", "union", "absorption", "merge":
			return "icon_merge"
		"colonize", "settle":
			return "icon_migrate"
		"epidemic", "epidemic_spread", "plague":
			return "icon_epidemic"
		"epidemic_recovered":
			return "icon_immune"
		"famine":
			return "icon_famine"
		"extinction":
			return "icon_casualties"
		"allopatric_speciation", "cultural_innovation", "baldwin_trait", "cultural_schism":
			return "icon_innovate"
	return "icon_custom"


static func get_event_color(ev_type: String) -> Color:
	match ev_type:
		"raid_repelled", "war_repelled":
			return Color("#38bdf8")
		"offer_pact":
			return Color("#34d399")
		"offer_union":
			return Color("#fbbf24")
		"demand_tribute":
			return Color("#f59e0b")
		"vassal":
			return Color("#c084fc")
		"revolt":
			return Color("#f43f5e")
		"break_pact":
			return Color("#fb923c")
		"proposal_rejected":
			return Color("#94a3b8")
		"cultural_schism":
			return Color("#a855f7")
		"weather":
			return Color("#38bdf8")
		"envoy":
			return Color("#fcd34d")
		"aid":
			return Color("#2dd4bf")
		"trade":
			return Color("#38bdf8")
	return EvoUiStyle.get_event_type_color(ev_type)


static func get_event_glyph(ev_type: String) -> String:
	match ev_type:
		"war", "conquer", "raid", "pillage", "siege":
			return "⚔"
		"revolt":
			return "🔥"
		"betrayal", "betray":
			return "🗡"
		"break_pact":
			return "💔"
		"proposal_rejected":
			return "✖"
		"raid_repelled", "war_repelled", "fortify":
			return "🛡"
		"pact", "offer_pact", "accept_pact", "symbiosis":
			return "🤝"
		"walled_union", "offer_union", "accept_union", "unite", "union", "absorption", "merge":
			return "🏛"
		"tribute", "demand_tribute", "pay_tribute":
			return "🪙"
		"vassal":
			return "👑"
		"aid":
			return "🎁"
		"trade":
			return "⚖"
		"envoy":
			return "💬"
		"colonize", "settle":
			return "🚩"
		"forage", "famine":
			return "🌾"
		"intensify":
			return "⛏"
		"innovate":
			return "💡"
		"none":
			return "🏡"
		"epidemic", "epidemic_spread", "plague":
			return "☣"
		"epidemic_recovered":
			return "✚"
		"extinction":
			return "💀"
		"cultural_schism":
			return "⚡"
		"weather":
			return "🌦"
		"allopatric_speciation", "cultural_innovation", "baldwin_trait":
			return "🧬"
	return "•"


static func format_event_pill_text(ev: Dictionary, lang: String) -> String:
	var ev_type := str(ev["type"])
	var glyph := get_event_glyph(ev_type)
	var actor := str(ev["actor_label"]) if ev.has("actor_label") else ""
	var target := str(ev["target_label"]) if ev.has("target_label") else ""
	var from_hex := str(ev["from_hex"]) if ev.has("from_hex") else ""
	var to_hex := str(ev["to_hex"]) if ev.has("to_hex") else from_hex

	var text := ""
	if ev_type == "envoy" and ev.has("envoy") and str(ev["envoy"]) != "":
		var quote := str(ev["envoy"]).strip_edges()
		if quote.length() > 28:
			quote = quote.substr(0, 27) + "…"
		text = "%s %s: \"%s\"" % [glyph, actor, quote] if actor != "" else "%s \"%s\"" % [glyph, quote]
		return text

	if actor != "" and target != "" and actor != target and from_hex != to_hex:
		text = "%s %s → %s" % [glyph, actor, target]
	elif actor != "":
		text = "%s %s · %s" % [glyph, EvoI18n.event_verb(ev_type, lang), actor]
	else:
		text = "%s %s" % [glyph, EvoI18n.event_verb(ev_type, lang)]

	var mag_i := int(round(float(ev["magnitude"]))) if ev.has("magnitude") else 0
	if mag_i > 0 and DELTA_MAGNITUDE_TYPES.has(ev_type):
		text += " +%d" % mag_i
	var casualties := int(ev["casualties"]) if ev.has("casualties") else 0
	if casualties > 0:
		text += " -%d💀" % casualties
	return text


static func sample_bezier(p_a: Vector2, ctrl: Vector2, p_b: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return (u * u) * p_a + (2.0 * u * t) * ctrl + (t * t) * p_b


static func arc_control_point(p_a: Vector2, p_b: Vector2, from_hex: String, to_hex: String, lift_scale: float = 0.24) -> Vector2:
	var diff := p_b - p_a
	var dist := diff.length()
	var dir := diff / maxf(0.01, dist)
	var perp := Vector2(-dir.y, dir.x)
	var side_sign := 1.0 if from_hex < to_hex else -1.0
	var lift := Vector2(0.0, -clampf(dist * lift_scale, 20.0, 56.0))
	return (p_a + p_b) * 0.5 + lift + perp * (14.0 * side_sign)


static func _draw_icon_medallion(ci: CanvasItem, pos: Vector2, icon_name: String, border_col: Color, alpha: float, radius: float = 11.5) -> void:
	var bg := Color(0.10, 0.06, 0.03, 0.92 * alpha)
	var b_col := border_col.lightened(0.18)
	b_col.a = alpha
	ci.draw_circle(pos, radius, bg)
	ci.draw_arc(pos, radius, 0.0, TAU, 20, b_col, 1.8)
	var tex: ImageTexture = EvoPixelArtGen.get_texture(icon_name)
	var half_i := radius * 0.74
	ci.draw_texture_rect(
		tex,
		Rect2(pos - Vector2(half_i, half_i), Vector2(half_i * 2.0, half_i * 2.0)),
		false,
		Color(1.0, 1.0, 1.0, alpha)
	)


static func _draw_hex_wave(
	ci: CanvasItem,
	to_screen: Transform2D,
	center: Vector2,
	top_pts: PackedVector2Array,
	scale_r: float,
	col: Color,
	width: float
) -> void:
	var wave_pts := PackedVector2Array()
	wave_pts.resize(7)
	for i in range(7):
		wave_pts[i] = to_screen * center.lerp(top_pts[i % 6], scale_r)
	ci.draw_polyline(wave_pts, col, width)


static func _draw_curved_segment(
	ci: CanvasItem,
	p_a: Vector2,
	ctrl: Vector2,
	p_b: Vector2,
	s_from: float,
	s_to: float,
	col: Color,
	alpha: float,
	with_arrow: bool,
	width: float = 3.2
) -> Vector2:
	var steps := 14
	var pts := PackedVector2Array()
	for s_i in range(steps + 1):
		var st := lerpf(s_from, s_to, float(s_i) / float(steps))
		pts.append(sample_bezier(p_a, ctrl, p_b, st))
	var shadow_col := Color(0.07, 0.04, 0.02, 0.68 * alpha)
	var arc_col := col.lightened(0.14)
	arc_col.a = alpha
	ci.draw_polyline(pts, shadow_col, width + 2.4)
	ci.draw_polyline(pts, arc_col, width)

	var tip := pts[pts.size() - 1]
	if with_arrow:
		var prev := pts[maxi(0, pts.size() - 2)]
		var fallback_dir := (p_b - p_a).normalized() if p_a.distance_to(p_b) > 0.01 else Vector2.RIGHT
		var tip_dir := (tip - prev).normalized() if tip.distance_to(prev) > 0.01 else fallback_dir
		var tip_perp := Vector2(-tip_dir.y, tip_dir.x)
		var tri := PackedVector2Array([
			tip + tip_dir * 6.8,
			tip - tip_dir * 7.5 + tip_perp * 6.0,
			tip - tip_dir * 7.5 - tip_perp * 6.0
		])
		ci.draw_colored_polygon(tri, arc_col)
		ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), shadow_col, 1.4)
	return tip


static func draw_event_fx(r: Node2D) -> void:
	draw_event_underlay(r)
	draw_event_floating_texts(r)


static func draw_event_underlay(r: Node2D) -> void:
	if r._fx_active.is_empty():
		return
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var now: float = r._anim_time

	var idx: int = (r._fx_active as Array).size() - 1
	while idx >= 0:
		var ev_chk: Dictionary = r._fx_active[idx]
		if now > float(ev_chk["start"]) + float(ev_chk["life"]):
			r._fx_active.remove_at(idx)
		idx -= 1

	for ev in r._fx_active:
		var start: float = float(ev["start"])
		if now < start:
			continue
		var life: float = float(ev["life"])
		var t := clampf((now - start) / maxf(0.01, life), 0.0, 1.0)
		var is_spotlight := bool(ev.get("spotlight", false))
		var beat := int(ev.get("beat", 2))
		var base_alpha := 1.0 if is_spotlight else (0.92 if beat == 1 else (0.98 if beat == 2 else 0.94))

		var ev_type := str(ev["type"])
		var from_hex := str(ev["from_hex"])
		var to_hex := str(ev["to_hex"])
		var col := get_event_color(ev_type)
		var icon_name := get_event_icon_name(ev_type)

		# Origin pulse (0.00 .. 0.28)
		if t <= 0.28:
			var origin_hex := from_hex if (from_hex != "" and r._hex_centers.has(from_hex) and r._hex_polys.has(from_hex)) else to_hex
			if r._hex_centers.has(origin_hex) and r._hex_polys.has(origin_hex):
				var p1 := clampf(t / 0.28, 0.0, 1.0)
				var pulse_col := col.lightened(0.22)
				pulse_col.a = base_alpha * (1.0 - p1 * 0.72)
				_draw_hex_wave(
					ci,
					to_screen,
					r._hex_centers[origin_hex] as Vector2,
					r._hex_polys[origin_hex] as PackedVector2Array,
					lerpf(0.24, 0.96, p1),
					pulse_col,
					3.8 if is_spotlight else 3.0
				)

		# Travel arc (0.12 .. 0.78)
		if t >= 0.12 and t <= 0.78:
			var p2 := clampf((t - 0.12) / 0.66, 0.0, 1.0)
			var fade2 := minf(clampf(p2 / 0.12, 0.0, 1.0), clampf((1.0 - p2) / 0.18, 0.0, 1.0))
			var alpha2 := base_alpha * fade2
			if alpha2 > 0.02:
				if from_hex != to_hex and r._hex_centers.has(from_hex) and r._hex_centers.has(to_hex):
					var p_a: Vector2 = to_screen * (r._hex_centers[from_hex] as Vector2)
					var p_b: Vector2 = to_screen * (r._hex_centers[to_hex] as Vector2)
					var diff := p_b - p_a
					var dist := diff.length()
					if dist > 4.0:
						var dir := diff / dist
						var start_pt := p_a + dir * minf(22.0, dist * 0.16)
						var end_pt := p_b - dir * minf(24.0, dist * 0.18)
						var ctrl := arc_control_point(start_pt, end_pt, from_hex, to_hex)
						var arc_w := 4.4 if is_spotlight else 3.2

						if REPELLED_TYPES.has(ev_type):
							var clash_s := 0.52
							var clash_pt := sample_bezier(start_pt, ctrl, end_pt, clash_s)
							if p2 <= 0.52:
								var fwd := (p2 / 0.52) * clash_s
								var tail_s := maxf(0.0, fwd - 0.30)
								var atk_icon := "icon_war" if ev_type == "war_repelled" else "icon_raid"
								var tip_pt := _draw_curved_segment(ci, start_pt, ctrl, end_pt, tail_s, maxf(0.04, fwd), Color("#f97316"), alpha2, true, arc_w)
								_draw_icon_medallion(ci, tip_pt, atk_icon, Color("#f97316"), alpha2)
							else:
								var recoil := clampf((p2 - 0.52) / 0.48, 0.0, 1.0)
								var bounce_end := start_pt.lerp(clash_pt, 0.20) + Vector2(0.0, 16.0)
								var bounce_ctrl := (clash_pt + bounce_end) * 0.5 + Vector2(0.0, -18.0)
								var b_tail := maxf(0.0, recoil - 0.35)
								var b_tip := _draw_curved_segment(ci, clash_pt, bounce_ctrl, bounce_end, b_tail, maxf(0.05, recoil), Color("#fb923c"), alpha2 * (1.0 - recoil * 0.35), false, arc_w)
								var atk_icon := "icon_war" if ev_type == "war_repelled" else "icon_raid"
								_draw_icon_medallion(ci, b_tip, atk_icon, Color("#fb923c"), alpha2 * (1.0 - recoil * 0.45))

								var flash_a := alpha2 * (1.0 - recoil * 0.65)
								ci.draw_circle(clash_pt, lerpf(11.0, 20.0, recoil), Color(0.88, 0.96, 1.0, 0.78 * flash_a))
								ci.draw_arc(clash_pt, lerpf(12.0, 28.0, recoil), 0.0, TAU, 24, Color(0.22, 0.74, 0.97, flash_a), 2.8)
								_draw_icon_medallion(ci, clash_pt, "icon_defense", Color("#e0f2fe"), flash_a)
						elif BILATERAL_TYPES.has(ev_type):
							var span_t := clampf(p2 * 1.25, 0.08, 1.0)
							_draw_curved_segment(ci, start_pt, ctrl, end_pt, 0.0, span_t, col, alpha2, false, arc_w)
							var emb_pt := sample_bezier(start_pt, ctrl, end_pt, 0.5 * span_t)
							_draw_icon_medallion(ci, emb_pt, icon_name, col, alpha2)
						elif DIRECTIONAL_TYPES.has(ev_type) or from_hex != to_hex:
							var tail_s := 0.0 if is_spotlight else maxf(0.0, p2 - 0.48)
							var head_s := maxf(0.06, p2)
							var tip_pt := _draw_curved_segment(ci, start_pt, ctrl, end_pt, tail_s, head_s, col, alpha2, true, arc_w)
							_draw_icon_medallion(ci, tip_pt, icon_name, col, alpha2, 13.0 if is_spotlight else 11.5)
				elif r._hex_centers.has(to_hex):
					var screen_center: Vector2 = to_screen * (r._hex_centers[to_hex] as Vector2)
					_draw_icon_medallion(ci, screen_center + Vector2(0.0, lerpf(-16.0, -38.0, p2)), icon_name, col, alpha2, 13.0 if is_spotlight else 11.5)

		# Impact wave on destination hex (0.50 .. 1.00)
		if t >= 0.50 and r._hex_polys.has(to_hex) and r._hex_centers.has(to_hex):
			var p3 := clampf((t - 0.50) / 0.50, 0.0, 1.0)
			var impact_col := col.lightened(0.20)
			impact_col.a = base_alpha * (1.0 - p3 * 0.80)
			_draw_hex_wave(
				ci,
				to_screen,
				r._hex_centers[to_hex] as Vector2,
				r._hex_polys[to_hex] as PackedVector2Array,
				lerpf(0.28, 0.98, p3),
				impact_col,
				4.0 if is_spotlight else 3.2
			)


static func _resolve_event_target_deme(state: EvoTypes.WorldState, ev: Dictionary, to_hex: String) -> String:
	var raw_to := str(ev["to_deme"]) if ev.has("to_deme") else ""
	if raw_to != "" and state.demes.has(raw_to):
		return raw_to
	if state.cells.has(to_hex):
		var cell: EvoTypes.HexCell = state.cells[to_hex]
		if not cell.deme_ids.is_empty() and state.demes.has(cell.deme_ids[0]):
			return cell.deme_ids[0]
	var raw_from := str(ev["from_deme"]) if ev.has("from_deme") else ""
	if raw_from != "" and state.demes.has(raw_from):
		var fd: EvoTypes.Deme = state.demes[raw_from]
		if fd.urban_hex_ids.has(to_hex):
			return raw_from
	return ""


static func _intersect_ray_with_rect(origin: Vector2, dir: Vector2, bounds: Rect2) -> Vector2:
	var best_t := 1e9
	if absf(dir.x) > 0.0001:
		var tx := ((bounds.end.x if dir.x > 0.0 else bounds.position.x) - origin.x) / dir.x
		if tx > 0.0 and tx < best_t:
			best_t = tx
	if absf(dir.y) > 0.0001:
		var ty := ((bounds.end.y if dir.y > 0.0 else bounds.position.y) - origin.y) / dir.y
		if ty > 0.0 and ty < best_t:
			best_t = ty
	if best_t >= 1e8:
		return origin
	return origin + dir * best_t


static func _draw_soft_pill(
	ci: CanvasItem,
	font: Font,
	rect: Rect2,
	text: String,
	accent_col: Color,
	text_col: Color,
	alpha: float,
	font_size: int
) -> void:
	ci.draw_rect(Rect2(rect.position + Vector2(0.0, 2.5), rect.size).grow(1.2), Color(0.0, 0.0, 0.0, 0.34 * alpha), true)
	ci.draw_rect(rect, Color(0.09, 0.06, 0.04, 0.94 * alpha), true)

	var strip_col := accent_col.lightened(0.16)
	strip_col.a = alpha
	ci.draw_rect(Rect2(rect.position, Vector2(3.5, rect.size.y)), strip_col, true)

	var border_col := accent_col.lightened(0.22)
	border_col.a = 0.92 * alpha
	ci.draw_rect(rect, border_col, false, 1.4)

	var fg := text_col
	fg.a = alpha
	ci.draw_string(
		font,
		Vector2(rect.position.x + 8.0, rect.position.y + rect.size.y * 0.5 + float(font_size) * 0.36),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x - 12.0,
		font_size,
		fg
	)


static func draw_event_floating_texts(r: Node2D) -> void:
	if r._fx_active.is_empty():
		return
	var ci: Node2D = r._overlay_layer
	var to_screen: Transform2D = r._world_layer.transform
	var font := EvoUiStyle.get_ui_font()
	var now: float = r._anim_time
	var lang: String = r.lang
	var state: EvoTypes.WorldState = r.world_state
	var vp_size := r.get_viewport_rect().size if r.is_inside_tree() else Vector2(1600.0, 960.0)
	var safe_rect := Rect2(Vector2.ZERO, vp_size).grow(-36.0)
	var ping_bounds := Rect2(Vector2(56.0, 56.0), Vector2(maxf(64.0, vp_size.x - 112.0), maxf(64.0, vp_size.y - 116.0)))
	var vp_center := vp_size * 0.5

	var placed_pills: Array[Rect2] = []
	var placed_pings: Array[Rect2] = []

	for ev in r._fx_active:
		var start: float = float(ev["start"])
		var life: float = float(ev["life"])
		if now < start or now > start + life:
			continue
		var from_hex := str(ev["from_hex"])
		var to_hex := str(ev["to_hex"])
		var anchor_hex := to_hex if r._hex_centers.has(to_hex) else from_hex
		if not r._hex_centers.has(anchor_hex):
			continue

		var t := clampf((now - start) / maxf(0.01, life), 0.0, 1.0)
		var ev_type := str(ev["type"])
		var col := get_event_color(ev_type)
		var screen_pos: Vector2 = to_screen * (r._hex_centers[anchor_hex] as Vector2)

		if not safe_rect.has_point(screen_pos):
			var ping_alpha := minf(clampf(t / 0.10, 0.0, 1.0), clampf((1.0 - t) / 0.20, 0.0, 1.0))
			if ping_alpha > 0.03:
				var diff := screen_pos - vp_center
				var dir := diff.normalized() if diff.length() > 0.01 else Vector2.RIGHT
				var edge_anchor := _intersect_ray_with_rect(vp_center, dir, ping_bounds)
				var ping_text := format_event_pill_text(ev, lang)
				var text_w := font.get_string_size(ping_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				var pw := clampf(text_w + 18.0, 74.0, 210.0)
				var ph := 22.0
				var ping_rect := Rect2(
					clampf(edge_anchor.x - pw * 0.5, 18.0, maxf(18.0, vp_size.x - pw - 18.0)),
					clampf(edge_anchor.y - ph * 0.5, 46.0, maxf(46.0, vp_size.y - ph - 52.0)),
					pw,
					ph
				)
				for existing in placed_pings:
					if ping_rect.intersects(existing.grow(3.0)):
						var shift_y := 25.0 if ping_rect.position.y + 25.0 + ph <= vp_size.y - 52.0 else -25.0
						ping_rect.position.y = clampf(ping_rect.position.y + shift_y, 46.0, maxf(46.0, vp_size.y - ph - 52.0))
				placed_pings.append(ping_rect)

				var pill_center := ping_rect.get_center()
				var arrow_base := pill_center + Vector2(dir.x * (pw * 0.5 + 2.0), dir.y * (ph * 0.5 + 2.0))
				var perp := Vector2(-dir.y, dir.x)
				var pulse := 0.80 + 0.20 * sin(now * 9.0)
				var arrow_col := col.lightened(0.24)
				arrow_col.a = ping_alpha * pulse
				var tri := PackedVector2Array([
					arrow_base + dir * 8.5,
					arrow_base - dir * 2.0 + perp * 5.2,
					arrow_base - dir * 2.0 - perp * 5.2
				])
				ci.draw_colored_polygon(tri, arrow_col)
				_draw_soft_pill(ci, font, ping_rect, ping_text, col, Color("#fff7ed"), ping_alpha, 11)

				var target_deme := _resolve_event_target_deme(state, ev, to_hex)
				r._deme_hit_rects.append({
					"rect": ping_rect.grow(4.0),
					"deme_id": target_deme,
					"hex_id": to_hex,
					"is_edge_ping": true
				})
			continue

		var beat := int(ev.get("beat", 2))
		var show_from := 0.14 if beat == 1 else (0.18 if beat == 2 else 0.24)
		if t < show_from:
			continue
		var p3 := clampf((t - show_from) / maxf(0.01, 1.0 - show_from), 0.0, 1.0)
		var pill_fade := minf(clampf(p3 / 0.10, 0.0, 1.0), clampf((1.0 - p3) / 0.22, 0.0, 1.0))
		var alpha := 0.98 * pill_fade
		if alpha <= 0.02:
			continue

		var pill_anchor := screen_pos
		if from_hex != to_hex and r._hex_centers.has(from_hex) and r._hex_centers.has(to_hex):
			var pa: Vector2 = to_screen * (r._hex_centers[from_hex] as Vector2)
			var pb: Vector2 = to_screen * (r._hex_centers[to_hex] as Vector2)
			var ctrl := arc_control_point(pa, pb, from_hex, to_hex)
			pill_anchor = sample_bezier(pa, ctrl, pb, 0.56 if beat == 1 else 0.64)

		var pill_text := format_event_pill_text(ev, lang)
		var txt_w := font.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var pill_w := clampf(txt_w + 18.0, 74.0, 248.0)
		var pill_h := 21.0
		var y_off := -38.0 - p3 * 22.0
		var rect := Rect2(pill_anchor.x - pill_w * 0.5, pill_anchor.y + y_off, pill_w, pill_h)
		for _pass in range(4):
			var shifted := false
			for existing in placed_pills:
				if rect.intersects(existing.grow(2.0)):
					rect.position.y = existing.position.y - pill_h - 3.0
					shifted = true
			if not shifted:
				break
		placed_pills.append(rect)
		_draw_soft_pill(ci, font, rect, pill_text, col, Color("#fef3c7"), alpha, 11)

		var envoy_quote := str(ev["envoy"]).strip_edges() if ev.has("envoy") else ""
		if envoy_quote != "" and ev_type != "envoy":
			if envoy_quote.length() > 34:
				envoy_quote = envoy_quote.substr(0, 33) + "…"
			var envoy_text := "💬 \"%s\"" % envoy_quote
			var eq_w := font.get_string_size(envoy_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var eq_pill_w := clampf(eq_w + 16.0, 84.0, 260.0)
			var eq_pill_h := 19.0
			var eq_rect := Rect2(rect.get_center().x - eq_pill_w * 0.5, rect.position.y - eq_pill_h - 3.0, eq_pill_w, eq_pill_h)
			for _pass in range(4):
				var shifted := false
				for existing in placed_pills:
					if eq_rect.intersects(existing.grow(2.0)):
						eq_rect.position.y = existing.position.y - eq_pill_h - 3.0
						shifted = true
				if not shifted:
					break
			placed_pills.append(eq_rect)
			_draw_soft_pill(ci, font, eq_rect, envoy_text, Color("#38bdf8"), Color("#fffbeb"), alpha, 10)
