class_name EvoOutcomeForecast
extends RefCounted

## Concise, ethos-legible quantified expected outcome of each menu option.

const WALL_NAMES: Array[String] = ["no walls", "a palisade", "stone walls", "a castle"]
const POSTURE_NAMES: Dictionary = {
	"open_harvest": "open harvest",
	"patrol_fields": "patrolling fields",
	"mobilized_garrison": "mobilized garrison"
}
const POSTURE_TITLES: Dictionary = {
	"open_harvest": "Open harvest",
	"patrol_fields": "Patrol fields",
	"mobilized_garrison": "Mobilized garrison"
}


static func _pct(p: float) -> String:
	return "%d%%" % int(roundf(p * 100.0))


static func _food(value: float) -> String:
	return str(int(roundf(value)))


static func union_kind(a: EvoTypes.Deme, b: EvoTypes.Deme) -> String:
	return "walled_union" if a.get_village_tier() >= 2 and b.get_village_tier() >= 2 else "absorption"


static func _describe_posture_formatted(
	posture: String,
	base_inc: float,
	forage_inc: float,
	need: float,
	fields_n: int,
	raid_threats: int,
	feud_threats: int
) -> String:
	var h_pct := _pct(float(EvoPayoffs.POSTURE_HARVEST_MULT[posture]))
	var mob := _pct(float(EvoPayoffs.POSTURE_RURAL_MOBILIZATION[posture]))
	var shield := _pct(float(EvoPayoffs.POSTURE_CROP_SHIELD[posture]))
	var feud_note := ", %d feud(s)" % feud_threats if feud_threats > 0 else ""
	return "%s (%s harvest ~%s/%s food, need %s): %s militia, %s crop shield across %d field(s); %d threat(s)%s." % [
		str(POSTURE_TITLES[posture]), h_pct, _food(base_inc), _food(forage_inc), _food(need), mob, shield, fields_n, raid_threats, feud_note
	]


static func describe_posture(deme: EvoTypes.Deme, posture: String, state: EvoTypes.WorldState) -> String:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var threats := EvoActionMenu.raid_threat_counts(deme, state)
	return _describe_posture_formatted(
		posture,
		EvoPayoffs.expected_income_for_posture(deme, state, "none", posture),
		EvoPayoffs.expected_income_for_posture(deme, state, "forage", posture),
		EvoPayoffs.food_need(deme, cell, state),
		EvoRuralHinterland.owned_hexes(deme, state).size(),
		threats.x,
		threats.y
	)


static func describe_postures_with_threats(deme: EvoTypes.Deme, state: EvoTypes.WorldState, threats: Vector2i) -> Dictionary:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := EvoPayoffs.food_need(deme, cell, state)
	var owned := EvoRuralHinterland.owned_hexes(deme, state)
	var fields_n := owned.size()
	var pact_mult := EvoPayoffs.pact_multiplier(deme, state)
	var open_rural := 0.0
	if fields_n > 0:
		var extraction := EvoPayoffs.vector(deme, state).extraction_efficiency
		var cap := float(deme.population) * clampf(0.24 + 0.16 * maxf(0.0, extraction), 0.24, 0.42)
		for ncell in owned:
			var biome_mult := 0.85 if ((ncell.biome in ["arid_steppe", "tundra"]) == (ncell.land_use == "pasture")) else 0.72
			open_rural += minf(ncell.current_resources, cap) * biome_mult
	var criteria: Dictionary = {}
	for p in EvoTypes.DEFENSE_POSTURES:
		var p_mult := float(EvoPayoffs.POSTURE_HARVEST_MULT[p])
		var rural_p := open_rural * p_mult
		var base_inc := (EvoPayoffs.urban_harvest_for_posture(deme, state, "none", p) + rural_p) * pact_mult
		var forage_inc := (EvoPayoffs.urban_harvest_for_posture(deme, state, "forage", p) + rural_p) * pact_mult
		criteria[p] = _describe_posture_formatted(p, base_inc, forage_inc, need, fields_n, threats.x, threats.y)
	return criteria


static func describe_postures(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> Dictionary:
	return describe_postures_with_threats(deme, state, EvoActionMenu.raid_threat_counts(deme, state))


static func _describe_domestic_with_totals(
	deme: EvoTypes.Deme,
	dom_key: String,
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	need: float,
	base_income: float,
	forage_income: float,
	intensify_income: float
) -> String:
	match dom_key:
		"forage":
			var income := forage_income if forage_income >= 0.0 else EvoPayoffs.expected_income(deme, state, "forage")
			return "Forage sustainably: ~%s food (need %s), heals land K." % [_food(income), _food(need)]
		"intensify":
			var income := intensify_income if intensify_income >= 0.0 else EvoPayoffs.expected_income(deme, state, "intensify")
			var extra := income - base_income
			var k_pct := int(roundf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max) * 100.0))
			return "Overexploit: ~%s food (+%s extra, need %s), permanently erodes 7%% K (now %d%%)." % [_food(income), _food(extra), _food(need), k_pct]
		"fortify":
			var tier := deme.defense_tier
			if tier >= 3:
				return "Already at maximum castle defense."
			var cost_res := EvoPayoffs.fortify_cost_reserves(deme)
			var promo := "Tier II +1 field, " if (tier == 0 and deme.get_village_tier() == 1) else ""
			return "Build %s (spend %s food): %s+%s defense, %s loot shield, upkeep %s/t." % [
				WALL_NAMES[tier + 1],
				_food(cost_res),
				promo,
				_pct(EvoPayoffs.WALL_DEFENSE[tier + 1] - EvoPayoffs.WALL_DEFENSE[tier]),
				_pct(EvoPayoffs.WALL_LOOT_SHIELD[tier + 1]),
				_food(EvoPayoffs.WALL_UPKEEP[tier + 1])
			]
		"innovate":
			var step := EvoPayoffs.innovation_step(deme, state)
			return "Innovate (spend %s food): progress %.2f -> %.2f/1.0 toward a permanent tradition." % [
				_food(EvoPayoffs.INNOVATE_COST_RESERVES), deme.innovation_counter, minf(1.0, deme.innovation_counter + step)
			]
	return dom_key


static func describe_domestic_menu(deme: EvoTypes.Deme, dom_keys: Array[String], state: EvoTypes.WorldState) -> Dictionary:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := EvoPayoffs.food_need(deme, cell, state)
	var rural := EvoRuralHinterland.rural_yield_estimate(deme, state)
	var pact_mult := EvoPayoffs.pact_multiplier(deme, state)
	var base_income := (EvoPayoffs.urban_harvest(deme, state, "none") + rural) * pact_mult
	var forage_income := (EvoPayoffs.urban_harvest(deme, state, "forage") + rural) * pact_mult
	var intensify_income := (EvoPayoffs.urban_harvest(deme, state, "intensify") + rural) * pact_mult
	var criteria: Dictionary = {}
	for k in dom_keys:
		criteria[k] = _describe_domestic_with_totals(deme, k, state, cell, need, base_income, forage_income, intensify_income)
	return criteria


static func describe_domestic(deme: EvoTypes.Deme, dom_key: String, state: EvoTypes.WorldState) -> String:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	return _describe_domestic_with_totals(
		deme,
		dom_key,
		state,
		cell,
		EvoPayoffs.food_need(deme, cell, state),
		EvoPayoffs.expected_income(deme, state, "none"),
		EvoPayoffs.expected_income(deme, state, "forage"),
		EvoPayoffs.expected_income(deme, state, "intensify")
	)


static func describe_menu(
	deme: EvoTypes.Deme,
	menu: Array[Dictionary],
	state: EvoTypes.WorldState,
	hops_map: Dictionary,
	raid_cache: Dictionary
) -> Dictionary:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := EvoPayoffs.food_need(deme, cell, state)
	var rural := EvoRuralHinterland.rural_yield_estimate(deme, state)
	var pact_mult := EvoPayoffs.pact_multiplier(deme, state)
	var base_income := (EvoPayoffs.urban_harvest(deme, state, "none") + rural) * pact_mult
	var forage_income := (EvoPayoffs.urban_harvest(deme, state, "forage") + rural) * pact_mult
	var intensify_income := (EvoPayoffs.urban_harvest(deme, state, "intensify") + rural) * pact_mult
	var forecasts: Dictionary = {}
	for opt in menu:
		forecasts[str(opt["key"])] = _describe_with_totals(deme, opt, state, cell, need, base_income, raid_cache, hops_map, forage_income, intensify_income)
	return forecasts


static func describe(deme: EvoTypes.Deme, opt: Dictionary, state: EvoTypes.WorldState) -> String:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	return _describe_with_totals(
		deme,
		opt,
		state,
		cell,
		EvoPayoffs.food_need(deme, cell, state),
		EvoPayoffs.expected_income(deme, state, "none"),
		{},
		{},
		-1.0,
		-1.0
	)


static func _cached_raid_odds(
	deme: EvoTypes.Deme,
	other: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	raid_cache: Dictionary
) -> Dictionary:
	if not raid_cache.has(other.id):
		raid_cache[other.id] = EvoPayoffs.raid_odds(deme, other, state, false)
	return raid_cache[other.id]


static func _describe_with_totals(
	deme: EvoTypes.Deme,
	opt: Dictionary,
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	need: float,
	base_income: float,
	raid_cache: Dictionary,
	hops_map: Dictionary,
	forage_income: float,
	intensify_income: float
) -> String:
	var action_type := str(opt["type"])
	var target := str(opt["target"])
	var other: EvoTypes.Deme = state.demes[target] if state.demes.has(target) else null
	match action_type:
		"none":
			return "Stay home (~%s food): zero foreign commitments or campaign risk." % _food(base_income)
		"forage", "intensify", "fortify", "innovate":
			return _describe_domestic_with_totals(deme, action_type, state, cell, need, base_income, forage_income, intensify_income)
		"settle":
			var hex: EvoTypes.HexCell = state.cells[target]
			var hops := int(hops_map[target]) if hops_map.has(target) else EvoActionMenu.settle_hop_distance(deme, target, state)
			var n := EvoPayoffs.settlers(deme)
			var post_pop := deme.population - n
			return "Colonize %d-hop %s (%s, land %s): +1 camp with %d settlers, keep %d pop." % [
				hops, target, hex.biome.replace("_", " "), _food(hex.current_resources), n, post_pop
			]
		"trade":
			var gain := EvoPayoffs.trade_gain(deme, other, state)
			var alone := EvoPayoffs.unreciprocated_trade_gain(deme, other, state)
			return "Trade with %s: +%s unilateral (+%s mutual) food, builds opinion & cultural ties." % [
				other.name, _food(alone), _food(gain)
			]
		"aid":
			var amt := EvoPayoffs.aid_amount(deme)
			var crisis := " (famine rescue!)" if other.get_vital_status() == "starving" else ""
			return "Gift %s food to %s%s: builds gratitude/favor, high opinion, and reputation." % [_food(amt), other.name, crisis]
		"offer_pact":
			var pk := EvoTypes.make_pair_key(deme.id, other.id)
			var rel: EvoTypes.Relation = state.relations[pk] if state.relations.has(pk) else null
			var kind_note := "peace treaty ending feud" if (rel != null and rel.feud_turns > 0) else "formal alliance"
			return "Propose %s to %s: +30%% trade, mutual defense, +%s harvest if accepted." % [
				kind_note, other.name, _pct(EvoPayoffs.PACT_HARVEST_BONUS)
			]
		"accept_pact":
			return "Accept %s's alliance: seals pact now (+30%% trade, mutual defense, +%s harvest)." % [
				other.name, _pct(EvoPayoffs.PACT_HARVEST_BONUS)
			]
		"break_pact":
			return "Peacefully end pact with %s: 2t truce, mild cooling (-0.15 opinion), no betrayal stigma." % other.name
		"demand_tribute":
			var odds_t := _cached_raid_odds(deme, other, state, raid_cache)
			var trib := EvoPayoffs.tribute_amount(other)
			return "Extort %s food from %s (raid odds %s): makes 4t tributary vassal if paid, or 2t casus belli (+20%% raid) if refused." % [
				_food(trib), other.name, _pct(float(odds_t["p_win"]))
			]
		"pay_tribute":
			var key := EvoTypes.make_pair_key(deme.id, other.id)
			var amount := (state.relations[key] as EvoTypes.Relation).proposal_amount
			var threat := EvoPayoffs.raid_odds(other, deme, state, false)
			var projected_after := deme.energy_reserves + base_income - amount - need
			var famine_warn := " FAMINE RISK (-%s food)!" % _food(-projected_after) if projected_after < 0.0 else ""
			return "Pay %s tribute to %s: become 4t tributary vassal (15%% tithe + protection); refusing gives them casus belli (%s raid odds).%s" % [
				_food(amount), other.name, _pct(float(threat["p_win"])), famine_warn
			]
		"revolt":
			var odds_r := _cached_raid_odds(deme, other, state, raid_cache)
			return "Revolt against overlord %s (%d fighters, ~%s odds + grievance bonus): break vassalage & tithe by force." % [
				other.name, int(odds_r["troops"]), _pct(float(odds_r["p_win"]))
			]
		"raid":
			var odds := _cached_raid_odds(deme, other, state, raid_cache)
			var loot := float(odds["loot"])
			var cb_note := ", CASUS BELLI +20% power/0 rep cost" if deme.casus_belli.has(other.id) else ""
			var scope := " border crops" if bool(odds["border_only"]) else ""
			return "Raid %s%s (%d fighters, %s win odds%s): plunder ~%s food, lose ~%d (loss ~%d); 4t feud." % [
				other.name, scope, int(odds["troops"]), _pct(float(odds["p_win"])), cb_note, _food(loot),
				int(odds["attacker_loss_win"]), int(odds["attacker_loss_lose"])
			]
		"betray":
			var odds := EvoPayoffs.raid_odds(deme, other, state, true)
			var loot := float(odds["loot"])
			return "Betray ally %s by ambush (%s win odds): plunder ~%s food, lose ~%d; breaks pact, 8t feud, -0.50 rep!" % [
				other.name, _pct(float(odds["p_win"])), _food(loot), int(odds["attacker_loss_win"])
			]
		"conquer":
			var odds := EvoPayoffs.conquest_odds(deme, other, state)
			var troops := int(odds["troops"])
			var loot := roundf(other.energy_reserves * 0.5)
			if other.defense_tier >= 1 and other.under_siege_turns == 0:
				return "Besiege %s's %s (%d warriors, %s odds): 1st turn weakens walls & alerts allies; follow-up breaches hex." % [
					other.name, WALL_NAMES[other.defense_tier], troops, _pct(float(odds["p_win"]))
				]
			var breach := ", SIEGE BREACH" if other.under_siege_turns > 0 else ""
			return "Conquer %s (%d warriors, %s win odds%s): seize hex + ~%s loot, lose ~%d (loss ~%d); 6t feud." % [
				other.name, troops, _pct(float(odds["p_win"])), breach, _food(loot),
				int(odds["attacker_loss_win"]), int(odds["attacker_loss_lose"])
			]
		"unite", "accept_union":
			var verb := "Propose union with" if action_type == "unite" else "Accept union with"
			var total_pop := deme.population + other.population
			var kind := "%d-hex walled city" % (deme.urban_hex_ids.size() + other.urban_hex_ids.size()) if union_kind(deme, other) == "walled_union" else "single unified city"
			return "%s %s: permanently merge into a %s (%d total pop)." % [verb, other.name, kind, total_pop]
	return action_type


## Ultra-compact tactical lines for `/api/chat` user turns (< 512 token KV-cache budget).
static func describe_menu_compact(
	deme: EvoTypes.Deme,
	menu: Array[Dictionary],
	state: EvoTypes.WorldState,
	hops_map: Dictionary,
	raid_cache: Dictionary
) -> Array[String]:
	var lines: Array[String] = []
	for opt in menu:
		var key := str(opt["key"])
		var t := str(opt["type"])
		var tgt := str(opt["target"])
		var other: EvoTypes.Deme = state.demes[tgt] if state.demes.has(tgt) else null
		match t:
			"none":
				lines.append("none")
			"settle":
				var hex: EvoTypes.HexCell = state.cells[tgt]
				var hops := int(hops_map[tgt]) if hops_map.has(tgt) else EvoActionMenu.settle_hop_distance(deme, tgt, state)
				lines.append("%s (%dh %s R%s)" % [key, hops, hex.biome.replace("_", " "), _food(hex.current_resources)])
			"trade":
				lines.append("%s (+%s/+%sf)" % [key, _food(EvoPayoffs.unreciprocated_trade_gain(deme, other, state)), _food(EvoPayoffs.trade_gain(deme, other, state))])
			"aid":
				var crisis := " FAMINE" if other.get_vital_status() == "starving" else ""
				lines.append("%s (-%sf%s)" % [key, _food(EvoPayoffs.aid_amount(deme)), crisis])
			"offer_pact":
				var pk := EvoTypes.make_pair_key(deme.id, other.id)
				var feud := " end-feud" if (state.relations.has(pk) and (state.relations[pk] as EvoTypes.Relation).feud_turns > 0) else ""
				lines.append("%s%s" % [key, feud])
			"accept_pact", "break_pact", "unite", "accept_union":
				lines.append(key)
			"demand_tribute":
				var odds_t := _cached_raid_odds(deme, other, state, raid_cache)
				lines.append("%s (%sf, %s)" % [key, _food(EvoPayoffs.tribute_amount(other)), _pct(float(odds_t["p_win"]))])
			"pay_tribute":
				var pk := EvoTypes.make_pair_key(deme.id, other.id)
				var amt := (state.relations[pk] as EvoTypes.Relation).proposal_amount
				var threat := EvoPayoffs.raid_odds(other, deme, state, false)
				lines.append("%s (-%sf, %s threat)" % [key, _food(amt), _pct(float(threat["p_win"]))])
			"revolt":
				var odds_r := _cached_raid_odds(deme, other, state, raid_cache)
				lines.append("%s (%s+griev)" % [key, _pct(float(odds_r["p_win"]))])
			"raid":
				var odds := _cached_raid_odds(deme, other, state, raid_cache)
				var cb := " CB" if deme.casus_belli.has(other.id) else ""
				lines.append("%s (%s,+%sf,-%d/-%dp%s)" % [key, _pct(float(odds["p_win"])), _food(float(odds["loot"])), int(odds["attacker_loss_win"]), int(odds["attacker_loss_lose"]), cb])
			"betray":
				var odds := EvoPayoffs.raid_odds(deme, other, state, true)
				lines.append("%s (%s,+%sf,-%dp,-0.5rep)" % [key, _pct(float(odds["p_win"])), _food(float(odds["loot"])), int(odds["attacker_loss_win"])])
			"conquer":
				var odds := EvoPayoffs.conquest_odds(deme, other, state)
				var phase := "SIEGE" if (other.defense_tier >= 1 and other.under_siege_turns == 0) else "BREACH"
				lines.append("%s (%s %s)" % [key, _pct(float(odds["p_win"])), phase])
			_:
				lines.append(key)
	return lines
