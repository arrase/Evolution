class_name EvoSpatial
extends RefCounted

## Single Source of Truth for terrain habitability vs traversability, urban distance,
## territorial & social contact, conquest reach, settle corridors, and landmass reachability.


## Habitable land where settlements and rural farms can exist (excludes ocean & high mountains).
static func is_passable(cell: EvoTypes.HexCell) -> bool:
	return cell.biome not in ["ocean", "high_mountain"] and cell.altitude <= 0.85


## Traversable terrain for travel/corridors (mobility >= 0.45 can cross high mountain passes).
static func is_passable_with_mobility(cell: EvoTypes.HexCell, mobility: float = 0.0) -> bool:
	var max_alt := 0.88 if mobility >= 0.45 else 0.85
	return cell.biome != "ocean" and (cell.biome != "high_mountain" or mobility >= 0.45) and cell.altitude <= max_alt


static func is_passable_for(cell: EvoTypes.HexCell, deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	return is_passable_with_mobility(cell, EvoCatalog.get_deme_vector(deme, state).spatial_mobility)


static func max_settle_hops(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	return 3 if EvoCatalog.get_deme_vector(deme, state).spatial_mobility >= 0.45 else 2


static func min_urban_distance(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	var best := 999
	for ha in a.urban_hex_ids:
		var ca: EvoTypes.HexCell = state.cells[ha]
		for hb in b.urban_hex_ids:
			var cb: EvoTypes.HexCell = state.cells[hb]
			best = mini(best, HexMath.hex_distance(ca.q, ca.r, cb.q, cb.r))
	return best


static func _min_dist_to_urban(cell: EvoTypes.HexCell, deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	var best := 999
	for hid in deme.urban_hex_ids:
		var ucell: EvoTypes.HexCell = state.cells[hid]
		best = mini(best, HexMath.hex_distance(cell.q, cell.r, ucell.q, ucell.r))
	return best


static func _is_friendly_deme(deme: EvoTypes.Deme, other_id: String, state: EvoTypes.WorldState) -> bool:
	if other_id == deme.id:
		return true
	if not state.demes.has(other_id):
		return false
	var other: EvoTypes.Deme = state.demes[other_id]
	if EvoRelationsStore.is_pact_active(state, deme.id, other_id):
		return true
	return other.lineage_id == deme.lineage_id and not EvoRelationsStore.is_vendetta_active(state, deme.id, other_id)


static func reachable_deme_hops(a: EvoTypes.Deme, state: EvoTypes.WorldState, max_hops: int = 2) -> Dictionary:
	var mobility := EvoCatalog.get_deme_vector(a, state).spatial_mobility
	var visited: Dictionary = {}
	var dist_by_hex: Dictionary = {}
	var deme_hops: Dictionary = {}
	var queue: Array[String] = []
	for hid in a.urban_hex_ids:
		visited[hid] = true
		dist_by_hex[hid] = 0
		queue.append(hid)
	var head := 0
	while head < queue.size():
		var cur_id := queue[head]
		head += 1
		var cur_d := int(dist_by_hex[cur_id])
		if cur_d >= max_hops:
			continue
		for nid in state.get_neighbor_ids(cur_id):
			if visited.has(nid):
				continue
			visited[nid] = true
			var ncell: EvoTypes.HexCell = state.cells[nid]
			if not is_passable_with_mobility(ncell, mobility):
				continue
			for oid in ncell.deme_ids:
				if oid != a.id and not deme_hops.has(oid):
					deme_hops[oid] = cur_d + 1
			if cur_d + 1 < max_hops and (ncell.deme_ids.is_empty() or _is_friendly_deme(a, ncell.deme_ids[0], state)):
				dist_by_hex[nid] = cur_d + 1
				queue.append(nid)
	return deme_hops


static func passable_hop_distance(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState, max_hops: int = 2) -> int:
	if a.id == b.id:
		return 0
	var hops := reachable_deme_hops(a, state, max_hops)
	return int(hops[b.id]) if hops.has(b.id) else 999


static func has_territorial_contact(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	if a.id == b.id:
		return false
	var a_fields: Array[EvoTypes.HexCell] = []
	for nid in EvoTypes.urban_perimeter_hex_ids(a, state):
		var ncell: EvoTypes.HexCell = state.cells[nid]
		if ncell.owner_deme_id == b.id:
			return true
		if ncell.owner_deme_id == a.id:
			a_fields.append(ncell)
	for nid in EvoTypes.urban_perimeter_hex_ids(b, state):
		if (state.cells[nid] as EvoTypes.HexCell).owner_deme_id == a.id:
			return true
	for fc in a_fields:
		for fnid in state.get_neighbor_ids(fc.id):
			if (state.cells[fnid] as EvoTypes.HexCell).owner_deme_id == b.id:
				return true
	return false


static func has_social_contact(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	return a.id != b.id and (passable_hop_distance(a, b, state, 2) <= 2 or has_territorial_contact(a, b, state))


static func can_reach_for_conquest(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	if a.id == b.id:
		return false
	if min_urban_distance(a, b, state) <= 1:
		return passable_hop_distance(a, b, state, 1) <= 1
	return has_territorial_contact(a, b, state) and passable_hop_distance(a, b, state, 2) <= 2


static func collect_contact_ids(deme: EvoTypes.Deme, state: EvoTypes.WorldState, hop_map: Dictionary) -> Dictionary:
	var contact_ids: Dictionary = {}
	for oid in hop_map.keys():
		contact_ids[oid] = true
	for nid in EvoTypes.urban_perimeter_hex_ids(deme, state):
		var ncell: EvoTypes.HexCell = state.cells[nid]
		if ncell.owner_deme_id != "" and ncell.owner_deme_id != deme.id:
			contact_ids[ncell.owner_deme_id] = true
		if ncell.owner_deme_id == deme.id:
			for fnid in state.get_neighbor_ids(ncell.id):
				var fcell: EvoTypes.HexCell = state.cells[fnid]
				if fcell.owner_deme_id != "" and fcell.owner_deme_id != deme.id:
					contact_ids[fcell.owner_deme_id] = true
				for oid in fcell.deme_ids:
					if oid != deme.id:
						contact_ids[oid] = true
	return contact_ids


static func contact_demes(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[EvoTypes.Deme]:
	var hop_map := reachable_deme_hops(deme, state, 2)
	var contact_ids := collect_contact_ids(deme, state, hop_map)
	var result: Array[EvoTypes.Deme] = []
	for oid: String in contact_ids.keys():
		if state.demes.has(oid):
			var other: EvoTypes.Deme = state.demes[oid]
			if other.population > 0:
				result.append(other)
	return result


static func adjacent_target(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> EvoTypes.Deme:
	var target_id := str(deme.chosen_action["target"])
	if not state.demes.has(target_id):
		return null
	var other: EvoTypes.Deme = state.demes[target_id]
	return other if min_urban_distance(deme, other, state) == 1 else null


static func social_target(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> EvoTypes.Deme:
	var target_id := str(deme.chosen_action["target"])
	if not state.demes.has(target_id):
		return null
	var other: EvoTypes.Deme = state.demes[target_id]
	return other if has_social_contact(deme, other, state) else null


static func _can_traverse_for_settle(cell: EvoTypes.HexCell, deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	if not cell.deme_ids.is_empty():
		return _is_friendly_deme(deme, cell.deme_ids[0], state)
	if cell.owner_deme_id != "":
		return _is_friendly_deme(deme, cell.owner_deme_id, state)
	return true


static func _frontier_bridge_bonus_for(cell: EvoTypes.HexCell, deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> float:
	for nn_id in state.get_neighbor_ids(cell.id):
		var nn: EvoTypes.HexCell = state.cells[nn_id]
		if is_passable(nn) and nn.deme_ids.is_empty() and nn.owner_deme_id == "" and _min_dist_to_urban(nn, deme, state) > 1:
			return 120.0
	return 0.0


static func _adjacent_to_allied_city(cell: EvoTypes.HexCell, deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	for nn_id in state.get_neighbor_ids(cell.id):
		var nn: EvoTypes.HexCell = state.cells[nn_id]
		for oid in nn.deme_ids:
			if oid != deme.id and state.demes.has(oid):
				var other: EvoTypes.Deme = state.demes[oid]
				if other.get_village_tier() >= 2 and EvoRelationsStore.is_pact_active(state, deme.id, oid):
					return true
	return false


static func settle_corridor_hops(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Dictionary:
	var mobility := EvoCatalog.get_deme_vector(deme, state).spatial_mobility
	var max_hops := 3 if mobility >= 0.45 else 2
	var dist_by_hex: Dictionary = {}
	var queue: Array[String] = []
	for hid in deme.urban_hex_ids:
		dist_by_hex[hid] = 0
		queue.append(hid)
	var head := 0
	while head < queue.size():
		var cur_id := queue[head]
		head += 1
		var cur_d := int(dist_by_hex[cur_id])
		if cur_d >= max_hops:
			continue
		for nid in state.get_neighbor_ids(cur_id):
			if dist_by_hex.has(nid):
				continue
			var ncell: EvoTypes.HexCell = state.cells[nid]
			if not is_passable_with_mobility(ncell, mobility) or not _can_traverse_for_settle(ncell, deme, state):
				continue
			dist_by_hex[nid] = cur_d + 1
			queue.append(nid)
	return dist_by_hex


static func settle_hop_distance(deme: EvoTypes.Deme, target_hex_id: String, state: EvoTypes.WorldState) -> int:
	var min_d := _min_dist_to_urban(state.cells[target_hex_id], deme, state)
	if min_d <= 1:
		return min_d
	var hops := settle_corridor_hops(deme, state)
	return int(hops[target_hex_id]) if hops.has(target_hex_id) else min_d


static func settle_targets_with_hops(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	hops: Dictionary
) -> Array[EvoTypes.HexCell]:
	var result: Array[EvoTypes.HexCell] = []
	var scores: Dictionary = {}
	for hid in hops.keys():
		if int(hops[hid]) == 0:
			continue
		var c: EvoTypes.HexCell = state.cells[hid]
		var is_wild := c.owner_deme_id == ""
		var is_own_field := c.owner_deme_id == deme.id and deme.population >= 155
		if is_passable(c) and c.deme_ids.is_empty() and c.ruin_turns == 0 and (is_wild or is_own_field):
			result.append(c)
			var bonus := _frontier_bridge_bonus_for(c, deme, state)
			if is_own_field and _adjacent_to_allied_city(c, deme, state):
				bonus += 80.0
			scores[hid] = c.current_resources + bonus

	result.sort_custom(func(a: EvoTypes.HexCell, b: EvoTypes.HexCell) -> bool:
		var sa := float(scores[a.id])
		var sb := float(scores[b.id])
		if not is_equal_approx(sa, sb):
			return sa > sb
		var ha := int(hops[a.id])
		var hb := int(hops[b.id])
		if ha != hb:
			return ha < hb
		return a.id < b.id
	)
	return result


static func settle_targets(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[EvoTypes.HexCell]:
	return settle_targets_with_hops(deme, state, settle_corridor_hops(deme, state))


static func reachable_landmass(anchor_hex_id: String, mobility: float, state: EvoTypes.WorldState) -> Dictionary:
	if not state.cells.has(anchor_hex_id):
		return {}
	var visited: Dictionary = {anchor_hex_id: true}
	var queue: Array[String] = [anchor_hex_id]
	var head := 0
	while head < queue.size():
		var cur_id := queue[head]
		head += 1
		for nid in state.get_neighbor_ids(cur_id):
			var ncell: EvoTypes.HexCell = state.cells[nid]
			if visited.has(nid) or not is_passable_with_mobility(ncell, mobility):
				continue
			visited[nid] = true
			queue.append(nid)
	return visited
