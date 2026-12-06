class_name EvoSettlementPhase
extends RefCounted

## Settlement lifecycle: founding camps, occupying conquered hexes, extinction cleanup,
## and isolation tracking for allopatric speciation.


static func resolve_settling(state: EvoTypes.WorldState, lang: String = "es", income_by_deme: Dictionary = {}) -> void:
	for did in state.demes.keys():
		if not state.demes.has(did):
			continue
		var deme: EvoTypes.Deme = state.demes[did]
		if str(deme.chosen_action["type"]) != "settle":
			continue
		var target_id := str(deme.chosen_action["target"])
		var valid_targets := EvoSpatial.settle_targets(deme, state).filter(func(c: EvoTypes.HexCell) -> bool: return c.id == target_id and EvoSpatial.is_passable(c))
		if deme.population < EvoPayoffs.settle_min_pop(deme) or deme.energy_reserves < EvoPayoffs.settle_min_reserves(deme) or valid_targets.is_empty():
			deme.last_outcome = "Your settlers could not leave: the land at %s is no longer free or you lack people/food." % target_id
			continue
		EvoBiophysHelpers.record_baldwin_action(deme, "settle")
		var daughter := found_camp(deme, valid_targets[0], state, lang, income_by_deme)
		deme.last_outcome = "You founded a camp at %s with %d settlers." % [target_id, daughter.population]


static func found_camp(
	deme: EvoTypes.Deme,
	hex: EvoTypes.HexCell,
	state: EvoTypes.WorldState,
	lang: String = "es",
	income_by_deme: Dictionary = {}
) -> EvoTypes.Deme:
	var old_pop := deme.population
	var n := EvoPayoffs.settlers(deme)
	var food := deme.energy_reserves * float(n) / float(old_pop)
	var origin_hex := EvoBiophysHelpers.closest_urban_hex_to_cell(deme, hex, state)
	var daughter := EvoBiophysHelpers.create_daughter_deme(deme, "m", hex, state)
	daughter.population = n
	daughter.energy_reserves = food
	deme.population -= n
	deme.energy_reserves -= food
	EvoBiophysHelpers.transfer_split_income(income_by_deme, deme.id, daughter.id, n, old_pop)
	var rel := EvoRelationsStore.get_relation(state, deme.id, daughter.id)
	rel.opinion_a_to_b = 0.55
	rel.opinion_b_to_a = 0.55
	rel.sync_trust()
	rel.pact_turns = 1
	rel.truce_turns = 3
	EvoRelations.remember(deme, state, "You founded a colony at %s (%d settlers)%s." % [hex.id, n, EvoRelations.posture_tag(deme)])
	EvoRelations.remember(daughter, state, "Founded by settlers from %s." % deme.name)
	EvoRelations.add_social_memory(deme, state, "Founded daughter colony %s at (%s)." % [daughter.name, hex.id])
	EvoRelations.add_social_memory(daughter, state, "Founded as a colony of %s." % deme.name)
	EvoBiophysHelpers.push_flow_hexes(state, origin_hex, hex.id, "migration", 0.6, deme.id, daughter.id)
	EvoTypes.push_event(state, "colonize", origin_hex, hex.id, deme.id, daughter.id, float(n), 0)
	var params := {"actor": deme.name, "target": daughter.name, "settlers": str(n), "hex": hex.id}
	EvoBiophysHelpers.chronicle(
		state,
		"chronicle-colonize-%d-%s" % [state.generation, daughter.id],
		"colonize",
		lang,
		"chronicle_colonize",
		params,
		origin_hex,
		deme,
		hex.id,
		daughter,
		deme.last_reason
	)
	return daughter


## The defender loses its assaulted district to the conquering warband: if multi-hex,
## only the assaulted district is detached; if single-hex, it flees to an empty wild
## neighbor hex or is absorbed (one third of survivors join) if surrounded.
static func occupy_conquered_hex(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	warband_pop: int,
	loot: float,
	captured_tier: int,
	state: EvoTypes.WorldState,
	income_by_deme: Dictionary = {},
	attacker_old_pop: int = 0
) -> EvoTypes.Deme:
	var target_cell := EvoBiophysHelpers.closest_defender_urban_cell(attacker, defender, state)
	var prev_fields := EvoRuralHinterland.owned_hexes(defender, state)
	var captured_fields: Array[EvoTypes.HexCell] = []
	var absorbed := 0

	if defender.urban_hex_ids.size() > 1:
		defender.urban_hex_ids.erase(target_cell.id)
		target_cell.deme_ids.erase(defender.id)
		defender.hex_id = defender.urban_hex_ids[0]
		var remaining_perim: Dictionary = {}
		for nid in EvoTypes.urban_perimeter_hex_ids(defender, state):
			remaining_perim[nid] = true
		for field in prev_fields:
			if not remaining_perim.has(field.id):
				if HexMath.hex_distance(field.q, field.r, target_cell.q, target_cell.r) == 1:
					captured_fields.append(field)
				else:
					field.owner_deme_id = ""
					field.land_use = "wild"
	else:
		var refuge: EvoTypes.HexCell = null
		for nid in state.get_neighbor_ids(target_cell.id):
			var rcell: EvoTypes.HexCell = state.cells[nid]
			if EvoSpatial.is_passable(rcell) and rcell.deme_ids.is_empty() and rcell.owner_deme_id == "" and rcell.ruin_turns == 0 and (refuge == null or rcell.current_resources > refuge.current_resources):
				refuge = rcell
		for field in prev_fields:
			if HexMath.hex_distance(field.q, field.r, target_cell.q, target_cell.r) == 1:
				captured_fields.append(field)
			else:
				field.owner_deme_id = ""
				field.land_use = "wild"
		target_cell.deme_ids.erase(defender.id)
		if refuge != null and defender.population >= EvoPayoffs.MIN_VIABLE_POP:
			refuge.clear_land_use()
			refuge.deme_ids = [defender.id]
			defender.hex_id = refuge.id
			defender.urban_hex_ids = [refuge.id]
			EvoBiophysHelpers.push_flow_hexes(state, target_cell.id, refuge.id, "migration", 0.5, defender.id, defender.id)
			EvoTypes.push_event(state, "refugee_flight", target_cell.id, refuge.id, defender.id, attacker.id, float(defender.population), 0)
		else:
			absorbed = defender.population / 3
			defender.population = 0
		defender.defense_tier = 0

	var warband := EvoBiophysHelpers.create_daughter_deme(attacker, "w", target_cell, state)
	warband.population = warband_pop + absorbed
	warband.energy_reserves = loot
	warband.defense_tier = captured_tier
	var split_denom := attacker_old_pop if attacker_old_pop > 0 else (attacker.population + warband_pop)
	EvoBiophysHelpers.transfer_split_income(income_by_deme, attacker.id, warband.id, warband_pop, split_denom)
	for field in captured_fields:
		field.owner_deme_id = warband.id
	var w_rel := EvoRelationsStore.get_relation(state, attacker.id, warband.id)
	w_rel.opinion_a_to_b = 0.65
	w_rel.opinion_b_to_a = 0.65
	w_rel.sync_trust()
	w_rel.pact_turns = 1
	w_rel.truce_turns = 3
	if defender.urban_hex_ids.size() > 1:
		EvoUnionMerge.revalidate_walled_unions(state, income_by_deme)
	return warband


static func remove_extinct(state: EvoTypes.WorldState, lang: String) -> void:
	var is_en := lang == "en"
	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		if deme.population >= EvoPayoffs.MIN_VIABLE_POP:
			continue
		for field in EvoRuralHinterland.owned_hexes(deme, state):
			field.owner_deme_id = ""
			field.land_use = "wild"
			field.has_ruins = true
			field.ruin_turns = 3
		for hid in deme.urban_hex_ids:
			var ucell: EvoTypes.HexCell = state.cells[hid]
			ucell.deme_ids.erase(deme.id)
			if ucell.deme_ids.is_empty() and ucell.biome != "ocean":
				ucell.has_ruins = true
				ucell.ruin_turns = 3
		EvoTypes.push_event(state, "extinction", deme.hex_id, deme.hex_id, deme.id, "", 0.0, deme.population)
		EvoRelations.record_ally_destroyed(state, deme)
		EvoRelationsStore.erase_deme_relations(state, deme.id)
		state.demes.erase(deme.id)
		EvoBiophysHelpers.clear_sieges_by(state, deme.id)
		state.record_extinction(deme.id, deme.lineage_id)
		var home_cell: EvoTypes.HexCell = state.cells[deme.hex_id]
		if home_cell.deme_ids.is_empty() and not state.recent_extinction_hexes.has(deme.hex_id):
			state.recent_extinction_hexes.append(deme.hex_id)
		var title := ("%s Extinct" if is_en else "%s Extinguió") % deme.name
		var desc := (
			"%s fell below minimum viable population in hex (%s)." % [deme.name, deme.hex_id]
			if is_en
			else "%s cayó por debajo de la población mínima viable en el hexágono (%s)." % [deme.name, deme.hex_id]
		)
		EvoBiophysHelpers.append_chronicle(state, "chronicle-extinct-%d-%s" % [state.generation, deme.id], "extinction", title, desc, deme.hex_id, deme)
		EvoBiophysHelpers.mark_lineage_if_extinct(state, deme.lineage_id)


static func _lineage_anchor_hex(lineage_id: String, state: EvoTypes.WorldState) -> String:
	var founder_hex := (state.lineage_tree[lineage_id] as EvoTypes.LineageNode).founder_hex_id
	if state.cells.has(founder_hex):
		for oid in (state.cells[founder_hex] as EvoTypes.HexCell).deme_ids:
			if state.demes.has(oid) and (state.demes[oid] as EvoTypes.Deme).lineage_id == lineage_id:
				return founder_hex
	var anchor_deme: EvoTypes.Deme = null
	for d: EvoTypes.Deme in state.demes.values():
		if d.lineage_id != lineage_id:
			continue
		var is_root := EvoTypes.strip_migration_suffix(d.id) == d.id
		if anchor_deme == null:
			anchor_deme = d
		else:
			var prev_root := EvoTypes.strip_migration_suffix(anchor_deme.id) == anchor_deme.id
			if (is_root and not prev_root) or (is_root == prev_root and d.id < anchor_deme.id):
				anchor_deme = d
	return anchor_deme.hex_id if anchor_deme != null else founder_hex


static func update_isolation(state: EvoTypes.WorldState) -> void:
	var anchors: Dictionary = {}
	var landmass_cache: Dictionary = {}
	for d: EvoTypes.Deme in state.demes.values():
		if not anchors.has(d.lineage_id):
			anchors[d.lineage_id] = _lineage_anchor_hex(d.lineage_id, state)
		var anchor_hex := str(anchors[d.lineage_id])
		var mobility := EvoPayoffs.vector(d, state).spatial_mobility
		var cache_key := "%s|%d" % [anchor_hex, 1 if mobility >= 0.45 else 0]
		if not landmass_cache.has(cache_key):
			landmass_cache[cache_key] = EvoSpatial.reachable_landmass(anchor_hex, mobility, state)
		var reachable: Dictionary = landmass_cache[cache_key]
		if d.hex_id == anchor_hex or reachable.has(d.hex_id):
			d.isolation_turns = 0
		else:
			d.isolation_turns += 1


# Wave-2 compatibility shims for untouched tests/test_ui_and_world.gd.
# Remove once test_ui_and_world.gd calls EvoTypes.strip_migration_suffix and EvoUnionMerge.unite.

static func strip_migration_suffix(id_str: String) -> String:
	return EvoTypes.strip_migration_suffix(id_str)


static func unite(
	a: EvoTypes.Deme,
	b: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	lang: String,
	income_by_deme: Dictionary = {}
) -> bool:
	return EvoUnionMerge.unite(a, b, state, lang, income_by_deme)
