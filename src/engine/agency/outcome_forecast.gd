class_name EvoOutcomeForecast
extends RefCounted

## Concise, ethos-legible quantified expected outcome of each menu option.
## Computes payoff numbers ONCE per menu into structured records, then formats
## both verbose Inspector strings and compact LLM prompt lines from them.

const WALL_NAMES: Array[String] = EvoPayoffs.WALL_NAMES
const ROMAN_TIERS: Array[String] = ["", "I", "II", "III", "IV"]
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


static func _signed_food(value: float) -> String:
	var n := int(roundf(value))
	return "+%d" % n if n >= 0 else str(n)


static func union_kind(a: EvoTypes.Deme, b: EvoTypes.Deme) -> String:
	return EvoPayoffs.union_kind(a, b)


static func _prospective_village_tier(deme: EvoTypes.Deme, next_def_tier: int) -> int:
	if deme.population >= 380 or (deme.population >= 280 and (next_def_tier >= 2 or deme.merged_count >= 1 or deme.urban_hex_ids.size() > 1)):
		return 4
	if deme.population >= 240 or (deme.population >= 170 and (next_def_tier >= 1 or deme.merged_count >= 1)):
		return 3
	if deme.population >= 120 or next_def_tier >= 1:
		return 2
	return 1


static func _urban_k_pct(deme: EvoTypes.Deme, state: EvoTypes.WorldState, turn_ctx: Dictionary) -> int:
	if turn_ctx.has("urban_k_pct_by_deme"):
		var k_map: Dictionary = turn_ctx["urban_k_pct_by_deme"]
		if k_map.has(deme.id):
			return int(k_map[deme.id])
	var k_sum := 0.0
	var k_max_sum := 0.0
	for hid in deme.urban_hex_ids:
		var uc: EvoTypes.HexCell = state.cells[hid]
		k_sum += uc.carrying_capacity
		k_max_sum += uc.carrying_capacity_max
	return int(roundf(k_sum / maxf(1.0, k_max_sum) * 100.0))


static func _need_for(deme: EvoTypes.Deme, cell: EvoTypes.HexCell, state: EvoTypes.WorldState, turn_ctx: Dictionary) -> float:
	if turn_ctx.has("need_by_deme"):
		var need_map: Dictionary = turn_ctx["need_by_deme"]
		if need_map.has(deme.id):
			return float(need_map[deme.id])
	return EvoPayoffs.food_need(deme, cell, state)


static func _owned_for(deme: EvoTypes.Deme, state: EvoTypes.WorldState, turn_ctx: Dictionary) -> Array[EvoTypes.HexCell]:
	if turn_ctx.has("owned_by_deme"):
		var owned_map: Dictionary = turn_ctx["owned_by_deme"]
		if owned_map.has(deme.id):
			return owned_map[deme.id]
	return EvoRuralHinterland.owned_hexes(deme, state)


static func _open_rural_for(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	owned: Array[EvoTypes.HexCell],
	turn_ctx: Dictionary
) -> float:
	if turn_ctx.has("open_rural_by_deme"):
		var r_map: Dictionary = turn_ctx["open_rural_by_deme"]
		if r_map.has(deme.id):
			return float(r_map[deme.id])
	return EvoRuralHinterland.rural_yield_for_owned(deme, state, owned, "open_harvest")


static func _base_income_for(deme: EvoTypes.Deme, state: EvoTypes.WorldState, turn_ctx: Dictionary) -> float:
	if turn_ctx.has("base_income_by_deme"):
		var base_map: Dictionary = turn_ctx["base_income_by_deme"]
		if base_map.has(deme.id):
			return float(base_map[deme.id])
	return EvoPayoffs.expected_income(deme, state, "none", turn_ctx)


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


static func describe_postures_with_threats(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	threats: Vector2i,
	turn_ctx: Dictionary = {}
) -> Dictionary:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := _need_for(deme, cell, state, turn_ctx)
	var owned := _owned_for(deme, state, turn_ctx)
	var fields_n := owned.size()
	var pact_mult := EvoPayoffs.pact_multiplier(deme, state, turn_ctx)
	var open_rural := _open_rural_for(deme, state, owned, turn_ctx)
	var criteria: Dictionary = {}
	for p in EvoTypes.DEFENSE_POSTURES:
		var p_mult := float(EvoPayoffs.POSTURE_HARVEST_MULT[p])
		var rural_p := open_rural * p_mult
		var base_inc := (EvoPayoffs.urban_harvest_for_posture(deme, state, "none", p) + rural_p) * pact_mult
		var forage_inc := (EvoPayoffs.urban_harvest_for_posture(deme, state, "forage", p) + rural_p) * pact_mult
		criteria[p] = _describe_posture_formatted(p, base_inc, forage_inc, need, fields_n, threats.x, threats.y)
	return criteria


static func _describe_domestic_with_totals(
	deme: EvoTypes.Deme,
	dom_key: String,
	state: EvoTypes.WorldState,
	need: float,
	base_income: float,
	forage_income: float,
	intensify_income: float,
	k_pct: int
) -> String:
	match dom_key:
		"forage":
			return "Forage sustainably: ~%s food (need %s), heals land K." % [_food(forage_income), _food(need)]
		"intensify":
			var extra := intensify_income - base_income
			return "Overexploit: ~%s food (+%s extra, need %s), permanently erodes 7%% K (now %d%%)." % [
				_food(intensify_income), _food(extra), _food(need), k_pct
			]
		"fortify":
			var tier := deme.defense_tier
			if tier >= 3:
				return "Already at maximum castle defense."
			var cost_res := EvoPayoffs.fortify_cost_reserves(deme)
			var cost_hex := EvoPayoffs.fortify_cost_hex(deme)
			var cur_tier := deme.get_village_tier()
			var next_tier := _prospective_village_tier(deme, tier + 1)
			var promo := ""
			if next_tier > cur_tier:
				var extra_fields := EvoRuralHinterland.get_max_rural_quota(next_tier) - EvoRuralHinterland.get_max_rural_quota(cur_tier)
				promo = "Tier %s +%d %s, " % [ROMAN_TIERS[next_tier], extra_fields, "field" if extra_fields == 1 else "fields"]
			return "Build %s (spend %s food + %s land): %s+%s defense, %s loot shield, upkeep %s/t." % [
				WALL_NAMES[tier + 1],
				_food(cost_res),
				_food(cost_hex),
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


static func describe_domestic_menu(
	deme: EvoTypes.Deme,
	dom_keys: Array[String],
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> Dictionary:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := _need_for(deme, cell, state, turn_ctx)
	var base_income := _base_income_for(deme, state, turn_ctx)
	var forage_income: float
	var intensify_income: float
	if turn_ctx.has("forage_inc_by_deme") and (turn_ctx["forage_inc_by_deme"] as Dictionary).has(deme.id):
		forage_income = float((turn_ctx["forage_inc_by_deme"] as Dictionary)[deme.id])
		intensify_income = float((turn_ctx["intensify_inc_by_deme"] as Dictionary)[deme.id])
	else:
		var owned := _owned_for(deme, state, turn_ctx)
		var rural := _open_rural_for(deme, state, owned, turn_ctx) * float(EvoPayoffs.POSTURE_HARVEST_MULT[deme.defense_posture])
		var pact_mult := EvoPayoffs.pact_multiplier(deme, state, turn_ctx)
		forage_income = (EvoPayoffs.urban_harvest(deme, state, "forage") + rural) * pact_mult
		intensify_income = (EvoPayoffs.urban_harvest(deme, state, "intensify") + rural) * pact_mult
	var k_pct := _urban_k_pct(deme, state, turn_ctx)
	var criteria: Dictionary = {}
	for k in dom_keys:
		criteria[k] = _describe_domestic_with_totals(deme, k, state, need, base_income, forage_income, intensify_income, k_pct)
	return criteria


static func describe_domestic(deme: EvoTypes.Deme, dom_key: String, state: EvoTypes.WorldState) -> String:
	return str(describe_domestic_menu(deme, [dom_key], state)[dom_key])


static func _cached_raid_odds(
	deme: EvoTypes.Deme,
	other: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	raid_cache: Dictionary,
	turn_ctx: Dictionary
) -> Dictionary:
	if not raid_cache.has(other.id):
		raid_cache[other.id] = EvoPayoffs.raid_odds(deme, other, state, false, turn_ctx)
	return raid_cache[other.id]


static func _cb_threat_p_win(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary
) -> float:
	if attacker.casus_belli.has(defender.id):
		return float(EvoPayoffs.raid_odds(attacker, defender, state, false, turn_ctx)["p_win"])
	var troops := int(roundf(float(attacker.population) * EvoPayoffs.RAID_TROOP_SHARE))
	var target_field := EvoPayoffs.closest_defender_field(attacker, defender, state, turn_ctx)
	var dist := EvoSpatial.min_urban_distance(attacker, defender, state)
	var castle_blocks_city := defender.defense_tier >= 3
	var border_only := dist > 2 or castle_blocks_city
	if castle_blocks_city and target_field == null:
		return 0.0
	var cb_mult := 1.0 + EvoPayoffs.CASUS_BELLI_RAID_BONUS
	var attack := (
		float(troops) * EvoPayoffs.attack_multiplier(attacker, state) * cb_mult * EvoPayoffs.hop_efficiency(dist)
		+ EvoPayoffs.flanking_support(attacker, defender, target_field, state, turn_ctx)
	)
	var mobilized := float(EvoPayoffs.POSTURE_RURAL_MOBILIZATION[defender.defense_posture])
	var defense := EvoPayoffs.defense_power(defender, attacker.id, mobilized, true, state, not border_only, 0.0 if border_only else 0.5, turn_ctx)
	return EvoPayoffs.win_probability(attack, defense)


static func _post_breach_conquest_p_win(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	troops: int,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary
) -> float:
	var dist := EvoSpatial.min_urban_distance(attacker, defender, state)
	var attack := (
		float(troops) * EvoPayoffs.attack_multiplier(attacker, state) * EvoPayoffs.hop_efficiency(dist)
		+ EvoPayoffs.flanking_support(attacker, defender, null, state, turn_ctx)
	)
	var cur_wall := EvoPayoffs.WALL_DEFENSE[defender.defense_tier]
	var next_wall := EvoPayoffs.WALL_DEFENSE[maxi(0, defender.defense_tier - 1)]
	var wall_scale := next_wall / cur_wall if cur_wall > 0.0 else 0.0
	var defense := EvoPayoffs.defense_power(
		defender, attacker.id, EvoPayoffs.CONQUEST_MOBILIZATION, true, state, next_wall > 0.0, wall_scale, turn_ctx
	)
	return EvoPayoffs.win_probability(attack, defense)


static func _compute_option_forecast(
	deme: EvoTypes.Deme,
	opt: Dictionary,
	state: EvoTypes.WorldState,
	need: float,
	base_income: float,
	raid_cache: Dictionary,
	hops_map: Dictionary,
	turn_ctx: Dictionary
) -> Dictionary:
	var key := str(opt["key"])
	var action_type := str(opt["type"])
	var target := str(opt["target"])
	var other: EvoTypes.Deme = state.demes[target] if state.demes.has(target) else null

	match action_type:
		"none":
			return {"key": key, "type": "none", "base_income": base_income}
		"settle":
			var hex: EvoTypes.HexCell = state.cells[target]
			var hops := int(hops_map[target]) if hops_map.has(target) else EvoSpatial.settle_hop_distance(deme, target, state)
			var n := EvoPayoffs.settlers(deme)
			return {
				"key": key,
				"type": "settle",
				"target": target,
				"hops": hops,
				"biome": hex.biome.replace("_", " "),
				"resources": hex.current_resources,
				"settlers": n,
				"post_pop": deme.population - n
			}
		"trade":
			var mutual := EvoPayoffs.trade_gain(deme, other, state, turn_ctx)
			var alone := (0.80 if EvoRelationsStore.is_pact_active(state, deme.id, other.id) else 0.65) * mutual
			var dist := EvoSpatial.min_urban_distance(deme, other, state)
			var labor_loss := base_income * 0.05 if dist >= 2 else 0.0
			return {
				"key": key,
				"type": "trade",
				"other_name": other.name,
				"mutual": mutual,
				"alone": alone,
				"labor_loss": labor_loss
			}
		"aid":
			return {
				"key": key,
				"type": "aid",
				"other_name": other.name,
				"amount": EvoPayoffs.aid_amount(deme),
				"starving": other.get_vital_status() == "starving"
			}
		"offer_pact":
			var pk := EvoRelationsStore.make_pair_key(deme.id, other.id)
			var rel: EvoTypes.Relation = state.relations.get(pk, null)
			return {
				"key": key,
				"type": "offer_pact",
				"other_name": other.name,
				"is_feud": rel != null and rel.feud_turns > 0
			}
		"accept_pact", "break_pact":
			return {"key": key, "type": action_type, "other_name": other.name}
		"demand_tribute":
			var odds_t := _cached_raid_odds(deme, other, state, raid_cache, turn_ctx)
			return {
				"key": key,
				"type": "demand_tribute",
				"other_name": other.name,
				"tribute": EvoPayoffs.tribute_amount(other),
				"p_win": float(odds_t["p_win"])
			}
		"pay_tribute":
			var pk := EvoRelationsStore.make_pair_key(deme.id, other.id)
			var amount := (state.relations[pk] as EvoTypes.Relation).proposal_amount
			var threat_p_win := _cb_threat_p_win(other, deme, state, turn_ctx)
			return {
				"key": key,
				"type": "pay_tribute",
				"other_name": other.name,
				"amount": amount,
				"threat_p_win": threat_p_win,
				"projected_after": deme.energy_reserves + base_income - amount - need
			}
		"revolt":
			var pk := EvoRelationsStore.make_pair_key(deme.id, other.id)
			var rel: EvoTypes.Relation = state.relations.get(pk, null)
			var griev := rel.get_grievance(deme.id) if rel != null else 0.0
			var odds_r := EvoPayoffs.revolt_odds(deme, other, state, griev, turn_ctx)
			return {
				"key": key,
				"type": "revolt",
				"other_name": other.name,
				"troops": int(odds_r["troops"]),
				"p_win": float(odds_r["p_win"]),
				"loot": float(odds_r["loot"]),
				"a_loss_win": int(odds_r["attacker_loss_win"]),
				"a_loss_lose": int(odds_r["attacker_loss_lose"]),
				"labor_loss": base_income * 0.10
			}
		"raid":
			var odds := _cached_raid_odds(deme, other, state, raid_cache, turn_ctx)
			return {
				"key": key,
				"type": "raid",
				"other_name": other.name,
				"troops": int(odds["troops"]),
				"p_win": float(odds["p_win"]),
				"loot": float(odds["loot"]),
				"a_loss_win": int(odds["attacker_loss_win"]),
				"a_loss_lose": int(odds["attacker_loss_lose"]),
				"has_cb": deme.casus_belli.has(other.id),
				"border_only": bool(odds["border_only"]),
				"labor_loss": base_income * 0.10
			}
		"betray":
			var odds := EvoPayoffs.raid_odds(deme, other, state, true, turn_ctx)
			return {
				"key": key,
				"type": "betray",
				"other_name": other.name,
				"p_win": float(odds["p_win"]),
				"loot": float(odds["loot"]),
				"a_loss_win": int(odds["attacker_loss_win"])
			}
		"conquer":
			var valid_siege := other.under_siege_turns > 0 and other.besieged_by_id == deme.id
			var is_siege_turn1 := other.defense_tier >= 1 and not valid_siege
			var labor_loss := base_income * 0.10
			if is_siege_turn1:
				var troops := int(roundf(float(deme.population) * EvoPayoffs.CONQUEST_TROOP_SHARE))
				return {
					"key": key,
					"type": "conquer",
					"other_name": other.name,
					"is_siege_turn1": true,
					"is_breach": false,
					"wall_tier": other.defense_tier,
					"troops": troops,
					"siege_a_loss": maxi(1, int(roundf(float(troops) * 0.08))),
					"siege_d_loss": maxi(1, int(roundf(float(other.population) * 0.06))),
					"post_breach_p_win": _post_breach_conquest_p_win(deme, other, troops, state, turn_ctx),
					"labor_loss": labor_loss
				}
			var odds := EvoPayoffs.conquest_odds(deme, other, state, turn_ctx)
			var troops := int(odds["troops"])
			return {
				"key": key,
				"type": "conquer",
				"other_name": other.name,
				"is_siege_turn1": false,
				"is_breach": valid_siege,
				"troops": troops,
				"p_win": float(odds["p_win"]),
				"rations": roundf(minf(deme.energy_reserves * 0.25, float(troops) * 1.2)),
				"loot": roundf(other.energy_reserves * 0.5),
				"a_loss_win": int(odds["attacker_loss_win"]),
				"a_loss_lose": int(odds["attacker_loss_lose"]),
				"labor_loss": labor_loss
			}
		"unite", "accept_union":
			return {
				"key": key,
				"type": action_type,
				"other_name": other.name,
				"total_pop": deme.population + other.population,
				"is_walled_union": EvoPayoffs.union_kind(deme, other) == "walled_union",
				"total_hexes": deme.urban_hex_ids.size() + other.urban_hex_ids.size()
			}
	return {"key": key, "type": action_type}


static func compute_menu_forecasts(
	deme: EvoTypes.Deme,
	menu: Array[Dictionary],
	state: EvoTypes.WorldState,
	hops_map: Dictionary = {},
	raid_cache: Dictionary = {},
	turn_ctx: Dictionary = {}
) -> Array[Dictionary]:
	var cell: EvoTypes.HexCell = state.cells[deme.hex_id]
	var need := _need_for(deme, cell, state, turn_ctx)
	var base_income := _base_income_for(deme, state, turn_ctx)
	var items: Array[Dictionary] = []
	for opt in menu:
		items.append(_compute_option_forecast(deme, opt, state, need, base_income, raid_cache, hops_map, turn_ctx))
	return items


static func _format_verbose_item(item: Dictionary) -> String:
	var action_type := str(item["type"])
	match action_type:
		"none":
			return "Stay home (~%s food): zero foreign commitments or campaign risk." % _food(float(item["base_income"]))
		"settle":
			return "Colonize %d-hop %s (%s, land %s): +1 camp with %d settlers, keep %d pop." % [
				int(item["hops"]), str(item["target"]), str(item["biome"]),
				_food(float(item["resources"])), int(item["settlers"]), int(item["post_pop"])
			]
		"trade":
			var alone := float(item["alone"])
			var mutual := float(item["mutual"])
			var labor_loss := float(item["labor_loss"])
			if labor_loss > 0.0:
				return "Trade with %s: +%s unilateral (+%s mutual) food, -%s harvest labor (net %s/%s), builds opinion & cultural ties." % [
					str(item["other_name"]), _food(alone), _food(mutual), _food(labor_loss),
					_signed_food(alone - labor_loss), _signed_food(mutual - labor_loss)
				]
			return "Trade with %s: +%s unilateral (+%s mutual) food, builds opinion & cultural ties." % [
				str(item["other_name"]), _food(alone), _food(mutual)
			]
		"aid":
			var crisis := " (famine rescue!)" if bool(item["starving"]) else ""
			return "Gift %s food to %s%s: builds gratitude/favor, high opinion, and reputation." % [
				_food(float(item["amount"])), str(item["other_name"]), crisis
			]
		"offer_pact":
			var kind_note := "peace treaty ending feud" if bool(item["is_feud"]) else "formal alliance"
			return "Propose %s to %s: +30%% trade, mutual defense, +%s harvest if accepted." % [
				kind_note, str(item["other_name"]), _pct(EvoPayoffs.PACT_HARVEST_BONUS)
			]
		"accept_pact":
			return "Accept %s's alliance: seals pact now (+30%% trade, mutual defense, +%s harvest)." % [
				str(item["other_name"]), _pct(EvoPayoffs.PACT_HARVEST_BONUS)
			]
		"break_pact":
			return "Peacefully end pact with %s: 2t truce, mild cooling (-0.15 opinion), no betrayal stigma." % str(item["other_name"])
		"demand_tribute":
			return "Extort %s food from %s (raid odds %s): makes 4t tributary vassal if paid, or 2t casus belli (+20%% raid) if refused." % [
				_food(float(item["tribute"])), str(item["other_name"]), _pct(float(item["p_win"]))
			]
		"pay_tribute":
			var projected_after := float(item["projected_after"])
			var famine_warn := " FAMINE RISK (-%s food)!" % _food(-projected_after) if projected_after < 0.0 else ""
			return "Pay %s tribute to %s: become 4t tributary vassal (15%% tithe + protection); refusing gives them casus belli (%s CB raid odds).%s" % [
				_food(float(item["amount"])), str(item["other_name"]), _pct(float(item["threat_p_win"])), famine_warn
			]
		"revolt":
			return "Revolt against overlord %s (%d fighters, %s win odds incl. grievance, -%s harvest): win +%s loot, lose ~%d (loss ~%d); ends vassalage & starts 6t feud." % [
				str(item["other_name"]), int(item["troops"]), _pct(float(item["p_win"])), _food(float(item["labor_loss"])),
				_food(float(item["loot"])), int(item["a_loss_win"]), int(item["a_loss_lose"])
			]
		"raid":
			var cb_note := ", CASUS BELLI +20% power/0 rep cost" if bool(item["has_cb"]) else ""
			var scope := " border crops" if bool(item["border_only"]) else ""
			return "Raid %s%s (%d fighters, %s win odds%s, -%s harvest): plunder ~%s food, lose ~%d (loss ~%d); 4t feud." % [
				str(item["other_name"]), scope, int(item["troops"]), _pct(float(item["p_win"])), cb_note,
				_food(float(item["labor_loss"])), _food(float(item["loot"])), int(item["a_loss_win"]), int(item["a_loss_lose"])
			]
		"betray":
			return "Betray ally %s by ambush (%s win odds): plunder ~%s food, lose ~%d; breaks pact, 8t feud, -0.50 rep!" % [
				str(item["other_name"]), _pct(float(item["p_win"])), _food(float(item["loot"])), int(item["a_loss_win"])
			]
		"conquer":
			if bool(item["is_siege_turn1"]):
				var wtier := int(item["wall_tier"])
				return "Besiege %s's %s (%d warriors, -%s harvest): drops walls to %s, attrition -%d/-%d pop, alerts allies; next-turn breach ~%s odds; 6t feud." % [
					str(item["other_name"]), WALL_NAMES[wtier], int(item["troops"]), _food(float(item["labor_loss"])),
					WALL_NAMES[maxi(0, wtier - 1)], int(item["siege_a_loss"]), int(item["siege_d_loss"]),
					_pct(float(item["post_breach_p_win"]))
				]
			var breach := ", SIEGE BREACH" if bool(item["is_breach"]) else ""
			return "Conquer %s (send %d warriors + %s rations -> garrison, %s win odds%s, -%s harvest): seize hex (garrison takes +%s loot), lose ~%d (loss ~%d); 6t feud." % [
				str(item["other_name"]), int(item["troops"]), _food(float(item["rations"])),
				_pct(float(item["p_win"])), breach, _food(float(item["labor_loss"])),
				_food(float(item["loot"])), int(item["a_loss_win"]), int(item["a_loss_lose"])
			]
		"unite", "accept_union":
			var verb := "Propose union with" if action_type == "unite" else "Accept union with"
			var kind := "%d-hex walled city" % int(item["total_hexes"]) if bool(item["is_walled_union"]) else "single unified city"
			return "%s %s: permanently merge into a %s (%d total pop)." % [
				verb, str(item["other_name"]), kind, int(item["total_pop"])
			]
	return action_type


static func _format_compact_item(item: Dictionary) -> String:
	var key := str(item["key"])
	var t := str(item["type"])
	match t:
		"none":
			return "none"
		"settle":
			return "%s (%dh %s R%s)" % [key, int(item["hops"]), str(item["biome"]), _food(float(item["resources"]))]
		"trade":
			var labor_loss := float(item["labor_loss"])
			if labor_loss > 0.0:
				return "%s (+%s/+%sf,-%sf harv)" % [key, _food(float(item["alone"])), _food(float(item["mutual"])), _food(labor_loss)]
			return "%s (+%s/+%sf)" % [key, _food(float(item["alone"])), _food(float(item["mutual"]))]
		"aid":
			var crisis := " FAMINE" if bool(item["starving"]) else ""
			return "%s (-%sf%s)" % [key, _food(float(item["amount"])), crisis]
		"offer_pact":
			var feud := " end-feud" if bool(item["is_feud"]) else ""
			return "%s%s" % [key, feud]
		"accept_pact", "break_pact", "unite", "accept_union":
			return key
		"demand_tribute":
			return "%s (%sf, %s)" % [key, _food(float(item["tribute"])), _pct(float(item["p_win"]))]
		"pay_tribute":
			return "%s (-%sf, %s CB threat)" % [key, _food(float(item["amount"])), _pct(float(item["threat_p_win"]))]
		"revolt":
			return "%s (%s,+%sf,-%d/-%dp,-%sf harv,6t feud)" % [
				key, _pct(float(item["p_win"])), _food(float(item["loot"])),
				int(item["a_loss_win"]), int(item["a_loss_lose"]), _food(float(item["labor_loss"]))
			]
		"raid":
			var cb := " CB" if bool(item["has_cb"]) else ""
			return "%s (%s,+%sf,-%d/-%dp,-%sf harv%s)" % [
				key, _pct(float(item["p_win"])), _food(float(item["loot"])),
				int(item["a_loss_win"]), int(item["a_loss_lose"]), _food(float(item["labor_loss"])), cb
			]
		"betray":
			return "%s (%s,+%sf,-%dp,-0.5rep)" % [
				key, _pct(float(item["p_win"])), _food(float(item["loot"])), int(item["a_loss_win"])
			]
		"conquer":
			if bool(item["is_siege_turn1"]):
				return "%s (SIEGE -1wall,-%d/-%dp,-%sf harv,next %s)" % [
					key, int(item["siege_a_loss"]), int(item["siege_d_loss"]),
					_food(float(item["labor_loss"])), _pct(float(item["post_breach_p_win"]))
				]
			var phase := "BREACH" if bool(item["is_breach"]) else "ASSAULT"
			return "%s (%s %s,send %dp+%sf,-%sf harv)" % [
				key, _pct(float(item["p_win"])), phase, int(item["troops"]),
				_food(float(item["rations"])), _food(float(item["labor_loss"]))
			]
	return key


static func format_menu_verbose(items: Array[Dictionary]) -> Dictionary:
	var forecasts: Dictionary = {}
	for item in items:
		forecasts[str(item["key"])] = _format_verbose_item(item)
	return forecasts


static func format_menu_compact(items: Array[Dictionary]) -> Array[String]:
	var lines: Array[String] = []
	for item in items:
		lines.append(_format_compact_item(item))
	return lines


static func describe_menu(
	deme: EvoTypes.Deme,
	menu: Array[Dictionary],
	state: EvoTypes.WorldState,
	hops_map: Dictionary = {},
	raid_cache: Dictionary = {},
	turn_ctx: Dictionary = {}
) -> Dictionary:
	return format_menu_verbose(compute_menu_forecasts(deme, menu, state, hops_map, raid_cache, turn_ctx))


static func describe_menu_compact(
	deme: EvoTypes.Deme,
	menu: Array[Dictionary],
	state: EvoTypes.WorldState,
	hops_map: Dictionary = {},
	raid_cache: Dictionary = {},
	turn_ctx: Dictionary = {}
) -> Array[String]:
	return format_menu_compact(compute_menu_forecasts(deme, menu, state, hops_map, raid_cache, turn_ctx))


static func describe(deme: EvoTypes.Deme, opt: Dictionary, state: EvoTypes.WorldState) -> String:
	return str(describe_menu(deme, [opt], state)[str(opt["key"])])
