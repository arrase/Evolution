class_name EvoHudInspectorFormatters
extends RefCounted

# ==============================================================================
# Domain Formatters & Data Extractors for Inspector & Diplomacy Views
# ==============================================================================

const SALUBRITY_OUTBREAK_THRESHOLD: float = 0.48
const SALUBRITY_RESIST_THRESHOLD: float = 0.70
const FOOD_DANGER_THRESHOLD: float = 0.70
const FOOD_OK_THRESHOLD: float = 0.95


static func salubrity_color(salubrity: float) -> Color:
	if salubrity < SALUBRITY_OUTBREAK_THRESHOLD:
		return EvoUiStyle.STATUS_DANGER
	if salubrity < SALUBRITY_RESIST_THRESHOLD:
		return EvoUiStyle.STATUS_WARN
	return EvoUiStyle.STATUS_OK


static func food_ratio_color(ratio: float) -> Color:
	if ratio < FOOD_DANGER_THRESHOLD:
		return EvoUiStyle.STATUS_DANGER
	if ratio < FOOD_OK_THRESHOLD:
		return EvoUiStyle.STATUS_WARN
	return EvoUiStyle.STATUS_OK


static func ethos_bar_colors(axis: String) -> Array[Color]:
	match axis:
		"martial":
			return [EvoUiStyle.STATUS_DANGER, EvoUiStyle.STATUS_INFO]
		"mercantile":
			return [EvoUiStyle.STATUS_WARN, EvoUiStyle.TEXT_SECONDARY]
		"communal":
			return [EvoUiStyle.get_interaction_color("pact"), Color("#F97316")]
	return [EvoUiStyle.STATUS_OK, EvoUiStyle.STATUS_DANGER]


static func resolve_deme_strategy_info(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> Dictionary:
	var strat_id := d.strategy_id
	if strat_id == "" and state.lineage_tree.has(d.lineage_id):
		strat_id = (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).strategy_id
	var strat_icon := "🛡️"
	var strat_name := strat_id if strat_id != "" else "—"
	var strat_color := Color.from_string(d.color, EvoUiStyle.ACCENT_BRASS)
	if state.strategies_catalog.has(strat_id):
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[strat_id]
		strat_icon = strat.icon
		strat_name = EvoI18n.strategy_name(lang, strat)
		strat_color = Color.from_string(strat.color, strat_color)
	return {
		"id": strat_id,
		"name": strat_name,
		"icon": strat_icon,
		"color": strat_color
	}


static func resolve_deme_strategy_icon(state: EvoTypes.WorldState, d: EvoTypes.Deme) -> String:
	var strat_id := d.strategy_id
	if strat_id == "" and state.lineage_tree.has(d.lineage_id):
		strat_id = (state.lineage_tree[d.lineage_id] as EvoTypes.LineageNode).strategy_id
	if state.strategies_catalog.has(strat_id):
		return (state.strategies_catalog[strat_id] as EvoTypes.StrategyDef).icon
	return "🛡️"


static func format_salubrity_status(d: EvoTypes.Deme, lang: String) -> Dictionary:
	var sal_pct := int(round(d.salubrity * 100.0))
	var badge_text := EvoUiStyle.tr_text(lang, "Sano", "Healthy")
	var col := salubrity_color(d.salubrity)
	if d.infection_turns > 0:
		badge_text = "%s (%dt)" % [EvoI18n.t(lang, "badge.epidemic"), d.infection_turns]
		col = EvoUiStyle.STATUS_DANGER
	elif d.immunity_turns > 0:
		badge_text = "%s (%dt)" % [EvoI18n.t(lang, "badge.immune"), d.immunity_turns]
		col = EvoUiStyle.STATUS_INFO
	return {
		"pct": clampf(d.salubrity * 100.0, 0.0, 100.0),
		"value_text": "%d%%" % sal_pct,
		"status_text": badge_text,
		"right_text": "%d%% · %s" % [sal_pct, badge_text],
		"color": col
	}


static func format_food_intake_status(d: EvoTypes.Deme) -> Dictionary:
	var ratio := d.last_food_intake / maxf(1.0, d.last_food_need) if d.last_food_need > 0.0 else 1.0
	var pct_int := int(round(ratio * 100.0))
	return {
		"pct": clampf(ratio * 100.0, 0.0, 100.0),
		"value_text": "%d%%" % pct_int,
		"subtitle": "%.0f/%.0f" % [d.last_food_intake, d.last_food_need],
		"right_text": "%d%% (%.0f/%.0f)" % [pct_int, d.last_food_intake, d.last_food_need],
		"color": food_ratio_color(ratio)
	}


static func opinion_word(val: float, lang: String) -> String:
	var is_en := lang == "en"
	if val >= 0.55:
		return "Devoted" if is_en else "Aliado"
	if val >= 0.25:
		return "Friendly" if is_en else "Amistoso"
	if val > -0.20:
		return "Neutral"
	if val > -0.50:
		return "Wary" if is_en else "Receloso"
	return "Hostile" if is_en else "Hostil"


static func reputation_color(rep: float) -> Color:
	if rep >= 0.30:
		return EvoUiStyle.STATUS_OK
	if rep >= 0.10:
		return EvoUiStyle.STATUS_INFO
	if rep > -0.15:
		return EvoUiStyle.TEXT_SECONDARY
	if rep > -0.40:
		return EvoUiStyle.STATUS_WARN
	return EvoUiStyle.STATUS_DANGER


static func format_proposal_kind(kind: String, lang: String) -> String:
	match kind:
		"pact":
			return EvoI18n.t(lang, "badge.pact")
		"union":
			return EvoUiStyle.tr_text(lang, "Unión", "Union")
		"tribute":
			return EvoI18n.t(lang, "filter_tribute")
	return kind


static func proposal_turns_left(rel: EvoTypes.Relation, generation: int) -> int:
	if rel.proposal_kind == "tribute":
		return maxi(1, rel.proposal_gen + 1 - generation)
	return maxi(1, rel.proposal_gen + 2 - generation)


static func format_action_label(state: EvoTypes.WorldState, lang: String, action_key: String) -> String:
	var parsed := EvoActionMenu.parse_key(action_key)
	var act_type := str(parsed["type"])
	var act_target := str(parsed["target"])
	var act_lbl := EvoI18n.decision_name(lang, state.decisions_catalog[act_type]) if state.decisions_catalog.has(act_type) else act_type
	if act_target != "":
		if state.demes.has(act_target):
			act_lbl += " → " + format_short_deme_label(state.demes[act_target])
		else:
			act_lbl += " → (%s)" % act_target
	return act_lbl


static func format_active_pacts_summary(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> String:
	var allies: Array[String] = []
	for other_id in world_state.demes.keys():
		if other_id == d.id:
			continue
		var od: EvoTypes.Deme = world_state.demes[other_id]
		if od.population > 0 and EvoTypes.is_pact_active(world_state, d.id, other_id):
			allies.append("🤝 " + format_short_deme_label(od))
	if allies.is_empty():
		return EvoI18n.t(lang, "inspector_no_pacts")
	return ", ".join(allies)


static func collect_pending_alerts(state: EvoTypes.WorldState, d: EvoTypes.Deme, lang: String) -> Array[Dictionary]:
	var alerts: Array[Dictionary] = []
	if d.under_siege_turns > 0:
		var attacker_name := d.besieged_by_id
		var attacker_hex := d.hex_id
		if state.demes.has(d.besieged_by_id):
			var att: EvoTypes.Deme = state.demes[d.besieged_by_id]
			attacker_name = clean_deme_name(att)
			attacker_hex = att.hex_id
		alerts.append({
			"kind": "siege",
			"pill": "%s (%dt)" % [EvoI18n.t(lang, "badge.under_siege"), d.under_siege_turns],
			"text": EvoUiStyle.tr_text(lang, "Asediados por %s" % attacker_name, "Besieged by %s" % attacker_name),
			"color": EvoUiStyle.STATUS_DANGER,
			"from_hex": attacker_hex,
			"to_hex": d.hex_id,
			"event_type": "siege"
		})

	for pk_var in state.relations.keys():
		var partner_id := EvoTypes.pair_partner(str(pk_var), d.id)
		if partner_id == "" or not state.demes.has(partner_id):
			continue
		var od: EvoTypes.Deme = state.demes[partner_id]
		if od.population <= 0:
			continue
		var rel: EvoTypes.Relation = state.relations[pk_var]
		if rel.proposal_kind == "":
			continue
		var incoming := rel.proposal_from == partner_id
		var kind_lbl := format_proposal_kind(rel.proposal_kind, lang)
		var turns_left := proposal_turns_left(rel, state.generation)
		var amount_str := (" · %d" % int(round(rel.proposal_amount))) if rel.proposal_amount > 0.5 else ""
		var proposer_nm := clean_deme_name(od) if incoming else clean_deme_name(d)
		var receiver_nm := clean_deme_name(d) if incoming else clean_deme_name(od)
		var ev_t := "demand_tribute" if rel.proposal_kind == "tribute" else ("offer_union" if rel.proposal_kind == "union" else "offer_pact")
		var col := EvoUiStyle.STATUS_WARN if rel.proposal_kind == "tribute" else EvoUiStyle.ACCENT_GOLD_BRIGHT
		alerts.append({
			"kind": "proposal",
			"pill": "%s · %s (%dt)" % [EvoI18n.t(lang, "badge.pending_offer"), kind_lbl, turns_left],
			"text": "%s → %s%s" % [proposer_nm, receiver_nm, amount_str],
			"color": col,
			"from_hex": od.hex_id if incoming else d.hex_id,
			"to_hex": d.hex_id if incoming else od.hex_id,
			"event_type": ev_t
		})

	for target_id in d.casus_belli.keys():
		var turns_left := int(d.casus_belli[target_id])
		if turns_left <= 0 or not state.demes.has(target_id):
			continue
		var td: EvoTypes.Deme = state.demes[target_id]
		if td.population <= 0:
			continue
		alerts.append({
			"kind": "casus_belli",
			"pill": "%s (%dt)" % [EvoI18n.t(lang, "badge.casus_belli"), turns_left],
			"text": EvoUiStyle.tr_text(lang, "Contra %s (%s)" % [clean_deme_name(td), td.hex_id], "Against %s (%s)" % [clean_deme_name(td), td.hex_id]),
			"color": EvoUiStyle.get_interaction_color("betrayal"),
			"from_hex": d.hex_id,
			"to_hex": td.hex_id,
			"event_type": "war"
		})

	return alerts


static func has_pending_proposal(state: EvoTypes.WorldState, d: EvoTypes.Deme) -> bool:
	for pk_var in state.relations.keys():
		var partner_id := EvoTypes.pair_partner(str(pk_var), d.id)
		if partner_id != "" and state.demes.has(partner_id):
			var rel: EvoTypes.Relation = state.relations[pk_var]
			if rel.proposal_kind != "" and (state.demes[partner_id] as EvoTypes.Deme).population > 0:
				return true
	return false


static func relation_salience(rel: EvoTypes.Relation, cb_turns: int, is_besieging: bool = false) -> float:
	var score := 0.0
	if is_besieging:
		score += 10.0
	if cb_turns > 0:
		score += 3.2
	if rel == null:
		return score
	score += absf(rel.trust)
	if rel.feud_turns > 0:
		score += 5.0
	if rel.proposal_kind != "":
		score += 4.5
	if rel.vassal_turns > 0 and rel.vassal_of != "":
		score += 4.0
	if rel.pact_turns > 0:
		score += 3.5
	if rel.truce_turns > 0:
		score += 1.5
	if rel.trade_count > 0:
		score += minf(1.2, float(rel.trade_count) * 0.2)
	return score


static func build_deme_relations_lines(world_state: EvoTypes.WorldState, lang: String, d: EvoTypes.Deme) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if world_state == null:
		return lines

	var related_ids := _collect_related_deme_ids(world_state, d)
	related_ids.sort_custom(func(a: String, b: String) -> bool:
		return _deme_pair_salience(world_state, d, a) > _deme_pair_salience(world_state, d, b)
	)

	for other_id in related_ids:
		lines.append(_build_single_relation_line(world_state, lang, d, other_id))

	if lines.is_empty():
		lines.append({
			"is_isolated": true,
			"text": EvoUiStyle.tr_text(lang, "Sin vecinos en contacto (aldea aislada)", "No neighbors in contact (isolated)"),
			"tooltip": "",
			"hex_id": "",
			"deme_id": "",
			"name": "",
			"color": EvoUiStyle.TEXT_SECONDARY,
			"event_type": "",
			"last_event": "",
			"danger": false
		})
	return lines


static func _collect_related_deme_ids(world_state: EvoTypes.WorldState, d: EvoTypes.Deme) -> Array[String]:
	var related_ids: Array[String] = []
	var seen: Dictionary = {d.id: true}

	for pk_var in world_state.relations.keys():
		_append_living_partner(world_state, seen, related_ids, EvoTypes.pair_partner(str(pk_var), d.id))

	for other_id in world_state.demes.keys():
		if not seen.has(other_id):
			var od: EvoTypes.Deme = world_state.demes[other_id]
			if od.population > 0 and EvoActionMenu.has_social_contact(d, od, world_state):
				seen[other_id] = true
				related_ids.append(other_id)

	for fl in world_state.active_flows:
		var other_id := fl.to_deme_id if fl.from_deme_id == d.id else (fl.from_deme_id if fl.to_deme_id == d.id else "")
		_append_living_partner(world_state, seen, related_ids, other_id)

	for dis in world_state.disused_connections:
		var fa := str(dis["from_deme_id"])
		var fb := str(dis["to_deme_id"])
		_append_living_partner(world_state, seen, related_ids, fb if fa == d.id else (fa if fb == d.id else ""))

	for cb_id in d.casus_belli.keys():
		_append_living_partner(world_state, seen, related_ids, str(cb_id))

	_append_living_partner(world_state, seen, related_ids, d.besieged_by_id)
	return related_ids


static func _append_living_partner(
	world_state: EvoTypes.WorldState,
	seen: Dictionary,
	related_ids: Array[String],
	partner_id: String
) -> void:
	if partner_id == "" or seen.has(partner_id) or not world_state.demes.has(partner_id):
		return
	if (world_state.demes[partner_id] as EvoTypes.Deme).population > 0:
		seen[partner_id] = true
		related_ids.append(partner_id)


static func _deme_pair_salience(state: EvoTypes.WorldState, d: EvoTypes.Deme, other_id: String) -> float:
	var pk := EvoTypes.make_pair_key(d.id, other_id)
	var rel: EvoTypes.Relation = state.relations[pk] if state.relations.has(pk) else null
	var cb_turns := int(d.casus_belli[other_id]) if d.casus_belli.has(other_id) else 0
	var is_besieging := d.under_siege_turns > 0 and d.besieged_by_id == other_id
	return relation_salience(rel, cb_turns, is_besieging)


static func _build_single_relation_line(
	world_state: EvoTypes.WorldState,
	lang: String,
	d: EvoTypes.Deme,
	other_id: String
) -> Dictionary:
	var od: EvoTypes.Deme = world_state.demes[other_id]
	var pk := EvoTypes.make_pair_key(d.id, other_id)
	var rel: EvoTypes.Relation = world_state.relations[pk] if world_state.relations.has(pk) else null
	var has_rel := rel != null

	var my_op := rel.get_opinion_from(d.id) if has_rel else 0.0
	var their_op := rel.get_opinion_from(other_id) if has_rel else 0.0
	var my_griev := rel.get_grievance(d.id) if has_rel else 0.0
	var my_fav := rel.get_favor(d.id) if has_rel else 0.0
	var their_griev := rel.get_grievance(other_id) if has_rel else 0.0
	var their_fav := rel.get_favor(other_id) if has_rel else 0.0
	var pact_turns := rel.pact_turns if has_rel else 0
	var feud_turns := rel.feud_turns if has_rel else 0
	var vassal_of := rel.vassal_of if has_rel else ""
	var vassal_turns := rel.vassal_turns if has_rel else 0
	var truce_turns := rel.truce_turns if has_rel else 0
	var trade_count := rel.trade_count if has_rel else 0
	var proposal_from := rel.proposal_from if has_rel else ""
	var proposal_kind := rel.proposal_kind if has_rel else ""
	var proposal_amount := rel.proposal_amount if has_rel else 0.0
	var last_event := rel.last_event if has_rel else ""
	var cb_turns := int(d.casus_belli[other_id]) if d.casus_belli.has(other_id) else 0
	var is_besieging := d.under_siege_turns > 0 and d.besieged_by_id == other_id
	var strat_info := resolve_deme_strategy_info(world_state, od, lang)

	var status_parts: Array[String] = []
	var danger := (my_op <= -0.35 or my_griev >= 0.40)
	var ev_type := "diplomacy"
	if is_besieging:
		status_parts.append("⚔ %s %dt" % [EvoI18n.t(lang, "badge.under_siege"), d.under_siege_turns])
		danger = true
		ev_type = "siege"
	if feud_turns > 0:
		status_parts.append("⚔ %dt" % feud_turns)
		danger = true
		if ev_type == "diplomacy":
			ev_type = "war"
	if pact_turns > 0:
		status_parts.append("🤝 %dt" % pact_turns)
		if ev_type == "diplomacy":
			ev_type = "pact"
	if vassal_of != "" and vassal_turns > 0:
		var v_lbl := EvoI18n.t(lang, "badge.vassal") if vassal_of == other_id else EvoI18n.t(lang, "badge.overlord")
		status_parts.append("👑 %s %dt" % [v_lbl, vassal_turns])
		if ev_type == "diplomacy":
			ev_type = "vassal"
	if truce_turns > 0:
		status_parts.append("🏳 %dt" % truce_turns)
		if ev_type == "diplomacy":
			ev_type = "truce"
	if proposal_kind != "":
		status_parts.append("✦ %s" % format_proposal_kind(proposal_kind, lang))
		if ev_type == "diplomacy":
			ev_type = "demand_tribute" if proposal_kind == "tribute" else ("offer_union" if proposal_kind == "union" else "offer_pact")
	if cb_turns > 0:
		status_parts.append("CB %dt" % cb_turns)
		danger = true
		if ev_type == "diplomacy":
			ev_type = "war"
	if trade_count > 0 and ev_type == "diplomacy":
		ev_type = "trade"

	var clean_nm := clean_deme_name(od)
	var status_str := (" · " + " ".join(status_parts)) if not status_parts.is_empty() else ""
	var text := "%s %s · %+.2f %s%s" % [str(strat_info["icon"]), clean_nm, my_op, opinion_word(my_op, lang), status_str]

	var tip_lines: Array[String] = [
		"%s (%s) · %s" % [clean_nm, od.hex_id, str(strat_info["name"])],
		"%s: %+.2f (%s) · %s: %+.2f (%s)" % [
			EvoI18n.t(lang, "diplomacy.us_to_them"), my_op, opinion_word(my_op, lang),
			EvoI18n.t(lang, "diplomacy.them_to_us"), their_op, opinion_word(their_op, lang)
		]
	]
	if my_griev > 0.01 or my_fav > 0.01 or trade_count > 0:
		tip_lines.append("%s: %.0f%% · %s: %.0f%% · %s ×%d" % [
			EvoI18n.t(lang, "ui.grievance"), my_griev * 100.0,
			EvoI18n.t(lang, "ui.favor"), my_fav * 100.0,
			EvoI18n.t(lang, "badge.trades"), trade_count
		])
	if last_event != "":
		tip_lines.append(last_event)

	return {
		"is_isolated": false,
		"text": text,
		"tooltip": "\n".join(tip_lines),
		"hex_id": od.hex_id,
		"deme_id": od.id,
		"name": clean_nm,
		"color": Color.from_string(od.color, EvoUiStyle.ACCENT_BRASS),
		"strategy_name": str(strat_info["name"]),
		"strategy_icon": str(strat_info["icon"]),
		"strategy_color": strat_info["color"] as Color,
		"my_opinion": my_op,
		"their_opinion": their_op,
		"my_grievance": my_griev,
		"my_favor": my_fav,
		"their_grievance": their_griev,
		"their_favor": their_fav,
		"pact_turns": pact_turns,
		"feud_turns": feud_turns,
		"vassal_of": vassal_of,
		"vassal_turns": vassal_turns,
		"truce_turns": truce_turns,
		"trade_count": trade_count,
		"proposal_from": proposal_from,
		"proposal_kind": proposal_kind,
		"proposal_amount": proposal_amount,
		"proposal_turns_left": proposal_turns_left(rel, world_state.generation) if (has_rel and proposal_kind != "") else 0,
		"casus_belli_turns": cb_turns,
		"is_besieging": is_besieging,
		"event_type": ev_type,
		"last_event": last_event,
		"danger": danger
	}


static func collect_rural_hinterland(state: EvoTypes.WorldState, d: EvoTypes.Deme) -> Dictionary:
	return {
		"cells": EvoRuralHinterland.owned_hexes(d, state),
		"quota": EvoRuralHinterland.deme_rural_quota(d, state),
		"yield_est": EvoRuralHinterland.rural_yield_estimate(d, state)
	}


static func format_trait_info(state: EvoTypes.WorldState, trait_id: String, is_cultural: bool, lang: String) -> Dictionary:
	var t_name := trait_id
	var tip := trait_id
	if state.traits_catalog.has(trait_id):
		var tr: EvoTypes.TraitDef = state.traits_catalog[trait_id]
		t_name = EvoI18n.trait_name(lang, tr)
		var t_desc := EvoI18n.trait_description(lang, tr)
		var v := tr.vector
		tip = "%s\n%s\n%s: %+.2f | %s: %+.2f | %s: %+.2f\n%s: %+.2f | %s: %+.2f | %s: %.2f" % [
			t_name,
			t_desc,
			EvoI18n.t(lang, "axis.metabolic_cost"), v.metabolic_cost,
			EvoI18n.t(lang, "axis.extraction_efficiency"), v.extraction_efficiency,
			EvoI18n.t(lang, "axis.ecological_impact"), v.ecological_impact,
			EvoI18n.t(lang, "axis.spatial_mobility"), v.spatial_mobility,
			EvoI18n.t(lang, "axis.social_cohesion"), v.social_cohesion,
			EvoI18n.t(lang, "axis.transmission_threshold"), v.transmission_threshold
		]
	return {
		"name": t_name,
		"tooltip": tip,
		"is_cultural": is_cultural
	}


static func clean_deme_name(od: EvoTypes.Deme) -> String:
	var suffix := "(%s)" % od.hex_id
	var base := od.name
	if base.ends_with(suffix):
		base = base.substr(0, base.length() - suffix.length()).strip_edges()
	return base


static func format_short_deme_label(od: EvoTypes.Deme) -> String:
	var base := clean_deme_name(od)
	if base.length() > 22:
		base = base.substr(0, 21) + "…"
	return "%s (%s)" % [base, od.hex_id]


static func resolve_reason_text(d: EvoTypes.Deme, lang: String) -> String:
	var is_pending := EvoDecisionModel.has_pending_jobs() and d.last_confidence <= 0.001 and d.last_reason == ""
	if is_pending:
		return EvoI18n.t(lang, "ui.deliberating") + "…"
	if d.last_reason != "":
		return d.last_reason
	var chosen_key := str(d.chosen_action["key"])
	if chosen_key != "none" and d.action_forecasts.has(chosen_key):
		return str(d.action_forecasts[chosen_key])
	if d.domestic_forecasts.has(d.domestic_action):
		return str(d.domestic_forecasts[d.domestic_action])
	return EvoUiStyle.tr_text(lang, "Evaluación inicial de hábitat.", "Initial habitat evaluation.")
