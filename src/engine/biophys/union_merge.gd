class_name EvoUnionMerge
extends RefCounted

## Settlement unification (multi-hex walled unions, synoecism absorption), trait/relation merging,
## and contiguity revalidation for split multi-hex cities.


static func _merge_traits_and_relations(host: EvoTypes.Deme, joiner: EvoTypes.Deme, state: EvoTypes.WorldState) -> void:
	if joiner.color != host.color:
		host.secondary_color = joiner.color
	for tid in joiner.biological_trait_ids + joiner.cultural_trait_ids:
		if EvoCulture.can_acquire_trait(host, tid, state.traits_catalog):
			if (state.traits_catalog[tid] as EvoTypes.TraitDef).category == "biological":
				host.biological_trait_ids.append(tid)
			else:
				host.cultural_trait_ids.append(tid)
	EvoCatalog.sync_lineage_traits(state, host)

	for pk in state.relations.keys():
		var partner := EvoRelationsStore.pair_partner(str(pk), joiner.id)
		if partner == "" or partner == host.id:
			continue
		var j_rel: EvoTypes.Relation = state.relations[pk]
		var h_key := EvoRelationsStore.make_pair_key(host.id, partner)
		var low := host.id if host.id < partner else partner
		var high := partner if host.id < partner else host.id
		if not state.relations.has(h_key):
			var copied := EvoTypes.Relation.from_dict(j_rel.to_dict())
			copied.id_a = low
			copied.id_b = high
			var joiner_op := j_rel.get_opinion_from(joiner.id)
			var partner_op := j_rel.get_opinion_from(partner)
			var joiner_gr := j_rel.get_grievance(joiner.id)
			var partner_gr := j_rel.get_grievance(partner)
			var joiner_fv := j_rel.get_favor(joiner.id)
			var partner_fv := j_rel.get_favor(partner)
			if low == host.id:
				copied.opinion_a_to_b = joiner_op
				copied.opinion_b_to_a = partner_op
				copied.grievance_a = joiner_gr
				copied.grievance_b = partner_gr
				copied.favor_a = joiner_fv
				copied.favor_b = partner_fv
			else:
				copied.opinion_a_to_b = partner_op
				copied.opinion_b_to_a = joiner_op
				copied.grievance_a = partner_gr
				copied.grievance_b = joiner_gr
				copied.favor_a = partner_fv
				copied.favor_b = joiner_fv
			copied.sync_trust()
			if copied.proposal_from == joiner.id:
				copied.proposal_from = host.id
			if copied.vassal_of == joiner.id:
				copied.vassal_of = host.id
			state.relations[h_key] = copied
		else:
			var h_rel: EvoTypes.Relation = state.relations[h_key]
			h_rel.id_a = low
			h_rel.id_b = high
			h_rel.pact_turns = maxi(h_rel.pact_turns, j_rel.pact_turns)
			var best_h := maxf(h_rel.get_opinion_from(host.id), j_rel.get_opinion_from(joiner.id))
			var best_p := maxf(h_rel.get_opinion_from(partner), j_rel.get_opinion_from(partner))
			if low == host.id:
				h_rel.opinion_a_to_b = best_h
				h_rel.opinion_b_to_a = best_p
			else:
				h_rel.opinion_a_to_b = best_p
				h_rel.opinion_b_to_a = best_h
			h_rel.sync_trust()
			h_rel.truce_turns = maxi(h_rel.truce_turns, j_rel.truce_turns)
			if h_rel.vassal_of == "" and j_rel.vassal_of == joiner.id:
				h_rel.vassal_of = host.id
				h_rel.vassal_turns = j_rel.vassal_turns
			if h_rel.pact_turns > 0:
				h_rel.feud_turns = 0
	for fl in state.active_flows:
		if fl.from_deme_id == joiner.id:
			fl.from_deme_id = host.id
		if fl.to_deme_id == joiner.id:
			fl.to_deme_id = host.id
	EvoRelationsStore.erase_deme_relations(state, joiner.id)


static func unite(
	a: EvoTypes.Deme,
	b: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	lang: String,
	income_by_deme: Dictionary = {}
) -> bool:
	if EvoPayoffs.union_kind(a, b) == "walled_union":
		if a.urban_hex_ids.size() + b.urban_hex_ids.size() > EvoTypes.MAX_URBAN_HEXES:
			a.last_outcome = "Walled city already at maximum district size (%d)." % EvoTypes.MAX_URBAN_HEXES
			return false
		var a_hosts := a.urban_hex_ids.size() > b.urban_hex_ids.size() or (a.urban_hex_ids.size() == b.urban_hex_ids.size() and a.population >= b.population)
		var host := a if a_hosts else b
		var joiner := b if a_hosts else a
		var host_hex := host.hex_id
		var joiner_hex := joiner.hex_id
		var joiner_name := joiner.name
		var joiner_lineage := joiner.lineage_id
		var joiner_fields := EvoRuralHinterland.owned_hexes(joiner, state)

		host.population += joiner.population
		if income_by_deme.has(host.id) or income_by_deme.has(joiner.id):
			income_by_deme[host.id] = float(income_by_deme.get(host.id, 0.0)) + float(income_by_deme.get(joiner.id, 0.0))
			income_by_deme.erase(joiner.id)
		for u_hid in joiner.urban_hex_ids:
			if not host.urban_hex_ids.has(u_hid):
				host.urban_hex_ids.append(u_hid)
			var u_cell: EvoTypes.HexCell = state.cells[u_hid]
			u_cell.clear_land_use()
			u_cell.deme_ids = [host.id]
		host.energy_reserves = minf(EvoPayoffs.storage_cap(host), host.energy_reserves + joiner.energy_reserves)
		host.defense_tier = maxi(2, maxi(host.defense_tier, joiner.defense_tier))
		host.merged_count += 1 + joiner.merged_count
		host.innovation_counter = maxf(host.innovation_counter, joiner.innovation_counter)

		var host_perim: Dictionary = {}
		for nid in EvoTypes.urban_perimeter_hex_ids(host, state):
			host_perim[nid] = true
		for field in joiner_fields:
			if field.deme_ids.is_empty():
				if host_perim.has(field.id):
					field.owner_deme_id = host.id
				else:
					field.owner_deme_id = ""
					field.land_use = "wild"

		var joiner_id := joiner.id
		_merge_traits_and_relations(host, joiner, state)
		state.demes.erase(joiner_id)
		EvoBiophysHelpers.clear_sieges_by(state, joiner_id)
		EvoBiophysHelpers.mark_lineage_if_extinct(state, joiner_lineage)

		EvoTypes.push_event(state, "walled_union", joiner_hex, host_hex, host.id, joiner_id, float(host.urban_hex_ids.size()), 0, {"target_name": joiner_name})
		EvoBiophysHelpers.push_flow_hexes(state, joiner_hex, host_hex, "merge", 0.9, host.id, host.id)
		host.last_outcome = "You fused walls with %s into a %d-hex city (%d people)." % [joiner_name, host.urban_hex_ids.size(), host.population]
		EvoRelations.remember(host, state, "Fused permanently with %s into a %d-hex walled city (%d people)." % [joiner_name, host.urban_hex_ids.size(), host.population])
		EvoRelations.add_social_memory(host, state, "Fused with %s into a %d-hex walled city." % [joiner_name, host.urban_hex_ids.size()])
		var params := {"deme_a": host.name, "deme_b": joiner_name, "hex": "%s <-> %s" % [host_hex, joiner_hex]}
		EvoBiophysHelpers.append_chronicle(
			state, "chronicle-union-%d-%s-%s" % [state.generation, host.id, joiner.id], "merge",
			EvoI18n.t(lang, "chronicle_walled_union_title", params),
			EvoI18n.t(lang, "chronicle_walled_union_desc", params),
			host_hex, host, joiner_hex, joiner, host.last_reason
		)
		return true

	var a_hosts := a.get_village_tier() > b.get_village_tier() or (a.get_village_tier() == b.get_village_tier() and a.population >= b.population)
	var host := a if a_hosts else b
	var joiner := b if a_hosts else a
	merge_into(host, joiner, state, lang, income_by_deme)
	return true


static func merge_into(
	host: EvoTypes.Deme,
	joiner: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	lang: String,
	income_by_deme: Dictionary = {}
) -> void:
	var host_cell: EvoTypes.HexCell = state.cells[host.hex_id]
	var joiner_cell: EvoTypes.HexCell = state.cells[joiner.hex_id]
	var joiner_lineage := joiner.lineage_id
	var joiner_pop := joiner.population
	var joiner_name := joiner.name
	var joiner_fields := EvoRuralHinterland.owned_hexes(joiner, state)
	var params := {"deme_a": host.name, "deme_b": joiner_name, "hex": host_cell.id, "pop": str(host.population + joiner_pop)}

	host.population += joiner_pop
	if income_by_deme.has(host.id) or income_by_deme.has(joiner.id):
		income_by_deme[host.id] = float(income_by_deme.get(host.id, 0.0)) + float(income_by_deme.get(joiner.id, 0.0))
		income_by_deme.erase(joiner.id)
	host.energy_reserves = minf(EvoPayoffs.storage_cap(host), host.energy_reserves + joiner.energy_reserves)
	host.defense_tier = maxi(host.defense_tier, joiner.defense_tier)
	host.merged_count += 1 + joiner.merged_count
	host.innovation_counter = maxf(host.innovation_counter, joiner.innovation_counter)

	var biome_kmax := float((EvoTypes.BIOME_CLIMATE_DEFAULTS[host_cell.biome] as Dictionary)["k_max"]) if EvoTypes.BIOME_CLIMATE_DEFAULTS.has(host_cell.biome) else host_cell.carrying_capacity_max
	var max_urban_k := maxf(host_cell.carrying_capacity_max, biome_kmax * 1.25)
	var next_k := minf(max_urban_k, host_cell.carrying_capacity + 20.0)
	host_cell.carrying_capacity_max = maxf(host_cell.carrying_capacity_max, next_k)
	host_cell.carrying_capacity = next_k

	var host_perim: Dictionary = {}
	for nid in EvoTypes.urban_perimeter_hex_ids(host, state):
		host_perim[nid] = true
	for u_hid in joiner.urban_hex_ids:
		var u_cell: EvoTypes.HexCell = state.cells[u_hid]
		u_cell.deme_ids.erase(joiner.id)
		if host_perim.has(u_hid):
			u_cell.owner_deme_id = host.id
			u_cell.land_use = EvoRuralHinterland.default_land_use(u_cell.biome)
		else:
			u_cell.owner_deme_id = ""
			u_cell.land_use = "wild"
	for field in joiner_fields:
		if host_perim.has(field.id):
			field.owner_deme_id = host.id
		else:
			field.owner_deme_id = ""
			field.land_use = "wild"

	_merge_traits_and_relations(host, joiner, state)
	state.demes.erase(joiner.id)
	EvoBiophysHelpers.clear_sieges_by(state, joiner.id)
	EvoBiophysHelpers.mark_lineage_if_extinct(state, joiner_lineage)

	EvoTypes.push_event(state, "absorption", joiner_cell.id, host_cell.id, host.id, joiner.id, float(joiner_pop), 0, {"target_name": joiner_name})
	EvoBiophysHelpers.push_flow_hexes(state, joiner_cell.id, host_cell.id, "merge", 0.85, host.id, host.id)
	host.last_outcome = "%s united into your city (%d people)." % [joiner_name, host.population]
	EvoRelations.remember(host, state, "%s joined your settlement (%d people)." % [joiner_name, host.population])
	EvoRelations.add_social_memory(host, state, "%s merged into your settlement." % joiner_name)
	EvoBiophysHelpers.append_chronicle(
		state, "chronicle-merge-%d-%s-%s" % [state.generation, host.id, joiner.id], "merge",
		EvoI18n.t(lang, "chronicle_merge_title", params),
		EvoI18n.t(lang, "chronicle_merge_desc", params),
		host_cell.id, host, joiner_cell.id, joiner, host.last_reason
	)


## Ensures every multi-hex settlement's `urban_hex_ids` remain contiguous; if a middle
## district was conquered or submerged, splits disconnected components cleanly.
static func revalidate_walled_unions(state: EvoTypes.WorldState, income_by_deme: Dictionary = {}) -> void:
	for did in state.demes.keys():
		if not state.demes.has(did):
			continue
		var d: EvoTypes.Deme = state.demes[did]
		if d.urban_hex_ids.size() <= 1:
			continue
		var urban_set: Dictionary = {}
		for hid in d.urban_hex_ids:
			urban_set[hid] = true
		var connected: Dictionary = {d.urban_hex_ids[0]: true}
		var queue: Array[String] = [d.urban_hex_ids[0]]
		var head := 0
		while head < queue.size():
			var cur := queue[head]
			head += 1
			for nid in state.get_neighbor_ids(cur):
				if urban_set.has(nid) and not connected.has(nid):
					connected[nid] = true
					queue.append(nid)
		if connected.size() == d.urban_hex_ids.size():
			continue
		var main_ids: Array[String] = []
		var detached_ids: Array[String] = []
		for hid in d.urban_hex_ids:
			if connected.has(hid):
				main_ids.append(hid)
			else:
				detached_ids.append(hid)
		var total_hexes := d.urban_hex_ids.size()
		d.urban_hex_ids = main_ids
		d.hex_id = main_ids[0]
		for det_hid in detached_ids:
			var det_cell: EvoTypes.HexCell = state.cells[det_hid]
			det_cell.deme_ids.erase(d.id)
			var old_pop := d.population
			var split_pop := maxi(EvoPayoffs.MIN_VIABLE_POP, old_pop / total_hexes)
			if old_pop - split_pop < EvoPayoffs.MIN_VIABLE_POP:
				continue
			var split_food := d.energy_reserves * (float(split_pop) / float(old_pop))
			var sister := EvoBiophysHelpers.create_daughter_deme(d, "m", det_cell, state)
			sister.population = split_pop
			sister.energy_reserves = split_food
			sister.defense_tier = d.defense_tier
			d.population -= split_pop
			d.energy_reserves -= split_food
			EvoBiophysHelpers.transfer_split_income(income_by_deme, d.id, sister.id, split_pop, old_pop)
			var rel := EvoRelationsStore.get_relation(state, d.id, sister.id)
			rel.pact_turns = 3
			rel.opinion_a_to_b = 0.6
			rel.opinion_b_to_a = 0.6
			rel.sync_trust()
			EvoTypes.push_event(state, "city_split", d.hex_id, det_cell.id, d.id, sister.id, float(split_pop), 0)
