class_name EvoMilestonePhase
extends RefCounted

const BALDWIN_THRESHOLD: int = 8
const ISOLATION_THRESHOLD: int = 10
const MAX_EMERGENT_BIO: int = 3


static func count_emergent_bio_traits(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	var count := 0
	for tid in deme.biological_trait_ids:
		if state.traits_catalog.has(tid) and (state.traits_catalog[tid] as EvoTypes.TraitDef).origin == "emergent":
			count += 1
	return count


static func get_baldwin_progress(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Dictionary:
	var best_act := ""
	var best_cnt := 0
	for dec_id in deme.baldwin_counters.keys():
		var k := str(dec_id)
		if k == "forage":
			continue
		var cnt := int(deme.baldwin_counters[dec_id])
		if cnt > best_cnt:
			best_cnt = cnt
			best_act = k
	return {
		"action": best_act,
		"count": best_cnt,
		"threshold": BALDWIN_THRESHOLD,
		"capped": count_emergent_bio_traits(deme, state) >= MAX_EMERGENT_BIO
	}


static func _select_distinct_color(current_color: String, lineage_tree: Dictionary) -> String:
	var used: Dictionary = {}
	for lid in lineage_tree.keys():
		used[(lineage_tree[lid] as EvoTypes.LineageNode).color.to_upper()] = true

	for candidate in EvoTypes.SPECIATION_PALETTE:
		var up := candidate.to_upper()
		if up != current_color.to_upper() and not used.has(up):
			return candidate

	for candidate in EvoTypes.SPECIATION_PALETTE:
		if candidate.to_upper() != current_color.to_upper():
			return candidate

	return "#3D85C6"


static func _ethos_distance(a: Dictionary, b: Dictionary) -> Vector2:
	var dm := float(a["martial"]) - float(b["martial"])
	var dmc := float(a["mercantile"]) - float(b["mercantile"])
	var dc := float(a["communal"]) - float(b["communal"])
	return Vector2(sqrt(dm * dm + dmc * dmc + dc * dc), absf(dm) + absf(dmc) + absf(dc))


static func _find_schism_strategy(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	if state.generation < 8 or not state.strategies_catalog.has(deme.strategy_id):
		return ""
	var cur_strat: EvoTypes.StrategyDef = state.strategies_catalog[deme.strategy_id]
	var cur_dist := _ethos_distance(deme.ethos, cur_strat.initial_ethos)
	if cur_dist.x < 0.70 and cur_dist.y < 1.15:
		return ""
	var best_id := ""
	var best_euclid := cur_dist.x - 0.10
	for sid in state.strategies_catalog.keys():
		if str(sid) == deme.strategy_id:
			continue
		var cand: EvoTypes.StrategyDef = state.strategies_catalog[sid]
		var d := _ethos_distance(deme.ethos, cand.initial_ethos).x
		if d < best_euclid:
			best_euclid = d
			best_id = str(sid)
	return best_id


static func _branch_lineage(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	new_lin_id: String,
	node_name: String,
	strategy_id: String,
	reason: String
) -> void:
	var old_lineage_id := deme.lineage_id
	var next_color := _select_distinct_color(deme.color, state.lineage_tree)
	var new_node := EvoTypes.LineageNode.new()
	new_node.id = new_lin_id
	new_node.parent_id = old_lineage_id
	new_node.name = node_name
	new_node.strategy_id = strategy_id
	new_node.color = next_color
	new_node.founded_generation = state.generation
	new_node.extinct_generation = -1
	new_node.founder_hex_id = deme.hex_id
	new_node.divergence_reason = reason
	new_node.biological_trait_ids = deme.biological_trait_ids.duplicate()
	new_node.cultural_trait_ids = deme.cultural_trait_ids.duplicate()
	var acq: Array[String] = []
	for tid in deme.biological_trait_ids:
		if not acq.has(tid):
			acq.append(tid)
	for tid in deme.cultural_trait_ids:
		if not acq.has(tid):
			acq.append(tid)
	new_node.acquired_trait_ids = acq

	state.lineage_tree[new_lin_id] = new_node
	deme.lineage_id = new_lin_id
	deme.strategy_id = strategy_id
	deme.color = next_color
	EvoBiophysHelpers.mark_lineage_if_extinct(state, old_lineage_id)


static func _apply_cultural_schism(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	next_strat_id: String,
	lang: String
) -> EvoTypes.ChronicleEntry:
	var old_lineage_id := deme.lineage_id
	var parent_name := (state.lineage_tree[old_lineage_id] as EvoTypes.LineageNode).name if state.lineage_tree.has(old_lineage_id) else deme.name
	var ancestor_hex_id := (state.lineage_tree[old_lineage_id] as EvoTypes.LineageNode).founder_hex_id if state.lineage_tree.has(old_lineage_id) else deme.hex_id
	var next_strat: EvoTypes.StrategyDef = state.strategies_catalog[next_strat_id]
	var strat_name := EvoI18n.strategy_name(lang, next_strat)
	var base_lin_id := "lineage-%d-schism-%s" % [state.generation, EvoTraitSynthesis.slugify(deme.id)]
	var new_lin_id := base_lin_id
	var l_suf := 2
	while state.lineage_tree.has(new_lin_id):
		new_lin_id = "%s-%d" % [base_lin_id, l_suf]
		l_suf += 1

	_branch_lineage(state, deme, new_lin_id, "%s (%s)" % [strat_name, deme.hex_id], next_strat_id, "cultural_schism")

	EvoRelations.remember(deme, state, "Cultural schism! Your society embraced %s." % strat_name)
	EvoRelations.add_social_memory(deme, state, "Cultural schism: broke from %s and adopted %s ethos." % [parent_name, strat_name])
	EvoTypes.push_event(state, "cultural_schism", ancestor_hex_id, deme.hex_id, deme.id)
	var params := {"actor": deme.name, "parent": parent_name, "hex": deme.hex_id}
	var entry := EvoTypes.ChronicleEntry.new()
	entry.id = "chronicle-schism-%d-%s" % [state.generation, deme.id]
	entry.generation = state.generation
	entry.event_type = "cultural_schism"
	entry.title = EvoI18n.t(lang, "chronicle_cultural_schism_title", params)
	entry.causal_explanation = EvoI18n.t(lang, "chronicle_cultural_schism_desc", params)
	entry.hex_id = deme.hex_id
	entry.deme_id = deme.id
	entry.actor_name = deme.name
	entry.target_name = parent_name
	entry.lineage_id = new_lin_id
	state.chronicle.append(entry)
	return entry


static func _collect_candidates(state: EvoTypes.WorldState) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		if not state.cells.has(deme.hex_id):
			continue
		var ext_type := str(deme.chosen_action["type"])
		var action_type := deme.domestic_action if ext_type == "none" else ext_type
		var emergent_bio_count := count_emergent_bio_traits(deme, state)
		var emergent_cul_count := EvoPayoffs.count_emergent_cultural_traits(deme, state)

		if deme.isolation_turns >= ISOLATION_THRESHOLD and emergent_bio_count < MAX_EMERGENT_BIO:
			var founder_lineage: EvoTypes.LineageNode = state.lineage_tree[deme.lineage_id] if state.lineage_tree.has(deme.lineage_id) else null
			var founder_cell: EvoTypes.HexCell = (
				state.cells[founder_lineage.founder_hex_id]
				if (founder_lineage != null and state.cells.has(founder_lineage.founder_hex_id))
				else null
			)
			var separated_from_founder := founder_cell == null or not deme.urban_hex_ids.has(founder_cell.id)
			if separated_from_founder:
				candidates.append({
					"priority": 0,
					"trigger_type": "allopatric_speciation",
					"deme_id": deme.id,
					"decision_id": action_type
				})

		var triggered_baldwin_dec := ""
		for dec_id in deme.baldwin_counters.keys():
			if str(dec_id) != "forage" and int(deme.baldwin_counters[dec_id]) >= BALDWIN_THRESHOLD:
				triggered_baldwin_dec = str(dec_id)
				break

		if triggered_baldwin_dec != "" and emergent_bio_count < MAX_EMERGENT_BIO:
			candidates.append({
				"priority": 1,
				"trigger_type": "baldwin_assimilation",
				"deme_id": deme.id,
				"decision_id": triggered_baldwin_dec
			})

		if deme.innovation_counter >= 1.0 and EvoCatalog.deme_has_cultural_capacity(deme, state.traits_catalog) and emergent_cul_count < EvoPayoffs.MAX_EMERGENT_CULTURAL and (deme.last_energy_delta >= 0.0 or deme.energy_reserves >= 35.0):
			candidates.append({
				"priority": 2,
				"trigger_type": "cultural_innovation",
				"deme_id": deme.id,
				"decision_id": action_type
			})

		var schism_strat := _find_schism_strategy(deme, state)
		if schism_strat != "":
			candidates.append({
				"priority": 1,
				"trigger_type": "cultural_schism",
				"deme_id": deme.id,
				"decision_id": schism_strat
			})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["priority"]) < int(b["priority"])
	)
	return candidates


static func _award_milestones(
	state: EvoTypes.WorldState,
	candidates: Array[Dictionary],
	lang: String
) -> Array[EvoTypes.ChronicleEntry]:
	var added_entries: Array[EvoTypes.ChronicleEntry] = []
	var awarded_demes: Dictionary = {}
	for cand in candidates:
		if awarded_demes.size() >= 3:
			break
		var target_id := str(cand["deme_id"])
		if awarded_demes.has(target_id) or not state.demes.has(target_id):
			continue
		awarded_demes[target_id] = true
		var trigger_type := str(cand["trigger_type"])
		var dec_id := str(cand["decision_id"])

		var deme: EvoTypes.Deme = state.demes[target_id]
		if trigger_type == "cultural_schism":
			added_entries.append(_apply_cultural_schism(state, deme, dec_id, lang))
			continue

		var new_trait := EvoTraitSynthesis.synthesize_milestone_trait(state, deme, trigger_type, lang, dec_id)
		state.traits_catalog[new_trait.id] = new_trait
		state.bump_traits_catalog_version()

		if new_trait.category == "biological":
			if not deme.biological_trait_ids.has(new_trait.id):
				deme.biological_trait_ids.append(new_trait.id)
		else:
			if not deme.cultural_trait_ids.has(new_trait.id):
				deme.cultural_trait_ids.append(new_trait.id)
		EvoRelations.remember(deme, state, "Unlocked %s!" % new_trait.name)

		var ancestor_hex_id := deme.hex_id
		if trigger_type == "baldwin_assimilation":
			deme.baldwin_counters[dec_id] = 0
			EvoCatalog.sync_lineage_traits(state, deme)
			if state.lineage_tree.has(deme.lineage_id):
				var lin_b: EvoTypes.LineageNode = state.lineage_tree[deme.lineage_id]
				if not lin_b.acquired_trait_ids.has(new_trait.id):
					lin_b.acquired_trait_ids.append(new_trait.id)
		elif trigger_type == "cultural_innovation":
			deme.innovation_counter = maxf(0.0, snappedf(deme.innovation_counter - 1.0, 0.0001))
			EvoCatalog.sync_lineage_traits(state, deme)
			if state.lineage_tree.has(deme.lineage_id):
				var lin_c: EvoTypes.LineageNode = state.lineage_tree[deme.lineage_id]
				if not lin_c.acquired_trait_ids.has(new_trait.id):
					lin_c.acquired_trait_ids.append(new_trait.id)
		elif trigger_type == "allopatric_speciation":
			var old_lineage_id := deme.lineage_id
			ancestor_hex_id = (state.lineage_tree[old_lineage_id] as EvoTypes.LineageNode).founder_hex_id if state.lineage_tree.has(old_lineage_id) else deme.hex_id
			deme.isolation_turns = 0
			var slug := EvoTraitSynthesis.slugify(new_trait.name)
			var san_deme := EvoTraitSynthesis.slugify(deme.id)
			var base_lin_id := "lineage-%d-%s" % [state.generation, slug]
			var new_lin_id := base_lin_id if not state.lineage_tree.has(base_lin_id) else "%s-%s" % [base_lin_id, san_deme]
			var l_suf := 2
			while state.lineage_tree.has(new_lin_id):
				new_lin_id = "%s-%s-%d" % [base_lin_id, san_deme, l_suf]
				l_suf += 1
			_branch_lineage(state, deme, new_lin_id, new_trait.name, deme.strategy_id, "allopatric_speciation")

		var chronicle_type := "baldwin_trait" if trigger_type == "baldwin_assimilation" else trigger_type
		EvoTypes.push_event(state, chronicle_type, ancestor_hex_id if chronicle_type == "allopatric_speciation" else deme.hex_id, deme.hex_id, deme.id)
		var entry := EvoTypes.ChronicleEntry.new()
		entry.id = "chronicle-%s-%d-%s" % [chronicle_type, state.generation, deme.id]
		entry.generation = state.generation
		entry.event_type = chronicle_type
		entry.title = "%s: %s" % [deme.name, new_trait.name]
		entry.causal_explanation = new_trait.description
		entry.hex_id = deme.hex_id
		entry.deme_id = deme.id
		entry.actor_name = deme.name
		entry.lineage_id = deme.lineage_id
		entry.trait_id = new_trait.id
		state.chronicle.append(entry)
		added_entries.append(entry)
	return added_entries


static func run_milestone_phase(
	state: EvoTypes.WorldState,
	lang: String = "es"
) -> Array[EvoTypes.ChronicleEntry]:
	var candidates := _collect_candidates(state)
	var added_entries := _award_milestones(state, candidates, lang)
	added_entries.append_array(EvoMacroOutcomes.evaluate_macro_outcomes(state, lang))
	return added_entries


# --- Wave-2 compatibility shims (remove once agency/decision_model migrate) ---
static func _slugify(text: String) -> String:
	return EvoTraitSynthesis.slugify(text)


static func count_emergent_cultural_traits(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	return EvoPayoffs.count_emergent_cultural_traits(deme, state)


static func synthesize_milestone_trait(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	trigger_type: String,
	lang: String = "es"
) -> EvoTypes.TraitDef:
	return EvoTraitSynthesis.synthesize_milestone_trait(state, deme, trigger_type, lang)
