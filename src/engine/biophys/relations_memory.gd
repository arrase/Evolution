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
	var rel := EvoTypes.get_relation(state, a.id, b.id)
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
	var rel := EvoTypes.get_relation(state, a.id, b.id)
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
	var rel := EvoTypes.get_relation(state, from.id, to.id)
	rel.proposal_from = from.id
	rel.proposal_kind = kind
	rel.proposal_amount = amount
	rel.proposal_gen = state.generation


## A proposal that `responder` may answer this turn.
static func has_open_proposal(state: EvoTypes.WorldState, proposer_id: String, responder_id: String, kind: String) -> bool:
	var key := EvoTypes.make_pair_key(proposer_id, responder_id)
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


## End-of-turn bookkeeping: timers advance, asymmetric attitudes decay, unanswered proposals record rejection.
static func tick(state: EvoTypes.WorldState, lang: String = "en") -> void:
	resolve_expired_tributes(state, lang)
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.pact_turns > 0:
			rel.pact_turns += 1
		rel.feud_turns = maxi(0, rel.feud_turns - 1)
		rel.truce_turns = maxi(0, rel.truce_turns - 1)
		if rel.vassal_turns > 0:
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

		if rel.proposal_from != "" and (
			(rel.proposal_kind == "tribute" and rel.proposal_gen < state.generation)
			or (rel.proposal_kind != "tribute" and rel.proposal_gen + 1 < state.generation)
		):
			if rel.proposal_kind != "tribute":
				_record_rejected_proposal(state, str(pk), rel, lang)
			clear_proposal(rel)

	for d: EvoTypes.Deme in state.demes.values():
		if d.under_siege_turns > 0:
			d.under_siege_turns -= 1
			if d.under_siege_turns == 0:
				d.besieged_by_id = ""
		var next_cb: Dictionary = {}
		for tid in d.casus_belli.keys():
			var left := int(d.casus_belli[tid]) - 1
			if left > 0 and state.demes.has(tid):
				next_cb[tid] = left
		d.casus_belli = next_cb

	var friendly_pairs: Dictionary = {}
	for fl in state.active_flows:
		if fl.flow_type in ["exchange", "cooperate", "pact"]:
			friendly_pairs[EvoTypes.make_pair_key(fl.from_deme_id, fl.to_deme_id)] = true
	var updated_disused: Array[Dictionary] = []
	for conn in state.disused_connections:
		var pk := EvoTypes.make_pair_key(str(conn["from_deme_id"]), str(conn["to_deme_id"]))
		if friendly_pairs.has(pk):
			continue
		if int(conn["age"]) == 0:
			conn["age"] = 1
		updated_disused.append(conn)
	state.disused_connections = updated_disused


static func _record_rejected_proposal(state: EvoTypes.WorldState, pair_key: String, rel: EvoTypes.Relation, lang: String) -> void:
	var proposer_id := rel.proposal_from
	var responder_id := EvoTypes.pair_partner(pair_key, proposer_id)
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
	var from_hex := EvoSettlementPhase.closest_urban_hex_to(responder, proposer, state)
	var to_hex := EvoSettlementPhase.closest_urban_hex_to(proposer, responder, state)
	EvoTypes.push_event(state, "proposal_rejected", from_hex, to_hex, responder.id, proposer.id, 0.0, 0, {"proposal_kind": kind, "casus_belli": false})
	var params := {"actor": responder.name, "target": proposer.name, "kind": kind, "hex": responder.hex_id}
	EvoSettlementPhase.chronicle(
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
	var target_id := EvoTypes.pair_partner(pair_key, demander_id)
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
	var from_hex := EvoSettlementPhase.closest_urban_hex_to(target, demander, state)
	var to_hex := EvoSettlementPhase.closest_urban_hex_to(demander, target, state)
	EvoTypes.push_event(state, "proposal_rejected", from_hex, to_hex, target.id, demander.id, rel.proposal_amount, 0, {"proposal_kind": "tribute", "casus_belli": true})
	var params := {"actor": target.name, "target": demander.name, "kind": "tribute", "hex": target.hex_id}
	EvoSettlementPhase.chronicle(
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
		var partner_id := EvoTypes.pair_partner(str(pk), victim.id)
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
