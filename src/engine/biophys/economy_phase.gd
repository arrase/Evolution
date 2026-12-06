class_name EvoEconomyPhase
extends RefCounted

## Harvest (forage/intensify, fields, pacts, reciprocal trade), self-investment
## (fortify, innovate) and metabolism (food need, births, famine, salubrity).


static func harvest(state: EvoTypes.WorldState, lang: String, hostile_pairs: Dictionary = {}) -> Dictionary:
	EvoRuralHinterland.claim_hinterlands(state)
	var income_by_deme: Dictionary = {}
	for deme: EvoTypes.Deme in state.demes.values():
		var dom_type := deme.domestic_action
		var home := EvoPayoffs.urban_harvest(deme, state, dom_type)
		_deduct_urban_harvest(deme, home, state)
		if dom_type == "intensify":
			for hid in deme.urban_hex_ids:
				_degrade_land(deme, state.cells[hid], state, lang, EvoPayoffs.INTENSIFY_K_LOSS)
		elif dom_type == "forage":
			for hid in deme.urban_hex_ids:
				var ucell: EvoTypes.HexCell = state.cells[hid]
				ucell.carrying_capacity = minf(ucell.carrying_capacity_max, ucell.carrying_capacity + 0.01 * ucell.carrying_capacity_max)
		var rural := EvoRuralHinterland.harvest_rural(deme, state)
		_apply_ecological_impact(deme, dom_type, state, lang)
		var labor_mult := EvoPayoffs.external_labor_multiplier(deme, state)
		var income := (home + rural) * EvoPayoffs.pact_multiplier(deme, state) * labor_mult
		income_by_deme[deme.id] = income
		var ptag := EvoRelations.posture_tag(deme)
		if str(deme.chosen_action["type"]) == "none":
			if dom_type == "forage":
				deme.last_outcome = "You foraged and harvested %d food." % int(income)
				EvoRelations.remember(deme, state, "You foraged (+%d food, stock %d)%s." % [int(income), int(deme.energy_reserves + income), ptag])
			elif dom_type == "intensify":
				deme.last_outcome = "You overexploited the land and harvested %d food." % int(income)
				EvoRelations.remember(deme, state, "You overexploited the land (+%d food)%s." % [int(income), ptag])

	var trade_gain_by_deme: Dictionary = {}
	var trade_counted_pairs: Dictionary = {}
	for deme: EvoTypes.Deme in state.demes.values():
		if str(deme.chosen_action["type"]) != "trade":
			continue
		var other := EvoDiplomacyPhase.social_target(deme, state)
		if other == null:
			deme.last_outcome = "Your trade partner is gone."
			continue
		var pk := EvoTypes.make_pair_key(deme.id, other.id)
		var from_hex := EvoSettlementPhase.closest_urban_hex_to(deme, other, state)
		var to_hex := EvoSettlementPhase.closest_urban_hex_to(other, deme, state)
		if hostile_pairs.has(pk):
			deme.last_outcome = "Trade with %s failed: hostilities broke out." % other.name
			EvoRelations.remember(deme, state, "Trade with %s collapsed amid hostilities." % other.name)
			EvoRelations.add_social_memory(deme, state, "Trade with %s collapsed when fighting erupted." % other.name)
			EvoTypes.push_event(state, "trade_blocked", from_hex, to_hex, deme.id, other.id, 0.0, 0, {"cause": "hostilities"})
			continue
		var reciprocated := str(other.chosen_action["key"]) == "trade:" + deme.id
		var existing_rel := EvoTypes.get_relation(state, deme.id, other.id)
		if not reciprocated and existing_rel.trust < EvoPayoffs.UNILATERAL_TRADE_MIN_TRUST:
			deme.last_outcome = "%s refused your traders due to low trust." % other.name
			EvoRelations.remember(deme, state, "%s turned away your traders (low trust)." % other.name)
			EvoTypes.push_event(state, "trade_blocked", from_hex, to_hex, deme.id, other.id, 0.0, 0, {"cause": "low_trust"})
			continue
		var gain := EvoPayoffs.trade_gain(deme, other, state) if reciprocated else EvoPayoffs.unreciprocated_trade_gain(deme, other, state)
		var tariff := 0.0
		trade_gain_by_deme[deme.id] = float(trade_gain_by_deme.get(deme.id, 0.0)) + gain
		var rel := EvoRelations.record(state, deme, other, 0.12 if reciprocated else 0.08, "%s traded with %s" % [deme.name, other.name])
		if not trade_counted_pairs.has(pk):
			trade_counted_pairs[pk] = true
			rel.trade_count += 1
		EvoCulture.evolve_ethos(deme, "mercantile", 0.04 if reciprocated else 0.02)
		if reciprocated:
			EvoCulture.evolve_ethos(deme, "martial", -0.02)
		EvoCulture.diffuse(other, deme, state, lang)
		var ptag := EvoRelations.posture_tag(deme)
		if reciprocated:
			deme.last_outcome = "You traded with %s: +%d food." % [other.name, int(gain)]
			EvoRelations.remember(deme, state, "You traded mutually with %s (+%d food)%s." % [other.name, int(gain), ptag])
			if deme.id < other.id:
				EvoSettlementPhase.push_flow(state, deme, other, "exchange", 0.65)
				EvoRelations.adjust_reputation(deme, 0.03)
				EvoRelations.adjust_reputation(other, 0.03)
				if deme.lineage_id != other.lineage_id:
					EvoRelations.add_social_memory(deme, state, "Mutually traded with %s (+%d food)." % [other.name, int(gain)])
					EvoRelations.add_social_memory(other, state, "Mutually traded with %s (+%d food)." % [deme.name, int(gain)])
					var is_en := lang == "en"
					var tr_title := ("%s ↔ %s trade (+%d)" if is_en else "Comercio %s ↔ %s (+%d)") % [deme.name, other.name, int(gain)]
					var tr_desc := (
						"%s and %s completed a mutual trade (+%d food)." % [deme.name, other.name, int(gain)]
						if is_en
						else "%s y %s realizaron un intercambio comercial mutuo (+%d alimento)." % [deme.name, other.name, int(gain)]
					)
					EvoSettlementPhase._chronicle(
						state, "chronicle-trade-%d-%s" % [state.generation, pk], "trade",
						tr_title, tr_desc, deme.hex_id, deme, other.hex_id, other, deme.last_reason
					)
		else:
			tariff = EvoPayoffs.passive_trade_tariff(gain)
			trade_gain_by_deme[other.id] = float(trade_gain_by_deme.get(other.id, 0.0)) + tariff
			deme.last_outcome = "You traded with %s (+%d food)." % [other.name, int(gain)]
			EvoRelations.remember(deme, state, "You traded with %s (+%d food)%s." % [other.name, int(gain), ptag])
			EvoSettlementPhase.push_flow(state, deme, other, "exchange", 0.45)
			EvoRelations.adjust_reputation(deme, 0.02)
			EvoRelations.remember(other, state, "%s traded with you (+%d food, +trust)." % [deme.name, int(tariff)])
			if deme.lineage_id != other.lineage_id and gain >= 15.0:
				var is_en := lang == "en"
				var ut_title := ("%s traded with %s (+%d)" if is_en else "%s comerció con %s (+%d)") % [deme.name, other.name, int(gain)]
				var ut_desc := (
					"%s sent traders to %s (+%d food, +%d tariff)." % [deme.name, other.name, int(gain), int(tariff)]
					if is_en
					else "%s envió mercaderes a %s (+%d alimento, +%d arancel)." % [deme.name, other.name, int(gain), int(tariff)]
				)
				EvoSettlementPhase._chronicle(
					state, "chronicle-trade-%d-%s-%s" % [state.generation, deme.id, other.id], "trade",
					ut_title, ut_desc, deme.hex_id, deme, other.hex_id, other, deme.last_reason
				)
		EvoTypes.push_event(state, "trade", from_hex, to_hex, deme.id, other.id, gain, 0, {"mutual": reciprocated, "tariff": tariff})
	for did in trade_gain_by_deme.keys():
		income_by_deme[did] = float(income_by_deme[did]) + float(trade_gain_by_deme[did])

	for deme: EvoTypes.Deme in state.demes.values():
		deme.energy_reserves += float(income_by_deme[deme.id])
	return income_by_deme


static func _deduct_urban_harvest(deme: EvoTypes.Deme, amount: float, state: EvoTypes.WorldState) -> void:
	if amount <= 0.0:
		return
	var total_avail := 0.0
	for hid in deme.urban_hex_ids:
		total_avail += (state.cells[hid] as EvoTypes.HexCell).current_resources
	if total_avail <= 0.0:
		return
	for hid in deme.urban_hex_ids:
		var ucell: EvoTypes.HexCell = state.cells[hid]
		var share := ucell.current_resources / total_avail
		ucell.current_resources = maxf(0.0, ucell.current_resources - amount * share)


static func _apply_ecological_impact(
	deme: EvoTypes.Deme,
	action_type: String,
	state: EvoTypes.WorldState,
	lang: String
) -> void:
	var eco := EvoPayoffs.vector(deme, state).ecological_impact
	if eco >= -0.10 and eco <= 0.20:
		return
	var exploited: Array[EvoTypes.HexCell] = []
	for hid in deme.urban_hex_ids:
		exploited.append(state.cells[hid])
	exploited.append_array(EvoRuralHinterland.owned_hexes(deme, state))
	for ecell in exploited:
		if eco < -0.10 and action_type != "forage":
			_degrade_land(deme, ecell, state, lang, 0.015 * absf(eco))
		elif eco > 0.20:
			ecell.carrying_capacity = minf(
				ecell.carrying_capacity_max,
				ecell.carrying_capacity + 0.02 * eco * ecell.carrying_capacity_max
			)


static func _degrade_land(
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	state: EvoTypes.WorldState,
	lang: String,
	loss_fraction: float = EvoPayoffs.INTENSIFY_K_LOSS
) -> void:
	var was_healthy := cell.carrying_capacity >= 0.60 * cell.carrying_capacity_max
	cell.carrying_capacity = maxf(10.0, cell.carrying_capacity * (1.0 - loss_fraction))
	cell.current_resources = minf(cell.current_resources, cell.carrying_capacity)
	if was_healthy and cell.carrying_capacity < 0.60 * cell.carrying_capacity_max:
		var is_en := lang == "en"
		var entry := EvoTypes.ChronicleEntry.new()
		entry.id = "chronicle-tragedy-%d-%s" % [state.generation, cell.id]
		entry.generation = state.generation
		entry.event_type = "tragedy_of_commons"
		entry.title = ("Tragedy of the Commons in (%s)" if is_en else "Tragedia de los Comunes en (%s)") % cell.id
		entry.causal_explanation = (
			"Overexploitation by %s degraded carrying capacity below 60%% of its maximum." % deme.name
			if is_en
			else "La sobreexplotación de %s degradó la capacidad de carga por debajo del 60%% de su máximo." % deme.name
		)
		entry.hex_id = cell.id
		entry.deme_id = deme.id
		entry.actor_name = deme.name
		entry.lineage_id = deme.lineage_id
		state.chronicle.append(entry)
		EvoTypes.push_event(state, "tragedy_of_commons", cell.id, cell.id, deme.id, "", snappedf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max), 0.0001), 0)


static func invest(state: EvoTypes.WorldState, lang: String) -> void:
	for deme: EvoTypes.Deme in state.demes.values():
		var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
		var ptag := EvoRelations.posture_tag(deme)
		var no_ext := str(deme.chosen_action["type"]) == "none"
		match deme.domestic_action:
			"fortify":
				if not EvoPayoffs.can_fortify(deme, cell):
					if no_ext:
						deme.last_outcome = "You could not afford to fortify."
					continue
				deme.energy_reserves -= EvoPayoffs.fortify_cost_reserves(deme)
				cell.current_resources = maxf(0.0, cell.current_resources - EvoPayoffs.fortify_cost_hex(deme))
				deme.defense_tier += 1
				var wall_name := EvoOutcomeForecast.WALL_NAMES[deme.defense_tier]
				if no_ext:
					deme.last_outcome = "You built %s." % wall_name
				EvoRelations.remember(deme, state, "You built %s%s." % [wall_name, ptag])
				EvoTypes.push_event(state, "fortify", cell.id, cell.id, deme.id, "", float(deme.defense_tier), 0)
				if deme.defense_tier >= 2:
					var params := {"deme": deme.name, "tier_name": EvoI18n.t(lang, "inspector_defense_%d" % deme.defense_tier), "hex": cell.id}
					EvoSettlementPhase.chronicle(state, "chronicle-fortify-%d-%s" % [state.generation, deme.id], "fortify", lang, "chronicle_fortify", params, cell.id, deme, "", null, deme.last_reason)
			"innovate":
				if not EvoPayoffs.can_innovate(deme, state):
					if no_ext:
						deme.last_outcome = "You could not afford to innovate."
					continue
				deme.energy_reserves -= EvoPayoffs.INNOVATE_COST_RESERVES
				var step := EvoPayoffs.innovation_step(deme, state)
				deme.innovation_counter = minf(2.0, deme.innovation_counter + step)
				if no_ext:
					deme.last_outcome = "You experimented: innovation now %.2f of 1.0." % deme.innovation_counter
				EvoRelations.remember(deme, state, "You innovated (%.2f/1.0)%s." % [minf(1.0, deme.innovation_counter), ptag])


static func metabolize(state: EvoTypes.WorldState, income_by_deme: Dictionary, lang: String) -> void:
	for deme: EvoTypes.Deme in state.demes.values():
		var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
		var start_pop := deme.population
		var need := EvoPayoffs.food_need(deme, cell, state)
		var income := float(income_by_deme.get(deme.id, 0.0))
		deme.last_food_intake = snappedf(income, 0.01)
		deme.last_food_need = snappedf(need, 0.01)
		deme.last_energy_delta = snappedf(income - need, 0.01)
		deme.energy_reserves -= need
		EvoEpidemicSalubrity.compute_deme_salubrity(deme, cell, state)
		if deme.energy_reserves < 0.0:
			_famine(deme, cell, state, lang)
		else:
			var births := mini(
				int(roundf(float(deme.population) * EvoPayoffs.growth_rate(deme, state))),
				int(floor(maxf(0.0, deme.energy_reserves - 0.35 * need) / EvoPayoffs.BIRTH_COST))
			)
			deme.population += births
			deme.energy_reserves -= float(births) * EvoPayoffs.BIRTH_COST
		var safe_buffer := need * EvoPayoffs.SPOILAGE_BUFFER_TURNS
		if deme.energy_reserves > safe_buffer:
			deme.energy_reserves -= (deme.energy_reserves - safe_buffer) * EvoPayoffs.SPOILAGE_RATE
		deme.energy_reserves = snappedf(minf(deme.energy_reserves, EvoPayoffs.storage_cap(deme)), 0.01)
		deme.last_population_delta = deme.population - start_pop


static func _famine(deme: EvoTypes.Deme, cell: EvoTypes.HexCell, state: EvoTypes.WorldState, lang: String) -> void:
	var deaths := mini(int(ceil(-deme.energy_reserves / 1.2)), int(ceil(float(deme.population) * 0.25)))
	deme.population -= deaths
	deme.energy_reserves = 0.0
	if deme.defense_tier > 0 and deaths > deme.population / 8:
		deme.defense_tier -= 1
	EvoRelations.remember(deme, state, "Famine killed %d of your people." % deaths)
	EvoRelations.add_social_memory(deme, state, "Severe famine killed %d of your people." % deaths)
	EvoCulture.evolve_ethos(deme, "communal", -0.03)
	EvoCulture.evolve_ethos(deme, "martial", 0.03)
	EvoTypes.push_event(state, "famine", cell.id, cell.id, deme.id, deme.id, float(deaths), deaths)
	if EvoEpidemicSalubrity._has_recent_famine_chronicle(state, deme.id):
		return
	var params := {"deme": deme.name, "hex": cell.id, "casualties": str(deaths)}
	EvoSettlementPhase.chronicle(state, "chronicle-famine-%d-%s" % [state.generation, deme.id], "famine", lang, "chronicle_famine", params, cell.id, deme)
