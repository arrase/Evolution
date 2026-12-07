class_name EvoSituationReport
extends RefCounted

## Stable-to-volatile compact situation report for `/api/chat`.

const DIRECTIONS: Dictionary = {
	Vector2i(1, 0): "E", Vector2i(1, -1): "NE", Vector2i(0, -1): "NW",
	Vector2i(-1, 0): "W", Vector2i(-1, 1): "SW", Vector2i(0, 1): "SE"
}


static func doctrine_of(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var strategy: EvoTypes.StrategyDef = state.strategies_catalog[deme.strategy_id]
	var doc := EvoI18n.strategy_doctrine("en", strategy)
	if doc != "":
		return doc
	return strategy.doctrine if strategy.doctrine != "" else EvoI18n.strategy_description("en", strategy)


static func culture_name(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var strategy: EvoTypes.StrategyDef = state.strategies_catalog[deme.strategy_id]
	return EvoI18n.strategy_text(strategy.id, "name", strategy.name, "en")


static func _compass_dir(from_cell: EvoTypes.HexCell, to_cell: EvoTypes.HexCell) -> String:
	var dq := to_cell.q - from_cell.q
	var dr := to_cell.r - from_cell.r
	var delta := Vector2i(dq, dr)
	if DIRECTIONS.has(delta):
		return str(DIRECTIONS[delta])
	var x := float(dq) + 0.5 * float(dr)
	var y := 0.8660254 * float(dr)
	if absf(y) < 0.25:
		return "E" if x >= 0.0 else "W"
	if y < 0.0:
		return "NE" if x >= 0.0 else "NW"
	return "SE" if x >= 0.0 else "SW"


static func _compact_trait_names(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var names: Array[String] = []
	for tid in deme.biological_trait_ids + deme.cultural_trait_ids:
		if state.traits_catalog.has(tid):
			names.append(EvoI18n.trait_name("en", state.traits_catalog[tid] as EvoTypes.TraitDef))
	return ", ".join(names) if not names.is_empty() else "none"


static func _sea_level_info(state: EvoTypes.WorldState) -> Dictionary:
	var turns_left := 8 - (state.generation % 8)
	var will_fall := (((state.generation + turns_left) / 8) % 2) == 0
	return {"turns_left": turns_left, "will_fall": will_fall}


static func _collect_vitals(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> Dictionary:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need: float
	if turn_ctx.has("need_by_deme") and (turn_ctx["need_by_deme"] as Dictionary).has(deme.id):
		need = float((turn_ctx["need_by_deme"] as Dictionary)[deme.id])
	else:
		need = EvoPayoffs.food_need(deme, cell, state)

	var owned: Array[EvoTypes.HexCell]
	if turn_ctx.has("owned_by_deme") and (turn_ctx["owned_by_deme"] as Dictionary).has(deme.id):
		owned = (turn_ctx["owned_by_deme"] as Dictionary)[deme.id]
	else:
		owned = EvoRuralHinterland.owned_hexes(deme, state)

	var forage_inc: float
	var intensify_inc: float
	if turn_ctx.has("forage_inc_by_deme") and (turn_ctx["forage_inc_by_deme"] as Dictionary).has(deme.id):
		forage_inc = float((turn_ctx["forage_inc_by_deme"] as Dictionary)[deme.id])
		intensify_inc = float((turn_ctx["intensify_inc_by_deme"] as Dictionary)[deme.id])
	else:
		var rural := EvoRuralHinterland.rural_yield_for_owned(deme, state, owned, deme.defense_posture)
		var pact_mult := EvoPayoffs.pact_multiplier(deme, state, turn_ctx)
		forage_inc = (EvoPayoffs.urban_harvest(deme, state, "forage") + rural) * pact_mult
		intensify_inc = (EvoPayoffs.urban_harvest(deme, state, "intensify") + rural) * pact_mult

	var land_pct: int
	if turn_ctx.has("urban_k_pct_by_deme") and (turn_ctx["urban_k_pct_by_deme"] as Dictionary).has(deme.id):
		land_pct = int((turn_ctx["urban_k_pct_by_deme"] as Dictionary)[deme.id])
	else:
		var k_sum := 0.0
		var k_max_sum := 0.0
		for hid in deme.urban_hex_ids:
			var uc: EvoTypes.HexCell = state.cells[hid]
			k_sum += uc.carrying_capacity
			k_max_sum += uc.carrying_capacity_max
		land_pct = int(roundf(k_sum / maxf(1.0, k_max_sum) * 100.0))

	var safe_buffer := need * EvoPayoffs.SPOILAGE_BUFFER_TURNS
	var spoil_loss := int(roundf((deme.energy_reserves - safe_buffer) * EvoPayoffs.SPOILAGE_RATE)) if deme.energy_reserves > safe_buffer else 0

	var own_n := 0
	var own_pop := 0
	var riv_n := 0
	var riv_pop := 0
	if turn_ctx.has("lineage_counts"):
		var l_counts: Dictionary = turn_ctx["lineage_counts"]
		var l_pops: Dictionary = turn_ctx["lineage_pops"]
		own_n = int(l_counts.get(deme.lineage_id, 0))
		own_pop = int(l_pops.get(deme.lineage_id, 0))
		riv_n = int(turn_ctx["total_demes"]) - own_n
		riv_pop = int(turn_ctx["total_pop"]) - own_pop
	else:
		for d: EvoTypes.Deme in state.demes.values():
			if d.lineage_id == deme.lineage_id:
				own_n += 1
				own_pop += d.population
			else:
				riv_n += 1
				riv_pop += d.population

	return {
		"cell": cell,
		"need": need,
		"spoil_loss": spoil_loss,
		"forage_inc": forage_inc,
		"intensify_inc": intensify_inc,
		"land_pct": land_pct,
		"fields_owned": owned.size(),
		"fields_quota": EvoRuralHinterland.deme_rural_quota(deme, state),
		"sal_pct": int(roundf(deme.salubrity * 100.0)),
		"own_n": own_n,
		"own_pop": own_pop,
		"riv_n": riv_n,
		"riv_pop": riv_pop
	}


static func _regional_radar_line(
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	state: EvoTypes.WorldState,
	contacts: Array[EvoTypes.Deme],
	turn_ctx: Dictionary = {}
) -> String:
	var contact_ids: Dictionary = {deme.id: true}
	for c in contacts:
		contact_ids[c.id] = true

	var buckets: Array = [[], [], [], []]
	var any_found := false
	if turn_ctx.has("living_demes"):
		# Pre-sorted by (population desc, id asc) once per turn: bucketing by dist 1..4 avoids per-deme sorting.
		for other: EvoTypes.Deme in turn_ctx["living_demes"]:
			if contact_ids.has(other.id):
				continue
			var ocell: EvoTypes.HexCell = state.cells[other.hex_id]
			var dist := HexMath.hex_distance(cell.q, cell.r, ocell.q, ocell.r)
			if dist >= 1 and dist <= 4:
				var b: Array = buckets[dist - 1]
				if b.size() < 6:
					b.append(other)
					any_found = true
	else:
		var radar: Array[Dictionary] = []
		for other: EvoTypes.Deme in state.demes.values():
			if contact_ids.has(other.id) or other.population <= 0 or not state.cells.has(other.hex_id):
				continue
			var ocell: EvoTypes.HexCell = state.cells[other.hex_id]
			var dist := HexMath.hex_distance(cell.q, cell.r, ocell.q, ocell.r)
			if dist >= 1 and dist <= 4:
				radar.append({"deme": other, "dist": dist})
		if radar.is_empty():
			return ""
		radar.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var da := int(a["dist"])
			var db := int(b["dist"])
			if da != db:
				return da < db
			var pa := (a["deme"] as EvoTypes.Deme).population
			var pb := (b["deme"] as EvoTypes.Deme).population
			if pa != pb:
				return pa > pb
			return (a["deme"] as EvoTypes.Deme).id < (b["deme"] as EvoTypes.Deme).id
		)
		for item in radar.slice(0, 6):
			(buckets[int(item["dist"]) - 1] as Array).append(item["deme"])
			any_found = true

	if not any_found:
		return ""
	var parts: Array[String] = []
	for d_idx in range(4):
		var dist := d_idx + 1
		for other: EvoTypes.Deme in buckets[d_idx]:
			var ocell: EvoTypes.HexCell = state.cells[other.hex_id]
			parts.append("%s [%s, T%s, %d pop] %s (%s, %d hexes)" % [
				other.name, culture_name(other, state), other.get_village_roman(), other.population,
				_compass_dir(cell, ocell), other.hex_id, dist
			])
			if parts.size() >= 6:
				return "Regional radar (3-4 hexes): %s." % "; ".join(parts)
	return "Regional radar (3-4 hexes): %s." % "; ".join(parts)


static func _pending_lines(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> Array[String]:
	var lines: Array[String] = []
	if turn_ctx.has("pending_by_deme"):
		var pending_map: Dictionary = turn_ctx["pending_by_deme"]
		if not pending_map.has(deme.id):
			return lines
		for item in pending_map[deme.id]:
			var partner_id := str(item["proposer_id"])
			if not state.demes.has(partner_id):
				continue
			var partner: EvoTypes.Deme = state.demes[partner_id]
			var rel: EvoTypes.Relation = item["rel"]
			match str(item["kind"]):
				"pact":
					lines.append("%s proposes an alliance." % partner.name)
				"union":
					lines.append("%s proposes to unite with you." % partner.name)
				"tribute":
					lines.append("%s demands %d food tribute (vassalage or casus belli)." % [partner.name, int(rel.proposal_amount)])
		return lines

	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.proposal_from == "" or rel.proposal_from == deme.id:
			continue
		var partner_id := EvoRelationsStore.pair_partner(str(pk), deme.id)
		if partner_id == "" or rel.proposal_from != partner_id or not state.demes.has(partner_id):
			continue
		var partner: EvoTypes.Deme = state.demes[partner_id]
		match rel.proposal_kind:
			"pact":
				lines.append("%s proposes an alliance." % partner.name)
			"union":
				lines.append("%s proposes to unite with you." % partner.name)
			"tribute":
				lines.append("%s demands %d food tribute (vassalage or casus belli)." % [partner.name, int(rel.proposal_amount)])
	return lines


static func _compact_relation(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var key := EvoRelationsStore.make_pair_key(deme.id, other.id)
	var p: Array[String] = ["kin" if other.lineage_id == deme.lineage_id else "foreign"]
	var rel: EvoTypes.Relation = state.relations.get(key, null)
	if rel == null:
		p.append("neutral")
		return ", ".join(p)
	if rel.vassal_turns > 0 and rel.vassal_of == other.id:
		p.append("OVERLORD %dt" % rel.vassal_turns)
	elif rel.vassal_turns > 0 and rel.vassal_of == deme.id:
		p.append("VASSAL %dt" % rel.vassal_turns)
	elif rel.pact_turns > 0:
		p.append("ALLY %dt" % rel.pact_turns)
	elif rel.feud_turns > 0:
		p.append("FEUD %dt" % rel.feud_turns)
	elif rel.truce_turns > 0:
		p.append("truce %dt" % rel.truce_turns)
	p.append("op %+.2f/%+.2f" % [rel.get_opinion_from(deme.id), rel.get_opinion_from(other.id)])
	if rel.get_grievance(deme.id) >= 0.08:
		p.append("griev %.2f" % rel.get_grievance(deme.id))
	if rel.get_favor(deme.id) >= 0.08:
		p.append("owe %.2f" % rel.get_favor(deme.id))
	if rel.get_favor(other.id) >= 0.08:
		p.append("owed %.2f" % rel.get_favor(other.id))
	if rel.trade_count > 0:
		p.append("%d trades" % rel.trade_count)
	if deme.casus_belli.has(other.id) and int(deme.casus_belli[other.id]) > 0:
		p.append("CB %dt" % int(deme.casus_belli[other.id]))
	if other.under_siege_turns > 0:
		p.append("SIEGED %dt" % other.under_siege_turns)
	return ", ".join(p)


static func build(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var hops_map := EvoSpatial.settle_corridor_hops(deme, state)
	var targets := EvoSpatial.settle_targets_with_hops(deme, state, hops_map)
	return build_chat_briefing(deme, state, hops_map, targets, EvoActionMenu.sorted_contact_demes(deme, state))


## Compact briefing for `/api/chat` so user turns stay strictly < 512 tokens for SWA KV-cache hits.
static func build_chat_briefing(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	hops_map: Dictionary,
	targets: Array[EvoTypes.HexCell],
	contacts: Array[EvoTypes.Deme],
	turn_ctx: Dictionary = {}
) -> String:
	var v := _collect_vitals(deme, state, turn_ctx)
	var cell: EvoTypes.HexCell = v["cell"]
	var alert_parts: Array[String] = []
	if deme.infection_turns > 0:
		alert_parts.append("INFECTED %dt" % deme.infection_turns)
	elif deme.salubrity < 0.48:
		alert_parts.append("EPIDEMIC RISK")
	if deme.under_siege_turns > 0:
		var b_name := (state.demes[deme.besieged_by_id] as EvoTypes.Deme).name if state.demes.has(deme.besieged_by_id) else "enemy"
		alert_parts.append("UNDER SIEGE by %s (%dt)" % [b_name, deme.under_siege_turns])
	var alert_txt := " [%s]" % ", ".join(alert_parts) if not alert_parts.is_empty() else ""

	var city_tag := "T%s %dh-city" % [deme.get_village_roman(), deme.urban_hex_ids.size()] if deme.urban_hex_ids.size() > 1 else "T%s" % deme.get_village_roman()
	var lines: Array[String] = [
		"YOU: %s (%s, %s %s) | %s" % [deme.name, city_tag, cell.id, cell.biome.replace("_", " "), culture_name(deme, state)],
		"DOCTRINE: %s" % doctrine_of(deme, state),
		"ETHOS: martial %+.2f, mercantile %+.2f, communal %+.2f | Traits: %s" % [
			float(deme.ethos["martial"]), float(deme.ethos["mercantile"]), float(deme.ethos["communal"]),
			_compact_trait_names(deme, state)
		]
	]
	if deme.current_plan != "":
		lines.append("PLAN: %s" % deme.current_plan)
	if not deme.social_memory.is_empty():
		lines.append("MEMORY: %s" % "; ".join(deme.social_memory.slice(0, 5)))
	elif not deme.memory.is_empty():
		lines.append("MEMORY: %s" % "; ".join(deme.memory.slice(0, 3)))
	if not deme.inbox.is_empty():
		var inb: Array[String] = []
		for msg in deme.inbox.slice(0, 3):
			inb.append("%s(T%d): \"%s\"" % [str(msg["from_name"]), int(msg["turn"]), str(msg["text"])])
		lines.append("INBOX: %s" % " | ".join(inb))

	var delta_n := int(roundf(deme.last_energy_delta))
	var delta_s := "+%d" % delta_n if delta_n >= 0 else str(delta_n)
	var spoil_s := ", spoil -%d" % int(v["spoil_loss"]) if int(v["spoil_loss"]) > 0 else ""
	lines.append(
		"T%d %s, weather %s (%dt->%s): %dp, %df (need %d, forage~%d, intens~%d, delta %s%s), K%d%%, %d/%d fields, %s, %s, sal %d%%, rep %+.2f, kin %d/%dp vs rivals %d/%dp%s." % [
			state.generation, "wet" if state.season == "wet_warm" else "dry",
			state.weather_phase.replace("_", " "), state.weather_turns_left, state.next_weather_phase.replace("_", " "),
			deme.population, int(deme.energy_reserves), int(roundf(float(v["need"]))),
			int(roundf(float(v["forage_inc"]))), int(roundf(float(v["intensify_inc"]))), delta_s, spoil_s,
			int(v["land_pct"]), int(v["fields_owned"]), int(v["fields_quota"]),
			EvoPayoffs.WALL_NAMES[deme.defense_tier], deme.defense_posture, int(v["sal_pct"]), deme.reputation,
			int(v["own_n"]), int(v["own_pop"]), int(v["riv_n"]), int(v["riv_pop"]), alert_txt
		]
	)

	var ready_parts: Array[String] = []
	if deme.defense_tier < 3 and EvoPayoffs.can_fortify(deme, cell):
		ready_parts.append("fortify %s(%df,%dland)" % [
			EvoPayoffs.WALL_NAMES[deme.defense_tier + 1],
			int(EvoPayoffs.fortify_cost_reserves(deme)),
			int(EvoPayoffs.fortify_cost_hex(deme))
		])
	if EvoPayoffs.can_innovate(deme, state):
		ready_parts.append("innov %.2f(+%.2f)" % [deme.innovation_counter, EvoPayoffs.innovation_step(deme, state)])
	if state.glacial_sea_level_cycle:
		var sea := _sea_level_info(state)
		ready_parts.append("sea %s %dt" % ["FALLS" if bool(sea["will_fall"]) else "RISES", int(sea["turns_left"])])
	if not ready_parts.is_empty():
		lines.append("READY: %s" % " | ".join(ready_parts))

	if contacts.is_empty():
		lines.append("NEIGHBORS: none")
	else:
		lines.append("NEIGHBORS:")
		for other: EvoTypes.Deme in contacts.slice(0, EvoActionMenu.MAX_NEIGHBORS):
			var ocell: EvoTypes.HexCell = state.cells[other.hex_id]
			var dist := EvoSpatial.min_urban_distance(deme, other, state)
			var rel_s := _compact_relation(deme, other, state)
			lines.append("- %s (%s, %s, %s %dh): %dp %df %s %s; %s; rep %+.2f" % [
				other.id, other.name, culture_name(other, state), _compass_dir(cell, ocell), dist,
				other.population, int(other.energy_reserves), EvoPayoffs.WALL_NAMES[other.defense_tier],
				other.defense_posture, rel_s, other.reputation
			])

	var ruin_parts: Array[String] = []
	var mobility := EvoPayoffs.vector(deme, state).spatial_mobility
	for nid in EvoTypes.urban_perimeter_hex_ids(deme, state):
		var ncell: EvoTypes.HexCell = state.cells[nid]
		if ncell.ruin_turns > 0 and ncell.deme_ids.is_empty() and EvoSpatial.is_passable_with_mobility(ncell, mobility):
			ruin_parts.append("%s %s (%dt)" % [_compass_dir(cell, ncell), ncell.id, ncell.ruin_turns])
	if not ruin_parts.is_empty():
		lines.append("RUINS: %s" % "; ".join(ruin_parts))

	var radar := _regional_radar_line(deme, cell, state, contacts, turn_ctx)
	if radar != "":
		lines.append(radar)
	var pending := _pending_lines(deme, state, turn_ctx)
	if not pending.is_empty():
		lines.append("PENDING: %s" % " ".join(pending))
	if not targets.is_empty():
		var best_t: EvoTypes.HexCell = targets[0]
		var bh := int(hops_map[best_t.id]) if hops_map.has(best_t.id) else EvoSpatial.settle_hop_distance(deme, best_t.id, state)
		lines.append("FRONTIER: %s (%dh %s R%d)" % [best_t.id, bh, best_t.biome.replace("_", " "), int(best_t.current_resources)])
	if deme.last_outcome != "":
		lines.append("LAST: %s" % deme.last_outcome)
	return "\n".join(lines)
