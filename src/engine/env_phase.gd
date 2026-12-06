class_name EvoEnvPhase
extends RefCounted


static func apply_biome_climate_defaults(
	cell: EvoTypes.HexCell,
	biome_id: String,
	reset_to_healthy: bool = false
) -> void:
	if not EvoTypes.BIOME_CLIMATE_DEFAULTS.has(biome_id):
		return
	var defaults: Dictionary = EvoTypes.BIOME_CLIMATE_DEFAULTS[biome_id]
	cell.biome = biome_id
	cell.temperature = float(defaults["temperature"])
	cell.humidity = float(defaults["humidity"])
	cell.seasonal_regen_rate = float(defaults["regen"])
	cell.carrying_capacity_max = float(defaults["k_max"])
	if biome_id == "ocean":
		cell.carrying_capacity = cell.carrying_capacity_max
		cell.current_resources = 0.0
		cell.clear_land_use()
	elif reset_to_healthy:
		cell.carrying_capacity = snappedf(clampf(cell.carrying_capacity_max * 0.90, 20.0, cell.carrying_capacity_max), 0.01)
		cell.current_resources = snappedf(clampf(cell.carrying_capacity * 0.85, 10.0, cell.carrying_capacity), 0.01)
	else:
		cell.carrying_capacity = snappedf(clampf(maxf(cell.carrying_capacity, cell.carrying_capacity_max * 0.88), 20.0, cell.carrying_capacity_max), 0.01)
		cell.current_resources = snappedf(clampf(maxf(cell.current_resources, cell.carrying_capacity * 0.50), 10.0, cell.carrying_capacity), 0.01)


static func classify_emerged_biome(altitude: float) -> String:
	if altitude >= 0.78:
		return "high_mountain"
	if altitude >= 0.55:
		return "arid_steppe"
	if altitude >= 0.28:
		return "savanna"
	return "coastal_shallows"


static func _prune_stale_relations(state: EvoTypes.WorldState) -> void:
	if state.relations.is_empty():
		return
	var stale_keys: Array[String] = []
	for pk_var in state.relations.keys():
		var pk := str(pk_var)
		var parts := pk.split("__")
		if parts.size() != 2 or not state.demes.has(parts[0]) or not state.demes.has(parts[1]):
			stale_keys.append(pk)
	for pk in stale_keys:
		state.relations.erase(pk)


static func apply_cell_sea_level_transition(cell: EvoTypes.HexCell, sea_level: float) -> bool:
	if cell.altitude < sea_level and cell.biome != "ocean":
		apply_biome_climate_defaults(cell, "ocean", true)
		return true
	if cell.altitude >= sea_level and cell.biome == "ocean":
		apply_biome_climate_defaults(cell, classify_emerged_biome(cell.altitude), true)
		return true
	return false


static func step_cell_seasonal_climate(
	cell: EvoTypes.HexCell,
	delta_temp: float,
	delta_hum: float,
	gamma_season: float,
	suffered_collapse: bool = false
) -> void:
	var defaults: Dictionary = EvoTypes.BIOME_CLIMATE_DEFAULTS[cell.biome]
	var base_temp := float(defaults["temperature"])
	var base_hum := float(defaults["humidity"])
	cell.temperature = clampf(snappedf(lerpf(cell.temperature, base_temp, 0.15) + delta_temp, 0.001), -1.0, 1.0)
	cell.humidity = clampf(snappedf(lerpf(cell.humidity, base_hum, 0.15) + delta_hum, 0.001), 0.0, 1.0)
	var degraded := suffered_collapse or cell.carrying_capacity < 0.60 * cell.carrying_capacity_max
	var recovery_rate: float = 0.008 if degraded else 0.05
	var next_k := clampf(
		snappedf(cell.carrying_capacity + recovery_rate * (cell.carrying_capacity_max - cell.carrying_capacity), 0.01),
		10.0,
		cell.carrying_capacity_max
	)
	var next_r := minf(
		next_k,
		snappedf(cell.current_resources + next_k * cell.seasonal_regen_rate * gamma_season, 0.01)
	)
	cell.carrying_capacity = next_k
	cell.current_resources = next_r
	cell.ruin_turns = maxi(0, cell.ruin_turns - 1)
	cell.has_ruins = cell.ruin_turns > 0


static func _seasonal_gamma(biome: String, is_wet: bool) -> float:
	match biome:
		"tropical_forest", "coastal_shallows":
			return 1.12 if is_wet else 0.92
		"savanna", "arid_steppe", "tundra":
			return 1.30 if is_wet else 0.52
		"high_mountain":
			return 1.10 if is_wet else 0.60
	return 1.20 if is_wet else 0.75


static func _weather_regen_mult(phase: String) -> float:
	match phase:
		"drought":
			return 0.65
		"frost":
			return 0.75
		"wet_bloom":
			return 1.25
	return 1.0


static func _pick_next_weather(current: String, preset_id: String, rng: RandomNumberGenerator) -> String:
	var roll := rng.randf()
	if current == "normal":
		if preset_id == "preset-finite-island":
			return "drought" if roll < 0.55 else ("wet_bloom" if roll < 0.80 else "frost")
		if roll < 0.36:
			return "wet_bloom"
		if roll < 0.72:
			return "drought"
		return "frost"
	if current == "wet_bloom":
		return "normal" if roll < 0.60 else ("drought" if roll < 0.85 else "frost")
	return "normal" if roll < 0.70 else "wet_bloom"


static func _advance_weather_cycle(state: EvoTypes.WorldState, lang: String) -> void:
	state.weather_turns_left -= 1
	if state.weather_turns_left <= 0:
		state.weather_phase = state.next_weather_phase if EvoTypes.WEATHER_PHASES.has(state.next_weather_phase) else "normal"
		state.weather_turns_left = 2 if state.weather_phase in ["drought", "frost"] else 3
		state.next_weather_phase = _pick_next_weather(state.weather_phase, state.preset_id, state.rng)
		if state.weather_phase != "normal":
			var phase_name := EvoI18n.t(lang, "weather." + state.weather_phase)
			var params := {"phase": phase_name, "turns": str(state.weather_turns_left)}
			var entry := EvoTypes.ChronicleEntry.new()
			entry.id = "chronicle-weather-%d-%s" % [state.generation, state.weather_phase]
			entry.generation = state.generation
			entry.event_type = "weather"
			entry.title = EvoI18n.t(lang, "chronicle_weather_title", params)
			entry.causal_explanation = EvoI18n.t(lang, "chronicle_weather_desc", params)
			entry.hex_id = "0,0"
			state.chronicle.append(entry)
			EvoTypes.push_event(state, "weather", "0,0", "0,0", "", "", float(state.weather_turns_left), 0, {"weather_phase": state.weather_phase})
			if state.weather_phase in ["drought", "frost"]:
				for d: EvoTypes.Deme in state.demes.values():
					EvoRelations.add_social_memory(d, state, "A %s phase began (%d turns)." % [state.weather_phase.replace("_", " "), state.weather_turns_left])
	state.season = "dry_cold" if state.weather_phase in ["drought", "frost"] else "wet_warm"


static func _age_disused_connections(state: EvoTypes.WorldState, next_generation: int) -> void:
	var prev_exchange_conns: Array[Dictionary] = []
	var conn_idx_by_pair: Dictionary = {}
	for existing_conn in state.disused_connections:
		var next_age := int(existing_conn["age"]) + 1
		if next_age > 2:
			continue
		var c_copy := existing_conn.duplicate()
		c_copy["age"] = next_age
		var pk := EvoRelationsStore.make_pair_key(str(c_copy["from_deme_id"]), str(c_copy["to_deme_id"]))
		conn_idx_by_pair[pk] = prev_exchange_conns.size()
		prev_exchange_conns.append(c_copy)
	for fl in state.active_flows:
		if fl.flow_type in ["exchange", "cooperate", "pact"]:
			var fa := fl.from_deme_id
			var fb := fl.to_deme_id
			var pk := EvoRelationsStore.make_pair_key(fa, fb)
			if conn_idx_by_pair.has(pk):
				var conn: Dictionary = prev_exchange_conns[int(conn_idx_by_pair[pk])]
				conn["from_hex_id"] = fl.from_hex_id
				conn["to_hex_id"] = fl.to_hex_id
				conn["age"] = 0
				conn["broken_gen"] = next_generation
			else:
				conn_idx_by_pair[pk] = prev_exchange_conns.size()
				prev_exchange_conns.append({
					"from_hex_id": fl.from_hex_id,
					"to_hex_id": fl.to_hex_id,
					"from_deme_id": fa,
					"to_deme_id": fb,
					"age": 0,
					"broken_gen": next_generation
				})
	state.disused_connections = prev_exchange_conns


static func run_environmental_phase(state: EvoTypes.WorldState, lang: String = "es") -> void:
	_prune_stale_relations(state)

	var prev_generation := state.generation
	var next_generation := state.generation + 1
	state.generation = next_generation

	_age_disused_connections(state, next_generation)
	state.active_flows.clear()
	state.turn_events.clear()
	state.recent_extinction_hexes.clear()

	_advance_weather_cycle(state, lang)
	var is_wet := state.season == "wet_warm"

	if state.glacial_sea_level_cycle and next_generation % 8 == 0:
		state.sea_level = 0.12 if ((next_generation / 8) % 2 == 0) else 0.25

	var biome_changed_hexes: Dictionary = {}
	for cid in state.cells.keys():
		var cell: EvoTypes.HexCell = state.cells[cid]
		if apply_cell_sea_level_transition(cell, state.sea_level):
			biome_changed_hexes[cell.id] = true

	resolve_submerged_demes(state, lang, not biome_changed_hexes.is_empty())
	_prune_stale_relations(state)

	var delta_temp: float = 0.0
	var delta_hum: float = 0.0
	match state.weather_phase:
		"drought":
			delta_temp = 0.07
			delta_hum = -0.09
		"frost":
			delta_temp = -0.09
			delta_hum = -0.03
		"wet_bloom":
			delta_temp = 0.03
			delta_hum = 0.08
	var weather_regen := _weather_regen_mult(state.weather_phase)

	var collapsed_prev_gen_hexes: Dictionary = {}
	for i in range(state.chronicle.size() - 1, -1, -1):
		var entry := state.chronicle[i]
		if entry.generation < prev_generation:
			break
		if entry.event_type == "tragedy_of_commons" and entry.generation == prev_generation:
			collapsed_prev_gen_hexes[entry.hex_id] = true

	for cid in state.cells.keys():
		var cell: EvoTypes.HexCell = state.cells[cid]
		if cell.biome == "ocean":
			cell.current_resources = 0.0
			cell.ruin_turns = 0
			cell.has_ruins = false
			continue
		if biome_changed_hexes.has(cell.id):
			continue

		var cell_gamma := _seasonal_gamma(cell.biome, is_wet) * weather_regen
		step_cell_seasonal_climate(cell, delta_temp, delta_hum, cell_gamma, collapsed_prev_gen_hexes.has(cell.id))

	state.selective_pressure_points += state.selective_pressure_regen_per_turn


static func _evacuate_or_extinguish_deme(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	submerged_ids: Array[String],
	is_flood: bool,
	lang: String
) -> void:
	var is_en := lang == "en"
	var seen_cand: Dictionary = {}
	var candidates: Array[EvoTypes.HexCell] = []
	for shid in submerged_ids:
		for nid in state.get_neighbor_ids(shid):
			if seen_cand.has(nid):
				continue
			seen_cand[nid] = true
			var ncell: EvoTypes.HexCell = state.cells[nid]
			if EvoSpatial.is_passable(ncell) and ncell.deme_ids.is_empty() and (ncell.owner_deme_id == "" or ncell.owner_deme_id == deme.id):
				candidates.append(ncell)

	candidates.sort_custom(func(a: EvoTypes.HexCell, b: EvoTypes.HexCell) -> bool:
		var a_wild := a.owner_deme_id == "" and a.ruin_turns == 0
		var b_wild := b.owner_deme_id == "" and b.ruin_turns == 0
		if a_wild != b_wild:
			return a_wild
		return a.current_resources > b.current_resources
	)

	var origin_hex := submerged_ids[0]
	if not candidates.is_empty():
		var best_cell := candidates[0]
		best_cell.clear_land_use()
		best_cell.deme_ids = [deme.id]
		deme.hex_id = best_cell.id
		deme.urban_hex_ids = [best_cell.id]
		deme.defense_tier = 0
		deme.under_siege_turns = 0
		deme.besieged_by_id = ""
		deme.energy_reserves = snappedf(deme.energy_reserves * 0.80, 0.01)
		var mem := (
			"Flooding forced your people from %s to %s." % [origin_hex, best_cell.id]
			if is_flood
			else "Tectonic uplift forced your people from %s to %s." % [origin_hex, best_cell.id]
		)
		EvoRelations.remember(deme, state, mem)
		EvoBiophysHelpers.push_flow_hexes(state, origin_hex, best_cell.id, "migration", 0.65, deme.id, deme.id)
		EvoTypes.push_event(state, "refugee_flight", origin_hex, best_cell.id, deme.id, "", float(deme.population), 0)
		return

	EvoRuralHinterland._release_all_deme_rural_hexes(state, deme.id)
	EvoTypes.push_event(state, "extinction", origin_hex, origin_hex, deme.id, "", 0.0, deme.population)
	state.demes.erase(deme.id)
	EvoRelationsStore.erase_deme_relations(state, deme.id)
	EvoBiophysHelpers.clear_sieges_by(state, deme.id)
	state.record_extinction(deme.id, deme.lineage_id)
	if not state.recent_extinction_hexes.has(origin_hex):
		state.recent_extinction_hexes.append(origin_hex)

	var entry := EvoTypes.ChronicleEntry.new()
	entry.id = "chronicle-submerge-%d-%s" % [state.generation, deme.id]
	entry.generation = state.generation
	entry.event_type = "extinction"
	if is_flood:
		entry.title = ("%s Submerged" if is_en else "%s Sumergido") % deme.name
		entry.causal_explanation = (
			"%s went extinct when cell (%s) submerged into ocean with no accessible terrestrial refuge." % [deme.name, origin_hex]
			if is_en
			else "%s se extinguió cuando la celda (%s) quedó sumergida en el océano sin refugio terrestre accesible." % [deme.name, origin_hex]
		)
	else:
		entry.title = ("%s Lost to Uplift" if is_en else "%s Aislado por Orogénesis") % deme.name
		entry.causal_explanation = (
			"%s went extinct when cell (%s) rose into impassable mountain peaks with no accessible refuge." % [deme.name, origin_hex]
			if is_en
			else "%s se extinguió cuando la celda (%s) se elevó en cumbres inaccesibles sin refugio cercano." % [deme.name, origin_hex]
		)
	entry.hex_id = origin_hex
	entry.deme_id = deme.id
	entry.lineage_id = deme.lineage_id
	state.chronicle.append(entry)
	EvoBiophysHelpers.mark_lineage_if_extinct(state, deme.lineage_id)


static func _prune_invalid_flows_and_connections(state: EvoTypes.WorldState) -> void:
	var valid_flows: Array[EvoTypes.HexEdgeFlow] = []
	for fl in state.active_flows:
		if fl.from_deme_id != "" and not state.demes.has(fl.from_deme_id):
			continue
		if fl.to_deme_id != "" and not state.demes.has(fl.to_deme_id):
			continue
		if fl.flow_type != "migration":
			if fl.from_deme_id != "" and state.demes.has(fl.from_deme_id):
				fl.from_hex_id = (state.demes[fl.from_deme_id] as EvoTypes.Deme).hex_id
			if fl.to_deme_id != "" and state.demes.has(fl.to_deme_id):
				fl.to_hex_id = (state.demes[fl.to_deme_id] as EvoTypes.Deme).hex_id
			if (state.cells.has(fl.from_hex_id) and (state.cells[fl.from_hex_id] as EvoTypes.HexCell).biome == "ocean") or (state.cells.has(fl.to_hex_id) and (state.cells[fl.to_hex_id] as EvoTypes.HexCell).biome == "ocean"):
				continue
		else:
			if state.cells.has(fl.to_hex_id) and (state.cells[fl.to_hex_id] as EvoTypes.HexCell).biome == "ocean":
				continue
		valid_flows.append(fl)
	state.active_flows = valid_flows

	var valid_conns: Array[Dictionary] = []
	for conn in state.disused_connections:
		var fa := str(conn["from_deme_id"])
		var fb := str(conn["to_deme_id"])
		if (fa != "" and not state.demes.has(fa)) or (fb != "" and not state.demes.has(fb)):
			continue
		var ha := str(conn["from_hex_id"])
		var hb := str(conn["to_hex_id"])
		if (state.cells.has(ha) and (state.cells[ha] as EvoTypes.HexCell).biome == "ocean") or (state.cells.has(hb) and (state.cells[hb] as EvoTypes.HexCell).biome == "ocean"):
			continue
		valid_conns.append(conn)
	state.disused_connections = valid_conns


static func resolve_submerged_demes(
	state: EvoTypes.WorldState,
	lang: String = "es",
	force_revalidate: bool = true
) -> void:
	var terrain_disrupted := force_revalidate
	for cid in state.cells.keys():
		var cell: EvoTypes.HexCell = state.cells[cid]
		if not EvoSpatial.is_passable(cell):
			if cell.owner_deme_id != "" or cell.land_use != "wild" or cell.has_ruins or not cell.deme_ids.is_empty():
				terrain_disrupted = true
			cell.clear_land_use()
			cell.deme_ids.clear()

	for did in state.demes.keys():
		if not state.demes.has(did):
			continue
		var deme: EvoTypes.Deme = state.demes[did]
		var dry_ids: Array[String] = []
		var submerged_ids: Array[String] = []
		for hid in deme.urban_hex_ids:
			var ucell: EvoTypes.HexCell = state.cells[hid]
			if not EvoSpatial.is_passable(ucell):
				submerged_ids.append(hid)
			else:
				dry_ids.append(hid)
		if submerged_ids.is_empty():
			continue

		terrain_disrupted = true
		var origin_cell: EvoTypes.HexCell = state.cells[submerged_ids[0]]
		var is_flood := origin_cell.biome == "ocean"

		if not dry_ids.is_empty():
			deme.urban_hex_ids = dry_ids
			deme.hex_id = dry_ids[0]
			for hid in dry_ids:
				(state.cells[hid] as EvoTypes.HexCell).deme_ids = [deme.id]
			var msg := (
				"Rising waters flooded district %s." % ", ".join(submerged_ids)
				if is_flood
				else "Tectonic uplift made district %s uninhabitable." % ", ".join(submerged_ids)
			)
			EvoRelations.remember(deme, state, msg)
			continue

		_evacuate_or_extinguish_deme(state, deme, submerged_ids, is_flood, lang)

	if terrain_disrupted:
		EvoUnionMerge.revalidate_walled_unions(state)
		EvoRuralHinterland.enforce_rural_hinterland_quotas(state)

	_prune_invalid_flows_and_connections(state)
