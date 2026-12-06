class_name EvoWorldStats
extends RefCounted

## Single-pass per-faction world statistics aggregation and history recording.


static func _is_side_b_deme(state: EvoTypes.WorldState, d: EvoTypes.Deme) -> bool:
	if d.faction_slot == "B":
		return true
	if d.faction_slot == "A":
		return false
	if state.strategy_a_id != state.strategy_b_id:
		if d.strategy_id == state.strategy_b_id:
			return true
		if d.strategy_id == state.strategy_a_id:
			return false
	return d.id.begins_with("deme-rift-east") or d.id.begins_with("deme-darwin-rival") or d.id.begins_with("deme-island-2")


static func _new_slot_stats(strat_id: String, empty_zero: bool = false) -> Dictionary:
	return {
		"strategy_id": strat_id,
		"villages": 0,
		"population": 0,
		"pop_delta": 0,
		"reserves": 0.0,
		"food_intake": 0.0,
		"food_need": 0.0,
		"food_ratio": 0.0 if empty_zero else 1.0,
		"salubrity_avg": 0.0 if empty_zero else 1.0,
		"infected": 0,
		"starving": 0,
		"rural_hexes": 0
	}


static func compute_world_stats(state: EvoTypes.WorldState) -> Dictionary:
	var by_slot: Dictionary = {}
	var sal_sum_by_slot: Dictionary = {}
	var unions_count: int = 0

	for d: EvoTypes.Deme in state.demes.values():
		if d.population <= 0:
			continue
		if d.urban_hex_ids.size() > 1:
			unions_count += 1
		var slot := d.faction_slot if d.faction_slot != "" else ("B" if _is_side_b_deme(state, d) else "A")
		if not by_slot.has(slot):
			by_slot[slot] = _new_slot_stats(d.strategy_id)
			sal_sum_by_slot[slot] = 0.0
		var st: Dictionary = by_slot[slot]
		st["villages"] = int(st["villages"]) + 1
		st["population"] = int(st["population"]) + d.population
		st["pop_delta"] = int(st["pop_delta"]) + d.last_population_delta
		st["reserves"] = float(st["reserves"]) + d.energy_reserves
		st["food_intake"] = float(st["food_intake"]) + d.last_food_intake
		st["food_need"] = float(st["food_need"]) + d.last_food_need
		if d.infection_turns > 0:
			st["infected"] = int(st["infected"]) + 1
		if d.get_vital_status() == "starving":
			st["starving"] = int(st["starving"]) + 1
		sal_sum_by_slot[slot] = float(sal_sum_by_slot[slot]) + d.salubrity

	for c: EvoTypes.HexCell in state.cells.values():
		if c.owner_deme_id != "" and (c.land_use == "crops" or c.land_use == "pasture") and state.demes.has(c.owner_deme_id):
			var owner: EvoTypes.Deme = state.demes[c.owner_deme_id]
			var slot := owner.faction_slot if owner.faction_slot != "" else ("B" if _is_side_b_deme(state, owner) else "A")
			if by_slot.has(slot):
				var st_r: Dictionary = by_slot[slot]
				st_r["rural_hexes"] = int(st_r["rural_hexes"]) + 1

	for slot in by_slot.keys():
		var st: Dictionary = by_slot[slot]
		var vc := int(st["villages"])
		var nd := float(st["food_need"])
		st["food_ratio"] = clampf(float(st["food_intake"]) / maxf(1.0, nd), 0.0, 2.0) if nd > 0.0 else (1.0 if vc > 0 else 0.0)
		st["salubrity_avg"] = (float(sal_sum_by_slot[slot]) / float(vc)) if vc > 0 else 0.0

	var side_a: Dictionary = (by_slot["A"] as Dictionary).duplicate() if by_slot.has("A") else _new_slot_stats(state.strategy_a_id, true)
	side_a["strategy_id"] = state.strategy_a_id
	var side_b: Dictionary = (by_slot["B"] as Dictionary).duplicate() if by_slot.has("B") else _new_slot_stats(state.strategy_b_id, true)
	side_b["strategy_id"] = state.strategy_b_id

	var pacts_count: int = 0
	var vendettas_count: int = 0
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.pact_turns > 0:
			pacts_count += 1
		elif rel.feud_turns > 0:
			vendettas_count += 1

	var wars_count: int = 0
	var events_src := state.turn_events if not state.turn_events.is_empty() else state.last_turn_events
	for ev in events_src:
		if str(ev["type"]) in ["war", "war_repelled", "siege", "raid", "raid_repelled", "betrayal", "revolt"]:
			wars_count += 1

	return {
		"generation": state.generation,
		"a": side_a,
		"b": side_b,
		"by_slot": by_slot,
		"pacts": pacts_count,
		"vendettas": vendettas_count,
		"unions": unions_count,
		"wars": wars_count
	}


static func record_turn_stats(state: EvoTypes.WorldState) -> void:
	var snap := compute_world_stats(state)
	if not state.stats_history.is_empty() and int(state.stats_history.back()["generation"]) == state.generation:
		state.stats_history[state.stats_history.size() - 1] = snap
	else:
		state.stats_history.append(snap)
	while state.stats_history.size() > EvoTypes.STATS_HISTORY_LIMIT:
		state.stats_history.pop_front()
