class_name EvoActionMenu
extends RefCounted

## Feasible, targeted actions for a settlement this turn.

const MAX_NEIGHBORS := 4
const MAX_SETTLE_OPTIONS := 3
const MAX_OPTIONS := 18
const MAX_EMERGENT_CULTURAL := EvoPayoffs.MAX_EMERGENT_CULTURAL


static func option(action_type: String, target: String = "") -> Dictionary:
	return {
		"key": action_type if target == "" else "%s:%s" % [action_type, target],
		"type": action_type,
		"target": target
	}


static func parse_key(key: String) -> Dictionary:
	var sep := key.find(":")
	return option(key, "") if sep < 0 else option(key.substr(0, sep), key.substr(sep + 1))


static func is_passable(cell: EvoTypes.HexCell) -> bool:
	return EvoSpatial.is_passable(cell)


static func is_passable_for(cell: EvoTypes.HexCell, mobility: float = 0.0) -> bool:
	return EvoSpatial.is_passable_with_mobility(cell, mobility)


static func max_settle_hops(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	return EvoSpatial.max_settle_hops(deme, state)


static func passable_hop_distance(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState, max_hops: int = 2) -> int:
	return EvoSpatial.passable_hop_distance(a, b, state, max_hops)


static func has_territorial_contact(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	return EvoSpatial.has_territorial_contact(a, b, state)


static func has_social_contact(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	return EvoSpatial.has_social_contact(a, b, state)


static func can_reach_for_conquest(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	return EvoSpatial.can_reach_for_conquest(a, b, state)


static func contact_demes(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[EvoTypes.Deme]:
	return EvoSpatial.contact_demes(deme, state)


static func settle_corridor_hops(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Dictionary:
	return EvoSpatial.settle_corridor_hops(deme, state)


static func settle_hop_distance(deme: EvoTypes.Deme, target_hex_id: String, state: EvoTypes.WorldState) -> int:
	return EvoSpatial.settle_hop_distance(deme, target_hex_id, state)


static func settle_targets_with_hops(deme: EvoTypes.Deme, state: EvoTypes.WorldState, hops: Dictionary) -> Array[EvoTypes.HexCell]:
	return EvoSpatial.settle_targets_with_hops(deme, state, hops)


static func settle_targets(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[EvoTypes.HexCell]:
	return EvoSpatial.settle_targets(deme, state)


static func can_unite_pair(a: EvoTypes.Deme, b: EvoTypes.Deme) -> bool:
	if EvoPayoffs.union_kind(a, b) == "walled_union":
		return a.urban_hex_ids.size() + b.urban_hex_ids.size() <= EvoTypes.MAX_URBAN_HEXES
	return maxi(a.get_village_tier(), b.get_village_tier()) >= 2


static func _salience(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState) -> float:
	var key := EvoRelationsStore.make_pair_key(deme.id, other.id)
	var dist := EvoSpatial.min_urban_distance(deme, other, state)
	var score := float(other.population) + float(maxi(0, 4 - dist)) * 250.0
	if deme.besieged_by_id == other.id and deme.under_siege_turns > 0:
		score += 8000.0
	var rel: EvoTypes.Relation = state.relations.get(key, null)
	if rel != null:
		if rel.proposal_from == other.id:
			score += 10000.0
		if rel.vassal_turns > 0 and (rel.vassal_of == other.id or rel.vassal_of == deme.id):
			score += 5000.0
		if rel.feud_turns > 0:
			score += 2000.0
		if rel.pact_turns > 0:
			score += 1000.0
	if other.lineage_id != deme.lineage_id:
		score += 1200.0
	return score


static func _sort_contacts_by_salience(deme: EvoTypes.Deme, contacts: Array[EvoTypes.Deme], state: EvoTypes.WorldState) -> Array[EvoTypes.Deme]:
	if contacts.size() <= 1:
		return contacts
	var scores: Dictionary = {}
	for other in contacts:
		scores[other.id] = _salience(deme, other, state)
	contacts.sort_custom(func(a: EvoTypes.Deme, b: EvoTypes.Deme) -> bool:
		var sa := float(scores[a.id])
		var sb := float(scores[b.id])
		if not is_equal_approx(sa, sb):
			return sa > sb
		return a.id < b.id
	)
	return contacts


static func sorted_contact_demes(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[EvoTypes.Deme]:
	return _sort_contacts_by_salience(deme, EvoSpatial.contact_demes(deme, state), state)


## Precomputes per-deme contacts and settle corridors once per turn.
static func build_contact_cache(state: EvoTypes.WorldState) -> Dictionary:
	var cache: Dictionary = {}
	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		if not state.cells.has(deme.hex_id) or deme.population <= 0:
			continue
		var contacts := sorted_contact_demes(deme, state)
		var s_hops := EvoSpatial.settle_corridor_hops(deme, state)
		var s_targets := EvoSpatial.settle_targets_with_hops(deme, state, s_hops)
		cache[did] = {
			"contacts": contacts,
			"settle_hops": s_hops,
			"settle_targets": s_targets
		}
	return cache


static func threat_counts_from(
	deme: EvoTypes.Deme,
	contacts: Array[EvoTypes.Deme],
	state: EvoTypes.WorldState
) -> Vector2i:
	var seen: Dictionary = {deme.id: true}
	var total := 0
	var feuds := 0
	for other in contacts:
		if seen.has(other.id):
			continue
		seen[other.id] = true
		var pk := EvoRelationsStore.make_pair_key(deme.id, other.id)
		var rel: EvoTypes.Relation = state.relations.get(pk, null)
		# Subjugated vassals can legally revolt even during the post-tribute truce.
		if rel != null and rel.vassal_turns > 0 and rel.vassal_of == deme.id and other.population >= 30:
			total += 1
			continue
		if other.population < 35:
			continue
		if rel != null and (rel.pact_turns > 0 or rel.truce_turns > 0 or (rel.vassal_turns > 0 and rel.vassal_of == other.id)):
			continue
		var trust := rel.trust if rel != null else 0.0
		var has_feud := rel != null and rel.feud_turns > 0
		if other.lineage_id != deme.lineage_id or trust < 0.15 or has_feud:
			total += 1
			if has_feud:
				feuds += 1
	return Vector2i(total, feuds)


static func raid_threat_counts(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Vector2i:
	return threat_counts_from(deme, EvoSpatial.contact_demes(deme, state), state)


static func build_domestic(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[String]:
	var options: Array[String] = ["forage", "intensify"]
	if EvoPayoffs.can_fortify(deme, state.cells[deme.hex_id]):
		options.append("fortify")
	if EvoPayoffs.can_innovate(deme, state):
		options.append("innovate")
	return options


static func _collect_pending_responses(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> Array[Dictionary]:
	var proposals: Array = []
	if turn_ctx.has("pending_by_deme"):
		var pending_map: Dictionary = turn_ctx["pending_by_deme"]
		if pending_map.has(deme.id):
			proposals = pending_map[deme.id]
	else:
		for pk in state.relations.keys():
			var rel: EvoTypes.Relation = state.relations[pk]
			if rel.proposal_from == "" or rel.proposal_from == deme.id:
				continue
			var partner_id := EvoRelationsStore.pair_partner(str(pk), deme.id)
			if partner_id == "" or rel.proposal_from != partner_id or not state.demes.has(partner_id):
				continue
			proposals.append({"proposer_id": partner_id, "kind": rel.proposal_kind, "rel": rel})
		proposals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a["proposer_id"]) < str(b["proposer_id"])
		)

	var responses: Array[Dictionary] = []
	for item in proposals:
		var proposer_id := str(item["proposer_id"])
		if not state.demes.has(proposer_id):
			continue
		var other: EvoTypes.Deme = state.demes[proposer_id]
		if other.population <= 0:
			continue
		var rel: EvoTypes.Relation = item["rel"]
		match str(item["kind"]):
			"pact":
				responses.append(option("accept_pact", proposer_id))
			"union":
				if (
					EvoSpatial.min_urban_distance(deme, other, state) == 1
					and rel.trust >= EvoPayoffs.UNION_MIN_TRUST
					and can_unite_pair(deme, other)
				):
					responses.append(option("accept_union", proposer_id))
			"tribute":
				responses.append(option("pay_tribute", proposer_id))
	return responses


static func _build_neighbor_tracks(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	p_contacts: Array[EvoTypes.Deme],
	raid_cache: Dictionary,
	turn_ctx: Dictionary
) -> Dictionary:
	var dip_tracks: Array = []
	var mil_tracks: Array = []
	for other: EvoTypes.Deme in p_contacts.slice(0, MAX_NEIGHBORS):
		var key := EvoRelationsStore.make_pair_key(deme.id, other.id)
		var rel: EvoTypes.Relation = state.relations.get(key, null)
		var pact_turns := rel.pact_turns if rel != null else 0
		var feud_turns := rel.feud_turns if rel != null else 0
		var truce_turns := rel.truce_turns if rel != null else 0
		var trust := rel.trust if rel != null else 0.0
		var proposal_from := rel.proposal_from if rel != null else ""
		var is_vassal_of_other := rel != null and rel.vassal_turns > 0 and rel.vassal_of == other.id
		var is_overlord_of_other := rel != null and rel.vassal_turns > 0 and rel.vassal_of == deme.id

		var dip_opts: Array[Dictionary] = []
		var mil_opts: Array[Dictionary] = []
		var urban_dist := EvoSpatial.min_urban_distance(deme, other, state)

		var can_aid := (
			feud_turns == 0
			and trust >= EvoPayoffs.UNILATERAL_TRADE_MIN_TRUST
			and deme.energy_reserves >= 35.0
			and other.energy_reserves < EvoPayoffs.storage_cap(other) * 0.85
		)
		if feud_turns == 0 and trust >= EvoPayoffs.UNILATERAL_TRADE_MIN_TRUST:
			dip_opts.append(option("trade", other.id))
			if can_aid and other.get_vital_status() == "starving":
				dip_opts.append(option("aid", other.id))
				can_aid = false

		if (
			urban_dist == 1
			and pact_turns >= 3
			and trust >= EvoPayoffs.UNION_MIN_TRUST
			and proposal_from == ""
			and can_unite_pair(deme, other)
		):
			dip_opts.push_front(option("unite", other.id))

		if is_vassal_of_other:
			if deme.population >= 30:
				mil_opts.append(option("revolt", other.id))
		elif pact_turns > 0:
			dip_opts.append(option("break_pact", other.id))
			if deme.population >= 35 and truce_turns == 0:
				mil_opts.append(option("betray", other.id))
		else:
			if proposal_from == "" and not is_overlord_of_other and (feud_turns > 0 or trust >= EvoPayoffs.PACT_MIN_TRUST):
				dip_opts.append(option("offer_pact", other.id))
			if truce_turns == 0 and not is_overlord_of_other:
				if deme.population >= 35 and (other.defense_tier < 3 or EvoPayoffs.closest_defender_field(deme, other, state, turn_ctx) != null):
					mil_opts.append(option("raid", other.id))
				if deme.population >= 65 and EvoSpatial.can_reach_for_conquest(deme, other, state):
					mil_opts.append(option("conquer", other.id))
				if proposal_from == "" and other.energy_reserves >= 18.0:
					var odds_n := EvoPayoffs.raid_odds(deme, other, state, false, turn_ctx)
					raid_cache[other.id] = odds_n
					if float(odds_n["p_win"]) >= 0.28:
						mil_opts.append(option("demand_tribute", other.id))
		if can_aid:
			dip_opts.append(option("aid", other.id))

		dip_tracks.append(dip_opts)
		mil_tracks.append(mil_opts)
	return {"dip": dip_tracks, "mil": mil_tracks}


static func _interleave_tracks(primary_tracks: Array, secondary_tracks: Array) -> Array[Dictionary]:
	var interleaved: Array[Dictionary] = []
	# Pass 1: guarantee every salient neighbor gets both a primary and secondary option first.
	for i in range(primary_tracks.size()):
		var p_arr: Array[Dictionary] = primary_tracks[i]
		var s_arr: Array[Dictionary] = secondary_tracks[i]
		if not p_arr.is_empty():
			interleaved.append(p_arr[0])
		if not s_arr.is_empty():
			interleaved.append(s_arr[0])
	# Pass 2: deepen top salient neighbors across both tracks so conquer/tribute/pact/aid are never starved.
	for i in range(primary_tracks.size()):
		var p_arr: Array[Dictionary] = primary_tracks[i]
		var s_arr: Array[Dictionary] = secondary_tracks[i]
		var depth_max := maxi(p_arr.size(), s_arr.size())
		for depth in range(1, depth_max):
			if depth < p_arr.size():
				interleaved.append(p_arr[depth])
			if depth < s_arr.size():
				interleaved.append(s_arr[depth])
	return interleaved


static func build(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[Dictionary]:
	var hops := EvoSpatial.settle_corridor_hops(deme, state)
	var targets := EvoSpatial.settle_targets_with_hops(deme, state, hops)
	return build_with_targets(deme, state, targets, sorted_contact_demes(deme, state), {})


static func build_with_targets(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	s_targets: Array[EvoTypes.HexCell],
	p_contacts: Array[EvoTypes.Deme],
	raid_cache: Dictionary,
	turn_ctx: Dictionary = {}
) -> Array[Dictionary]:
	var settle_opts: Array[Dictionary] = []
	var settle_cap := 2 if not p_contacts.is_empty() else MAX_SETTLE_OPTIONS
	if deme.population >= EvoPayoffs.settle_min_pop(deme) and deme.energy_reserves >= EvoPayoffs.settle_min_reserves(deme):
		for target: EvoTypes.HexCell in s_targets.slice(0, settle_cap):
			settle_opts.append(option("settle", target.id))

	var responses := _collect_pending_responses(deme, state, turn_ctx)
	var tracks := _build_neighbor_tracks(deme, state, p_contacts, raid_cache, turn_ctx)
	var martial_first := float(deme.ethos["martial"]) > 0.25
	var primary_tracks: Array = tracks["mil"] if martial_first else tracks["dip"]
	var secondary_tracks: Array = tracks["dip"] if martial_first else tracks["mil"]
	var interleaved := _interleave_tracks(primary_tracks, secondary_tracks)

	# Keep "none" strictly at index 0 so safe fallbacks never execute diplomatic responses.
	var combined: Array[Dictionary] = [option("none")]
	combined.append_array(responses)
	combined.append_array(settle_opts)
	combined.append_array(interleaved)
	if combined.size() > MAX_OPTIONS:
		combined.resize(MAX_OPTIONS)
	return combined
