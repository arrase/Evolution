class_name EvoMacroOutcomes
extends RefCounted


static func _get_root_lineage_id(lid: String, lineage_tree: Dictionary) -> String:
	var cur := lid
	var visited: Dictionary = {cur: true}
	var steps := 0
	while lineage_tree.has(cur) and steps < 64:
		var p_id := (lineage_tree[cur] as EvoTypes.LineageNode).parent_id
		if p_id == "" or not lineage_tree.has(p_id) or visited.has(p_id):
			break
		visited[p_id] = true
		cur = p_id
		steps += 1
	return cur


static func _collect_ancestor_lineages(lid: String, lineage_tree: Dictionary) -> Dictionary:
	var ancestors: Dictionary = {lid: true}
	var cur := lid
	var guard := 0
	while lineage_tree.has(cur) and guard < 64:
		var p_lid := (lineage_tree[cur] as EvoTypes.LineageNode).parent_id
		if p_lid == "" or ancestors.has(p_lid):
			break
		ancestors[p_lid] = true
		cur = p_lid
		guard += 1
	return ancestors


static func evaluate_macro_outcomes(
	state: EvoTypes.WorldState,
	lang: String = "es"
) -> Array[EvoTypes.ChronicleEntry]:
	var added_entries: Array[EvoTypes.ChronicleEntry] = []
	var is_en := lang == "en"

	if state.demes.is_empty():
		state.quiet_turns = 0
		state.macro_outcome_type = "total_extinction"
		state.macro_outcome_title = "Total Extinction" if is_en else "Extinción Total"
		state.macro_outcome_summary = (
			"All populations have gone extinct across the ecosystem."
			if is_en
			else "Todas las poblaciones se han extinguido en el ecosistema."
		)
		if not state.has_logged_total_extinction:
			state.has_logged_total_extinction = true
			var ext_entry := EvoTypes.ChronicleEntry.new()
			ext_entry.id = "chronicle-total-extinction-%d" % state.generation
			ext_entry.generation = state.generation
			ext_entry.event_type = "total_extinction"
			ext_entry.title = state.macro_outcome_title
			ext_entry.causal_explanation = state.macro_outcome_summary
			state.chronicle.append(ext_entry)
			added_entries.append(ext_entry)
		state.previous_populations.clear()
		return added_entries

	var living_demes: Array[EvoTypes.Deme] = []
	for did in state.demes.keys():
		living_demes.append(state.demes[did])
	var survivor := living_demes[0]
	var survivor_root_id := EvoTypes.strip_migration_suffix(survivor.id)
	var ancestor_lineages := _collect_ancestor_lineages(survivor.lineage_id, state.lineage_tree)

	var has_prior_extinction := not state.extinct_deme_records.is_empty()
	var has_non_migrant_extinction := false
	for rec in state.extinct_deme_records:
		var e_deme := str(rec["deme_id"])
		var e_lin := str(rec["lineage_id"])
		var e_root := EvoTypes.strip_migration_suffix(e_deme)
		if not ancestor_lineages.has(e_lin) or (e_root != survivor_root_id and e_root == e_deme):
			has_non_migrant_extinction = true
			break

	var had_chronicle_this_turn := (
		not state.chronicle.is_empty()
		and state.chronicle[state.chronicle.size() - 1].generation == state.generation
	)

	var living_root_lineages: Dictionary = {}
	var total_pop: int = 0
	for d in living_demes:
		living_root_lineages[_get_root_lineage_id(d.lineage_id, state.lineage_tree)] = true
		total_pop += d.population

	var total_lineages := state.lineage_tree.size()
	var root_all_extinct: Dictionary = {}
	for lid in state.lineage_tree.keys():
		var r_id := _get_root_lineage_id(str(lid), state.lineage_tree)
		if living_root_lineages.has(r_id):
			continue
		if not root_all_extinct.has(r_id):
			root_all_extinct[r_id] = true
		if (state.lineage_tree[lid] as EvoTypes.LineageNode).extinct_generation < 0:
			root_all_extinct[r_id] = false

	var has_extinct_root_lineage := false
	for r_id in root_all_extinct.keys():
		if bool(root_all_extinct[r_id]):
			has_extinct_root_lineage = true
			break

	var is_single_survivor_deme := (
		total_lineages == 1
		and living_demes.size() == 1
		and survivor.merged_count == 0
		and state.generation >= 15
		and has_non_migrant_extinction
	)
	var is_single_surviving_lineage := (
		total_lineages > 1
		and has_extinct_root_lineage
		and living_root_lineages.size() == 1
		and not (living_demes.size() == 1 and survivor.merged_count > 0 and not has_non_migrant_extinction)
	)

	if has_prior_extinction and not state.has_logged_single_survivor and (is_single_survivor_deme or is_single_surviving_lineage):
		state.quiet_turns = 0
		state.has_logged_single_survivor = true
		var lin_node: EvoTypes.LineageNode = state.lineage_tree[survivor.lineage_id] if state.lineage_tree.has(survivor.lineage_id) else null
		var display_name := survivor.name if (living_demes.size() == 1 or lin_node == null) else lin_node.name
		var title_str := ("Evolutionary Hegemony: %s" if is_en else "Hegemonía Evolutiva: %s") % display_name
		var body_str := (
			"After competitive and environmental extinctions eliminated rival populations, %s (%d individuals) remains as the sole surviving lineage." % [display_name, total_pop]
			if is_en
			else "Tras la extinción competitiva y ambiental de las demás poblaciones, %s (%d individuos) prevalece como único superviviente." % [display_name, total_pop]
		)
		state.macro_outcome_type = "single_survivor"
		state.macro_outcome_title = title_str
		state.macro_outcome_summary = body_str

		var entry := EvoTypes.ChronicleEntry.new()
		entry.id = "chronicle-single-survivor-%d-%s" % [state.generation, survivor.id]
		entry.generation = state.generation
		entry.event_type = "single_survivor"
		entry.title = title_str
		entry.causal_explanation = body_str
		entry.hex_id = survivor.hex_id
		entry.deme_id = survivor.id
		entry.lineage_id = survivor.lineage_id
		state.chronicle.append(entry)
		added_entries.append(entry)
	else:
		var had_migration := false
		for fl in state.active_flows:
			if fl.flow_type == "migration":
				had_migration = true
				break

		var same_deme_set := state.previous_populations.size() == living_demes.size()
		if same_deme_set:
			for d in living_demes:
				if not state.previous_populations.has(d.id):
					same_deme_set = false
					break

		var populations_stable := same_deme_set
		if populations_stable:
			for d in living_demes:
				var prev_p: int = int(state.previous_populations[d.id])
				if prev_p <= 0 or absf(float(d.population - prev_p)) / float(prev_p) > 0.05:
					populations_stable = false
					break

		if not had_migration and not had_chronicle_this_turn and populations_stable:
			state.quiet_turns += 1
		else:
			state.quiet_turns = 0

		if state.generation >= 30 and state.quiet_turns >= 8 and not state.has_logged_equilibrium and not state.has_logged_single_survivor:
			state.has_logged_equilibrium = true
			var eq_title := "Ecological & Demographic Equilibrium Reached" if is_en else "Equilibrio Ecológico y Demográfico Alcanzado"
			var eq_body := (
				"Across 8 consecutive generations, %d active subpopulations (%d total individuals) stabilized in dynamic equilibrium with local carrying capacity." % [living_demes.size(), total_pop]
				if is_en
				else "Durante 8 generaciones consecutivas, %d subpoblaciones activas (%d individuos en total) se estabilizaron en equilibrio dinámico con la capacidad de carga local." % [living_demes.size(), total_pop]
			)
			state.macro_outcome_type = "ecological_equilibrium"
			state.macro_outcome_title = eq_title
			state.macro_outcome_summary = eq_body

			var entry := EvoTypes.ChronicleEntry.new()
			entry.id = "chronicle-equilibrium-%d-%s" % [state.generation, survivor.id]
			entry.generation = state.generation
			entry.event_type = "ecological_equilibrium"
			entry.title = eq_title
			entry.causal_explanation = eq_body
			entry.hex_id = survivor.hex_id
			entry.deme_id = survivor.id
			entry.lineage_id = survivor.lineage_id
			state.chronicle.append(entry)
			added_entries.append(entry)

	state.previous_populations.clear()
	for d in living_demes:
		state.previous_populations[d.id] = d.population

	return added_entries
