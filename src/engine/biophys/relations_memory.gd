class_name EvoRelations
extends RefCounted

## Directed bilateral opinions, grievances, favors, vassalage, feuds, truces,
## proposals, public reputation, and separated domestic vs episodic social memory.

const MEMORY_LENGTH := 12
const SOCIAL_MEMORY_LENGTH := 10


static func remember(deme: EvoTypes.Deme, state: EvoTypes.WorldState, text: String) -> void:
	deme.memory.push_front("T%d: %s" % [state.generation, text])
	if deme.memory.size() > MEMORY_LENGTH:
		deme.memory.resize(MEMORY_LENGTH)


static func add_social_memory(deme: EvoTypes.Deme, state: EvoTypes.WorldState, text: String) -> void:
	deme.social_memory.push_front("T%d: %s" % [state.generation, text])
	if deme.social_memory.size() > SOCIAL_MEMORY_LENGTH:
		deme.social_memory.resize(SOCIAL_MEMORY_LENGTH)


static func posture_tag(deme: EvoTypes.Deme) -> String:
	if deme.defense_posture == "patrol_fields":
		return " [patrolling fields]"
	if deme.defense_posture == "mobilized_garrison":
		return " [garrisoned]"
	return ""


static func record(state: EvoTypes.WorldState, a: EvoTypes.Deme, b: EvoTypes.Deme, trust_delta: float, event_text: String) -> EvoTypes.Relation:
	var rel := EvoRelationsStore.get_relation(state, a.id, b.id)
	rel.adjust_opinion(a.id, trust_delta)
	rel.adjust_opinion(b.id, trust_delta)
	rel.last_event = "T%d %s" % [state.generation, event_text]
	return rel


static func record_asymmetric(
	state: EvoTypes.WorldState,
	a: EvoTypes.Deme,
	b: EvoTypes.Deme,
	delta_a: float,
	delta_b: float,
	event_text: String
) -> EvoTypes.Relation:
	var rel := EvoRelationsStore.get_relation(state, a.id, b.id)
	rel.adjust_opinion(a.id, delta_a)
	rel.adjust_opinion(b.id, delta_b)
	rel.last_event = "T%d %s" % [state.generation, event_text]
	return rel


static func start_feud(rel: EvoTypes.Relation, turns: int) -> void:
	rel.feud_turns = maxi(rel.feud_turns, turns)
	rel.pact_turns = 0
	rel.truce_turns = 0
	rel.vassal_of = ""
	rel.vassal_turns = 0
	rel.proposal_from = ""
	rel.proposal_kind = ""
	rel.proposal_amount = 0.0
	rel.proposal_gen = -1


static func adjust_reputation(deme: EvoTypes.Deme, delta: float) -> void:
	deme.reputation = snappedf(clampf(deme.reputation + delta, -1.0, 1.0), 0.0001)


static func propose(state: EvoTypes.WorldState, from: EvoTypes.Deme, to: EvoTypes.Deme, kind: String, amount: float) -> void:
	var rel := EvoRelationsStore.get_relation(state, from.id, to.id)
	rel.proposal_from = from.id
	rel.proposal_kind = kind
	rel.proposal_amount = amount
	rel.proposal_gen = state.generation


## A proposal that `responder` may answer this turn.
static func has_open_proposal(state: EvoTypes.WorldState, proposer_id: String, responder_id: String, kind: String) -> bool:
	var key := EvoRelationsStore.make_pair_key(proposer_id, responder_id)
	if not state.relations.has(key):
		return false
	var rel: EvoTypes.Relation = state.relations[key]
	return rel.proposal_from == proposer_id and rel.proposal_kind == kind


static func clear_proposal(rel: EvoTypes.Relation) -> void:
	rel.proposal_from = ""
	rel.proposal_kind = ""
	rel.proposal_amount = 0.0
	rel.proposal_gen = -1


static func resolve_expired_tributes(state: EvoTypes.WorldState, lang: String) -> void:
	for pk in state.relations.keys():
		if not state.relations.has(pk):
			continue
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.proposal_from != "" and rel.proposal_kind == "tribute" and rel.proposal_gen < state.generation:
			_refuse_tribute(state, str(pk), rel, lang)
			clear_proposal(rel)


## Captures pre-turn timer values so timers set during the current turn do not suffer a same-turn -1 deduction.
static func snapshot_active_timers(state: EvoTypes.WorldState) -> Dictionary:
	var rel_timers: Dictionary = {}
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		rel_timers[pk] = {
			"pact": rel.pact_turns,
			"feud": rel.feud_turns,
			"truce": rel.truce_turns,
			"vassal": rel.vassal_turns
		}
	var siege_timers: Dictionary = {}
	var cb_timers: Dictionary = {}
	for did in state.demes.keys():
		var d: EvoTypes.Deme = state.demes[did]
		if d.under_siege_turns > 0:
			siege_timers[did] = d.under_siege_turns
		if not d.casus_belli.is_empty():
			cb_timers[did] = d.casus_belli.duplicate()
	return {
		"rel": rel_timers,
		"siege": siege_timers,
		"cb": cb_timers
	}


## Advances diplomatic, siege, and casus-belli timers by one turn and decays attitudes.
## When `pre_snapshot` is supplied, timers newly set or raised during this turn keep their full duration.
static func tick_timers(state: EvoTypes.WorldState, pre_snapshot: Dictionary = {}) -> void:
	var use_all := pre_snapshot.is_empty()
	var prev_rels: Dictionary = pre_snapshot["rel"] if not use_all else {}
	var prev_sieges: Dictionary = pre_snapshot["siege"] if not use_all else {}
	var prev_cbs: Dictionary = pre_snapshot["cb"] if not use_all else {}

	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		var pr: Dictionary = prev_rels[pk] if (not use_all and prev_rels.has(pk)) else {}
		var prev_pact := int(pr["pact"]) if not pr.is_empty() else 0
		var prev_feud := int(pr["feud"]) if not pr.is_empty() else 0
		var prev_truce := int(pr["truce"]) if not pr.is_empty() else 0
		var prev_vassal := int(pr["vassal"]) if not pr.is_empty() else 0

		if rel.pact_turns > 0 and (use_all or prev_pact > 0):
			rel.pact_turns += 1
		if rel.feud_turns > 0 and (use_all or (prev_feud > 0 and rel.feud_turns <= prev_feud)):
			rel.feud_turns -= 1
		if rel.truce_turns > 0 and (use_all or (prev_truce > 0 and rel.truce_turns <= prev_truce)):
			rel.truce_turns -= 1
		if rel.vassal_turns > 0 and (use_all or (prev_vassal > 0 and rel.vassal_turns <= prev_vassal)):
			rel.vassal_turns -= 1
			if rel.vassal_turns == 0:
				rel.vassal_of = ""
		if rel.pact_turns == 0 and rel.feud_turns == 0:
			rel.opinion_a_to_b = snappedf(move_toward(rel.opinion_a_to_b, 0.0, 0.025), 0.0001)
			rel.opinion_b_to_a = snappedf(move_toward(rel.opinion_b_to_a, 0.0, 0.025), 0.0001)
			rel.sync_trust()
		rel.grievance_a = snappedf(maxf(0.0, rel.grievance_a - 0.03), 0.0001)
		rel.grievance_b = snappedf(maxf(0.0, rel.grievance_b - 0.03), 0.0001)
		rel.favor_a = snappedf(maxf(0.0, rel.favor_a - 0.03), 0.0001)
		rel.favor_b = snappedf(maxf(0.0, rel.favor_b - 0.03), 0.0001)

	for d: EvoTypes.Deme in state.demes.values():
		var prev_siege := int(prev_sieges[d.id]) if (not use_all and prev_sieges.has(d.id)) else 0
		if d.under_siege_turns > 0 and (use_all or (prev_siege > 0 and d.under_siege_turns <= prev_siege)):
			d.under_siege_turns -= 1
			if d.under_siege_turns == 0:
				d.besieged_by_id = ""
		var prev_cb_map: Dictionary = prev_cbs[d.id] if (not use_all and prev_cbs.has(d.id)) else {}
		var next_cb: Dictionary = {}
		for tid in d.casus_belli.keys():
			if not state.demes.has(tid):
				continue
			var cur_cb := int(d.casus_belli[tid])
			var prev_cb := int(prev_cb_map[tid]) if prev_cb_map.has(tid) else 0
			if use_all or (prev_cb > 0 and cur_cb <= prev_cb):
				var left := cur_cb - 1
				if left > 0:
					next_cb[tid] = left
			elif cur_cb > 0:
				next_cb[tid] = cur_cb
		d.casus_belli = next_cb


## End-of-turn proposal expiration and disused road aging.
static func expire_proposals(state: EvoTypes.WorldState, lang: String = "en") -> void:
	resolve_expired_tributes(state, lang)
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.proposal_from != "" and rel.proposal_kind != "tribute" and rel.proposal_gen + 1 < state.generation:
			_record_rejected_proposal(state, str(pk), rel, lang)
			clear_proposal(rel)

	var friendly_pairs: Dictionary = {}
	for fl in state.active_flows:
		if fl.flow_type in ["exchange", "cooperate", "pact"]:
			friendly_pairs[EvoRelationsStore.make_pair_key(fl.from_deme_id, fl.to_deme_id)] = true
	var updated_disused: Array[Dictionary] = []
	for conn in state.disused_connections:
		var pk := EvoRelationsStore.make_pair_key(str(conn["from_deme_id"]), str(conn["to_deme_id"]))
		if friendly_pairs.has(pk):
			continue
		if int(conn["age"]) == 0:
			conn["age"] = 1
		updated_disused.append(conn)
	state.disused_connections = updated_disused


static func tick(state: EvoTypes.WorldState, lang: String = "en") -> void:
	tick_timers(state)
	expire_proposals(state, lang)


static func _record_rejected_proposal(state: EvoTypes.WorldState, pair_key: String, rel: EvoTypes.Relation, lang: String) -> void:
	var proposer_id := rel.proposal_from
	var responder_id := EvoRelationsStore.pair_partner(pair_key, proposer_id)
	if not state.demes.has(proposer_id) or not state.demes.has(responder_id):
		return
	var proposer: EvoTypes.Deme = state.demes[proposer_id]
	var responder: EvoTypes.Deme = state.demes[responder_id]
	var kind := rel.proposal_kind
	rel.adjust_opinion(proposer.id, -0.08)
	rel.last_event = "T%d %s declined %s's %s offer" % [state.generation, responder.name, proposer.name, kind]
	remember(proposer, state, "%s declined your %s proposal." % [responder.name, kind])
	add_social_memory(proposer, state, "%s declined your %s proposal." % [responder.name, kind])
	add_social_memory(responder, state, "You declined %s's %s proposal." % [proposer.name, kind])
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(responder, proposer, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(proposer, responder, state)
	EvoTypes.push_event(state, "proposal_rejected", from_hex, to_hex, responder.id, proposer.id, 0.0, 0, {"proposal_kind": kind, "casus_belli": false})
	var params := {"actor": responder.name, "target": proposer.name, "kind": kind, "hex": responder.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-reject-%d-%s-%s" % [state.generation, responder.id, proposer.id],
		"proposal_rejected",
		lang,
		"chronicle_proposal_rejected",
		params,
		responder.hex_id,
		responder,
		proposer.hex_id,
		proposer
	)


static func _refuse_tribute(state: EvoTypes.WorldState, pair_key: String, rel: EvoTypes.Relation, lang: String) -> void:
	var demander_id := rel.proposal_from
	var target_id := EvoRelationsStore.pair_partner(pair_key, demander_id)
	if not state.demes.has(demander_id) or not state.demes.has(target_id):
		return
	var demander: EvoTypes.Deme = state.demes[demander_id]
	var target: EvoTypes.Deme = state.demes[target_id]
	rel.feud_turns = maxi(rel.feud_turns, EvoPayoffs.FEUD_AFTER_REFUSED_TRIBUTE)
	rel.adjust_opinion(demander.id, -0.25)
	rel.adjust_opinion(target.id, -0.20)
	rel.adjust_grievance(target.id, 0.15)
	demander.casus_belli[target.id] = 2
	rel.last_event = "T%d %s refused tribute to %s (casus belli)" % [state.generation, target.name, demander.name]
	remember(demander, state, "%s refused your tribute demand (2-turn casus belli)." % target.name)
	remember(target, state, "You refused %s's tribute demand." % demander.name)
	add_social_memory(demander, state, "%s defied your tribute demand (+casus belli for 2t)." % target.name)
	add_social_memory(target, state, "You defied %s's tribute demand (feud ignited)." % demander.name)
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(target, demander, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(demander, target, state)
	EvoTypes.push_event(state, "proposal_rejected", from_hex, to_hex, target.id, demander.id, rel.proposal_amount, 0, {"proposal_kind": "tribute", "casus_belli": true})
	var params := {"actor": target.name, "target": demander.name, "kind": "tribute", "hex": target.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-refuse-tribute-%d-%s-%s" % [state.generation, target.id, demander.id],
		"proposal_rejected",
		lang,
		"chronicle_proposal_rejected",
		params,
		target.hex_id,
		target,
		demander.hex_id,
		demander
	)


static func record_ally_destroyed(state: EvoTypes.WorldState, victim: EvoTypes.Deme) -> void:
	for pk in state.relations.keys():
		var partner_id := EvoRelationsStore.pair_partner(str(pk), victim.id)
		if partner_id == "" or not state.demes.has(partner_id):
			continue
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.pact_turns > 0 or rel.get_opinion_from(partner_id) >= 0.30:
			var ally: EvoTypes.Deme = state.demes[partner_id]
			add_social_memory(ally, state, "Your ally %s was destroyed at (%s)." % [victim.name, victim.hex_id])


static func trust_word(trust: float) -> String:
	if trust >= 0.5:
		return "high"
	if trust >= 0.15:
		return "good"
	if trust > -0.15:
		return "neutral"
	if trust > -0.5:
		return "low"
	return "hostile"


static func reputation_word(reputation: float, lang: String = "en") -> String:
	if reputation >= 0.3:
		return EvoI18n.t(lang, "reputation.generous_reliable")
	if reputation >= 0.1:
		return EvoI18n.t(lang, "reputation.reliable")
	if reputation > -0.15:
		return EvoI18n.t(lang, "reputation.unremarkable")
	if reputation > -0.4:
		return EvoI18n.t(lang, "reputation.aggressive")
	return EvoI18n.t(lang, "reputation.treacherous")
