class_name EvoBiophysHelpers
extends RefCounted

## Shared biophysical utility helpers (hex proximity, flows, chronicles, lineage/siege cleanup,
## birth-turn income transfers, and Baldwin action recording). Depends only on Layer 0 core.

const _BALDWIN_IGNORED_ACTIONS: Array[String] = ["none", "forage", "pay_tribute", "break_pact"]


static func strip_migration_suffix(id_str: String) -> String:
	return EvoTypes.strip_migration_suffix(id_str)


static func strip_coord_suffix(name_str: String) -> String:
	return EvoTypes.strip_coord_suffix(name_str)


static func closest_urban_hex_to(
	from_deme: EvoTypes.Deme,
	to_deme: EvoTypes.Deme,
	state: EvoTypes.WorldState
) -> String:
	var best_hex := from_deme.hex_id
	var best_dist := 999
	for ha in from_deme.urban_hex_ids:
		var ca: EvoTypes.HexCell = state.cells[ha]
		for hb in to_deme.urban_hex_ids:
			var cb: EvoTypes.HexCell = state.cells[hb]
			var dist := HexMath.hex_distance(ca.q, ca.r, cb.q, cb.r)
			if dist < best_dist:
				best_dist = dist
				best_hex = ha
	return best_hex


static func closest_defender_urban_cell(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	state: EvoTypes.WorldState
) -> EvoTypes.HexCell:
	return state.cells[closest_urban_hex_to(defender, attacker, state)]


static func closest_urban_hex_to_cell(
	deme: EvoTypes.Deme,
	target: EvoTypes.HexCell,
	state: EvoTypes.WorldState
) -> String:
	var best_hex := deme.hex_id
	var best_dist := 999
	for ha in deme.urban_hex_ids:
		var ca: EvoTypes.HexCell = state.cells[ha]
		var dist := HexMath.hex_distance(ca.q, ca.r, target.q, target.r)
		if dist < best_dist:
			best_dist = dist
			best_hex = ha
	return best_hex


static func push_flow_hexes(
	state: EvoTypes.WorldState,
	from_hex: String,
	to_hex: String,
	flow_type: String,
	intensity: float,
	from_deme: String,
	to_deme: String
) -> void:
	var flow := EvoTypes.HexEdgeFlow.new()
	flow.from_hex_id = from_hex
	flow.to_hex_id = to_hex
	flow.flow_type = flow_type
	flow.intensity = intensity
	flow.from_deme_id = from_deme
	flow.to_deme_id = to_deme
	state.active_flows.append(flow)


static func push_flow(
	state: EvoTypes.WorldState,
	a: EvoTypes.Deme,
	b: EvoTypes.Deme,
	flow_type: String,
	intensity: float
) -> void:
	var from_hex := closest_urban_hex_to(a, b, state)
	var to_hex := closest_urban_hex_to(b, a, state)
	push_flow_hexes(state, from_hex, to_hex, flow_type, intensity, a.id, b.id)


static func append_chronicle(
	state: EvoTypes.WorldState,
	entry_id: String,
	event_type: String,
	title: String,
	desc: String,
	hex_id: String,
	deme: EvoTypes.Deme,
	target_hex_id: String = "",
	target_deme: EvoTypes.Deme = null,
	reason: String = ""
) -> void:
	var entry := EvoTypes.ChronicleEntry.new()
	entry.id = entry_id
	entry.generation = state.generation
	entry.event_type = event_type
	entry.title = title
	entry.causal_explanation = desc
	entry.hex_id = hex_id
	entry.target_hex_id = target_hex_id
	entry.deme_id = deme.id
	entry.actor_name = deme.name
	if target_deme != null:
		entry.target_deme_id = target_deme.id
		entry.target_name = target_deme.name
	entry.reason = reason
	entry.lineage_id = deme.lineage_id
	state.chronicle.append(entry)


static func chronicle(
	state: EvoTypes.WorldState,
	entry_id: String,
	event_type: String,
	lang: String,
	key: String,
	params: Dictionary,
	hex_id: String,
	deme: EvoTypes.Deme,
	target_hex_id: String = "",
	target_deme: EvoTypes.Deme = null,
	reason: String = ""
) -> void:
	append_chronicle(
		state,
		entry_id,
		event_type,
		EvoI18n.t(lang, key + "_title", params),
		EvoI18n.t(lang, key + "_desc", params),
		hex_id,
		deme,
		target_hex_id,
		target_deme,
		reason
	)


static func mark_lineage_if_extinct(state: EvoTypes.WorldState, lineage_id: String) -> void:
	for d: EvoTypes.Deme in state.demes.values():
		if d.lineage_id == lineage_id:
			return
	if state.lineage_tree.has(lineage_id):
		(state.lineage_tree[lineage_id] as EvoTypes.LineageNode).extinct_generation = state.generation


static func clear_sieges_by(state: EvoTypes.WorldState, removed_id: String) -> void:
	if removed_id == "":
		return
	for d: EvoTypes.Deme in state.demes.values():
		if d.besieged_by_id == removed_id:
			d.under_siege_turns = 0
			d.besieged_by_id = ""


static func transfer_split_income(
	income_by_deme: Dictionary,
	parent_id: String,
	daughter_id: String,
	split_pop: int,
	parent_old_pop: int
) -> void:
	if parent_old_pop <= 0 or split_pop <= 0 or not income_by_deme.has(parent_id):
		return
	var parent_income := float(income_by_deme[parent_id])
	var ratio := clampf(float(split_pop) / float(parent_old_pop), 0.0, 1.0)
	var share := parent_income * ratio
	income_by_deme[parent_id] = maxf(0.0, parent_income - share)
	income_by_deme[daughter_id] = float(income_by_deme.get(daughter_id, 0.0)) + share


static func record_baldwin_action(deme: EvoTypes.Deme, action_type: String) -> void:
	if action_type == "" or action_type in _BALDWIN_IGNORED_ACTIONS:
		return
	var prev_cnt := int(deme.baldwin_counters[action_type]) if deme.baldwin_counters.has(action_type) else 0
	deme.baldwin_counters[action_type] = prev_cnt + 1


static func create_daughter_deme(
	parent: EvoTypes.Deme,
	marker: String,
	hex: EvoTypes.HexCell,
	state: EvoTypes.WorldState
) -> EvoTypes.Deme:
	var root_id := EvoTypes.strip_migration_suffix(parent.id)
	var seq := state.next_deme_seq
	state.next_deme_seq += 1
	var daughter_id := "%s-%s%d-%d_%d-%d" % [root_id, marker, state.generation, hex.q, hex.r, seq]
	var daughter := EvoTypes.Deme.new()
	daughter.id = daughter_id
	daughter.name = ("%s (%s)" % [EvoTypes.strip_coord_suffix(parent.name), hex.id]).substr(0, 60)
	daughter.lineage_id = parent.lineage_id
	daughter.strategy_id = parent.strategy_id
	daughter.faction_slot = parent.faction_slot
	daughter.color = parent.color
	daughter.hex_id = hex.id
	daughter.urban_hex_ids = [hex.id]
	daughter.biological_trait_ids = parent.biological_trait_ids.duplicate()
	daughter.cultural_trait_ids = parent.cultural_trait_ids.duplicate()
	daughter.ethos = parent.ethos.duplicate()
	if marker == "m":
		for axis in ["martial", "mercantile", "communal"]:
			daughter.ethos[axis] = snappedf(clampf(float(daughter.ethos[axis]) + state.rng.randf_range(-0.06, 0.06), -1.0, 1.0), 0.0001)
	daughter.decision_model_tag = parent.decision_model_tag
	daughter.reputation = parent.reputation
	daughter.salubrity = parent.salubrity
	hex.clear_land_use()
	hex.deme_ids = [daughter_id]
	state.demes[daughter_id] = daughter
	return daughter
