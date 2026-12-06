class_name EvoDiplomacyPhase
extends RefCounted

## Resolves peaceful & coercive diplomatic actions: aid, pacts, break_pact, tribute/vassalage, and unions.


static func adjacent_target(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> EvoTypes.Deme:
	return EvoSpatial.adjacent_target(deme, state)


static func social_target(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> EvoTypes.Deme:
	return EvoSpatial.social_target(deme, state)


static func _living_target(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> EvoTypes.Deme:
	var target_id := str(deme.chosen_action["target"])
	if not state.demes.has(target_id):
		return null
	var other: EvoTypes.Deme = state.demes[target_id]
	return other if other.population > 0 else null


static func _collect_vassal_tithes(state: EvoTypes.WorldState) -> void:
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.vassal_turns <= 0 or rel.vassal_of == "":
			continue
		var overlord_id := rel.vassal_of
		var vassal_id := EvoRelationsStore.pair_partner(str(pk), overlord_id)
		if not state.demes.has(overlord_id) or not state.demes.has(vassal_id):
			rel.vassal_of = ""
			rel.vassal_turns = 0
			continue
		var overlord: EvoTypes.Deme = state.demes[overlord_id]
		var vassal: EvoTypes.Deme = state.demes[vassal_id]
		if str(vassal.chosen_action["type"]) == "revolt" and str(vassal.chosen_action["target"]) == overlord_id:
			continue
		var tithe := minf(vassal.energy_reserves, roundf(clampf(vassal.energy_reserves * EvoPayoffs.VASSAL_TITHE_RATE, 5.0, 25.0)))
		if tithe <= 0.0:
			continue
		vassal.energy_reserves -= tithe
		overlord.energy_reserves += tithe
		rel.adjust_grievance(vassal.id, 0.08)
		EvoRelations.remember(vassal, state, "Paid %d food vassal tithe to %s (%d turns left)." % [int(tithe), overlord.name, rel.vassal_turns])
		EvoRelations.remember(overlord, state, "Collected %d food vassal tithe from %s." % [int(tithe), vassal.name])
		var from_hex := EvoBiophysHelpers.closest_urban_hex_to(vassal, overlord, state)
		var to_hex := EvoBiophysHelpers.closest_urban_hex_to(overlord, vassal, state)
		EvoBiophysHelpers.push_flow(state, vassal, overlord, "tribute", 0.55)
		EvoTypes.push_event(state, "tribute", from_hex, to_hex, vassal.id, overlord.id, tithe, 0)


static func resolve(state: EvoTypes.WorldState, lang: String, income_by_deme: Dictionary = {}) -> void:
	_collect_vassal_tithes(state)
	for did in state.demes.keys():
		if not state.demes.has(did):
			continue
		var deme: EvoTypes.Deme = state.demes[did]
		var action_type := str(deme.chosen_action["type"])
		if action_type not in ["aid", "offer_pact", "accept_pact", "break_pact", "demand_tribute", "pay_tribute", "unite", "accept_union"]:
			continue
		var other: EvoTypes.Deme
		if action_type in ["unite", "accept_union"]:
			other = EvoSpatial.adjacent_target(deme, state)
		elif action_type in ["accept_pact", "pay_tribute"]:
			other = _living_target(deme, state)
		else:
			other = EvoSpatial.social_target(deme, state)
		if other == null:
			deme.last_outcome = "Your %s could not happen: the target is no longer in contact." % action_type.replace("_", " ")
			continue
		match action_type:
			"aid":
				_aid(deme, other, state, lang)
			"offer_pact":
				_offer(deme, other, state, "pact", lang, income_by_deme)
			"accept_pact":
				if EvoRelations.has_open_proposal(state, other.id, deme.id, "pact"):
					EvoBiophysHelpers.record_baldwin_action(deme, "accept_pact")
					_form_pact(deme, other, state, lang)
				else:
					deme.last_outcome = "That alliance proposal from %s is no longer open." % other.name
			"break_pact":
				_break_pact(deme, other, state, lang)
			"demand_tribute":
				_demand_tribute(deme, other, state, lang)
			"pay_tribute":
				if EvoRelations.has_open_proposal(state, other.id, deme.id, "tribute"):
					_pay_tribute(deme, other, state, lang)
				else:
					deme.last_outcome = "That tribute demand from %s is no longer open." % other.name
			"unite":
				_offer(deme, other, state, "union", lang, income_by_deme)
			"accept_union":
				if EvoRelations.has_open_proposal(state, other.id, deme.id, "union"):
					_accept_union(deme, other, state, lang, income_by_deme)
				else:
					deme.last_outcome = "That union proposal from %s is no longer open." % other.name
	_emit_pact_flows(state)


static func _aid(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState, lang: String) -> void:
	var amount := minf(EvoPayoffs.aid_amount(deme), deme.energy_reserves)
	if amount <= 0.0:
		deme.last_outcome = "You had no food reserves to send to %s." % other.name
		return
	EvoBiophysHelpers.record_baldwin_action(deme, "aid")
	deme.energy_reserves -= amount
	other.energy_reserves += amount
	var rescue := other.get_vital_status() == "starving" or other.energy_reserves - amount < 30.0 or state.weather_phase in ["drought", "frost"]
	var rel := EvoRelations.record_asymmetric(
		state, deme, other, 0.12, 0.35 if rescue else 0.28,
		"%s gave %d food in aid to %s" % [deme.name, int(amount), other.name]
	)
	rel.adjust_favor(other.id, 0.45 if rescue else 0.35)
	EvoRelations.adjust_reputation(deme, 0.08 if rescue else 0.05)
	EvoCulture.evolve_ethos(deme, "communal", 0.06)
	EvoCulture.evolve_ethos(deme, "martial", -0.03)
	EvoCulture.evolve_ethos(other, "communal", 0.04)
	deme.last_outcome = "You gave %d food to %s." % [int(amount), other.name]
	var rescue_tag := " (famine rescue!)" if rescue else ""
	EvoRelations.remember(deme, state, "You gave %d food in aid to %s%s%s." % [int(amount), other.name, rescue_tag, EvoRelations.posture_tag(deme)])
	EvoRelations.remember(other, state, "%s gave you %d food%s." % [deme.name, int(amount), rescue_tag])
	EvoRelations.add_social_memory(deme, state, "Sent %d food in aid to %s%s." % [int(amount), other.name, rescue_tag])
	EvoRelations.add_social_memory(other, state, "%s saved/aided you with %d food (you owe a favor)." % [deme.name, int(amount)])
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(deme, other, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(other, deme, state)
	EvoBiophysHelpers.push_flow(state, deme, other, "cooperate", 0.75 if rescue else 0.6)
	EvoTypes.push_event(state, "aid", from_hex, to_hex, deme.id, other.id, amount, 0, {"is_rescue": rescue})
	var params := {"actor": deme.name, "target": other.name, "amount": str(int(amount)), "hex": other.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-aid-%d-%s-%s" % [state.generation, deme.id, other.id],
		"aid",
		lang,
		"chronicle_aid",
		params,
		deme.hex_id,
		deme,
		other.hex_id,
		other,
		deme.last_reason
	)


static func _offer(
	deme: EvoTypes.Deme,
	other: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	kind: String,
	lang: String,
	income_by_deme: Dictionary
) -> void:
	var rel := EvoRelationsStore.get_relation(state, deme.id, other.id)
	if kind == "union" and rel.feud_turns > 0:
		deme.last_outcome = "%s refuses to talk while the feud lasts." % other.name
		return
	if kind == "union" and rel.trust < EvoPayoffs.UNION_MIN_TRUST:
		deme.last_outcome = "Trust with %s is too low for union." % other.name
		return
	if kind == "pact" and rel.feud_turns == 0 and rel.trust < EvoPayoffs.PACT_MIN_TRUST:
		deme.last_outcome = "Trust with %s is too low for an alliance." % other.name
		return
	if rel.proposal_from != "" and rel.proposal_kind == "tribute":
		deme.last_outcome = "Cannot propose %s while a tribute ultimatum is pending." % kind
		return
	var mutual := rel.proposal_from == other.id and rel.proposal_kind == kind
	if mutual and kind == "pact":
		EvoBiophysHelpers.record_baldwin_action(deme, "offer_pact")
		_form_pact(deme, other, state, lang)
		return
	if mutual and kind == "union":
		_accept_union(deme, other, state, lang, income_by_deme)
		return
	EvoBiophysHelpers.record_baldwin_action(deme, "unite" if kind == "union" else "offer_pact")
	var label := "an alliance" if kind == "pact" else "a union"
	EvoRelations.record(state, deme, other, 0.08, "%s proposed %s to %s" % [deme.name, kind, other.name])
	EvoRelations.propose(state, deme, other, kind, 0.0)
	deme.last_outcome = "You proposed %s to %s; they will answer next turn." % [label, other.name]
	EvoRelations.remember(deme, state, "You proposed %s to %s%s." % [label, other.name, EvoRelations.posture_tag(deme)])
	EvoRelations.add_social_memory(other, state, "%s proposed %s to you." % [deme.name, label])
	var ev_type := "offer_union" if kind == "union" else "offer_pact"
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(deme, other, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(other, deme, state)
	EvoTypes.push_event(state, ev_type, from_hex, to_hex, deme.id, other.id, 0.0, 0)
	var params := {"deme_a": deme.name, "deme_b": other.name, "hex_a": deme.hex_id, "hex_b": other.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-%s-%d-%s-%s" % [ev_type, state.generation, deme.id, other.id],
		"diplomacy",
		lang,
		"chronicle_" + ev_type,
		params,
		deme.hex_id,
		deme,
		other.hex_id,
		other,
		deme.last_reason
	)


static func _form_pact(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState, lang: String) -> void:
	var rel := EvoRelations.record(state, deme, other, 0.20, "%s and %s sealed an alliance" % [deme.name, other.name])
	rel.pact_turns = maxi(1, rel.pact_turns)
	rel.feud_turns = 0
	EvoRelations.clear_proposal(rel)
	EvoCulture.evolve_ethos(deme, "communal", 0.04)
	EvoCulture.evolve_ethos(other, "communal", 0.04)
	deme.last_outcome = "You are now allied with %s." % other.name
	EvoRelations.remember(deme, state, "You sealed an alliance with %s%s." % [other.name, EvoRelations.posture_tag(deme)])
	EvoRelations.remember(other, state, "%s sealed an alliance with you." % deme.name)
	EvoRelations.add_social_memory(deme, state, "Sealed an alliance pact with %s." % other.name)
	EvoRelations.add_social_memory(other, state, "Sealed an alliance pact with %s." % deme.name)
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(deme, other, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(other, deme, state)
	EvoTypes.push_event(state, "pact", from_hex, to_hex, deme.id, other.id, 1.0, 0)
	var params := {"deme_a": deme.name, "deme_b": other.name, "hex": "%s <-> %s" % [deme.hex_id, other.hex_id]}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-pact-%d-%s" % [state.generation, EvoRelationsStore.make_pair_key(deme.id, other.id)],
		"pact",
		lang,
		"chronicle_pact",
		params,
		deme.hex_id,
		deme,
		other.hex_id,
		other,
		deme.last_reason
	)


static func _break_pact(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState, lang: String) -> void:
	var rel := EvoRelationsStore.get_relation(state, deme.id, other.id)
	if rel.pact_turns <= 0:
		deme.last_outcome = "You have no active pact with %s to dissolve." % other.name
		return
	rel.pact_turns = 0
	rel.truce_turns = maxi(rel.truce_turns, 2)
	EvoRelations.record_asymmetric(state, deme, other, -0.10, -0.15, "%s formally dissolved pact with %s" % [deme.name, other.name])
	deme.last_outcome = "You peacefully dissolved your alliance with %s (2-turn cooling truce)." % other.name
	EvoRelations.remember(deme, state, "You formally dissolved your pact with %s (2-turn truce)." % other.name)
	EvoRelations.remember(other, state, "%s formally dissolved your alliance pact (2-turn truce)." % deme.name)
	EvoRelations.add_social_memory(deme, state, "Formally ended alliance pact with %s." % other.name)
	EvoRelations.add_social_memory(other, state, "%s ended your alliance pact peacefully." % deme.name)
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(deme, other, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(other, deme, state)
	EvoTypes.push_event(state, "break_pact", from_hex, to_hex, deme.id, other.id, 0.0, 0)
	var params := {"actor": deme.name, "target": other.name, "hex": deme.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-break-pact-%d-%s-%s" % [state.generation, deme.id, other.id],
		"break_pact",
		lang,
		"chronicle_break_pact",
		params,
		deme.hex_id,
		deme,
		other.hex_id,
		other,
		deme.last_reason
	)


static func _demand_tribute(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState, lang: String) -> void:
	var rel := EvoRelationsStore.get_relation(state, deme.id, other.id)
	if rel.pact_turns > 0 or rel.truce_turns > 0 or rel.proposal_from != "" or rel.vassal_turns > 0:
		deme.last_outcome = "You cannot demand tribute from %s now." % other.name
		return
	EvoBiophysHelpers.record_baldwin_action(deme, "demand_tribute")
	var amount := EvoPayoffs.tribute_amount(other)
	EvoRelations.propose(state, deme, other, "tribute", amount)
	rel.adjust_opinion(other.id, -0.12)
	deme.last_outcome = "You demanded %d food from %s; they answer next turn." % [int(amount), other.name]
	EvoRelations.remember(deme, state, "You demanded %d food tribute from %s%s." % [int(amount), other.name, EvoRelations.posture_tag(deme)])
	EvoRelations.remember(other, state, "%s demanded %d food tribute from you." % [deme.name, int(amount)])
	EvoRelations.add_social_memory(other, state, "%s demanded %d food tribute (or face war)." % [deme.name, int(amount)])
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(deme, other, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(other, deme, state)
	EvoTypes.push_event(state, "demand_tribute", from_hex, to_hex, deme.id, other.id, amount, 0)
	var params := {"demander": deme.name, "target": other.name, "amount": str(int(amount)), "hex": other.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-demand-tribute-%d-%s-%s" % [state.generation, deme.id, other.id],
		"diplomacy",
		lang,
		"chronicle_demand_tribute",
		params,
		deme.hex_id,
		deme,
		other.hex_id,
		other,
		deme.last_reason
	)


static func _pay_tribute(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState, lang: String) -> void:
	var rel := EvoRelationsStore.get_relation(state, deme.id, other.id)
	var amount := minf(rel.proposal_amount, deme.energy_reserves)
	deme.energy_reserves -= amount
	other.energy_reserves += amount
	rel.vassal_of = other.id
	rel.vassal_turns = EvoPayoffs.VASSAL_TURNS
	rel.truce_turns = EvoPayoffs.TRUCE_AFTER_TRIBUTE
	rel.adjust_grievance(deme.id, 0.35)
	rel.adjust_opinion(deme.id, -0.20)
	rel.adjust_opinion(other.id, 0.05)
	rel.last_event = "T%d %s became tributary vassal of %s" % [state.generation, deme.name, other.name]
	EvoRelations.clear_proposal(rel)
	EvoCulture.evolve_ethos(other, "martial", 0.05)
	EvoCulture.evolve_ethos(deme, "martial", 0.03)
	deme.last_outcome = "You paid %d food to %s and became a tributary vassal for %d turns." % [int(amount), other.name, EvoPayoffs.VASSAL_TURNS]
	EvoRelations.remember(deme, state, "You paid %d food tribute to %s (vassal %d turns)%s." % [int(amount), other.name, EvoPayoffs.VASSAL_TURNS, EvoRelations.posture_tag(deme)])
	EvoRelations.remember(other, state, "%s paid you %d food and swore %d-turn vassalage." % [deme.name, int(amount), EvoPayoffs.VASSAL_TURNS])
	EvoRelations.add_social_memory(deme, state, "Forced to pay %d tribute and serve as %s's vassal (%dt, grievance rising)." % [int(amount), other.name, EvoPayoffs.VASSAL_TURNS])
	EvoRelations.add_social_memory(other, state, "%s submitted as your tributary vassal (+%d food, %dt)." % [deme.name, int(amount), EvoPayoffs.VASSAL_TURNS])
	var from_hex := EvoBiophysHelpers.closest_urban_hex_to(deme, other, state)
	var to_hex := EvoBiophysHelpers.closest_urban_hex_to(other, deme, state)
	EvoBiophysHelpers.push_flow(state, deme, other, "tribute", 0.75)
	EvoTypes.push_event(state, "tribute", from_hex, to_hex, deme.id, other.id, amount, 0)
	EvoTypes.push_event(state, "vassal", from_hex, to_hex, deme.id, other.id, float(EvoPayoffs.VASSAL_TURNS), 0)
	var trib_params := {"raider": other.name, "victim": deme.name, "loot": str(int(amount)), "hex": deme.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-tribute-%d-%s-%s" % [state.generation, deme.id, other.id],
		"tribute",
		lang,
		"chronicle_tribute",
		trib_params,
		deme.hex_id,
		deme,
		other.hex_id,
		other,
		deme.last_reason
	)
	var vas_params := {"actor": deme.name, "target": other.name, "turns": str(EvoPayoffs.VASSAL_TURNS), "hex": deme.hex_id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-vassal-%d-%s-%s" % [state.generation, deme.id, other.id],
		"vassal",
		lang,
		"chronicle_vassal",
		vas_params,
		deme.hex_id,
		deme,
		other.hex_id,
		other,
		deme.last_reason
	)


static func _accept_union(
	deme: EvoTypes.Deme,
	other: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	lang: String,
	income_by_deme: Dictionary
) -> void:
	var rel := EvoRelationsStore.get_relation(state, deme.id, other.id)
	if rel.trust < EvoPayoffs.UNION_MIN_TRUST:
		deme.last_outcome = "Trust with %s is too low to finalize union." % other.name
		return
	if EvoPayoffs.union_kind(deme, other) == "walled_union" and deme.urban_hex_ids.size() + other.urban_hex_ids.size() > EvoTypes.MAX_URBAN_HEXES:
		deme.last_outcome = "Walled city already at maximum district size (%d)." % EvoTypes.MAX_URBAN_HEXES
		return
	EvoBiophysHelpers.record_baldwin_action(deme, "accept_union")
	EvoRelations.clear_proposal(rel)
	deme.last_outcome = "You united with %s." % other.name
	EvoRelations.remember(other, state, "%s accepted your union." % deme.name)
	EvoUnionMerge.unite(deme, other, state, lang, income_by_deme)


static func _emit_pact_flows(state: EvoTypes.WorldState) -> void:
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		var ids := str(pk).split("__")
		if ids.size() != 2 or not state.demes.has(ids[0]) or not state.demes.has(ids[1]):
			continue
		var a: EvoTypes.Deme = state.demes[ids[0]]
		var b: EvoTypes.Deme = state.demes[ids[1]]
		if rel.pact_turns > 0 and EvoSpatial.min_urban_distance(a, b, state) <= 3:
			EvoBiophysHelpers.push_flow(state, a, b, "pact", 0.8)
