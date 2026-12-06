class_name EvoEpidemicSalubrity
extends RefCounted

## Single Source of Truth for settlement salubrity thresholds and epidemic dynamics.

const SALUBRITY_OUTBREAK_THRESHOLD: float = 0.48
const SALUBRITY_CONTAGION_THRESHOLD: float = 0.70
const OUTBREAK_MIN_POP: int = 100
const CONTAGION_MIN_POP: int = 40


static func compute_deme_salubrity(
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	state: EvoTypes.WorldState
) -> float:
	var eff_k := maxf(40.0, EvoPayoffs.effective_carrying_capacity(deme, state))
	var sal_crowding := (
		float(deme.population) / eff_k
		+ 0.12 * float(maxi(0, deme.get_village_tier() - 2))
	)
	var sanitation := (
		(0.20 if deme.cultural_trait_ids.has("cul-communal-conservation") else 0.0)
		+ (0.14 if deme.biological_trait_ids.has("bio-k-strategy") else 0.0)
		+ 0.08 * float(deme.ethos["communal"])
		- 0.06 * maxf(0.0, cell.humidity) * maxf(0.0, cell.temperature)
	)
	var target_salubrity := clampf(1.12 - 0.48 * maxf(0.0, sal_crowding - 0.60) + sanitation, 0.05, 1.0)
	deme.salubrity = snappedf(lerpf(deme.salubrity, target_salubrity, 0.45), 0.0001)
	return deme.salubrity


static func _has_recent_famine_chronicle(state: EvoTypes.WorldState, deme_id: String) -> bool:
	var cutoff := state.generation - 2
	for i in range(state.chronicle.size() - 1, -1, -1):
		var entry := state.chronicle[i]
		if entry.generation < cutoff:
			break
		if entry.event_type == "famine" and entry.deme_id == deme_id:
			return true
	return false


static func _collect_contagion_targets(state: EvoTypes.WorldState) -> Dictionary:
	var infected_sources: Array[EvoTypes.Deme] = []
	for did in state.demes.keys():
		var d: EvoTypes.Deme = state.demes[did]
		if d.infection_turns > 0 and d.population >= EvoPayoffs.MIN_VIABLE_POP and state.cells.has(d.hex_id):
			infected_sources.append(d)
	if infected_sources.is_empty():
		return {}

	var contact_adj: Dictionary = {}
	for fl in state.active_flows:
		if fl.flow_type in ["exchange", "cooperate", "pact", "tribute", "raid", "war", "siege"] and fl.from_deme_id != "" and fl.to_deme_id != "":
			if not contact_adj.has(fl.from_deme_id):
				contact_adj[fl.from_deme_id] = {}
			if not contact_adj.has(fl.to_deme_id):
				contact_adj[fl.to_deme_id] = {}
			(contact_adj[fl.from_deme_id] as Dictionary)[fl.to_deme_id] = true
			(contact_adj[fl.to_deme_id] as Dictionary)[fl.from_deme_id] = true

	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.pact_turns > 0 and rel.id_a != "" and rel.id_b != "":
			if not contact_adj.has(rel.id_a):
				contact_adj[rel.id_a] = {}
			if not contact_adj.has(rel.id_b):
				contact_adj[rel.id_b] = {}
			(contact_adj[rel.id_a] as Dictionary)[rel.id_b] = true
			(contact_adj[rel.id_b] as Dictionary)[rel.id_a] = true

	var newly_infected_by_target: Dictionary = {}
	for source_deme in infected_sources:
		if not contact_adj.has(source_deme.id):
			continue
		for tid in (contact_adj[source_deme.id] as Dictionary).keys():
			if tid == source_deme.id or newly_infected_by_target.has(tid) or not state.demes.has(tid):
				continue
			var target_deme: EvoTypes.Deme = state.demes[tid]
			if (
				target_deme.infection_turns > 0
				or target_deme.immunity_turns > 0
				or target_deme.salubrity >= SALUBRITY_CONTAGION_THRESHOLD
				or target_deme.population < CONTAGION_MIN_POP
			):
				continue
			newly_infected_by_target[target_deme.id] = source_deme.id
	return newly_infected_by_target


static func _tick_active_epidemics(state: EvoTypes.WorldState, lang: String) -> Dictionary:
	var was_active_or_immune: Dictionary = {}
	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		if deme.population < EvoPayoffs.MIN_VIABLE_POP:
			continue
		if deme.infection_turns > 0 or deme.immunity_turns > 0:
			was_active_or_immune[deme.id] = true
		if deme.immunity_turns > 0:
			deme.immunity_turns -= 1
		elif deme.infection_turns > 0:
			var loss := maxi(4, int(round(float(deme.population) * 0.06)))
			var floor_pop := mini(EvoPayoffs.MIN_VIABLE_POP, deme.population)
			deme.population = maxi(floor_pop, deme.population - loss)
			deme.infection_turns -= 1
			if deme.infection_turns == 0:
				deme.immunity_turns = 6
				deme.salubrity = minf(1.0, snappedf(deme.salubrity + 0.25, 0.0001))
				EvoRelations.remember(deme, state, "Your people recovered from the epidemic (+immunity).")
				EvoTypes.push_event(state, "epidemic_recovered", deme.hex_id, deme.hex_id, deme.id, deme.id, deme.salubrity, 0)
				EvoBiophysHelpers.chronicle(
					state,
					"chronicle-epi-rec-%d-%s" % [state.generation, deme.id],
					"epidemic_recovered",
					lang,
					"chronicle_epidemic_recovered",
					{"deme": deme.name, "hex": deme.hex_id},
					deme.hex_id,
					deme
				)
	return was_active_or_immune


static func _roll_spontaneous_outbreaks(state: EvoTypes.WorldState, lang: String, was_active_or_immune: Dictionary) -> void:
	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		if was_active_or_immune.has(deme.id) or deme.population < OUTBREAK_MIN_POP:
			continue
		if deme.infection_turns == 0 and deme.immunity_turns == 0 and deme.salubrity < SALUBRITY_OUTBREAK_THRESHOLD:
			var p_outbreak := clampf((SALUBRITY_OUTBREAK_THRESHOLD - deme.salubrity) * 2.2, 0.0, 0.85)
			if state.rng.randf() >= p_outbreak:
				continue
			var epi_loss := maxi(10, int(round(float(deme.population) * 0.15)))
			var floor_pop := mini(EvoPayoffs.MIN_VIABLE_POP, deme.population)
			deme.population = maxi(floor_pop, deme.population - epi_loss)
			deme.infection_turns = 2
			EvoRelations.remember(deme, state, "An epidemic broke out (%d people died)." % epi_loss)
			EvoRelations.add_social_memory(deme, state, "An epidemic struck your city (-%d people)." % epi_loss)
			EvoTypes.push_event(state, "epidemic", deme.hex_id, deme.hex_id, deme.id, deme.id, deme.salubrity, epi_loss)
			EvoBiophysHelpers.chronicle(
				state,
				"chronicle-epidemic-%d-%s" % [state.generation, deme.id],
				"epidemic",
				lang,
				"chronicle_epidemic",
				{"deme": deme.name, "hex": deme.hex_id, "casualties": str(epi_loss)},
				deme.hex_id,
				deme
			)


static func _apply_contagion(state: EvoTypes.WorldState, lang: String, newly_infected_by_target: Dictionary) -> void:
	for target_id in newly_infected_by_target.keys():
		var source_id := str(newly_infected_by_target[target_id])
		if not state.demes.has(target_id) or not state.demes.has(source_id):
			continue
		var target_deme: EvoTypes.Deme = state.demes[target_id]
		var source_deme: EvoTypes.Deme = state.demes[source_id]
		if target_deme.population < EvoPayoffs.MIN_VIABLE_POP or target_deme.infection_turns > 0 or target_deme.immunity_turns > 0:
			continue
		var spread_loss := maxi(5, int(round(float(target_deme.population) * 0.08)))
		var floor_pop := mini(EvoPayoffs.MIN_VIABLE_POP, target_deme.population)
		target_deme.population = maxi(floor_pop, target_deme.population - spread_loss)
		target_deme.infection_turns = 2
		EvoRelations.remember(target_deme, state, "Epidemic spread from %s (%d people died)." % [source_deme.name, spread_loss])
		EvoRelations.add_social_memory(target_deme, state, "Epidemic spread from %s (-%d people)." % [source_deme.name, spread_loss])
		var from_hex := EvoBiophysHelpers.closest_urban_hex_to(source_deme, target_deme, state)
		var to_hex := EvoBiophysHelpers.closest_urban_hex_to(target_deme, source_deme, state)
		EvoBiophysHelpers.push_flow(state, source_deme, target_deme, "epidemic", 0.75)
		EvoTypes.push_event(
			state,
			"epidemic_spread",
			from_hex,
			to_hex,
			source_deme.id,
			target_deme.id,
			target_deme.salubrity,
			spread_loss
		)
		var sp_params := {
			"deme": target_deme.name,
			"source": source_deme.name,
			"hex": to_hex,
			"casualties": str(spread_loss)
		}
		var sp_entry := EvoTypes.ChronicleEntry.new()
		sp_entry.id = "chronicle-epi-spread-%d-%s-%s" % [state.generation, source_deme.id, target_deme.id]
		sp_entry.generation = state.generation
		sp_entry.event_type = "epidemic_spread"
		sp_entry.title = EvoI18n.t(lang, "chronicle_epidemic_spread_title", sp_params)
		sp_entry.causal_explanation = EvoI18n.t(lang, "chronicle_epidemic_spread_desc", sp_params)
		sp_entry.hex_id = from_hex
		sp_entry.target_hex_id = to_hex
		sp_entry.deme_id = source_deme.id
		sp_entry.target_deme_id = target_deme.id
		sp_entry.actor_name = source_deme.name
		sp_entry.target_name = target_deme.name
		sp_entry.lineage_id = target_deme.lineage_id
		state.chronicle.append(sp_entry)


static func run_epidemic_phase(state: EvoTypes.WorldState, lang: String) -> void:
	var newly_infected := _collect_contagion_targets(state)
	var was_active_or_immune := _tick_active_epidemics(state, lang)
	_roll_spontaneous_outbreaks(state, lang, was_active_or_immune)
	_apply_contagion(state, lang, newly_infected)


# Wave-2 compatibility shim for untouched test_ui_and_world.gd:338.
static func _run_epidemic_phase(state: EvoTypes.WorldState, lang: String, _legacy_flows: Array = []) -> void:
	run_epidemic_phase(state, lang)
