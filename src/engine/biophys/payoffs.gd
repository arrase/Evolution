class_name EvoPayoffs
extends RefCounted

## Pure economic and military formulas. The outcome forecasts shown to the decision
## model and the turn resolution both call these functions, so what a settlement is
## told it will get is exactly what the engine computes.

const WALL_NAMES: Array[String] = ["no walls", "a palisade", "stone walls", "a castle"]
const WALL_DEFENSE: Array[float] = [0.0, 0.35, 0.75, 1.25]
const WALL_LOOT_SHIELD: Array[float] = [0.0, 0.25, 0.5, 0.75]
const WALL_UPKEEP: Array[float] = [0.0, 1.5, 3.0, 5.0]
const FORTIFY_COST_RESERVES: Array[float] = [20.0, 40.0, 65.0]
const FORTIFY_COST_HEX: Array[float] = [12.0, 22.0, 32.0]
const FORTIFY_MIN_POP: Array[int] = [35, 65, 100]

const POSTURE_HARVEST_MULT: Dictionary = EvoTypes.POSTURE_HARVEST_MULT
const POSTURE_RURAL_MOBILIZATION: Dictionary = {
	"open_harvest": 0.22,
	"patrol_fields": 0.42,
	"mobilized_garrison": 0.65
}
const POSTURE_CROP_SHIELD: Dictionary = {
	"open_harvest": 0.0,
	"patrol_fields": 0.50,
	"mobilized_garrison": 0.80
}
const URBAN_FORAGE_MULT: Array[float] = [1.0, 1.0, 0.90, 0.65, 0.40]

const COMBAT_EXPONENT := 1.60
const RAID_TROOP_SHARE := 0.50
const CONQUEST_TROOP_SHARE := 0.55
const CONQUEST_MOBILIZATION := 0.58
const SURPRISE_MOBILIZATION := 0.20
const CASUS_BELLI_RAID_BONUS := 0.20
const REVOLT_MORALE_BONUS := 0.15
const VASSAL_TITHE_RATE := 0.15
const VASSAL_TURNS := 4
const PACT_MIN_TRUST := 0.0
const UNION_MIN_TRUST := 0.35
const UNILATERAL_TRADE_MIN_TRUST := -0.15

const FORAGE_BONUS := 0.05
const INTENSIFY_BONUS := 0.45
const INTENSIFY_K_LOSS := 0.07
const PACT_HARVEST_BONUS := 0.04
const TRADE_SHARE := 0.28
const BIRTH_COST := 2.0
const MIN_VIABLE_POP := 10
const INNOVATE_COST_RESERVES := 16.0
const MAX_EMERGENT_CULTURAL := 3
const SPOILAGE_BUFFER_TURNS := 1.6
const SPOILAGE_RATE := 0.12

const FOOD_ADEQUACY_SCARCE := 0.75
const FOOD_ADEQUACY_SUFFICIENT := 0.98

const FEUD_AFTER_RAID := 4
const FEUD_AFTER_WAR := 6
const FEUD_AFTER_BETRAYAL := 8
const FEUD_AFTER_REFUSED_TRIBUTE := 2
const TRUCE_AFTER_TRIBUTE := 3


static func vector(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> EvoTypes.BiophysicalVector:
	return EvoCatalog.get_deme_vector(deme, state)


static func invalidate_vector_caches(state: EvoTypes.WorldState) -> void:
	state.bump_traits_catalog_version()


static func union_kind(a: EvoTypes.Deme, b: EvoTypes.Deme) -> String:
	return "walled_union" if (a.get_village_tier() >= 2 and b.get_village_tier() >= 2 and a.defense_tier >= 1 and b.defense_tier >= 1) else "absorption"


static func count_emergent_cultural_traits(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	var count := 0
	for tid in deme.cultural_trait_ids:
		if state.traits_catalog.has(tid) and (state.traits_catalog[tid] as EvoTypes.TraitDef).origin == "emergent":
			count += 1
	return count


## Precomputes O(D + R) per-turn caches so hot payoff queries avoid O(D^2)/O(D^3) relation scans
## and harvest trade resolution uses exact pre-harvest expected income volumes.
static func build_turn_context(state: EvoTypes.WorldState) -> Dictionary:
	var pact_count_by_deme: Dictionary = {}
	var allies_by_deme: Dictionary = {}
	var owned_by_deme: Dictionary = {}

	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		var a_id := rel.id_a
		var b_id := rel.id_b
		if a_id == "" or b_id == "" or not state.demes.has(a_id) or not state.demes.has(b_id):
			continue
		if rel.pact_turns > 0:
			pact_count_by_deme[a_id] = int(pact_count_by_deme.get(a_id, 0)) + 1
			pact_count_by_deme[b_id] = int(pact_count_by_deme.get(b_id, 0)) + 1
		var share := _relation_ally_share(rel)
		if share > 0.0:
			if not allies_by_deme.has(a_id):
				allies_by_deme[a_id] = []
			if not allies_by_deme.has(b_id):
				allies_by_deme[b_id] = []
			(allies_by_deme[a_id] as Array).append({"id": b_id, "share": share})
			(allies_by_deme[b_id] as Array).append({"id": a_id, "share": share})

	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		owned_by_deme[did] = EvoRuralHinterland.owned_hexes(deme, state)

	var ctx := {
		"pact_count_by_deme": pact_count_by_deme,
		"allies_by_deme": allies_by_deme,
		"owned_by_deme": owned_by_deme,
		"base_income_by_deme": {}
	}
	var base_income_by_deme: Dictionary = ctx["base_income_by_deme"]
	for did in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[did]
		base_income_by_deme[did] = expected_income(deme, state, "none", ctx)
	return ctx


static func _owned_for(deme: EvoTypes.Deme, state: EvoTypes.WorldState, turn_ctx: Dictionary) -> Array[EvoTypes.HexCell]:
	if not turn_ctx.is_empty() and turn_ctx.has("owned_by_deme"):
		var owned_map: Dictionary = turn_ctx["owned_by_deme"]
		if owned_map.has(deme.id):
			return owned_map[deme.id]
	return EvoRuralHinterland.owned_hexes(deme, state)


static func _same_trait_set(ids_a: Array[String], ids_b: Array[String]) -> bool:
	if ids_a.size() != ids_b.size():
		return false
	for tid in ids_a:
		if not ids_b.has(tid):
			return false
	return true


# --- Economy -----------------------------------------------------------------

static func food_need(deme: EvoTypes.Deme, cell: EvoTypes.HexCell, state: EvoTypes.WorldState) -> float:
	var v := vector(deme, state)
	var climate_stress := 0.20 * absf(cell.temperature) * maxf(0.0, 1.0 - maxf(0.0, v.spatial_mobility))
	if state.weather_phase == "drought" and cell.humidity < 0.45:
		climate_stress += 0.12
	var weather_mult := 1.18 if state.weather_phase == "frost" else 1.0
	return float(deme.population) * 0.42 * (1.0 + 0.55 * v.metabolic_cost + climate_stress) * weather_mult + WALL_UPKEEP[deme.defense_tier]


static func external_labor_multiplier(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> float:
	var ext_type := str(deme.chosen_action["type"])
	if ext_type in ["raid", "conquer", "revolt"]:
		return 0.90
	if ext_type == "trade":
		var tid := str(deme.chosen_action["target"])
		if state.demes.has(tid) and min_urban_distance(deme, state.demes[tid], state) >= 2:
			return 0.95
	return 1.0


static func home_demand_for_posture(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	action_type: String,
	posture: String
) -> float:
	var v := vector(deme, state)
	var bonus := FORAGE_BONUS if action_type == "forage" else (INTENSIFY_BONUS if action_type == "intensify" else 0.0)
	var mult := URBAN_FORAGE_MULT[deme.get_village_tier()] * float(POSTURE_HARVEST_MULT[posture])
	return float(deme.population) * 0.5 * (1.0 + 0.4 * v.extraction_efficiency) * (1.0 + bonus) * mult


static func urban_harvest_for_posture(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	action_type: String,
	posture: String
) -> float:
	var available := 0.0
	for hid in deme.urban_hex_ids:
		available += (state.cells[hid] as EvoTypes.HexCell).current_resources
	return minf(available, home_demand_for_posture(deme, state, action_type, posture))


static func urban_harvest(deme: EvoTypes.Deme, state: EvoTypes.WorldState, action_type: String) -> float:
	return urban_harvest_for_posture(deme, state, action_type, deme.defense_posture)


static func expected_income_for_posture(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	action_type: String,
	posture: String,
	turn_ctx: Dictionary = {}
) -> float:
	var urban := urban_harvest_for_posture(deme, state, action_type, posture)
	var owned := _owned_for(deme, state, turn_ctx)
	var rural := EvoRuralHinterland.rural_yield_for_owned(deme, state, owned, posture)
	return (urban + rural) * pact_multiplier(deme, state, turn_ctx)


static func expected_income(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	action_type: String,
	turn_ctx: Dictionary = {}
) -> float:
	return expected_income_for_posture(deme, state, action_type, deme.defense_posture, turn_ctx)


static func pact_multiplier(deme: EvoTypes.Deme, state: EvoTypes.WorldState, turn_ctx: Dictionary = {}) -> float:
	var pacts := 0
	if not turn_ctx.is_empty() and turn_ctx.has("pact_count_by_deme"):
		pacts = int((turn_ctx["pact_count_by_deme"] as Dictionary).get(deme.id, 0))
	else:
		for pk in state.relations.keys():
			if (state.relations[pk] as EvoTypes.Relation).pact_turns > 0 and EvoRelationsStore.pair_partner(str(pk), deme.id) != "":
				pacts += 1
	return 1.0 + PACT_HARVEST_BONUS * float(mini(pacts, 3))


static func hop_efficiency(dist: int) -> float:
	return 1.0 if dist <= 1 else (0.88 if dist == 2 else 0.78)


static func passive_trade_tariff(gain: float) -> float:
	return roundf(gain * 0.25)


static func trust_trade_multiplier(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> float:
	var key := EvoRelationsStore.make_pair_key(a.id, b.id)
	var trust := (state.relations[key] as EvoTypes.Relation).trust if state.relations.has(key) else 0.0
	var trust_term := clampf(0.85 + 0.45 * trust, 0.40, 1.30)
	var rep_term := clampf(1.0 + 0.20 * minf(a.reputation, b.reputation), 0.70, 1.15)
	return clampf(trust_term * rep_term, 0.40, 1.30)


static func trade_gain(
	a: EvoTypes.Deme,
	b: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> float:
	var ca: EvoTypes.HexCell = state.cells[a.hex_id]
	var cb: EvoTypes.HexCell = state.cells[b.hex_id]
	var same_kin_biome := a.lineage_id == b.lineage_id and ca.biome == cb.biome
	var base_comp := 0.35 if same_kin_biome else 1.0
	var complementarity := (
		base_comp
		+ (0.35 if ca.biome != cb.biome else 0.0)
		+ (0.20 if not _same_trait_set(a.cultural_trait_ids, b.cultural_trait_ids) else 0.0)
		+ (0.20 if absf(a.energy_reserves - b.energy_reserves) >= 45.0 else 0.0)
	)
	var a_barter := a.cultural_trait_ids.has("cul-interdeme-barter")
	var b_barter := b.cultural_trait_ids.has("cul-interdeme-barter")
	var barter_mult := 1.45 if (a_barter and b_barter) else (1.25 if (a_barter or b_barter) else 1.0)
	var pact_trade_mult := 1.30 if EvoRelationsStore.is_pact_active(state, a.id, b.id) else 1.0
	var dist_mult := hop_efficiency(min_urban_distance(a, b, state))
	var ethos_mult := 1.0 + 0.12 * float(a.ethos["mercantile"])
	var trust_mult := trust_trade_multiplier(a, b, state)
	var inc_a: float
	var inc_b: float
	if not turn_ctx.is_empty() and turn_ctx.has("base_income_by_deme"):
		var base_map: Dictionary = turn_ctx["base_income_by_deme"]
		inc_a = float(base_map[a.id]) if base_map.has(a.id) else expected_income(a, state, "none", turn_ctx)
		inc_b = float(base_map[b.id]) if base_map.has(b.id) else expected_income(b, state, "none", turn_ctx)
	else:
		inc_a = expected_income(a, state, "none", turn_ctx)
		inc_b = expected_income(b, state, "none", turn_ctx)
	var volume := minf(inc_a, inc_b)
	return TRADE_SHARE * volume * complementarity * barter_mult * pact_trade_mult * dist_mult * ethos_mult * trust_mult


static func unreciprocated_trade_gain(
	a: EvoTypes.Deme,
	b: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> float:
	return (0.80 if EvoRelationsStore.is_pact_active(state, a.id, b.id) else 0.65) * trade_gain(a, b, state, turn_ctx)


static func aid_amount(deme: EvoTypes.Deme) -> float:
	return roundf(clampf(deme.energy_reserves * 0.2, 5.0, 20.0))


static func tribute_amount(target: EvoTypes.Deme) -> float:
	return roundf(clampf(target.energy_reserves * 0.25, 8.0, 40.0))


static func storage_cap(deme: EvoTypes.Deme) -> float:
	return 80.0 * float(maxi(1, deme.urban_hex_ids.size())) + float(deme.population)


static func effective_carrying_capacity(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> float:
	var total := 0.0
	for hid in deme.urban_hex_ids:
		total += (state.cells[hid] as EvoTypes.HexCell).carrying_capacity
	for rcell in _owned_for(deme, state, turn_ctx):
		total += 0.55 * rcell.carrying_capacity
	return total


static func growth_rate(deme: EvoTypes.Deme, state: EvoTypes.WorldState, turn_ctx: Dictionary = {}) -> float:
	var d := clampf(float(deme.population) / maxf(40.0, effective_carrying_capacity(deme, state, turn_ctx)), 0.0, 1.4)
	var base: float
	if deme.biological_trait_ids.has("bio-r-strategy"):
		base = 0.16 * maxf(0.15, 1.0 - 0.55 * d)
	elif deme.biological_trait_ids.has("bio-k-strategy"):
		base = 0.095 * maxf(0.35, 1.0 - 0.20 * d)
	else:
		base = 0.115 * maxf(0.25, 1.0 - 0.35 * d)
	return base * (0.35 + 0.65 * deme.salubrity)


static func settle_min_pop(deme: EvoTypes.Deme) -> int:
	if deme.biological_trait_ids.has("bio-r-strategy"):
		return 65
	if deme.biological_trait_ids.has("bio-k-strategy"):
		return 145
	return 105


static func settle_min_reserves(deme: EvoTypes.Deme) -> float:
	if deme.biological_trait_ids.has("bio-r-strategy"):
		return 32.0
	if deme.biological_trait_ids.has("bio-k-strategy"):
		return 75.0
	return 55.0


static func settlers(deme: EvoTypes.Deme) -> int:
	if deme.biological_trait_ids.has("bio-r-strategy"):
		return clampi(int(roundf(float(deme.population) * 0.34)), 22, maxi(22, deme.population - 35))
	if deme.biological_trait_ids.has("bio-k-strategy"):
		return clampi(int(roundf(float(deme.population) * 0.24)), 30, maxi(30, deme.population - 50))
	return clampi(int(roundf(float(deme.population) * 0.30)), 24, maxi(24, deme.population - 45))


static func _fortify_discount(deme: EvoTypes.Deme) -> float:
	var base := 0.80 if (deme.biological_trait_ids.has("bio-k-strategy") or deme.cultural_trait_ids.has("cul-communal-conservation")) else 1.0
	var communal_shift := clampf(1.0 - 0.10 * float(deme.ethos["communal"]), 0.90, 1.10)
	return base * communal_shift


static func fortify_cost_reserves(deme: EvoTypes.Deme) -> float:
	return roundf(FORTIFY_COST_RESERVES[deme.defense_tier] * _fortify_discount(deme))


static func fortify_cost_hex(deme: EvoTypes.Deme) -> float:
	return roundf(FORTIFY_COST_HEX[deme.defense_tier] * _fortify_discount(deme))


static func can_fortify(deme: EvoTypes.Deme, cell: EvoTypes.HexCell) -> bool:
	var tier := deme.defense_tier
	return (
		tier < 3
		and deme.population >= FORTIFY_MIN_POP[tier]
		and deme.energy_reserves >= fortify_cost_reserves(deme)
		and cell.current_resources >= fortify_cost_hex(deme)
	)


static func can_innovate(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> bool:
	return (
		deme.innovation_counter < 1.0
		and EvoCatalog.deme_has_cultural_capacity(deme, state.traits_catalog)
		and count_emergent_cultural_traits(deme, state) < MAX_EMERGENT_CULTURAL
		and deme.energy_reserves >= INNOVATE_COST_RESERVES
	)


static func innovation_step(deme: EvoTypes.Deme, _state: EvoTypes.WorldState) -> float:
	if deme.biological_trait_ids.has("bio-encephalization"):
		return minf(0.55, 0.37 + 0.04 * float(deme.cultural_trait_ids.size()))
	var martial_drag := -0.05 if deme.cultural_trait_ids.has("cul-warrior-expansion") else 0.0
	return clampf(0.15 + martial_drag + 0.03 * float(deme.cultural_trait_ids.size()), 0.12, 0.30)


# --- Spatial & Combat --------------------------------------------------------

static func min_urban_distance(a: EvoTypes.Deme, b: EvoTypes.Deme, state: EvoTypes.WorldState) -> int:
	return EvoSpatial.min_urban_distance(a, b, state)


static func closest_defender_field(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> EvoTypes.HexCell:
	var best_field: EvoTypes.HexCell = null
	var best_dist := 999
	for field in _owned_for(defender, state, turn_ctx):
		for ha in attacker.urban_hex_ids:
			var ca: EvoTypes.HexCell = state.cells[ha]
			var dist := HexMath.hex_distance(field.q, field.r, ca.q, ca.r)
			if dist < best_dist or (dist == best_dist and best_field != null and field.current_resources > best_field.current_resources):
				best_dist = dist
				best_field = field
	return best_field


static func field_plunder_amount(field: EvoTypes.HexCell, defender: EvoTypes.Deme, surprise: bool) -> float:
	if field == null:
		return 0.0
	var shield := 0.0 if surprise else float(POSTURE_CROP_SHIELD[defender.defense_posture])
	return roundf(minf(field.current_resources * 0.32, 26.0) * (1.0 - shield))


static func attack_multiplier(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> float:
	var v := vector(deme, state)
	var martial := 0.45 if deme.cultural_trait_ids.has("cul-warrior-expansion") else 0.0
	var ethos_morale := 1.0 + 0.12 * float(deme.ethos["martial"])
	return (1.0 + 0.6 * maxf(0.0, v.spatial_mobility) + 0.2 * maxf(0.0, v.extraction_efficiency) + martial) * ethos_morale


static func _relation_ally_share(rel: EvoTypes.Relation) -> float:
	if rel.vassal_turns > 0 and rel.vassal_of != "":
		return 0.25
	if rel.pact_turns <= 0 or rel.trust < 0.0:
		return 0.0
	return clampf(0.10 + 0.25 * rel.trust, 0.10, 0.35)


static func ally_support_share(a_id: String, b_id: String, state: EvoTypes.WorldState) -> float:
	var key := EvoRelationsStore.make_pair_key(a_id, b_id)
	if not state.relations.has(key):
		return 0.0
	var rel: EvoTypes.Relation = state.relations[key]
	if rel.vassal_turns > 0 and (rel.vassal_of == a_id or rel.vassal_of == b_id):
		return 0.25
	if rel.pact_turns <= 0 or rel.trust < 0.0:
		return 0.0
	return clampf(0.10 + 0.25 * rel.trust, 0.10, 0.35)


static func combat_allies(
	supported: EvoTypes.Deme,
	excluded_id: String,
	anchor_deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> Array[Dictionary]:
	var allies: Array[Dictionary] = []
	if not turn_ctx.is_empty() and turn_ctx.has("allies_by_deme"):
		var adj_map: Dictionary = turn_ctx["allies_by_deme"]
		if not adj_map.has(supported.id):
			return allies
		for entry in adj_map[supported.id]:
			var oid := str(entry["id"])
			if oid == excluded_id or not state.demes.has(oid):
				continue
			var other: EvoTypes.Deme = state.demes[oid]
			if other.population <= 0:
				continue
			var d_anchor := min_urban_distance(other, anchor_deme, state)
			if d_anchor <= 2:
				var power := float(entry["share"]) * hop_efficiency(d_anchor) * float(other.population) * cohesion_multiplier(other, state)
				allies.append({"deme": other, "power": power})
		return allies

	for other: EvoTypes.Deme in state.demes.values():
		if other.id == supported.id or other.id == excluded_id or other.population <= 0:
			continue
		var share := ally_support_share(supported.id, other.id, state)
		if share <= 0.0:
			continue
		var d_anchor := min_urban_distance(other, anchor_deme, state)
		if d_anchor <= 2:
			var power := share * hop_efficiency(d_anchor) * float(other.population) * cohesion_multiplier(other, state)
			allies.append({"deme": other, "power": power})
	return allies


static func flanking_support(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	_target_field: EvoTypes.HexCell,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> float:
	var bonus := 0.0
	for item in combat_allies(attacker, defender.id, defender, state, turn_ctx):
		bonus += float(item["power"])
	return bonus


static func cohesion_multiplier(deme: EvoTypes.Deme, state: EvoTypes.WorldState) -> float:
	var communal_resilience := 1.0 + 0.10 * float(deme.ethos["communal"])
	return (1.0 + 0.6 * maxf(0.0, vector(deme, state).social_cohesion)) * communal_resilience


static func defense_power(
	defender: EvoTypes.Deme,
	attacker_id: String,
	mobilized_share: float,
	with_allies: bool,
	state: EvoTypes.WorldState,
	use_walls: bool = true,
	wall_scale: float = 1.0,
	turn_ctx: Dictionary = {}
) -> float:
	var wall_bonus := WALL_DEFENSE[defender.defense_tier] * wall_scale if use_walls else 0.0
	var power := float(defender.population) * mobilized_share * cohesion_multiplier(defender, state) * (1.0 + wall_bonus)
	if not with_allies:
		return power
	for item in combat_allies(defender, attacker_id, defender, state, turn_ctx):
		power += float(item["power"])
	return power


static func win_probability(attack: float, defense: float) -> float:
	var a := pow(maxf(attack, 0.0), COMBAT_EXPONENT)
	var d := pow(maxf(defense, 0.0), COMBAT_EXPONENT)
	return a / (a + d) if a + d > 0.0 else 0.0


## Odds and stakes of a raid (or a surprise raid on an ally when `surprise` is true).
static func raid_odds(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	surprise: bool,
	turn_ctx: Dictionary = {}
) -> Dictionary:
	var troops := int(roundf(float(attacker.population) * RAID_TROOP_SHARE))
	var target_field := closest_defender_field(attacker, defender, state, turn_ctx)
	var dist := min_urban_distance(attacker, defender, state)
	var castle_blocks_city := not surprise and defender.defense_tier >= 3
	var border_only := dist > 2 or (not surprise and castle_blocks_city)
	if castle_blocks_city and target_field == null:
		return {
			"p_win": 0.0,
			"troops": troops,
			"loot": 0.0,
			"granary_loot": 0.0,
			"field_loot": 0.0,
			"border_only": border_only,
			"attacker_loss_win": 0,
			"defender_loss_win": 0,
			"attacker_loss_lose": int(roundf(float(troops) * 0.30)),
			"defender_loss_lose": 1
		}
	var cb_mult := (1.0 + CASUS_BELLI_RAID_BONUS) if attacker.casus_belli.has(defender.id) else 1.0
	var attack := float(troops) * attack_multiplier(attacker, state) * cb_mult * hop_efficiency(dist) + (0.0 if surprise else flanking_support(attacker, defender, target_field, state, turn_ctx))
	var mobilized := SURPRISE_MOBILIZATION if surprise else float(POSTURE_RURAL_MOBILIZATION[defender.defense_posture])
	var defense := defense_power(defender, attacker.id, mobilized, not surprise, state, not border_only, 0.0 if border_only else 0.5, turn_ctx)
	var field_loot := field_plunder_amount(target_field, defender, surprise)
	var granary_loot := 0.0
	if not border_only:
		var loot_share := 0.75 if surprise else 0.45
		var shield := 0.25 * WALL_LOOT_SHIELD[defender.defense_tier] if surprise else WALL_LOOT_SHIELD[defender.defense_tier]
		var cap_mult := 3.0 if surprise else 2.2
		granary_loot = roundf(minf(defender.energy_reserves * loot_share, float(troops) * cap_mult) * (1.0 - shield)) * (0.75 if dist == 2 and not surprise else 1.0)
	var total_loot := granary_loot + field_loot
	return {
		"p_win": win_probability(attack, defense),
		"troops": troops,
		"loot": total_loot,
		"granary_loot": granary_loot,
		"field_loot": field_loot,
		"border_only": border_only,
		"attacker_loss_win": int(roundf(float(troops) * 0.05)),
		"defender_loss_win": int(roundf(float(troops) * (0.10 if border_only else 0.15))),
		"attacker_loss_lose": int(roundf(float(troops) * (0.20 if border_only else 0.25))),
		"defender_loss_lose": int(roundf(float(troops) * 0.04))
	}


## Real combat odds & casualties for a vassal revolt against its overlord (never bypassed by castle early-return).
static func revolt_odds(
	vassal: EvoTypes.Deme,
	overlord: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	grievance: float,
	turn_ctx: Dictionary = {}
) -> Dictionary:
	var troops := int(roundf(float(vassal.population) * RAID_TROOP_SHARE))
	var dist := min_urban_distance(vassal, overlord, state)
	var attack := float(troops) * attack_multiplier(vassal, state) * hop_efficiency(dist) + flanking_support(vassal, overlord, null, state, turn_ctx)
	var mobilized := float(POSTURE_RURAL_MOBILIZATION[overlord.defense_posture])
	var defense := defense_power(overlord, vassal.id, mobilized, true, state, true, 0.5, turn_ctx)
	var morale_boost := REVOLT_MORALE_BONUS * (0.5 + 0.5 * clampf(grievance, 0.0, 1.0))
	var p_win := clampf(win_probability(attack, defense) + morale_boost, 0.05, 0.95)
	return {
		"p_win": p_win,
		"troops": troops,
		"loot": minf(roundf(overlord.energy_reserves * 0.25), overlord.energy_reserves),
		"attacker_loss_win": maxi(1, int(roundf(float(troops) * 0.08))),
		"defender_loss_win": maxi(1, int(roundf(float(troops) * 0.12))),
		"attacker_loss_lose": maxi(1, int(roundf(float(troops) * 0.25))),
		"defender_loss_lose": maxi(1, int(roundf(float(troops) * 0.05)))
	}


static func conquest_odds(
	attacker: EvoTypes.Deme,
	defender: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	turn_ctx: Dictionary = {}
) -> Dictionary:
	var troops := int(roundf(float(attacker.population) * CONQUEST_TROOP_SHARE))
	var dist := min_urban_distance(attacker, defender, state)
	var attack := float(troops) * attack_multiplier(attacker, state) * hop_efficiency(dist) + flanking_support(attacker, defender, null, state, turn_ctx)
	var defense := defense_power(defender, attacker.id, CONQUEST_MOBILIZATION, true, state, true, 1.0, turn_ctx)
	return {
		"p_win": win_probability(attack, defense),
		"troops": troops,
		"attacker_loss_win": int(roundf(float(troops) * 0.15)),
		"defender_loss_win": int(roundf(float(defender.population) * 0.30)),
		"attacker_loss_lose": int(roundf(float(troops) * 0.40)),
		"defender_loss_lose": int(roundf(float(defender.population) * 0.06))
	}
