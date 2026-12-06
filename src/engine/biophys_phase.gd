class_name EvoBiophysPhase
extends RefCounted


static func _collect_hostile_pairs(state: EvoTypes.WorldState) -> Dictionary:
	var hostile: Dictionary = {}
	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		var act := str(deme.chosen_action["type"])
		var target := str(deme.chosen_action["target"])
		if act in ["raid", "betray", "conquer", "revolt"] and target != "" and state.demes.has(target):
			hostile[EvoRelationsStore.make_pair_key(deme.id, target)] = true
	return hostile


static func run_biophysical_phase(state: EvoTypes.WorldState, lang: String = "es") -> void:
	var start_pop_by_deme: Dictionary = {}
	for did in state.demes.keys():
		start_pop_by_deme[did] = (state.demes[did] as EvoTypes.Deme).population
	var pre_timers := EvoRelations.snapshot_active_timers(state)

	var hostile_pairs := _collect_hostile_pairs(state)
	var income_by_deme := EvoEconomyPhase.harvest(state, lang, hostile_pairs)
	EvoDiplomacyPhase.resolve(state, lang, income_by_deme)
	EvoEconomyPhase.invest(state, lang)
	EvoConflictPhase.resolve(state, lang, income_by_deme)
	EvoSettlementPhase.remove_extinct(state, lang)
	EvoSettlementPhase.resolve_settling(state, lang, income_by_deme)
	EvoEconomyPhase.metabolize(state, income_by_deme, lang)
	EvoEpidemicSalubrity.run_epidemic_phase(state, lang)
	EvoSettlementPhase.remove_extinct(state, lang)
	EvoUnionMerge.revalidate_walled_unions(state, income_by_deme)
	EvoRuralHinterland.enforce_rural_hinterland_quotas(state)
	EvoSettlementPhase.update_isolation(state)

	for did in state.demes.keys():
		if start_pop_by_deme.has(did):
			var deme: EvoTypes.Deme = state.demes[did]
			deme.last_population_delta = deme.population - int(start_pop_by_deme[did])

	EvoRelations.tick_timers(state, pre_timers)
	EvoRelations.expire_proposals(state, lang)
