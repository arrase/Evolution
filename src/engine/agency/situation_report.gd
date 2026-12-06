class_name EvoSituationReport
extends RefCounted

## Stable-to-volatile situation report for `/api/chat` and `/v1/systemone`.

const DIRECTIONS: Dictionary = {
	Vector2i(1, 0): "E", Vector2i(1, -1): "NE", Vector2i(0, -1): "NW",
	Vector2i(-1, 0): "W", Vector2i(-1, 1): "SW", Vector2i(0, 1): "SE"
}

const TRAIT_SHORT_NOTES: Dictionary = {
	"bio-r-strategy": "r-Strategy (fast births, early settle)",
	"bio-k-strategy": "K-Strategy (resilient cities, -20% wall cost)",
	"bio-digestive-spec": "Omnivorous (+harvest)",
	"bio-thermal-tolerance": "Thermal Tolerance (climate & mountain mobility)",
	"bio-encephalization": "Encephalization (+fast innovation, higher upkeep)",
	"bio-social-instinct": "Sociability (+cohesion & ally defense)",
	"cul-fire-processing": "Fire Processing (-upkeep, +harvest)",
	"cul-extraction-tools": "Extraction Tools (+yield, erodes K if non-forage)",
	"cul-communal-conservation": "Communal Conservation (+K regen, -20% wall cost)",
	"cul-interdeme-barter": "Inter-Deme Barter (+25-45% trade yield)",
	"cul-warrior-expansion": "Warrior Tradition (+45% attack power)"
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


static func _ethos_word(val: float, high_w: String, mid_w: String, low_w: String) -> String:
	if val >= 0.45:
		return high_w
	if val <= -0.25:
		return low_w
	return mid_w


static func ethos_summary(deme: EvoTypes.Deme) -> String:
	var m := float(deme.ethos["martial"]) if deme.ethos.has("martial") else 0.0
	var t := float(deme.ethos["mercantile"]) if deme.ethos.has("mercantile") else 0.0
	var c := float(deme.ethos["communal"]) if deme.ethos.has("communal") else 0.0
	return "martial %+.2f (%s), mercantile %+.2f (%s), communal %+.2f (%s)" % [
		m, _ethos_word(m, "fierce", "pragmatic", "peaceful"),
		t, _ethos_word(t, "commercial", "balanced", "insular"),
		c, _ethos_word(c, "solidary", "measured", "ruthless")
	]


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


static func _describe_trait(tid: String, state: EvoTypes.WorldState) -> String:
	if TRAIT_SHORT_NOTES.has(tid):
		return str(TRAIT_SHORT_NOTES[tid])
	var tdef: EvoTypes.TraitDef = state.traits_catalog[tid]
	var tname := EvoI18n.trait_name("en", tdef)
	var tags: Array[String] = []
	if tdef.vector.extraction_efficiency >= 0.14:
		tags.append("+harvest")
	if tdef.vector.ecological_impact >= 0.14:
		tags.append("+K")
	elif tdef.vector.ecological_impact <= -0.10:
		tags.append("-K")
	if tdef.vector.spatial_mobility >= 0.18:
		tags.append("+mobility")
	if tdef.vector.social_cohesion >= 0.16:
		tags.append("+cohesion")
	return "%s (%s)" % [tname, ", ".join(tags) if not tags.is_empty() else "tradition"]


static func _traits_line(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var items: Array[String] = []
	for tid in deme.biological_trait_ids + deme.cultural_trait_ids:
		if state.traits_catalog.has(tid):
			items.append(_describe_trait(tid, state))
	return "Active traits: %s." % ("; ".join(items) if not items.is_empty() else "none")


static func _horizons_line(
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	state: EvoTypes.WorldState,
	contacts: Array[EvoTypes.Deme]
) -> String:
	var items: Array[String] = []
	if deme.defense_tier < 3:
		var next_wall := EvoOutcomeForecast.WALL_NAMES[deme.defense_tier + 1]
		var req_pop := EvoPayoffs.FORTIFY_MIN_POP[deme.defense_tier]
		var req_food := EvoPayoffs.fortify_cost_reserves(deme)
		if EvoPayoffs.can_fortify(deme, cell):
			items.append("fortify %s READY (%d food)" % [next_wall, int(req_food)])
		else:
			items.append("next wall (%s) at %d pop & %d food" % [next_wall, req_pop, int(req_food)])

	var s_pop := EvoPayoffs.settle_min_pop(deme)
	var s_food := EvoPayoffs.settle_min_reserves(deme)
	if deme.population >= s_pop and deme.energy_reserves >= s_food:
		items.append("settle READY (%d pop, %d food)" % [s_pop, int(s_food)])
	else:
		items.append("settle at %d pop & %d food" % [s_pop, int(s_food)])

	for other in contacts:
		var pk := EvoTypes.make_pair_key(deme.id, other.id)
		if state.relations.has(pk):
			var rel: EvoTypes.Relation = state.relations[pk]
			if rel.pact_turns in [1, 2] and EvoPayoffs.min_urban_distance(deme, other, state) == 1:
				items.append("union with %s in %dt" % [other.name, 3 - rel.pact_turns])

	if EvoCatalog.deme_has_cultural_capacity(deme, state.traits_catalog) and EvoMilestonePhase.count_emergent_cultural_traits(deme, state) < EvoActionMenu.MAX_EMERGENT_CULTURAL:
		items.append("innovation %.2f/1.0 (+%.2f/t)" % [deme.innovation_counter, EvoPayoffs.innovation_step(deme, state)])

	if state.glacial_sea_level_cycle:
		var turns_left := 8 - (state.generation % 8)
		var will_fall := (((state.generation + turns_left) / 8) % 2) == 0
		if will_fall:
			items.append("sea FALLS in %dt (bridges open)" % turns_left)
		else:
			var warn := " FLOOD WARNING!" if turns_left <= 3 else ""
			items.append("sea RISES in %dt%s" % [turns_left, warn])

	return "Horizons: %s." % " | ".join(items)


static func _relation_text(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var key := EvoTypes.make_pair_key(deme.id, other.id)
	var parts: Array[String] = ["kin" if other.lineage_id == deme.lineage_id else "foreign"]
	if not state.relations.has(key):
		parts.append("no treaty, neutral")
		return ", ".join(parts)
	var rel: EvoTypes.Relation = state.relations[key]
	if rel.vassal_turns > 0 and rel.vassal_of == other.id:
		parts.append("YOUR OVERLORD (%dt left)" % rel.vassal_turns)
	elif rel.vassal_turns > 0 and rel.vassal_of == deme.id:
		parts.append("YOUR VASSAL (%dt left)" % rel.vassal_turns)
	elif rel.pact_turns > 0:
		parts.append("ALLIED (%dt)" % rel.pact_turns)
	elif rel.feud_turns > 0:
		parts.append("FEUD (%dt left)" % rel.feud_turns)
	elif rel.truce_turns > 0:
		parts.append("truce (%dt left)" % rel.truce_turns)
	else:
		parts.append("no treaty")

	var my_op := rel.get_opinion_from(deme.id)
	var their_op := rel.get_opinion_from(other.id)
	parts.append("opinion you %+.2f (%s) / them %+.2f" % [my_op, EvoRelations.trust_word(my_op), their_op])
	var my_griev := rel.get_grievance(deme.id)
	if my_griev >= 0.08:
		parts.append("your grievance %.2f" % my_griev)
	var my_fav := rel.get_favor(deme.id)
	var their_fav := rel.get_favor(other.id)
	if my_fav >= 0.08:
		parts.append("you owe favor %.2f" % my_fav)
	if their_fav >= 0.08:
		parts.append("they owe favor %.2f" % their_fav)
	if rel.trade_count > 0:
		parts.append("%d trades" % rel.trade_count)
	if deme.casus_belli.has(other.id) and int(deme.casus_belli[other.id]) > 0:
		parts.append("CASUS BELLI (%dt)" % int(deme.casus_belli[other.id]))
	if other.under_siege_turns > 0:
		parts.append("UNDER SIEGE (%dt)" % other.under_siege_turns)
	if rel.last_event != "":
		parts.append("last: %s" % rel.last_event)
	return ", ".join(parts)


static func _perimeter_lines(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	contacts: Array[EvoTypes.Deme]
) -> Array[String]:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var mobility := EvoPayoffs.vector(deme, state).spatial_mobility
	var lines: Array[String] = []

	for other: EvoTypes.Deme in contacts.slice(0, EvoActionMenu.MAX_NEIGHBORS + 2):
		var ocell: EvoTypes.HexCell = state.cells[other.hex_id]
		var dir := _compass_dir(cell, ocell)
		var dist := EvoPayoffs.min_urban_distance(deme, other, state)
		var dist_txt := "adj" if dist <= 1 else "%d-hex" % dist
		var size_tag := "T%s %dh-city" % [other.get_village_roman(), other.urban_hex_ids.size()] if other.urban_hex_ids.size() > 1 else "T%s" % other.get_village_roman()
		lines.append("- %s (%s, %s) %s [%s, %s]: %d pop, %d food, %s, %s; %s; rep %s." % [
			dir, other.hex_id, dist_txt, other.name, culture_name(other, state), size_tag, other.population, int(other.energy_reserves),
			EvoOutcomeForecast.WALL_NAMES[other.defense_tier], str(EvoOutcomeForecast.POSTURE_NAMES[other.defense_posture]),
			_relation_text(deme, other, state), EvoRelations.reputation_word(other.reputation)
		])

	var land_notes: Array[String] = []
	for nid in EvoTypes.urban_perimeter_hex_ids(deme, state):
		var ncell: EvoTypes.HexCell = state.cells[nid]
		if not EvoActionMenu.is_passable_for(ncell, mobility) or not ncell.deme_ids.is_empty():
			continue
		if ncell.ruin_turns > 0:
			land_notes.append("%s %s (scorched ruins %d turns to recover)" % [_compass_dir(cell, ncell), ncell.id, ncell.ruin_turns])
		elif ncell.owner_deme_id != "" and ncell.owner_deme_id != deme.id and state.demes.has(ncell.owner_deme_id):
			land_notes.append("%s %s (%s of %s)" % [_compass_dir(cell, ncell), ncell.id, ncell.land_use, (state.demes[ncell.owner_deme_id] as EvoTypes.Deme).name])
	if not land_notes.is_empty():
		lines.append("- Borders: %s." % "; ".join(land_notes))
	return lines


static func _regional_radar_line(
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	state: EvoTypes.WorldState,
	contacts: Array[EvoTypes.Deme]
) -> String:
	var contact_ids: Dictionary = {deme.id: true}
	for c in contacts:
		contact_ids[c.id] = true
	var radar: Array[Dictionary] = []
	for other: EvoTypes.Deme in state.demes.values():
		if contact_ids.has(other.id) or other.population <= 0 or not state.cells.has(other.hex_id):
			continue
		var ocell: EvoTypes.HexCell = state.cells[other.hex_id]
		var dist := HexMath.hex_distance(cell.q, cell.r, ocell.q, ocell.r)
		if dist > 2 and dist <= 4:
			radar.append({"deme": other, "cell": ocell, "dist": dist})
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
	var parts: Array[String] = []
	for item in radar:
		var other: EvoTypes.Deme = item["deme"]
		var ocell: EvoTypes.HexCell = item["cell"]
		var dist := int(item["dist"])
		parts.append("%s [%s, T%s, %d pop] %s (%s, %d hexes)" % [
			other.name, culture_name(other, state), other.get_village_roman(), other.population,
			_compass_dir(cell, ocell), other.hex_id, dist
		])
	return "Regional radar (3-4 hexes): %s." % "; ".join(parts)


static func _corridor_line_from(deme: EvoTypes.Deme, state: EvoTypes.WorldState, hops_map: Dictionary, targets: Array[EvoTypes.HexCell]) -> String:
	if targets.is_empty():
		return ""
	var parts: Array[String] = []
	for t in targets.slice(0, 3):
		var h := int(hops_map[t.id]) if hops_map.has(t.id) else EvoActionMenu.settle_hop_distance(deme, t.id, state)
		var bridge := ", land bridge" if t.biome == "coastal_shallows" else ""
		parts.append("%s (%d-hop %s%s, R=%d)" % [t.id, h, t.biome.replace("_", " "), bridge, int(t.current_resources)])
	return "Colonization corridors (<=%d hops): %s." % [EvoActionMenu.max_settle_hops(deme, state), "; ".join(parts)]


static func _lineage_line(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var own_n := 0
	var own_pop := 0
	var other_n := 0
	var other_pop := 0
	for d: EvoTypes.Deme in state.demes.values():
		if d.lineage_id == deme.lineage_id:
			own_n += 1
			own_pop += d.population
		else:
			other_n += 1
			other_pop += d.population
	return "Your lineage: %d settlements (%d pop). Rivals: %d settlements (%d pop)." % [own_n, own_pop, other_n, other_pop]


static func _pending_lines(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Array[String]:
	var lines: Array[String] = []
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.proposal_from == "" or rel.proposal_from == deme.id:
			continue
		var partner_id := EvoTypes.pair_partner(str(pk), deme.id)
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


static func build(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var hops_map := EvoActionMenu.settle_corridor_hops(deme, state)
	var targets := EvoActionMenu.settle_targets_with_hops(deme, state, hops_map)
	return build_with_corridors(deme, state, hops_map, targets, EvoActionMenu.sorted_contact_demes(deme, state))


## Stable-to-volatile ordering: Identity/Doctrine/Ethos -> Plan/SocialMemory/Inbox -> Current Turn Vitals/Weather/Neighbors.
static func build_with_corridors(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	hops_map: Dictionary,
	targets: Array[EvoTypes.HexCell],
	contacts: Array[EvoTypes.Deme]
) -> String:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := EvoPayoffs.food_need(deme, cell, state)
	var turns_of_food := deme.energy_reserves / maxf(1.0, need)
	var safe_buffer := need * EvoPayoffs.SPOILAGE_BUFFER_TURNS
	var spoil_warn := ""
	if deme.energy_reserves > safe_buffer:
		var spoil_loss := int(roundf((deme.energy_reserves - safe_buffer) * EvoPayoffs.SPOILAGE_RATE))
		spoil_warn = ", spoilage ~%d/t" % spoil_loss
	var k_sum := 0.0
	var k_max_sum := 0.0
	for hid in deme.urban_hex_ids:
		var uc: EvoTypes.HexCell = state.cells[hid]
		k_sum += uc.carrying_capacity
		k_max_sum += uc.carrying_capacity_max
	var land_pct := int(roundf(k_sum / maxf(1.0, k_max_sum) * 100.0))
	var fields_owned := EvoRuralHinterland.owned_hexes(deme, state).size()
	var fields_quota := EvoRuralHinterland.deme_rural_quota(deme, state)
	var sal_pct := int(roundf(deme.salubrity * 100.0))
	var sal_warn := " (EPIDEMIC RISK!)" if deme.salubrity < 0.48 else ""
	if deme.infection_turns > 0:
		sal_warn = " (INFECTED %dt)" % deme.infection_turns
	var siege_warn := ""
	if deme.under_siege_turns > 0:
		var b_name := (state.demes[deme.besieged_by_id] as EvoTypes.Deme).name if state.demes.has(deme.besieged_by_id) else "enemy"
		siege_warn = " [UNDER SIEGE by %s, %dt left!]" % [b_name, deme.under_siege_turns]

	var loc_desc := (
		"Tier %s %d-hex city %s (%s; %s)" % [deme.get_village_roman(), deme.urban_hex_ids.size(), deme.name, ", ".join(deme.urban_hex_ids), cell.biome.replace("_", " ")]
		if deme.urban_hex_ids.size() > 1
		else "Tier %s settlement %s (hex %s, %s)" % [deme.get_village_roman(), deme.name, cell.id, cell.biome.replace("_", " ")]
	)

	# 1. Stable identity block first
	var lines: Array[String] = [
		"IDENTITY: %s | Culture: %s" % [loc_desc, culture_name(deme, state)],
		"DOCTRINE: %s" % doctrine_of(deme, state),
		"ETHOS: %s." % ethos_summary(deme),
		_traits_line(deme, state)
	]

	# 2. Semi-stable continuity: persistent plan, social memory, incoming diplomatic inbox
	if deme.current_plan != "":
		lines.append("CURRENT PLAN: %s" % deme.current_plan)
	if not deme.social_memory.is_empty():
		lines.append("SOCIAL MEMORY: %s" % " | ".join(deme.social_memory.slice(0, 10)))
	elif not deme.memory.is_empty():
		lines.append("Recent history: %s" % " | ".join(deme.memory.slice(0, 4)))
	if not deme.inbox.is_empty():
		var inbox_parts: Array[String] = []
		for msg in deme.inbox.slice(0, 4):
			inbox_parts.append("%s (T%d): \"%s\"" % [str(msg["from_name"]), int(msg["turn"]), str(msg["text"])])
		lines.append("DIPLOMATIC INBOX: %s" % " | ".join(inbox_parts))

	# 3. Volatile current-turn state: weather, vitals, horizons, neighbors
	var weather_txt := "%s (%dt left, next: %s)" % [
		state.weather_phase.replace("_", " "),
		state.weather_turns_left,
		state.next_weather_phase.replace("_", " ")
	]
	lines.append(
		"TURN %d (%s season, weather: %s): %d pop, food %d (%.1ft need%s), last %s%d food, land K %d%%, %d/%d fields, %s, domestic %s, posture %s, salubrity %d%%%s%s." % [
			state.generation, "wet" if state.season == "wet_warm" else "dry", weather_txt, deme.population,
			int(deme.energy_reserves), turns_of_food, spoil_warn, "+" if deme.last_energy_delta >= 0.0 else "",
			int(roundf(deme.last_energy_delta)), land_pct, fields_owned, fields_quota,
			EvoOutcomeForecast.WALL_NAMES[deme.defense_tier], deme.domestic_action,
			str(EvoOutcomeForecast.POSTURE_NAMES[deme.defense_posture]), sal_pct, sal_warn, siege_warn
		]
	)
	lines.append(_horizons_line(deme, cell, state, contacts))
	lines.append("Reputation: %s (%+.2f). %s" % [EvoRelations.reputation_word(deme.reputation), deme.reputation, _lineage_line(deme, state)])
	lines.append("Neighbors & borders:")

	var perim := _perimeter_lines(deme, state, contacts)
	lines.append_array(perim if not perim.is_empty() else ["- isolated (no passable neighbors)"])
	var radar := _regional_radar_line(deme, cell, state, contacts)
	if radar != "":
		lines.append(radar)
	var corridors := _corridor_line_from(deme, state, hops_map, targets)
	if corridors != "":
		lines.append(corridors)
	var pending := _pending_lines(deme, state)
	if not pending.is_empty():
		lines.append("Pending proposals: %s" % " ".join(pending))
	if deme.last_outcome != "":
		lines.append("Last turn result: %s" % deme.last_outcome)
	return "\n".join(lines)


## Compact briefing for `/api/chat` so user turns stay strictly < 512 tokens for SWA KV-cache hits.
static func build_chat_briefing(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	hops_map: Dictionary,
	targets: Array[EvoTypes.HexCell],
	contacts: Array[EvoTypes.Deme]
) -> String:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := EvoPayoffs.food_need(deme, cell, state)
	var turns_of_food := deme.energy_reserves / maxf(1.0, need)
	var k_sum := 0.0
	var k_max_sum := 0.0
	for hid in deme.urban_hex_ids:
		var uc: EvoTypes.HexCell = state.cells[hid]
		k_sum += uc.carrying_capacity
		k_max_sum += uc.carrying_capacity_max
	var land_pct := int(roundf(k_sum / maxf(1.0, k_max_sum) * 100.0))
	var fields_owned := EvoRuralHinterland.owned_hexes(deme, state).size()
	var fields_quota := EvoRuralHinterland.deme_rural_quota(deme, state)
	var sal_pct := int(roundf(deme.salubrity * 100.0))
	var alert_parts: Array[String] = []
	if deme.infection_turns > 0:
		alert_parts.append("INFECTED %dt" % deme.infection_turns)
	elif deme.salubrity < 0.48:
		alert_parts.append("EPIDEMIC RISK")
	if deme.under_siege_turns > 0:
		var b_name := (state.demes[deme.besieged_by_id] as EvoTypes.Deme).name if state.demes.has(deme.besieged_by_id) else "enemy"
		alert_parts.append("UNDER SIEGE by %s (%dt)" % [b_name, deme.under_siege_turns])
	var alert_txt := " [%s]" % ", ".join(alert_parts) if not alert_parts.is_empty() else ""

	var trait_names: Array[String] = []
	for tid in deme.biological_trait_ids + deme.cultural_trait_ids:
		if state.traits_catalog.has(tid):
			trait_names.append(EvoI18n.trait_name("en", state.traits_catalog[tid] as EvoTypes.TraitDef))

	var m := float(deme.ethos["martial"]) if deme.ethos.has("martial") else 0.0
	var t := float(deme.ethos["mercantile"]) if deme.ethos.has("mercantile") else 0.0
	var c := float(deme.ethos["communal"]) if deme.ethos.has("communal") else 0.0
	var lines: Array[String] = [
		"YOU: %s (T%s, %s %s) | %s" % [deme.name, deme.get_village_roman(), cell.id, cell.biome.replace("_", " "), culture_name(deme, state)],
		"DOCTRINE: %s" % doctrine_of(deme, state),
		"ETHOS: martial %+.2f, mercantile %+.2f, communal %+.2f | Traits: %s" % [m, t, c, ", ".join(trait_names) if not trait_names.is_empty() else "none"]
	]
	if deme.current_plan != "":
		lines.append("PLAN: %s" % deme.current_plan)
	if not deme.social_memory.is_empty():
		lines.append("MEMORY: %s" % "; ".join(deme.social_memory.slice(0, 5)))
	if not deme.inbox.is_empty():
		var inb: Array[String] = []
		for msg in deme.inbox.slice(0, 3):
			inb.append("%s(T%d): \"%s\"" % [str(msg["from_name"]), int(msg["turn"]), str(msg["text"])])
		lines.append("INBOX: %s" % " | ".join(inb))

	var own_n := 0
	var own_p := 0
	var riv_n := 0
	var riv_p := 0
	for d: EvoTypes.Deme in state.demes.values():
		if d.lineage_id == deme.lineage_id:
			own_n += 1
			own_p += d.population
		else:
			riv_n += 1
			riv_p += d.population
	lines.append(
		"T%d %s, weather %s (%dt->%s): %dp, %df (%.1ft need), K%d%%, %d/%df, %s, %s, sal %d%%, rep %+.2f, kin %d/%dp vs rivals %d/%dp%s." % [
			state.generation, "wet" if state.season == "wet_warm" else "dry",
			state.weather_phase.replace("_", " "), state.weather_turns_left, state.next_weather_phase.replace("_", " "),
			deme.population, int(deme.energy_reserves), turns_of_food, land_pct, fields_owned, fields_quota,
			EvoOutcomeForecast.WALL_NAMES[deme.defense_tier], deme.defense_posture, sal_pct, deme.reputation,
			own_n, own_p, riv_n, riv_p, alert_txt
		]
	)

	var ready_parts: Array[String] = []
	if deme.defense_tier < 3 and EvoPayoffs.can_fortify(deme, cell):
		ready_parts.append("fortify %s(%df)" % [EvoOutcomeForecast.WALL_NAMES[deme.defense_tier + 1], int(EvoPayoffs.fortify_cost_reserves(deme))])
	if EvoCatalog.deme_has_cultural_capacity(deme, state.traits_catalog) and EvoMilestonePhase.count_emergent_cultural_traits(deme, state) < EvoActionMenu.MAX_EMERGENT_CULTURAL:
		ready_parts.append("innov %.2f(+%.2f)" % [deme.innovation_counter, EvoPayoffs.innovation_step(deme, state)])
	if state.glacial_sea_level_cycle:
		var turns_left := 8 - (state.generation % 8)
		var will_fall := (((state.generation + turns_left) / 8) % 2) == 0
		ready_parts.append("sea %s %dt" % ["FALLS" if will_fall else "RISES", turns_left])
	if not ready_parts.is_empty():
		lines.append("READY: %s" % " | ".join(ready_parts))

	if contacts.is_empty():
		lines.append("NEIGHBORS: none")
	else:
		lines.append("NEIGHBORS:")
		for other: EvoTypes.Deme in contacts.slice(0, EvoActionMenu.MAX_NEIGHBORS):
			var ocell: EvoTypes.HexCell = state.cells[other.hex_id]
			var dist := EvoPayoffs.min_urban_distance(deme, other, state)
			var rel_s := _compact_relation(deme, other, state)
			lines.append("- %s (%s, %s, %s %dh): %dp %df %s %s; %s; rep %+.2f" % [
				other.id, other.name, culture_name(other, state), _compass_dir(cell, ocell), dist,
				other.population, int(other.energy_reserves), EvoOutcomeForecast.WALL_NAMES[other.defense_tier],
				other.defense_posture, rel_s, other.reputation
			])

	var radar := _regional_radar_line(deme, cell, state, contacts)
	if radar != "":
		lines.append(radar)
	var pending := _pending_lines(deme, state)
	if not pending.is_empty():
		lines.append("PENDING: %s" % " ".join(pending))
	if not targets.is_empty():
		var best_t: EvoTypes.HexCell = targets[0]
		var bh := int(hops_map[best_t.id]) if hops_map.has(best_t.id) else EvoActionMenu.settle_hop_distance(deme, best_t.id, state)
		lines.append("FRONTIER: %s (%dh %s R%d)" % [best_t.id, bh, best_t.biome.replace("_", " "), int(best_t.current_resources)])
	return "\n".join(lines)


static func _compact_relation(deme: EvoTypes.Deme, other: EvoTypes.Deme, state: EvoTypes.WorldState) -> String:
	var key := EvoTypes.make_pair_key(deme.id, other.id)
	var p: Array[String] = ["kin" if other.lineage_id == deme.lineage_id else "foreign"]
	if not state.relations.has(key):
		p.append("neutral")
		return ", ".join(p)
	var rel: EvoTypes.Relation = state.relations[key]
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


## Compact shared world snapshot for batched `/v1/systemone` multi-deme evaluation.
static func build_shared_world_state(state: EvoTypes.WorldState, demes: Array[EvoTypes.Deme]) -> String:
	var lines: Array[String] = [
		"WORLD TURN %d | Season: %s | Weather: %s (%dt left, next: %s)" % [
			state.generation,
			"wet" if state.season == "wet_warm" else "dry",
			state.weather_phase.replace("_", " "),
			state.weather_turns_left,
			state.next_weather_phase.replace("_", " ")
		],
		"SETTLEMENTS:"
	]
	for d in demes:
		if not state.cells.has(d.hex_id) or d.population <= 0:
			continue
		var c: EvoTypes.HexCell = state.cells[d.hex_id]
		var need := EvoPayoffs.food_need(d, c, state)
		var mem_txt := " | ".join(d.social_memory.slice(0, 4)) if not d.social_memory.is_empty() else "none"
		var siege_txt := " [UNDER SIEGE]" if d.under_siege_turns > 0 else ""
		var plan_txt := " Plan: %s." % d.current_plan if d.current_plan != "" else ""
		lines.append(
			"- %s (%s, %s, T%s) [%s | %s]: %d pop, %d food (need %d), %s, %s, sal %d%%, rep %s%s. Doctrine: %s%s Memory: %s." % [
				d.name, d.hex_id, c.biome.replace("_", " "), d.get_village_roman(),
				culture_name(d, state), ethos_summary(d), d.population, int(d.energy_reserves), int(roundf(need)),
				EvoOutcomeForecast.WALL_NAMES[d.defense_tier], str(EvoOutcomeForecast.POSTURE_NAMES[d.defense_posture]),
				int(roundf(d.salubrity * 100.0)), EvoRelations.reputation_word(d.reputation), siege_txt,
				doctrine_of(d, state), plan_txt, mem_txt
			]
		)

	var rel_lines: Array[String] = []
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		var ids := str(pk).split("__")
		if ids.size() != 2 or not state.demes.has(ids[0]) or not state.demes.has(ids[1]):
			continue
		var da: EvoTypes.Deme = state.demes[ids[0]]
		var db: EvoTypes.Deme = state.demes[ids[1]]
		var tags: Array[String] = []
		if rel.pact_turns > 0:
			tags.append("ALLIED %dt" % rel.pact_turns)
		if rel.feud_turns > 0:
			tags.append("FEUD %dt" % rel.feud_turns)
		if rel.vassal_turns > 0 and rel.vassal_of != "":
			var ov_name := da.name if rel.vassal_of == da.id else db.name
			tags.append("VASSAL of %s (%dt)" % [ov_name, rel.vassal_turns])
		if rel.proposal_from != "":
			var p_name := da.name if rel.proposal_from == da.id else db.name
			tags.append("PENDING %s from %s" % [rel.proposal_kind, p_name])
		if tags.is_empty() and absf(rel.trust) < 0.12 and rel.last_event == "":
			continue
		rel_lines.append("- %s <-> %s: %s (op %+.2f/%+.2f%s)" % [
			da.name, db.name, ", ".join(tags) if not tags.is_empty() else "no treaty",
			rel.opinion_a_to_b, rel.opinion_b_to_a,
			"; " + rel.last_event if rel.last_event != "" else ""
		])
	if not rel_lines.is_empty():
		lines.append("RELATIONS:")
		lines.append_array(rel_lines.slice(0, 14))
	return "\n".join(lines)
